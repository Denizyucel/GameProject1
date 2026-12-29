// Kayalar (editörünkiler yumuşak, yumru yumru toplardı): düzlemlerle kesilmiş, köşeli ve çatlak katmanlı taşlar. Yerleri ve çeşit
// sayısı editördekiyle aynı; build_decor.mjs yazar. Tabanı toprağın içinde (y < 0).
//   0 iki parçaya çatlamış iri kaya   1 eğik katmanlı çıkıntı   2 üç taşlık küme   3 dik sivri kaya   4 yassı kaya ve döküntüsü
//   rock(çeşit): yakın hali (~2000 üçgen); rock(çeşit, 1): uzak hali (aynı taşların ~300 üçgenlik kopyası); rock(çeşit, 2): ufuk (~120)
// Bir taş: küre üzerindeki noktalar dışbükey bir çokyüzlüye çekilir (her düzlem bir kırık yüzey), sonra katman basamakları ve pürüz.
// Doku koordinatı her kırık yüzeyin kendi düzleminde (metre): dikişler taşın gerçek kenarlarına denk gelir.
import {THREE, MATS, mulberry32, vnoise} from './planet_assets.mjs';

const V = (x, y, z) => new THREE.Vector3(x, y, z);

// planes: kaç kırık yüzey; size: [x, y, z] yarı boylar; layers: katman kalınlığı (m, 0 yok); slant: katmanların eğimi
function stone(out, r, at, size, {planes = 13, layers = 0, slant = 0.25, turn = 0, lean = 0, rough = 0.024, cut = null}, detail) {
	const cuts = [];
	for (let i = 0; i < planes; i++) { // yüzey yönleri küreye dengeli dağılır (altın açı), biraz oynatılır
		const y = 1 - 2 * (i + 0.5) / planes, a = i * 2.39996 + r() * 0.9, q = Math.sqrt(1 - y * y);
		cuts.push([V(Math.cos(a) * q, y, Math.sin(a) * q).add(V(r() - 0.5, r() - 0.5, r() - 0.5).multiplyScalar(0.55)).normalize(), 0.7 + r() * 0.32]);
	}
	if (cut) cuts.push(cut);
	const m = new THREE.Matrix4().makeRotationFromEuler(new THREE.Euler(lean, turn, lean * 0.6)).premultiply(new THREE.Matrix4().makeTranslation(...at)), seed = r() * 90;
	const tilt = V(Math.sin(slant), Math.cos(slant), 0.2).normalize(), scale = V(...size), big = Math.max(...size);
	const place = (d) => {
		let best = Infinity, second = Infinity;
		cuts.forEach(([n, h]) => { const c = d.dot(n); if (c > 0.05) { const q = h / c; if (q < best) { second = best; best = q; } else if (q < second) second = q; } });
		const round = Math.max(0, 0.026 - (second - best) * 0.3); // kırılan kenar hafif yuvarlanmış
		const p = d.clone().multiplyScalar(Math.min(best, 1.25) - round).multiply(scale);
		if (layers) { const t = p.dot(tilt) / layers + vnoise(p.x * 1.4 + seed, p.z * 1.4, 5) * 1.3, f = t - Math.floor(t), step = Math.floor(t); const o = (vnoise(step * 3.7 + seed, 0.5, 9) - 0.5) * 0.34 - 0.09 * Math.exp(-f * 7); p.x *= 1 + o; p.z *= 1 + o; p.y *= 1 + o * 0.25; }
		const k = 2.6 / big;
		p.multiplyScalar(1 + (vnoise(p.x * k + seed, p.z * k + p.y * k * 0.8, 3) - 0.5) * rough * 4 + (vnoise(p.x * k * 3.4 + p.y * k * 2.2, p.z * k * 3.4 - seed, 4) - 0.5) * rough * 1.8);
		return p;
	};
	const g = new THREE.IcosahedronGeometry(1, detail), q = g.attributes.position, e = 0.012;
	const faces = cuts.map(([n]) => n.clone().divide(scale).normalize());
	const point = (d) => { // nokta + yüzeyin gerçek yönü (çok yakın iki komşudan)
		const p = place(d), t = V(0, 1, 0).cross(d).lengthSq() > 0.01 ? V(0, 1, 0).cross(d).normalize() : V(1, 0, 0), s = d.clone().cross(t);
		const step = detail > 3 ? e : 0.05, a = place(d.clone().addScaledVector(t, step).normalize()).sub(place(d.clone().addScaledVector(t, -step).normalize())), b = place(d.clone().addScaledVector(s, step).normalize()).sub(place(d.clone().addScaledVector(s, -step).normalize()));
		const n = a.cross(b).normalize();
		return [p, n.dot(d) < 0 ? n.negate() : n];
	};
	for (let i = 0; i < q.count; i += 3) {
		const c = [0, 1, 2].map(k => point(V(0, 0, 0).fromBufferAttribute(q, i + k).normalize()));
		const real = c[1][0].clone().sub(c[0][0]).cross(c[2][0].clone().sub(c[0][0])).normalize(), which = faces.reduce((b, n, k) => n.dot(real) > faces[b].dot(real) ? k : b, 0), n = faces[which], // en yakın kırık yüzey: doku uzamasın
			 t = Math.abs(n.y) > 0.95 ? V(1, 0, 0) : V(n.z, 0, -n.x).normalize(), s = n.clone().cross(t);
		if (c.every(([p]) => p.clone().applyMatrix4(m).y < -0.22)) continue; // toprağın altında kalan yüzler çizilmesin
		for (const [p, nn] of c) { const w = p.clone().applyMatrix4(m), k = nn.clone().transformDirection(m); out.p.push(w.x, w.y, w.z); out.n.push(k.x, k.y, k.z); out.uv.push(p.dot(t) + which * 0.37, -p.dot(s) + which * 0.61); }
	}
}

