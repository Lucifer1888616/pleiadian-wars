class_name Style
extends RefCounted
## The look of the world: flat facets, few sides and loud colour. Everything
## that decides it is here, so it can be turned up or down in one place.

## How much richer and brighter than the colour written in the data.
const SATURATION := 1.4
const BRIGHTNESS := 1.08
## How far one facet may differ from its neighbour, in light and in hue.
const FACET := 0.08
const HUE := 0.012
const GROUND := 0.035
## How much of each texture's grain is left (1 is all of it).
const GRAIN := 0.3
## Share of the sides a rounded shape keeps.
const SIDES := 0.5
## Heads are drawn large, as in a carved figure.
const HEAD := 1.15
## How far each ground tile keeps its own colour, not its neighbours'.
const PATCHWORK := 0.4
const SUN := Color("#fff0cc")
const SHADOW := Color("#b0a8ec")

static func vivid(c: Color) -> Color:
	# Greys stay grey: stone and steel should not turn into sweets.
	var rich := c.s if c.s < 0.08 else minf(c.s * SATURATION + 0.05, 1.0)
	return Color.from_hsv(c.h, rich, minf(c.v * BRIGHTNESS + 0.03, 1.0), c.a)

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
	return Color.from_hsv(rich.h, minf(rich.s * 1.05, 1.0), rich.v)
