class_name Hud
extends Control
## All 2D interface: side panel, chat, windows and overhead labels.

signal command(cmd: Dictionary)
signal quit_to_menu

const PANEL_W := 236
const BROWN := Color("#4a2f1c")  # carved wood
const DARK := Color("#2a1a10")
const GOLD := Color("#f2c84a")
const EMERALD := Color("#1f6a48")
const PARCHMENT := Color("#e8d8b0")
const INK := Color("#2a1a10")

var minimap: Minimap
var tracked := ""  # the quest the markers lead to; "" picks one
var hints := Hints.new()
var _show_done := false
var _way := {}  # {text, map, pos} of the tracked quest's next step
var _objective: Label
var audio: GameAudio
var snapshot := {}
var view: WorldView
var camera: Camera3D
var tab := "inventory"
var hover_text := ""

var _tab_box: VBoxContainer
var _status: Label
var _run: Widgets.Orb
var _health: Widgets.Orb
var _devotion_orb: Widgets.Orb
var compass: Widgets.Compass
var _tab_buttons := {}
var _area: Label
var _crosses: Array = []  # {at, colour, life}
var hover_parts: Array = []  # [[text, colour], ...]
var _log: RichTextLabel
var _chat: LineEdit
var _window: PanelContainer
var _amount: LineEdit  # the "how many?" box, while it is up
var _noting := false  # bank withdrawals come out as notes
var _info: PanelContainer  # map and skill guide: local, the server never knows
var _info_key := ""
var _dialogue: PanelContainer
var _menu: ChooseMenu
var _tab_stamp := ""
var _using := -1  # the pack slot held ready to be used on another
const HUNT := "hunt"  # tracked in place of a quest
var _was_hunting := false
var _book_slot: ItemSlot
var _still := 0  # ticks a flagged walk has not moved
const LOG_LINES := 200
var _lines: Array = []  # [text, colour, kind]
var _filter := "all"
var _filters := {}
var offline := false
var _creator: PanelContainer
var _choice := {"species": "human", "hair": 0, "skin": 0, "tunic": 0, "name": ""}
var _ui_stamp := ""
var _hits: Array = []
var _says: Array = []
var ignored := {}  # lower-case names whose chat is hidden, this session only
var online := false  # playing on a server
var _reply_to := ""  # who last wrote privately
var _drops: Array = []  # floating experience gains
var _banner := {"text": "", "life": 0.0}

static func style(color: Color, border: Color = Color("#8a7759"), width: int = 2) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = color
	s.border_color = border
	s.set_border_width_all(width)
	s.set_content_margin_all(6)
	return s

## A grainy stone frame, textured like the world.
static func stone(tint: Color, _edge: Color = Color("#14100a")) -> StyleBoxTexture:
	var s := StyleBoxTexture.new()
	s.texture = ImageTexture.create_from_image(Textures.image("rock"))
	s.modulate_color = tint
	s.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
	s.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
	s.set_content_margin_all(7)
	return s

## The little picture that stands for each skill.
const SKILL_ICON := {"attack": "iron_longsword", "strength": "iron_warhammer", "defense": "iron_shield", "vitality": "healing_draught",
	"archery": "yew_longbow", "sorcery": "sigil_stone", "devotion": "relic", "resonance": "resonance_crystal", "mining": "pickaxe",
	"woodcutting": "hatchet", "fishing": "raw_trout", "hunting": "hide", "farming": "wheat", "herbalism": "river_herb",
	"archaeology": "bone", "smithing": "iron_bar", "crafting": "copper_ring", "cooking": "cooked_trout", "alchemy": "strong_draught",
	"fletching": "arrows", "enchanting": "seven_amulet", "construction": "oak_log", "tailoring": "wool_cape", "armour_trimming": "steel_body_trimmed", "firemaking": "tinderbox", "agility": "iron_feet",
	"stealth": "iron_hands", "navigation": "emerald_seal", "contemplation": "glyph_rubbing", "discernment": "sapphire_seal",
	"beast_lore": "raw_beef", "dimensional_studies": "moonwort", "sailing": "raw_tuna"}
## The picture for each power of devotion.
const POWER_ICON := {"emerald_protection": "iron_shield", "compassionate_restoration": "healing_draught", "shield_of_sovereignty": "steel_shield",
	"sacred_discernment": "mithralite_shield", "blessing_of_abundance": "wheat", "light_of_regeneration": "moonwort", "radiance": "sigil_stone",
	"harmonic_accord": "resonance_crystal", "unbound_step": "iron_feet", "lamp_of_wisdom": "lamp_of_wisdom", "unbowed": "mantle_of_sovereignty",
	"open_hand": "hands_of_compassion", "true_sight": "circlet_of_discernment", "stand_between": "shield_of_courage",
	"green_rising": "steps_of_regeneration", "seventh_arm": "ring_of_liberation", "sevenfold_liberation": "seven_amulet"}
## What shows over the head of someone warding against a style.
const WARD_ICON := {"melee": "iron_longsword", "archery": "yew_longbow", "sorcery": "crystal_scepter"}
## What the four blows are called, by how the weapon does its harm.
const STYLE_NAMES := {"slash": ["Chop", "Slash", "Block", "Lunge"], "stab": ["Stab", "Lunge", "Block", "Slash"],
	"crush": ["Pound", "Pummel", "Block", "Swing"]}

## One row of the side panel's tabs.
func _tab_row(into: Control, entries: Array) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 2)
	into.add_child(row)
	for entry in entries:
		var key: String = entry[0]
		var b := Widgets.IconButton.new({"sound": "audio", "magic": "magic"}.get(key, key), entry[1])
		b.pressed.connect(func():
			tab = key
			_tab_stamp = ""
			_refresh_tab())
		b.size_flags_horizontal = SIZE_EXPAND_FILL
		row.add_child(b)
		_tab_buttons[key] = b
	return row

## A yellow cross where you walk, a red one where you act.
func click_cross(at: Vector2, acting: bool) -> void:
	_crosses.append({"at": at, "colour": Color("#ff2020") if acting else Color("#ffff20"), "life": 0.45})

static func make_theme() -> Theme:
	var t := Theme.new()
	t.default_font_size = 13
	var font := SystemFont.new()
	font.font_names = PackedStringArray(["Palatino Linotype", "Book Antiqua", "Palatino", "DejaVu Serif", "serif"])
	t.default_font = font
	t.set_stylebox("panel", "PanelContainer", style(BROWN, Color("#a8843c"), 3))
	t.set_stylebox("normal", "Button", style(DARK, Color("#7a5a2c"), 1))
	t.set_stylebox("hover", "Button", style(Color("#4a2f1c"), GOLD, 1))
	t.set_stylebox("pressed", "Button", style(EMERALD, GOLD, 1))
	t.set_stylebox("disabled", "Button", style(DARK.darkened(0.2), Color("#4a3a2a"), 1))
	t.set_stylebox("normal", "LineEdit", style(DARK, Color("#7a5a2c"), 1))
	t.set_stylebox("panel", "TooltipPanel", style(DARK, GOLD, 1))
	t.set_color("font_color", "Label", Color("#f6e9c8"))
	return t

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	theme = make_theme()

	var side := PanelContainer.new()
	side.add_theme_stylebox_override("panel", stone(Color("#6a5c48")))
	side.set_anchors_and_offsets_preset(PRESET_RIGHT_WIDE)
	side.offset_left = -PANEL_W
	add_child(side)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 3)
	side.add_child(col)
	# Orbs down the left of the round map, compass above them.
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 0)
	col.add_child(top)
	var orbs := VBoxContainer.new()
	orbs.add_theme_constant_override("separation", 3)
	top.add_child(orbs)
	compass = Widgets.Compass.new()
	compass.size_flags_horizontal = SIZE_SHRINK_END
	orbs.add_child(compass)
	_health = Widgets.Orb.new("heart", Color("#b81818"), "Hit points")
	orbs.add_child(_health)
	_devotion_orb = Widgets.Orb.new("star", Color("#1f9a68"), "Devotion points (click to end a power)")
	_devotion_orb.pressed.connect(func():
		if snapshot.you.active != "":
			command.emit({"t": "ability", "id": ""}))
	orbs.add_child(_devotion_orb)
	_run = Widgets.Orb.new("boot", Color("#c8a830"), "Run")
	_run.pressed.connect(func(): command.emit({"t": "run", "on": not snapshot.you.run}))
	orbs.add_child(_run)
	minimap = Minimap.new()
	minimap.size_flags_horizontal = SIZE_EXPAND | SIZE_SHRINK_END
	minimap.walk_to.connect(func(t): command.emit({"t": "walk", "x": t.x, "y": t.y}))
	top.add_child(minimap)
	_objective = Label.new()
	_objective.position = Vector2(8, 30)
	_objective.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_objective.add_theme_font_size_override("font_size", 13)
	_objective.add_theme_color_override("font_color", GOLD)
	_objective.add_theme_color_override("font_outline_color", Color.BLACK)
	_objective.add_theme_constant_override("outline_size", 4)
	add_child(_objective)
	_area = _label("", GOLD)
	_area.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_area.clip_text = true
	col.add_child(_area)
	_status = Label.new()
	_status.add_theme_font_size_override("font_size", 12)
	col.add_child(_status)
	var above := _tab_row(col, [["combat", "Combat"], ["skills", "Skills"], ["quests", "Quests"], ["inventory", "Items"], ["equipment", "Worn"]])
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(scroll)
	_tab_box = VBoxContainer.new()
	_tab_box.size_flags_horizontal = SIZE_EXPAND_FILL
	scroll.add_child(_tab_box)
	var below := _tab_row(col, [["devotion", "Devotion"], ["magic", "Magic"], ["emotes", "Emotes"], ["music", "Music"], ["sound", "Settings"]])
	for entry in [["map", "Map", toggle_map], ["logout", "Menu", func(): quit_to_menu.emit()]]:
		var b := Widgets.IconButton.new(entry[0], entry[1])
		b.pressed.connect(entry[2])
		orbs.add_child(b)

	var chat_panel := PanelContainer.new()
	chat_panel.add_theme_stylebox_override("panel", style(PARCHMENT, Color("#5a4c36"), 6))
	chat_panel.set_anchors_preset(PRESET_BOTTOM_LEFT)
	chat_panel.offset_top = -184
	chat_panel.offset_bottom = 0
	chat_panel.offset_right = 600
	add_child(chat_panel)
	var chat_col := VBoxContainer.new()
	chat_panel.add_child(chat_col)
	_log = RichTextLabel.new()
	_log.add_theme_color_override("default_color", INK)
	_log.size_flags_vertical = SIZE_EXPAND_FILL
	_log.scroll_following = true
	chat_col.add_child(_log)
	_chat = LineEdit.new()
	_chat.placeholder_text = "Press Enter to chat"
	_chat.max_length = 120
	_chat.text_submitted.connect(func(text):
		var cmd := parse_chat(text, _reply_to)
		if cmd.has("help"):
			log_line(cmd.help)
		elif not cmd.is_empty():
			command.emit(cmd)
		_chat.clear()
		_chat.release_focus())
	chat_col.add_child(_chat)
	var filters := HBoxContainer.new()
	filters.add_theme_constant_override("separation", 2)
	chat_col.add_child(filters)
	for entry in [["all", "All"], ["game", "Game"], ["chat", "Public"], ["private", "Private"]]:
		var key: String = entry[0]
		var b := _button(entry[1], func(): _show_lines(key))
		b.size_flags_horizontal = SIZE_EXPAND_FILL
		b.add_theme_font_size_override("font_size", 11)
		filters.add_child(b)
		_filters[key] = b
	_show_lines("all")

	_dialogue = PanelContainer.new()
	_dialogue.add_theme_stylebox_override("panel", style(PARCHMENT, Color("#7a5a2c"), 4))
	_dialogue.set_anchors_preset(PRESET_BOTTOM_LEFT)
	_dialogue.offset_top = -250
	_dialogue.offset_right = 600
	_dialogue.visible = false
	add_child(_dialogue)

	_window = PanelContainer.new()
	_window.visible = false
	add_child(_window)

	_info = PanelContainer.new()
	_info.visible = false
	add_child(_info)

	_creator = PanelContainer.new()
	_creator.visible = false
	add_child(_creator)

	_menu = ChooseMenu.new()
	add_child(_menu)

