# InventoryLayout + InventoryPad: the API as built (inv-layout, 2026-11-04)

Both live under `StarterPlayer.StarterPlayerScripts.Client.Controllers.InventoryController` (CONTRACT §4.4 / §4.5).
Local sources: `build/layout/InventoryLayout.lua`, `build/layout/InventoryPad.lua` (checksums in `CHANGES.md`).
Numbers = the preview engine `preview/finalinventory.js` (BOARD, touchGeom, rowLayout, spots/OFF, the strip, the bar).

## InventoryLayout (pure: no instances, no services, no state)

**Units.** Every box is `{ X, Y, W, H }` = TOP-LEFT corner + size, in **canvas px** (the Board's design px: the Figma
board 1920 x 1080 on PC / Wide / Console; the touch canvas on Tablet / Phone). Centres are named `CX, CY`.
`InventoryLayout.udim(box, parentW, parentH, originX?, originY?)` turns a box into `(Position, Size)` UDim2 in Scale
for an AnchorPoint 0.5 child of a parent that is `parentW x parentH` canvas px with its top-left at `(originX, originY)`.

### `InventoryLayout.mode(viewport: Vector2?, device: "Mouse" | "Gamepad" | "Touch" | nil) -> Mode`
- Touch: `"Phone"` when the screen's short side < 500 pt, else `"Tablet"`.
- Gamepad: `"Console"` (the board x0.92, title-safe).
- Mouse (or nil): `"Wide"` when W / H > 16/9 + 0.01, else `"PC"`.
- A viewport of <= 1 px (Edit, ServerStorage) counts as 1920 x 1080.

### `InventoryLayout.geometry(mode, n, viewport?) -> Geo`
`viewport` nil = the mode's reference screen (PC / Console 1920 x 1080, Wide 2520 x 1080, Tablet 1067 x 800, Phone
1097 x 507), where Scale = 1 and every number equals the preview's.

