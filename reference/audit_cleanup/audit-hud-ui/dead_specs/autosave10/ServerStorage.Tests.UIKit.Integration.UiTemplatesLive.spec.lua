--!strict
--[[
	UIKit/Integration/UiTemplatesLive (Chat 30) — on the LIVE server (playtest, Server datamodel):
		game.ServerScriptService.Server.DevBridge:Invoke("RunTests", { Filter = "UIKit/Integration" })
	* UiTemplateService moved StarterGui.UI to ReplicatedStorage.UITemplates at boot: the 21 screens, no
	  runnable script left (JudgingScreen.BigText, a ModuleScript, kept for the legacy judge widget);
	* nothing of it is in the Studio player's PlayerGui (the server's view, where the engine's StarterGui
	  copies would appear), also after a respawn (RespawnService:SpawnNow -> LoadCharacterWithHumanoid-
	  Description, which re-copies StarterGui);
	* (Chat 39) RequestStubService, the temporary refuser of unhandled wave H requests, is gone: every
	  owner registers its own handler (QA/Integration/RemoteFuzz exercises them).
	The client half (one script-free clone per screen, kept across respawns) is UiScreens' DevBridge "Smoke"
	(Client datamodel; handoffs/30-foundation.md).
	Owner: Chat 30.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")

local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local QaKit = require(script.Parent.Parent.Parent.QA.Support.QaKit)
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)

local SCREEN_NAMES: { [string]: boolean } = {}
for _, name in Keys.UiScreens :: { [string]: string } do
	SCREEN_NAMES[name] = true
end

local function copiesIn(playerGui: Instance?): { string }
	local found: { string } = {}
	if playerGui == nil then
		return found
	end
	for _, child in playerGui:GetChildren() do
		if child.Name == Keys.Instances.StarterUi or SCREEN_NAMES[child.Name] then
			table.insert(found, child.Name)
		end
	end
	table.sort(found)
	return found
end

return function(t: TestKit.Context)
	if not QaKit.live() then
		t.skip("UI templates live (needs a running playtest server)", function() end)
		return
	end
	local services = QaKit.services({ "UiTemplateService", "CharacterService", "RespawnService" })

	t.it("moved StarterGui.UI to ReplicatedStorage.UITemplates at boot", function()
		t.expect(StarterGui:FindFirstChild(Keys.Instances.StarterUi)).toBeNil()
		local folder = ReplicatedStorage:FindFirstChild(Keys.Instances.UiTemplates)
		t.expect(folder).never.toBeNil()
		local report = services.UiTemplateService:GetReport()
		t.expect(report).never.toBeNil()
		t.expect(report.Moved).toBe(true)
		-- (integrator 2026-10-05) every screen the game binds was moved; extra designer screens (work in progress in
		-- StarterGui.UI, e.g. TeamDeathmatchHUDScreen) are moved too and allowed
		-- (match end build, 2026-10-09) + the round-end show's three; (2026-10-10) + the Tab leaderboard, SETTINGS
		-- (2026-10-13, reference/equip_frame) + EquipScreen
		t.expect(report.Screens >= 21).toBe(true) -- (2026-10-11) + QuestCompletedScreen
		local found: { [string]: boolean } = {}
		for _, child in (folder :: Instance):GetChildren() do
			if child:IsA("ScreenGui") then
				found[child.Name] = true
			end
		end
		for name in SCREEN_NAMES do
			t.expect(found[name]).toBe(true)
		end
	end)

	t.it("left no runnable script in the templates (JudgingScreen.BigText module kept)", function()
		local folder = ReplicatedStorage:FindFirstChild(Keys.Instances.UiTemplates) :: Instance
		local runnable: { string } = {}
		for _, item in folder:GetDescendants() do
			if item:IsA("BaseScript") then
				table.insert(runnable, item:GetFullName())
			end
		end
		t.expect(runnable).toEqual({})
		local judging = folder:FindFirstChild(Keys.UiScreens.JudgingScreen) :: Instance
		local module = judging:FindFirstChild("BigText")
		t.expect(module ~= nil and module:IsA("ModuleScript")).toBe(true)
	end)

	-- (2026-11-06, live audit #4: reference/live_audit_2026-11-06/fixes/ui_join) the parked copies stay on the server
	t.it("(2026-11-06) parks StarterGui.UI.Drafts in ServerStorage.UITemplateDrafts, not in the replicated folder", function()
		local folder = ReplicatedStorage:FindFirstChild(Keys.Instances.UiTemplates) :: Instance
		t.expect(folder:FindFirstChild("Drafts")).toBeNil()
		local report = services.UiTemplateService:GetReport()
		t.expect(type(report.DraftsMoved)).toBe("number")
		local parked = game:GetService("ServerStorage"):FindFirstChild("UITemplateDrafts")
		if report.DraftsMoved > 0 then
			t.expect(parked).never.toBeNil()
			t.expect(report.Drafts).toBe(parked)
			t.expect(#(parked :: Instance):GetChildren() > 0).toBe(true)
		end
	end)

	local player = Players:GetPlayers()[1]
	if player == nil then
		t.skip("PlayerGui and request checks (needs a player in the playtest)", function() end)
		return
	end

	t.it("keeps the screens out of the player's PlayerGui, also after a respawn", function()
		local playerGui = player:FindFirstChildOfClass("PlayerGui")
		t.expect(copiesIn(playerGui)).toEqual({})
		local combatant = services.CharacterService:GetCombatantByPlayer(player)
		t.expect(combatant).never.toBeNil()
		local before = player.Character
		services.RespawnService:SpawnNow(combatant.Id)
		local respawned = QaKit.waitFor(function(): boolean
			return player.Character ~= nil and player.Character ~= before
		end, 20)
		t.expect(respawned).toBe(true)
		task.wait(1) -- the engine copies StarterGui right after the character loads
		t.expect(copiesIn(player:FindFirstChildOfClass("PlayerGui"))).toEqual({})
	end)

	t.it("boots without RequestStubService: every wave H request has its owner's handler (Chat 39)", function()
		-- the owners register their own handlers (RemoteFuzz exercises them); the temporary refuser is gone
		local folder = game:GetService("ServerScriptService").Server.Services
		t.expect(folder:FindFirstChild("RequestStubService")).toBeNil()
		for _, owner in { "RotationService", "WeaponService", "InventoryService" } do
			t.expect(folder:FindFirstChild(owner)).never.toBeNil()
		end
	end)
end