const CHAT_HELP := "/w Name, message   /r reply   /friend Name   /unfriend Name"

## What a typed line asks for: a command, {"help": text}, or nothing.
static func parse_chat(text: String, reply_to: String) -> Dictionary:
	var line := text.strip_edges()
	if line == "":
		return {}
	if not line.begins_with("/"):
		return {"t": "chat", "text": line}
	var word := line.get_slice(" ", 0).to_lower()
	var rest := line.substr(word.length()).strip_edges()
	match word:
		"/w":
			var comma := rest.find(",")
			if comma > 0 and rest.substr(comma + 1).strip_edges() != "":
				return {"t": "whisper", "to": rest.left(comma).strip_edges(), "text": rest.substr(comma + 1).strip_edges()}
		"/r":
			if reply_to != "" and rest != "":
				return {"t": "whisper", "to": reply_to, "text": rest}
		"/friend", "/unfriend":
			if rest != "":
				return {"t": "friend", "op": "add" if word == "/friend" else "remove", "name": rest}
	return {"help": CHAT_HELP}

## Puts the start of a private message in the chat box.
func start_message(who: String) -> void:
	_chat.text = "/w %s, " % who
	_chat.grab_focus()
	_chat.caret_column = _chat.text.length()

## What is being looked for in the bank, kept while the window is redrawn.
var _bank_search := ""
var _show_all := false  # every quest that can be started, not just a few
const OFFERED := 6
var _bank_box: LineEdit

func typing() -> bool:
	return _chat.has_focus() or (is_instance_valid(_bank_box) and _bank_box.has_focus()) or is_instance_valid(_amount)

## Whether an item answers to what was typed: part of its name, or of the kind
## of thing it is.
static func bank_match(item: String, search: String) -> bool:
	var wanted := search.strip_edges().to_lower()
	if wanted == "":
		return true
	var def := DB.item(item)
	var kinds: Array = [def.name, str(def.get("slot", "")), "food" if def.has("heal") else ""]
	return kinds.any(func(k): return wanted in str(k).to_lower())

func focus_chat() -> void:
	_chat.grab_focus()

## Species, colours and (offline) a name, chosen once. The figure in the world
## shows the choice as soon as you confirm.
func _show_creator() -> void:
	_clear(_creator)
	var col := VBoxContainer.new()
	_creator.add_child(col)
	col.add_child(_label("Who walks into Greenriver?", GOLD))
	var name_edit := LineEdit.new()
	name_edit.placeholder_text = "Your name"
	name_edit.max_length = 12
	name_edit.text = _choice.name
	name_edit.visible = offline
	name_edit.text_changed.connect(func(t): _choice.name = t)
	col.add_child(name_edit)
	var grid := _grid(2)
	col.add_child(grid)
	for id in PlayerState.SPECIES:
		var key: String = id
		var b := _button(PlayerState.SPECIES[id], func():
			_choice.species = key
			_show_creator())
		b.toggle_mode = true
		b.button_pressed = _choice.species == key
		b.custom_minimum_size.x = 190
		grid.add_child(b)
	for part in PlayerState.LOOKS:
		var key: String = part
		col.add_child(_button("%s: %d of %d" % [key.capitalize(), _choice[key] + 1, PlayerState.LOOKS[key].size()], func():
			_choice[key] = (_choice[key] + 1) % PlayerState.LOOKS[key].size()
			_show_creator()))
	var preview := SubViewportContainer.new()
	var viewport := SubViewport.new()
	viewport.size = Vector2i(386, 170)
	viewport.own_world_3d = true
	viewport.transparent_bg = true
	preview.add_child(viewport)
	var skin: String = Models.SPECIES_SKIN[_choice.species][_choice.skin] if Models.SPECIES_SKIN.has(_choice.species) else PlayerState.LOOKS.skin[_choice.skin]
	var figure := Models.character(_choice.species, {"skin": skin, "cloth": PlayerState.LOOKS.tunic[_choice.tunic], "hair": PlayerState.LOOKS.hair[_choice.hair]},
		{"body": "traveller_tunic", "legs": "traveller_hose"})
	figure.rotation.y = 0.35
	viewport.add_child(figure)
	var cam := Camera3D.new()
	cam.fov = 30
	cam.position = Vector3(0, 1.05, 3.6)
	cam.rotation.x = -0.04
	viewport.add_child(cam)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-35, 30, 0)
	viewport.add_child(sun)
	col.add_child(preview)
	col.add_child(_button("Begin", func():
		var c := _choice.duplicate()
		c.t = "create"
		command.emit(c)))
	_creator.visible = true
	_place.call_deferred(_creator)

func info_open() -> bool:
	return _info.visible

func close_info() -> void:
	_info.visible = false
	_info_key = ""

## Opens a local window; asking for the one already showing closes it.
func _open_info(key: String, title: String, body: Control) -> void:
	if _info_key == key:
		close_info()
		body.free()
		return
	_info_key = key
	_clear(_info)
	var col := VBoxContainer.new()
	_info.add_child(col)
	var head := HBoxContainer.new()
	col.add_child(head)
	var label := _label(title, GOLD)
	label.size_flags_horizontal = SIZE_EXPAND_FILL
	head.add_child(label)
	head.add_child(_button("Close", close_info))
	col.add_child(body)
	_info.visible = true
	_place.call_deferred(_info)

func toggle_map() -> void:
	if snapshot.is_empty():
		return
	var at := minimap.centre
	var region := RegionMap.new(view.map, at, get_viewport().get_visible_rect().size - Vector2(PANEL_W + 60, 110))
	for mark in snapshot.you.marks:
		if mark.begins_with("place:"):
			region.found[mark.substr(6)] = true
	var pile: Dictionary = snapshot.get("pile", {})
	if not pile.is_empty() and pile.map == view.map.id:
		region.pile = pile.pos
	if not _way.is_empty():
		region.goal = _way.tile
		region.goal_text = _way.label
	region.walk_to.connect(func(t): command.emit({"t": "walk", "x": t.x, "y": t.y}))
	_open_info("map", view.map.def.name + "  (scroll to zoom)", region)

