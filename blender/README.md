# Tidewater Plaza: Blender build and Roblox export

This is the **original** Tidewater Plaza from INKWAVE commit `53b9aa3` (the pier with the TIDE SNACKS kiosk). On `main`,
Tidewater has since been replaced by a Victorian square.

## Importing into Roblox Studio

1. **File ▸ Import 3D** and import each of these with the **default settings**:
   - `export/Tidewater_Level.fbx`: floors, walls and ramps (textured), murals and court lines.
   - `export/Tidewater_Props.fbx`: every original prop, plus lamps, the palm, flags, spawn pads and pier pilings.
   - `export/Tidewater_Backdrop.fbx`: the suspension bridge and the hills.

   The default settings are Scale Unit = Studs and Set Pivot to Scene Origin. Leave the three Models in Workspace.
2. Paste `export/Tidewater_Setup.luau` into the **Command Bar** and press Enter. It does the following:
   - puts each model back on its exact position and reports the error, which should be under 0.5 studs
   - makes every visual part anchored, with no collide, touch or query (as PLAN.md requires)
   - turns on alpha cut-out for decal parts and team tinting (TintMask) for flags, banners and pads
   - adds `Workspace.TidewaterCollision`: the game's exact 145 collision boxes as invisible Parts
   - adds Terrain sea water and a SpawnLocation on Alpha's pad

   You can switch any of these off in `CONFIG` at the top of the script. It's safe to run again.

The scale is 3.5 studs per metre (`Units.STUDS_PER_M`). Studio coordinates are INKWAVE's × 3.5, with Y up and Alpha at −Z.

## What the export guarantees

`export/IMPORT_CHECK.md` records the result of re-importing every FBX in a clean Blender. It checks that:
- every mesh has exactly one material
- no mesh exceeds 20,000 triangles
- every mesh has one UV set, with all UVs inside 0–1
- every texture is present and at most 1024 px
- nothing is longer than 2048 studs
- every part lands at its manifest position

Textures are fed straight into a Principled BSDF, so Studio builds a SurfaceAppearance (colour, normal, roughness and
metalness) for each part.

## Rebuilding

```bash
cd blender/tools && npm install
INKWAVE_SRC=<INKWAVE source at 53b9aa3> node --import ./register-three.mjs export_inkwave_assets.mjs ../source tidewater
/Applications/Blender.app/Contents/MacOS/Blender -b -P ../build_tidewater.py -- --render
```

To get a source tree for `INKWAVE_SRC`, run
`git -C reference/inkwave archive 53b9aa3 src vendor assets/fonts package.json | tar -x -C <dir>`.
The exporter runs the game's own `props.js`, `decor.js`, `murals.js` and `level.js` headless, using `@napi-rs/canvas` with
the repo's Titan One and Rubik fonts.

| File | Role |
|---|---|
| `tidewater_textures.py` | Tileable surface textures, a port of `texlib.js`, plus the wall-foot contact shadow |
| `tidewater_level.py` | Blocks with the game's ramp maths, bevels on exposed edges, face cuts on the tile grid, murals |
| `tidewater_props.py` | Props and decor from `source/`, the colour palette, decal pages, team tint masks, pier, backdrop |
| `tidewater_export.py` | Splits by material, scales to studs, writes the FBX files and `manifest.json` |
| `tidewater_roblox.py` | Writes `Tidewater_Setup.luau` |
| `validate_fbx.py` | Re-import check that writes `export/IMPORT_CHECK.md` |

## Not carried over

- The ink itself. The game paints it at runtime (PLAN.md §4.2).
- The soft contact-shadow blobs under props. Roblox lighting provides these.
- The chain-link mesh on the gas-bottle cage. It is an alpha-tested tiling texture; the cage's frame and bottles are
  still there.
