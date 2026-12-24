# SPDX-License-Identifier: MIT
## Turns keyboards and pads into one set of held buttons per player.
extends RefCounted

# Player one alone may use either cluster; with company each gets their own.
const WASD := {"left": [KEY_A], "right": [KEY_D], "up": [KEY_W], "down": [KEY_S], "jump": [KEY_K],
	"fire": [KEY_J], "special": [KEY_L], "tech": [KEY_I],
	"swap": [KEY_Q, KEY_TAB]}
const ARROWS := {"left": [KEY_LEFT], "right": [KEY_RIGHT], "up": [KEY_UP], "down": [KEY_DOWN],
	"jump": [KEY_Z], "fire": [KEY_X], "special": [KEY_C], "tech": [KEY_V], "swap": [KEY_B]}
const ARROWS_SHARED := {"left": [KEY_LEFT], "right": [KEY_RIGHT], "up": [KEY_UP], "down": [KEY_DOWN],
	"jump": [KEY_PERIOD, KEY_KP_2], "fire": [KEY_COMMA, KEY_KP_1], "special": [KEY_SLASH, KEY_KP_3],
	"tech": [KEY_SEMICOLON, KEY_KP_5], "swap": [KEY_APOSTROPHE, KEY_KP_6]}
const TFGH := {"left": [KEY_F], "right": [KEY_H], "up": [KEY_T], "down": [KEY_G], "jump": [KEY_Y],
	"fire": [KEY_R], "special": [KEY_U], "tech": [KEY_5], "swap": [KEY_6]}
const PAD := {"swap": [JOY_BUTTON_BACK], "jump": [JOY_BUTTON_A], "fire": [JOY_BUTTON_X, JOY_BUTTON_B], "special": [JOY_BUTTON_RIGHT_SHOULDER],
	"tech": [JOY_BUTTON_Y, JOY_BUTTON_LEFT_SHOULDER], "left": [JOY_BUTTON_DPAD_LEFT],
	"right": [JOY_BUTTON_DPAD_RIGHT], "up": [JOY_BUTTON_DPAD_UP], "down": [JOY_BUTTON_DPAD_DOWN]}


static func held(index: int, count: int) -> Dictionary:
	var maps: Array = []
	if count == 1:
		maps = [WASD, ARROWS]
	elif index == 0:
		maps = [WASD, {"jump": [KEY_Z], "fire": [KEY_X], "special": [KEY_C], "tech": [KEY_V]}]
	elif index == 1:
		maps = [ARROWS_SHARED]
	else:
		maps = [TFGH]
	var out := {}
	for map in maps:
		for b in map:
			for k in map[b]:
				if Input.is_physical_key_pressed(k):
					out[b] = true
	var pads := Input.get_connected_joypads()
	if index < pads.size():
		var pad: int = pads[index]
		for b in PAD:
			for btn in PAD[b]:
				if Input.is_joy_button_pressed(pad, btn):
					out[b] = true
		var x := Input.get_joy_axis(pad, JOY_AXIS_LEFT_X)
		var y := Input.get_joy_axis(pad, JOY_AXIS_LEFT_Y)
		if x < -0.45: out["left"] = true
		if x > 0.45: out["right"] = true
		if y < -0.55: out["up"] = true
		if y > 0.55: out["down"] = true
	return out


## Menu buttons from any device: up down left right ok back start.
static func menu() -> Dictionary:
	var out := {}
	var keys := {"up": [KEY_UP, KEY_W], "down": [KEY_DOWN, KEY_S], "left": [KEY_LEFT, KEY_A],
		"right": [KEY_RIGHT, KEY_D], "ok": [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE, KEY_Z, KEY_J, KEY_X],
		"back": [KEY_ESCAPE, KEY_BACKSPACE], "start": [KEY_ESCAPE, KEY_P]}
	for b in keys:
		for k in keys[b]:
			if Input.is_physical_key_pressed(k):
				out[b] = true
	var pad_map := {"up": JOY_BUTTON_DPAD_UP, "down": JOY_BUTTON_DPAD_DOWN, "left": JOY_BUTTON_DPAD_LEFT,
		"right": JOY_BUTTON_DPAD_RIGHT, "ok": JOY_BUTTON_A, "back": JOY_BUTTON_B, "start": JOY_BUTTON_START}
	for pad in Input.get_connected_joypads():
		for b in pad_map:
			if Input.is_joy_button_pressed(pad, pad_map[b]):
				out[b] = true
		if Input.get_joy_axis(pad, JOY_AXIS_LEFT_Y) < -0.55: out["up"] = true
		if Input.get_joy_axis(pad, JOY_AXIS_LEFT_Y) > 0.55: out["down"] = true
		if Input.get_joy_axis(pad, JOY_AXIS_LEFT_X) < -0.55: out["left"] = true
		if Input.get_joy_axis(pad, JOY_AXIS_LEFT_X) > 0.55: out["right"] = true
	return out
