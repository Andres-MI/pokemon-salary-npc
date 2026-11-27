// Genera data/species/*.json, data/moves.json y data/types.json desde @pkmn/dex (offline).
// Entrada: data/roster.json, data/classes.json, data/gym_rules.json
// Requiere data/sources/pokeapi_extract.json y sprites (tools/fetch_pokeapi.py).
// Uso: cd tools && npm ci && node build_data.mjs
import { Dex } from '@pkmn/dex';
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const ROOT = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..');
const DATA = path.join(ROOT, 'data');
const readJson = (f) => JSON.parse(fs.readFileSync(path.join(DATA, f), 'utf8'));
const writeJson = (f, obj) => {
  fs.mkdirSync(path.dirname(path.join(DATA, f)), { recursive: true });
  fs.writeFileSync(path.join(DATA, f), JSON.stringify(obj, null, 2) + '\n');
};
const lc = (s) => s.toLowerCase();
const errors = [];

// Movimientos de potencia variable (peso, velocidad, PS...): potencia fija aproximada hasta implementarlos.
const VARIABLE_POWER = { lowkick: 60, heavyslam: 60, gyroball: 60, electroball: 60, flail: 60, reversal: 60, return: 102, beatup: 40 };

// ---------- Roster ----------
const roster = readJson('roster.json');
const ids = [];
for (const [a, b] of roster.dex_ranges) {
  for (const s of Dex.species.all()) if (!s.forme && s.num >= a && s.num <= b) ids.push(s.id);
}
for (const id of roster.extra) {
  if (!Dex.species.get(id).exists) errors.push(`roster.extra: especie desconocida "${id}"`);
  else ids.push(id);
}
const inRoster = new Set(ids);
const excluded = new Set(roster.excluded_from_base_game);

// ---------- Learnsets: nivel, de la generación más reciente disponible ----------
async function levelLearnset(id) {
  const ls = (await Dex.learnsets.get(id))?.learnset ?? {};
  const byGen = {};
  for (const [move, srcs] of Object.entries(ls)) {
    for (const src of srcs) {
      const m = /^(\d)L(\d+)$/.exec(src);
      if (m) (byGen[m[1]] ??= []).push([Number(m[2]), move]);
    }
  }
  const gens = Object.keys(byGen).map(Number);
  if (!gens.length) return { gen: null, moves: [] };
  const gen = Math.max(...gens);
  const moves = byGen[gen].sort((x, y) => x[0] - y[0] || x[1].localeCompare(y[1]));
  return { gen, moves };
}

// ---------- Datos oficiales (extracto de PokeAPI, ver tools/fetch_pokeapi.py) ----------
function familyRoot(s) { while (s.prevo) s = Dex.species.get(s.prevo); return s; }
const extract = readJson('sources/pokeapi_extract.json');

// ---------- Especies ----------
const usedMoves = new Set();
const speciesOut = [];
for (const id of ids) {
  const s = Dex.species.get(id);
  const { gen: lsGen, moves } = await levelLearnset(id);
  if (!moves.length) errors.push(`${id}: sin learnset por nivel`);
  moves.forEach(([, m]) => usedMoves.add(m));
  const evolutions = (s.evos ?? []).map((e) => Dex.species.get(e)).filter((e) => inRoster.has(e.id)).map((e) => ({
    to: e.id,
    method: e.evoType ?? 'level',
    level: e.evoLevel ?? null,
    item: e.evoItem ? Dex.items.get(e.evoItem).id : null,
    condition: e.evoCondition ?? null,
  }));
  const prevo = s.prevo && inRoster.has(Dex.species.get(s.prevo).id) ? Dex.species.get(s.prevo).id : null;
  const bs = s.baseStats;
  const out = {
    id: s.id,
    num: s.num,
    gen: s.gen,
    name_en: s.name,
    name_es: extract.species[s.id]?.name_es ?? null,
    genus_es: extract.species[s.id]?.genus_es ?? null,
    types: s.types.map(lc),
    base_stats: { hp: bs.hp, atk: bs.atk, def: bs.def, spa: bs.spa, spd: bs.spd, spe: bs.spe },
    bst: s.bst,
    gender_ratio: s.gender === 'N' ? null : (s.gender === 'M' ? { m: 1, f: 0 } : s.gender === 'F' ? { m: 0, f: 1 } : { m: s.genderRatio.M, f: s.genderRatio.F }),
    weight_kg: s.weightkg,
    family: familyRoot(s).id,
    prevo,
    evolutions,
    in_base_game: !excluded.has(s.id),
    learnset_level: moves,
    learnset_source_gen: lsGen,
    catch_rate: extract.species[s.id]?.capture_rate ?? null,
    base_exp: extract.species[s.id]?.base_exp ?? null,
    growth_rate: extract.species[s.id]?.growth_rate ?? null,
    base_happiness: extract.species[s.id]?.base_happiness ?? null,
    sprites: {
      front: `res://assets/sprites/pokemon/front/${s.id}.png`,
      back: `res://assets/sprites/pokemon/back/${s.id}.png`,
    },
  };
  for (const k of ['name_es', 'catch_rate', 'base_exp', 'growth_rate'])
    if (out[k] == null) errors.push(`${id}: falta ${k} (¿ejecutaste tools/fetch_pokeapi.py?)`);
  for (const v of ['front', 'back'])
    if (!fs.existsSync(path.join(ROOT, out.sprites[v].replace('res://', '')))) errors.push(`${id}: falta sprite ${v}`);
  speciesOut.push(out);
}
fs.rmSync(path.join(DATA, 'species'), { recursive: true, force: true });
for (const sp of speciesOut) writeJson(`species/${sp.id}.json`, sp);

