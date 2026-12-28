// PNG yazıcı (yalnızca Node: zlib) ve çizilen dokuların Godot içe aktarma ayarı; make_leaves.mjs, make_grass.mjs ve make_water.mjs kullanır.
import { deflateSync, crc32 } from 'node:zlib';

// data: satır satır pikseller, channels: 3 (RGB) ya da 4 (RGBA)
export function png(data, channels, width, height) {
	const raw = Buffer.alloc(height * (width * channels + 1));
	for (let y = 0; y < height; y++) data.copy(raw, y * (width * channels + 1) + 1, y * width * channels, (y + 1) * width * channels);
	const chunk = (type, body) => { const b = Buffer.alloc(12 + body.length); b.writeUInt32BE(body.length, 0); b.write(type, 4, 'latin1'); body.copy(b, 8); b.writeUInt32BE(crc32(b.subarray(4, 8 + body.length)), 8 + body.length); return b; };
	const head = Buffer.alloc(13); head.writeUInt32BE(width, 0); head.writeUInt32BE(height, 4); head[8] = 8; head[9] = channels === 4 ? 6 : 2;
	return Buffer.concat([Buffer.from([137, 80, 78, 71, 13, 10, 26, 10]), chunk('IHDR', head), chunk('IDAT', deflateSync(raw, { level: 6 })), chunk('IEND', Buffer.alloc(0))]);
}

// GPU sıkıştırması (VRAM) + mipmap; Godot dosyanın geri kalanını ilk içe aktarmada kendisi doldurur
export const IMPORT = ['[remap]', '', 'importer="texture"', 'type="CompressedTexture2D"', '', '[params]', '',
	'compress/mode=2', 'compress/high_quality=false', 'compress/normal_map=2', 'mipmaps/generate=true', 'detect_3d/compress_to=0', ''].join('\n');
