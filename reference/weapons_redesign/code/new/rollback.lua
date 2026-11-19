--[[
	rollback.lua (Weapons screen build, 2026-10-13): puts the Group 357 loadout cards + Group 362 loadout editor back.
	Run in an Edit-mode execute_luau with the bridge up (cd reference/weapons_redesign/code && python3 server.py):
	  local run = loadstring(game:GetService("HttpService"):GetAsync("http://127.0.0.1:8871/rollback.lua", true))()
	  return run(true)   -- dry run: checks every guard, changes nothing
	  return run(false)  -- the rollback
	(rollback.lua is served from code/new: `cp rollback.lua code/new/` first.)

	1. Sources: every client script / spec this build changed goes back to its pulled original (code/before), each
	   only when its live checksum still equals this build's (code/new/rollback_manifest.json, made by
	   tools/rollback_manifest.py). A script another session changed since is refused (listed): merge it by hand.
	2. Templates: StarterGui.UI.WeaponsScreen -> Drafts.WeaponsScreen; Drafts.LoadoutScreen_Group357 -> UI.LoadoutScreen;
	   Drafts.LoadoutEditScreen_Group362 -> UI.LoadoutEditScreen; the lobby hotbar title back to its PrevText.
	3. The build's own specs (Lobby/WeaponsModel, Lobby/WeaponsScreen) move to ServerStorage.ParkedSpecs_Weapons.
	Left alone (harmless after the rollback): the WeaponsModel / WeaponsScreen modules, PassiveConfig, and the server
	(profile v9 Passives / Seen, RequestSetPassives / RequestMarkSeen). Don't roll the server back once a v9 profile was
	saved in a live server: v8 code can't load a v9 profile (build/S/CHANGES.md has its own before copies).
]]
local HttpService = game:GetService("HttpService")
local ChangeHistoryService = game:GetService("ChangeHistoryService")

local BASE = "http://127.0.0.1:8871/"

return function(dryRun: boolean): string
	local log = {}
	local UI = game.StarterGui.UI
	local drafts = UI.Drafts
	local live = UI:FindFirstChild("WeaponsScreen")
	local cards = drafts:FindFirstChild("LoadoutScreen_Group357")
	local editor = drafts:FindFirstChild("LoadoutEditScreen_Group362")
	local problems = {}
	if live == nil then
		table.insert(problems, "StarterGui.UI.WeaponsScreen is missing")
	end
	if cards == nil then
		table.insert(problems, "Drafts.LoadoutScreen_Group357 is missing")
	end
	if editor == nil then
		table.insert(problems, "Drafts.LoadoutEditScreen_Group362 is missing")
	end
	for _, name in { "LoadoutScreen", "LoadoutEditScreen" } do
		if UI:FindFirstChild(name) ~= nil then
			table.insert(problems, "UI." .. name .. " already exists")
		end
	end
	if drafts:FindFirstChild("WeaponsScreen") ~= nil then
		table.insert(problems, "Drafts.WeaponsScreen already exists (rename it first)")
	end
	if #problems > 0 then
		return "REFUSED (templates):\n" .. table.concat(problems, "\n")
	end

	-- 1. sources (push.lua: all-or-nothing on its checksum guards)
	local push = loadstring(HttpService:GetAsync(BASE .. "push.lua", true))()
	local pushed = push(BASE .. "rollback_manifest.json", dryRun)
	table.insert(log, pushed)
	if string.find(pushed, "NOT PUSHED", 1, true) then
		return table.concat(log, "\n") .. "\nstopped: fix the refused scripts first"
	end
	if dryRun then
		table.insert(log, "templates: would move WeaponsScreen -> Drafts, Group 357 / 362 -> live, hotbar title back")
		return table.concat(log, "\n")
	end

	-- 2. + 3. templates, hotbar title, parked specs: one ChangeHistory step
	local recording = ChangeHistoryService:TryBeginRecording("Weapons screen rollback")
	local ok, err = pcall(function()
		(live :: Instance).Parent = drafts;
		(cards :: Instance).Name = "LoadoutScreen";
		(cards :: Instance).Parent = UI;
		(editor :: Instance).Name = "LoadoutEditScreen";
		(editor :: Instance).Parent = UI
		local title = UI.LobbyScreen.Screen.Hotbar.Categories.LoadoutBtn.Title
		for _, label in title:GetChildren() do
			local previous = label:GetAttribute("PrevText")
			if label:IsA("TextLabel") and type(previous) == "string" then
				label.Text = previous
			end
		end
		local hud = UI.LobbyScreen
		hud:SetAttribute("BadgeAlertLoadout", nil)
		local parked = game.ServerStorage:FindFirstChild("ParkedSpecs_Weapons") or Instance.new("Folder")
		parked.Name = "ParkedSpecs_Weapons"
		parked.Parent = game.ServerStorage
		for _, name in { "WeaponsModel.spec", "WeaponsScreen.spec" } do
			local spec = game.ServerStorage.Tests.Lobby:FindFirstChild(name)
			if spec ~= nil then
				spec.Parent = parked
			end
		end
	end)
	if recording then
		ChangeHistoryService:FinishRecording(
			recording,
			if ok then Enum.FinishRecordingOperation.Commit else Enum.FinishRecordingOperation.Cancel
		)
	end
	if not ok then
		error(err)
	end
	table.insert(log, "templates: Group 357 / 362 live again, WeaponsScreen in Drafts, hotbar title back, specs parked")
	return table.concat(log, "\n")
end
