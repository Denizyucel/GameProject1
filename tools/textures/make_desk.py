# Dünya haritasının (M) masası: pirinç ayaklı küre, ahşap kaide, kitaplar, dürbün, mum. Blender 4 ile bir kez çizilir; küreyi oyun çizer
# (planet_map.gdshader: döner, haritası mürekkep dokusundan). Sonuçlar Git'te: godot/planet/harita/. Yalnızca görünüşü değiştirmek için çalıştır:
#   blender -b -P tools/textures/make_desk.py -- <model klasörü> <çıktı klasörü> [örnek = 72] [ölçek = 100] [katmanlar = masa,halka,isik]
#   python3 tools/textures/make_desk_images.py <çıktı klasörü>     (EXR → masa.jpg, halka.png, isik.png; pip install OpenEXR pyoidn pillow)
# Model klasörü boşsa şamdan ve ahşap Poly Haven'dan indirilir (hepsi CC0). Ölçü: kürenin yarıçapı 1, ortası (0, 0, 0).
# Katmanlar: masa (arka plan; yatay halka yok), halka (yatay halka ve kutup başlığı; küre önünü kesmez: yakınlaşınca oyun siler),
# isik (küreye düşen ışık ve cilanın parıltısı; halkalı ve halkasız).
import bpy, bmesh, json, math, os, sys, urllib.request
from mathutils import Matrix, Vector

args = sys.argv[sys.argv.index('--') + 1:]
ASSETS, OUT = os.path.abspath(args[0]), os.path.abspath(args[1])
SAMPLES = int(args[2]) if len(args) > 2 else 72
SCALE = int(args[3]) if len(args) > 3 else 100
LAYERS = (args[4] if len(args) > 4 else 'masa,halka,isik').split(',')

# Resmin çerçevesi, kürenin yarıçapı cinsinden (planet_map.gd DESK ile aynı): sol, sağ, üst, alt
LEFT, RIGHT, TOP, BOTTOM = -6.0, 6.0, 1.7, -3.5
PX = 300 # kürenin yarıçapı kaç piksel
DISTANCE = 18.0 # kameranın uzaklığı
LOOK_DOWN = 14.0 # derece
TABLE = -2.95

# --- Poly Haven (CC0)
def fetch(name, kind, res='2k'):
    folder = os.path.join(ASSETS, name)
    if os.path.isdir(folder) or os.path.exists(folder + '.hdr'):
        return
    get = lambda url: urllib.request.urlopen(urllib.request.Request(url, headers={'User-Agent': 'generic-client'}), timeout=60).read()
    files, jobs = json.loads(get('https://api.polyhaven.com/files/' + name)), []
    if kind == 'model':
        model = files['gltf'][res]['gltf']
        jobs = [(model['url'], name + '/' + name + '.gltf')] + [(i['url'], name + '/' + p) for p, i in model['include'].items()]
    elif kind == 'texture':
        jobs = [(files[m]['4k']['jpg']['url'], '%s/%s.jpg' % (name, n)) for m, n in (('Diffuse', 'color'), ('nor_gl', 'normal'), ('Rough', 'rough'))]
    else:
        jobs = [(files['hdri'][res]['hdr']['url'], name + '.hdr')]
    for url, path in jobs:
        path = os.path.join(ASSETS, path)
        os.makedirs(os.path.dirname(path), exist_ok=True)
        open(path, 'wb').write(get(url))

for name, kind in (('brass_candleholders', 'model'), ('dark_wood', 'texture'),
        ('rosewood_veneer1', 'texture'), ('brown_photostudio_02', 'hdri')):
    fetch(name, kind)

bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene

# --- malzemeler
def material(name, color=(0.8, 0.8, 0.8), metal=0.0, rough=0.5, coat=0.0):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    b = m.node_tree.nodes['Principled BSDF']
    b.inputs['Base Color'].default_value = (*color, 1)
    b.inputs['Metallic'].default_value = metal
    b.inputs['Roughness'].default_value = rough
    b.inputs['Coat Weight'].default_value = coat
    b.inputs['Coat Roughness'].default_value = 0.12
    return m

