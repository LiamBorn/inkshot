# Party Invite: LIVE in WIP (2026-11-17)

**Asked:** "Import this plan into Studio make sure to directly import the Figma Frame from "InkShotNew" page into WIP 1. Make
sure to remove the current Party frame and replace it with the new one 2. Since there is already a PC icon representing what
platform a player is playing on, now add Mobile, and console one"

**What is live (WIP place, not published):** `StarterGui.UI.PartyScreen` is the Figma frame NewInkShot `2292:3354`
(Version "PartyInvite"), built from the import `Drafts.PartyInviteScreen_Import` (README in
`reference/party_invite_figma_export/`). The PartyUI screen it replaced is parked as `Drafts.PartyScreen_PartyUI` (rollback).
The controller is unchanged: the dispatcher `PartyController.PartyScreen` picks the binder by the gui's Version.

## Decisions → built (PLAN.md §8, all ★)

| # | Built |
|---|---|
| D1 | Version "PartyInvite" on UI.PartyScreen; PartyUI = the rollback (a template swap) |
| D2 | `InkFx = false`, no splats anywhere |
| D3 | the SPAWN open wipe stays (ScreenPolicy unchanged); close = UiScreens' fade |
| D4 / D5 / D7 | the Server Status row through GameplayHUDNew's `ServerStatus` module (region = your country, ping, FPS, "Version <place version>"); hidden on touch |
| D6 | FRIENDS opens first |
| D8 | the crown on the leader only once the party has 2+ |
| D9 + request 2 | **device icons PC / Console / Mobile** on every member: your own from this client (`platform`: ten-foot = Console, touch without a keyboard = Mobile, else PC); everyone else from their Player attribute `Device`, which PartyService sets from each client's `RequestPartyAction { Action = "Device", Device }` (cosmetic, self-reported; sent at bind and re-checked every 5 s, only when it changes) |
| D10 / D11 | you on top; empty slots shown faded, hover "+", a click opens FRIENDS with SEARCH focused |
| D12 | IN A MATCH (InkShot elsewhere, no button) / ON ROBLOX · not in this server (+ INVITE = Roblox's game invite) |
| D13 | INVITE (blue) → SENT (green + the 60 s line) → JOINED! / DECLINED (red, shakes) / NO ANSWER (grey) |
| D14 | MAKE LEADER / REMOVE slide out beside the clicked slot (leader only); your own card shows LEAVE PARTY in a party |
| D15 / D16 | no count pill, no scroll bar |
| D18 | phone / tablet: the party column at the left (under Roblox's buttons), SEARCH + tabs from the grid's edge, the X at the right edge, two big columns of cards, no status row |
| D19 | pad: LB / RB above the tabs, Y on SEARCH, B on the X, A on the focused card's INVITE; the hover look instead of a ring; first focus = first card |
| D20 | the lobby blurred behind (PartyBlur 12) + the squares, no scrim |
| D21 / D22 | square headshots; the X on every device (it is BACK) |

**Motion built (PLAN §5):** M1 entrance (title drop, divider reveal left → right, your card slides in + face pop, slots rise, SEARCH
drops, tabs / X pop, cards rise row by row with face pops and INVITE sliding in, squares fade in), M2 card hover (UiFx 1.03 + the
white outline), M3 INVITE grows on hover / focus, M4 state changes (0.14 s colour, squash, DECLINED shake), M5 tabs (plate
cross-fade 0.18 s, the new list rises in), M6 search (outline, placeholder dims, ✕ pops, cards glide 0.22 s), M8 the X (grow, rim
#F21B52 → #FF4F7A), M9 slots, M11 options / LEAVE PARTY, M12 the A glyph. **Not built:** E6 (the joined face's flight into the slot:
the slot pops instead), E3 (INVITE sheen), M10's own close (UiScreens' fade does it), D17 (the invite toast's spot while this screen
is open: it still lands at its lobby anchor).

## Code (Studio; checksums = (h*31+byte) % 2^32)

| Script | Bytes / checksum | Change |
|---|---|---|
| `Client.Controllers.PartyController.PartyScreen` | 1365 / 3309557406 | NEW: the dispatcher (`code/PartyScreen.lua`) |
| `…PartyController.PartyScreenV1` | 42192 / 1427682608 | the old binder, renamed, source unchanged |
| `…PartyController.PartyInviteScreen` | 47194 / 2246913504 | NEW: the binder (`code/PartyInviteScreen.lua`) |
| `ServerScriptService.Server.Services.PartyService` | 12516 / 3556213363 (was 12048 / 1613913884) | "Device" handled before PartyCore: sets the Player attribute |
| `…PartyService.SocialKit.SocialSchemas` | 3524 / 1728074631 (was 3221 / 2506132143) | PartyAction: "Device" + optional `Device` ∈ PC / Console / Mobile |
| `ServerStorage.Tests.Social.PartyInviteScreen.spec` | 16853 / 422746363 | NEW: 17 cases |
| `ServerStorage.Tests.Audit.Lobby.PartyCards.spec` | 7037 / 1262970577 (was 6164 / 1637382603) | runs on both designs (live + the other one in Drafts) |

Unchanged: PartyController 31050 / 2612422567, PartyModel 10824 / 2076338749, PartyLayout 4928 / 1792543623, PartyToast,
PartyRow, PartyCore. Sources as they were: `before/`.

**Templates:** `code/template_party_invite.lua` built `Drafts.PartyScreen_PartyInvite` from the import (ServerStatus 241 × 26;
Member1 + Member2-4 {Empty, Plate, Avatar, PlayerName, Username, DevicePC / DeviceConsole / DevicePhone, Crown, Plus}; Options
{MakeLeaderBtn, RemoveBtn}; LeaveBtn; SearchBox.Box TextBox + ClearBtn; ALL's label as Frame{Shadow, Text}; Grid ScrollingFrame
(x 677.5..1587.5, y 270.7..1080, no bar); Templates.Card (ImageButton: Hover, Plate, Avatar, PlayerName, Username, InviteBtn
{Rim, Face, Label, Timer}, WhereLines, PadA)). Then each tab got `Plate` (idle, 42 %) + `PlateOn` (selected, opaque white) from
the two extra uploads (TabAllIdle 112011424297502, TabFriendsOn 95710604136955). `swap.lua` / `rollback.lua` here.

## Tests

- Before the swap: Party 207/207, SocialKit 11/11; new spec 17/17, PartyCards 8/8 (both designs).
- After the swap: **Party 228/228, SocialKit 11/11, UIKit 145/145 (1 skipped), Lobby 1334/1334 (4 skipped).** After the last
  binder fix: Party 228/228.
- Not run: the full suite (Studio swap at 13.5 of 14.3 GB, a peer building in the same Studio).

## Verification

- Edit previews of the binder (`captures/edit_pc.jpg`, `edit_phone.jpg` 844 × 390, `edit_tablet.jpg` 960 × 640,
  `edit_console.jpg` TV + pad glyphs).
- Live playtest (`captures/live_friends.jpg`, `live_all_hover.jpg`): PartyController bound the new screen (no BindError), the
  server set `Device = "PC"` from the report, Open → the wipe → shown at 0.47 s with Blur 12; your card "Liam" + PC icon; the
  real online friends as ON ROBLOX + INVITE; a real click on ALL ("NOBODY ELSE IS IN THIS LOBBY YET"); FakePeople 7 → cards; hover
  outline; INVITE on a fake player → the server refused (TargetNotFound) → news line "A player left the lobby"; a real click on the
  X → closed, the lobby back, PartyBlur gone. Logs: no errors from the party code.
- Found live and fixed: your device icon sat over the end of your name (placed before Luckiest Guy loaded); it now re-places when
  the name's measured width changes. Not re-checked in a playtest.

## Rollback

Run `rollback.lua` (Edit): PartyUI back live, PartyInvite parked as `Drafts.PartyScreen_PartyInvite`. No code change: the
dispatcher sends any other Version to PartyScreenV1. The Device report stays harmless (it only sets an attribute).

## Not done

Publish (the user's call); a two-account test (invite / accept / decline / MAKE LEADER / REMOVE / LEAVE with a real second
player, other members' console / mobile icons on real devices); E6 / E3; D17 toast placement; the full suite.