| Field | What |
|---|---|
| `Mode`, `Touch`, `Count` (= n), `Viewport` | |
| `Canvas = { W, H }` | 1920 x 1080 (PC / Wide / Console). Tablet H 800, Phone H 507, **W = H x the screen's aspect** (min 1067 / 900), so the touch canvas fills the screen: 1067 x 800 on 4:3, 1097 x 507 on 844 x 390 |
| `Aspect` | W / H: set the Board's UIAspectRatioConstraint to it |
| `BoardScale` | the Board's size as a share of its fit: **Console 0.92**, else 1 (Board Size = UDim2.fromScale(BoardScale, BoardScale) with the aspect constraint, centred) |
| `Scale` | screen pt per canvas px = min(vw / W, vh / H) x BoardScale (you don't need to compute it) |
| `Pins = { Left, Right }` | Wide only: -ext / +ext canvas px (ext = the board's distance to the screen edge); else 0. Make `Board.Left` and `Board.Right` full-canvas frames `(0, 0, W, H)` shifted by these and place their children with the UNPINNED boxes below; `InventoryLayout.pinned(geo, box, "Left" / "Right")` gives the on-screen box |
| `CardK` | card scale: PC 1, Tablet 0.7, Phone 0.9 (a card = 270k x 335k; its insides scale with it) |
| `PerRow`, `Rows`, `Cols` | 5 (grid) or 999 on the phone (one row) |
| `Cards[i]` | `{ X, Y, W, H, K, GX, GY, Slot, Row, Col }`: X, Y canvas px at scroll 0; **GX, GY = inside the Grid's content** (CanvasPosition 0); Slot = i - 1 |
| `Grid` | `{ X, Y, W, H, ContentW, ContentH, Axis, MaxScroll, Step, SoftStart, SoftEnd, Bar }`: the ScrollingFrame's box (room for the count-splat stamp and the corner splats), its content size, `Axis` "None" / "X" (phone strip) / "Y" (more than 2 rows), MaxScroll (canvas px), Step (a row 381k / a phone card 263), soft-end sizes (22 / 30 px), `Bar` = the track box |
| `Splats[1..3]` | TopRight, BottomRight, BottomLeft: `{ Name, X, Y, W, H, CX, CY, GX, GY, Rotation, Turn }`: box + centre in canvas px at scroll 0, **GX, GY = centre in grid content px**, `Rotation` = Roblox degrees (= -Figma: -12, -10, 18), `Turn` = Figma. **Empty list when n = 0.** D31: they sit on the corner cards of THIS n. If they stay in `SplatsBehind` and the grid scrolls, place them at `Grid.X + GX - scrollX`, `Grid.Y + GY - scrollY`; or parent them into the Grid behind the cards (the phone preview clips them with the strip) |
| `Popup` | `{ X, Y, W, H, K, CX, CY }`: the **Box** (635.52K x 308.16K) at its place. PC (656, 395) K 1; Tablet K 1.1 centred (+6 down); Phone K 1.14 centred, y 110. Scale the CrateOpening group by K and put its Box here |
| `Back` | box + `TextSize` (PC 17, 970, 265.29 x 83.47, 40; touch 14u, H - 70u, 176u x 58u, 27.7u) |
| `TopBar` | Roblox's own top bar area (keep it clear) |
| `Coins`, `Gems` | `{ Hold, Plus, Amount, Icon, Gain }`: boxes; `Amount.TextSize`; `Gain = { X, Y, TextSize }` (the "+2,500" start, rises 22 px) |
| `Empty` | box + `Title`, `Sub`, `Shop` (boxes in canvas px, each with `TextSize`) |
| `Text` | FredokaOne TextSize in canvas px: `Name, Sub, Count, Back, Amount, Gain, Title, Owned, Button, Tier, Skins, Pct, Desc, EmptyTitle, EmptySub, Shop` (x Scale = pt) |
| `MinTap` | canvas px that make 44 pt (touch; 0 otherwise). `InventoryLayout.hitBox(geo, box)` grows a box to it |

### Other functions
- `InventoryLayout.popupRow(amounts: { number }, kind: "Crate" | "Consumable", k: number?) -> { Contents = box?, Desc = box?, Open = { box } }`
  in **Box px** (relative to the Box's top-left; the Box is 635.52 x 308.16 at k = 1): y 229.48, h 50, CONTENTS / Desc
  159 wide (Desc takes CONTENTS' slot), amounts 75 wide, 64 after CONTENTS, 24 between, the row centred on Box x 304
  (= board x 960). All four = your frame (56 / 279 / 378 / 477).
- `InventoryLayout.reflow(n, removedIndex) -> { { From, To, Order } }`: card indices (1-based) of the cards after the
  removed one, each one place back; `Order` 1.. = the stagger index (`InventoryMotion.start(T.Leave.Slide, Order)`).
  Boxes: `InventoryLayout.cardBox(geo, slot)` works for any slot; the new corners = `geometry(mode, n - 1, vp).Splats`.
- `InventoryLayout.cardBox(geo, slot) -> box` (same fields as Cards[i]).
- `InventoryLayout.scrollFor(geo, index, current) -> number`: the scroll that brings card `index` into view (rows on Y,
  whole cards on X), clamped.  `InventoryLayout.clampScroll(geo, s)`.
- `InventoryLayout.bar(geo, scroll) -> { X, Y, W, H, Visible }`: the thumb (the preview's thin bar).
- `InventoryLayout.hitBox(geo, box) -> box`, `InventoryLayout.pinned(geo, box, side) -> box`, `InventoryLayout.udim(...)`.

## InventoryPad (the gamepad graph, PLAN §6 / D17)

```lua
local pad = InventoryPad.new({
	Ring = board.FocusRing,      -- optional: without it the pad makes its own (white 4 px + green glow) in Layer
	Layer = board,               -- the ring's parent (default Ring.Parent)
	Back = left.BackBtn,         -- ▼ from the last row
	GemPlus = gems.PlusBtn,      -- ▲ from the first row
	CoinPlus = coins.PlusBtn,    -- ◀ from the gem "+"
	Shop = empty.ShopBtn,        -- the grid's stand-in when there are no cards
	Pixel = function() return board.AbsoluteSize.Y / geo.Canvas.H end,  -- screen px per canvas px (ring pad 8, stroke 4)
	OnFocus = function(obj, kind, index) end,  -- kind "Card" | "Button" | "Back" | "Plus" | "Shop" | "None": apply M2 / M6, scroll
	OnContents = function() end, -- X while the pop-up is open (the CONTENTS toggle)
	Enabled = false,             -- SetEnabled(true) on Gamepad
})
pad:Grid(cardButtons, geo.PerRow)          -- the Card_<Id> ImageButtons in grid order (call again after every re-lay)
pad:Popup({ contentsBtn, open1, open2 }, { Focus = open1 })  -- the visible row in order; nil = closed
pad:Focus(obj)                              -- ring + GuiService.SelectedObject (running + enabled only)
pad:Default() -> GuiObject?                 -- the first card, else SHOP, else BACK (for GetDefault)
pad:Step(dt)  pad:SetEnabled(on)  pad:Inspect()  pad:Destroy()
pad:_move("Left" | "Right" | "Up" | "Down") -> GuiObject?   -- test hook: what the D-pad does
pad:_x() -> boolean                                         -- test hook: what X does
```

- Links (NextSelection*; "stay" = a link to itself, so Roblox never guesses): ◀ ▶ through the grid in reading order (▶
  at a row's end = the next row's first, ◀ at a row's start = the row above's last); ▲ row above, from the first row the
  gem "+"; ▼ the card below, else the last card when there is a row below, else BACK. Gem "+": ◀ coin "+", ▼ the card
  you came from (default the first row's last). Coin "+": ▶ gem "+", ▼ the same. BACK: ▲ the card you came from
  (default the last row's first). Phone row (PerRow 999): ▲ the gem "+", ▼ BACK. No cards: SHOP sits in the grid's place.
- Pop-up: ◀ ▶ along the row (no wrap), ▲ ▼ stay; the cards / BACK / "+" are not Selectable while it is open (restored on
  `Popup(nil)`). If the focused button left the row (M12), the ring moves to the one now at its place.
- X: bound with ContextActionService at **priority 3101** only while the pop-up is open with CONTENTS in its row and the
  pad is enabled (only on a running client: never in Edit / specs); calls `OnContents`, Sink. B stays InventoryController's: in
  your CloseCard call `pad:Popup(nil)` then `pad:Focus(theCard)`.
- Every linked object gets a blank `SelectionImageObject` (and keeps it: a watcher re-sets it if UiFx's deferred
  adoption swaps in its ring), so Roblox's blue box / UiFx's ring never draw.
- The ring follows `GuiService.SelectedObject` when it is one of ours, glides 0.12 s Cubic Out (InventoryMotion.T.Ring,
  Pad 8, fade 0.12), Step-driven (deterministic), and tracks the target's live box (scroll, hover growth). Mouse / touch:
  `SetEnabled(false)` fades it out and unbinds X.
