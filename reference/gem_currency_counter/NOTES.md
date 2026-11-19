# Currency · Gems (top-middle gem counter) — 2026-11-18

Source: `ref_shop_test_section.webp` (video frame 5:35, the game's shop "TEST SECTION"). The user: "Now just build the currency on the top middle". Only the counter was built.

Figma: Splatoon UI `6bTQxv11dp3IMSu63qjgwm` › NewInkShot `2214:918` › GROUP **"Currency · Gems" `2362:24`** at (12658, 5056), 300 × 120, right of "Health Bar · 180" `2353:22`.
The piece is board region (810, 4)–(1110, 124) of a 1920 × 1080 board: canvas = board + (11848, 5052). Board = source × 0.96, with y measured from the game-view top (source y 137).

Layers (bottom → top):
- `Clip (300 × 120)` 2362:2 — mask
- `Game View (Preview Only, not UI)` 2362:3 — locked; the frame's sky with the counter painted out (`gameview_600x240.png`)
- `Gem Counter` 2362:23
  - `Pill` 2362:4 — slanted dark navy #00051A parallelogram, board (850.3–1016.6, 37.4–91.2), right edge leans 2.9 px; drop shadow 2,2 blur 3
  - `Gem Icon` 2362:21: `Outline` (4 px outside miter stroke, #00051A), `Facets` (6 vectors, vertical gradients purple → cyan; "Upper Middle (light)" is the lighter facet), `Facet Lines` (7 dark lines), `Rim Light` (white inside stroke 75 %), `Shine` (white line under the light facet)
  - `Amount` 2362:15 — live text "10", Luckiest Guy 34.88, white, ink box fitted to the frame (35.6 × 24.9 at 900.5, 49)
  - `Plus Button` 2362:22: `Button Base` (magenta gradient #F504B5 → #E826D6 → #E338F6), `Button Face` (#D005AA → #BE24CC, soft pink inner shadow), `Plus` (white cross vector, corner 1.2)
- `Reference` 2362:19 — hidden, locked (`ref_crop_600x240.png`)

Checked first: the lobby's `Gems [Holder]` 2214:2127 (a blue diamond picture) and the Tasks `Crystal` vectors (a plain blue rhombus) don't match this purple crystal, so the gem is new vectors. No textures were needed, so nothing was downloaded from ui-resources.
Font test: "10" ink width/height is Luckiest Guy 1.46, Titan One 1.55, Lilita One 1.38 and Fredoka One 1.29, against 1.43 in the frame. Luckiest Guy was used.
Render vs frame (300 × 120, mean abs RGB difference): 6.4 overall (gem 17.1, pill 12.7, "10" 13.5, + button 8.3). Side by side: `compare_ref_top_render_bottom.png`.
Gotchas: `figma.createVector()` adds a default 1 px black stroke, so clear `strokes` on filled shapes. Also, `figma.group()` puts the new group on top, so after grouping, re-insert the sub-groups (Facets) and Reference at the right index.
Not in Studio.

## 2026-11-18 later: lobby wallet (LobbyHUDNewPolished1 2214:2094)
The user copied the counter into LobbyHUDNewPolished1 and swapped the gem for a coin image (`[Icon]` 2356:243). Then: "Change the color of the '+' to match the same color style as the coins" + "Change & add the gem currency to the frame below".
- **Coin Counter** `2356:223` (renamed from the copied "Gem Counter"; at -1283, 1861): + button recoloured to the coin's gold. `Button Base` #FFEA2E → #FBB406 → #F38206, `Button Face` #FDE20F → #F7A801 + orange inner shadow, `Plus` keeps white + a 1.5 px orange drop shadow (#C75000) so it reads on yellow.
- **Gem Counter** `2367:2` (clone of 2362:23, magenta + kept) at (-1272, 1994.6), pill left aligned with the coin pill (-1258.7) and centred on the old holder's bar (y 2035). Amount "10" like the coin counter (the old holder's "999,999" doesn't fit this pill at this size).
- Old `Gems [Holder]` 2214:2127 was hidden, then DELETED on the user's word ("Delete it", 11-18). It's only in Figma's version history now.
- Then "Bring back the old gems": restored as `Gems [Holder]` **2370:38** = a clone of InkShot's identical copy `1456:195` (LobbyHUDNewPolished1 1256:83; same 270 × 73.5, diamond image bce7b4e2…, "999,999" Fredoka 38.58), at the old spot (-1313, 1998) and layer index (right above Group 522), visible. The new `Gem Counter` 2367:2 sits on the same spot, so it is HIDDEN (kept, not deleted).
Render: `lobby_coin_and_gem_counters.png`.
- Then the user rearranged the wallet themselves: the blue diamond `[Icon]` 2368:253 went into 2356:223, the coin moved to their copy `Coin Counter` 2368:245 (top, y 1831), and the restored `Gems [Holder]` 2370:38 is down to its `More [BT]` button. Next ask: "Change the color to the other '+' to match the blue color of the gems". 2356:223's + now uses the diamond's blues (sampled from image bce7b4e2): `Button Base` #77F3FC → #12A8FC → #0462E8, `Button Face` #2DDDFB → #048AF9 + royal inner shadow #0441C9, `Plus` white + 1.5 px #0438B8 drop shadow. Renames: 2356:223 → "Gem Counter" (it holds the diamond), hidden 2367:2 → "Gem Counter · Purple Crystal (hidden)". Render: `lobby_blue_gem_plus.png`.
