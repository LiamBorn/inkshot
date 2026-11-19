# Lobby perf pass: before (13 Nov 12:49Z / 13:56Z, Studio in the background) vs after2 (14 Nov 00:34-00:38Z, fresh Studio in front)

Each screen's own step, ms per rendered frame (the before run's render steps ran ~15/s, so its ms/call is the fair
number). Full text: perf_after2.txt (and perf_before_idle.txt). The 22:00Z "after" capture ran in a degraded Studio and
is not used.

| capture | label | before | after2 | change |
|---|---|---|---|---|
| lobby idle | PassController | 0.158 | 0.009 | -94% |
| lobby idle | AdminDashboardController | 0.046 | 0.029 | -37% |
| Weapons | LobbyController (Weapons binder) | 0.892 | 0.278 | -69% |
| Shop | LobbyController (Shop page binder) | 1.092 | 0.367 | -66% |
| Inventory | InventoryController (InventoryScreenPages) | 0.955 | 0.171 | -82% |
| Inventory | TitleController (per call) | 0.360 | 0.063 | -83% |
| Pass | PassController (Missions shown) | 0.456 | 0.075 | -84% |
| Party | PartyController (PartyScreen shown) | 0.184 | 0.032 | -83% |
| Update List | UpdateListController | 0.288 | 0.057 | -80% |
| Test Range | Showroom.Range | 1.736 | 0.204 | -88% |
| Test Range | LobbyController (range open) | 2.164 | 0.200 | -91% |
| Gamemodes | GamemodesController | 0.795 | 0.013 | not comparable: the Gamemode Selector replaced the screen at 23:15Z |

fps before 52.9-58.9 (24.6 in the range run) -> after2 58.4-60.0 on every screen. Client measured work after2:
1.8-3.4 ms per frame, most of it PaintRenderer and CharacterVisualController (not part of this pass).
