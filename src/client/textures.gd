class_name Textures
extends RefCounted
## Small generated textures with nearest-neighbour filtering: the grainy,
## hand-laid surfaces of the period, without a single imported image. Each is
## grey, and takes its colour from the mesh.

const SIZE := 64
## World units covered by one repeat.
const SPAN := {"grain": 0.75, "grass": 2.0, "dirt": 2.0, "cobble": 2.0, "sand": 2.0, "water": 3.0, "brick": 1.6,
	"plank": 1.0, "roof": 1.2, "leaf": 1.1, "cloth": 0.6, "skin": 0.5, "snow": 2.0, "plate": 2.0, "marble": 2.0, "metal": 0.8, "rock": 1.4}

static var _materials := {}

static func forget() -> void:
	_materials.clear()

static func material(kind: String) -> StandardMaterial3D:
	if not _materials.has(kind):
		var m := StandardMaterial3D.new()
		m.vertex_color_use_as_albedo = true
		m.vertex_color_is_srgb = true
		var picture := image(kind)
		# Colour carries the look now; the grain is only a whisper.
		var keep := 0.55 if kind == "water" else Style.GRAIN
		for y in picture.get_height():
			for x in picture.get_width():
				var was := picture.get_pixel(x, y)
				picture.set_pixel(x, y, Color.WHITE.lerp(was, keep) if was.a == 1.0 else was)
		picture.generate_mipmaps()
		m.albedo_texture = ImageTexture.create_from_image(picture)
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
		m.uv1_triplanar = true
		m.uv1_scale = Vector3.ONE / float(SPAN.get(kind, 1.0))
		m.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX
		m.roughness = 1.0
		m.metallic_specular = 0.0
		_materials[kind] = m
	return _materials[kind]

## Smooth noise that wraps at the edges, so repeats don't show seams.
static func _wrap_noise(rng: RandomNumberGenerator, cells: int) -> Callable:
	var grid := PackedFloat32Array()
	grid.resize(cells * cells)
	for i in grid.size():
		grid[i] = rng.randf()
	return func(x: int, y: int) -> float:
		var fx := float(x) * cells / SIZE
		var fy := float(y) * cells / SIZE
		var x0 := int(fx) % cells
		var y0 := int(fy) % cells
		var x1 := (x0 + 1) % cells
		var y1 := (y0 + 1) % cells
		var tx := smoothstep(0.0, 1.0, fx - floorf(fx))
		var ty := smoothstep(0.0, 1.0, fy - floorf(fy))
		return lerpf(lerpf(grid[y0 * cells + x0], grid[y0 * cells + x1], tx), lerpf(grid[y1 * cells + x0], grid[y1 * cells + x1], tx), ty)

