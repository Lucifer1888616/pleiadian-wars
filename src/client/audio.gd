class_name GameAudio
extends Node
## Every sound and tune is synthesised here, so there are no audio files and
## nothing that belongs to anyone else.

const RATE := 11025
const SETTINGS := "user://audio.json"
## Root note, scale steps and seconds per note for each region's loop.
const THEMES := {
	"delvers_guild": [50, [0, 2, 3, 7, 10], 0.46, 411],
	"anglers_guild": [57, [0, 2, 4, 7, 9], 0.56, 523],
	"wood_guild": [62, [0, 2, 4, 7, 11], 0.5, 637],
	"karath_citadel": [43, [0, 1, 4, 7, 8], 0.60, 574],
	"cathedral_nave": [55, [0, 2, 4, 7, 11], 0.50, 727],
	"slag_warrens": [41, [0, 1, 5, 7, 8], 0.66, 482],
	"tithe_pits": [40, [0, 1, 5, 7, 8], 0.72, 373],
	"hierarch_crypt": [39, [0, 1, 4, 7, 8], 0.76, 241],
	"cube_interior": [36, [0, 1, 5, 7, 8], 0.86, 290],
	"coolant_ducts": [47, [0, 2, 3, 7, 10], 0.68, 987],
	"cog_shafts": [45, [0, 1, 4, 7, 8], 0.50, 792],
	"memory_stacks": [50, [0, 2, 4, 7, 11], 0.74, 106],
	"null_chamber": [37, [0, 1, 5, 7, 8], 0.90, 446],
	"vez_strand": [48, [0, 2, 3, 7, 10], 0.56, 614],
	"vez_tallow": [50, [0, 1, 5, 7, 8], 0.54, 574],
	"vez_ironwood": [45, [0, 2, 3, 7, 10], 0.62, 719],
	"vez_scoria": [46, [0, 1, 4, 7, 8], 0.46, 182],
	"vez_karath": [44, [0, 1, 4, 7, 8], 0.50, 442],
	"vez_pits": [42, [0, 1, 5, 7, 8], 0.66, 667],
	"vez_peaks": [43, [0, 1, 4, 7, 8], 0.52, 731],
	"vez_bones": [47, [0, 1, 5, 7, 8], 0.60, 816],
	"vez_sixth": [38, [0, 1, 5, 7, 8], 0.74, 141],
	"axi_landing": [60, [0, 2, 4, 7, 11], 0.40, 845],
	"axi_scrap": [53, [0, 2, 3, 7, 10], 0.42, 488],
	"axi_glass": [62, [0, 2, 4, 7, 11], 0.56, 273],
	"axi_cogs": [52, [0, 1, 4, 7, 8], 0.36, 820],
	"axi_cathedral": [57, [0, 2, 4, 7, 11], 0.62, 562],
	"axi_coolant": [49, [0, 2, 3, 7, 10], 0.66, 842],
	"axi_antenna": [58, [0, 1, 4, 7, 8], 0.44, 532],
	"axi_archive": [55, [0, 2, 4, 7, 11], 0.70, 260],
	"axi_null": [41, [0, 1, 5, 7, 8], 0.80, 272],
	# across the sea, and beneath it
	"astra_hall": [57, [0, 2, 4, 7, 11], 0.50, 737],
	"glass_caves": [48, [0, 1, 5, 7, 8], 0.70, 361],
	"crown_delving": [45, [0, 2, 3, 7, 10], 0.66, 859],
	"regent_barrow": [43, [0, 1, 5, 7, 8], 0.76, 467],
	"unlit_deep": [40, [0, 1, 5, 7, 8], 0.82, 914],
	"kharzum_hall": [53, [0, 1, 4, 7, 8], 0.50, 807],
	"mire_caves": [46, [0, 1, 5, 7, 8], 0.68, 961],
	"ember_delving": [44, [0, 1, 4, 7, 8], 0.62, 857],
	"drowned_vaults": [42, [0, 2, 3, 7, 10], 0.78, 767],
	"dry_catacombs": [41, [0, 1, 4, 7, 8], 0.74, 642],
	"ast_skyfields": [64, [0, 2, 4, 7, 9], 0.44, 129],
	"ast_clearwater": [62, [0, 2, 4, 7, 11], 0.40, 960],
	"ast_silverwood": [59, [0, 2, 3, 7, 10], 0.56, 576],
	"ast_thornhills": [55, [0, 2, 4, 7, 9], 0.46, 894],
	"ast_caer": [60, [0, 2, 4, 7, 11], 0.52, 355],
	"ast_barrows": [52, [0, 2, 3, 7, 10], 0.62, 764],
	"ast_crown": [57, [0, 2, 4, 7, 11], 0.72, 153],
	"ast_mere": [62, [0, 2, 4, 7, 11], 0.66, 260],
	"ast_hollow": [47, [0, 1, 5, 7, 8], 0.70, 215],
	"thl_reedmarsh": [52, [0, 2, 3, 7, 10], 0.56, 480],
	"thl_undertow": [61, [0, 2, 4, 7, 9], 0.40, 580],
	"thl_terraces": [63, [0, 2, 4, 7, 11], 0.46, 989],
	"thl_redstone": [50, [0, 1, 4, 7, 8], 0.50, 352],
	"thl_kharzum": [56, [0, 1, 4, 7, 8], 0.44, 489],
	"thl_oasis": [59, [0, 2, 4, 7, 9], 0.58, 656],
	"thl_ashen": [45, [0, 1, 5, 7, 8], 0.60, 204],
	"thl_drowned": [49, [0, 2, 3, 7, 10], 0.72, 687],
	"thl_throne": [46, [0, 1, 4, 7, 8], 0.60, 355],
	"world": [60, [0, 2, 4, 7, 9], 0.56, 101],     # the road between places
	"greenriver": [62, [0, 2, 4, 7, 9], 0.42, 3],   # village: lute-like, major pentatonic
	"sanctuary": [57, [0, 2, 4, 7, 11], 0.66, 17],  # temple: slow and open
	"aurelheim": [55, [0, 2, 3, 7, 10], 0.46, 29],  # northern court
	"nefershal": [52, [0, 1, 4, 7, 8], 0.52, 41],   # river kingdom: Kemetic-leaning mode
	"abbey": [43, [0, 1, 5, 7, 8], 0.72, 53],       # dungeon
	"marches": [47, [0, 1, 3, 6, 7], 0.5, 79],     # the black banner: tense
	"eastwold": [55, [0, 2, 3, 7, 10], 0.72, 181], "downs": [52, [0, 2, 5, 7, 10], 0.5, 191],
	"marrowfen": [46, [0, 1, 3, 7, 8], 0.9, 193], "goldmere": [65, [0, 2, 4, 7, 9], 0.4, 197],
	"blackmoor": [47, [0, 1, 5, 6, 8], 0.55, 199], "highcrown": [62, [0, 2, 4, 5, 7], 0.48, 211],
	"delve_mine": [41, [0, 3, 5, 6, 10], 0.62, 223], "glowcave": [69, [0, 2, 3, 7, 11], 1.0, 227],
	"sunken_crypt": [38, [0, 1, 3, 6, 7], 0.95, 229], "bandit_hold": [48, [0, 2, 3, 6, 7], 0.34, 233],
	"highcrown_keep": [60, [0, 4, 5, 7, 11], 0.62, 239], "artificers_hall": [64, [0, 2, 4, 7, 9], 0.3, 241],
	"undercity": [44, [0, 1, 5, 7, 10], 0.8, 251],
	"tide": [60, [0, 2, 4, 7, 9], 0.7, 163],       # isles: a slow swell
	"lantern": [57, [0, 2, 3, 7, 9], 1.0, 167],
	"ember": [45, [0, 1, 4, 5, 7], 0.36, 173],     # hammers
	"oru": [64, [0, 2, 4, 7, 11], 0.82, 179],
	"anchorage": [62, [0, 2, 4, 7, 11], 0.6, 131],   # clear and hopeful
	"temple_time": [55, [0, 2, 3, 7, 8], 1.1, 137],  # very slow
	"frostpeak": [45, [0, 2, 3, 6, 7], 0.7, 157],  # thin air
	"tower": [57, [0, 1, 4, 6, 9], 0.8, 139],       # folded space: uneasy
	"seven_bridges": [48, [0, 2, 3, 7, 9], 0.28, 149],  # battle
	"citadel": [43, [0, 1, 3, 5, 6], 0.55, 151],   # the last wall
	"frontier": [69, [0, 2, 4, 6, 9], 0.9, 127],  # high, slow and open
	"depths": [40, [0, 1, 3, 5, 6], 0.42, 113],    # the great wheel: low and regular
	"pale": [52, [0, 2, 3, 7, 8], 0.64, 107],      # snow and old engines: sparse
	"ironvale": [50, [0, 2, 3, 5, 7], 0.3, 83],    # siege: quick and low
	"cube_temple": [40, [0, 1, 4, 6, 8], 0.85, 89],
	"hermitage": [59, [0, 2, 4, 7, 9], 0.74, 97],  # high and quiet
	"veil": [64, [0, 2, 6, 7, 11], 0.8, 67],        # between the rivers: still and strange
}

