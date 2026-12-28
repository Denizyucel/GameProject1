# X'in pelerini gerçek kumaş gibi: omuzlarından asılı, gerisi ağırlığıyla sarkar; sırtına, bacaklarına ve yere değince üstüne serilir. (Modelde
# pelerin bacak kemiklerine bağlı: diz çökünce arkada tahta gibi dik kalıyordu.)
# Nasıl: pelerinin yerine COLUMNS x ROWS noktalı seyrek bir ağ düşer; her karede noktalar yerçekimiyle ilerler, sonra aralarındaki uzaklıklar
# eski boyuna çekilir (PBD, "position based dynamics": hızı değil yeri düzelten kumaş hesabı). Modelin asıl pelerini, kıvrımlarıyla birlikte bu ağın
# üstüne oturtulur (planet_cape.gdshaderinc). Kare başına ~1-2 ms işlemci.
# Kullanımı: PlanetCape.new(skin, yüzey, malzeme), iskeletin altına değil sahneye eklenir; space verilir (yukarısı +y olan sabit çerçeve), reset().

class_name PlanetCape
extends MeshInstance3D

const COLUMNS := 9
const ROWS := 17
const PINNED := 2 # üstteki bu kadar sıra omuzlarla gider (ilki tam, ikincisi yarı)
const GRAVITY := 9.8
const DRAG := 0.985 # her adımda kalan hız
const PASSES := 6 # uzunluk düzeltme turu
const STEP := 1.0 / 60.0
const SHEAR := 0.5 # çaprazların sertliği
const BEND := 0.16 # kıvrılmaya direnci
const GRIP := 0.55 # yerde sürtünme
const THICK := 0.018 # kumaş yerden ve bedenden bu kadar yukarıda (m)
# Bedenin kapsülleri: [kemik, kemik, yarıçap (m)]; "*" iki yanın ortası (bacakların arasını etek kapatır: pelerin oradan öne geçmesin). Duruşta
# pelerinin içine giriyorsa küçülür
const BODY := [["Hips", "Spine1", 0.17], ["Spine1", "Neck", 0.17], ["LeftUpLeg", "LeftLeg", 0.12], ["RightUpLeg", "RightLeg", 0.12],
	["LeftLeg", "LeftFoot", 0.1], ["RightLeg", "RightFoot", 0.1], ["*UpLeg", "*Leg", 0.13], ["*Leg", "*Foot", 0.11], ["LeftFoot", "LeftToeBase", 0.06],
	["RightFoot", "RightToeBase", 0.06], ["LeftArm", "LeftForeArm", 0.08], ["RightArm", "RightForeArm", 0.08]]
const HIDDEN := "shader_type spatial;\nrender_mode shadows_disabled;\nvoid vertex() { POSITION = vec4(2.0, 2.0, 2.0, 1.0); }\nvoid fragment() { discard; }"

var body: MeshInstance3D # modelin kendi (iskeletli) ağı
var bones: Skeleton3D
var material_own: ShaderMaterial
var space := Transform3D.IDENTITY # hesabın yapıldığı sabit çerçeve: +y yukarı, metre
var floor_y := 0.0 # space'te zeminin yüksekliği
var wind := Vector3.ZERO # space'te, m/sn²
var rate := 1.0 # zamanın hızı (ağır çekim)
var pos := PackedVector3Array()
var last := PackedVector3Array()
var left_over := 0.0
var rest := PackedVector3Array() # duruşta ağın noktaları (modelin ölçüsünde)
var spots: Array = [] # her noktanın modeldeki kemikleri: [[kemik, bağlanma, ağırlık], ...]
var from := PackedInt32Array()
var to := PackedInt32Array()
var gap := PackedFloat32Array()
var pull := PackedFloat32Array()
var hang := PackedFloat32Array() # noktanın üst sıraya en çok uzaklığı
var capsules: Array = [] # [kemik a, a'nın eşi, kemik b, b'nin eşi, yarıçap]; eşi: iki yanın ortası alınır
var unit := 1.0 # model birimi → metre
var picture: Image
var texture: ImageTexture
var clock := 0.0