static func image(kind: String) -> Image:
	var rng := RandomNumberGenerator.new()
	rng.seed = kind.hash()
	var v := PackedFloat32Array()
	v.resize(SIZE * SIZE)
	var soft: Callable = _wrap_noise(rng, 8)
	var fine: Callable = _wrap_noise(rng, 24)
	for y in SIZE:
		for x in SIZE:
			v[y * SIZE + x] = 0.82 + soft.call(x, y) * 0.14 + fine.call(x, y) * 0.1 - 0.04
	var put := func(x: int, y: int, value: float):
		v[posmod(y, SIZE) * SIZE + posmod(x, SIZE)] = value
	var mul := func(x: int, y: int, factor: float):
		v[posmod(y, SIZE) * SIZE + posmod(x, SIZE)] *= factor
	match kind:
		"grass":
			for i in 520:
				var x := rng.randi() % SIZE
				var y := rng.randi() % SIZE
				var light := rng.randf() < 0.5
				for k in rng.randi_range(2, 4):
					put.call(x, y - k, 1.08 if light else 0.72)
		"dirt", "sand":
			for i in (55 if kind == "dirt" else 40):
				var x := rng.randi() % SIZE
				var y := rng.randi() % SIZE
				var r := rng.randi_range(1, 2)
				for dx in range(-r, r + 1):
					for dy in range(-r, r + 1):
						if dx * dx + dy * dy <= r * r:
							put.call(x + dx, y + dy, 1.05 if dy < 0 else 0.84)
		"cobble", "rock":
			# Cells around scattered points; dark mortar where two meet.
			var points: Array = []
			for i in (38 if kind == "cobble" else 16):
				points.append([Vector2(rng.randf() * SIZE, rng.randf() * SIZE), rng.randf_range(0.82, 1.08)])
			for y in SIZE:
				for x in SIZE:
					var best := 1e9
					var second := 1e9
					var shade := 1.0
					for p in points:
						var d: Vector2 = (Vector2(x, y) - p[0]).abs()
						var dist := Vector2(minf(d.x, SIZE - d.x), minf(d.y, SIZE - d.y)).length()
						if dist < best:
							second = best
							best = dist
							shade = p[1]
						elif dist < second:
							second = dist
					mul.call(x, y, 0.62 if second - best < (1.6 if kind == "cobble" else 1.1) else shade)
		"brick":
			for y in SIZE:
				var course := y / 16
				for x in SIZE:
					var bx := (x + (16 if course % 2 else 0)) % 32
					if y % 16 < 2 or bx < 2:
						mul.call(x, y, 0.6)
					else:
						var block := (x + (16 if course % 2 else 0)) / 32 + course * 7
						mul.call(x, y, 0.9 + float((block * 37) % 11) / 55.0)
		"plank":
			for y in SIZE:
				for x in SIZE:
					mul.call(x, y, 0.55 if x % 16 == 0 else 0.92 + soft.call(x * 5, y) * 0.14)
		"roof":
			for y in SIZE:
				var row := y / 10
				for x in SIZE:
					var sx := (x + row * 5) % 12
					var f := 1.12 - float(y % 10) * 0.035
					mul.call(x, y, 0.6 if y % 10 == 0 or sx == 0 else f)
		"water":
			for y in SIZE:
				for x in SIZE:
					var wave := sin((y + sin(x * TAU / SIZE * 2.0) * 4.0) * TAU / SIZE * 5.0)
					v[y * SIZE + x] = 0.9 + wave * 0.07 + fine.call(x, y) * 0.08
		"leaf":
			for y in SIZE:
				for x in SIZE:
					v[y * SIZE + x] = 0.86
			for i in 420:
				var x := rng.randi() % SIZE
				var y := rng.randi() % SIZE
				var tone := rng.randf_range(0.68, 1.18)
				for d in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(0, -1), Vector2i(1, 1)]:
					put.call(x + d.x, y + d.y, tone)
				put.call(x + 1, y + 2, 0.6)
		"marble":
			# pale slabs with faint veins
			for y in SIZE:
				for x in SIZE:
					var seam := x % 32 == 0 or y % 32 == 0
					var vein := absf(sin((x + y * 0.6) * 0.21 + sin(y * 0.17) * 2.0)) < 0.07
					mul.call(x, y, 0.82 if seam else (0.86 if vein else rng.randf_range(0.97, 1.03)))
		"plate":
			# riveted deck plates
			for y in SIZE:
				for x in SIZE:
					var seam := x % 32 < 2 or y % 32 < 2
					var rivet := (x % 32 in [5, 6, 26, 27]) and (y % 32 in [5, 6, 26, 27])
					mul.call(x, y, 0.72 if seam else (1.18 if rivet else rng.randf_range(0.93, 1.05)))
		"snow":
			# soft drifts with the odd bright fleck
			for y in SIZE:
				for x in SIZE:
					mul.call(x, y, 1.12 if rng.randf() < 0.015 else rng.randf_range(0.955, 1.02))
		"skin":
			# barely there, so faces stay clean
			for y in SIZE:
				for x in SIZE:
					mul.call(x, y, rng.randf_range(0.975, 1.025))
		"cloth":
			for y in SIZE:
				for x in SIZE:
					mul.call(x, y, 0.96 + 0.06 * float((x / 2 + y / 2) % 2))
		"metal":
			for y in SIZE:
				for x in SIZE:
					v[y * SIZE + x] = 0.84 + 0.2 * pow(sin((x + y) * TAU / SIZE), 2.0) + fine.call(x, y) * 0.05
	var img := Image.create(SIZE, SIZE, false, Image.FORMAT_RGB8)
	for y in SIZE:
		for x in SIZE:
			var g := clampf(v[y * SIZE + x], 0.0, 1.0)
			img.set_pixel(x, y, Color(g, g, g))
	img.generate_mipmaps()
	return img
