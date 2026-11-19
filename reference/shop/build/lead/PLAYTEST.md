# Shop live playtest (lead), after the swap + suites

Recipe: `~/.claude/skills/roblox-ui-go-live/references/playtest.md`. Scripts: `.../scripts/studio/playtest_ready.lua`, `logs.lua`.

## Before

- `get_studio_state` = Edit, nothing playing. Take `reference/admin_dashboard/build/.playtest_lock` (mkdir + `owner`).
- The screen must be unlocked and Studio in front (ask the user). In the background the client draws ~0 frames.
- Studio purchases write to the Studio test profile (`InkwaveProfiles_Studio`): tell the user what was granted.

## Steps

| # | What | How | Pass when |
|---|---|---|---|
| 1 | Start | `start_stop_play(true)`, `playtest_ready.lua` (Client) | `LoadingDoneAt` set |
| 2 | Bound | ShopController.DevBridge `State` | IsLive true, the binder is Final, the view has Featured + 3 deals + 3 packs, Gems shown |
| 3 | Open from the SHOP tab | LobbyController.DevBridge `Press` on the lobby HUD's SHOP tab (find its path in PlayerGui.LobbyScreen) | SPAWN splat wipe, then M1 (cards rise 35 ms apart, -8° old price, strike, -30 % stamp); captures at +0.3 / +0.7 / +1.2 s in one batch |
| 4 | Click rule (D7) | `Press` "Screen.Board.Featured.Price.BuyBtn" | selected look on the click only (yellow splat on the left), then the Studio stand-in prompt |
| 5 | Buy (Featured) | DevBridge `Prompt` {Choice = "Buy"} | server log: Studio test path receipt; OWNED on the card; toast |
| 6 | Cancel (a deal) | `Buy` {Key = "Deal1"}, `Prompt` {Choice = "Cancel"} | back to rest, nothing granted |
| 7 | Gem pack | `Buy` {Key = "Pack1"}, `Prompt` "Buy" | 5 gems fly to the counter (E6), the count-up (E7), "+500" |
| 8 | Inspect | `Inspect` {Key = "Featured"} → back; `Inspect` {Key = "Deal1"} → back | the bundle room / the Test Range, and Back returns to the Shop |
| 9 | "+" → packs (M8) | the lobby HUD's gem "+", and the Final Inventory's "+" (`ShopController:OpenAtPacks`) | the Shop opens and glides to the packs; the prices pop |
| 10 | Close (M9) | LobbyController.DevBridge `Back`, also Backspace | fold + fade in 0.40 s, the lobby is back |
| 11 | Gamepad | ShopController `Device` "Gamepad" | console layout, focus ring (M12), the B glyph on BACK; B closes |
| 12 | Touch | `Device` "Touch" (the real viewport; phone sizes are covered by Shop/ShopLayout's 44 layouts) | the touch row, the "+" grown to 44 pt, the scroll works |
| 13 | SOON | a SOON card (if the day's deals have one) | the shake (M5), nothing bought |
| 14 | Logs | `logs.lua` on Client + Server | no errors from Shop / Store / Lobby |
| 15 | Stop | `start_stop_play(false)`, `get_studio_state` | Edit again; release the lock |
