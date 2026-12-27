class_name Style
extends RefCounted
## The look of the world. Everything that decides it is here, so it can be
## turned up or down in one place.

## Two looks, chosen in Settings. "classic" is the plain, earthy manner of an
## online game of 2007: textured surfaces, smoothly blended ground, natural
## colour and life-sized heads. "carved" is the flatter, brighter, more abstract
## look the game had before.
const LOOKS := {
	"classic": {"saturation": 0.98, "brightness": 0.93, "facet": 0.035, "hue": 0.004, "ground": 0.022, "grain": 0.8,
		"sides": 0.7, "head": 1.0, "patchwork": 0.0, "sun": Color("#fff2dc"), "shadow": Color("#a9a7b0"), "olive": 0.022},
	"carved": {"saturation": 1.15, "brightness": 1.02, "facet": 0.08, "hue": 0.008, "ground": 0.035, "grain": 0.3,
		"sides": 0.5, "head": 1.15, "patchwork": 0.4, "sun": Color("#fdf0d2"), "shadow": Color("#b4b0da"), "olive": 0.0},
}
static var look := "classic"
## How the colour written in the data is richened or quietened.
static var SATURATION := 0.98
static var BRIGHTNESS := 0.93
## How far one facet may differ from its neighbour, in light and in hue.
static var FACET := 0.035
static var HUE := 0.004
static var GROUND := 0.022
## How much of each texture's grain is left (1 is all of it).
static var GRAIN := 0.8
## Share of the sides a rounded shape keeps.
static var SIDES := 0.7
static var HEAD := 1.0
## How far each ground tile keeps its own colour, not its neighbours'.
static var PATCHWORK := 0.0
static var SUN := Color("#fff2dc")
static var SHADOW := Color("#a9a7b0")
static var OLIVE := 0.022  # how far greens lean toward yellow

static func use(name: String) -> void:
	look = name if LOOKS.has(name) else "classic"
	var set_of: Dictionary = LOOKS[look]
	SATURATION = set_of.saturation
	BRIGHTNESS = set_of.brightness
	FACET = set_of.facet
	HUE = set_of.hue
	GROUND = set_of.ground
	GRAIN = set_of.grain
	SIDES = set_of.sides
	HEAD = set_of.head
	PATCHWORK = set_of.patchwork
	SUN = set_of.sun
	SHADOW = set_of.shadow
	OLIVE = set_of.olive

static func vivid(c: Color) -> Color:
	# Greys stay grey: stone and steel should not turn into sweets.
	var rich := c.s if c.s < 0.08 else minf(c.s * SATURATION + 0.02, 0.92)
	var hue := c.h - OLIVE if c.h > 0.22 and c.h < 0.45 and c.s > 0.2 else c.h
	return Color.from_hsv(hue, rich, minf(c.v * BRIGHTNESS + 0.01, 0.95), c.a)

static func sides(n: int) -> int:
	return n if n <= 5 else maxi(int(round(n * SIDES)) + 1, 5)

## Which of a shape's rings to keep: the ends, and every other one between, so
## that a limb or a trunk becomes a few long planes.
static func rings(all: Array) -> Array:
	if all.size() <= 5:
		return all
	var kept: Array = [all[0]]
	for i in range(1, all.size() - 1, 2):
		kept.append(all[i])
	kept.append(all[-1])
	return kept

## A facet's own shade, the same every time for the same place.
static func facet(c: Color, at: Vector3) -> Color:
	var t := fposmod(sin(at.x * 91.7 + at.y * 47.3 + at.z * 63.1) * 437.5, 1.0) * 2.0 - 1.0
	if c.s >= 0.08:
		c.h = fposmod(c.h + t * HUE, 1.0)
	return c.lightened(t * FACET) if t > 0.0 else c.darkened(-t * FACET)

## The ground's own shade: gentle, so that what stands on it stays clear.
static func ground(c: Color, at: Vector3) -> Color:
	var t := fposmod(sin(at.x * 91.7 + at.z * 63.1) * 437.5, 1.0) * 2.0 - 1.0
	return c.lightened(t * GROUND) if t > 0.0 else c.darkened(-t * GROUND)

## The sky, deeper than the data has it.
static func sky(c: Color) -> Color:
	var rich := vivid(c)
	return Color.from_hsv(rich.h, rich.s * 0.95, rich.v * 0.98)
