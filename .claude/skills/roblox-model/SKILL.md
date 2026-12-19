---
name: roblox-model
description: Build a Blender 3D creature model that matches a reference image, from a one-line description. Use when the user types /roblox-model or attaches a creature picture to model in Blender.
---

# /roblox-model: reference image to Blender creature

## Inputs
- **CREATURE SENTENCE**: one line from the user, e.g. "A black fire bull with glowing flame horn tips and a gold nose ring." Take it from the text after `/roblox-model` or from the user's message. It is a label and a hint only.
- **REFERENCE IMAGE** (required): the attached picture. **The image is the source of truth.** Copy its shapes, proportions, pose, colors, features and surface details. Don't add features that aren't in the image, and don't leave any out. Where the image doesn't show a side (the back, the far legs), mirror the visible side and keep it consistent.
- **STYLE EXAMPLES** (optional): a folder of example images. If one is attached, look through it first. It shows the finish the user likes (texture density, outline, colors). The reference image still decides what the creature looks like.

If the user typed `/roblox-model` with nothing else, reply with one line asking for the creature sentence and the reference image.
If you can't see an attached reference image, **stop and ask for it**. Don't guess. If the sentence and the image disagree, follow the image and mention the difference in one line.

You choose the modelling style (VOXEL or ROUNDED) from the image. Don't ask the user to choose.

Reading the reference:
- If it shows several views (front, side, back), use ALL of them: the front view for width, the side view for length and height.
- Ignore anything that isn't the creature: titles, labels ("front", "side"), badges ("2x"), the background color and the ground.

## Tool: Blender only
Build the model in Blender, using Blender Python (bpy) or a connected Blender tool. Do NOT build it in Roblox Studio, Unity, three.js or any other program, even if one is available. If you can't control Blender directly, write ONE complete Blender Python script that the user can paste into Blender's Scripting tab and run to build the whole model, lighting and camera. If you can run Blender headless (`blender -b -P script.py`), do that and render the checks yourself.

Work through the steps in order. Keep your written notes short.

---

## Step 1: Read the image
Before building, write down:

1. **STYLE**: VOXEL or ROUNDED, plus a one-line reason.
   - VOXEL: a silhouette of right angles and staircase steps, flat rectangular faces, pixel-art textures, block-shaped eyes.
   - ROUNDED: a curved silhouette made of many flat triangle or polygon facets, chunky rounded muscles, cones or tubes for horns and tails.
   - Mixed image: use the style of the torso and head everywhere. Make a part the other style only if the image clearly shows it that way.