## The player's settings live here, beside the sound they mostly concern.
const VOLUMES := ["quiet", "normal", "loud"]
const DETAILS := ["low", "medium", "high"]
var music_on := true
var sound_on := true
var volume := 1
var detail := 2
var markers_on := true
var look := "classic"  # which of Style's looks
var _music := AudioStreamPlayer.new()
var _voices: Array[AudioStreamPlayer] = []
var _next := 0
var _sfx := {}
var _themes := {}
var _region := ""
var chosen := ""  # a track picked by hand, played wherever you are
var _heard := ""  # where you are, for when the choice is let go

func _ready() -> void:
	var s := Store.read(SETTINGS)
	music_on = bool(s.get("music", true))
	sound_on = bool(s.get("sound", true))
	volume = clampi(int(s.get("volume", 1)), 0, VOLUMES.size() - 1)
	detail = clampi(int(s.get("detail", 2)), 0, DETAILS.size() - 1)
	markers_on = bool(s.get("markers", true))
	look = str(s.get("look", "classic"))
	Style.use(look)
	look = Style.look
	add_child(_music)
	for i in 6:
		var v := AudioStreamPlayer.new()
		add_child(v)
		_voices.append(v)
	_set_volume()

func _save() -> void:
	Store.write(SETTINGS, {"music": music_on, "sound": sound_on, "volume": volume, "detail": detail, "markers": markers_on, "look": look})

