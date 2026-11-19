import json
tv = [
 {"old_string": "local View = {}\nView.__index = View\n",
  "new_string": "local View = {}\nView.__index = View\n"
  "-- (2026-11-06, bug fix: Settings in a match; reference/bugfix_2026-11-06/settings_in_match) SETTINGS also shows while\n"
  "-- splatted (the MAP target's mode; the death screen leaves this corner clear), so touch reaches the settings panel\n"
  "-- alive or splatted. false = the Chat 39 rule (full controls only); MobileController's tap follows it.\n"
  "View.SettingsWhenSplatted = true\n"},
 {"old_string": "\t-- (Chat 39) SETTINGS: with the full controls only (splatted = the MAP target alone)\n\tlocal settingsPressed = state.Pressed.Settings == true\n\tset(self, self.SettingsButton, \"Visible\", not mapOnly)",
  "new_string": "\t-- (Chat 39) SETTINGS: with the full controls; (2026-11-06) and while splatted (View.SettingsWhenSplatted)\n\tlocal settingsPressed = state.Pressed.Settings == true\n\tset(self, self.SettingsButton, \"Visible\", not mapOnly or View.SettingsWhenSplatted == true)"},
]
mc = [
 {"old_string": "\t  * (Chat 39) SETTINGS (gear, below MAP; full controls only): opens the settings panel over the\n\t    round (UIController:OpenMenu(\"Settings\"), as K / gamepad Start do); the panel switches the input\n\t    context to Menu, which hides the touch controls until it closes.",
  "new_string": "\t  * (Chat 39) SETTINGS (gear, below MAP; full controls, and since 2026-11-06 while splatted too:\n\t    TouchView.SettingsWhenSplatted): opens the settings panel over the round (UIController:OpenMenu(\"Settings\"),\n\t    as K / gamepad Start do); the panel switches the input context to Menu, which hides the touch controls until\n\t    it closes (LobbyController on a lobby server, the Menus facade on a match server)."},
 {"old_string": "local function openSettings()\n\tif mode ~= \"Full\" then\n\t\treturn\n\tend\n\tpcall(UiFx.PlaySound, UiFx.Sounds.Click)",
  "new_string": "local function openSettings()\n\t-- (2026-11-06, bug fix: Settings in a match) also while splatted, where the button shows then\n\tif mode ~= \"Full\" and not (mode == \"MapOnly\" and TouchView.SettingsWhenSplatted == true) then\n\t\treturn\n\tend\n\tpcall(UiFx.PlaySound, UiFx.Sounds.Click)"},
]
for name, edits in (("TouchView", tv), ("MobileController", mc)):
    src = open(f"before/{name}.lua", encoding="utf-8").read()
    for ed in edits:
        n = src.count(ed["old_string"]); assert n == 1, (name, n, ed["old_string"][:60])
        src = src.replace(ed["old_string"], ed["new_string"], 1)
    open(f"after/{name}.lua", "w", encoding="utf-8").write(src)
    json.dump(edits, open(f"tools/{name.lower()}_edits.json", "w"), indent=1)
print("ok")
