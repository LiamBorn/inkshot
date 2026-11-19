--!strict
-- Lobby/LobbyHud (2026-10-12, the Lobby HUD build: reference/lobby_hud_motion/PLAN.md, reference/lobby_hud_live): the
-- LobyHUD lobby screen (Figma LobyHUD 708:146; live as LobbyScreen, or Drafts.LobbyHUDScreen before the swap) and its
-- binder LobbyScreen.Hud. The template: every GuiObject anchored 0.5 / 0.5, the five hotbar buttons, SPAWN with its
-- key cap, the bottom fade, the gear, shine masks. The binder (script-free detached clones, Step driven by the spec's
-- own clock): routing, SPAWN's states and the between-rounds queue, badges, the Players list, the vote, gamepad
-- links, the opening / exit timeline, nothing but SPAWN moving at rest, SPAWN's hover drip, reduced motion.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")
local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local Controllers = StarterPlayer.StarterPlayerScripts.Client.Controllers
local Lobby = Controllers.LobbyController
local ScreenCloner = require(Controllers.UiScreens.ScreenCloner)
local UiFx = require(StarterPlayer.StarterPlayerScripts.Client.UI.UiFx)
local InkSplat = require(StarterPlayer.StarterPlayerScripts.Client.UI.InkSplat)
local Common = require(Lobby.Common)
local InputRouting = require(Lobby.InputRouting)
local LobbyScreen = require(Lobby.Screens.LobbyScreen)
local Hud = require(Lobby.Screens.LobbyScreen.Hud)
local Motion = require(Lobby.Screens.LobbyScreen.Hud.Motion)

local BUTTONS = { "LoadoutBtn", "InventoryBtn", "ShopBtn", "GamemodesBtn", "PassBtn" }

local function template(): ScreenGui?
	local folder = ScreenCloner.FindTemplates(ReplicatedStorage, StarterGui)
	if folder == nil then
		return nil
	end
	-- (2026-10-19, LobbyHUDNew build) the LobyHUD design has no Version: live until the swap, then parked as
	-- Drafts.LobbyScreen_LobyHUD (the rollback); the LobbyHUDNew design has its own spec (Lobby/LobbyHudNew)
	local live = folder:FindFirstChild("LobbyScreen")
	if live ~= nil and live:IsA("ScreenGui") and Common.find(live, "Screen.Hotbar") ~= nil and live:GetAttribute("Version") == nil then
		return live
	end
	local drafts = folder:FindFirstChild("Drafts")
	for _, name in { "LobbyScreen_LobyHUD", "LobbyHUDScreen" } do
		local draft = if drafts ~= nil then drafts:FindFirstChild(name) else nil
		if draft ~= nil and draft:IsA("ScreenGui") then
			return draft
		end
	end
	return nil
end

type Calls = { Open: { string }, Soon: { string }, Deploys: number, Settings: number, Votes: number }

local function bind(): (ScreenGui, any, Calls)
	local source = template() :: ScreenGui
	local gui = ScreenCloner.CloneScreen(source, nil, 40) :: ScreenGui
	local calls: Calls = { Open = {}, Soon = {}, Deploys = 0, Settings = 0, Votes = 0 }
	local binder = Hud.new(gui, {
		Open = function(screen: string)
			table.insert(calls.Open, screen)
		end,
		Deploy = function()
			calls.Deploys += 1
		end,
		Settings = function()
			calls.Settings += 1
		end,
		Soon = function(_button: GuiObject, what: string)
			table.insert(calls.Soon, what)
		end,
		Vote = function()
			calls.Votes += 1
		end,
	}, nil, { Players = false })
	return gui, binder, calls
end

local function at(gui: Instance, path: string): any
	return Common.find(gui, "Screen." .. path)
end

local function scaleOf(inst: Instance): number
	local s = inst:FindFirstChild("LobbyMotion")
	return if s ~= nil and s:IsA("UIScale") then s.Scale else 1
end