2. **POSE AND VIEWS**: standing, sitting, rearing, flying or lying? Which views does the image show, and from what camera angle?
3. **PROPORTIONS**, measured in HEAD-LENGTHS (the head is the ruler): body length, body height, leg length, leg thickness, tail or wing length, overall W x H x D.
4. **PART MAP**, grouped as HEAD / TORSO / LEGS / TAIL / WINGS / EXTRAS (armour, rings, crystals, saddles, held items). For each part give the count, where it attaches, and whether it is symmetric (mirror it) or one-sided (don't mirror it). For a complex creature (wings, armour, many accessories, or more than 15 distinct parts), write this as a short table.
5. **COLORS**: a hex code for each color zone, picked from the image (body, contrast or belly, horns or claws, hooves, dark details, metal, glow core and glow edge).
6. **GLOW**: exactly which parts glow, or "none". Bright colors are not glow unless they clearly light up their surroundings.
7. **SURFACE DETAIL**: facets, studs, pixel texture, stepped fur or scales? How big and how dense?
8. **OUTLINE**: does the reference draw a dark outline around the creature? (Yes or no, and its color.)

## Step 2: Block out the silhouette
- **Match the camera first**: set up a camera at the same angle and lens feel as the reference. If you can, load the reference as the camera's background image (or make a 50% overlay of render and reference) so you can compare them directly.
- Build the big forms only, **one group at a time**, in this order: torso, head, legs and feet, then tail, wings, neck frills and other large parts. After each group, do a quick render from the reference angle and fix problems before moving on.
- Match the **pose** in the image (sitting, rearing, wings spread...), not a default standing pose.
- Complex parts:
  - Long necks and tails: a chain of 4-8 segments that follows the curve in the image and gets smaller toward the tip.
  - Wings: a few bone spars (an arm plus 3-5 fingers) with flat membrane panels between them, or stacked feather rows if the image shows feathers.
  - Manes, crests and fins: layered rows of pieces, each row stepped outward.
  - Extras (armour, rings, saddles, held items): separate objects with their own material, resting on the body without floating.
- Parts must overlap at the joints, with no gaps or floating pieces. Every foot must touch the ground: check it with a script (the lowest point of the model is at Z = 0).
- Build one side and mirror it, but ONLY for symmetric parts. Don't mirror one-sided features (a single horn, a scar, a held weapon).
- **Proportion check before any detail**: compare head size, leg length, body length and the gap under the belly with the reference. Fix them now.

## Step 3: Detail it (follow ONLY the section for the chosen style)

### If ROUNDED (faceted low-poly)
- **Facets**: use low-resolution geometry: spheres with 8-12 segments (or icospheres at subdivision 1-2) and cylinders or cones with 8-10 sides. Use flat shading. Never use smooth shading or subdivision surfaces.
- **Hand-made feel**: nudge vertices slightly at random (or decimate) so the facets are irregular, like a hand-modelled asset rather than perfect primitives.
- **Chunky masses**: build muscles from big overlapping rounded volumes (shoulders, forearms, thighs) that bulge outward. Limbs are thick, taper toward the ankle, then flare into wide feet.
- **Feet, hooves and paws**: wide, flared low-poly cylinders or cones with a slight bevel, in their own color.
- **Horns, tails and fins**: swept tubes (6-8 sides) that follow a curved arc and taper to a point. Never straight cones or flat triangles.
- **Spikes and ridges**: faceted cones or pyramids in a row, varying slightly in size.
- **Studs** (ONLY if the reference has them): small raised square plates with a tiny bevel.
  - Same color as the surface under them (at most 10% lighter or darker). NEVER a contrasting color.
  - Size: about 1/15 to 1/20 of the torso width.
  - Sparse: 2-3 stud-widths apart, scattered rather than in a grid, each slightly rotated and lying flat against the surface.
  - None on eyes, glow parts, metal or the tip of the nose or muzzle.
  - Tiny, dense, contrasting studs look like ugly polka dots. Avoid that.
- **Glow parts** (only those listed in Step 1): faceted crystal shapes with an emissive material: a bright core and a darker edge in the reference's colors, using 2 materials or a simple gradient.
- **Metal accents** (rings, bands): a low-segment torus or loop in warm metallic gold (or the reference's metal color) with some shine.

### If VOXEL (bevelled boxes)
- **Boxes only**: build from box parts with a small bevel (5-8% of the box size). No spheres, cylinders or smooth shapes.
- **Only as many boxes as the silhouette needs**: big forms stay big (a simple torso is 2-3 large boxes; a head is one box plus a muzzle box). Use more boxes only where the image's silhouette has steps, curves or extra parts. Curves (necks, tails, horns, wing edges) are staircases of angled boxes.
- **Pixel textures**: closest (nearest-neighbour) filtering. Keep the pixel size the SAME on every part (about 16 pixels across a medium face) so big and small boxes match. Don't stretch one 16x16 image over every face. Use a base color plus scattered lighter and darker blocky patches and speckles. No bumps or studs.
- **Signature mass** (mane, plates, fins, stepped fur): rows of medium boxes stepped outward in layers, in 2-3 shades. Patches lying on the body stay nearly flush (no more than about 5% of the torso width proud of the surface); otherwise they read as armour plates.
- **Face**: build ONLY the face features the image shows, at the image's size and position (for example a muzzle block, nose block, fangs, brows, eye blocks with highlight pixels). Eyes must be clearly visible from the reference angle; brows and snout must not cover them.
- **Glow** (only if listed in Step 1): flat pixel-art glyphs set flush on the body, stepped pixel flames, or small glowing cubes, matching what the image shows.

### Both styles
- **Outline** (only if Step 1 found one): use an inverted-hull outline. Add a Solidify modifier to each main part: thickness about 1% of the creature's height, Offset +1, Flip Normals ON, Rim OFF, and Material Offset pointing to a near-black material with Backface Culling ON. Skip it on small details inside the face (irises, highlights, inner ears, teeth) and on flush surface patches, or they get stray black marks.
- Every feature in the Step 1 part map must be in the model. Tick them off.

## Step 4: Materials
- One material per color zone, using the hex codes from Step 1.
- Matte finish (roughness about 0.7-0.8) for body, horns and hooves. Only metal parts are shiny.
- Emission ONLY on the parts listed as glowing in Step 1.
- No image textures except the VOXEL pixel textures. No noise and no gradients across the body.

## Step 5: Render, compare, fix
- **Studio setup**: a medium-grey floor with a faint grid, a dark charcoal backdrop (never pitch black), a soft overhead key light, a cool rim light from behind, a soft fill light and soft contact shadows.
- **Color management**: View Transform "Standard" so the render matches the hex codes. Light the scene so the lightest body color still looks like its hex code instead of blowing out to white. Side faces shouldn't turn muddy grey.
- Render from the SAME angle as the reference, plus one side view. For a complex creature, also render a back 3/4 view.
- Keep bloom or glare tight around the glowing parts only (skip it if nothing glows).
- Put each render next to (or overlaid on) the reference and list the 3 biggest differences, in this order: proportions, then shapes and pose, then colors and details. Fix them and render again.
- Repeat the compare-and-fix loop at least 2 times (up to 4 for complex creatures) until no proportion or shape differences are left. Then show the user the final renders and the last list of differences.

## Blender rules (required)
- Blender is the only tool for building the model. Exporting a file (FBX, OBJ, GLB) from Blender is fine when the user asks for it.
- Save the result as a .blend file when you're done.
- Shade Flat on every part. Don't use Subdivision Surface.
- A Decimate modifier (Collapse, ratio about 0.3-0.5) on rounded masses gives irregular facets.
- A Mirror modifier handles symmetry. A Bevel modifier (small width, 1-2 segments) handles edges.
- For VOXEL pixel textures, set the Image Texture interpolation to Closest.
- Glow: an Emission shader (strength about 3-6), plus Bloom or Glare in the render or compositor.
- Name every part clearly. Parent parts to one empty per group (Head_Grp, Torso_Grp, Legs_Grp, Tail_Grp, Wings_Grp, Extras_Grp), parent the groups to one root object, and keep everything in a single collection.
- Keep the build in one re-runnable script where possible, so fixes are made by changing numbers and running it again.

## Optional: Roblox-ready export (only if the user asks)
- Roblox allows ONE material per mesh. Merge all colored parts into one body mesh, Smart UV Project it, and bake every color into a single 1024x1024 texture (Cycles bake, Diffuse, Color only). Keep the editable parts in the .blend.
- Each mesh must stay under 20,000 triangles. Check the counts.
- An outline, if there is one, goes in its own mesh with a black texture. It must stay single-sided in Roblox (don't turn on "Double Sided").
- Scale: 1 stud = 0.28 m. Set the Blender Unit System to None and size the model in studs. Put the pivot at the centre between the feet, on the ground.
- FBX export: Apply Scalings = "FBX Unit Scale", Forward = Z, Up = Y, Path Mode = Copy with Embed Textures ON, Leaf Bones OFF. Also save the texture PNGs next to the FBX.
- Tell the user to keep Scale Unit = Studs in Studio's 3D Importer.

## Deliverables
1. Short Step 1 notes.
2. The final renders (reference angle, side, and back 3/4 if complex) with the last list of differences.
3. The .blend file, or the single paste-and-run Blender Python script if Blender couldn't be controlled directly.
4. The FBX and texture PNGs, only if the Roblox export was requested.