// [yer, yarı boylar, ayarlar, küçük mü]
const KINDS = [ // taşın en geniş yeri toprak hizasında: yumurta gibi üstünde durmasın
	(r) => { const n = V(0.95, 0.12, 0.3).normalize(); return [ // aynı taşın iki yarısı: aralarında dar yarık
		[[-0.22, 0.04, 0.02], [0.66, 0.86, 0.62], {turn: 0.2, planes: 12, cut: [n, 0.42]}], [[0.55, 0, 0.16], [0.5, 0.62, 0.54], {turn: 0.3, lean: 0.2, planes: 11, cut: [n.clone().negate(), 0.4]}],
		[[-0.78, 0, 0.5], [0.24, 0.2, 0.22], {}, true], [[0.35, 0, 0.78], [0.16, 0.13, 0.18], {}, true]]; },
	() => [[[0, 0.02, 0], [1.0, 0.68, 0.66], {layers: 0.17, slant: 0.45, lean: 0.1, planes: 11}], [[0.66, 0, 0.6], [0.42, 0.28, 0.32], {layers: 0.11, slant: 0.45, turn: 0.8}], [[-0.86, 0, 0.45], [0.22, 0.16, 0.19], {}, true]],
	() => [[[-0.28, 0.02, -0.05], [0.54, 0.66, 0.48], {planes: 11}], [[0.44, 0, 0.14], [0.4, 0.44, 0.44], {planes: 10, turn: 1.2}], [[0.02, 0, 0.6], [0.28, 0.26, 0.24], {}, true], [[-0.7, 0, 0.42], [0.15, 0.12, 0.14], {}, true]],
	() => [[[0, 0.1, 0], [0.52, 1.32, 0.48], {layers: 0.3, slant: 0.2, lean: 0.12, planes: 12}], [[0.46, 0, 0.22], [0.4, 0.5, 0.34], {turn: 0.7, planes: 10}], [[-0.44, 0, 0.4], [0.27, 0.2, 0.22], {}, true]],
	(r) => [[[0, -0.04, 0], [0.92, 0.42, 0.76], {layers: 0.13, slant: 0.1, planes: 11}], ...Array.from({length: 5}, (_, i) => { const a = i * 1.3 + r(), d = 0.86 + r() * 0.35, q = 0.1 + r() * 0.1; return [[Math.cos(a) * d, 0, Math.sin(a) * d], [q * 1.2, q * 0.85, q], {turn: a}, true]; })],
];

export function rock(v, far = 0) {
	const r = mulberry32(v * 379 + 11), out = {p: [], n: [], uv: []};
	for (const [at, size, o, small] of KINDS[v](r)) {
		const own = mulberry32(Math.floor(r() * 1e9)); // uzak halinde küçük taşlar atlansa da sıradaki taş değişmesin
		if (far && small && (far === 2 || size[0] < 0.18)) continue;
		stone(out, own, at, size, o, small ? [2, 0, 0][far] : [6, 2, 1][far]);
	}
	const g = new THREE.BufferGeometry();
	for (const [k, a, s] of [['position', out.p, 3], ['normal', out.n, 3], ['uv', out.uv, 2]]) g.setAttribute(k, new THREE.Float32BufferAttribute(a, s));
	return new THREE.Group().add(new THREE.Mesh(g, MATS.rockS));
}