## A manuscript, a page at a time. Visions look unlike paper.
func show_book(id: String, page: int = 0) -> void:
	var book: Dictionary = DB.table("books")[id]
	page = clampi(page, 0, book.pages.size() - 1)
	var vision: bool = book.get("vision", false)
	var sheet := PanelContainer.new()
	sheet.add_theme_stylebox_override("panel", style(Color("#0f2a24") if vision else PARCHMENT, GOLD, 4))
	var col := VBoxContainer.new()
	sheet.add_child(col)
	var ink := Color("#d8f4e4") if vision else INK
	col.add_child(_label(book.author, Color(ink, 0.7), 430))
	var text := _label(book.pages[page], ink, 430)
	text.custom_minimum_size.y = 230
	col.add_child(text)
	var row := HBoxContainer.new()
	col.add_child(row)
	var back := _button("Previous page", func(): _turn(id, page - 1))
	back.disabled = page == 0
	row.add_child(back)
	var count := _label("%d of %d" % [page + 1, book.pages.size()], ink)
	count.size_flags_horizontal = SIZE_EXPAND_FILL
	count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	row.add_child(count)
	var on := _button("Next page", func(): _turn(id, page + 1))
	on.disabled = page == book.pages.size() - 1
	row.add_child(on)
	_open_info("book:%s:%d" % [id, page], book.title, sheet)

## What a shrine's faith holds, what it gives, and the choice.
func show_faith(id: String) -> void:
	var faith: Dictionary = DB.table("faiths")[id]
	var held: String = snapshot.you.faith
	var col := VBoxContainer.new()
	col.add_child(_label(faith.tenet, Color("#f3e7c9"), 430))
	col.add_child(_label(faith.blessing, Color("#9df2d0"), 430))
	var rite: Dictionary = DB.table("quests")[faith.rite]
	var ready: bool = snapshot.you.quests.get(faith.rite, {}).get("done", false)
	if held == id:
		col.add_child(_label("You hold to this way.", Color("#ffd23a"), 430))
		col.add_child(_button("Set it down", func(): command.emit({"t": "faith", "id": ""})))
	else:
		var take := _button("Take up this way", func(): command.emit({"t": "faith", "id": id}))
		take.disabled = not ready
		col.add_child(take)
		if not ready:
			col.add_child(_label("First complete %s: speak with %s." % [rite.name, DB.table("npcs")[rite.giver].name], Color("#c8b89a"), 430))
		elif held != "":
			col.add_child(_label("You would set down %s. None of them will hold it against you." % DB.table("faiths")[held].name, Color("#c8b89a"), 430))
	_open_info("faith:%s:%s" % [id, held], faith.name.trim_prefix("the ").left(1).to_upper() + faith.name.trim_prefix("the ").substr(1), col)

func _turn(id: String, page: int) -> void:
	show_book.call_deferred(id, page)

## The whole game on one page, for whoever wants it.
const HELP := [
	["Moving", "Left-click to walk. Ctrl and click runs there once; the boot by the map turns running on. Arrow keys or middle-drag turn the camera, the wheel zooms. Click the little map or the world map to walk far."],
	["Doing", "Left-click does the usual thing; right-click shows every choice. The gold diamond leads to your next step; click a quest in the journal to follow that one."],
	["Fighting", "The combat tab sets your stance, which decides the skill trained, and holds your special attack. Eat by clicking food. Red ground is about to erupt: move."],
	["Travel", "Read the Book of the Way Home to return to Aurelheim. Moorings let you sail once you own a boat. Gates in the square lead to lands you have already reached."],
	["Keeping", "Banks hold what you cannot carry. If you die you keep your three most valuable things; the rest waits where you fell, for a short while."],
	["Training", "Every skill lists what opens at each level: click it on the skills tab. Guilds open at level 60. Trimming benches put coloured edges on plate."],
	["Rewards", "Gathering sometimes turns up a gem, nest or casket. Garran in the square sets hunts for points. Creatures drop clue scrolls that start treasure trails."],
	["Diaries", "Each land has a short list of tasks, on the quest tab. Finish a whole list for its cloak and coins."],
	["Belonging", "Each religion has a shrine and a first quest, then a knighthood with armour of its own. You may hold one at a time, or none."],
]

func show_diaries() -> void:
	var you: Dictionary = snapshot.you
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(460, 340)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var col := VBoxContainer.new()
	scroll.add_child(col)
	var diaries := DB.table("diaries")
	for key in Diary.order():
		var diary: Dictionary = diaries[key]
		var finished: bool = you.marks.has("diary:" + key)
		col.add_child(_label("%s  %d/%d%s" % [diary.name, Diary.count(diary, you), diary.tasks.size(), "  (complete)" if finished else ""], GOLD))
		for task in diary.tasks:
			var ticked := finished or Diary.done(task, you)
			col.add_child(_label("%s %s" % ["[x]" if ticked else "[  ]", task[0]], Color("#8dffc0") if ticked else Color("#f3e7c9"), 440))
		col.add_child(_label("Reward: %s and %d coins." % [DB.item(diary.cloak).name, int(diary.coins)], Color("#d8ccae"), 440))
	_open_info("diaries", "Achievement diaries", scroll)

func show_help() -> void:
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(460, 340)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var col := VBoxContainer.new()
	scroll.add_child(col)
	for part in HELP:
		col.add_child(_label(part[0], GOLD))
		col.add_child(_label(part[1], Color("#f3e7c9"), 440))
	_open_info("help", "How to play", scroll)

func show_guide(skill: String) -> void:
	var level := Skills.level_for_xp(snapshot.you.xp[skill])
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(440, 300)
	var list := VBoxContainer.new()
	scroll.add_child(list)
	for entry in Guide.unlocks(skill):
		var color := Color("#f3e7c9") if level >= entry[0] else Color("#9a8f7a")
		var row := HBoxContainer.new()
		var picture := TextureRect.new()
		picture.custom_minimum_size = Vector2(32, 30)
		picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		picture.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		if entry[2] != "":
			picture.texture = Icons.texture(entry[2])
			if level < entry[0]:
				picture.modulate = Color(0.55, 0.55, 0.55)
		row.add_child(_label("%2d" % entry[0], color, 28))
		row.add_child(picture)
		row.add_child(_label(entry[1], color, 340))
		list.add_child(row)
	_open_info("skill:" + skill, "%s (level %d)" % [Skills.title(skill), level], scroll)

## What is in hand, what can be taken up and where, and what is behind you.
func _journal(you: Dictionary) -> void:
	var quests := DB.table("quests")
	for riddle in you.get("riddles", []):
		_tab_box.add_child(_label("Trail: %s" % riddle, Color("#ffe8a8"), 200))
	var hunt: Dictionary = you.get("hunt", {})
	if not hunt.is_empty():
		var lead := _button("%sHunt: %d/%d %s" % ["> " if tracked == HUNT else "", int(hunt.total) - int(hunt.left), hunt.total, DB.table("npcs")[hunt.foe].name], func():
			tracked = "" if tracked == HUNT else HUNT
			_tab_stamp = ""
			_refresh_tab())
		lead.clip_text = true
		lead.custom_minimum_size.x = 200
		lead.add_theme_color_override("font_color", Color("#8dffc0"))
		lead.tooltip_text = "Click to be led to your quarry."
		_tab_box.add_child(lead)
	if int(you.get("hunt_points", 0)) > 0:
		_tab_box.add_child(_label("Hunt points: %d" % you.hunt_points, Color("#d8ccae"), 200))
	var diaries := DB.table("diaries")
	var book := _button("Achievement diaries (%d/%d)" % [diaries.keys().filter(func(k): return you.marks.has("diary:" + k)).size(), diaries.size()], show_diaries)
	book.custom_minimum_size.x = 200
	_tab_box.add_child(book)
	_tab_box.add_child(_label("Click a quest to be led to it.", Color("#a89c80"), 200))
	var active := Wayfinder.active(you)
	if not active.is_empty():
		_tab_box.add_child(_label("In progress", GOLD))
		for id in active:
			_quest_line(id, GOLD, _progress(you, id))
	var map_id: String = snapshot.map
	var open := Wayfinder.suggested(you, map_id, minimap.centre)
	if not open.is_empty():
		_tab_box.add_child(_label("You can start", GOLD))
		for id in open.slice(0, open.size() if _show_all else OFFERED):
			var giver: String = quests[id].giver
			var at := Wayfinder.step(you, id, map_id, minimap.centre)
			var where: String = " in %s" % Wayfinder.place(at.map, at.pos) if at.has("map") else ""
			var worst := Wayfinder.danger(id)
			var hard := worst > int(you.level) + Wayfinder.HARD
			var fight := "" if worst == 0 else "\n%s: level %d" % ["Hard fight" if hard else "Fighting", worst]
			_quest_line(id, Color("#c87860") if hard else Color("#ff9a7a"), "%s%s%s" % [DB.table("npcs")[giver].name, where, fight])
		if open.size() > OFFERED:
			_tab_box.add_child(_button("Show fewer" if _show_all else "Show %d more" % (open.size() - OFFERED), func():
				_show_all = not _show_all
				_tab_stamp = ""
				_refresh_tab()))
	var done: Array = you.quests.keys().filter(func(id): return quests.has(id) and you.quests[id].done and quests[id].campaign == you.campaign and not quests[id].get("repeat", false))
	if not done.is_empty():
		var toggle := _button("%s %d completed" % ["Hide" if _show_done else "Show", done.size()], func():
			_show_done = not _show_done
			_tab_stamp = ""
			_refresh_tab())
		_tab_box.add_child(toggle)
		if _show_done:
			for id in done:
				_tab_box.add_child(_label(quests[id].name, Color("#5ee06a"), 200))

