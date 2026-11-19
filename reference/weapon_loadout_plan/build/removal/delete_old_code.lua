-- delete_old_code.lua — 2026-11-18, the user: "Yes, remove it" (the old Weapons screen's code and specs; record
-- build/CHANGES.md). Run AFTER removal/push.lua (the dispatcher no longer requires V1, the layout no longer looks for
-- WeaponsFinalLayout). Removes the old binders (V1 temp frame, V2 InkShot Loadout, Min, FinalWeapons), WeaponsFinalLayout
-- and WeaponsMotion (only the FinalWeapons binder used it), and their specs. Kept (the live screen uses them):
-- WeaponsFinalModel, WeaponsMinModel, WeaponsModel, LoadoutModel, LoadoutStage, WeaponPreview.
-- Every check first, nothing changes unless all pass: the push is in; every target exists once; no other script names a
-- module that goes (`.Name` or "Name"). One ChangeHistory recording (Ctrl+Z in Studio restores it all).
local function sum(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return h end
local LC = game:GetService("StarterPlayer").StarterPlayerScripts.Client.Controllers.LobbyController
local Lobby = game:GetService("ServerStorage").Tests.Lobby
local TARGETS = {
	{ LC.Screens, "WeaponsScreenV1" },
	{ LC.Screens, "WeaponsScreenV2" },
	{ LC.Screens, "WeaponsScreenFinal" },
	{ LC.Screens, "WeaponsScreenMin" },
	{ LC, "WeaponsFinalLayout" },
	{ LC, "WeaponsMotion" },
	{ Lobby, "WeaponsScreen.spec" },
	{ Lobby, "WeaponsScreenV2.spec" },
	{ Lobby, "WeaponsScreenFinal.spec" },
	{ Lobby, "WeaponsScreenMin.spec" },
	{ Lobby, "WeaponsFinalLayout.spec" },
}
-- the push must be in first
local function is(inst, bytes, want)
	return inst ~= nil and #inst.Source == bytes and sum(inst.Source) == want
end
if not is(LC.Screens:FindFirstChild("WeaponsScreen"), 3504, 2489386893) then
	return "NOTHING CHANGED: Screens.WeaponsScreen is not the Loadout-only dispatcher yet (run removal/push.lua first)"
end
if not is(LC:FindFirstChild("WeaponLoadoutLayout"), 14546, 1367877586) then
	return "NOTHING CHANGED: WeaponLoadoutLayout is not the ported version yet (run removal/push.lua first)"
end
local gone, goneSet, names = {}, {}, {}
for _, t in TARGETS do
	local found = {}
	for _, c in t[1]:GetChildren() do
		if c.Name == t[2] then table.insert(found, c) end
	end
	if #found ~= 1 or not found[1]:IsA("LuaSourceContainer") then
		return "NOTHING CHANGED: " .. t[1]:GetFullName() .. "." .. t[2] .. " found " .. #found .. " times (or not a script)"
	end
	table.insert(gone, found[1])
	goneSet[found[1]] = true
	for _, d in found[1]:GetDescendants() do
		goneSet[d] = true
	end
end
for inst in goneSet do
	if inst:IsA("LuaSourceContainer") and not string.find(inst.Name, "%.spec$") then
		table.insert(names, inst.Name)
	end
end
-- nobody else may name a module that goes (in code: comments don't count)
local function code(src: string): string
	src = string.gsub(src, "%-%-%[(=*)%[.-%]%1%]", "")
	return (string.gsub(src, "%-%-[^\n]*", ""))
end
local refs = {}
for _, d in game:GetDescendants() do
	local okS, isS = pcall(function() return d:IsA("LuaSourceContainer") end)
	if okS and isS and not goneSet[d] then
		local okSrc, src = pcall(function() return d.Source end)
		if okSrc and type(src) == "string" then
			src = code(src)
			for _, n in names do
				if string.find(src, "%." .. n .. "%f[^%w_]") or string.find(src, '"' .. n .. '"', 1, true) then
					table.insert(refs, d:GetFullName() .. " names " .. n)
				end
			end
		end
	end
end
if #refs > 0 then
	return "NOTHING CHANGED: still named elsewhere:\n" .. table.concat(refs, "\n")
end
local report = {}
for _, inst in gone do
	table.insert(report, string.format("%s (%s, %d bytes / %d, %d descendants)", inst:GetFullName(), inst.ClassName, #inst.Source, sum(inst.Source), #inst:GetDescendants()))
end
local CHS = game:GetService("ChangeHistoryService")
local rec = CHS:TryBeginRecording("WEAPONS: remove the old Weapons screen's code and specs")
local ok, err = pcall(function()
	for _, inst in gone do
		inst.Parent = nil
	end
end)
if rec then
	CHS:FinishRecording(rec, if ok then Enum.FinishRecordingOperation.Commit else Enum.FinishRecordingOperation.Cancel)
end
if not ok then return "FAILED (recording cancelled): " .. tostring(err) end
local left = 0
for _, t in TARGETS do
	if t[1]:FindFirstChild(t[2]) ~= nil then left += 1 end
end
return "removed " .. #gone .. " (still there: " .. left .. "):\n" .. table.concat(report, "\n")
