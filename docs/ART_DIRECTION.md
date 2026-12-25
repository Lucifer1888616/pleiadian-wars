# Art direction

The look of a 2007 online role-playing game, made with our own art. **Nothing is
taken from RuneScape**: no models, textures, icons, sounds or interface images.

## The look

Carved and painted rather than photographed, in quiet earthy colour.
Every face is flat with its own shade, rounded shapes keep about half their
sides and rings, colours are held a little under full strength, grey
things stay grey, textures are a light grain, sunlight is warm and shadows
soft grey. The settings are in `src/client/style.gd`.

## World

- Rolling terrain, level under buildings and roads, mostly one colour to a
  tile so the ground reads as a patchwork, with hills closing off the edges.
  Height is only for show: the game is played on a flat grid.
- Generated 64-pixel textures with nearest-neighbour filtering.
- Tufts, flowers, reeds, pebbles, ferns, mushrooms, chosen by region.
- Trees built from clumps of leaves; boulders lumpy; water rippling.
- Distance fades into the sky. Roofs lift when they would hide you.

## Figures

Angular, with heads a little large, faces with eyes, brows, a nose and a mouth,
and hands as single blades. Bodies are shaped from elliptical rings
(`Builder.loft`), with knees and elbows. Limbs stride, breathe, swing by weapon
type and act out each craft, with the tool in hand.

## Icons

Painted by `src/client/icons.gd`: a few shapes to each item, rasterised small,
lit from the upper left, outlined and shadowed.

## Armour

Chunky and flat, one metal colour to a tier: a closed full helm with a sight
slit, a platebody with round shoulder plates and a skirt, platelegs with knee
plates, a long kite shield bearing a seven-pointed star, and broad blades. The
designs are our own, in the manner of early-2000s online games.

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