func _init(skinned: MeshInstance3D, surface: int, look: ShaderMaterial) -> void:
	body = skinned
	material_own = look
	bones = body.get_node(body.skeleton) as Skeleton3D
	unit = bones.global_basis.get_scale().x
	var arrays := body.mesh.surface_get_arrays(surface)
	make_rest(arrays[Mesh.ARRAY_VERTEX])
	make_links()
	make_pins(arrays)
	make_mesh(arrays)
	make_capsules()
	var gone := ShaderMaterial.new() # modelin sert pelerini çizilmesin
	gone.shader = Shader.new()
	gone.shader.code = HIDDEN
	body.set_surface_override_material(surface, gone)
	picture = Image.create_empty(COLUMNS, ROWS, false, Image.FORMAT_RGBAF)
	texture = ImageTexture.create_from_image(picture)
	material_own.set_shader_parameter("cloth", true)
	material_own.set_shader_parameter("net", texture)
	top_level = true
	layers = body.layers
	custom_aabb = AABB(Vector3(-60, -20, -60), Vector3(120, 60, 120))


## Ağın duruştaki yeri: her sırada pelerinin sol ve sağ kenarı arasına eşit dizilir, derinliği oradaki kumaşın ortalaması
func make_rest(points: PackedVector3Array) -> void:
	var top := -INF
	var bottom := INF
	for p in points:
		top = maxf(top, p.y)
		bottom = minf(bottom, p.y)
	var high := (top - bottom) / (ROWS - 1)
	for row in ROWS:
		var y := top - row * high
		var left := INF
		var right := -INF
		for p in points:
			if absf(p.y - y) < high * 1.1:
				left = minf(left, p.x)
				right = maxf(right, p.x)
		for column in COLUMNS:
			var x := lerpf(left, right, column / float(COLUMNS - 1))
			var sum := 0.0
			var weight := 0.0001
			for p in points:
				var away := Vector2((p.x - x) / 0.03, (p.y - y) / high)
				var w := exp(-away.length_squared())
				sum += p.z * w
				weight += w
			rest.append(Vector3(x, y, sum / weight))


func make_links() -> void:
	var link := func(column: int, row: int, next_column: int, next_row: int, strength: float) -> void:
		if next_column < 0 or next_column >= COLUMNS or next_row >= ROWS:
			return
		var a := row * COLUMNS + column
		var b := next_row * COLUMNS + next_column
		from.append(a)
		to.append(b)
		gap.append(rest[a].distance_to(rest[b]) * unit)
		pull.append(strength)
	for row in ROWS: # yukarıdan aşağı: ağırlık bir turda aşağı kadar iner
		for column in COLUMNS:
			link.call(column, row, column, row + 1, 1.0)
			link.call(column, row, column + 1, row, 1.0)
			link.call(column, row, column + 1, row + 1, SHEAR)
			link.call(column, row, column - 1, row + 1, SHEAR)
			link.call(column, row, column, row + 2, BEND)
			link.call(column, row, column + 2, row, BEND)
	for i in rest.size():
		var length := 0.0
		for row in range(1, i / COLUMNS + 1):
			length += rest[(row - 1) * COLUMNS + i % COLUMNS].distance_to(rest[row * COLUMNS + i % COLUMNS]) * unit
		hang.append(length * 1.03)


func bind_bone(bind: int) -> int:
	var bone := body.skin.get_bind_bone(bind)
	return bone if bone >= 0 else bones.find_bone(body.skin.get_bind_name(bind))


## Noktanın kemikleri modeldeki en yakın köşeninkiler: üst sıralar hep onlarla gider, ötekiler yalnızca reset'te
func make_pins(arrays: Array) -> void:
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var joints: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var each := joints.size() / points.size()
	for i in rest.size():
		var best := 0
		for k in points.size():
			if points[k].distance_squared_to(rest[i]) < points[best].distance_squared_to(rest[i]):
				best = k
		var list := []
		for j in each:
			if weights[best * each + j] > 0.01:
				list.append([bind_bone(joints[best * each + j]), body.skin.get_bind_pose(joints[best * each + j]), weights[best * each + j]])
		spots.append(list)


## B-spline ağırlıkları: noktaların arasından yumuşak geçer (gölgelendiricidekiyle aynı)
static func spline(t: float) -> Array:
	return [(1.0 - t) ** 3 / 6.0, (3.0 * t ** 3 - 6.0 * t * t + 4.0) / 6.0, (-3.0 * t ** 3 + 3.0 * t * t + 3.0 * t + 1.0) / 6.0, t ** 3 / 6.0]


static func slope(t: float) -> Array:
	return [-0.5 * (1.0 - t) ** 2, 1.5 * t * t - 2.0 * t, -1.5 * t * t + t + 0.5, 0.5 * t * t]


