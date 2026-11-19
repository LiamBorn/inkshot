# Round 7: phone / touch switches (audit-lobby-ui, 2026-11-14)

Every change here ships **OFF** (the look stays your design). Each switch is an attribute on a script in Studio:
select the ModuleScript and add a boolean attribute with the name below, set to `true`, to turn it on (delete it to turn
it off again). Nothing else changes while an attribute is unset.

| picture | finding | switch (attribute = true) | what it does |
|---|---|---|---|
| `r7_toast_SafeTouch.png` | client_ui_lobby #42 | `PartyController.PartyToast` **SafeTouch** | ACCEPT / DECLINE on the party-invite toast get invisible 44 pt touch areas (touch screens only); the toast was already clear of the notch |
| `r7_stick_SafeInsets.png` | client_ui_lobby #42 | `LobbyController.LobbyWalk.WalkTouch` **SafeInsets** | the lobby's touch-stick base is drawn under the thumb on a phone whose safe area starts away from the corner (JUMP was already clear of the notch); needs a notched phone to confirm |
| `r7_emote_TouchTargets.png` | client_ui_meta #24 | `EmoteController.EmoteWheel` **TouchTargets** | each emote option gets an invisible 44 pt touch area on touch screens; nothing drawn changes |
| `r7_missions_SafeInsets.png` | client_ui_meta #8 | `PassController.Missions` **SafeInsets** | the Missions screen (PassScreen) sits inside the safe area like the other lobby screens; its dark panel no longer reaches under the notch |
| `r7_equip_TouchBack.png` | client_ui_meta #36 | `EquipController` **TouchBack** | under the lobby's Join loadout frame (not live today: PLAY opens the Gamemode Selector), a tap on the dimmed world is BACK |
| `r7_equip_PhoneTouchOnly.png` | client_ui_meta #36 | `EquipController.EquipViewV5` **PhoneTouchOnly** | the loadout's phone layout only on touch screens, so a short PC window keeps the PC layout |

**About the pictures.** They are layout previews, not pixel screenshots: Studio's capture tool hands images only to
the chat, and screen capture is not allowed on this Mac, so each picture is drawn from the code's own layout numbers
(the same maths the game uses) on an iPhone 15 in landscape (852 x 393 pt; red = outside the safe area: the notch /
Dynamic Island sides and the home bar). Each picture shows the switch OFF (today) on the left and ON on the right, and
its caption gives the numbers. A real notched phone is the only true check of the notch bands (Studio does not
emulate them here).

Checked with no change needed (no picture): the crate overlay (not used in the live lobby, and notch-safe anyway) and the
Inventory's top-bar box (not drawn by the live Inventory). Measured in Studio: a ScreenGui with IgnoreGuiInset = true is
already DeviceSafeInsets, so the toast, the stick and the emote wheel were never under the notch (see CHANGES.md "Round 7").
