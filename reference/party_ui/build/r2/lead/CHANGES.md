# PartyUI round 2 — the lead's changes (2026-11-08)

The user: "Go with all the recommended picks", then "Open up multiple chats & worktrees to speed up the process". Sessions:
party-server, match-parties, party-client (their own `r2/<name>/CHANGES.md`). Contract: `r2/CONTRACT.md`. Exact copies before
round 2: `ServerStorage.PartyUI_Rollback_R2` (each `From` / `Bytes` / `Checksum`; the party screen template as
`PartyScreen_template_r2before`).

## Switches flipped (attributes on `Controllers.PartyController`)
- `RowStyle = "Heads"` (D15; reverses the user's 11-02 "limited to 2" rule at their request "all the recommended picks";
  `"Two"` = the old row).
- `ToastOverMenus = true` (D11; the invite card also shows over other lobby menus; never during a search).

## Shared config (before → after, bytes / checksum)
| Script | Before | After | What |
|---|---|---|---|
| `Shared.Config.QueueConfig` | 25764 / 1643321952 | 27814 / 150296612 | `FFA_PARTY_SIZE = 4` (`QuickFreeForAll.MaxPartySize`, D8), `Party.InvitePrivacy` / `FriendsCacheTtl` (D18), `GameInviteTtl` / `MaxGameInvites` (D19), `KeepAfterMatch` / `TripTtl` / `RejoinWait` (D9), `Matchmaking.PartyDropInTogether` (D10) |
| `Shared.Config.SettingsConfig` | 5381 / 3397307951 | 5851 / 2388936816 | `Fields.PartyInvites` enum (Everyone default / Friends / Nobody) |
| `Shared.Types.Player` | 9566 / 3141752396 | 9902 / 3892715257 | `PartyInvitePrivacy`, `PlayerSettings.PartyInvites` |
| `Shared.Types.Net` | 27611 / 241825214 | 27866 / 1291265400 | `PartyActionRequest.Action` gains `"GameInvite"` |

## The party screen on every device (PLAN §6)
| Script | Before | After |
|---|---|---|
| `PartyController.PartyScreen` (mirror `build/code/PartyScreen.lua`; pre-round-2 copy `build/after_batch1/PartyScreen.lua`) | 22650 / 1916825288 | 38646 / 1356397438 |
| NEW `PartyController.PartyLayout` (mirror `build/code/PartyLayout.lua`) | — | 4892 / 4033578098 |
| NEW `Tests.Social["PartyLayout.spec"]` (mirror `build/code/PartyLayout.spec.lua`) | — | 5362 / 885060219 |
| `Tests.Social["QueueCore.spec"]` (FFA pin: a party of 2 may queue FFA, D8) | 18662 / 3129134085 | 18755 / 1190584109 |

What it does: `PartyLayout.kind` picks Board (the Figma board) / TV (board x 0.92) / Tablet / Phone (touch under 500 pt tall).
Touch re-lays the template from `PartyLayout.touch` in points (phone: 196 pt party column, member cards that shrink to fit four
above BACK, LEAVE beside BACK, no INVITE PLAYERS label, 2 card columns, the list fading at its top / bottom edges, a 50 pt top
inset under Roblox's buttons; tablet: 250 pt column, the label stays, LEAVE under the last member). Board / TV text sizes and
outlines now follow the board (FigmaSize x board scale). Non-leaders' names sit further left (no crown gap). On a pad: LB / RB /
Y / B chips, the first card takes the focus, the D-pad walks the card grid (UiFx.LinkGrid). Preview attributes on the gui
(session only): `ForceDevice`, `ForceTenFoot`, `PreviewSize`.

Checks so far: `Social/PartyLayout` 8 / 0, `Social/QueueCore` 30 / 0; an Edit-mode smoke run bound a copy of the template and
stepped PC, phone 750 x 369, tablet 1180 x 800, TV and back to PC without errors (layout kinds, columns, rects, chips, fades).
Not yet seen on screen (the Mac was locked).

## On-screen fixes (after the first push; final bytes / checksum)
`PartyController.PartyToast` 21188 / 4202376120 (anchor: Row_ + YouBar rows, the ScreenGui origin), `PartyController.PartyScreen` 38856 / 3906306488
(the pad focus retries until a card has it), `PartyController.PartyLayout` 4928 / 1792543623 (4 pt between crown and name). Screenshots: `captures/`.
