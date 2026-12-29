// Sisli Orman (Act I; Hikaye.md): Coldharbour köyünden Sessizlik Manastırı'na giden yolun iki yanı. Editörün gezegeninde burası açık çayırdı.
// placeForest: yolun çevresini orman zeminine çevirir (ağaçları o zeminin dekor kuralı diker), ortasından kıvrılan bir patika açar.
// Yerleşimlerden sonra çağrılır (build_planet.mjs ve build_decor.mjs; ikisi de aynı araziyi görmeli). Yerler rotaya göre: along: köyün
// ortasından metre, side: sağa metre (oyundaki PlanetStory.route_spot'un aynısı).
import {R, H, Ty, GI, DIR, GV, G, PAVED, regions, sampleH, sampleT, forVerts, setT, vnorm, vadd, vsub, vsc, vdot, blockedNear, frameEZ} from './planet_core.mjs';
import {mulberry32, hash2, vnoise} from './planet_assets.mjs';
import {FOREST_KINDS} from './trees.mjs';

const FROM = 'Coldharbour', TO = 'Sessizlik Manastırı';
const START = 60, END = 36; // köyden ve manastırdan bu kadar uzakta başlar / biter (m)
const WIDTH = 78, RAGGED = 26; // iki yana genişliği ve kenarının girintisi (m)
const PATH = 3.7, EDGE = 6.5; // patikanın yarı genişliği; yanındaki yapraklı, ağaçsız şerit
// Açıklıklar: [yolun oranı, sağa m, yarıçap]. Boş (altın at eskiden buradaydı), Altın Şampiyon, üç devriye, isim sayfası, manastırın önündekiler (planet_story.gd, planet_champion.gd, planet_names.gd)
const CLEARINGS = [[0.165, 2, 15], [0.33, 7, 13], [0.55, 0, 13], [0.68, 10, 6], [0.95, 0, 14]];
const FLOOR = [['egrelti', 0.24], ['fidan', 0.07], ['kutuk', 0.022], ['devrik', 0.016]]; // orman tabanı: köşe (~5 m) başına olasılık

const cross = (a, b) => [a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0]];
let route = null;
function way() {
	if (route) return route;
	const a = vnorm(regions.find(q => q.n === FROM).d), b = vnorm(regions.find(q => q.n === TO).d), n = vnorm(cross(a, b));
	return route = {a, b, n, ahead: cross(n, a), length: Math.acos(vdot(a, b)) * R};
}
function place(d) { const w = way(); return [Math.atan2(vdot(d, w.ahead), vdot(d, w.a)) * R, -Math.asin(vdot(d, w.n)) * R]; } // [along, side]
const ease = (x) => { const t = Math.max(0, Math.min(1, x)); return t * t * (3 - 2 * t); };
function middle(along) { const L = way().length; return (6 * Math.sin(along / 47) + 3 * Math.sin(along / 21 + 1)) * ease((along - 20) / 50) * ease((L - 14 - along) / 50); } // patika kıvrılır
const clearing = (along, side, grow = 0) => CLEARINGS.some(([t, x, r]) => Math.hypot(along - t * way().length, side - x) < r + grow);

export function placeForest() {
	route = null;
	const {a, b, length} = way(), mid = vnorm(vadd(a, b));
	let trees = 0;
	forVerts(mid, length / 2 + 130, (f, ix, dist, x, y, z) => {
		const [along, side] = place([x, y, z]), t = Ty[f][ix], rough = (vnoise(along / 38, side / 38, 91) - 0.5) * 2 * RAGGED, off = Math.abs(side - middle(along));
		if (H[f][ix] < 0.7 || PAVED.has(t)) return;
		if (along > 24 && along < length - 12 && off < PATH) { if (![GI.r, GI.s].includes(t)) setT(f, ix, GI.d); return; }
		if (along < START + rough * 0.4 || along > length - END + rough * 0.3 || Math.abs(side) > WIDTH + rough) return;
		if (![GI.g, GI.l, GI.o, GI.h, GI.k].includes(t)) return;
		if (off < EDGE || clearing(along, side)) { setT(f, ix, GI.l); return; }
		setT(f, ix, vnoise(along / 26 + 7, side / 26, 17) < 0.56 ? GI.k : GI.o); // kara orman, arada sonbahar ağaçları
		trees++;
	});
	return {length: Math.round(length), vertices: trees};
}

// Ağaç dikilmeyecek yer mi (açıklıklar, patika): build_decor'un kuralı köşeleri 2 m oynatıyor
export function keepOpen(d) {
	const [along, side] = place(d), {length} = way();
	if (along < 20 || along > length - 8 || Math.abs(side) > WIDTH + RAGGED) return false;
	return Math.abs(side - middle(along)) < PATH + 0.9 || clearing(along, side);
}

// Orman tabanı: bir parçanın (köşeler ti..ti+CH, tj..tj+CH) eğreltiotu, fidan, kütük ve devrik gövdeleri
export function forestFloor(f, ti, tj, CH, seed) {
	const {length} = way(), out = [], D = DIR[f];
	for (let j = tj * CH; j < tj * CH + CH; j++) for (let i = ti * CH; i < ti * CH + CH; i++) {
		const o = (j * GV + i) * 3, d0 = [D[o], D[o + 1], D[o + 2]], [al, si] = place(d0);
		if (al < START - 20 || al > length - END + 20 || Math.abs(si) > WIDTH + RAGGED || ![GI.o, GI.k, GI.l].includes(Ty[f][j * GV + i])) continue;
		const r = mulberry32(hash2(f * 4096 + i, j, seed + 71));
		for (const [t, p] of FLOOR) {
			if (r() > p) { r(); continue; }
			const [E, Z] = frameEZ(d0), d = vnorm(vadd(vsc(d0, R), vadd(vsc(E, (r() - 0.5) * 5), vsc(Z, (r() - 0.5) * 5)))), [along, side] = place(d), h = sampleH(...d);
			if (h < 0.7 || PAVED.has(sampleT(...d)) || Math.abs(side - middle(along)) < PATH + (t === 'devrik' ? 2.6 : 0.5) || (t !== 'egrelti' && clearing(along, side, t === 'devrik' ? 2 : 0))) continue;
			if (blockedNear(vsc(d, R + h), 1.4)) continue;
			const yaw = r() * 6.283, sc = 0.8 + r() * 0.4, c = Math.cos(yaw), s = Math.sin(yaw), X = vadd(vsc(E, c), vsc(Z, -s));
			const at = (m) => { const q = vnorm(vadd(vsc(d, R), vsc(X, m))); return vsc(q, R + sampleH(...q)); };
			const e0 = at(-1.6), e1 = at(1.6), x = t === 'devrik' ? vnorm(vsub(e1, e0)) : vnorm(vsub(X, vsc(d, vdot(X, d)))); // devrik gövde yamaca yatar
			const up = vnorm(vsub(d, vsc(x, vdot(d, x)))), z = cross(x, up), p0 = t === 'devrik' ? vsc(vadd(e0, e1), 0.5) : vsc(d, R + h - 0.05);
			out.push({t, v: Math.floor(r() * FOREST_KINDS[t]), m: [...vsc(x, sc), ...vsc(up, sc), ...vsc(z, sc), ...p0]});
		}
	}
	return out;
}
