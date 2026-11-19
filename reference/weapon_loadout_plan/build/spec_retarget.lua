-- spec_retarget.lua — run once after swap.lua (2026-11-17; record build/CHANGES.md). UI.WeaponsScreen is the Weapon Loadout
-- frame now, so the older Weapons specs look for the FinalWeapons screen where swap.lua parked it
-- (Drafts.WeaponsScreen_FinalV3: Final, Minimal and the V2 Screen frame), so the rollback stays tested. Each patch needs its
-- old text exactly once; nothing changes unless all five apply. Results (bytes / checksum before -> after) in CHANGES.md.
local function sum(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return h end
local function count(s, sub)
	local n, i = 0, 1
	while true do
		local a, b = string.find(s, sub, i, true)
		if a == nil then return n end
		n += 1
		i = b + 1
	end
end
local Lobby = game.ServerStorage.Tests.Lobby
local NOTE = "\t-- (2026-11-17, Weapon Loadout build; reference/weapon_loadout_plan/build/CHANGES.md) the FinalWeapons screen is parked as\n\t-- Drafts.WeaponsScreen_FinalV3 (the rollback) since UI.WeaponsScreen became the Weapon Loadout frame\n"
local finalOld = "\tlocal drafts = ui and ui:FindFirstChild(\"Drafts\")\n\tlocal import = drafts and drafts:FindFirstChild(\"WeaponsScreen_Import\")\n\treturn import and import:FindFirstChild(\"Final\")\n"
local finalNew = "\tlocal drafts = ui and ui:FindFirstChild(\"Drafts\")\n" .. NOTE .. "\tlocal parked = drafts and drafts:FindFirstChild(\"WeaponsScreen_FinalV3\")\n\tif parked and parked:FindFirstChild(\"Final\") then\n\t\treturn parked:FindFirstChild(\"Final\")\n\tend\n\tlocal import = drafts and drafts:FindFirstChild(\"WeaponsScreen_Import\")\n\treturn import and import:FindFirstChild(\"Final\")\n"
local patches = {
	{ Name = "WeaponsScreen.spec",
	  Old = "\tif found ~= nil and found:IsA(\"ScreenGui\") and found:GetAttribute(\"Version\") ~= \"LoadoutV2\" then\n",
	  New = "\t-- (2026-11-17, Weapon Loadout build) nor the Weapon Loadout frame (Design \"Loadout\") that is live since\n\tif found ~= nil and found:IsA(\"ScreenGui\") and found:GetAttribute(\"Version\") ~= \"LoadoutV2\" and found:GetAttribute(\"Design\") ~= \"Loadout\" then\n" },
	{ Name = "WeaponsScreenV2.spec",
	  Old = "\tlocal drafts = ui:FindFirstChild(\"Drafts\")\n\tlocal draft = if drafts ~= nil then drafts:FindFirstChild(\"WeaponsScreen_V2\") else nil\n",
	  New = "\tlocal drafts = ui:FindFirstChild(\"Drafts\")\n" .. NOTE .. "\tlocal parked = if drafts ~= nil then drafts:FindFirstChild(\"WeaponsScreen_FinalV3\") else nil\n\tif parked ~= nil and parked:IsA(\"ScreenGui\") and parked:GetAttribute(\"Version\") == \"LoadoutV2\" then\n\t\treturn parked\n\tend\n\tlocal draft = if drafts ~= nil then drafts:FindFirstChild(\"WeaponsScreen_V2\") else nil\n" },
	{ Name = "WeaponsScreenFinal.spec", Old = finalOld, New = finalNew },
	{ Name = "WeaponsFinalLayout.spec", Old = finalOld, New = finalNew },
	{ Name = "WeaponsScreenMin.spec",
	  Old = "\tlocal drafts = ui and ui:FindFirstChild(\"Drafts\")\n\tlocal lm = drafts and drafts:FindFirstChild(\"LobbyMinimal\")\n",
	  New = "\tlocal drafts = ui and ui:FindFirstChild(\"Drafts\")\n" .. NOTE .. "\tlocal parked = drafts and drafts:FindFirstChild(\"WeaponsScreen_FinalV3\")\n\tif parked and parked:FindFirstChild(\"Minimal\") then\n\t\treturn parked:FindFirstChild(\"Minimal\")\n\tend\n\tlocal lm = drafts and drafts:FindFirstChild(\"LobbyMinimal\")\n" },
}
local plans, report = {}, {}
for _, p in patches do
	local target = Lobby:FindFirstChild(p.Name)
	if target == nil then return "NOTHING CHANGED: no Tests.Lobby." .. p.Name end
	local src = target.Source
	local n = count(src, p.Old)
	if n ~= 1 then return "NOTHING CHANGED: " .. p.Name .. " has the old text " .. n .. " times (" .. #src .. " / " .. sum(src) .. ")" end
	local a, b = string.find(src, p.Old, 1, true)
	local patched = string.sub(src, 1, a - 1) .. p.New .. string.sub(src, b + 1)
	if loadstring(patched) == nil then return "NOTHING CHANGED: " .. p.Name .. " would not compile" end
	table.insert(plans, { target, patched, #src, sum(src) })
end
local SES = game:GetService("ScriptEditorService")
local CHS = game:GetService("ChangeHistoryService")
local rec = CHS:TryBeginRecording("WEAPONS Loadout: older Weapons specs -> parked templates")
for _, x in plans do
	local target, patched = x[1], x[2]
	local ok = pcall(function() SES:UpdateSourceAsync(target, function() return patched end) end)
	if not ok or target.Source ~= patched then target.Source = patched end
	local back = target.Source
	table.insert(report, string.format("%s: %d / %d -> %d / %d %s", target.Name, x[3], x[4], #back, sum(back), if back == patched then "ok" else "MISMATCH"))
end
if rec then CHS:FinishRecording(rec, Enum.FinishRecordingOperation.Commit) end
return table.concat(report, "\n")