func _quest_line(id: String, color: Color, text: String) -> void:
	var key := id
	var b := _button(("> " if tracked == id else "") + DB.table("quests")[id].name, func():
		tracked = "" if tracked == key else key
		_tab_stamp = ""
		_refresh_tab())
	b.clip_text = true
	b.custom_minimum_size.x = 200
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.tooltip_text = DB.table("quests")[id].name
	b.add_theme_color_override("font_color", color)
	_tab_box.add_child(b)
	_tab_box.add_child(_label(text, Color("#d8ccae"), 200))

## The journal entry for a quest in hand, with its counts.
func _progress(you: Dictionary, id: String) -> String:
	var state: Dictionary = you.quests[id]
	var stage: Dictionary = DB.table("quests")[id].stages[state.stage]
	var text: String = stage.journal
	if stage.has("kill"):
		text += " (%d/%d)" % [state.kills, stage.kill.count]
	for item in stage.get("bring", {}):
		var have := 0
		for held in you.inv:
			if held != null and held[0] == item:
				have += held[1]
		text += "\n%s: %d/%d" % [DB.item(item).name, mini(have, stage.bring[item]), stage.bring[item]]
	if stage.has("visit"):
		text += "\nDone %d of %d" % [stage.visit.filter(func(m): return you.marks.has(m)).size(), stage.visit.size()]
	for book in stage.get("read", []):
		text += "\n%s %s" % ["[x]" if you.lore.has(book) else "[ ]", DB.table("books")[book].title]
	return text

## A line saying who has a story to tell, once standing and earlier chapters allow.
func _tale_waiting(you: Dictionary, faction: String) -> String:
	for id in DB.table("quests"):
		var q: Dictionary = DB.table("quests")[id]
		if q.get("faction", "") != faction or not q.has("standing") or you.quests.has(id):
			continue
		var needs: Array = q.requires if q.requires is Array else ([] if q.requires == "" else [q.requires])
		if you.faction.get(faction, 0) >= int(q.standing) and needs.all(func(n): return you.quests.get(n, {}).get("done", false)):
			return "  %s has something to ask you." % DB.table("npcs")[q.giver].name
	return ""

## The speaker's head and shoulders, turned a little to one side.
func _portrait(npc: String) -> Control:
	var def: Dictionary = DB.table("npcs")[npc]
	var frame := SubViewportContainer.new()
	frame.custom_minimum_size = Vector2(96, 112)
	frame.size_flags_vertical = SIZE_SHRINK_CENTER
	var port := SubViewport.new()
	port.size = Vector2i(96, 112)
	port.own_world_3d = true
	port.transparent_bg = true
	frame.add_child(port)
	var light := WorldEnvironment.new()
	light.environment = Environment.new()
	light.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	light.environment.ambient_light_color = Style.SHADOW
	light.environment.ambient_light_energy = 0.7
	port.add_child(light)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-30, 30, 0)
	sun.light_color = Style.SUN
	port.add_child(sun)
	var figure := Models.character(def.look, def.colors, def.get("wears", {}), def)
	figure.rotation.y = 0.45
	port.add_child(figure)
	var tall := 1.14 if def.look == "mantid" else (0.95 if def.look == "goblin" else 1.5)
	var eye := Camera3D.new()
	eye.fov = 26
	eye.position = Vector3(0, tall, 1.75)
	port.add_child(eye)
	return frame

## "Enter amount": hands the number typed to `then`. "2k" means two thousand.
func ask_amount(then: Callable) -> void:
	_close_amount()
	var panel := PanelContainer.new()
	var col := VBoxContainer.new()
	panel.add_child(col)
	col.add_child(_label("Enter amount:", GOLD))
	var box := LineEdit.new()
	box.max_length = 9
	box.custom_minimum_size.x = 180
	col.add_child(box)
	add_child(panel)
	panel.position = (Vector2(size.x - PANEL_W, size.y) - Vector2(200, 70)) / 2.0
	_amount = box
	box.text_submitted.connect(func(text: String):
		var n := amount_from(text)
		_close_amount()
		if n > 0:
			then.call(n))
	box.gui_input.connect(func(event: InputEvent):
		if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
			box.accept_event()
			_close_amount())
	box.focus_exited.connect(_close_amount)
	box.grab_focus.call_deferred()

func _close_amount() -> void:
	if is_instance_valid(_amount):
		var panel := _amount.get_parent().get_parent()
		_amount = null
		panel.queue_free()

## 0 for anything that is not a plain count.
static func amount_from(text: String) -> int:
	var t := text.strip_edges().to_lower()
	var times := 1
	if t.ends_with("k"):
		times = 1000
		t = t.left(-1)
	elif t.ends_with("m"):
		times = 1000000
		t = t.left(-1)
	return clampi(int(t) * times, 0, 1000000000) if t.is_valid_int() else 0

## entries: [[label, Callable], ...]
func open_menu(entries: Array) -> void:
	_menu.open(entries + [["Cancel", func(): pass]], get_local_mouse_position())

## `kind` is "game", "chat" or "private", for the filters under the box.
func log_line(text: String, color: Color = INK, kind: String = "game") -> void:
	_lines.append([text, color, kind])
	if _lines.size() > LOG_LINES:
		_lines = _lines.slice(_lines.size() - LOG_LINES)
	if _filter == "all" or _filter == kind:
		_write(text, color)

func _write(text: String, color: Color) -> void:
	_log.push_color(color)
	_log.add_text(("\n" if _log.get_parsed_text() != "" else "") + text)
	_log.pop()

func _show_lines(kind: String) -> void:
	_filter = kind
	for key in _filters:
		_filters[key].add_theme_color_override("font_color", Color("#ffd23a") if key == kind else Color("#d8ccae"))
	_log.clear()
	for line in _lines:
		if kind == "all" or line[2] == kind:
			_write(line[0], line[1])

