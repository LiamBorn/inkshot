-- audit-hud-ui round 5, client_ui_hud#62, step A: the new spec Audit/Hud/GPress (own spec; fails before step B) and the
-- runs it (it must fail: no SameGPress yet). Result in DevTools attribute HudR5A.
local function sum(s)
	local h = 0
	for i = 1, #s do
		h = (h * 31 + string.byte(s, i)) % 4294967296
	end
	return h
end
local SRC = [==[--!strict
-- Audit/Hud/GPress (2026-11-13, audit client_ui_hud#62; DECISIONS_OVERNIGHT R5-1): one answer to one G press, whichever
-- way it comes. With the Ink RPG on G a G press picks the RPG's slot (SubSpecialController; neither Arsenal.Switch nor the
-- server's switch checks the RPG's cooldown, which stops only its shots), so the G key is never refused for it. Today
-- (GameplayHUDNew.SameGPress = false, the default) a tap on the G slot still refuses it while it cools, and a refused click
-- on the G hint shakes only the hint, silently. SameGPress = true: the RPG's press goes through on every path, and a
-- refused click on the G hint is the G slot's refusal (the slot's red shake with the error sound, the hint with it).
-- The live GameplayHUDScreen template, a detached copy; the G key = a fake InputController.SubWeaponPressed.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")

local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)
local Controllers = StarterPlayer.StarterPlayerScripts.Client.Controllers
local MatchHudFolder = Controllers.UIController.MatchHud
local HudNew = require(MatchHudFolder.Screens.GameplayHUDNew)
local Store = require(MatchHudFolder.Store)
local Ui = require(MatchHudFolder.Ui)
local ScreenCloner = require(Controllers.UiScreens.ScreenCloner)

local ATTR = Keys.CombatantAttributes

-- 10 participants (5 v 5); the viewer is id 1 (team 1) with `utility` on G
local function world(utility: string): any
	local store = Store.new()
	store:SetTeam(1, "Lime", Color3.fromHex("#a6f01a"))
	store:SetTeam(2, "Magenta", Color3.fromHex("#e02cd8"))
	for id = 1, 10 do
		store:ApplyAttribute(id, ATTR.DisplayName, "P" .. id)
		store:ApplyAttribute(id, ATTR.TeamId, if id % 2 == 1 then 1 else 2)
		store:ApplyAttribute(id, ATTR.HP, 200)
		store:ApplyAttribute(id, ATTR.MaxHP, 200)
	end
	store:SetPlayerAttribute(Keys.PlayerAttributes.CombatantId, 1)
	store:SetPlayerAttribute(Keys.PlayerAttributes.Deployed, true)
	for name, value in {
		[ATTR.Ink] = 62,
		[ATTR.ActiveSlot] = 1,
		[ATTR.WeaponPrimary] = "InkShotgun",
		[ATTR.WeaponSecondary] = "InkPistol",
		[ATTR.WeaponUtility] = utility,
		[ATTR.SpecialId] = "TidalSlam",
		[ATTR.SpecialReady] = true,
		[ATTR.SpecialCharge] = 1,
	} :: { [string]: any } do
		store:ApplyAttribute(1, name, value)
	end
	local now = Workspace:GetServerTimeNow()
	store:OnMatchState({ MatchId = "m1", Phase = "Playing", ModeId = "TeamDeathmatch", MapId = "TidewaterPlaza", MatchEndsAt = now + 60, Overtime = false, Data = { ScoreLimit = 100 } })
	store:OnScores({ MatchId = "m1", Hidden = false, Teams = { { Id = 1, Score = 0 }, { Id = 2, Score = 0 } }, Combatants = {} })
	return store
end