def worn(m, scale, low, high, tint, bump): # elle dövülmüş eski metal: pürüz ve renk yer yer değişir
    t, b = m.node_tree, m.node_tree.nodes['Principled BSDF']
    at, noise, ramp, mix, small, b2 = (t.nodes.new('ShaderNode' + k) for k in ('TexCoord', 'TexNoise', 'MapRange', 'MixRGB', 'TexNoise', 'Bump'))
    noise.inputs['Scale'].default_value, noise.inputs['Detail'].default_value = scale, 6
    small.inputs['Scale'].default_value, small.inputs['Detail'].default_value = scale * 9, 3
    ramp.inputs['From Min'].default_value, ramp.inputs['From Max'].default_value = 0.35, 0.68
    ramp.inputs['To Min'].default_value, ramp.inputs['To Max'].default_value = low, high
    mix.inputs[1].default_value, mix.inputs[2].default_value = b.inputs['Base Color'].default_value, (*tint, 1)
    b2.inputs['Strength'].default_value = bump
    b2.inputs['Distance'].default_value = 0.01
    t.links.new(at.outputs['Object'], noise.inputs['Vector']); t.links.new(at.outputs['Object'], small.inputs['Vector'])
    t.links.new(noise.outputs['Fac'], ramp.inputs['Value']); t.links.new(ramp.outputs['Result'], b.inputs['Roughness'])
    t.links.new(noise.outputs['Fac'], mix.inputs[0]); t.links.new(mix.outputs[0], b.inputs['Base Color'])
    t.links.new(small.outputs['Fac'], b2.inputs['Height']); t.links.new(b2.outputs['Normal'], b.inputs['Normal'])
    return m

def wood(name, folder, repeat, tone, coat, coords='Object', turn=0.0):
    m = material(name, coat=coat)
    t, b = m.node_tree, m.node_tree.nodes['Principled BSDF']
    at, move = t.nodes.new('ShaderNodeTexCoord'), t.nodes.new('ShaderNodeMapping')
    move.inputs['Scale'].default_value = (repeat, repeat, repeat)
    move.inputs['Rotation'].default_value = (0, 0, turn)
    t.links.new(at.outputs[coords], move.inputs['Vector'])
    out = {}
    for part in ('color', 'normal', 'rough'):
        i = t.nodes.new('ShaderNodeTexImage')
        i.image = bpy.data.images.load(os.path.join(ASSETS, folder, part + '.jpg'))
        i.projection, i.projection_blend = 'BOX', 0.25
        if part != 'color':
            i.image.colorspace_settings.name = 'Non-Color'
        t.links.new(move.outputs['Vector'], i.inputs['Vector'])
        out[part] = i.outputs['Color']
    mix = t.nodes.new('ShaderNodeMixRGB')
    mix.blend_type, mix.inputs[0].default_value, mix.inputs[2].default_value = 'MULTIPLY', 1.0, (*tone, 1)
    t.links.new(out['color'], mix.inputs[1]); t.links.new(mix.outputs[0], b.inputs['Base Color'])
    t.links.new(out['rough'], b.inputs['Roughness'])
    n = t.nodes.new('ShaderNodeNormalMap'); n.inputs['Strength'].default_value = 0.5
    t.links.new(out['normal'], n.inputs['Color']); t.links.new(n.outputs['Normal'], b.inputs['Normal'])
    return m