func toggle_look() -> void:
	look = "carved" if look == "classic" else "classic"
	Style.use(look)
	_save()

func _set_volume() -> void:
	var shift: float = [-10.0, 0.0, 6.0][volume]
	_music.volume_db = -16.0 + shift
	for v in _voices:
		v.volume_db = -8.0 + shift

func cycle_volume() -> void:
	volume = (volume + 1) % VOLUMES.size()
	_set_volume()
	_save()

func cycle_detail() -> void:
	detail = (detail + 1) % DETAILS.size()
	_save()

func toggle_markers() -> void:
	markers_on = not markers_on
	_save()

func toggle_music() -> void:
	music_on = not music_on
	_save()
	if music_on:
		var region := _region
		_region = ""
		music(region)
	else:
		_music.stop()

func toggle_sound() -> void:
	sound_on = not sound_on
	_save()

## Picks a track to play everywhere, or "" to go back to the place's own.
func choose(track: String) -> void:
	chosen = track
	music(_heard)

## [id, name] of every place that has a tune, by name.
static func tracks() -> Array:
	var out: Array = []
	var maps := DB.table("maps")
	for id in THEMES:
		var name := ""
		if id == "world":
			name = "The Open Road"
		elif maps.world.areas.has(id):
			name = maps.world.areas[id].name
		elif maps.has(id):
			name = maps[id].name
		if name != "":
			out.append([id, name.trim_prefix("The ")])
	out.sort_custom(func(a, b): return a[1] < b[1])
	return out

func music(region: String) -> void:
	_heard = region
	if chosen != "" and region != "":
		region = chosen
	if region == _region:
		return
	_region = region
	_music.stop()
	if not music_on or not THEMES.has(region):
		return
	if not _themes.has(region):
		_themes[region] = compose(region)
	_music.stream = _themes[region]
	_music.play()

