// Çeviri tablosunu denetler: godot/ceviri/metinler.csv
//   node tools/text/check.mjs        (proje kökünden, ~0,1 sn)
// Üç şeye bakar: kodda ya da sahnede olup tabloda olmayan yazılar, tabloda olup artık oyunda geçmeyenler, %d / %s sayısı tutmayanlar.
// Ekrana çıkmayan yazılar (düğüm adları, uyarılar, dosya yolları) atlanır: hangileri olduğu IGNORE'da ve skip()'te.

import { readFileSync, readdirSync, existsSync } from 'node:fs';

const ROOT = 'godot/';
const DIRS = ['characters', 'effects', 'enemies', 'hud', 'items', 'menu', 'minions', 'npcs', 'planet', 'quests'];
const FILES_OUT = /planet_(course|dummy)/; // deneme parkuru oyunun parçası değil
const LINES_OUT = /push_(warning|error)|print\(|preload\(|load\(|get_node|has_node|\.name = |add_to_group|is_in_group|set_shader_parameter|assert\(/;
const IGNORE = new Set(readFileSync('tools/text/ignore.txt', 'utf8').split('\n').filter(Boolean));

/** CSV → satırlar (tırnak içindeki virgül ve satır sonuyla) */
export function parse(text) {
	const rows = [[]];
	let cell = '', quoted = false;
	for (let i = 0; i < text.length; i++) {
		const c = text[i];
		if (quoted) {
			if (c === '"' && text[i + 1] === '"') { cell += '"'; i++; } else if (c === '"') quoted = false; else cell += c;
		} else if (c === '"') quoted = true;
		else if (c === ',') { rows.at(-1).push(cell); cell = ''; }
		else if (c === '\n') { rows.at(-1).push(cell); cell = ''; rows.push([]); }
		else if (c !== '\r') cell += c;
	}
	if (cell || rows.at(-1).length) rows.at(-1).push(cell);
	return rows.filter((r) => r.length > 1);
}

/** GDScript'teki yazılar: [satır, yazı]; açıklamalar atlanır */
function strings(source) {
	const found = [];
	let line = 1;
	for (let i = 0; i < source.length; i++) {
		const c = source[i];
		if (c === '\n') line++;
		else if (c === '#') { while (i < source.length && source[i] !== '\n') i++; line++; }
		else if (c === '"') {
			const long = source.startsWith('"""', i), end = long ? '"""' : '"', at = line;
			let text = '';
			for (i += end.length; !source.startsWith(end, i); i++) {
				if (source[i] === '\\') { i++; text += { n: '\n', t: '\t' }[source[i]] ?? source[i]; }
				else { text += source[i]; if (source[i] === '\n') line++; }
			}
			i += end.length - 1;
			found.push([at, text]);
		}
	}
	return found;
}

const skip = (s) => !/\p{L}{2}/u.test(s) || /^[a-z0-9_:\/.%\-]+$/.test(s) || /^#[0-9a-f]{6}$|res:\/\/|user:\/\/|shader_type|^#define|\n#|mixamo|^[A-Za-z]+_[\w%]+$|^hareket\//.test(s) || IGNORE.has(s);

const table = existsSync(ROOT + 'ceviri/metinler.csv') ? parse(readFileSync(ROOT + 'ceviri/metinler.csv', 'utf8')) : [['keys', 'en']];
const known = new Map(table.slice(1).map((r) => [r[0], r[table[0].indexOf('en')]]));
const seen = new Set(), missing = new Map();
const note = (text, where) => { seen.add(text); if (!known.has(text) && !skip(text) && !missing.has(text)) missing.set(text, where); };
for (const dir of DIRS) for (const file of readdirSync(ROOT + dir)) {
	if (FILES_OUT.test(file)) continue;
	const source = file.endsWith('.gd') || file.endsWith('.tscn') ? readFileSync(ROOT + dir + '/' + file, 'utf8') : '';
	if (file.endsWith('.gd')) {
		const lines = source.split('\n');
		for (const [line, text] of strings(source)) if (known.has(text) || !LINES_OUT.test(lines[line - 1])) note(text, `${dir}/${file}:${line}`);
	} else for (const m of source.matchAll(/^(?:text|tooltip_text|title) = "((?:[^"\\]|\\.)*)"/gm)) note(m[1].replaceAll('\\n', '\n').replaceAll('\\"', '"'), `${dir}/${file}`);
}
// Dünya haritasındaki yer adları (planet_map.gd planet_regions.json'dan okur); kasaba ve köy adları iki dilde aynı
const places = readFileSync('tools/planet/planet_core.mjs', 'utf8').match(/^const NAMES=\{[\s\S]*?^\};/m)[0];
for (const [, list] of places.matchAll(/^ *(?:estate|abbey|light|forest|shrine):\[(.*)\]/gm)) for (const [, name] of list.matchAll(/'([^']*)'/g)) note(name, 'planet_core.mjs NAMES');
const marks = (s) => (s.match(/%\d*[ds]/g) ?? []).join(' ');
const unused = [...known.keys()].filter((k) => !seen.has(k)), broken = [...known].filter(([k, v]) => !v || marks(k) !== marks(v));
for (const [text, where] of missing) console.log('EKSİK   ', where, JSON.stringify(text));
for (const text of unused) console.log('FAZLA   ', JSON.stringify(text));
for (const [text] of broken) console.log('BOZUK   ', JSON.stringify(text));
console.log(`${known.size} yazı tabloda; ${missing.size} eksik, ${unused.length} fazla, ${broken.length} bozuk`);
