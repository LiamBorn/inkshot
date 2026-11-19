# LobbyHUDNewPolished — Figma import + runtime template (lhp-import), WIP, 2026-11-02

The request: "Now implement the "LobbyHUD" into Studio under the WIP place owned by NightXLiam. 1. Import all the
frames from Figma into Roblox Studio, and make sure they are all scaled for Mobile, Console, and PC. 2. Make sure to
look at the plan of how its Animated, Tweened, and add the effects from the plan" + "Open up multiple Chats/Worktrees",
for `../../PLAN.md` (every ★ + the user's corrections). This session's share (`../CONTRACT.md` §2, §5.1): the Figma
import and the runtime template. Nothing live changed; no scripts in the place were created or edited.

## What exists now (WIP, Edit; both Enabled = false)

| Instance | What |
|---|---|
| `StarterGui.UI.Drafts.LobbyScreen_PolishedImport` | the Figma import (171 descendants; record `reference/lobby_hud_polished_figma_export/README.md`) |
| `StarterGui.UI.Drafts.LobbyScreen_Polished` | the runtime template (188 descendants), CONTRACT §2 tree + gui attributes; see [`TREE.md`](TREE.md) |

No other instance was added or changed. Preview / probe copies (`LobbyScreen_PolishedImportPreview`,
`ProbeLobbyScreen_PolishedImport`, `_lhp_import_dump`) were non-Archivable and are destroyed; a first import build
was replaced (renamed `_old`, rebuilt, old destroyed) after the Plate offset fix below.

## Template (`template_v3.lua`, 19217 bytes, checksum 2281101096)

Clones the import and reshapes it to CONTRACT §2 without moving any part off its Figma box (checked: every part from
the import sits on its import box, 0.000 px; only the Hotbar section box changed, to the CONTRACT's 583–1339 ×
898–1080):
- gui: Enabled false, IgnoreGuiInset, DeviceSafeInsets, Sibling, ResetOnSpawn false, DisplayOrder 0; attributes
  Version / Figma / FigmaNode / DesignWidth / DesignHeight / Built + the 15 switches at the CONTRACT defaults; the
  live LobbyScreen's `Scaler`, `Screen.Scrim` and `Screen.SpawnBtn.Keycap` copied (NCD ids stripped).
- Hotbar: Plate; **Light** { Glow, Shadow, Holder { Gloss } } with white tint art + 5 ink attributes; **Categories**
  { 5 tabs }; IconShadow on every tab (lit only); badges full strength (★ D3).
- SpawnBtn: Body `ShineMask`; the hidden Keycap (50 design px).
- Party: Headshot emptied (SampleImage attribute).
- Players: Slot3 made an ordinary dark row, the white bar became `YouBar` (ZIndex 0); all row bars 9-slice
  (`SliceHeight` attributes); sample state "you = row 3" as drawn.
- TopBar: CloseBtn → TextButton "X" (its background is its hover circle); every Hover and the Tip hidden.
- Checks in the script: every GuiObject AnchorPoint 0.5, 0.5 (0 off), no part named `Name`; refuses to overwrite.

Run through `http://127.0.0.1:8712/template_v3.lua` with the checksum-first loader (Studio result: "built
StarterGui.UI.Drafts.LobbyScreen_Polished: 188 descendants (Frame=43, ImageButton=15, ImageLabel=46,
LocalScript=1, TextButton=1, TextLabel=31, UIAspectRatioConstraint=8, UICorner=18, UIGradient=4, UIPadding=1,
UIShadow=4, UIStroke=15, UITextSizeConstraint=1) | anchors not 0.5,0.5: 0").

## Art and uploads

`make_art.py` (6878 bytes / 2438780175) splits the lit splat into a tintable white/grey Holder + an untinted white
Gloss (per-pixel least squares; the Loadout ink rebuilds the drawn blue, every other tab's ink is fitted to the plan
preview's tinted splat, ~2/255: `art/check_tints.png`, `art/inks.json`), whitens the blurred glow, and makes SPAWN's
ShineMask from the uploaded Body picture's alpha.

| File | Bytes | Checksum | Asset |
|---|---|---|---|
| `art/light_holder.png` (X1) | 24040 | 2729623341 | 91880491965778 |
| `art/light_gloss.png` (X2) | 15423 | 2339776718 | 99697612870993 |
| `art/light_glow.png` (X3) | 66260 | 1421856797 | 132187367138024 |
| `art/spawn_shine_mask.png` (X4) | 3059 | 3029496807 | 80312964130239 |

The import's 32 new pictures: `reference/lobby_hud_polished_figma_export/uploads.json` (README table); the five tab
icons reuse LobbyHUDNew's uploads (pixel-identical).

## Verified

- Import (skill checks): 11 sizes, nothing off screen, 0 new overlaps, sections 0.00 px, inner worst 0.00 px, 30
  labels none squeezed, 0 anchors off, every ImageLabel has an image (all 43 pictures fetched: Success).
- Template vs import, laid out at 1920 × 1080 (`tools/dump.lua` → `dumps/*.json`): every carried-over part on its
  import box (0.000 px); new parts where intended (TREE.md).
- Figma vs Studio, exact (`tools/redraw.py`: the dumps redrawn with the uploaded pictures + Studio's font files over
  Figma's Background render, Figma's frame + overlay renders on top): every section lines up best at a 0, 0 shift;
  import 1.12 / 255 mean difference over the frame (Matching Bar masked), the rest is FredokaOne vs Fredoka Bold.
  Template: the tinted Light looks like Figma's blue splat; the remaining differences are the intended ones (the live
  Scrim, D3 badges, hidden hover / tip). Images: `check/import_compare.jpg`, `check/template_compare.jpg`.
- **Found and fixed:** the planner placed Group 522's flattened Plate 4 px too high (it measures the art on a clone
  without the tab buttons, whose box starts at the bar, but places it in the whole group's box). `fix_plan.py` moves it;
  the import was rebuilt (build.lua 3946846314). Worth a planner fix in the skill (flatten + hidden children).
- No specs run (this session owns none; the template is data for lhp-hud / lhp-corner's specs).

## Tools (this folder)

| File | Bytes | Checksum | What |
|---|---|---|---|
| `tools/dump.lua` | 4167 | 3441863868 | lay a draft out off-viewport at W × H, POST every GuiObject's box + look |
| `tools/receiver.py` | 949 | 1433976649 | the local POST receiver (port 8713) |
| `tools/redraw.py` | 9989 | 3265649853 | redraw a dump + compare with Figma's renders |
| `TREE.md` / `tree_dump.txt` | 16239 / 10576 | 539558858 / 564008192 | the template tree, boxes, asset ids, binder notes |

## Rollback

Nothing to roll back in the live game. To remove this work: destroy `Drafts.LobbyScreen_Polished` and
`Drafts.LobbyScreen_PolishedImport` (the uploads stay on the account, unused).

## Not done / open

- Not live: the dispatcher branch, `HudPolished`, `HudCorner`, the swap and the playtest are the other sessions' / the
  lead's (CONTRACT §3–§4).
- `Status` sits at Figma's current spot (1261–1680 × 37–63), not the CONTRACT's 1467–1886 × 26–52 (the user moved it);
  HudCorner places it by the 14 px rule anyway.
- The 9-slice row bars need `SliceScale = AbsoluteSize.Y / SliceHeight` from HudCorner's Refit (0.5 is right at 1080p).
- `Rim` (SPAWN's second body layer) and `Light.Holder.Gloss` are parts beyond the CONTRACT tree (documented in TREE.md).
- Studio capture of the rebuilt import not taken (Studio wasn't drawing); the exact dump redraw stands in.
