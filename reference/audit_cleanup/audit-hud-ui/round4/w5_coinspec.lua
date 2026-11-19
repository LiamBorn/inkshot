-- audit-hud-ui round 4 #13 (payout half), step 1: new spec Audit/Hud/CoinPayout (own spec, no rollback copy), then a
-- filtered run on the OLD Final.Coins (expected: the case fails). Result in HudR4C.
local function sum(s)
	local h = 0
	for i = 1, #s do
		h = (h * 31 + string.byte(s, i)) % 4294967296
	end
	return h
end
local SRC = [==[--!strict
-- Audit/Hud/CoinPayout (2026-11-13, audit client_ui_hud#13, the client half): the match payout (RewardGranted) carries
-- every coin of the round, so the coins still flying to the pill, or a splat's later lines still waiting to leave,
-- finish their flight but add nothing: the pill shows the paid profile, never the profile plus those coins again.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")

local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)
local MatchHudFolder = StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.MatchHud
local Store = require(MatchHudFolder.Store)
local Coins = require(MatchHudFolder.Screens.GameplayHUDNew.Final.Coins)

local T0 = 100
local SPLAT = { Kind = "Splat", Label = "Eliminated", Amount = 5 }
local HEADSHOT = { Kind = "Headshot", Label = "Headshot", Amount = 3 }

-- the viewer (1) in a match with a profile of 100460 coins; a detached 1920 x 1080 Screen (no parts: all built)
local function setup(): (any, any, ScreenGui)
	local store = Store.new()
	store:SetPlayerAttribute(Keys.PlayerAttributes.CombatantId, 1)
	store.Match.MatchId = "match-1"
	store.Profile = { Level = 3, Currency = 100460 }
	local gui = Instance.new("ScreenGui")
	gui.Name = "CoinPayoutSpec"
	gui.Archivable = false
	local screen = Instance.new("Frame")
	screen.Name = "Screen"
	screen.Size = UDim2.fromScale(1, 1)
	screen.BackgroundTransparency = 1
	screen:SetAttribute("DW", 1920)
	screen:SetAttribute("DH", 1080)
	screen.Parent = gui
	local coins = Coins.new({ Screen = screen, Store = store, Gui = gui, Now = T0 }) :: any
	coins:Step({ Dt = 1 / 60, Now = T0, ServerNow = T0, Device = "KeyboardMouse" }, { Visible = true, MapOpen = false })
	return coins, store, gui
end

local function run(coins: any, from: number, to: number)
	local now = from
	while now < to - 1e-9 do
		now = math.min(now + 1 / 60, to)
		coins:Step({ Dt = 1 / 60, Now = now, ServerNow = now, Device = "KeyboardMouse" }, { Visible = true, MapOpen = false })
	end
end

return function(t: TestKit.Context)
	t.describe("the payout zeroes the coins still on their way (audit client_ui_hud#13)", function()
		t.it("a splat's coins in flight and its waiting line add nothing once the payout is seen", function()
			local coins, store, gui = setup()
			coins:OnReward({ SPLAT, HEADSHOT }, T0) -- the splat's coins leave at T0 + 0.42; the head-hit line waits 0.18 s
			run(coins, T0, T0 + 0.05)
			local view = coins:Inspect()
			t.expect(view.InFlight > 0).toBe(true)
			t.expect(view.Pending).toBe(1)
			-- the match pays now: RewardGranted, then the profile that already holds the round's 8 coins (+ the win's 200)
			store.Reward = { Xp = 300, Currency = 208, Lines = {}, LeveledUp = false }
			store.Profile = { Level = 3, Currency = 100668 }
			run(coins, T0 + 0.05, T0 + 2.5) -- every coin has flown and landed
			view = coins:Inspect()
			t.expect(view.Pending).toBe(0)
			t.expect(view.Earned).toBe(0)
			t.expect(view.Balance).toBe(100668) -- not 100676 (the 8 counted twice)
			-- coins earned after the payout still count
			coins:OnReward({ SPLAT }, T0 + 2.5)
			run(coins, T0 + 2.5, T0 + 3.8)
			t.expect(coins:Inspect().Earned).toBe(5)
			coins:Destroy()
			gui:Destroy()
		end)
	end)
end
]==]
assert(sum(SRC) == 2659956273, "spec text sum " .. sum(SRC))
assert(loadstring(SRC) ~= nil, "spec does not compile")
local hud = game.ServerStorage.Tests.Audit.Hud
assert(hud:FindFirstChild("CoinPayout.spec") == nil, "CoinPayout.spec already exists")
local spec = Instance.new("ModuleScript")
spec.Name = "CoinPayout.spec"
spec.Archivable = true
spec.Source = SRC
spec.Parent = hud
local fc = game.StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.MatchHud.Screens.GameplayHUDNew.Final.Coins
local DevTools = game.ServerStorage.DevTools
DevTools:SetAttribute("HudR4C", "running")
task.delay(0.2, function()
	local lines = {}
	for _, filter in { "Audit/Hud/CoinPayout > " } do
		local ok, run = pcall(function()
			return loadstring(DevTools.FreshRequire.Source)().new():Require(DevTools.TestRunner).RunDetailed({ Filter = filter })
		end)
		if not ok then
			table.insert(lines, filter .. "ERROR " .. string.sub(tostring(run), 1, 400))
		else
			table.insert(lines, string.match(tostring(run.Report), "^[^\n]*") or "?")
			for _, f in run.Failures do
				table.insert(lines, "  FAIL " .. string.sub(string.gsub(tostring(f.Name) .. " :: " .. tostring(f.Message), "\n", " | "), 1, 300))
			end
		end
		task.wait()
	end
	DevTools:SetAttribute("HudR4C", table.concat(lines, "\n"))
end)
return string.format("SPEC %s %d B %d; Final.Coins live %d (expected base 4111127110); run in 0.2 s", spec:GetFullName(), #spec.Source, sum(spec.Source), sum(fc.Source))