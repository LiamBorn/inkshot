# Lobby UI scale pass — findings (2026-11-20)

Measured in Edit with the REAL binders at 13 sizes: iPhone SE 667x375, iPhone 15 852x393 (notch 59 / 59, home bar 21:
DeviceSafeInsets screens get 734x372), Android 844x390, iPad 1024x768, iPad Air 1180x820, console 720p, Steam Deck
1280x800, PC 1080p, console 1080p, 2560x1080, 3440x1440, console 4K, PC 4K. How: `tools/README.md`.

Checks per size: OFF = a drawn part past the screen / safe area (see-through text judged by its words); TEXT = words
overflow their box; CUT = truncated; SMALL = text under the floor (hard floor 9 pt on phones / tablets = must fix; 9-10 pt
noted; PC 11 px and console 15 px at 1080p, scaled with the screen); OVER = two sections of a screen overlap; BAR = a
button or text under Roblox's own top-bar buttons (GuiService.TopbarInset, 208 x 58 px after the left inset).
Centring = the board / window / bar's centre against the screen's (dx, dy px).

Status: **F** = fixed (after-measure clean), **D** = by design / matches Figma (kept), **N** = noted, not changed (why).

## 1. Lobby HUD (LobbyScreen: Quests, green PLAY, bottom bar, top bar, status line)
| # | Size | Before | Status |
|---|---|---|---|
| L1 | all 3 phones | quest rows 7.7-9.9 pt (tag, name, count) | **F** QuestsPhoneSize 1.45 -> 1.75 (the panel grows to the room between the top clearance and the coins; it shrinks itself when that's less): now 9.0-9.7 pt (QuestsPhoneSizeBefore kept) |
| L3 | every size | bottom bar + PLAY 1 px right of centre at 1080p (2-3 px at 4K): Figma rounding (X 0.500521 / 0.500391) | **F** both X = 0.5 (PositionXBefore kept): dx 0.0 at all 13 sizes |
| L2 | iPhone 15 | GAMEMODES tab label 9.0 pt | **N** at the 9 pt floor; the user's bar art sets it |
| - | phones | players list off the right edge | **D** the tucked start (D8); opened, it is fully on screen on every phone (see 8) |
| - | all | no section overlaps, nothing under the top-bar box, TV inside its 90 % title-safe | OK |

## 2. Settings (SettingsScreen, Design Tabs)
| # | Size | Before | Status |
|---|---|---|---|
| S1 | all 3 phones | GENERAL / VISUALS tabs under Roblox's top-bar buttons (window hung 6 pt from the top) — the buttons took those taps | **F** the phone window starts 4 px under Roblox's band (GuiService.TopbarInset; tabs y 61) |
| S2 | all 3 phones | the X's rim cut 2-5 px by the top edge | **F** the top also clears the X (it stands taller than the tab row) |
| S4 | all 3 phones | content off-centre: 20 px left / 117 px right on the SE (window centred on its 1149 px width, touch shows only 0-993) and drawn ~12 % smaller than it fits (PhoneContentW counted the KEYBINDS tab touch hides) | **F** centred on what a phone shows (SE 16 / 17 px, iPhone 15 18 / 19 px); PhoneContentW 1123.4 -> 993: SE scale 0.564 -> 0.638 |
| S5 | 2560x1080, 3440x1440 | the server-status line sat in the 16:9 board's corner (~20 % in from the screen edge) while the lobby's own sits in the screen corner | **F** wider than 16:9 it keeps the screen's top-right corner |
| S3 | Android | the description BOX ran 15 px past the bottom | **D** its words end well above (words-only check clean) |
| - | PC / tablet / console / ultrawide / 4K | window centred dx 0 dy 0 | OK |

## 3. Loadout (WeaponsScreen, Design Loadout)
| # | Size | Before | Status |
|---|---|---|---|
| W1 | every size | the selected slot's outline touches tab 1's number shadow | **D** the same at 1080p (Figma) |
| W2 | console 720p / 1080p / 4K | weapon description 9 / 14 / 28 px (TV floor 15 px at 1080p) | **F** (the user: "Make the console description bigger too") PLAN §6's console "+2 px": on a TV the description's box grows 1.06 x 1.15 from its top-left -> 11 / 16 / 33 px, still inside the title card; PC unchanged; a device switch restores it |
| - | all 13 | board centred, nothing off-screen, phones clean | OK |

## 4. Inventory (InventoryScreen, Look Tabs)
| # | Size | Before | Status |
|---|---|---|---|
| I1 | phones, iPads, console 720p | long card names lost their last word or squeezed to 7.3-9.6 pt ("NEON ARCADE CRATE" -> "NEON ARCADE" cut / 8 pt) | **F** a name that can't fit its one line, or only fits under 11 px, drops its trailing CRATE (the card shows the crate; the info panel keeps the full name); re-checked after every build and layout |
| I2 | iPhone SE / iPhone 15 | the CONTENTS pill label 8.3 / 9.1 pt | **F** (the user: "Make the CONTENTS label bigger on phones too") on a phone its words grow 22 -> 27 board px: 10.2 pt SE, 11.2 iPhone 15, 12.9 Android; the pill keeps its size and the word still fits; tablets / PC / console unchanged |
| I3 | console 1080p / 4K | card names 13.8 px (TV 0.92) | **N** just under the TV floor; same 0.92 rule as every console screen |
| - | all 13 | board centred, nothing off-screen | OK |

## 5. Shop (WeaponShopScreen, Version ShopNew + Pack View)
| # | Size | Before | Status |
|---|---|---|---|
| H1 | all 3 phones | the phone title (DAILY DEALS) under Roblox's top-bar buttons | **F** it starts 4 px under their band (kept above the first card) |
| - | iPhone SE / 15 | title BOX past the right edge and over the back button | **D** a 900-px left-aligned box; its words are clear (words-only check clean) |
| - | phones | the one card row runs past the right edge | **D** the sideways scroll row (D15) |
| - | iPads | Crates & Boosts card below the bottom | **D** the page scrolls down |
| H2 | iPad 4:3 | prices 9.1 pt, Version 9.6 pt | **N** above the 9 pt floor |
| - | console | B / X pad glyphs on the back buttons | **D** glyph badges |
| - | all 13 (page + Pack View) | board centred, nothing else off-screen | OK |

## 6. Select A Mode (GamemodesScreen, Version SelectAMode)
| # | Size | Before | Status |
|---|---|---|---|
| G1 | PC / console | cards block 3 px right of and 67 px above centre at 1080p | **D** Figma's place (Content at 963, 473); the party column takes the bottom left |
| G2 | ultrawide | party column at the 16:9 board's spot, not the screen corner | **D** the spec asserts it (11-17 build) |
| - | all 13 | nothing off-screen, no overlaps (party of 3), no small text | OK |

## 7. TASKS (PassScreen, Version Tasks)
| # | Size | Before | Status |
|---|---|---|---|
| T1 | iPhone 15 (notch) | list 18 px, banner 28 px, X 40-44 px into the unsafe strips; list bottom 18 px into the home bar (the only lobby screen with ScreenInsets None; TasksLayout read no safe area) | **F** the bound copy lays out in the safe area like every other lobby screen (module attribute SafeInsets = true; template unchanged) |
| T2 | all 3 phones | the TASKS banner title under Roblox's top-bar buttons | **F** the phone list starts 4 px under their band (it still ends 10 px above the bottom; it scrolls) |
| T3 | phone / tablet / console | count + reward numbers 1-3 px taller than their transparent boxes (the device text bumps) | **N** centred, nothing clips or covers them |
| T4 | iPhone SE | two-line weekly name + Refresh 9.5 pt | **N** above the 9 pt floor |
| - | all 13 | board centred dx 0 dy 0 | OK |

## 8. Leaderboard (the lobby's players panel, HudCorner)
| # | Size | Before | Status |
|---|---|---|---|
| - | all 13 | opened on phones (they start tucked), every row on screen, no overlap with the top bar / status line / quests / PLAY, names >= 10 pt | OK — nothing to fix |
| - | every size | your (white) row sticks out past the others' right edge | **D** Figma |