## Duruştaki ağın (u, v) yeri ve çerçevesi: [yer, yana, aşağı, dışa]
func rest_frame(u: float, v: float) -> Array:
	var x := clampf(u, 0.0, 1.0) * (COLUMNS - 1)
	var y := clampf(v, 0.0, 1.0) * (ROWS - 1)
	var i := mini(int(x), COLUMNS - 2)
	var j := mini(int(y), ROWS - 2)
	var a := spline(x - i)
	var b := spline(y - j)
	var da := slope(x - i)
	var db := slope(y - j)
	var at := Vector3.ZERO
	var side := Vector3.ZERO
	var down := Vector3.ZERO
	for n in 4:
		for m in 4:
			var p := rest[clampi(j + n - 1, 0, ROWS - 1) * COLUMNS + clampi(i + m - 1, 0, COLUMNS - 1)]
			at += p * (a[m] * b[n])
			side += p * (da[m] * b[n])
			down += p * (a[m] * db[n])
	side = side.normalized()
	var out := down.cross(side).normalized()
	return [at, side, out.cross(side).normalized() * -1.0, out]


## Asıl pelerin: her köşe ağdaki yerini (UV2) ve ağdan sapmasını (CUSTOM0) bilir; yüzey yönleri de ağın çerçevesine göre
func make_mesh(arrays: Array) -> void:
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var tangents: PackedFloat32Array = arrays[Mesh.ARRAY_TANGENT]
	var where := PackedVector2Array()
	var off := PackedFloat32Array()
	var high := rest[0].y - rest[-1].y
	for k in points.size():
		var p := points[k]
		var v := clampf((rest[0].y - p.y) / high, 0.0, 1.0)
		var row := mini(int(v * (ROWS - 1)), ROWS - 2)
		var t := v * (ROWS - 1) - row
		var left := lerpf(rest[row * COLUMNS].x, rest[(row + 1) * COLUMNS].x, t)
		var right := lerpf(rest[row * COLUMNS + COLUMNS - 1].x, rest[(row + 1) * COLUMNS + COLUMNS - 1].x, t)
		var u := clampf((p.x - left) / (right - left), 0.0, 1.0)
		var frame := rest_frame(u, v)
		var away: Vector3 = p - frame[0]
		where.append(Vector2(u, v))
		off.append_array([away.dot(frame[1]) * unit, away.dot(frame[2]) * unit, away.dot(frame[3]) * unit, 0.0])
		var n := normals[k]
		normals[k] = Vector3(n.dot(frame[1]), n.dot(frame[2]), n.dot(frame[3]))
		if tangents.size() > 0:
			var g := Vector3(tangents[k * 4], tangents[k * 4 + 1], tangents[k * 4 + 2])
			tangents[k * 4] = g.dot(frame[1])
			tangents[k * 4 + 1] = g.dot(frame[2])
			tangents[k * 4 + 2] = g.dot(frame[3])
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TANGENT] = tangents if tangents.size() > 0 else null
	arrays[Mesh.ARRAY_TEX_UV2] = where
	arrays[Mesh.ARRAY_CUSTOM0] = off
	arrays[Mesh.ARRAY_BONES] = null
	arrays[Mesh.ARRAY_WEIGHTS] = null
	var cloth := ArrayMesh.new()
	cloth.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	cloth.surface_set_material(0, material_own)
	mesh = cloth


## Kapsüllerin yarıçapı, duruştaki pelerinin içine girmeyecek kadar
func make_capsules() -> void:
	var at := {}
	for bind in body.skin.get_bind_count():
		at[bind_bone(bind)] = body.skin.get_bind_pose(bind).affine_inverse().origin
	for part: Array in BODY:
		var ends: Array[int] = []
		for title: String in part.slice(0, 2):
			for side: String in ["Left", "Right"]:
				ends.append(bones.find_bone("mixamorig_" + title.replace("*", side)))
		if ends.any(func(bone: int) -> bool: return not at.has(bone)):
			continue
		var a: Vector3 = (at[ends[0]] + at[ends[1]]) / 2.0
		var b: Vector3 = (at[ends[2]] + at[ends[3]]) / 2.0
		var near := INF
		for p in rest:
			near = minf(near, Geometry3D.get_closest_point_to_segment(p, a, b).distance_to(p) * unit)
		capsules.append(ends + [clampf(minf(part[2], near), 0.03, 1.0)])


## Ağın üst sıralarının şimdiki yeri (space'te)
func pin(i: int, inside: Transform3D) -> Vector3:
	var at := Vector3.ZERO
	var total := 0.0
	for part: Array in spots[i]:
		at += bones.get_bone_global_pose(part[0]) * ((part[1] as Transform3D) * rest[i]) * part[2]
		total += part[2]
	return inside * (at / total)


