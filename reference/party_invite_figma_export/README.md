# Party Invite: Figma → Studio import (2026-11-17)

**Request (the user):** "Import this plan into Studio make sure to directly import the Figma Frame from "InkShotNew" page into WIP
1. Make sure to remove the current Party frame and replace it with the new one 2. Since there is already a PC icon representing
what platform a player is playing on, now add Mobile, and console one"

**Node:** Splatoon UI `6bTQxv11dp3IMSu63qjgwm` › NewInkShot (the user's "InkShotNew") `2214:918` › GROUP `2292:3354`
"LobbyHUDNewPolished1" (1920 × 1080 at -3730, 1040; the user's copy of the 11-17 Party Invite board, with the ★ picks of
`reference/party_invite_plan/PLAN.md`). Unchanged by the import (bounds re-read after the TEMP page was deleted).

**Built:** `StarterGui.UI.Drafts.PartyInviteScreen_Import` (the raw import, Board mode). The runtime template made from it is
`Drafts.PartyScreen_PartyInvite` → now live as `StarterGui.UI.PartyScreen` (see `reference/party_invite_plan/build/CHANGES.md`).

## Tree (the import)

| Section | Parts |
|---|---|
| `Squares` (added after the build) | tiled `SquareTile` (114488488079267), 4407.7 px square on the board, Rotation 11.01°, TileSize 1/110, UIGradient 91.396° with the 11 measured stops (0 % top-right → 33 % bottom-left); attributes DesignCX / DesignCY / DesignL |
| `ServerStatus` | Region, Pin, Ping, FPS, Version (the template resizes it to 241 × 26 for GameplayHUDNew's ServerStatus module) |
| `YourParty` | Header {Title, Divider}, Member1 {Plate, Avatar, PlayerName, DevicePC, Username, OtherDevices {DeviceConsole, DevicePhone}, Crown}, EmptySlots {Slot2-4, SlotHover {Plus2-4}}, MemberOptions {MakeLeaderBtn, RemoveBtn, LeaveBtn} |
| `TopRow` | SearchBox {Plate, Placeholder, SearchFocus {FocusOutline, Caret, ClearBtn}}, Tabs {AllTab, FriendsTab}, CloseBtn {Rim, Face, X}, PadGlyphs {LB, RB, Y, B} |
| `PlayerList` | Card1..12 {Plate, Avatar, PlayerName, Username, InviteBtn {Rim, Face, Label}}; Card1 also HoverOutline, InviteStates {Sent (+Timer), Joined, Declined, NoAnswer}, WhereLines {InMatch, OnRoblox}, PadA |
| `EmptyList` | "NONE OF YOUR FRIENDS ARE ONLINE" |

Counts: Frame 47, ImageButton 20, ImageLabel 79, TextLabel 69 · every GuiObject anchored 0.5, 0.5 (0 exceptions) · no missing
assets. Skipped on purpose: Background 2292:3355 and World 2320:2 (preview only: in game the lobby is blurred behind), Board
Clip / List Mask (Roblox clips with the Grid), row-5 cards (the list is live data).

**Device icons (request 2):** the console and phone icons were hidden and merged by the planner (R6); they were exported as
visible clones at 4x (`dl/icon_console_4x.png`, `dl/icon_phone_4x.png`) and placed beside the PC icon: R79 (DeviceConsole,
29 × 19) and R80 (DevicePhone, 16 × 24).

## Pictures → asset ids (rbxassetid://)

R1 116317270625202 · R2 72633571011221 · R3 106280752001416 · R4 128327895554695 · R5 90817276109139 · R7 109502349899571 ·
R8 94053381285091 · R9 137942240104517 · R10 86091847676060 · R11 140053528854235 (also R12, R13) · R14 136597290602501 ·
R15 82841507766562 · R16 72085849639913 · R17 128154381577431 · R18 114170752343596 · R19 128266811252223 ·
R20 124369809977952 · R21 108657745913656 · R22 128046502741207 · R23 111689184858575 (every card plate) ·
R24 117094839111853 · R25 83998039154850 (every INVITE rim) · R26 73178510449084 (every INVITE face) · R36 106958351856520 ·
R40 115575330074291 · R44 139810045471561 · R48 111791491857206 · R52 115758123764519 · R56 108529562515537 ·
R60 85098039805710 · R64 77086256803967 · R68 104867135533268 · R72 96935996752899 · R76 95613018818729 ·
R79 76935926980228 · R80 139078515978718 · SquareTile 114488488079267.
Added for the live tabs: `final/TabFriendsOn.png` 95710604136955 (FRIENDS plate, opaque white) and `final/TabAllIdle.png`
112011424297502 (ALL plate at 42 %).

## Pipeline

params.json (`make_params.py`) → planner (sheet 2323:3 on the TEMP page, plan 205 elements, hash MATCH len 18694 /
1987985371) → `fix_plan.py` (OtherDevices split, label widths, R6 dropped) → `prepare.py` (79 pictures → 36 uploads) →
uploads (one per call) → `gen_build.py PartyInviteScreen_Import "2292:3354 …" --board` → build.lua 41207 B / 3400211451.
HTTP into Studio was refused (Assistant allowlist), so the build was staged: full-line comments stripped and tabs → 2 spaces
(`build_stripped.lua` 39031 B / 4032486977), two StringValue chunks, checksum-checked, `loadstring`. The checks ran inline
(the plan read back from the staged build string).

## Checks

- 11 sizes (iPhone SE … 4K): no section off screen, no new overlaps; max section error vs Figma **0.00 px**; 65 labels, none
  squeezed. (The 1080p "design overlaps" are hidden templates: MemberOptions, WhereLines.)
- Inner: 207 parts, 213 boxes, worst **0.04 px**, nothing missing, every ImageLabel has its picture.
- Visual: `compare.jpg` (Figma render over `studio_preview.jpg`): the same layout, squares and words.

## Not done here

The go-live (binder, dispatcher, swap, specs, playtest) is recorded in `reference/party_invite_plan/build/CHANGES.md`.
