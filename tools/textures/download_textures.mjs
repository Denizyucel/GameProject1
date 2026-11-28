// Gezegen için PBR kaplamaları indirir. Kaynaklar: Poly Haven ("ph:" önekli) ve ambientCG ("acg:"); ikisi de CC0:
// serbestçe kullanılabilir, atıf gerekmez. Tema: gotik, sonbahar (karanlık, yosunlu, yıpranmış taş; kuru yaprak, solmuş çimen).
// Proje kökünden: node tools/textures/download_textures.mjs [çözünürlük: 1k | 2k]   (varsayılan 1k)
// Çıktı: godot/textures/<anahtar>/color.jpg, normal.jpg (OpenGL), roughness.jpg, ao.jpg (varsa), kaynak.txt
// + godot/textures/list.json. Klasör aynı kaynaktan zaten inmişse atlanır; listede kimliği değiştirince yenisini indirir.
// macOS ve Linux'ta hazır gelen `curl` ve `unzip` komutlarını kullanır.
import { mkdirSync, existsSync, writeFileSync, readFileSync, readdirSync, renameSync, rmSync } from 'node:fs';
import { execFileSync } from 'node:child_process';
import { join } from 'node:path';

// [anahtar, kaynak:kimlik, ne için]
export const TEXTURES = [
	// Zemin türleri (planet.gd GROUND sırası)
	['g_cimen', 'ph:grass_ground', 'Sonbahar çimeni (solmuş, kuru)'],
	['l_yaprak', 'ph:leaves_forest_ground', 'Yaprak örtüsü'],
	['o_orman', 'ph:forest_leaves_02', 'Sonbahar ormanı'],
	['k_kara_orman', 'ph:mud_forest', 'Kara orman'],
	['d_toprak_yol', 'ph:stony_dirt_path', 'Toprak yol'],
	['c_kaldirim', 'ph:cobblestone_floor_001', 'Arnavut kaldırımı (çamurlu, ortaçağ)'],
	['f_tas_doseme', 'ph:monastery_stone_floor', 'Taş döşeme (manastır)'],
	['m_bataklik', 'ph:brown_mud_02', 'Bataklık'],
	['h_funda', 'ph:dry_decay_leaves', 'Funda bozkırı (kuru, çürüyen yaprak)'],
	['t_tarla', 'ph:dry_mud_field_001', 'Tarla'],
	['s_kum', 'ph:coast_sand_03', 'Kum ve kıyı (gri, çakıllı)'],
	['r_kaya', 'ph:lichen_rock', 'Kaya (zemin, likenli)'],
	// Yapı malzemeleri (planet_assets.mjs MATS)
	['tugla', 'ph:dark_brick_wall', 'Tuğla, isli koyu (brick, brickY, brickD)'],
	['tas_duvar', 'ph:castle_wall_slates', 'Taş duvar, kale (stone, stoneD, graveS)'],
	['arduvaz', 'ph:grey_roof_tiles_02', 'Arduvaz çatı, yosunlu (slate, slateD)'],
	['siva', 'ph:worn_mossy_plasterwall', 'Sıva, yosunlu eski (trim)'],
	['tahta', 'ph:weathered_brown_planks', 'Tahta, yıpranmış (wood)'],
	['kapi', 'ph:wooden_gate', 'Kapı, çivili (door, doorG)'],
	['demir', 'acg:Metal063', 'Demir, eskimiş (iron)'],
	['heykel', 'ph:mossy_sandstone', 'Heykel / anıt, yosunlu (statue)'],
	// Doğa (dekor)
	['kabuk', 'ph:jolcham_oak_bark_01', 'Ağaç kabuğu, yosunlu meşe (bark)'],
	['kaya', 'ph:mossy_rock', 'Kaya, yosunlu (rock)'],
];

const res = (process.argv[2] || '1k').toLowerCase();
const out = 'godot/textures';
mkdirSync(out, { recursive: true });
const tmp = join(out, '_indirme');

const curl = (url, file) => execFileSync('curl', ['-sfL', '--retry', '3', '-o', file, url]);

