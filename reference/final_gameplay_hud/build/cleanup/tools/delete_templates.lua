-- HUD cleanup (2026-10-28): removes the old match-HUD templates, imports and part backups from StarterGui.UI.Drafts
-- (PLAN.md §3 A-C), all in this one call: the MCP call's own ChangeHistoryService recording makes it one undo step
-- (TryBeginRecording returns nil inside it). Every target is checked against backup/templates/manifest.json first
-- (class + instance count); any mismatch aborts before anything is destroyed. The live template is checked unchanged.
local INCLUDE_COMBATTEXT = true -- PLAN.md §5 item 1: the lead said yes (2026-10-28)
local CHS = game:GetService("ChangeHistoryService")
local UI = game:GetService("StarterGui").UI
local Drafts = UI.Drafts
local TARGETS = {
	{ "GameplayHUDScreen_FinalV1", 1044 }, { "GameplayHUDScreen_TrythisCards", 1641 },
	{ "GameplayHUDScreen_TrythisPlates", 1549 }, { "GameplayHUDScreen_HUDNew", 1261 },
	{ "GameplayHUDScreen_GameplayNew", 965 }, { "GameplayHUDScreen_PreGameplayNew", 874 },
	{ "GameplayHUDScreen_PreRedesign", 800 }, { "GameplayHUDScreen_PrePolishing2", 675 },
	{ "GameplayHUDScreen_PreIcons", 662 }, { "GameplayHUDScreen_Group356_PrePolish", 536 },
	{ "GameplayHUDScreen_Group356_BigTop", 535 }, { "GameplayHUDScreen_Group353", 426 },
	{ "GameplayHUDScreen_Group307", 527 }, { "GameplayHUDScreen_PictureHpBar", 18 },
	{ "FinalGameplayHUDScreen_Import", 365 }, { "NewPolishedHUDScreen_Import", 33 },
	{ "GameplayHUDNewScreen_Import", 809 }, { "GameplayHUDTrythisScreen_Import", 565 },
	{ "GameplayHUDWeaponSlotsScreen_Import", 99 }, { "GameplayNewScreen_Import", 527 },
	{ "GameplayPolishing20Screen", 76 }, { "GameplayPolishingScreen", 90 }, { "GameplayPolishingScreen2", 115 },
	{ "HudRedesignBackups", 119 },
	{ "Backups.EnemyHealthbar_Video", 11 }, { "Backups.EnemyHealthbar_Figma", 12 }, { "Backups.WeaponPanel_Single", 12 },
}
if INCLUDE_COMBATTEXT then
	table.insert(TARGETS, { "CombatTextScreen_Group317", 26 })
	table.insert(TARGETS, { "CombatTextScreen_PreMotion", 80 })
end
local live = UI:FindFirstChild("GameplayHUDScreen")
local liveCount = if live then #live:GetDescendants() + 1 else -1
assert(live and live:GetAttribute("Version") == "FinalV2" and liveCount == 1075, "live template not as dumped: " .. tostring(liveCount))

local found, problems = {}, {}
for _, t in TARGETS do
	local node: Instance? = Drafts
	for _, name in string.split(t[1], ".") do
		node = if node then node:FindFirstChild(name) else nil
	end
	if node == nil then
		table.insert(problems, t[1] .. " missing")
	elseif #node:GetDescendants() + 1 ~= t[2] then
		table.insert(problems, string.format("%s has %d instances, backup has %d", t[1], #node:GetDescendants() + 1, t[2]))
	else
		table.insert(found, { t[1], node })
	end
end
if #problems > 0 then
	return "ABORTED, nothing destroyed: " .. table.concat(problems, "; ")
end
-- every script inside the targets: Source + full path + checksum to backup/scripts/predelete (right before the Destroy)
local Http = game:GetService("HttpService")
local function sum(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return h end
local saved = {}
for _, f in found do
	for _, d in f[2]:GetDescendants() do
		if d:IsA("LuaSourceContainer") then
			local src = (d :: any).Source
			local path = d:GetFullName()
			local reply = Http:PostAsync("http://127.0.0.1:8897/save?dir=backup/scripts/predelete&name=" .. Http:UrlEncode(path .. ".lua"), src, Enum.HttpContentType.TextPlain)
			assert(reply == "ok " .. #src, path .. ": " .. tostring(reply))
			table.insert(saved, { Path = path, Class = d.ClassName, Bytes = #src, Sum = sum(src) })
		end
	end
end
local manifest = Http:JSONEncode(saved)
assert(Http:PostAsync("http://127.0.0.1:8897/save?dir=backup/scripts/predelete&name=templates_manifest.json", manifest, Enum.HttpContentType.TextPlain) == "ok " .. #manifest)
local before = #Drafts:GetDescendants()
local removed = 0
for _, f in found do
	removed += #f[2]:GetDescendants() + 1
	f[2]:Destroy()
end
local after = #Drafts:GetDescendants()
local left = {}
for _, k in Drafts:GetChildren() do
	table.insert(left, k.Name)
end
table.sort(left)
assert(#live:GetDescendants() + 1 == 1075, "live template changed")
return string.format(
	"saved %d scripts; destroyed %d items (%d instances); Drafts %d -> %d descendants; recording in progress: %s; live template %d (unchanged)\nDrafts now: %s",
	#saved, #found, removed, before, after, tostring(CHS:IsRecordingInProgress()), #live:GetDescendants() + 1, table.concat(left, ", ")
)
