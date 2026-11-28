// Tarayıcının <canvas> 2D çiziminin küçük bir taklidi: editör dokularını (tuğla, taş, kayrak, yaprak kartları, kabuk)
// Node'da, editördeki aynı çizim komutlarıyla üretmek için. Yalnızca editörün kullandığı komutlar var:
// fillRect, clearRect, beginPath, moveTo, lineTo, quadraticCurveTo, arc, rect, closePath, fill, stroke,
// save/restore, translate, rotate. Kenarlar 4 x 4 alt örnekle yumuşatılır. Sonuç PNG olarak yazılır (encodePNG).
// (Node'da gerçek bir canvas paketi kurulmadı; editörün dokuları bu birkaç komutla çiziliyor.)
import {deflateSync, crc32} from 'node:zlib';

function parseColor(s) {
	s = String(s).trim();
	if (s[0] === '#') {
		const h = s.length === 4 ? s.slice(1).split('').map(c => c + c).join('') : s.slice(1);
		return [parseInt(h.slice(0, 2), 16), parseInt(h.slice(2, 4), 16), parseInt(h.slice(4, 6), 16), 1];
	}
	const m = s.match(/rgba?\(([^)]*)\)/);
	if (m) {
		const p = m[1].split(',').map(Number);
		return [p[0], p[1], p[2], p.length > 3 ? p[3] : 1];
	}
	return [0, 0, 0, 1];
}

class Context2D {
	constructor(canvas) {
		this.canvas = canvas;
		this.fillStyle = '#000';
		this.strokeStyle = '#000';
		this.lineWidth = 1;
		this.lineCap = 'butt';
		this.m = [1, 0, 0, 1, 0, 0];
		this.stack = [];
		this.paths = [];
		this.current = null;
	}
	save() { this.stack.push({m: [...this.m], fillStyle: this.fillStyle, strokeStyle: this.strokeStyle, lineWidth: this.lineWidth, lineCap: this.lineCap}); }
	restore() { const s = this.stack.pop(); if (s) Object.assign(this, s); }
	translate(x, y) { const m = this.m; m[4] += m[0] * x + m[2] * y; m[5] += m[1] * x + m[3] * y; }
	rotate(a) {
		const c = Math.cos(a), s = Math.sin(a), m = this.m;
		const [a0, b0, c0, d0] = m;
		m[0] = a0 * c + c0 * s; m[1] = b0 * c + d0 * s; m[2] = -a0 * s + c0 * c; m[3] = -b0 * s + d0 * c;
	}
	tf(x, y) { const m = this.m; return [m[0] * x + m[2] * y + m[4], m[1] * x + m[3] * y + m[5]]; }
	beginPath() { this.paths = []; this.current = null; }
	moveTo(x, y) { this.current = [this.tf(x, y)]; this.paths.push(this.current); }
	lineTo(x, y) { if (!this.current) return this.moveTo(x, y); this.current.push(this.tf(x, y)); }
	closePath() { if (this.current && this.current.length) { this.current.closed = true; const p = this.current[0]; this.current = [p]; this.paths.push(this.current); } }
	quadraticCurveTo(cx, cy, x, y) {
		if (!this.current) this.moveTo(cx, cy);
		const p0 = this.current[this.current.length - 1], c = this.tf(cx, cy), p1 = this.tf(x, y);
		for (let i = 1; i <= 12; i++) {
			const t = i / 12, u = 1 - t;
			this.current.push([u * u * p0[0] + 2 * u * t * c[0] + t * t * p1[0], u * u * p0[1] + 2 * u * t * c[1] + t * t * p1[1]]);
		}
	}
	arc(x, y, r, a0, a1, ccw = false) {
		let span = a1 - a0;
		if (!ccw) { while (span < 0) span += Math.PI * 2; if (a1 - a0 >= Math.PI * 2) span = Math.PI * 2; }
		else { while (span > 0) span -= Math.PI * 2; if (a0 - a1 >= Math.PI * 2) span = -Math.PI * 2; }
		const n = Math.max(8, Math.ceil(Math.abs(span) * r / 2));
		for (let i = 0; i <= n; i++) {
			const a = a0 + span * i / n;
			this.lineTo(x + Math.cos(a) * r, y + Math.sin(a) * r);
		}
	}
	rect(x, y, w, h) { this.moveTo(x, y); this.lineTo(x + w, y); this.lineTo(x + w, y + h); this.lineTo(x, y + h); this.closePath(); }
	fillRect(x, y, w, h) { const saved = [this.paths, this.current]; this.beginPath(); this.rect(x, y, w, h); this.fill(); [this.paths, this.current] = saved; }
	clearRect(x, y, w, h) {
		const {width, data} = this.canvas;
		for (let j = Math.max(0, Math.floor(y)); j < Math.min(this.canvas.height, Math.ceil(y + h)); j++)
			for (let i = Math.max(0, Math.floor(x)); i < Math.min(width, Math.ceil(x + w)); i++) data.fill(0, (j * width + i) * 4, (j * width + i) * 4 + 4);
	}
	fill() { this.raster(this.paths.filter(p => p.length > 2), parseColor(this.fillStyle)); }
	stroke() {
		const half = this.lineWidth / 2, polys = [];
		const circle = (p) => { const c = []; for (let i = 0; i < 12; i++) { const a = i / 12 * Math.PI * 2; c.push([p[0] + Math.cos(a) * half, p[1] + Math.sin(a) * half]); } polys.push(c); };
		for (const path of this.paths) {
			for (let i = 1; i < path.length; i++) {
				const a = path[i - 1], b = path[i], dx = b[0] - a[0], dy = b[1] - a[1], len = Math.hypot(dx, dy);
				if (len < 1e-6) continue;
				const nx = -dy / len * half, ny = dx / len * half;
				polys.push([[a[0] + nx, a[1] + ny], [b[0] + nx, b[1] + ny], [b[0] - nx, b[1] - ny], [a[0] - nx, a[1] - ny]]);
				circle(b); // birleşim yerleri boşluk bırakmasın
			}
			if (this.lineCap === 'round' && path.length > 1) circle(path[0]);
		}
		// Hepsi aynı yöne dönsün: sıfırdan farklı sarım kuralıyla birleşimleri (üst üste binenler) tek sefer boyanır
		for (const p of polys) { let area = 0; for (let i = 0; i < p.length; i++) { const q = p[i], r = p[(i + 1) % p.length]; area += q[0] * r[1] - r[0] * q[1]; } if (area < 0) p.reverse(); }
		this.raster(polys, parseColor(this.strokeStyle));
	}
	// Sıfırdan farklı sarım kuralıyla çokgen doldurma, piksel başına 4 x 4 örnek
	raster(polys, color) {
		if (!polys.length) return;
		const {width, height, data} = this.canvas, S = 4;
		let y0 = Infinity, y1 = -Infinity, x0 = Infinity, x1 = -Infinity;
		const edges = [];
		for (const p of polys) for (let i = 0; i < p.length; i++) {
			const a = p[i], b = p[(i + 1) % p.length];
			y0 = Math.min(y0, a[1]); y1 = Math.max(y1, a[1]); x0 = Math.min(x0, a[0]); x1 = Math.max(x1, a[0]);
			if (a[1] !== b[1]) edges.push(a[1] < b[1] ? [a[0], a[1], b[0], b[1], 1] : [b[0], b[1], a[0], a[1], -1]);
		}
		const py0 = Math.max(0, Math.floor(y0)), py1 = Math.min(height - 1, Math.ceil(y1));
		const px0 = Math.max(0, Math.floor(x0)), px1 = Math.min(width - 1, Math.ceil(x1));
		if (py0 > py1 || px0 > px1) return;
		const w = px1 - px0 + 1, cover = new Float32Array(w);
		for (let py = py0; py <= py1; py++) {
			cover.fill(0);
			for (let sy = 0; sy < S; sy++) {
				const y = py + (sy + 0.5) / S, xs = [];
				for (const e of edges) if (y >= e[1] && y < e[3]) xs.push([e[0] + (y - e[1]) * (e[2] - e[0]) / (e[3] - e[1]), e[4]]);
				if (!xs.length) continue;
				xs.sort((a, b) => a[0] - b[0]);
				let wind = 0;
				for (let k = 0; k < xs.length - 1; k++) {
					wind += xs[k][1];
					if (wind === 0) continue;
					const xa = xs[k][0], xb = xs[k + 1][0];
					for (let sx = Math.max(0, Math.floor((xa - px0) * S - 0.5)); sx < w * S; sx++) {
						const x = px0 + (sx + 0.5) / S;
						if (x >= xb) break;
						if (x >= xa) cover[sx >> 2] += 1 / (S * S);
					}
				}
			}
			for (let i = 0; i < w; i++) {
				if (cover[i] <= 0) continue;
				const a = Math.min(1, cover[i]) * color[3], o = (py * width + px0 + i) * 4;
				const da = data[o + 3] / 255, oa = a + da * (1 - a);
				if (oa <= 0) continue;
				for (let c = 0; c < 3; c++) data[o + c] = Math.round((color[c] * a + data[o + c] * da * (1 - a)) / oa);
				data[o + 3] = Math.round(oa * 255);
			}
		}
	}
}

