# Brainrot HUD — Figma → Roblox import (2026-10-19)

> "Please import the game labeled "Brainrot" … This will have nothing to do with Splatoon its just for a friend of
> mine for a different game. 1. Make sure its scaled correctly for all devices: Mobile, Console, and PC 2. Make it so
> that it can be edited at any time 3. Make sure its also easy to be scripted. Use the skill to import it … let me know
> after you import it what the frame is called"

- **Figma:** "Splatoon UI" (6bTQxv11dp3IMSu63qjgwm), InkShot page, GROUP **Brainrot 1098:2767** (1920×1080 at 1168, 11791).
  Every layer sat loose in one "HUD" group over a baseplate screenshot ("Background", not imported).
- **Studio:** built in the WIP place as `StarterGui.UI.Drafts.BrainrotScreen_Import` (ScreenGui, `Enabled = false`,
  166 instances), then **exported and deleted from WIP the same day** at the user's request. The only copy is now
  **`BrainrotScreen_Import.rbxm`** in this folder (22,624 bytes, checksum h*31+byte 3542826317; reloaded in Studio
  before the delete: same 166 parts, positions, images, texts and Scaler source). Not part of INKWAVE.
- Built with the `figma-roblox-ui-import` skill (no `--board`: HUD sections each keep their own spot).

## What's in it

```
BrainrotScreen_Import            ScreenGui (IgnoreGuiInset, DeviceSafeInsets, ResetOnSpawn off)
  Scaler                         LocalScript: keeps outlines / big text proportional to the screen (self-contained)
  Screen
    ProgressBar                  Segment1..Segment8 (ImageLabels, left to right), Avatar (round, 50 % black backing)
    TopButtons                   ShopBtn / HomeBtn / SellBtn (ImageButtons): Art (picture) + Label {Shadow, Text}
    Announcement                 Banner (native fading black strip) + Message {Shadow, Text}
    SideMenu                     StatsBtn / ShopBtn / IndexBtn (ImageButtons): Art + Icon + Label {Shadow, Text}
                                 ShopBtn.Alert (red dot, Frame) holding Mark ("!") -> Alert.Visible toggles the badge
    Offers                       Offer1 / Offer2 (ImageButtons): Rays, Icon, ItemName {Shadow, Text}, Price {Shadow, Text},
                                 RobuxIconShadow + RobuxIcon
    Wallet                       Speed {Icon, Amount}, Cash {Icon, Amount}, FriendBoost {Label, PlusBtn {Face, Plus}}
    Boosts                       Boost1..Boost4: Icon + Timer {Shadow, Text}
```
(`Speed` is named after its shoe icon; the Figma had no name for that row.)

Texts with a drop shadow are a Frame holding two TextLabels, `Shadow` (black, 2-3 px lower) and `Text`: set both.
Plain texts (Wallet amounts, FriendBoost.Label) are single TextLabels. Font: Montserrat Extra Bold (Roblox has it).

### Scripting
```lua
-- LocalScript inside BrainrotScreen_Import
local screen = script.Parent:WaitForChild("Screen")

local function setText(holder, text)          -- holder = a {Shadow, Text} frame, e.g. Announcement.Message
	holder.Text.Text = text
	holder.Shadow.Text = text
end

screen.TopButtons.SellBtn.Activated:Connect(function() print("sell") end)
screen.SideMenu.ShopBtn.Alert.Visible = false
setText(screen.Announcement.Message, "DOUBLE CASH WEEKEND!")
setText(screen.Boosts.Boost1.Timer, "04:59")
screen.Wallet.Cash.Amount.Text = "$1,250,000"
screen.ProgressBar.Avatar.Image = game.Players:GetUserThumbnailAsync(game.Players.LocalPlayer.UserId,
	Enum.ThumbnailType.HeadShot, Enum.ThumbnailSize.Size150x150)
```
Every button is an ImageButton (`Activated` works for mouse, touch and gamepad). Text boxes were widened past the
sample words so longer values fit (Amount 420 px, Message 1100 px, Price 100 px, ItemName 190 px, button labels).