func play(name: String) -> void:
	if not sound_on:
		return
	if not _sfx.has(name):
		_sfx[name] = effect(name)
	var v := _voices[_next]
	_next = (_next + 1) % _voices.size()
	v.stream = _sfx[name]
	v.play()

static func _wav(samples: PackedFloat32Array, loop: bool = false) -> AudioStreamWAV:
	var bytes := PackedByteArray()
	bytes.resize(samples.size() * 2)
	for i in samples.size():
		bytes.encode_s16(i * 2, int(clampf(samples[i], -1.0, 1.0) * 32000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.data = bytes
	if loop:
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_end = samples.size()
	return w

## Adds a decaying tone, wrapping past the end so loops join cleanly.
static func _tone(into: PackedFloat32Array, at: float, length: float, freq: float, volume: float, slide: float = 0.0, pluck: bool = false) -> void:
	var start := int(at * RATE)
	var count := int(length * RATE)
	var phase := 0.0
	for i in count:
		var t := float(i) / count
		phase += TAU * freq * (1.0 + slide * t) / RATE
		var env := minf(1.0, i / (0.01 * RATE)) * (exp(-5.0 * t) if pluck else (1.0 - t) * (1.0 - t))
		# A triangle wave: soft, and unmistakably old-fashioned.
		into[(start + i) % into.size()] += asin(sin(phase)) * 0.6366 * env * volume

static func _buffer(seconds: float) -> PackedFloat32Array:
	var b := PackedFloat32Array()
	b.resize(int(seconds * RATE))
	return b

static func effect(name: String) -> AudioStreamWAV:
	var b := _buffer(0.9 if name in ["level", "quest"] else 0.3)
	match name:
		"hit":
			_tone(b, 0.0, 0.18, 160.0, 0.9, -0.6)
			var rng := RandomNumberGenerator.new()
			rng.seed = 1
			for i in int(0.05 * RATE):
				b[i] += rng.randf_range(-0.4, 0.4) * (1.0 - i / (0.05 * RATE))
		"miss":
			_tone(b, 0.0, 0.14, 520.0, 0.35, -0.5)
		"gain":
			_tone(b, 0.0, 0.12, 660.0, 0.45)
			_tone(b, 0.08, 0.18, 880.0, 0.45)
		"gate":
			_tone(b, 0.0, 0.3, 220.0, 0.6, 2.0)
		"level":
			for i in 4:
				_tone(b, i * 0.12, 0.45, [523.3, 659.3, 784.0, 1046.5][i], 0.55)
		"quest":
			for i in 5:
				_tone(b, i * 0.1, 0.4, [392.0, 523.3, 659.3, 523.3, 784.0][i], 0.55)
		_:
			_tone(b, 0.0, 0.06, 440.0, 0.3)
	return _wav(b)

## A 32-note loop: a wandering melody over a slow bass, fixed by the seed.
static func compose(region: String) -> AudioStreamWAV:
	var theme: Array = THEMES[region]
	var scale: Array = theme[1]
	var beat: float = theme[2]
	var rng := RandomNumberGenerator.new()
	rng.seed = theme[3]
	var b := _buffer(beat * 32)
	var step := scale.size()
	var hz := func(degree: int) -> float:
		var note: int = theme[0] + 12 * floori(float(degree) / scale.size()) + int(scale[posmod(degree, scale.size())])
		return 440.0 * pow(2.0, (note - 69) / 12.0)
	for i in 32:
		if i % 8 == 0:
			var root: int = [0, 3, 1, 4][i / 8]
			_tone(b, i * beat, beat * 8, hz.call(root - scale.size()), 0.45)
			_tone(b, i * beat, beat * 8, hz.call(root + 2 - scale.size()), 0.2)
		if rng.randf() < 0.75:
			step = clampi(step + rng.randi_range(-2, 2), 2, scale.size() * 2)
			_tone(b, i * beat, beat * (2.0 if rng.randf() < 0.3 else 1.6), hz.call(step), 0.5, 0.0, true)
			_tone(b, i * beat, beat * 1.2, hz.call(step) * 2.0, 0.1, 0.0, true)
	return _wav(b, true)