export class MiniCanvas {
	constructor() { this._w = 0; this._h = 0; this.data = new Uint8ClampedArray(0); }
	get width() { return this._w; }
	set width(v) { this._w = v; this.data = new Uint8ClampedArray(this._w * this._h * 4); }
	get height() { return this._h; }
	set height(v) { this._h = v; this.data = new Uint8ClampedArray(this._w * this._h * 4); }
	getContext() { return this.ctx || (this.ctx = new Context2D(this)); }
}

// RGBA görüntüyü PNG baytlarına çevir
export function encodePNG(canvas) {
	const {width, height, data} = canvas;
	const raw = Buffer.alloc((width * 4 + 1) * height);
	for (let y = 0; y < height; y++) {
		raw[y * (width * 4 + 1)] = 0;
		Buffer.from(data.buffer, data.byteOffset + y * width * 4, width * 4).copy(raw, y * (width * 4 + 1) + 1);
	}
	const chunk = (type, body) => {
		const len = Buffer.alloc(4); len.writeUInt32BE(body.length);
		const tb = Buffer.concat([Buffer.from(type, 'ascii'), body]);
		const crc = Buffer.alloc(4); crc.writeUInt32BE(crc32(tb) >>> 0);
		return Buffer.concat([len, tb, crc]);
	};
	const ihdr = Buffer.alloc(13);
	ihdr.writeUInt32BE(width, 0); ihdr.writeUInt32BE(height, 4); ihdr[8] = 8; ihdr[9] = 6;
	return Buffer.concat([Buffer.from([137, 80, 78, 71, 13, 10, 26, 10]), chunk('IHDR', ihdr), chunk('IDAT', deflateSync(raw)), chunk('IEND', Buffer.alloc(0))]);
}
