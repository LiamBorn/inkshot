--!strict
-- Equip/EquipPrematch (2026-10-20, lobby matchmaking: reference/matchmaking/build/CONTRACT.md, code_map/BACKEND.md E6,
-- D12; build/tp/CHANGES.md): the opening pick on a match server, EquipController:OpenPrematch. Its rules, pure: it opens
-- only before the match starts (MatchPhase Waiting / Lobby / Loading) with the switch on and a profile loaded; it locks
-- PrematchLead s before Loading ends (Intro spawns everyone; mm-srv stretches Loading so Intro lands ≈ SentAt + 16-18 s),
-- when the phase moves on, or after PrematchMax s; never on the Deployed attribute (the Studio trip sets it early). Its look: the LoadoutSelect view (EquipView on a script-free copy of the live template, as in
-- Equip/EquipViewV3) opened in the prematch look has no SPAWN, Back or hint, and its picks still reach the controller.
-- Without a bound screen (Edit mode) OpenPrematch answers false instead of failing.

local StarterGui = game:GetService("StarterGui")
local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local Controllers = StarterPlayer.StarterPlayerScripts.Client.Controllers
local Equip = Controllers.EquipController
local EquipController = require(Equip) :: any
local EquipModel = require(Equip.EquipModel)
local EquipView = require(Equip.EquipView)
local ScreenCloner = require(Controllers.UiScreens.ScreenCloner)

local DT = 1 / 60

local function template(): ScreenGui?
	local ui = StarterGui:FindFirstChild("UI")
	local live = if ui ~= nil then ui:FindFirstChild("EquipScreen") else nil
	if live ~= nil and live:IsA("ScreenGui") and live:GetAttribute("Version") == "LoadoutSelect" then
		return live
	end
	local drafts = if ui ~= nil then ui:FindFirstChild("Drafts") else nil
	local draft = if drafts ~= nil then drafts:FindFirstChild("EquipScreen_V3") else nil
	return if draft ~= nil and draft:IsA("ScreenGui") then draft else nil
end

local OWNED = {
	Primary = { "InkAK", "InkBurstRifle" },
	Secondary = { "InkPistol" },
	Utility = { "InkGrenade", "InkRPG" },
	Special = { "TidalSlam", "InkTempest" },
}

local function loadouts(): { any }
	local list = {}
	for i = 1, 4 do
		list[i] = { Primary = "InkAK", Secondary = "InkPistol", Utility = "InkGrenade", Special = "TidalSlam", Skins = {} }
	end
	return list
end

return function(t: TestKit.Context)
	t.describe("the rules (pure)", function()
		t.it("opens only before the match starts, with the switch on and a profile loaded", function()
			for _, phase in { "Waiting", "Lobby", "Loading" } do
				t.expect(EquipController.prematchOpens(phase, nil, "v4")).toBe(true)
			end
			for _, phase in { "Intro", "Playing", "FinalPhase", "Ended", "Results", "Resetting" } do
				t.expect(EquipController.prematchOpens(phase, nil, "v4")).toBe(false)
			end
			t.expect(EquipController.prematchOpens(nil, nil, "v4")).toBe(false)
			t.expect(EquipController.prematchOpens("Waiting", false, "v4")).toBe(false) -- the rollback switch
			t.expect(EquipController.prematchOpens("Waiting", true, "None")).toBe(false) -- no profile yet
		end)

		t.it("locks before Intro spawns everyone, when the phase moves on, or after PrematchMax (not on Deployed)", function()
			local lead = EquipController.PrematchLead
			t.expect(EquipController.prematchLocks("Waiting", nil, 100, false, 1)).toBe(false)
			t.expect(EquipController.prematchLocks("Loading", 103, 100, false, 1)).toBe(false)
			t.expect(EquipController.prematchLocks("Loading", 100 + lead - 0.01, 100, false, 1)).toBe(true)
			t.expect(EquipController.prematchLocks("Intro", nil, 100, false, 1)).toBe(true)
			t.expect(EquipController.prematchLocks("Waiting", nil, 100, true, 1)).toBe(false) -- the Studio trip marks everyone deployed
			t.expect(EquipController.prematchLocks("Waiting", nil, 100, false, EquipController.PrematchMax)).toBe(true)
		end)

		t.it("wears the respawn look's parts (no SPAWN, Back or hint) and leaves the other looks alone", function()
			t.expect(EquipController.viewMode("Prematch")).toBe("Respawn")
			t.expect(EquipController.viewMode("Join")).toBe("Join")
			t.expect(EquipController.viewMode("Respawn")).toBe("Respawn")
		end)

		t.it("answers false (not an error) without a bound screen", function()
			t.expect(EquipController:OpenPrematch()).toBe(false)
			t.expect(EquipController:OpenPrematch(true)).toBe(false)
		end)
	end)

	t.describe("the look (LoadoutSelect)", function()
		t.it("has no SPAWN, Back or hint, and never calls SPAWN or Back", function()
			local source = template()
			if source == nil then
				return -- no LoadoutSelect template: Equip/EquipViewV3 reports it
			end
			local host = Instance.new("Folder")
			host.Name = "EquipPrematchSpec"
			host.Archivable = false
			local calls: { string } = {}
			local view: any = nil
			local ok, err = pcall(function()
				local gui = ScreenCloner.CloneScreen(source :: ScreenGui, nil, 53)
				gui.Archivable = false
				gui.Enabled = false
				gui.Parent = host
				host.Parent = StarterGui
				view = EquipView.new(gui, {
					Ink = Color3.fromRGB(255, 138, 20),
					OnPick = function(k: number)
						table.insert(calls, "Pick " .. k)
					end,
					OnSlot = function() end,
					OnQuick = function() end,
					OnSave = function() end,
					OnSpawn = function()
						table.insert(calls, "Spawn")
					end,
					OnBack = function()
						table.insert(calls, "Back")
					end,
					OnCategory = function() end,
				})
				local state = EquipModel.draft({ Loadouts = loadouts(), Selected = 1, Choices = OWNED, All = OWNED, Prices = {} })
				;(state :: any).NoRandom = true
				local now = 0
				view:Open(state, { Mode = EquipController.viewMode("Prematch"), Header = "Map: Tidewater" }, now)
				for _ = 1, 150 do
					now += DT
					view:Step(now, DT)
				end
				local info = view:Inspect()
				t.expect(info.Spawn).toBe(false)
				t.expect(info.Back).toBe(false)
				t.expect(info.Hint).toBe(false)
				t.expect(info.Mode).toBe("Respawn")
				view:Close(now)
			end)
			if view ~= nil then
				pcall(function()
					view:Destroy()
				end)
			end
			host:Destroy()
			if not ok then
				error(err, 0)
			end
			t.expect(table.find(calls, "Spawn")).toBeNil()
			t.expect(table.find(calls, "Back")).toBeNil()
		end)
	end)
end
