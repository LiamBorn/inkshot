> Superseded 2026-11-12 ~15:10Z by CHANGES.md (the current record: outcomes, checksums, specs, runs). Kept as the working log.

# audit-lobby-ui working status (2026-11-12) — staged = hunk built locally (tools/h_*.py -> push/batch_*.lua), not pushed yet

| id | status | where |
|---|---|---|
| lobby#1 | PUSHED + spec PartyCards | PartyScreen |
| lobby#2 | PUSHED + spec WalkerRetry | LobbyWalk |
| lobby#3 | PUSHED + spec RangeGuards | Showroom, Range |
| lobby#4 | PUSHED + spec RangeGuards | Range |
| lobby#5 #6 #11 | client no change (audit-server verified 13:2xZ) | - |
| lobby#7 #8 #9 #10 | PUSHED + spec TeleportWatch | MatchmakingModel, MatchmakingController |
| lobby#12 #13 | staged batch_A | LobbyController (h_lobbyctl_1) |
| lobby#14 #21 #22 #41(news) | staged batch_A | PartyController |
| lobby#36(toast) #41(toast) | staged batch_A | PartyToast |
| lobby#40(deploy wipe) | staged batch_A | LobbyController (h_lobbyctl_2) |
| lobby#20 | staged batch_B | GunPreviewScreen |
| lobby#24 | staged batch_B | WeaponsScreenFinal |
| lobby#25 | staged batch_B | WeaponsScreenMin |
| lobby#15(Final) #23 | staged batch_B | ShopFinal |
| lobby#35 | staged batch_B | ShopFinal.ShopInk |
| lobby#27 | staged batch_C (+ RangeGuards #27 tests) | Range (h_range_2), Showroom (h_showroom_2) |
| lobby#28 | staged batch_C (camera save/restore + tolerant compare); Atmospheres part skipped | Range (h_range_3), Showroom.Scene |
| meta#10 #12 | staged batch_D | EquipController |
| meta#11 (EC part) | staged batch_D + spec EquipSends | EquipSender |
| meta#19 + D3 row | staged batch_D | DashView |
| meta#20 | staged batch_D + spec TitleDecline | OverheadTitles, LobbyTitle |
| meta#22 | staged batch_D | PassController.Missions |
| meta#26 | staged batch_D | PassController |
| lobby#29 (MC part) | staged batch_E | MatchmakingController (h_mmctl_2) |
| lobby#46 (Band tween) | staged batch_E | StoreButtons |
| lobby#43 (lazy) | staged batch_E | GamemodesController |
| meta#29 | staged batch_E | UI.Titles.TitleRender |
| lobby#16 #17 #18 | staged (peer: Shop v2) + spec GiftGuards | GiftPicker (h_giftpicker_1) |
| lobby#19 | TODO: needs a live pull (changed since 11-11) | MonetizationPackScreen |
| lobby#34 | not a bug (kit owner + binders checked) | - |
| D5 / meta#6 | waiting for audit-server's CrateConfig.finalOdds | InventoryScreenPages, ShopPage (peers) |
