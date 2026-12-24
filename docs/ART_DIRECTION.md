# Art direction

The look of a 2007 online role-playing game, made with our own art. **Nothing is
taken from RuneScape**: no models, textures, icons, sounds or interface images.

## World

- Rolling terrain, level under buildings and roads, with colours blended from
  corner to corner and hills closing off the edges. Height is only for show: the
  game is played on a flat grid.
- Generated 64-pixel textures with nearest-neighbour filtering: grass, dirt,
  cobble, sand, water, brick, plank, shingle, leaf, skin, cloth, metal, rock.
- Tufts, flowers, reeds, pebbles, ferns, mushrooms, chosen by region.
- Trees built from clumps of leaves; boulders lumpy; water rippling.
- Distance fades into the sky. Roofs lift when they would hide you.

## Figures

Low-poly and smoothly shaded, at near-real proportions (about seven heads
tall). Bodies are shaped from elliptical rings (`Builder.loft`), with modelled
faces, fingers, knees and elbows. One material to a body part keeps a person to
about a dozen draw calls and 2,500 triangles. Limbs stride, breathe, swing by
weapon type and act out each craft, with the tool in hand.

## Interface

Round minimap that turns with the camera, compass, orbs for hit points,
devotion and run energy, icon tabs, a "Choose Option" menu, coloured hover text,
and crosses where you click.

## Cost

Scenery is grouped into patches so only what is in view is drawn, and ground
litter stops at a distance. A test render drew about 60,000–100,000 triangles in
290–380 draw calls. It has not been run on old hardware.

All of it is in `src/client/`: `terrain.gd`, `textures.gd`, `models.gd`,
`widgets.gd`, `minimap.gd`.
