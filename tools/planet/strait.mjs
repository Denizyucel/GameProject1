// Boğaz: Son Işık Feneri ile Sisli Koy Feneri'nin önündeki su, Sisli Koy'un ~100 m açığında 1 m'ye kadar daralıyordu; 2 m enindeki kayık geçemiyordu
// (oyuncu onu kendisi sürüyor: planet_sail.gd). Bu noktaların çevresini derinleştirir. En son çağrılır (build_planet.mjs), başka yere dokunmaz.
import {H, Ty, GI, forVerts, setT, vnorm} from './planet_core.mjs';

const LINE = [[-0.02125, -0.86583, 0.49989], [-0.01410, -0.86182, 0.50702], [-0.01055, -0.85978, 0.51056], [-0.00700, -0.85560, 0.51759], [-0.00698, -0.85347, 0.52109], [-0.01045, -0.85131, 0.52456], [-0.01732, -0.84691, 0.53146], [-0.02413, -0.84241, 0.53829], [-0.03086, -0.83783, 0.54507], [-0.03751, -0.83315, 0.55178]];
const DEEP = -2.4; // m
const HALF = 12; // bu kadar yarı eni bütünüyle derin (m)
const EDGE = 11; // sonra kıyıya yumuşakça çıkar (m)
const STEPS = 6;

export function openStrait() {
  const near = new Map(); // köşe → çizgiye uzaklığı
  for (let i = 0; i < LINE.length - 1; i++) for (let s = 0; s <= STEPS; s++) {
    const p = vnorm(LINE[i].map((x, k) => x + (LINE[i + 1][k] - x) * s / STEPS));
    forVerts(p, HALF + EDGE, (f, ix, dist) => { const key = f * 1e6 + ix; near.set(key, Math.min(near.get(key) ?? 1e9, dist)); });
  }
  let lowered = 0;
  for (const [key, dist] of near) {
    const f = Math.floor(key / 1e6), ix = key % 1e6, t = Math.min(Math.max((dist - HALF) / EDGE, 0), 1), soft = t * t * (3 - 2 * t);
    const want = DEEP + (H[f][ix] - DEEP) * soft;
    if (want >= H[f][ix]) continue;
    H[f][ix] = want;
    if (want < .3) setT(f, ix, GI.s); // dibi ve kıyısı kum
    lowered++;
  }
  return lowered;
}