BRASS = worn(material('pirinc', (0.60, 0.43, 0.20), 1.0), 2.6, 0.2, 0.46, (0.33, 0.21, 0.09), 0.12)
DARK = worn(material('koyu', (0.16, 0.1, 0.05), 1.0), 4, 0.3, 0.55, (0.07, 0.045, 0.03), 0.1)
BASE = wood('kaide', 'rosewood_veneer1', 0.35, (0.55, 0.33, 0.24), 0.75)
TOP_WOOD = wood('masa', 'dark_wood', 0.11, (0.56, 0.5, 0.42), 0.15, turn=math.pi / 2)
LEATHER = material('deri', (0.018, 0.014, 0.013), 0, 0.5, 0.2)
PAPER = material('kure', (0.66, 0.42, 0.17), 0, 0.5, 0.6)

# --- şekiller
def finish(o, mat, smooth=True, bevel=0.0):
    o.data.materials.clear(); o.data.materials.append(mat)
    if bevel:
        b = o.modifiers.new('pah', 'BEVEL'); b.width, b.segments, b.limit_method = bevel, 3, 'ANGLE'
    if smooth:
        for p in o.data.polygons: p.use_smooth = True
        o.data.use_auto_smooth, o.data.auto_smooth_angle = True, math.radians(40)
    return o

def add(name, mesh):
    o = bpy.data.objects.new(name, mesh); scene.collection.objects.link(o); return o

def lathe(name, profile, mat, at=(0, 0, 0), axis=None, n=128): # profil [(yarıçap, yükseklik), ...] ekseninin çevresinde döner
    bm = bmesh.new(); rows = []
    for r, z in profile:
        rows.append([bm.verts.new((r * math.cos(a * 2 * math.pi / n), r * math.sin(a * 2 * math.pi / n), z)) for a in range(n)])
    for a, b in zip(rows, rows[1:]):
        for i in range(n): bm.faces.new((a[i], a[(i + 1) % n], b[(i + 1) % n], b[i]))
    bm.faces.new(list(reversed(rows[0]))); bm.faces.new(rows[-1])
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5); bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new(name); bm.to_mesh(mesh)
    o = add(name, mesh); o.location = at
    if axis is not None: o.rotation_mode = 'QUATERNION'; o.rotation_quaternion = Vector((0, 0, 1)).rotation_difference(Vector(axis))
    return finish(o, mat)

def band(name, inner, outer, thick, normal, mat, n=256): # yassı halka
    p, e = [], 0.012
    p = [(inner, -thick / 2 + e), (inner + e, -thick / 2), (outer - e, -thick / 2), (outer, -thick / 2 + e), (outer, thick / 2 - e), (outer - e, thick / 2), (inner + e, thick / 2), (inner, thick / 2 - e)]
    bm = bmesh.new(); rows = [[bm.verts.new((r * math.cos(a * 2 * math.pi / n), r * math.sin(a * 2 * math.pi / n), z)) for a in range(n)] for r, z in p]
    for a, b in zip(rows, rows[1:] + rows[:1]):
        for i in range(n): bm.faces.new((a[i], a[(i + 1) % n], b[(i + 1) % n], b[i]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new(name); bm.to_mesh(mesh)
    o = add(name, mesh); o.rotation_mode = 'QUATERNION'; o.rotation_quaternion = Vector((0, 0, 1)).rotation_difference(normal)
    return finish(o, mat)

def sweep(name, path, wide, thick, side, mat): # yassı çubuk: yol boyunca dikdörtgen kesit
    bm = bmesh.new(); rows = []
    for i, p in enumerate(path):
        d = (path[min(i + 1, len(path) - 1)] - path[max(i - 1, 0)]).normalized(); up = side.cross(d).normalized()
        rows.append([bm.verts.new(p + side * (wide / 2 * a) + up * (thick / 2 * b)) for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1))])
    for a, b in zip(rows, rows[1:]):
        for i in range(4): bm.faces.new((a[i], a[(i + 1) % 4], b[(i + 1) % 4], b[i]))
    bm.faces.new(rows[0]); bm.faces.new(rows[-1]); bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new(name); bm.to_mesh(mesh)
    return finish(add(name, mesh), mat, bevel=0.012)