### Editing / recolouring
- Everything is Scale-sized and AnchorPoint 0.5, 0.5: move / resize any part by hand.
- Button faces, side-button faces, bar segments, rays and the plus button are pictures (Figma used 8-10 blended
  gradients, masks and pattern fills per face that Roblox can't draw natively): swap `Art.Image` / `Segment.Image`
  for a new look, or tint with `ImageColor3`.
- Icons are their own ImageLabels (`Icon`), so they can be swapped without touching the button art.

## Scaling
Each top-level section has a UIAspectRatioConstraint (FitWithinMaxSize) and sits centred on its design spot in screen
scale; ScreenInsets = DeviceSafeInsets keeps it out of notches. Checked at 11 sizes (iPhone SE 667×375 … 4K) —
nothing off screen, no overlaps, section error vs Figma 0.00 px, no squeezed text, inner parts 0.00 px.

## Pictures (rbxassetid, uploaded by LiamBorn)
| key | part | asset |
|---|---|---|
| R1-R8 | ProgressBar.Segment1-8 | 138300464784401, 91502566686143, 104802311774932, 130739378113703, 96993253358375, 95053586210521, 103756357664439, 140192963858772 |
| R9 | ProgressBar.Avatar (placeholder headshot) | 133757326334811 |
| R10 / R11 / R12 | TopButtons Shop / Home / Sell Art | 89133714875537 / 95863178610776 / 72966596738843 |
| R13 / R15 / R17 | SideMenu Stats / Shop / Index Art | 87131195037802 / 117358740762902 / 122694374664235 |
| R14 / R16 / R18 | SideMenu Stats / Shop / Index Icon | 86950103470930 / 85400810683136 / 78553535742571 |
| R19 (=R22) | Offers Rays | 98379383051573 |
| R20 (=R23) | Offers gift Icon | 110811355340902 |
| R21 (=R24) | RobuxIcon + RobuxIconShadow (tinted black) | 112214594245792 |
| R25 / R26 | Wallet Speed / Cash Icon | 88781720068417 / 89292625239125 |
| R27 | FriendBoost.PlusBtn.Face (face + lip) | 71544417161112 |
| R28 (=R29-31) | Boosts clover Icon | 138019399564497 |

## Pipeline (reproducible)
1. `make_params.py` → params.json (HUD group cut, 16 `groups`, 12 `move`s, 6 `flatten`ed masked-gloss buttons).
2. planner sheet mode (`--store`): 77 elements, 31 pictures, plan 7607 chars hash 3752318387 (plan_hash MATCH).
3. sheet.png (2x export of the TEMP sheet 1114:3) + raw/ (16 source images by SHA-1).
4. `fix_plan.py` (39 changes; see its docstring) → plan_fixed.lua; `prepare.py` → 31 pictures → 25 uploads;
   `post_prepare.py` (segments turned 90° cw — checked against Figma's render, ~5/255 vs ~20+ the other way;
   PlusBtn face = Figma's 2x render of the group).
5. `gen_build.py BrainrotScreen_Import "1098:2767 Brainrot"` → build.lua 28138 bytes, checksum 1568524015 →
   `Frame=32, ImageButton=9, ImageLabel=33, TextLabel=36 | anchors not 0.5,0.5: 0`, no missing assets.
6. post_build (36 UITextSizeConstraints removed), probe, inner: all pass (numbers above).
7. Visual: this Studio session fetched no images at all (older drafts' images failed too), so the layout was dumped
   from the preview copy (check/studio_dump.json) and redrawn with the uploaded art (check/redraw.py →
   check/studio_redraw.png, compare.jpg: Figma on top, Studio layout at the 1464×640 viewport below). Matches.
8. TEMP Figma page deleted; group bounds unchanged afterwards.

## Not done / to know
- Not wired to any game code (it's for another game). To use it: in the other game, right-click **StarterGui →
  Insert from File… → BrainrotScreen_Import.rbxm**, then tick `Enabled` (it was exported disabled).
- The pictures belong to the LiamBorn account. If they show blank in the friend's game, share the image assets with
  that experience in Creator Hub (asset → permissions) or have the friend re-upload final/*.png and swap the ids.
- Avatar image is the Figma placeholder; set it from the player's headshot at runtime (snippet above).
- Live in-game look (with real image fetching) not seen in Studio this session; layout verified by numbers + redraw.