static func _button(text: String, pressed: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = FOCUS_NONE
	b.pressed.connect(pressed)
	return b

static func _label(text: String, color: Color = Color("#f3e7c9"), wrap: float = 0.0) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_color_override("font_color", color)
	if wrap > 0.0:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size.x = wrap
	return l

static func _grid(columns: int) -> GridContainer:
	var g := GridContainer.new()
	g.columns = columns
	g.add_theme_constant_override("h_separation", 2)
	g.add_theme_constant_override("v_separation", 2)
	return g

static func _clear(node: Node) -> void:
	for child in node.get_children():
		node.remove_child(child)
		child.queue_free()

# ------------------------------------------------------------------ updates

func apply(s: Dictionary) -> void:
	# The map is of one region, so it closes when you leave.
	if _info_key == "map" and not snapshot.is_empty() and snapshot.map != s.map:
		close_info()
	snapshot = s
	var you: Dictionary = s.you
	var me: Dictionary = {}
	for p in s.players:
		if p.id == you.id:
			me = p
	_health.set_value(you.hp, me.get("max_hp", you.hp))
	_devotion_orb.set_value(you.devotion, you.max_devotion)
	_devotion_orb.lit = you.active != ""
	_run.set_value(you.energy, 100)
	_run.lit = you.run
	_run.queue_redraw()
	var here := view.map.place_at(minimap.centre)
	_area.text = here if here != "" else view.map.style_at(minimap.centre).name
	_area.tooltip_text = _area.text
	_status.text = "Combat level: %d" % you.level
	if you.get("aboard", false):
		_status.text += "\nSailing (click a mooring to go ashore)"
	if you.get("venom", false):
		_status.text += "\nPoisoned: drink a healing draught"
	if s.get("festival", false):
		_status.text += "\nFestival of the Rising River"
	var pile: Dictionary = s.get("pile", {})
	if not pile.is_empty():
		_status.text += "\nDropped items: %d:%02d left (%s)" % [pile.seconds / 60, pile.seconds % 60,
			"here" if pile.map == s.map else DB.table("maps")[pile.map].name.get_slice(",", 0)]
	for event in s.events:
		match event.t:
			"msg":
				log_line(event.text)
			"chat":
				if ignored.has(event.from.to_lower()):
					continue
				log_line("%s: %s" % [event.from, event.text], Color("#0f4a8a"), "chat")
				_says.append({"name": event.from, "text": event.text, "life": 4.0})
			"whisper":
				if ignored.has(event.from.to_lower()):
					continue
				_reply_to = event.from
				log_line("From %s: %s" % [event.from, event.text], Color("#8a2a7a"), "private")
			"whispered":
				log_line("To %s: %s" % [event.to, event.text], Color("#8a2a7a"), "private")
			"xp":
				_add_drop(event.skill, event.amount)
			"level":
				_banner = {"text": "Level up!  %s %d" % [Skills.title(event.skill), event.level], "life": 3.0}
			"hit":
				var at := Vector2i(event.x, event.y)
				var slot := _hits.filter(func(h): return h.tile == at).size() % 4
				# the blow lands partway through the swing, a shot when it arrives
				_hits.append({"tile": at, "dmg": event.dmg, "slot": slot, "wait": 0.28, "life": 1.3})
	var hint := hints.check(s)
	if hint != "":
		log_line("Hint: " + hint, Color("#7a4a08"))
	if minimap.flag != Minimap.NOWHERE:
		_still = 0 if not me.get("steps", []).is_empty() else _still + 1
		if me.get("pos", Vector2i.ZERO) == minimap.flag or _still > 3:
			minimap.flag = Minimap.NOWHERE
			_still = 0
	_charge_book(s.you.recall)
	_point_the_way(s, me.get("pos", minimap.centre))
	minimap.view = view
	minimap.snapshot = s
	minimap.centre = me.get("pos", minimap.centre)
	minimap.queue_redraw()
	_refresh_tab()
	_refresh_windows()
	if not you.created and not _creator.visible:
		_show_creator()
	elif you.created and _creator.visible:
		_creator.visible = false

## Finds the tracked quest's next step and says it, with a marker to follow.
func _point_the_way(s: Dictionary, here: Vector2i) -> void:
	var you: Dictionary = s.you
	var quests := DB.table("quests")
	var state: Dictionary = you.quests.get(tracked, {})
	if tracked != "" and tracked != HUNT and (not quests.has(tracked) or quests[tracked].campaign != you.campaign or state.get("done", false)):
		tracked = ""
	# A newly taken hunt is led to until something else is chosen.
	var hunting: bool = not you.get("hunt", {}).is_empty()
	if hunting and not _was_hunting:
		tracked = HUNT
	elif not hunting and tracked == HUNT:
		tracked = ""
	_was_hunting = hunting
	var id := tracked
	if id == "":
		var open: Array = Wayfinder.active(you) + Wayfinder.available(you)
		id = open[0] if not open.is_empty() else ""
	_way = {}
	_objective.text = ""
	minimap.goal = Minimap.NOWHERE
	if id == "" or not audio.markers_on:
		return
	var step := Wayfinder.hunt(you, s.map, here) if id == HUNT else Wayfinder.step(you, id, s.map, here)
	if step.is_empty():
		return
	var line: String = "%s: %s" % ["Hunt" if id == HUNT else quests[id].name, step.text]
	var way := Wayfinder.towards(s.map, here, step)
	if not way.is_empty():
		var label: String = step.text if way.door == "" else way.door
		if Wayfinder.place(s.map, here) != Wayfinder.place(step.map, step.pos):
			line += "  (%s)" % Wayfinder.place(step.map, step.pos)
		line += "\n" + (_bearing(here, way.pos) if way.door == "" else "Through: %s, %s" % [way.door, _bearing(here, way.pos)])
		_way = {"tile": way.pos, "label": label}
		minimap.goal = way.pos
	_objective.text = line

static func _bearing(from: Vector2i, to: Vector2i) -> String:
	var d := to - from
	var far := maxi(absi(d.x), absi(d.y))
	if far <= 3:
		return "right here"
	var words := ["east", "south-east", "south", "south-west", "west", "north-west", "north", "north-east"]
	return "%d paces %s" % [far, words[posmod(roundi(Vector2(d).angle() / (PI / 4.0)), 8)]]

## 1234567 as "1,234,567".
static func _grouped(n: int) -> String:
	var s := str(n)
	for i in range(s.length() - 3, 0, -3):
		s = s.insert(i, ",")
	return s

func _add_drop(skill: String, amount: int) -> void:
	for drop in _drops:
		if drop.skill == skill and drop.life > 1.3:
			drop.amount += amount
			return
	_drops.append({"skill": skill, "amount": amount, "life": 1.6})

## A picture of what a recipe makes, dimmed until it can be made.
func _recipe_cell(r: Dictionary, index: int) -> Button:
	var needs: Array = []
	var ready := Skills.level_for_xp(snapshot.you.xp[r.skill]) >= int(r.level)
	for item in r.inputs:
		needs.append("%d %s" % [r.inputs[item], DB.item(item).name.to_lower()])
		var held := 0
		for slot in snapshot.you.inv:
			if slot != null and slot[0] == item:
				held += int(slot[1])
		ready = ready and held >= int(r.inputs[item])
	var make := func(qty: int) -> Callable:
		return func(): command.emit({"t": "craft", "index": index, "qty": qty})
	var b := _button("", make.call(10000))
	b.gui_input.connect(func(event: InputEvent):
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
			open_menu([["Make 1 %s" % r.name, make.call(1)], ["Make 5", make.call(5)], ["Make 10", make.call(10)], ["Make X", func(): ask_amount(func(n): make.call(n).call())], ["Make All", make.call(10000)]]))
	b.icon = Icons.texture(r.output if r.output != "" else r.inputs.keys()[0])
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	b.custom_minimum_size = Vector2(58, 50)
	b.tooltip_text = "%s\n%s %d\nNeeds %s\nRight-click to choose how many" % [r.name, Skills.title(r.skill), r.level, ", ".join(needs)]
	if not ready:
		b.modulate = Color(0.55, 0.55, 0.55)
	return b

## The line in the corner for an item under the pointer: "Eat Bread / 3 more".
func describe_item(slot: ItemSlot) -> Array:
	var name: String = DB.item(slot.item).name
	var parts: Array = []
	var more := 0
	var held: int = _using
	if held >= 0 and slot.index >= 0 and not snapshot.is_empty() and snapshot.you.inv[held] != null:
		return [["Use %s -> " % DB.item(snapshot.you.inv[held][0]).name, Color.WHITE], [name, Color("#ff9040")]]
	if slot.index >= 0 and not snapshot.is_empty():
		var entries := _inventory_entries(slot.index, slot.item)
		parts.append([entries[0][0] + " ", Color.WHITE])
		more = entries.size() - 1
	elif slot.note != "":
		parts.append(["Remove ", Color.WHITE])
	parts.append([name, Color("#ff9040")])
	if more > 0:
		parts.append([" / %d more options" % more, Color("#d8d8d8")])
	return parts

func _slot_of(item: String) -> int:
	var inv: Array = snapshot.you.inv
	for i in inv.size():
		if inv[i] != null and inv[i][0] == item:
			return i
	return -1

func _examine_item(item: String) -> Callable:
	var def := DB.item(item)
	return func(): log_line("%s (Worth about %d stellar marks.)" % [def.examine, def.value])

func _inventory_entries(slot: int, item: String) -> Array:
	var def := DB.item(item)
	var entries: Array = []
	var ui: Dictionary = snapshot.you.ui
	var send := func(cmd: Dictionary) -> Callable:
		return func(): command.emit(cmd)
	var item_cmd := func(action: String) -> Callable:
		return send.call({"t": "item", "slot": slot, "action": action})
	var amounts := [["1", 1], ["5", 5], ["10", 10], ["All", 1000000000]]
	match ui.type:
		"bank":
			for a in amounts:
				entries.append(["Deposit %s" % a[0], send.call({"t": "bank", "op": "deposit", "slot": slot, "qty": a[1]})])
			entries.append(["Deposit X", func(): ask_amount(func(n): command.emit({"t": "bank", "op": "deposit", "slot": slot, "qty": n}))])
		"shop":
			for a in amounts:
				entries.append(["Sell %s (%d each)" % [a[0], Sim.sell_price(item)], send.call({"t": "shop", "op": "sell", "slot": slot, "qty": a[1]})])
			entries.append(["Sell X", func(): ask_amount(func(n): command.emit({"t": "shop", "op": "sell", "slot": slot, "qty": n}))])
		"trade":
			for a in amounts:
				entries.append(["Offer %s" % a[0], send.call({"t": "trade", "op": "offer", "slot": slot, "qty": a[1]})])
			entries.append(["Offer X", func(): ask_amount(func(n): command.emit({"t": "trade", "op": "offer", "slot": slot, "qty": n}))])
		_:
			if def.has("slot"):
				entries.append(["Equip", item_cmd.call("equip")])
			if def.has("heal"):
				entries.append(["Eat", item_cmd.call("eat")])
			if def.has("bury"):
				entries.append(["Bury", item_cmd.call("bury")])
			if def.get("lights", false):
				entries.append(["Use", func(): _using = slot])
			if def.has("fire"):
				var box := _slot_of("tinderbox")
				if box >= 0:
					entries.append(["Light", send.call({"t": "use", "a": box, "b": slot})])
			if def.get("recall", false) or def.has("clue"):
				entries.append(["Read", item_cmd.call("read")])
			if def.has("clue"):
				entries.append(["Dig", item_cmd.call("dig")])
			if def.has("open"):
				entries.append(["Open", item_cmd.call("open")])
			entries.append(["Drop", item_cmd.call("drop")])
			entries.append(["Drop all of these", send.call({"t": "drop_all", "slot": slot})])
	entries.append(["Examine", _examine_item(item)])
	return entries

## The book in the pack shows how long until it can be read again.
func _charge_book(ticks: int) -> void:
	if not is_instance_valid(_book_slot):
		return
	var left := int(ceil(ticks * Sim.TICK))
	_book_slot.wait = "" if left == 0 else "%d:%02d" % [left / 60, left % 60]
	_book_slot.tooltip_text = "Book of the Way Home (%s)" % ("ready: read it to go to Aurelheim" if left == 0 else "recharging, " + _book_slot.wait)
	_book_slot.queue_redraw()

func _refresh_tab() -> void:
	if snapshot.is_empty():
		return
	for key in _tab_buttons:
		_tab_buttons[key].active = key == tab
		_tab_buttons[key].queue_redraw()
	var you: Dictionary = snapshot.you
	var data = {"inventory": [you.inv, you.ui.type], "equipment": [you.equip, you.look], "skills": you.xp,
		"quests": [you.quests, you.marks.size(), you.get("riddles", []), you.get("hunt", {}), you.inv, you.faction, you.lore, you.marks, tracked, _show_done, _show_all, you.level, snapshot.map, minimap.centre / 24], "combat": [you.stance, you.retaliate, you.equip.get("weapon", ""), you.level, you.special, you.special_armed], "magic": [you.spell, you.xp.sorcery], "devotion": [you.active, you.xp.devotion, you.xp.resonance, you.quests],
		"emotes": [], "music": [you.marks.size(), audio.chosen], "sound": [audio.look, audio.music_on, audio.sound_on, audio.volume, audio.detail, audio.markers_on, hints.enabled, online, you.friends]}[tab]
	var stamp := tab + var_to_str(data)
	if stamp == _tab_stamp:
		return
	_tab_stamp = stamp
	_clear(_tab_box)
	match tab:
		"inventory":
			var grid := _grid(4)
			_tab_box.add_child(grid)
			for i in PlayerState.INV_SIZE:
				var held = you.inv[i]
				var slot := ItemSlot.new(held[0] if held else "", held[1] if held else 0, i)
				if held and held[0] == PlayerState.BOOK:
					_book_slot = slot
					_charge_book(you.recall)
				slot.draggable = true
				slot.dragged_onto.connect(func(from): command.emit({"t": "swap", "a": from, "b": i}))
				if held:
					var item: String = held[0]
					slot.picked.connect(func(button):
						var entries := _inventory_entries(i, item)
						if button == MOUSE_BUTTON_LEFT and Input.is_key_pressed(KEY_SHIFT) and snapshot.you.ui.type == "":
							command.emit({"t": "item", "slot": i, "action": "drop"})
						elif button == MOUSE_BUTTON_LEFT and _using >= 0:
							if _using != i:
								command.emit({"t": "use", "a": _using, "b": i})
							_using = -1
						elif button == MOUSE_BUTTON_LEFT:
							entries[0][1].call()
						else:
							open_menu(entries))
				grid.add_child(slot)
		"equipment":
			var bonus := {"power": 0, "accuracy": 0, "defence": 0}
			# Laid out as they are worn.
			var grid := _grid(3)
			grid.size_flags_horizontal = SIZE_SHRINK_CENTER
			_tab_box.add_child(grid)
			for part in ["", "head", "", "cape", "neck", "", "weapon", "body", "shield", "", "legs", "", "hands", "feet", "ring"]:
				if part == "":
					var gap := Control.new()
					gap.custom_minimum_size = Vector2(52, 46)
					grid.add_child(gap)
					continue
				var item: String = you.equip.get(part, "")
				var slot := ItemSlot.new(item, 1, -1, part)
				slot.picked.connect(func(_b): command.emit({"t": "unequip", "slot": part}))
				grid.add_child(slot)
				if item != "":
					for key in bonus:
						bonus[key] += int(DB.item(item).get(key, 0))
			_tab_box.add_child(_label("Accuracy +%d   Power +%d\nDefence +%d\nClick an item to remove it." % [bonus.accuracy, bonus.power, bonus.defence]))
			_tab_box.add_child(_label("Appearance", GOLD))
			for part in PlayerState.LOOKS:
				var key: String = part
				var next: int = (you.look[key] + 1) % PlayerState.LOOKS[key].size()
				_tab_box.add_child(_button("Change %s" % key, func(): command.emit({"t": "look", "part": key, "index": next})))
		"skills":
			var total := 0
			var groups := DB.table("skills")
			for group in groups:
				_tab_box.add_child(_label(group, GOLD))
				var grid := _grid(3)
				_tab_box.add_child(grid)
				for skill in groups[group]:
					var xp: int = you.xp[skill]
					var level := Skills.level_for_xp(xp)
					total += level
					var key: String = skill
					var cell := _button("%d" % level, func(): show_guide(key))
					cell.icon = Icons.texture(SKILL_ICON.get(skill, "relic"))
					cell.expand_icon = true
					cell.add_theme_constant_override("icon_max_width", 24)
					cell.add_theme_color_override("font_color", Color("#ffff30"))
					cell.custom_minimum_size = Vector2(70, 30)
					cell.tooltip_text = "%s\n%d xp" % [Skills.title(skill), xp] + ("" if level >= Skills.MAX_LEVEL else "\nNext level at %d" % Skills.xp_for_level(level + 1))
					grid.add_child(cell)
			_tab_box.add_child(_label("Total level: %d" % total, GOLD))
		"quests":
			_journal(you)
			if not you.lore.is_empty():
				_tab_box.add_child(_label("Library", GOLD))
				for id in you.lore:
					var key: String = id
					var b := _button(DB.table("books")[id].title, func(): show_book(key))
					b.clip_text = true
					b.custom_minimum_size.x = 200
					b.alignment = HORIZONTAL_ALIGNMENT_LEFT
					_tab_box.add_child(b)
			_tab_box.add_child(_label("Standing", GOLD))
			var factions := DB.table("factions")
			for f in factions:
				var rep: int = you.faction.get(f, 0)
				var next := ""
				for step in factions[f].ranks:
					if rep < int(step[0]):
						next = ", %d to %s" % [int(step[0]) - rep, step[1]]
						break
				_tab_box.add_child(_label("%s: %s%s" % [factions[f].name, Sim.rank_of(f, rep), next], Color("#d8ccae") if rep > 0 else Color("#a89c80"), 200))
				var waiting := _tale_waiting(you, f)
				if waiting != "":
					_tab_box.add_child(_label(waiting, GOLD, 200))
		"sound":
			if online:
				_tab_box.add_child(_label("Friends", GOLD))
				for friend in you.friends:
					var who: String = friend.name
					var b := _button("%s  %s" % [who, "(here)" if friend.online else "(away)"], func(): start_message(who))
					b.alignment = HORIZONTAL_ALIGNMENT_LEFT
					b.add_theme_color_override("font_color", Color("#5ee06a") if friend.online else Color("#a89c80"))
					_tab_box.add_child(b)
				_tab_box.add_child(_label(CHAT_HELP, Color("#d8ccae"), 200))
				_tab_box.add_child(_label("Settings", GOLD))
			_tab_box.add_child(_button("Music: %s" % ("on" if audio.music_on else "off"), func(): audio.toggle_music()))
			_tab_box.add_child(_button("Sounds: %s" % ("on" if audio.sound_on else "off"), func(): audio.toggle_sound()))
			_tab_box.add_child(_button("Volume: %s" % audio.VOLUMES[audio.volume], func(): audio.cycle_volume()))
			_tab_box.add_child(_button("Detail: %s" % audio.DETAILS[audio.detail], func():
				audio.cycle_detail()
				view.set_detail(audio.detail)))
			_tab_box.add_child(_button("Quest markers: %s" % ("on" if audio.markers_on else "off"), func(): audio.toggle_markers()))
			_tab_box.add_child(_button("Hints: %s" % ("on" if hints.enabled else "off"), func(): hints.toggle()))
			_tab_box.add_child(_button("Look: %s" % ("classic" if audio.look == "classic" else "carved"), func():
				audio.toggle_look()
				view.restyle()
				_tab_stamp = ""
				_refresh_tab()))
			_tab_box.add_child(_button("How to play", show_help))
			_tab_box.add_child(_label("Choose Low detail if the game is slow. It draws less far and leaves out small plants.", Color("#d8ccae"), 200))
		"emotes":
			var grid := _grid(2)
			_tab_box.add_child(grid)
			for id in Sim.EMOTES:
				var key: String = id
				var b := _button(id.capitalize(), func(): command.emit({"t": "emote", "id": key}))
				b.custom_minimum_size = Vector2(106, 40)
				grid.add_child(b)
		"music":
			var tracks := GameAudio.tracks()
			var heard: int = tracks.filter(func(t): return you.marks.has("music:" + t[0])).size()
			_tab_box.add_child(_label("Music: %d of %d unlocked" % [heard, tracks.size()], GOLD, 200))
			var auto := _button("Automatic" + ("  <" if audio.chosen == "" else ""), func():
				audio.choose("")
				_tab_stamp = ""
				_refresh_tab())
			auto.custom_minimum_size.x = 200
			_tab_box.add_child(auto)
			for t in tracks:
				var id: String = t[0]
				var open: bool = you.marks.has("music:" + id)
				var b := _button(t[1] + ("  <" if audio.chosen == id else ""), func():
					audio.choose(id)
					_tab_stamp = ""
					_refresh_tab())
				b.alignment = HORIZONTAL_ALIGNMENT_LEFT
				b.clip_text = true
				b.custom_minimum_size.x = 200
				b.disabled = not open
				b.add_theme_color_override("font_color", Color("#30ff30"))
				b.add_theme_color_override("font_disabled_color", Color("#e83030"))
				_tab_box.add_child(b)
		"combat":
			var held: String = you.equip.get("weapon", "")
			var arm: Dictionary = DB.item(held) if held != "" else {}
			_tab_box.add_child(_label(arm.get("name", "Unarmed"), GOLD))
			_tab_box.add_child(_label("Combat level: %d" % you.level, Color("#ffff30")))
			var grid := _grid(2)
			_tab_box.add_child(grid)
			# [stance set, button text, whether it is the one in use]
			var choices: Array = []
			if arm.get("style", "melee") == "melee":
				var names: Array = STYLE_NAMES.get(arm.get("damage", "crush"), STYLE_NAMES.crush)
				var trains := [["accurate", "Attack"], ["aggressive", "Strength"], ["defensive", "Defense"], ["balanced", "All three"]]
				for n in trains.size():
					choices.append([trains[n][0], "%s\n%s" % [names[n], trains[n][1]], you.stance == trains[n][0]])
			else:
				# A bow or sceptre has only aim or guard to choose between.
				choices = [["accurate", "Accurate\nBetter aim", you.stance == "accurate"],
					["aggressive", "Normal\n%s" % Skills.title(arm.style), you.stance in ["aggressive", "balanced"]],
					["defensive", "Guarded\nWith Defense", you.stance == "defensive"]]
			for choice in choices:
				var key: String = choice[0]
				var b := _button(choice[1], func(): command.emit({"t": "stance", "style": key}))
				b.custom_minimum_size = Vector2(106, 52)
				b.add_theme_font_size_override("font_size", 12)
				if choice[2]:
					b.add_theme_stylebox_override("normal", style(Color("#7a2a1a"), GOLD, 2))
				grid.add_child(b)
			var move := Sim.special_of(arm)
			var special := _button("%s  %d%%" % [move.name, you.special], func(): command.emit({"t": "special"}))
			special.custom_minimum_size.y = 34
			special.tooltip_text = "%s Costs %d%% of the bar, which refills by itself. Applies to your next blow against a creature." % [move.text, move.cost]
			special.disabled = you.special < int(move.cost)
			if you.special_armed:
				special.add_theme_stylebox_override("normal", style(Color("#1f6a3a"), GOLD, 2))
			_tab_box.add_child(special)
			var bar := ProgressBar.new()
			bar.show_percentage = false
			bar.custom_minimum_size = Vector2(212, 8)
			bar.value = you.special
			bar.add_theme_stylebox_override("background", style(Color("#3a1010"), Color("#0e0c08"), 1))
			bar.add_theme_stylebox_override("fill", style(Color("#38a838"), Color("#0e0c08"), 1))
			_tab_box.add_child(bar)
			var auto := _button("Auto retaliate (%s)" % ("On" if you.retaliate else "Off"),
				func(): command.emit({"t": "retaliate", "on": not snapshot.you.retaliate}))
			auto.custom_minimum_size.y = 40
			if you.retaliate:
				auto.add_theme_stylebox_override("normal", style(Color("#7a2a1a"), GOLD, 2))
			_tab_box.add_child(auto)
			_tab_box.add_child(_label("Melee beats archery, archery beats sorcery, sorcery beats melee.", Color("#d8ccae"), 200))
		"magic":
			_tab_box.add_child(_label("Spellbook (cast with a sceptre)", GOLD, 200))
			var spells := DB.table("spells")
			var sorcery := Skills.level_for_xp(you.xp.sorcery)
			for id in spells:
				var spell: Dictionary = spells[id]
				var key: String = id
				var b := _button("%s (%d)" % [spell.name, spell.level], func(): command.emit({"t": "spell", "id": key}))
				b.icon = Icons.texture("sigil_stone")
				b.expand_icon = true
				b.add_theme_constant_override("icon_max_width", 24)
				b.custom_minimum_size.y = 34
				b.tooltip_text = "%s Uses %d sigil stone%s a cast." % [spell.text, spell.stones, "" if int(spell.stones) == 1 else "s"]
				b.disabled = sorcery < int(spell.level)
				if you.spell == id:
					b.add_theme_stylebox_override("normal", style(Color("#7a2a1a"), GOLD, 2))
				b.alignment = HORIZONTAL_ALIGNMENT_LEFT
				_tab_box.add_child(b)
		"devotion":
			var abilities := DB.table("abilities")
			var grid := _grid(4)
			grid.size_flags_horizontal = SIZE_SHRINK_CENTER
			_tab_box.add_child(grid)
			for id in abilities:
				var a: Dictionary = abilities[id]
				var key: String = id
				var level := Skills.level_for_xp(you.xp[a.get("skill", "devotion")])
				var b := _button("", func(): command.emit({"t": "ability", "id": key}))
				b.icon = Icons.texture(POWER_ICON.get(id, "relic"))
				b.expand_icon = true
				b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
				b.custom_minimum_size = Vector2(48, 44)
				b.tooltip_text = "%s%s\n%s%s" % [a.name, "" if a.has("quest") else " (level %d%s)" % [a.level, " Resonance" if a.has("skill") else ""],
					a.text, " Costs %d devotion." % a.cost if a.has("cost") else " Drains devotion while held."]
				if a.has("quest") and you.quests.get(a.quest.replace("arm_", "arm2_"), {}).get("done", false):
					b.tooltip_text += "\nDeepened: " + a.deeper
				var locked: bool = a.has("quest") and not you.quests.get(a.quest, {}).get("done", false)
				b.disabled = level < int(a.level) or locked
				if b.disabled:
					b.modulate = Color(0.45, 0.45, 0.45)
				if locked:
					b.tooltip_text += "\nComplete %s." % DB.table("quests")[a.quest].name
				if you.active == id:
					b.add_theme_stylebox_override("normal", style(Color("#c8a040"), Color.WHITE, 2))
				grid.add_child(b)
			_tab_box.add_child(_label("Devotion returns by itself, or faster at an altar. Spending it costs nothing else.", Color("#d8ccae"), 200))

# ------------------------------------------------------------------ windows

func _refresh_windows() -> void:
	var ui: Dictionary = snapshot.you.ui
	var stamp := var_to_str(ui)
	if ui.type != "book" and _info_key.begins_with("book:") and _ui_stamp.contains("\"book\""):
		close_info()  # walked away from the lectern
	if ui.type == "faith":
		stamp += str(snapshot.you.faith)
	if ui.type == "shop" or ui.type == "craft":
		stamp += var_to_str(snapshot.you.inv)
	if stamp == _ui_stamp:
		return
	_ui_stamp = stamp
	_clear(_window)
	_clear(_dialogue)
	_dialogue.visible = ui.type == "dialogue"
	if ui.type == "book":
		show_book.call_deferred(ui.book)
	if _info_key.begins_with("faith:"):
		close_info()  # walked off, or what is held has changed
	if ui.type == "faith":
		show_faith.call_deferred(ui.faith)
	_window.visible = ui.type in ["bank", "shop", "craft", "trade"]
	if ui.type != "bank":
		_bank_search = ""
	if _dialogue.visible:
		var across := HBoxContainer.new()
		_dialogue.add_child(across)
		across.add_child(_portrait(ui.npc))
		var col := VBoxContainer.new()
		col.size_flags_horizontal = SIZE_EXPAND_FILL
		across.add_child(col)
		var who := _label(DB.table("npcs")[ui.npc].name, Color("#8a1a10"))
		who.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		col.add_child(who)
		var said := _label(ui.text, INK, 470)
		said.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		col.add_child(said)
		var choose := _label("Select an Option", Color("#1f3a8a"))
		choose.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		col.add_child(choose)
		var list: Container = col
		if ui.options.size() > 4:
			# More to say than fits: the replies scroll.
			var scroll := ScrollContainer.new()
			scroll.custom_minimum_size = Vector2(478, 140)
			scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
			col.add_child(scroll)
			list = VBoxContainer.new()
			list.size_flags_horizontal = SIZE_EXPAND_FILL
			scroll.add_child(list)
		for i in ui.options.size():
			list.add_child(_button(ui.options[i].text, func(): command.emit({"t": "dialogue", "choice": i})))
	if not _window.visible:
		return
	var col := VBoxContainer.new()
	_window.add_child(col)
	var head := HBoxContainer.new()
	col.add_child(head)
	var title := _label("", GOLD)
	title.size_flags_horizontal = SIZE_EXPAND_FILL
	head.add_child(title)
	head.add_child(_button("Close", func(): command.emit({"t": "close"})))
	match ui.type:
		"bank":
			title.text = "Pilgrims' strongbox"
			_bank_box = LineEdit.new()
			_bank_box.placeholder_text = "Search: a name, a slot such as head, or food"
			_bank_box.text = _bank_search
			_bank_box.max_length = 30
			col.add_child(_bank_box)
			var scroll := ScrollContainer.new()
			scroll.custom_minimum_size = Vector2(440, 280)
			col.add_child(scroll)
			var grid := _grid(8)
			scroll.add_child(grid)
			for item in ui.items:
				var slot := ItemSlot.new(item, ui.items[item])
				var id: String = item
				slot.picked.connect(func(button):
					var take := func(qty: int) -> Callable:
						return func(): command.emit({"t": "bank", "op": "withdraw", "item": id, "qty": qty, "note": _noting})
					if button == MOUSE_BUTTON_LEFT:
						take.call(1).call()
					else:
						open_menu([["Withdraw 1", take.call(1)], ["Withdraw 5", take.call(5)], ["Withdraw 10", take.call(10)], ["Withdraw X", func(): ask_amount(func(n): take.call(n).call())], ["Withdraw All", take.call(1000000000)], ["Examine", _examine_item(id)]]))
				slot.name = id
				slot.visible = bank_match(id, _bank_search)
				grid.add_child(slot)
			_bank_box.text_changed.connect(func(text: String):
				_bank_search = text
				for child in grid.get_children():
					child.visible = bank_match(String(child.name), text))
			var noting := _button("Withdraw as note: %s" % ("On" if _noting else "Off"), func(): pass)
			noting.pressed.connect(func():
				_noting = not _noting
				noting.text = "Withdraw as note: %s" % ("On" if _noting else "Off"))
			col.add_child(noting)
			col.add_child(_button("Deposit inventory", func(): command.emit({"t": "bank", "op": "deposit_all"})))
			col.add_child(_label("Click to withdraw or deposit one; right-click for more."))
		"shop":
			var shop: Dictionary = DB.table("shops")[ui.shop]
			title.text = shop.name
			var scroll := ScrollContainer.new()
			scroll.custom_minimum_size = Vector2(440, 280)
			col.add_child(scroll)
			var grid := _grid(7)
			scroll.add_child(grid)
			for entry in shop.stock:
				var id: String = entry.item if entry is Dictionary else entry
				var cell := VBoxContainer.new()
				var slot := ItemSlot.new(id, 1)
				var buy := func(qty: int) -> Callable:
					return func(): command.emit({"t": "shop", "op": "buy", "item": id, "qty": qty})
				slot.picked.connect(func(button):
					if button == MOUSE_BUTTON_LEFT:
						buy.call(1).call()
					else:
						open_menu([["Buy 1", buy.call(1)], ["Buy 5", buy.call(5)], ["Buy 10", buy.call(10)], ["Buy 100", buy.call(100)], ["Buy X", func(): ask_amount(func(n): buy.call(n).call())], ["Examine", _examine_item(id)]]))
				cell.add_child(slot)
				var rank := ""
				if entry is Dictionary and int(snapshot.you.faction.get(entry.faction, 0)) < int(entry.rep):
					# Shown so it is something to work towards, and dimmed until earned.
					rank = Sim.rank_of(entry.faction, int(entry.rep))
					slot.modulate = Color(0.45, 0.45, 0.45)
				cell.add_child(_label("%d" % Sim.buy_price(id) if rank == "" else rank, GOLD if rank == "" else Color("#c89a8a")))
				grid.add_child(cell)
			col.add_child(_label("Click to buy. Click your own items to sell."))
		"craft":
			title.text = DB.table("objects")[ui.station].name
			var list: Array = DB.table("recipes")[ui.station]
			var have := {}
			for held in snapshot.you.inv:
				if held != null:
					have[held[0]] = true
			var scroll := ScrollContainer.new()
			scroll.custom_minimum_size = Vector2(496, 260)
			scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
			col.add_child(scroll)
			var box := _grid(8)
			scroll.add_child(box)
			var shown := 0
			for i in list.size():
				var r: Dictionary = list[i]
				if not r.inputs.keys().any(func(item): return have.has(item)):
					continue
				shown += 1
				box.add_child(_recipe_cell(r, i))
			if shown == 0:
				col.add_child(_label("You carry nothing that can be worked here. Skill entries in the Skills tab list the recipes.", GOLD, 480))
			else:
				col.add_child(_label("Click a picture to make it. Point at one to see what it takes."))
		"trade":
			title.text = "Trading with %s" % ui.with
			col.add_child(_label("Check both offers carefully." if ui.stage == 2 else "Click your items to offer them."))
			var row := HBoxContainer.new()
			col.add_child(row)
			for side in [["Your offer", ui.mine, true], ["Their offer", ui.theirs, false]]:
				var box := VBoxContainer.new()
				box.custom_minimum_size = Vector2(220, 180)
				box.add_child(_label(side[0], GOLD))
				var grid := _grid(4)
				box.add_child(grid)
				for item in side[1]:
					var slot := ItemSlot.new(item, side[1][item])
					var id: String = item
					if side[2] and ui.stage == 1:
						slot.picked.connect(func(_b): command.emit({"t": "trade", "op": "remove", "item": id}))
					grid.add_child(slot)
				if ui.stage == 2:
					for item in side[1]:
						box.add_child(_label("%d x %s" % [side[1][item], DB.item(item).name], Color("#f3e7c9"), 210))
				row.add_child(box)
			col.add_child(_label("The other player has accepted." if ui.their_ok else ("Waiting for the other player." if ui.ok else " ")))
			var buttons := HBoxContainer.new()
			col.add_child(buttons)
			var accept := _button("Confirm trade" if ui.stage == 2 else "Accept", func(): command.emit({"t": "trade", "op": "accept", "stage": ui.stage}))
			accept.disabled = ui.ok
			buttons.add_child(accept)
			buttons.add_child(_button("Decline", func(): command.emit({"t": "trade", "op": "decline"})))
	_window.reset_size()
	_place.call_deferred(_window)

func _place(window: Control) -> void:
	window.reset_size()
	window.position = ((Vector2(size.x - PANEL_W, size.y - 160) - window.size) / 2.0).max(Vector2(4, 4))

# ----------------------------------------------------------------- overhead

func _process(delta: float) -> void:
	_banner.life -= delta
	for list in [_hits, _says, _drops, _crosses]:
		for i in range(list.size() - 1, -1, -1):
			if list[i].get("wait", 0.0) > 0.0:
				list[i].wait -= delta
				continue
			list[i].life -= delta
			if list[i].life <= 0.0:
				list.remove_at(i)
	queue_redraw()

func _text(at: Vector2, text: String, color: Color, size_px: int = 12) -> void:
	var font := get_theme_default_font()
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px).x
	var p := at - Vector2(w / 2.0, 0)
	draw_string_outline(font, p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, 4, Color.BLACK)
	draw_string(font, p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, color)