# --- kameranın yönleri
d = math.radians(LOOK_DOWN)
TOWARD, X, UP = Vector((0, -math.cos(d), math.sin(d))), Vector((1, 0, 0)), Vector((0, math.sin(d), math.cos(d)))
def seen(roll, lean): # ekranda sola roll, kameraya lean derece yatık yön
    a, b = math.radians(roll), math.radians(lean)
    return (X * (-math.sin(a) * math.cos(b)) + UP * (math.cos(a) * math.cos(b)) + TOWARD * math.sin(b)).normalized()
POLE = seen(20, 12) # planet_map.gd DESK_POLE ile aynı

# --- küre ve ayağı
bpy.ops.mesh.primitive_uv_sphere_add(segments=256, ring_count=128, radius=1)
globe = finish(bpy.context.object, PAPER)
across = (X - POLE * X.dot(POLE)).normalized(); deep = POLE.cross(across)
turn = math.radians(20)
flat = POLE.cross(across * math.cos(turn) + deep * math.sin(turn)).normalized()
band('boylam', 1.085, 1.2, 0.085, flat, BRASS)
ring_parts = [band('ufuk', 1.05, 1.29, 0.045, seen(17, 31), BRASS)]
for r in (1.09, 1.25): ring_parts.append(band('ufuk_cizgi', r - 0.006, r + 0.006, 0.052, seen(17, 31), DARK))
ring_parts.append(lathe('baslik', [(0, 0.985), (0.2, 0.985), (0.19, 1.0), (0.12, 1.012), (0.085, 1.03), (0.075, 1.05), (0.06, 1.055), (0.06, 1.1)], BRASS, axis=POLE))
lathe('topuz', [(0, 1.17), (0.085, 1.17), (0.085, 1.21), (0.05, 1.225), (0.05, 1.26), (0.075, 1.275), (0.045, 1.3)] + [(0.105 * math.sin(a), 1.385 - 0.105 * math.cos(a)) for a in [0.45 + i * (math.pi - 0.45) / 14 for i in range(15)]], BRASS, axis=POLE)
low = (Vector((0, 0, -1)) - flat * -flat.z).normalized() * 1.14 # halkanın en alt noktası: ayak buradan tutar
foot = Vector((low.x, low.y, 0))
clamp = bpy.ops.mesh.primitive_cube_add(size=1, location=low + Vector((0, 0, -0.01))); clamp = bpy.context.object
clamp.scale = (0.26, 0.2, 0.15); bpy.ops.object.transform_apply(scale=True, location=False, rotation=False); finish(clamp, BRASS, bevel=0.018)
z = low.z - 0.07
lathe('boyun', [(0, z), (0.1, z), (0.095, z - 0.06), (0.075, z - 0.12), (0.085, z - 0.2), (0.13, z - 0.28), (0.15, z - 0.31), (0.15, z - 0.34), (0.135, z - 0.355), (0.165, z - 0.37), (0.165, z - 0.43), (0.13, z - 0.45), (0.13, z - 0.56), (0, z - 0.56)], BRASS, foot)
hub, floor = z - 0.47, -2.4
for k in range(4):
    a = math.radians(45 + 90 * k + 12); out = Vector((math.cos(a), math.sin(a), 0)); side = Vector((-math.sin(a), math.cos(a), 0))
    path = [foot + Vector((0, 0, hub)) + out * 0.08] + [foot + out * (0.14 + 0.62 * math.sin(t * math.pi / 2)) + Vector((0, 0, floor + 0.05 + (hub - floor - 0.05) * math.cos(t * math.pi / 2))) for t in [i / 20 for i in range(21)]]
    sweep('kol', path, 0.13, 0.07, side, BRASS)
    at = foot + out * 0.8 + Vector((0, 0, floor))
    lathe('pabuc', [(0, 0), (0.15, 0), (0.15, 0.05), (0.135, 0.065), (0, 0.065)], BRASS, at)
    lathe('vida', [(0, 0.06), (0.055, 0.06), (0.055, 0.085), (0.035, 0.105), (0, 0.11)], DARK, at + out * 0.07)
