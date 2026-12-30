# make_desk.py'nin EXR katmanlarını oyunun okuduğu resimlere çevirir (kumlanmayı siler, ışığı ekrana sıkıştırır).
#   python3 tools/textures/make_desk_images.py <EXR klasörü> [çıktı = godot/planet/harita]     (pip install OpenEXR pyoidn pillow numpy)
# masa.jpg: arka plan. halka.png: yatay halka ve kutup başlığı (saydam). isik.png: 2 x 2 kare, küreye düşen ışık (üst: halkasız, halkalı) ve
# cilanın parıltısı (alt). Ekrana sıkıştırma (tone) planet_map.gdshader'daki tone() ile aynı: küre ile masa aynı ışıkta dursun.
import os, sys
import numpy as np
import OpenEXR, pyoidn
from PIL import Image

SRC, OUT = sys.argv[1], sys.argv[2] if len(sys.argv) > 2 else 'godot/planet/harita'
SHOULDER, GAIN = 4.0, 1.25

def load(name):
    with OpenEXR.File(os.path.join(SRC, name + '.exr'), separate_channels=True) as f:
        ch = {k: v.pixels.astype(np.float32) for k, v in f.channels().items()}
    pick = lambda part, axes: np.ascontiguousarray(np.stack([next(v for k, v in ch.items() if part + '.' + a in k) for a in axes], -1))
    return pick('Combined', 'RGB'), pick('Combined', 'A')[..., 0], pick('Denoising Albedo', 'RGB'), pick('Denoising Normal', 'XYZ')

def clean(color, albedo, normal):
    return np.maximum(pyoidn.denoise(np.maximum(color, 0), np.clip(albedo, 0, 1), np.clip(normal, -1, 1), hdr=True), 0)

def srgb(c): c = np.clip(c, 0, 1); return np.where(c < 0.0031308, c * 12.92, 1.055 * c ** (1 / 2.4) - 0.055)
def tone(c): return srgb(c * (1 + c / SHOULDER ** 2) / (1 + c) * GAIN)
def picture(c): return Image.fromarray((np.clip(c, 0, 1) * 255 + 0.5).astype(np.uint8))

os.makedirs(OUT, exist_ok=True)
if os.path.exists(os.path.join(SRC, 'masa.exr')):
    color, _, albedo, normal = load('masa')
    picture(tone(clean(color, albedo, normal))).save(os.path.join(OUT, 'masa.jpg'), quality=92, subsampling=0)
if os.path.exists(os.path.join(SRC, 'halka.exr')):
    color, alpha, albedo, normal = load('halka')
    solid = clean(color, albedo, normal)
    alpha = np.clip(pyoidn.denoise(np.repeat(alpha[..., None], 3, -1).copy(), hdr=False)[..., 0], 0, 1) # bulanık kenarı da kumlu
    solid /= np.maximum(alpha, 1e-3)[..., None]
    solid[alpha < 0.02] = np.array([0.12, 0.08, 0.04])
    picture(np.dstack([tone(solid), alpha])).save(os.path.join(OUT, 'halka.png'), optimize=True)
if os.path.exists(os.path.join(SRC, 'isik_beyaz_0.exr')):
    tiles = [[clean(*[load('isik_%s_%d' % (kind, ring))[i] for i in (0, 2, 3)]) for ring in (0, 1)] for kind in ('beyaz', 'cila')]
    sheet = np.vstack([np.hstack([t / 0.8 for t in tiles[0]]), np.hstack(tiles[1])])
    print('ışık: en çok %.2f, parıltı en çok %.2f' % (sheet[:len(sheet) // 2].max(), sheet[len(sheet) // 2:].max()))
    picture(srgb(sheet / 4.0)).save(os.path.join(OUT, 'isik.png'), optimize=True) # 0..4 arası ışık
for name in sorted(os.listdir(OUT)):
    if name.endswith(('.jpg', '.png')): print(name, '%.1f MB' % (os.path.getsize(os.path.join(OUT, name)) / 1e6))