// Poly Haven: dosya listesinden harita başına tek jpg
const PH_MAPS = { color: ['Diffuse', 'diff'], normal: ['nor_gl'], roughness: ['Rough', 'rough'], ao: ['AO', 'ao'] };
function polyHaven(id, dir) {
	const info = JSON.parse(execFileSync('curl', ['-sfL', '--retry', '3', `https://api.polyhaven.com/files/${id}`]).toString());
	const got = [];
	for (const [name, keys] of Object.entries(PH_MAPS)) {
		const k = keys.find((x) => info[x]?.[res]?.jpg);
		if (!k) continue;
		curl(info[k][res].jpg.url, join(dir, name + '.jpg'));
		got.push(name);
	}
	return got;
}

// ambientCG: zip içinden Color / NormalGL / Roughness / AmbientOcclusion
const ACG_MAPS = { Color: 'color', NormalGL: 'normal', Roughness: 'roughness', AmbientOcclusion: 'ao' };
function ambientCG(id, dir) {
	rmSync(tmp, { recursive: true, force: true });
	mkdirSync(tmp, { recursive: true });
	const zip = join(tmp, 'a.zip');
	curl(`https://ambientcg.com/get?file=${id}_${res.toUpperCase()}-JPG.zip`, zip);
	execFileSync('unzip', ['-q', '-o', zip, '-d', tmp]);
	const got = [];
	for (const f of readdirSync(tmp)) {
		const m = f.match(/_([A-Za-z]+)\.jpg$/);
		if (m && ACG_MAPS[m[1]]) { renameSync(join(tmp, f), join(dir, ACG_MAPS[m[1]] + '.jpg')); got.push(ACG_MAPS[m[1]]); }
	}
	rmSync(tmp, { recursive: true, force: true });
	return got;
}

for (const [key, source, what] of TEXTURES) {
	const dir = join(out, key);
	const stamp = join(dir, 'kaynak.txt');
	const want = `${source} ${res}`;
	if (existsSync(stamp) && readFileSync(stamp, 'utf8').trim() === want) { console.log(`var   ${key} (${source})`); continue; }
	rmSync(dir, { recursive: true, force: true });
	mkdirSync(dir, { recursive: true });
	const [site, id] = source.split(':');
	let got;
	try { got = site === 'ph' ? polyHaven(id, dir) : ambientCG(id, dir); }
	catch { console.log(`HATA  ${key} (${source}): indirilemedi`); continue; }
	if (!got.includes('color')) { console.log(`HATA  ${key} (${source}): renk haritası yok`); continue; }
	writeFileSync(stamp, want + '\n');
	console.log(`indi  ${key} (${source}): ${got.join(', ')}  — ${what}`);
}

// Godot'nun içe aktarma ayarları: GPU sıkıştırması (VRAM) + mipmap. Böylece zemin bunları doku dizisine (Texture2DArray)
// olduğu gibi koyabilir. Normal haritası düz RGB kalır (Godot'nun normal sıkıştırması mavi kanalı atar).
// Godot dosyanın geri kalanını ilk içe aktarmada kendisi doldurur.
for (const [key] of TEXTURES) {
	const dir = join(out, key);
	if (!existsSync(dir)) continue;
	for (const f of readdirSync(dir)) {
		if (!f.endsWith('.jpg')) continue;
		// Godot editör açıkken indirilen dokuyu kendi varsayılanıyla (sıkıştırmasız, mipmap'siz) içe aktarmış olabilir:
		// bizim ayarımız (compress/mode=2) yoksa üzerine yaz, Godot bir sonraki içe aktarmada düzeltir.
		const imp = join(dir, f + '.import');
		if (existsSync(imp) && /compress\/mode=2/.test(readFileSync(imp, 'utf8')) && /mipmaps\/generate=true/.test(readFileSync(imp, 'utf8'))) continue;
		writeFileSync(join(dir, f + '.import'), [
			'[remap]', '', 'importer="texture"', 'type="CompressedTexture2D"', '', '[params]', '',
			'compress/mode=2', 'compress/high_quality=false', `compress/normal_map=${f === 'normal.jpg' ? 2 : 0}`,
			'mipmaps/generate=true', 'detect_3d/compress_to=0', '',
		].join('\n'));
	}
}
writeFileSync(join(out, 'list.json'), JSON.stringify(TEXTURES.map(([key, source, what]) => ({ key, source, what, res })), null, '\t'));