lathe('kaide', [(0, TABLE), (1.4, TABLE), (1.43, TABLE + 0.03), (1.43, TABLE + 0.09), (1.4, TABLE + 0.13), (1.36, TABLE + 0.2), (1.28, TABLE + 0.3), (1.19, TABLE + 0.36), (1.16, TABLE + 0.37), (1.16, TABLE + 0.4), (1.18, TABLE + 0.42), (1.18, TABLE + 0.46), (1.15, TABLE + 0.5), (1.1, TABLE + 0.52), (1.08, floor - 0.02), (1.05, floor), (0, floor)], BASE, foot, n=256)
# kaidedeki pusula
at = foot + Vector((0, -0.62, floor))
lathe('pusula', [(0.24, 0), (0.29, 0), (0.29, 0.075), (0.275, 0.09), (0.25, 0.09), (0.24, 0.07), (0.24, 0)], BRASS, at)
lathe('kadran', [(0, 0.02), (0.245, 0.02), (0.245, 0.035), (0, 0.035)], material('kadran', (0.62, 0.5, 0.33), 0, 0.6), at)
for k in range(8):
    a, long = math.radians(45 * k + 14), 0.2 if k % 2 == 0 else 0.11
    mesh = bpy.data.meshes.new('ibre'); tip, wide = Vector((math.cos(a), math.sin(a), 0)) * long, Vector((-math.sin(a), math.cos(a), 0)) * 0.028
    mesh.from_pydata([(0, 0, 0.044), tuple(tip + Vector((0, 0, 0.038))), tuple(wide + Vector((0, 0, 0.038))), tuple(-wide + Vector((0, 0, 0.038)))], [], [(0, 1, 2), (0, 3, 1)])
    o = add('ibre', mesh); o.location = at; o.data.materials.append(DARK if k else material('kirmizi', (0.35, 0.03, 0.02), 0, 0.4))

# --- masa, duvar
bpy.ops.mesh.primitive_plane_add(size=60, location=(0, 8, TABLE)); finish(bpy.context.object, TOP_WOOD, smooth=False)
bpy.ops.mesh.primitive_plane_add(size=90, location=(0, 17, 0), rotation=(math.pi / 2, 0, 0)); finish(bpy.context.object, material('duvar', (0.13, 0.08, 0.05), 0, 0.95), smooth=False)

# --- kitaplar, mum, dürbün
def load(name):
    before = set(bpy.data.objects); bpy.ops.import_scene.gltf(filepath=os.path.join(ASSETS, name, name + '.gltf'))
    return [o for o in bpy.data.objects if o not in before]
def bounds(objects):
    bpy.context.view_layer.update()
    points = [o.matrix_world @ Vector(c) for o in objects if o.type == 'MESH' for c in o.bound_box]
    return Vector(map(min, zip(*points))), Vector(map(max, zip(*points)))
def settle(objects, height, at, turn): # boyunu height yap, tabanını masaya koy
    lo, hi = bounds(objects); s = height / (hi.z - lo.z); mid = (lo + hi) / 2
    m = Matrix.Translation(at) @ Matrix.Rotation(turn, 4, 'Z') @ Matrix.Scale(s, 4) @ Matrix.Translation((-mid.x, -mid.y, -lo.z))
    for o in objects:
        if o.parent is None: o.matrix_world = m @ o.matrix_world
def slab(name, outline, z0, z1, mat, bevel=0.0): # düzlemdeki şekli yukarı doğru uzat
    bm = bmesh.new(); a, b = ([bm.verts.new((x, y, z)) for x, y in outline] for z in (z0, z1))
    for i in range(len(a)): j = (i + 1) % len(a); bm.faces.new((a[i], a[j], b[j], b[i]))
    bm.faces.new(a); bm.faces.new(b); bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new(name); bm.to_mesh(mesh); return finish(add(name, mesh), mat, bevel=bevel)