local ROSTER = {
	{ Key = "1", Name = "matt766", Wins = 58, You = false, Order = 1 },
	{ Key = "2", Name = "Yeti_og", Wins = 47, You = false, Order = 2 },
	{ Key = "3", Name = "xX_SplatMaster2000_Xx", Wins = 41, You = false, Order = 3 },
	{ Key = "4", Name = "Liam", Wins = 41, You = true, Order = 4 },
	{ Key = "5", Name = "wild_spark", Wins = 22, You = false, Order = 5 },
	{ Key = "6", Name = "levi", Wins = 15, You = false, Order = 6 },
}

return function(t: TestKit.Context)
	if template() == nil then
		t.skip("Lobby HUD (the LobyHUD screen is not in this place)", function() end)
		return
	end

	t.describe("Lobby HUD template", function()
		t.it("anchors every GuiObject at 0.5, 0.5 and has the parts the binder reads", function()
			local gui = template() :: ScreenGui
			local off: { string } = {}
			for _, d in gui:GetDescendants() do
				if d:IsA("GuiObject") and d.AnchorPoint ~= Vector2.new(0.5, 0.5) then
					table.insert(off, d:GetFullName())
				end
			end
			t.expect(off).toEqual({})
			for _, name in BUTTONS do
				local button = at(gui, "Hotbar.Categories." .. name)
				t.expect(button ~= nil and button:IsA("GuiButton")).toBe(true)
				for _, part in { "Blob.Body", "Icon", "Title", "Badge.Dot", "Badge.Count" } do
					t.expect(at(gui, "Hotbar.Categories." .. name .. "." .. part)).never.toBeNil()
				end
				t.expect(type(at(gui, "Hotbar.Categories." .. name .. ".Blob.Body"):GetAttribute("ShineMask"))).toBe("string")
			end
			t.expect(at(gui, "SpawnBtn"):IsA("GuiButton")).toBe(true)
			t.expect(at(gui, "SpawnBtn.Keycap.Key")).never.toBeNil()
			t.expect(type(at(gui, "SpawnBtn.Blob.Body"):GetAttribute("ShineMask"))).toBe("string")
			for k = 1, 6 do
				t.expect(at(gui, "SpawnBtn.Blob.Bubble" .. k)).never.toBeNil()
				t.expect(at(gui, "Players.Row" .. k .. ".PlayerName")).never.toBeNil()
			end
			t.expect(at(gui, "Scrim")).never.toBeNil()
			t.expect(at(gui, "LobbySettingsBtn")).never.toBeNil()
			for _, name in { "Gems", "Coins" } do
				t.expect(at(gui, "Currency." .. name .. ".Counter")).never.toBeNil()
				t.expect(at(gui, "Currency." .. name .. ".AddBtn"):IsA("GuiButton")).toBe(true)
			end
		end)

		t.it("LobbyScreen.new hands this layout to LobbyScreen.Hud", function()
			local gui = ScreenCloner.CloneScreen(template() :: ScreenGui, nil, 40) :: ScreenGui
			local binder = LobbyScreen.new(gui, {
				Open = function() end,
				Deploy = function() end,
				Settings = function() end,
				Soon = function() end,
			}, nil) :: any
			t.expect(binder:Inspect().Layout).toBe("LobyHUD")
			binder:Destroy()
			gui:Destroy()
		end)
	end)

	t.describe("Lobby HUD binder", function()
		t.it("routes every button: Loadout, Inventory, Shop, the coming-soon ones, the + buttons, the gear", function()
			local gui, binder, calls = bind()
			for _, name in BUTTONS do
				UiFx.Activate(at(gui, "Hotbar.Categories." .. name))
			end
			UiFx.Activate(at(gui, "Currency.Gems.AddBtn"))
			UiFx.Activate(at(gui, "Currency.Coins.AddBtn"))
			UiFx.Activate(at(gui, "LobbySettingsBtn"))
			-- (2026-10-13, Inventory build) Inventory opens its screen now
			t.expect(calls.Open).toEqual({ "Loadouts", "Inventory", "Shop" })
			t.expect(calls.Soon).toEqual({ "Game modes", "Pass", "Gems", "Buying coins" })
			t.expect(calls.Settings).toBe(1)
			binder:Destroy()
			gui:Destroy()
		end)

		t.it("SPAWN: its key on the cap (none on touch), SPAWNING... once pressed, never shown as unavailable", function()
			local gui, binder, calls = bind()
			binder:SetSpawn("Ready", true, "Press X")
			t.expect(at(gui, "SpawnBtn.Keycap").Visible).toBe(true)
			t.expect(at(gui, "SpawnBtn.Keycap.Key").Text).toBe("X")
			t.expect(binder:Inspect().SpawnTitle).toBe("SPAWN")
			binder:SetSpawn("Ready", true, "Tap to Spawn")
			t.expect(at(gui, "SpawnBtn.Keycap").Visible).toBe(false)
			binder:SetSpawn("Ready", true, "Press F")
			t.expect(UiFx.Activate(binder.Spawn)).toBe(true)
			t.expect(calls.Deploys).toBe(1)
			binder:SetSpawn("Spawning", false, "Press F")
			t.expect(binder:Inspect().SpawnTitle).toBe("SPAWNING...")
			t.expect(UiFx.Get(binder.Spawn):IsDisabled()).toBe(false) -- never greyed out
			UiFx.Activate(binder.Spawn)
			t.expect(calls.Deploys).toBe(1) -- no second deploy while one is in flight
			binder:Destroy()
			gui:Destroy()
		end)

		t.it("SPAWN between rounds: the press is queued and deploys as soon as the round lets it", function()
			local gui, binder, calls = bind()
			binder:SetSpawn("Loading", false, "Press F")
			t.expect(binder:Inspect().SpawnTitle).toBe("SPAWN")
			UiFx.Activate(binder.Spawn)
			t.expect(calls.Deploys).toBe(0)
			t.expect(binder:Inspect().SpawnQueued).toBe(true)
			t.expect(binder:Inspect().SpawnTitle).toBe("SPAWNING...")
			binder:SetSpawn("Ready", true, "Press F")
			task.wait()
			task.wait()
			t.expect(calls.Deploys).toBe(1)
			t.expect(binder:Inspect().SpawnQueued).toBe(false)
			-- F / gamepad X are taken between rounds for a lobby that queues (InputRouting)
			t.expect(binder.CanQueue).toBe(true)
			t.expect(InputRouting.allowed("Deploy", { Screen = "Lobby", SpawnEnabled = false, SpawnQueue = true, SettingsOpen = false, Busy = false })).toBe(true)
			t.expect(InputRouting.allowed("Deploy", { Screen = "Lobby", SpawnEnabled = false, SettingsOpen = false, Busy = false })).toBe(false)
			binder:Destroy()
			gui:Destroy()
		end)

		t.it("badges count real things and hide at 0: Shop = new bundles, Loadout = items gained since Loadout opened", function()
			local gui, binder, _calls = bind()
			binder:Step(os.clock() + 10)
			for _, name in BUTTONS do
				t.expect(at(gui, "Hotbar.Categories." .. name .. ".Badge").Visible).toBe(false)
			end
			binder:SetBadge("Shop", 2)
			binder:Step(os.clock())
			t.expect(at(gui, "Hotbar.Categories.ShopBtn.Badge").Visible).toBe(true)
			t.expect(at(gui, "Hotbar.Categories.ShopBtn.Badge.Count").Text).toBe("2")
			binder:SetBadge("Shop", 12)
			t.expect(at(gui, "Hotbar.Categories.ShopBtn.Badge.Count").Text).toBe("9+")
			binder:SetOwned({ InkAK = { Default = true } }) -- the baseline
			t.expect(binder:Inspect().Badges.Loadout).toBe(0)
			binder:SetOwned({ InkAK = { Default = true, Neon = true }, InkPistol = { Default = true } })
			t.expect(binder:Inspect().Badges.Loadout).toBe(2)
			UiFx.Activate(at(gui, "Hotbar.Categories.LoadoutBtn")) -- seen
			t.expect(binder:Inspect().Badges.Loadout).toBe(0)
			binder:Step(os.clock() + 5)
			t.expect(at(gui, "Hotbar.Categories.LoadoutBtn.Badge").Visible).toBe(false)
			binder:Destroy()
			gui:Destroy()
		end)

		t.it("the Players list: most wins first, you in yellow with a ring, a 7th player off the list unless it's you", function()
			local gui, binder, _calls = bind()
			local roster = table.clone(ROSTER)
			table.insert(roster, { Key = "7", Name = "cosmicfox", Wins = 3, You = false, Order = 7 })
			binder:SetRoster(roster)
			binder:Step(os.clock() + 5)
			local rows = binder:Inspect().Rows
			t.expect(#rows).toBe(6)
			t.expect(rows[1].Name).toBe("matt766")
			t.expect(rows[4].Name).toBe("Liam")
			t.expect(rows[4].You).toBe(true)
			-- you won: the ranking changes
			roster[4] = { Key = "4", Name = "Liam", Wins = 42, You = true, Order = 4 }
			binder:SetRoster(roster)
			binder:Step(os.clock() + 6)
			rows = binder:Inspect().Rows
			t.expect(rows[3].Name).toBe("Liam")
			-- you near the bottom of a full server still get the last row
			local crowd = {}
			for i = 1, 9 do
				table.insert(crowd, { Key = tostring(i), Name = "p" .. i, Wins = 100 - i, You = false, Order = i })
			end
			table.insert(crowd, { Key = "me", Name = "Me", Wins = 0, You = true, Order = 10 })
			binder:SetRoster(crowd)
			binder:Step(os.clock() + 7) -- the 6th row dries out
			binder:Step(os.clock() + 9) -- ... and is free
			binder:Step(os.clock() + 10) -- you take it
			rows = binder:Inspect().Rows
			t.expect(#rows).toBe(6)
			t.expect(rows[6].Name).toBe("Me")
			binder:Destroy()
			gui:Destroy()
		end)

		t.it("a map vote: Gamemodes becomes Vote, its badge counts the seconds, it takes the selection, then goes back", function()
			local gui, binder, calls = bind()
			local gamemodes = at(gui, "Hotbar.Categories.GamemodesBtn")
			binder:SetVote(true, "12s")
			t.expect(binder:Inspect().Vote.Title).toBe(Hud.VoteTitle)
			t.expect(at(gui, "Hotbar.Categories.GamemodesBtn.Badge.Count").Text).toBe("12")
			binder:Step(os.clock())
			t.expect(at(gui, "Hotbar.Categories.GamemodesBtn.Badge").Visible).toBe(true)
			t.expect(binder:GetDefault()).toBe(gamemodes)
			t.expect((binder.Spawn :: any).NextSelectionDown).toBe(gamemodes)
			UiFx.Activate(gamemodes)
			t.expect(calls.Votes).toBe(1)
			binder:SetVote(false, nil)
			t.expect(binder:Inspect().Vote.Title).never.toBe(Hud.VoteTitle)
			t.expect(binder:GetDefault()).toBe(binder.Spawn)
			binder:Destroy()
			gui:Destroy()
		end)

		t.it("gamepad: the hotbar is a row under SPAWN, the + buttons a column on the left, the gear above SPAWN", function()
			local gui, binder, _calls = bind()
			local row = {}
			for _, name in BUTTONS do
				table.insert(row, at(gui, "Hotbar.Categories." .. name))
			end
			t.expect(row[2].NextSelectionLeft).toBe(row[1])
			t.expect(row[2].NextSelectionRight).toBe(row[3])
			for _, button in row do
				t.expect(button.NextSelectionUp).toBe(binder.Spawn)
			end
			t.expect((binder.Spawn :: any).NextSelectionDown).toBe(row[3])
			t.expect((binder.Spawn :: any).NextSelectionUp).toBe(at(gui, "LobbySettingsBtn"))
			t.expect(row[1].NextSelectionLeft).toBe(at(gui, "Currency.Coins.AddBtn"))
			t.expect(at(gui, "Currency.Gems.AddBtn").NextSelectionDown).toBe(at(gui, "Currency.Coins.AddBtn"))
			t.expect(binder:GetDefault()).toBe(binder.Spawn)
			binder:Destroy()
			gui:Destroy()
		end)
	end)

	t.describe("Lobby HUD motion", function()
		t.it("the opening: hidden first, the jellies land from the middle out, all at rest by its end", function()
			local gui, binder, _calls = bind()
			binder:SetRoster(ROSTER)
			local t0 = os.clock()
			binder:PlayIntro()
			binder:Step(t0 + 0.05)
			t.expect(scaleOf(at(gui, "SpawnBtn.Blob")) < 0.01).toBe(true)
			t.expect(scaleOf(at(gui, "Hotbar.Categories.ShopBtn.Blob")) < 0.01).toBe(true)
			local hit = InkSplat.Presets.Splat.Hit * InkSplat.TimeScale
			binder:Step(t0 + Motion.ButtonStart.Shop + hit)
			t.expect(scaleOf(at(gui, "Hotbar.Categories.ShopBtn.Blob"))).toBeCloseTo(1.12, 2)
			t.expect(scaleOf(at(gui, "Hotbar.Categories.LoadoutBtn.Blob")) < scaleOf(at(gui, "Hotbar.Categories.ShopBtn.Blob"))).toBe(true)
			binder:Step(t0 + Motion.openingEnd() + 0.05)
			for _, path in { "SpawnBtn.Blob", "Hotbar.Plate", "Hotbar.Categories.PassBtn.Blob", "Currency.Coins", "Players.Heading" } do
				t.expect(scaleOf(at(gui, path))).toBeCloseTo(1, 3)
			end
			t.expect(Motion.openingEnd() < 2.6).toBe(true)
			binder:Destroy()
			gui:Destroy()
		end)

		t.it("back from a menu: a quick pop; SPAWN pressed: everything dries away, SPAWN last; EnsureRest brings it back", function()
			local gui, binder, _calls = bind()
			local t0 = os.clock()
			binder:PlayIntro() -- the full opening (first arrival)
			binder:Step(t0 + 5)
			binder:PlayIntro() -- back from a menu
			t.expect(binder:Inspect().Cue).toBe("Quick")
			t.expect(Motion.quick("Hotbar", 0.01) < 0.6).toBe(true)
			t.expect(Motion.quick("Hotbar", Motion.QuickTime + 0.01)).toBeCloseTo(1, 3)
			binder:PlayExit()
			t.expect(binder:Inspect().Cue).toBe("Exit")
			local s1 = Motion.exit("Hotbar", 0.5)
			local s2 = Motion.exit("Spawn", 0.5)
			t.expect(s1 < s2).toBe(true) -- the hotbar goes before SPAWN
			t.expect((Motion.exit("Spawn", Motion.exitEnd() + 0.01)) < 0.01).toBe(true)
			UiFx.Configure({ ReducedMotion = true })
			binder:EnsureRest() -- a deploy that was taken back: everything comes home (the full opening)
			t.expect(binder:Inspect().Cue).toBe("Open")
			UiFx.ResetConfiguration()
			binder:Destroy()
			gui:Destroy()
		end)

		t.it("at rest only SPAWN moves (it breathes); the hotbar, coins and list stay still", function()
			local gui, binder, _calls = bind()
			binder:SetSpawn("Ready", true, "Press F")
			local t0 = os.clock()
			binder:PlayIntro()
			local function snapshot(): { [string]: any }
				return {
					Shop = at(gui, "Hotbar.Categories.ShopBtn").Size,
					ShopBlob = at(gui, "Hotbar.Categories.ShopBtn.Blob").Size,
					Bubble = at(gui, "Hotbar.Categories.ShopBtn.Blob.Bubble1").Position,
					Coins = scaleOf(at(gui, "Currency.Coins")),
					Heading = scaleOf(at(gui, "Players.Heading")),
				}
			end
			binder:Step(t0 + 4.0)
			local a = snapshot()
			local spawnA = at(gui, "SpawnBtn.Blob").Size
			binder:Step(t0 + 4.55)
			local b = snapshot()
			t.expect(b).toEqual(a)
			t.expect(at(gui, "SpawnBtn.Blob").Size == spawnA).toBe(false)
			binder:Destroy()
			gui:Destroy()
		end)

		t.it("SPAWN hovered: the two drops under it drip the whole time, half a cycle apart, and spring back after", function()
			local d = Motion.Drip
			local _, sy6 = Motion.dripPose(6, 0, nil, d.Delay[6] + d.Stretch)
			t.expect(sy6).toBeCloseTo(d.Length, 2)
			local _, sy5 = Motion.dripPose(5, 0, nil, d.Delay[6] + d.Stretch)
			t.expect(sy5).toBeCloseTo(1, 2) -- the right drop hasn't started
			-- still dripping many cycles later (the whole time)
			local _, late = Motion.dripPose(6, 0, nil, d.Delay[6] + 9 * d.Period + d.Stretch)
			t.expect(late).toBeCloseTo(d.Length, 2)
			t.expect(#Motion.dripFalls(6, 0, nil, d.Delay[6] + 3 * d.Period + d.Stretch + 0.1)).toBe(1)
			-- off SPAWN: back to rest in 0.3 s, droplets already falling finish
			local left = d.Delay[6] + d.Stretch - 0.05
			t.expect((Motion.dripPose(6, 0, left, left + 0.31))).toBeNil()
			t.expect(Motion.dripPose(5, nil, nil, 3)).toBeNil()
			-- the binder stretches the drop from its top while hovered
			local gui, binder, _calls = bind()
			binder:SetSpawn("Ready", true, "Press F")
			local drop = at(gui, "SpawnBtn.Blob.Bubble6")
			local rest = drop.Size
			UiFx.Get(binder.Spawn) -- bound
			local handle = UiFx.Get(binder.Spawn) :: any
			handle.StateChanged:Fire("Hot")
			local now = os.clock()
			binder:Step(now + d.Delay[6] + d.Stretch - 0.02)
			t.expect(drop.Size.Y.Scale > rest.Y.Scale * 1.4).toBe(true)
			handle.StateChanged:Fire("Idle")
			binder:Step(os.clock() + 1)
			t.expect(drop.Size.Y.Scale).toBeCloseTo(rest.Y.Scale, 4)
			binder:Destroy()
			gui:Destroy()
		end)

		t.it("reduced motion: no opening, no drips, no shine; the selected title still turns yellow", function()
			UiFx.Configure({ ReducedMotion = true })
			local gui, binder, _calls = bind()
			binder:SetSpawn("Ready", true, "Press F")
			local t0 = os.clock()
			binder:PlayIntro()
			binder:Step(t0 + 0.02)
			t.expect(scaleOf(at(gui, "SpawnBtn.Blob"))).toBe(1)
			t.expect(binder:Inspect().SpawnShine).toBe(false)
			local handle = UiFx.Get(binder.Spawn) :: any
			handle.StateChanged:Fire("Hot")
			local drop = at(gui, "SpawnBtn.Blob.Bubble6")
			local rest = drop.Size
			binder:Step(os.clock() + 0.65)
			t.expect(drop.Size).toBe(rest)
			local color = at(gui, "SpawnBtn.Title.Text").TextColor3 :: Color3
			t.expect(math.abs(color.R - Hud.Yellow.R) + math.abs(color.G - Hud.Yellow.G) + math.abs(color.B - Hud.Yellow.B) < 0.01).toBe(true)
			binder:Destroy()
			gui:Destroy()
			UiFx.ResetConfiguration()
		end)
	end)
end
