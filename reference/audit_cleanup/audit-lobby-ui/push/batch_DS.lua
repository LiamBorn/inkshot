local out = {}
table.insert(out, _G.ALU.push("ServerStorage.Tests.Lobby.PassScreen.spec", 1917801364, 21397, {
	{ "\t    Drafts.PassScreen_V2. ScreenGui settings and gui attributes, the parts (BackBtn, Version, Backdrop, Heading,", "\t    Drafts.PassScreen_QuestsPass. ScreenGui settings, gui attributes, parts (BackBtn, Version, Backdrop, Heading," },
	{ "\t-- Drafts.PassScreen_QuestsPass (the swap's rollback); Drafts.PassScreen_V2 stays the last resort\n\tlocal drafts = ui:FindFirstChild(\"Drafts\")\n\tlocal draft = if drafts ~= nil then (drafts:FindFirstChild(\"PassScreen_QuestsPass\") or drafts:FindFirstChild(\"PassScreen_V2\")) else nil", "\t-- Drafts.PassScreen_QuestsPass (the swap's rollback). (2026-11-13, audit dead specs) the old last resort,\n\t-- Drafts.PassScreen_V2, went live in the 10-19 swap and nothing parks it under that name again: dropped\n\tlocal drafts = ui:FindFirstChild(\"Drafts\")\n\tlocal draft = if drafts ~= nil then drafts:FindFirstChild(\"PassScreen_QuestsPass\") else nil" },
	{ "t.skip(\"Lobby/PassScreen (no QuestsPass screen: neither Drafts.PassScreen_QuestsPass nor Drafts.PassScreen_V2)\", function() end)", "t.skip(\"Lobby/PassScreen (no QuestsPass screen, live or Drafts.PassScreen_QuestsPass)\", function() end)" }
}, 3339851049, 21444))
table.insert(out, _G.ALU.push("ServerStorage.Tests.Lobby.GamemodesScreen.spec", 2484470508, 28603, {
	{ "\t\"InkShotGamemodes\", else Drafts.GamemodesScreen_V2) parked in ServerStorage, with a fake environment (fake", "\t\"InkShotGamemodes\") parked in ServerStorage, with a fake environment (fake" },
	{ "\tlocal drafts = ui:FindFirstChild(\"Drafts\")\n\tlocal draft = if drafts ~= nil then drafts:FindFirstChild(\"GamemodesScreen_V2\") else nil\n\treturn if draft ~= nil and draft:IsA(\"ScreenGui\") then draft else nil\nend", "\t-- (2026-11-13, audit dead specs) no draft fallback: Drafts.GamemodesScreen_V2 went live in the 10-19 swap and no\n\t-- script parks the screen under that name again (Drafts.GamemodesScreen_PreMatchmaking is the older design)\n\treturn nil\nend" }
}, 1600430867, 28603))
table.insert(out, _G.ALU.push("ServerStorage.Tests.Lobby.GamemodesMinimal.spec", 394589777, 33632, {
	{ "\tlive StarterGui.UI.GamemodesScreen, else Drafts.GamemodesScreen_V2) holding a `Minimal` frame (the live one, else", "\tlive StarterGui.UI.GamemodesScreen) holding a `Minimal` frame (the live one, else" },
	{ "\tlocal drafts = ui:FindFirstChild(\"Drafts\")\n\tlocal draft = if drafts ~= nil then drafts:FindFirstChild(\"GamemodesScreen_V2\") else nil\n\treturn if draft ~= nil and draft:IsA(\"ScreenGui\") then draft else nil\nend", "\t-- (2026-11-13, audit dead specs) no draft fallback: Drafts.GamemodesScreen_V2 went live in the 10-19 swap and no\n\t-- script parks the screen under that name again\n\treturn nil\nend" }
}, 1239695572, 33572))
return table.concat(out, "\n")