GILT = material('yaldiz', (0.72, 0.48, 0.17), 1.0, 0.32)
PAGES = material('sayfa', (0.55, 0.42, 0.26), 0, 0.9)
def book(w, h, depth, color): # deri cilt: yuvarlak sırt (-y), kabartma şeritler, yaldızlı çizgiler
    skin = worn(material('cilt', color, 0, 0.42, 0.15), 3.5, 0.32, 0.6, tuple(x * 0.45 for x in color), 0.25)
    def outline(g, back=0.0): return [(-w / 2 - g, depth - back)] + [(-(w / 2 + g) * math.cos(t), -math.sin(t) * (w * 0.24 + g)) for t in [i * math.pi / 14 for i in range(15)]] + [(w / 2 + g, depth - back)]
    parts = [slab('sirt', outline(0), 0, h, skin, 0.012), slab('sayfalar', [(-w / 2 + 0.04, 0.1), (w / 2 - 0.04, 0.1), (w / 2 - 0.04, depth - 0.06), (-w / 2 + 0.04, depth - 0.06)], h - 0.06, h + 0.004, PAGES)]
    bands = [h * t for t in (0.1, 0.27, 0.44, 0.61, 0.78, 0.92)]
    for z in bands:
        parts.append(slab('serit', outline(0.03, depth - 0.1), z - 0.035, z + 0.035, skin, 0.012))
        for e in (-0.065, 0.065): parts.append(slab('yaldiz', outline(0.004, depth - 0.1), z + e - 0.008, z + e + 0.008, GILT))
    for a, b in zip(bands, bands[1:]):
        z, k, y = (a + b) / 2, min(w * 0.26, (b - a) * 0.26), -w * 0.24 - 0.004
        mesh = bpy.data.meshes.new('susleme'); mesh.from_pydata([(0, y - 0.004, z + k), (k * 0.8, y + 0.02, z), (0, y - 0.004, z - k), (-k * 0.8, y + 0.02, z)], [], [(0, 1, 2, 3)])
        o = add('susleme', mesh); o.data.materials.append(GILT); parts.append(o)
    return parts
def put(parts, m):
    for o in parts: o.matrix_world = m @ o.matrix_world
x = 3.35
for w, h, color in ((0.52, 2.95, (0.10, 0.035, 0.028)), (0.6, 3.15, (0.085, 0.05, 0.03)), (0.44, 2.8, (0.035, 0.05, 0.045)), (0.62, 3.2, (0.12, 0.045, 0.03)), (0.5, 3.0, (0.07, 0.045, 0.028)), (0.56, 3.12, (0.10, 0.032, 0.026)), (0.5, 2.9, (0.05, 0.04, 0.035))):
    put(book(w, h, 1.9, color), Matrix.Translation((x + w / 2, 3.0 + 0.12 * (h - 3), TABLE))); x += w + 0.02
z = TABLE # solda yatık iki kitap
for w, h, color, turn in ((0.5, 2.7, (0.09, 0.05, 0.03), 14), (0.4, 2.4, (0.1, 0.034, 0.028), 27)):
    put(book(w, h, 1.75, color), Matrix.Translation((-3.6, 4.3, z + w / 2)) @ Matrix.Rotation(math.radians(turn), 4, 'Z') @ Matrix.Rotation(math.radians(90), 4, 'Y') @ Matrix.Translation((0, -0.9, -h / 2))); z += w + 0.02