type Rig = { Host: Folder, Root: Instance, Store: any, Hud: any, Calls: { string }, Keys: { () -> () }, T: number, S0: number }
local function rig(utility: string): Rig?
	local folder = ScreenCloner.FindTemplates(ReplicatedStorage, StarterGui)
	local source = if folder ~= nil then folder:FindFirstChild("GameplayHUDScreen") else nil
	if source == nil or not source:IsA("ScreenGui") or source:GetAttribute("Layout") ~= "GameplayHUDNew" then
		return nil
	end
	local host = Instance.new("Folder")
	local gui = ScreenCloner.CloneScreen(source, host)
	if gui == nil then
		host:Destroy()
		return nil
	end
	local calls: { string } = {}
	local actions = setmetatable({}, {
		__index = function(_, name: string)
			return function()
				table.insert(calls, name)
			end
		end,
	})
	local keys: { () -> () } = {}
	local input = {
		SubWeaponPressed = {
			Connect = function(_self: any, fn: () -> ())
				table.insert(keys, fn)
				return { Disconnect = function() end }
			end,
		},
	}
	local store = world(utility)
	local hud = HudNew.new({ Gui = gui, Store = store, Actions = actions :: any, Input = input })
	if hud == nil then
		host:Destroy()
		return nil
	end
	return { Host = host, Root = gui:FindFirstChild("Screen") :: Instance, Store = store, Hud = hud, Calls = calls, Keys = keys, T = 0, S0 = Workspace:GetServerTimeNow() }
end
local function step(r: Rig, n: number)
	for _ = 1, n do
		r.T += 1 / 60
		r.Hud:Step({ Dt = 1 / 60, Now = r.T, ServerNow = r.S0 + r.T, Device = "KeyboardMouse", Camera = Workspace.CurrentCamera }, { Visible = true, MapOpen = false, BoardOpen = false })
	end
end
local function done(r: Rig)
	r.Hud:Destroy()
	r.Host:Destroy()
end
-- the G key (every SubWeaponPressed listener), a tap on the G slot, a click on the G hint
local function key(r: Rig)
	for _, fn in r.Keys do
		fn()
	end
end
local function tap(r: Rig, path: string)
	Ui.Fx.Activate(Ui.find(r.Root, path) :: GuiButton)
	task.wait()
end
-- the stamps the shakes read: the G slot's RefusedAt and the G hint's
local function stamps(r: Rig): (number, number)
	local slot = (r.Hud :: any)._abilities.G
	local hintAt = -math.huge
	local try = (r.Hud :: any)._try
	for _, hint in (if try ~= nil then try._hints else {}) :: { any } do
		if hint.Name == "GrenadeBtn" then
			hintAt = hint.RefusedAt
		end
	end
	return (if slot ~= nil then slot.RefusedAt else -math.huge), hintAt
end
local function cool(r: Rig, seconds: number)
	r.Store:ApplyAttribute(1, "GrenadeLockedUntil", r.S0 + r.T + seconds)
	step(r, 15)
end

