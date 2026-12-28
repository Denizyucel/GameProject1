// Hikâyenin iki yolu (editörün gezegeninde yoktu): Sessizlik Manastırı → Son Işık Feneri (Act I) ve Sisli Koy Feneri → Nettlecombe (Act II). Zemine
// toprak yol boyar; at yalnızca yolda hızlı gider ve yolun yakınında çağrılır (planet_ride.gd). Yerler rotaya göre: along: ilk yerin
// ortasından metre, side: sağa metre (PlanetStory.route_spot'un aynısı). Yerleşimlerden sonra çağrılır (build_planet.mjs ve build_decor.mjs).
import {R, H, Ty, GI, PAVED, regions, forVerts, setT, vnorm, vadd, vsc, vdot} from './planet_core.mjs';

const HALF = 3.6; // yarı genişliği (m)
// [nereden, nereye, yolun geçtiği noktalar [along, side]]; noktaların arası yumuşak bir eğridir
const ROADS = [
  ['Sessizlik Manastırı', 'Son Işık Feneri', [[13, 11], [32, 10], [58, 3], [90, -2], [122, 2], [156, 2], [186, 0], [204, 0]]],
  ['Sisli Koy Feneri', 'Nettlecombe', [[16, 0], [44, 5], [80, 0]]],
];

const cross = (a, b) => [a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0]];
let lines = null;
function build() {
  if (lines) return lines;
  return lines = ROADS.map(([from, to, points]) => {
    const a = vnorm(regions.find(q => q.n === from).d), b = vnorm(regions.find(q => q.n === to).d), n = vnorm(cross(a, b)), ahead = cross(n, a), list = [];
    for (let i = 0; i < points.length - 1; i++) { // Catmull-Rom: eğri her noktadan geçer
      const [p0, p1, p2, p3] = [points[i - 1] ?? points[i], points[i], points[i + 1], points[i + 2] ?? points[i + 1]], steps = Math.ceil(Math.hypot(p2[0] - p1[0], p2[1] - p1[1]) / 2);
      for (let s = 0; s <= steps; s++) { const t = s / steps; list.push([0, 1].map(k => .5 * (2 * p1[k] + (p2[k] - p0[k]) * t + (2 * p0[k] - 5 * p1[k] + 4 * p2[k] - p3[k]) * t * t + (3 * p1[k] - p0[k] - 3 * p2[k] + p3[k]) * t ** 3))); }
    }
    return {n, a, ahead, points: list.map(([al, si]) => vnorm(vadd(vsc(vnorm(vadd(vsc(a, Math.cos(al / R)), vsc(ahead, Math.sin(al / R)))), R), vsc(n, -si))))};
  });
}

export function placeRoads() {
  lines = null;
  let painted = 0;
  for (const {points} of build()) for (const p of points) forVerts(p, HALF, (f, ix) => { if (H[f][ix] > .5 && !PAVED.has(Ty[f][ix]) && ![GI.s, GI.r].includes(Ty[f][ix])) { setT(f, ix, GI.d); painted++; } });
  return {vertices: painted, meters: build().map(l => l.points.length * 2)};
}

// Ağaç, çalı ve kaya dikilmeyecek yer mi (yolun üstü ve hemen kenarı)
export function onRoad(d) {
  return build().some(({points}) => points.some(p => vdot(p, d) > Math.cos((HALF + 1) / R)));
}