## Kumaşı bedenin şimdiki duruşuna yeniden as (sahneye girince, karakter bir yerden bir yere atlayınca): modelin sert pelerini gibi başlar, sonra sarkar
func reset() -> void:
	global_transform = space
	var inside := space.affine_inverse() * bones.global_transform
	pos.resize(rest.size())
	for i in rest.size():
		pos[i] = pin(i, inside)
	last = pos.duplicate()
	left_over = 0.0
	for i in 4:
		step(STEP, inside)
		last = pos.duplicate() # savrulmadan otursun
	show_net()


func _process(delta: float) -> void:
	if pos.is_empty() or not visible:
		return
	global_transform = space
	var inside := space.affine_inverse() * bones.global_transform
	left_over = minf(left_over + delta * rate, STEP * 3.0)
	while left_over >= STEP:
		left_over -= STEP
		step(STEP, inside)
	show_net()


func step(dt: float, inside: Transform3D) -> void:
	clock += dt
	var many := pos.size()
	var fall := (Vector3.DOWN * GRAVITY + wind) * dt * dt
	var p := pos
	var q := last
	for i in range(COLUMNS, many):
		var now := p[i]
		var stir := sin(clock * 2.1 + i * 0.7) * 0.12 * dt * dt # durgunken bile hafifçe kıpırdar
		p[i] = now + (now - q[i]) * DRAG + fall + Vector3(stir, 0, stir)
		q[i] = now
	for i in COLUMNS:
		q[i] = p[i]
		p[i] = pin(i, inside)
	for i in range(COLUMNS, PINNED * COLUMNS):
		p[i] = p[i].lerp(pin(i, inside), 0.6)
	var rods: Array = []
	for part: Array in capsules:
		var a := inside * ((bones.get_bone_global_pose(part[0]).origin + bones.get_bone_global_pose(part[1]).origin) / 2.0)
		var b := inside * ((bones.get_bone_global_pose(part[2]).origin + bones.get_bone_global_pose(part[3]).origin) / 2.0)
		rods.append([a, b - a, (b - a).length_squared(), part[4]])
	var links := from.size()
	var low := floor_y + THICK
	for turn in PASSES:
		for k in links:
			var a := from[k]
			var b := to[k]
			var way := p[b] - p[a]
			var length := way.length()
			var want := gap[k]
			if length < 0.0001 or (length < want and pull[k] == SHEAR): # çapraz yalnızca gerilince çeker: kumaş büzülebilsin
				continue
			way *= (length - want) / length * pull[k]
			if a < COLUMNS: # üst sıra kıpırdamaz
				if b >= COLUMNS:
					p[b] -= way
			else:
				way *= 0.5
				p[a] += way
				p[b] -= way
		for i in range(COLUMNS, many):
			var anchor := p[i % COLUMNS]
			var way := p[i] - anchor
			if way.length_squared() > hang[i] * hang[i]:
				p[i] = anchor + way.normalized() * hang[i]
			if p[i].y < low:
				p[i].y = low
		if turn % 2 == 1:
			collide(p, q, rods, turn == PASSES - 1)
	for i in range(COLUMNS, many):
		if p[i].y <= low + 0.002: # yerde kaymaz
			q[i] = q[i].lerp(Vector3(p[i].x, q[i].y, p[i].z), GRIP)
	pos = p
	last = q


func collide(p: PackedVector3Array, q: PackedVector3Array, rods: Array, rub: bool) -> void:
	for rod: Array in rods:
		var a: Vector3 = rod[0]
		var way: Vector3 = rod[1]
		var square: float = rod[2]
		var radius: float = rod[3] + THICK
		var limit := radius * radius
		for i in range(COLUMNS, p.size()):
			var t := clampf((p[i] - a).dot(way) / square, 0.0, 1.0)
			var out := p[i] - a - way * t
			var away := out.length_squared()
			if away < limit and away > 0.000001:
				p[i] += out * (radius / sqrt(away) - 1.0)
				if rub:
					q[i] = q[i].lerp(p[i], 0.12)


func show_net() -> void:
	var data := PackedFloat32Array()
	data.resize(pos.size() * 4)
	for i in pos.size():
		data[i * 4] = pos[i].x
		data[i * 4 + 1] = pos[i].y
		data[i * 4 + 2] = pos[i].z
	picture.set_data(COLUMNS, ROWS, false, Image.FORMAT_RGBAF, data.to_byte_array())
	texture.update(picture)