return function(t: TestKit.Context)
	t.describe("one answer to one G press (audit client_ui_hud#62)", function()
		local function withSwitch(value: boolean, body: () -> ())
			local module = HudNew :: any
			local was = module.SameGPress
			module.SameGPress = value
			local ok, err = pcall(body)
			module.SameGPress = was
			if not ok then
				error(err, 0)
			end
		end

		t.it("today (SameGPress off): the RPG's G key goes through, a tap on the G slot refuses it, the hint's refusal is the hint's", function()
			t.expect((HudNew :: any).SameGPress).toBe(false) -- the default keeps today's answers
			withSwitch(false, function()
				local r = rig("InkRPG")
				if r == nil then
					t.fail("no GameplayHUDScreen template / binder")
					return
				end
				step(r, 10)
				cool(r, 6)
				local i = r.Hud:Inspect()
				t.expect(i.Abilities.G.Item).toBe("InkRPG")
				t.expect(i.Abilities.G.Locked).toBe(true)
				local slot0, hint0 = stamps(r)
				key(r) -- picks the RPG's slot: no refusal
				local slot1, hint1 = stamps(r)
				t.expect(slot1).toBe(slot0)
				t.expect(hint1).toBe(hint0)
				tap(r, "Abilities.AbilityG") -- refused
				local slot2 = stamps(r)
				t.expect(#r.Calls).toBe(0)
				t.expect(slot2 > slot1).toBe(true)
				step(r, 20)
				tap(r, "KeyBar.GrenadeBtn") -- refused: the hint shakes, the slot does not (no sound)
				local slot3, hint3 = stamps(r)
				t.expect(#r.Calls).toBe(0)
				t.expect(slot3).toBe(slot2)
				t.expect(hint3 > slot2).toBe(true)
				done(r)
			end)
		end)

		t.it("SameGPress on: the RPG's press goes through on every path; a refused grenade press is the slot's on every path", function()
			withSwitch(true, function()
				local r = rig("InkRPG")
				if r == nil then
					t.fail("no GameplayHUDScreen template / binder")
					return
				end
				step(r, 10)
				cool(r, 6)
				t.expect(r.Hud:Inspect().Abilities.G.Locked).toBe(true)
				local slot0, hint0 = stamps(r)
				key(r)
				tap(r, "Abilities.AbilityG")
				tap(r, "KeyBar.GrenadeBtn")
				local slot1, hint1 = stamps(r)
				t.expect(table.concat(r.Calls, " ")).toBe("Grenade Grenade") -- the slot and the hint: the RPG's slot, like the key
				t.expect(slot1).toBe(slot0)
				t.expect(hint1).toBe(hint0)
				-- a grenade (a throwable) on G, still cooling: every path refuses, the hint's click as the slot's
				table.clear(r.Calls)
				r.Store:ApplyAttribute(1, ATTR.WeaponUtility, "InkGrenade")
				step(r, 15)
				local i = r.Hud:Inspect()
				t.expect(i.Abilities.G.Item).toBe("InkGrenade")
				t.expect(i.Abilities.G.Locked).toBe(true)
				tap(r, "KeyBar.GrenadeBtn")
				local slot2, hint2 = stamps(r)
				t.expect(#r.Calls).toBe(0)
				t.expect(slot2 > slot1).toBe(true) -- the slot's refusal (its red shake; the error sound)
				t.expect(hint2).toBe(slot2) -- the hint shakes with it
				step(r, 20)
				key(r)
				local slot3 = stamps(r)
				t.expect(slot3 > slot2).toBe(true)
				step(r, 20)
				tap(r, "Abilities.AbilityG")
				local slot4 = stamps(r)
				t.expect(slot4 > slot3).toBe(true)
				t.expect(#r.Calls).toBe(0)
				done(r)
			end)
		end)
	end)
end
]==]
assert(sum(SRC) == 3976515962, "spec sum " .. sum(SRC))
assert(loadstring(SRC) ~= nil, "spec does not compile")
local hud = game.ServerStorage.Tests.Audit.Hud
assert(hud:FindFirstChild("GPress.spec") == nil, "GPress.spec already exists")
local spec = Instance.new("ModuleScript")
spec.Name = "GPress.spec"
spec.Archivable = true
spec.Source = SRC
spec.Parent = hud
local DevTools = game.ServerStorage.DevTools
DevTools:SetAttribute("HudR5A", "running")
task.delay(0.2, function()
	local lines = {}
	for _, filter in { "Audit/Hud/GPress > " } do
		local ok, run = pcall(function()
			return loadstring(DevTools.FreshRequire.Source)().new():Require(DevTools.TestRunner).RunDetailed({ Filter = filter })
		end)
		if not ok then
			table.insert(lines, filter .. "ERROR " .. string.sub(tostring(run), 1, 400))
		else
			table.insert(lines, filter .. (string.match(tostring(run.Report), "^[^\n]*") or "?"))
			for i, f in run.Failures do
				if i > 6 then
					break
				end
				table.insert(lines, "  FAIL " .. string.sub(string.gsub(tostring(f.Name) .. " :: " .. tostring(f.Message), "\n", " | "), 1, 260))
			end
		end
		task.wait()
	end
	DevTools:SetAttribute("HudR5A", table.concat(lines, "\n"))
end)
return string.format("SPEC %s %d B %d; runs in 0.2 s", spec:GetFullName(), #spec.Source, sum(spec.Source))
