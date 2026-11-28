// Gezegen için PBR kaplamaları indirir (ambientCG, hepsi CC0: serbestçe kullanılabilir, atıf gerekmez).
// Proje kökünden: node tools/textures/download_textures.mjs [çözünürlük: 1K | 2K]   (varsayılan 1K)
// Çıktı: godot/textures/<anahtar>/color.jpg, normal.jpg (OpenGL), roughness.jpg, ao.jpg (varsa)
// + godot/textures/list.json. Var olan klasörü yeniden indirmez (silersen indirir).
// macOS ve Linux'ta hazır gelen `curl` ve `unzip` komutlarını kullanır.
import { mkdirSync, existsSync, writeFileSync, readdirSync, renameSync, rmSync } from 'node:fs';
import { execFileSync } from 'node:child_process';
import { join } from 'node:path';

// [anahtar, ambientCG kimliği, ne için]
export const TEXTURES = [
	// Zemin türleri (planet.gd GROUND sırası)
	['g_cimen', 'Grass004', 'Sonbahar çimeni'],
	['l_yaprak', 'ScatteredLeaves008', 'Yaprak örtüsü'],
	['o_orman', 'Ground070', 'Sonbahar ormanı'],
	['k_kara_orman', 'Ground085', 'Kara orman'],
	['d_toprak_yol', 'Ground086', 'Toprak yol'],
	['c_kaldirim', 'PavingStones153', 'Arnavut kaldırımı'],
	['f_tas_doseme', 'PavingStones138', 'Taş döşeme'],
	['m_bataklik', 'Ground037', 'Bataklık'],
	['h_funda', 'Ground068', 'Funda bozkırı'],
	['t_tarla', 'Ground103', 'Tarla'],
	['s_kum', 'Ground054', 'Kum ve kıyı'],
	['r_kaya', 'Rock030', 'Kaya (zemin)'],
	// Yapı malzemeleri (planet_assets.mjs MATS)
	['tugla', 'Bricks085', 'Tuğla (brick, brickY, brickD)'],
	['tas_duvar', 'Bricks113A', 'Taş duvar (stone, stoneD, graveS)'],
	['arduvaz', 'RoofingTiles003', 'Arduvaz çatı (slate, slateD)'],
	['siva', 'Plaster003', 'Sıva / pervaz (trim)'],
	['tahta', 'Planks023A', 'Tahta (wood)'],
	['kapi', 'Planks037A', 'Kapı (door, doorG)'],
	['demir', 'Metal063', 'Demir (iron)'],
	['heykel', 'Concrete012', 'Heykel / anıt (statue)'],
	// Doğa (dekor)
	['kabuk', 'Bark001', 'Ağaç kabuğu (bark)'],
	['kaya', 'Rock051', 'Kaya (rock)'],
];

const KEEP = { Color: 'color', NormalGL: 'normal', Roughness: 'roughness', AmbientOcclusion: 'ao' };

const res = process.argv[2] || '1K';
const out = 'godot/textures';
mkdirSync(out, { recursive: true });
const tmp = join(out, '_indirme');

for (const [key, id, what] of TEXTURES) {
	const dir = join(out, key);
	if (existsSync(join(dir, 'color.jpg'))) { console.log(`var   ${key} (${id})`); continue; }
	const url = `https://ambientcg.com/get?file=${id}_${res}-JPG.zip`;
	rmSync(tmp, { recursive: true, force: true });
	mkdirSync(tmp, { recursive: true });
	const zip = join(tmp, 'a.zip');
	try { execFileSync('curl', ['-sfL', '--retry', '3', '-o', zip, url]); }
	catch { console.log(`HATA  ${key} (${id}): indirilemedi`); continue; }
	execFileSync('unzip', ['-q', '-o', zip, '-d', tmp]);
	mkdirSync(dir, { recursive: true });
	const got = [];
	for (const f of readdirSync(tmp)) {
		const m = f.match(/_([A-Za-z]+)\.jpg$/);
		if (m && KEEP[m[1]]) { renameSync(join(tmp, f), join(dir, KEEP[m[1]] + '.jpg')); got.push(KEEP[m[1]]); }
	}
	console.log(`indi  ${key} (${id}): ${got.join(', ')}  — ${what}`);
}
rmSync(tmp, { recursive: true, force: true });
writeFileSync(join(out, 'list.json'), JSON.stringify(TEXTURES.map(([key, id, what]) => ({ key, id, what, res })), null, '\t'));