candles = load('brass_candleholders')
settle(candles, 3.3, Vector((-4.9, 2.6, TABLE)), math.radians(20))
FLAME = bpy.data.materials.new('alev'); FLAME.use_nodes = True
glow = FLAME.node_tree.nodes.new('ShaderNodeEmission'); glow.inputs['Color'].default_value, glow.inputs['Strength'].default_value = (1.0, 0.42, 0.1, 1), 11
FLAME.node_tree.links.new(glow.outputs[0], FLAME.node_tree.nodes['Material Output'].inputs['Surface'])
bpy.context.view_layer.update()
tips = [] # fitillerin ucu: ince uzun ayrı parçaların en üst noktası
for o in [q for q in candles if q.type == 'MESH']:
    bm = bmesh.new(); bm.from_mesh(o.data); bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-6); left = set(bm.verts)
    while left:
        stack, part = [left.pop()], []
        while stack:
            v = stack.pop(); part.append(v.co)
            for e in v.link_edges:
                q = e.other_vert(v)
                if q in left: left.remove(q); stack.append(q)
        w = [o.matrix_world @ v for v in part]; top = max(w, key=lambda v: v.z); tall = top.z - min(v.z for v in w); wide = max(v.x for v in w) - min(v.x for v in w)
        if tall > 0.25 and tall > wide * 3 and top.z > TABLE + 1.0: tips.append(top)
    bm.free()
print('MUM', len(tips), [tuple(round(x, 2) for x in t) for t in tips])
tips = [t for i, t in enumerate(tips) if all((Vector((t.x, t.y)) - Vector((q.x, q.y))).length > 0.08 for q in tips[:i])]
for t in tips:
    f = lathe('alev', [(0, 0), (0.03, 0.03), (0.042, 0.08), (0.034, 0.15), (0.014, 0.23), (0, 0.28)], FLAME, t + Vector((0, 0, -0.02)), n=16); f.visible_shadow = False
axis = Vector((0.93, -0.36, 0.0)).normalized(); start = Vector((2.35, -0.35, TABLE + 0.29))
lathe('durbun', [(0, 0), (0.2, 0), (0.24, 0.02), (0.24, 0.1), (0.2, 0.12), (0.2, 0.5), (0.215, 0.52), (0.215, 0.6), (0.235, 0.62), (0.235, 1.15), (0.25, 1.17), (0.25, 1.27), (0.265, 1.29), (0.265, 1.36)], BRASS, start, axis)
lathe('durbun_deri', [(0, 1.36), (0.262, 1.36), (0.262, 2.75), (0, 2.75)], LEATHER, start, axis)
lathe('durbun_uc', [(0, 2.75), (0.285, 2.75), (0.29, 2.78), (0.29, 3.05), (0.275, 3.08), (0, 3.08)], BRASS, start, axis)

# --- ışık: soldan sıcak pencere / mum, sağdan zayıf karşı ışık
def lamp(kind, at, energy, color, size=1.0, look=(0, 0, 0)):
    l = bpy.data.lights.new('isik', kind); l.energy, l.color = energy, color
    if kind == 'AREA': l.size = size
    else: l.shadow_soft_size = size
    o = bpy.data.objects.new('isik', l); scene.collection.objects.link(o); o.location = at
    o.rotation_euler = (Vector(look) - Vector(at)).to_track_quat('-Z', 'Y').to_euler(); return o
lamp('AREA', (-7.5, -6.5, 6.5), 1250, (1.0, 0.74, 0.46), 3.2)
lamp('AREA', (7.5, -3.0, 4.0), 160, (1.0, 0.66, 0.42), 4.0)
lamp('AREA', (2.0, 9.0, 7.0), 330, (1.0, 0.6, 0.32), 3.0)
lamp('POINT', (-7.0, 13.5, 3.6), 800, (1.0, 0.5, 0.18), 1.5) # duvardaki sıcak leke
for t in tips: lamp('POINT', t + Vector((0, 0, 0.14)), 46, (1.0, 0.5, 0.18), 0.05)
world = bpy.data.worlds.new('w'); scene.world = world; world.use_nodes = True
env = world.node_tree.nodes.new('ShaderNodeTexEnvironment'); env.image = bpy.data.images.load(os.path.join(ASSETS, 'brown_photostudio_02.hdr'))
world.node_tree.links.new(env.outputs['Color'], world.node_tree.nodes['Background'].inputs['Color'])
world.node_tree.nodes['Background'].inputs['Strength'].default_value = 0.12

