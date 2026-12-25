class_name Style
extends RefCounted
## The look of the world: flat facets, few sides and loud colour. Everything
## that decides it is here, so it can be turned up or down in one place.

## How much richer and brighter than the colour written in the data.
const SATURATION := 1.45
const BRIGHTNESS := 1.1
## How far one facet may differ from its neighbour.
const FACET := 0.08
## How much of each texture's grain is left (1 is all of it).
const GRAIN := 0.35
## Share of the sides a rounded shape keeps.
const SIDES := 0.5
## Heads are drawn a little large, as in a carved figure.
const HEAD := 1.18
const SUN := Color("#fff0cc")
const SHADOW := Color("#b4a8f4")

static func vivid(c: Color) -> Color:
	# Greys stay grey: stone and steel should not turn into sweets.
	var rich := c.s if c.s < 0.08 else minf(c.s * SATURATION + 0.03, 1.0)
	return Color.from_hsv(c.h, rich, minf(c.v * BRIGHTNESS + 0.02, 1.0), c.a)

static func sides(n: int) -> int:
	return n if n <= 5 else maxi(int(ceilf(n * SIDES)) + 1, 5)

## A facet's own shade, the same every time for the same place.
static func facet(c: Color, at: Vector3) -> Color:
	var t := fposmod(sin(at.x * 91.7 + at.y * 47.3 + at.z * 63.1) * 437.5, 1.0) * 2.0 - 1.0
	return c.lightened(t * FACET) if t > 0.0 else c.darkened(-t * FACET)