## A round badge over a head, showing which style is being turned aside.
func _ward_mark(at: Vector2, against: String, tint: Color) -> void:
	draw_circle(at, 15.0, Color.BLACK)
	draw_circle(at, 13.5, tint)
	draw_texture_rect(Icons.texture(WARD_ICON[against]), Rect2(at - Vector2(12, 12), Vector2(24, 24)), false)

func _screen(at: Vector3) -> Vector2:
	if camera.is_position_behind(at):
		return Vector2(-1000, -1000)
	return camera.unproject_position(at)

func _draw() -> void:
	if view == null or camera == null or snapshot.is_empty():
		return
	for key in view.movers:
		var m: Dictionary = view.movers[key]
		var d: Dictionary = m.data
		var tall := 2.15 if key.begins_with("n") and DB.table("npcs")[d.type].look == "mantid" else 1.75
		var at := _screen(m.node.position + Vector3(0, tall * m.node.scale.y, 0))
		var max_hp := 0
		if key.begins_with("p"):
			max_hp = d.max_hp
			var title := "%s (level %d)" % [d.name, d.level]
			if d.active != "":
				title += " [%s]" % DB.table("abilities")[d.active].name
			_text(at, title, Color.WHITE)
			var power: Dictionary = DB.table("abilities").get(d.active, {})
			if power.has("style"):
				_ward_mark(at + Vector2(0, -28), power.style, Color("#2f7a52"))
			for say in _says:
				if say.name == d.name:
					_text(at - Vector2(0, 18), say.text, Color("#ffff40"), 15)
		else:
			var def: Dictionary = DB.table("npcs")[d.type]
			max_hp = int(def.hp) if def.hostile else 0
			if d.get("ward", "") != "":
				_ward_mark(at + Vector2(0, -18), d.ward, Color("#a82a1a"))
			# Enemy names and levels show on hover, as in the old style.
			if not def.hostile:
				_text(at, def.name, Color("#ffff70"), 11)
		# Bars show while fighting, as they did.
		if max_hp > 0 and m.combat > 0.0:
			var bar := Rect2(at + Vector2(-20, 3), Vector2(40, 5))
			draw_rect(bar.grow(1.0), Color.BLACK)
			draw_rect(bar, Color("#d02020"))
			draw_rect(Rect2(bar.position, Vector2(40.0 * clampf(float(d.hp) / max_hp, 0.0, 1.0), 5)), Color("#20c030"))
	var mid := (size.x - PANEL_W) / 2.0
	var total := 0
	for skill in snapshot.you.xp:
		total += int(snapshot.you.xp[skill])
	var counter := Rect2(size.x - PANEL_W - 148, 6, 140, 24)
	draw_rect(counter, Color(0.1, 0.08, 0.05, 0.72))
	draw_rect(counter, Color("#8a7759"), false, 2.0)
	_text(counter.get_center() + Vector2(0, 4), "XP: %s" % _grouped(total), Color.WHITE, 13)
	for drop in _drops:
		_text(Vector2(size.x - PANEL_W - 80, 60 + drop.life * 60), "+%d %s" % [drop.amount, Skills.title(drop.skill)], Color.WHITE, 13)
	if _banner.life > 0.0:
		_text(Vector2(mid, 90), _banner.text, GOLD, 24)
	if snapshot.you.pvp:
		_text(Vector2(mid, 24), "CONTESTED ZONE: other players may attack you", Color("#ff5060"), 15)
	for hit in _hits:
		if hit.wait > 0.0:
			continue
		var at := _screen(view.ground_at(hit.tile) + Vector3(0, 0.9, 0))
		at += [Vector2.ZERO, Vector2(0, -22), Vector2(-20, -10), Vector2(20, -10)][hit.slot]
		var burst := PackedVector2Array()
		for i in 16:
			burst.append(at + Vector2.from_angle(TAU * i / 16.0) * (13.0 if i % 2 == 0 else 9.0))
		draw_colored_polygon(burst, Color("#b01818") if hit.dmg > 0 else Color("#2455c8"))
		_text(at + Vector2(0, 4), str(hit.dmg), Color.WHITE, 13)
	var x := 8.0
	var font := get_theme_default_font()
	for part in hover_parts:
		draw_string_outline(font, Vector2(x, 20), part[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 15, 4, Color.BLACK)
		draw_string(font, Vector2(x, 20), part[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 15, part[1])
		x += font.get_string_size(part[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
	for cross in _crosses:
		var r: float = 4.0 + cross.life * 8.0
		for d in [Vector2(r, r), Vector2(r, -r)]:
			draw_line(cross.at - d, cross.at + d, Color.BLACK, 4.0)
			draw_line(cross.at - d, cross.at + d, cross.colour, 2.0)