# --- kamera: küre tam eksende (izdüşümü kusursuz daire), çerçeve kaydırmayla
cam = bpy.data.cameras.new('k'); eye = bpy.data.objects.new('k', cam); scene.collection.objects.link(eye); scene.camera = eye
eye.location = TOWARD * DISTANCE; eye.rotation_euler = (-TOWARD).to_track_quat('-Z', 'Y').to_euler()
edge = DISTANCE / math.sqrt(DISTANCE ** 2 - 1) # görünen kenarın yarıçapı
def frame(left, right, top, bottom, px):
    wide, high = (right - left) * edge, (top - bottom) * edge
    scene.render.resolution_x, scene.render.resolution_y, scene.render.resolution_percentage = round((right - left) * px), round((top - bottom) * px), SCALE
    size = max(wide, high)
    cam.sensor_fit, cam.sensor_width, cam.sensor_height = 'AUTO', 36, 36
    cam.lens = 36 * DISTANCE / size
    cam.shift_x, cam.shift_y = (left + right) / 2 * edge / size, (top + bottom) / 2 * edge / size
cam.dof.use_dof, cam.dof.focus_distance, cam.dof.aperture_fstop = True, DISTANCE, 0.11

scene.render.engine = 'CYCLES'
c = scene.cycles
c.samples, c.use_adaptive_sampling, c.adaptive_threshold = SAMPLES, True, 0.02
c.max_bounces, c.sample_clamp_indirect, c.caustics_reflective, c.caustics_refractive = 6, 4.0, False, False
c.use_denoising = False # kumlanmayı make_desk_images.py siler (yardımcı katmanlar: rengin ve yüzeyin kendisi)
bpy.context.view_layer.cycles.denoising_store_passes = True
scene.render.image_settings.file_format, scene.render.image_settings.color_depth = 'OPEN_EXR_MULTILAYER', '16'
scene.view_settings.view_transform = 'Standard'
def render(name):
    scene.render.filepath = os.path.join(OUT, name + '.exr'); bpy.ops.render.render(write_still=True)
def show(objects, camera): # kameraya görünür mü (gölgesi ve yansıması hep kalır)
    for o in objects: o.visible_camera = camera
solid = [o for o in scene.objects if o.type == 'MESH']
others = [o for o in solid if o not in ring_parts and o is not globe]

if 'masa' in LAYERS:
    frame(LEFT, RIGHT, TOP, BOTTOM, PX)
    for o in ring_parts: o.hide_render = True
    render('masa')
    for o in ring_parts: o.hide_render = False
if 'halka' in LAYERS:
    frame(-1.5, 1.5, 1.5, -1.5, PX * 1.6)
    show(others, False); globe.is_holdout = True; scene.render.film_transparent = True
    render('halka')
    globe.is_holdout = False; scene.render.film_transparent = False; show(others, True)
if 'isik' in LAYERS:
    frame(-1.0, 1.0, 1.0, -1.0, 256)
    show(others + ring_parts, False)
    white = material('beyaz', (0.8, 0.8, 0.8), 0, 1.0); white.node_tree.nodes['Principled BSDF'].inputs['Specular IOR Level'].default_value = 0
    varnish = material('cila', (0, 0, 0), 0, 0.3, 0.0)
    for ring in (0, 1):
        for o in ring_parts: o.hide_render = not ring
        for name, m in (('beyaz', white), ('cila', varnish)):
            globe.data.materials.clear(); globe.data.materials.append(m)
            render('isik_%s_%d' % (name, ring))
