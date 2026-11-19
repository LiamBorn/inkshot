# audit-hud-ui round 7: phone / touch layout (2026-11-14)

Layout previews, drawn from the code's own numbers (make_previews_r7.py) on an iPhone 15 in landscape (852 x 393 pt; safe
insets left 59 / right 59 / bottom 21, red = outside the safe area). Not pixel screenshots: Studio's capture tool returns
images only to the chat. Every switch is OFF in the game (today's look); ON is the right-hand picture.

| Picture | Finding | Switch (default) |
|---|---|---|
| r7_settings_PhoneTap.png | client_ui_hud #26: phone Settings buttons under 44 pt | `SettingsFinal.PhoneTap` (false) |
| r7_settings_PhoneEdge.png | client_ui_hud #46: a second 44 pt margin on phones | `SettingsFinal.PhoneEdge` (false) |
| r7_settings_both.png | both of the above | |
| r7_hud_TopBarClear.png | client_ui_hud #28: the HUD top row vs Roblox's top bar | `GameplayHUDNew.TopBarClear` (false) |
| r7_death_card_check.png | client_ui_hud #27: death screen buttons vs notch / home bar | none: checked, clear |
| r7_splat_screen_check.png | client_ui_meta #8 (kit): the splat screen's insets | none: checked, right as is |

To try one in Studio: set the switch to true in its ModuleScript (or from the command bar before Play), then Test > Device
(a phone) > Play. Decisions: DECISIONS_OVERNIGHT.md R7-1..R7-5. Records: ../CHANGES.md "## Round 7".