// ---------- Clases y reglas de gimnasio (validación + movimientos extra) ----------
const classes = readJson('classes.json').classes;
for (const c of classes) for (const st of c.starters) {
  if (!inRoster.has(st)) errors.push(`clase ${c.id}: inicial "${st}" no está en el roster`);
  else if (Dex.species.get(st).prevo && inRoster.has(Dex.species.get(Dex.species.get(st).prevo).id))
    errors.push(`clase ${c.id}: inicial "${st}" no es forma básica`);
}
const gymRules = readJson('gym_rules.json');
for (const [type, moves] of Object.entries(gymRules.signature_moves)) for (const m of moves) {
  const mv = Dex.moves.get(m);
  if (!mv.exists) errors.push(`gym_rules: movimiento desconocido "${m}"`);
  else { if (lc(mv.type) !== type) errors.push(`gym_rules: "${m}" es ${mv.type}, no ${type}`); usedMoves.add(mv.id); }
}

// Cada inicial debe tener algún movimiento de daño a nivel 5 (si no, no puede debilitar ni capturar).
const STARTER_LEVEL = 5;
for (const c of classes) for (const st of c.starters) {
  const sp = speciesOut.find((x) => x.id === st);
  const hasDamage = sp?.learnset_level.some(([lv, m]) => lv <= STARTER_LEVEL && (Dex.moves.get(m).basePower > 0 || Dex.moves.get(m).damage || m in VARIABLE_POWER));
  if (sp && !hasDamage) errors.push(`clase ${c.id}: inicial "${st}" no tiene movimientos de daño a nivel ${STARTER_LEVEL}`);
}

// ---------- Movimientos ----------
const movesOut = {};
for (const id of [...usedMoves].sort()) {
  const m = Dex.moves.get(id);
  const sec = m.secondary ?? null;
  movesOut[id] = {
    id: m.id,
    name_en: m.name,
    name_es: extract.moves[m.id]?.name_es ?? null,
    type: lc(m.type),
    category: lc(m.category),
    power: m.basePower || VARIABLE_POWER[m.id] || null,
    variable_power: m.id in VARIABLE_POWER,
    fixed_damage: typeof m.damage === 'number' ? m.damage : (m.damage === 'level' ? 'level' : null),
    accuracy: m.accuracy === true ? null : m.accuracy,
    pp: m.pp,
    priority: m.priority,
    target: m.target,
    crit_ratio: m.critRatio ?? 1,
    multihit: m.multihit ?? null,
    drain: m.drain ?? null,
    recoil: m.recoil ?? null,
    heal: m.heal ?? null,
    status: m.status ?? null,
    volatile_status: m.volatileStatus ?? null,
    boosts: m.boosts ?? null,
    self_boosts: m.self?.boosts ?? null,
    secondary: sec && { chance: sec.chance ?? 100, status: sec.status ?? null, volatile_status: sec.volatileStatus ?? null, boosts: sec.boosts ?? null, self_boosts: sec.self?.boosts ?? null },
    flags: Object.keys(m.flags ?? {}).sort(),
    desc: m.shortDesc,
  };
}
for (const m of Object.values(movesOut)) if (!m.name_es) errors.push(`movimiento ${m.id}: falta name_es`);
writeJson('moves.json', movesOut);

// ---------- Tabla de tipos ----------
const TYPES = ['normal', 'fire', 'water', 'grass', 'electric', 'ice', 'fighting', 'poison', 'ground',
  'flying', 'psychic', 'bug', 'rock', 'ghost', 'dragon', 'dark', 'steel', 'fairy'];
const MULT = { 0: 1, 1: 2, 2: 0.5, 3: 0 };
const chart = {};
for (const atk of TYPES) {
  chart[atk] = {};
  for (const def of TYPES) {
    const t = Dex.types.get(def);
    chart[atk][def] = MULT[t.damageTaken[atk[0].toUpperCase() + atk.slice(1)]];
  }
}
writeJson('types.json', { _doc: 'chart[atacante][defensor] = multiplicador', types: TYPES, chart });

// ---------- Validación: familias por tipo (juego base) ----------
const fams = {};
for (const sp of speciesOut) if (sp.in_base_game) for (const t of sp.types) (fams[t] ??= new Set()).add(sp.family);
for (const t of TYPES) if ((fams[t]?.size ?? 0) < 5) errors.push(`tipo ${t}: solo ${fams[t]?.size ?? 0} familias (<5)`);

console.log(`especies: ${speciesOut.length} (base: ${speciesOut.filter((s) => s.in_base_game).length})`);
console.log(`movimientos: ${Object.keys(movesOut).length}`);
console.log('familias por tipo:', TYPES.map((t) => `${t}=${fams[t]?.size ?? 0}`).join(' '));
if (errors.length) { console.error('ERRORES:\n- ' + errors.join('\n- ')); process.exit(1); }
console.log('OK');
