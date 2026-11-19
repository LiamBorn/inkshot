--!strict
-- Hud/GameplayNew (2026-10-14; reference/gameplay_new/PLAN.md, reference/gameplay_new_live/CHANGES.md) — the user's
-- Figma GameplayNew HUD on the match HUD template: the parts it brought (roster per team, score pill, clock, mode,
-- player plate, gun slots 1-4, key bar, key column) and the live parts it kept (kill feed, minimap, goal line, Lobby
-- row, crosshair, banners) at 1920 x 1080; MatchHud.Screens.GameplayNew drawing a fake 5 v 5 round on a detached,
-- script-free copy (the place is only read). The template is the live StarterGui.UI.GameplayHUDScreen once it says
-- Layout = "GameplayNew", else the draft StarterGui.UI.Drafts.GameplayHUDScreen_GameplayNew (before the swap).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")

local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local Controllers = StarterPlayer.StarterPlayerScripts.Client.Controllers
local MatchHudFolder = Controllers.UIController.MatchHud
local Catalog = require(Controllers.UIController.Catalog)
local KeyHints = require(MatchHudFolder.KeyHints)
local GameplayNew = require(MatchHudFolder.Screens.GameplayNew)
local Store = require(MatchHudFolder.Store)
local ScreenCloner = require(Controllers.UiScreens.ScreenCloner)

local ATTR = Keys.CombatantAttributes
local LIME = Color3.fromHex("#a6f01a")
local MAGENTA = Color3.fromHex("#e02cd8")
local DW, DH = 1920, 1080

local function template(): ScreenGui?
	local folder = ScreenCloner.FindTemplates(ReplicatedStorage, StarterGui)
	local live = if folder ~= nil then folder:FindFirstChild("GameplayHUDScreen") else nil
	if live ~= nil and live:IsA("ScreenGui") and live:GetAttribute("Layout") == "GameplayNew" then
		return live
	end
	local ui = StarterGui:FindFirstChild("UI")
	local drafts = if ui ~= nil then ui:FindFirstChild("Drafts") else nil
	local draft = if drafts ~= nil then drafts:FindFirstChild("GameplayHUDScreen_GameplayNew") else nil
	return if draft ~= nil and draft:IsA("ScreenGui") then draft else nil
end

local function copy(host: Instance): ScreenGui?
	local source = template()
	return if source ~= nil then ScreenCloner.CloneScreen(source, host) else nil
end

type Rect = { x: number, y: number, w: number, h: number }
-- design rect at 1920 x 1080 from Position / Size / AnchorPoint (scale; the aspect locks hold at the design size)
local function rectOf(g: Instance, screen: Instance): Rect
	if g == screen or not g:IsA("GuiObject") then
		return { x = 0, y = 0, w = DW, h = DH }
	end
	local gui = g :: GuiObject
	local p = rectOf(gui.Parent :: Instance, screen)
	local w = gui.Size.X.Scale * p.w + gui.Size.X.Offset
	local h = gui.Size.Y.Scale * p.h + gui.Size.Y.Offset
	return {
		x = p.x + gui.Position.X.Scale * p.w + gui.Position.X.Offset - gui.AnchorPoint.X * w,
		y = p.y + gui.Position.Y.Scale * p.h + gui.Position.Y.Offset - gui.AnchorPoint.Y * h,
		w = w,
		h = h,
	}
end
local function overlaps(a: Rect, b: Rect): boolean
	return a.x < b.x + b.w - 0.5 and b.x < a.x + a.w - 0.5 and a.y < b.y + b.h - 0.5 and b.y < a.y + a.h - 0.5
end

-- 10 participants (5 v 5); the viewer is id 1 (team 1) with `localKills` kills; id 3 (team 1) is splatted
local function world(localKills: number): Store.Store
	local store = Store.new()
	store:SetTeam(1, "Lime", LIME)
	store:SetTeam(2, "Magenta", MAGENTA)
	for id = 1, 10 do
		store:ApplyAttribute(id, ATTR.DisplayName, "P" .. id)
		store:ApplyAttribute(id, ATTR.TeamId, if id % 2 == 1 then 1 else 2)
		store:ApplyAttribute(id, ATTR.Kills, if id == 1 then localKills else 20 - id)
		store:ApplyAttribute(id, ATTR.Deaths, 2)
		store:ApplyAttribute(id, ATTR.HP, 200)
		store:ApplyAttribute(id, ATTR.MaxHP, 200)
	end
	store:ApplyAttribute(3, ATTR.Alive, false)
	store:SetPlayerAttribute(Keys.PlayerAttributes.CombatantId, 1)
	store:SetPlayerAttribute(Keys.PlayerAttributes.Deployed, true)
	for name, value in {
		[ATTR.HP] = 128,
		[ATTR.Ink] = 62,
		[ATTR.MaxInk] = 100,
		[ATTR.ActiveSlot] = 2,
		[ATTR.WeaponPrimary] = "InkAK",
		[ATTR.WeaponSecondary] = "InkPistol",
		[ATTR.WeaponUtility] = "InkGrenade",
		[ATTR.SpecialCharge] = 0.5,
	} :: { [string]: any } do
		store:ApplyAttribute(1, name, value)
	end
	local now = Workspace:GetServerTimeNow()
	store:OnMatchState({
		MatchId = "m1",
		Phase = "Playing",
		ModeId = "TeamDeathmatch",
		MapId = "TidewaterPlaza",
		MatchEndsAt = now + 125.4,
		Overtime = false,
		Data = { ScoreLimit = 100 },
	})
	store:OnScores({ MatchId = "m1", Hidden = false, Teams = { { Id = 1, Score = 92 }, { Id = 2, Score = 77 } }, Combatants = {} })
	return store
end

local function frame(now: number, device: string?): any
	return { Dt = 1 / 60, Now = now, ServerNow = Workspace:GetServerTimeNow(), Device = device or "KeyboardMouse", Camera = Workspace.CurrentCamera }
end
local INFO = { Visible = true, MapOpen = false, BoardOpen = false }

return function(t: TestKit.Context)
	t.describe("GameplayNew", function()
		t.it("has the Figma parts, keeps the live ones and drops the replaced ones", function()
			local gui = template()
			if gui == nil then
				t.fail("no GameplayNew template (live or Drafts.GameplayHUDScreen_GameplayNew)")
				return
			end
			t.expect(gui:GetAttribute("Layout")).toBe("GameplayNew")
			local screen = gui:FindFirstChild("Screen") :: Instance
			local function has(path: string): boolean
				local node: Instance? = screen
				for name in string.gmatch(path, "[^%.]+") do
					node = if node ~= nil then node:FindFirstChild(name) else nil
				end
				return node ~= nil
			end
			for _, path in {
				"Top.Score.AllyScore", "Top.Score.EnemyScore", "Top.Clock.Time", "Top.Clock.Tag", "Top.GameInfo.Mode",
				"Top.GameInfo.Size", "Top.GoalLabel", "Player.Pfp.Avatar", "Player.Health.HealthBar.Fill",
				"Player.Health.HealthBar.Trail", "Player.Health.HP.Cur", "Player.Health.Critical", "WeaponName",
				"KeyBar.BoardBtn.Keycap", "KeyBar.ReloadBtn.Keycap", "KeyBar.MeleeBtn.Keycap", "Controls.EmoteBtn.Keycap",
				"Controls.SettingsBtn.Keycap", "Controls.SlideBtn.Keycap", "Controls.InspectBtn.Keycap", "Controls.LobbyKey",
				"GunSlots.Slot4.Ready", "GunSlots.Slot4.Lock", "KillFeed", "Minimap", "Crosshair", "ModeLabel", "Actions",
			} do
				t.expect(has(path)).toBe(true)
			end
			for team = 1, 2 do
				for index = 1, 5 do
					local name = (if team == 1 then "Ally" else "Enemy") .. index
					local base = "Top." .. (if team == 1 then "Ally" else "Enemy") .. "." .. name
					for _, part in { ".Splat.Ink", ".Splat.Shine", ".Splat.Well.Avatar", ".Splat.Well.X", ".HP.Fill", ".HP.Trail", ".Rank", ".Kills" } do
						t.expect(has(base .. part)).toBe(true)
					end
				end
			end
			for index = 1, 4 do
				t.expect(has("GunSlots.Slot" .. index .. ".FillClip.FillArt")).toBe(true)
				t.expect(has("GunSlots.Slot" .. index .. ".Render")).toBe(true)
			end
			for _, gone in { "Abilities", "WeaponPanel", "HealthBar", "Loadout", "Top.TopBar", "Top.Roster" } do
				t.expect(has(gone)).toBe(false)
			end
		end)

		t.it("at 1920 x 1080 the moved live parts clear the new ones (kill feed under the roster, map above the plate)", function()
			local gui = template()
			if gui == nil then
				t.fail("no GameplayNew template")
				return
			end
			local screen = gui:FindFirstChild("Screen") :: Instance
			local function r(path: string): Rect
				local node: Instance = screen
				for name in string.gmatch(path, "[^%.]+") do
					node = node:FindFirstChild(name) :: Instance
				end
				return rectOf(node, screen)
			end
			local feed, map, player, slots = r("KillFeed"), r("Minimap"), r("Player"), r("GunSlots")
			local enemy5, controls, lobby, inspect = r("Top.Enemy.Enemy5"), r("Controls"), r("Controls.LobbyKey"), r("Controls.InspectBtn")
			t.expect(feed.y).toBeGreaterThan(enemy5.y + enemy5.h - 1) -- under the pink cards
			t.expect(feed.y + 4 * 56).toBeLessThan(controls.y + 1) -- four rows clear the key column
			t.expect(overlaps(map, player)).toBe(false)
			t.expect(map.y + map.h).toBeLessThan(player.y + 1)
			t.expect(lobby.y).toBeGreaterThan(inspect.y + inspect.h - 1) -- the Lobby row under Inspect
			t.expect(lobby.y + lobby.h).toBeLessThan(r("WeaponName").y)
			t.expect(math.abs(lobby.x + lobby.w - 1890)).toBeLessThan(1.5)
			t.expect(r("Top.GoalLabel").y).toBeGreaterThan(r("Top.GameInfo").y + r("Top.GameInfo").h - 1)
			t.expect(overlaps(slots, r("KeyBar"))).toBe(false)
			-- every card sits on the same row (C2)
			local y0 = r("Top.Ally.Ally1").y
			for team = 1, 2 do
				for index = 1, 5 do
					local name = (if team == 1 then "Ally" else "Enemy")
					t.expect(math.abs(r("Top." .. name .. "." .. name .. index).y - y0)).toBeLessThan(0.6)
				end
			end
		end)

		t.it("draws the round: scores (viewer's team left), clock, TDM 5v5, cards by team rank, health, slots and keys", function()
			local host = Instance.new("Folder")
			local gui = copy(host)
			if gui == nil then
				t.fail("no GameplayNew template")
				return
			end
			local store = world(4)
			local hud = GameplayNew.new({ Gui = gui, Store = store }) :: any
			t.expect(hud).never.toBeNil()
			for step = 1, 40 do
				hud:Step(frame(step / 60), INFO)
			end
			local view = hud:Inspect()
			t.expect(view.Design).toBe("GameplayNew")
			t.expect(view.Score[1]).toBe(92)
			t.expect(view.Score[2]).toBe(77)
			t.expect(view.Time).toBe("2:06")
			t.expect(view.Mode).toBe("TDM")
			t.expect(view.Size).toBe("5v5")
			-- team 1 = ids 1, 3, 5, 7, 9 (kills 4, 17, 15, 13, 11): #1 is id 3, the viewer (4 kills) is last, #5
			t.expect(view.Cards.Ally1.Id).toBe(3)
			t.expect(view.Cards.Ally5.Id).toBe(1)
			t.expect(view.Cards.Ally5.Local).toBe(true)
			t.expect(view.Cards.Enemy1.Id).toBe(2) -- team 2: id 2 has 18 kills
			-- id 3 is splatted: its card greys
			t.expect(view.Cards.Ally1.Grey).toBeCloseTo(1, 1e-3)
			t.expect(view.Hp).toBeCloseTo(0.64, 1e-6)
			t.expect(view.Critical).toBe(false)
			t.expect(view.Slots.Held).toBe(2)
			t.expect(view.Slots.Weapons).toEqual({ "InkAK", "InkPistol", "InkGrenade" })
			t.expect(view.WeaponName).toBe(Catalog.weapon("InkPistol").Name)
			t.expect(view.Keys.ReloadBtn.Text).toBe(KeyHints.text("Reload", "KeyboardMouse"))
			t.expect(view.Keys.SettingsBtn.Text).toBe(KeyHints.text("Settings", "KeyboardMouse"))
			t.expect(view.Keys.BoardBtn.Text).toBe(KeyHints.text("Scoreboard", "KeyboardMouse"))
			-- under 30 %: CRITICAL HEALTH!
			store:ApplyAttribute(1, ATTR.HP, 50)
			for step = 41, 60 do
				hud:Step(frame(step / 60), INFO)
			end
			t.expect(hud:Inspect().Critical).toBe(true)
			-- the viewer's team moves to the left when they're on team 2
			store:ApplyAttribute(1, ATTR.TeamId, 2)
			hud:Step(frame(61 / 60), INFO)
			t.expect(hud:Inspect().Score[1]).toBe(77)
			-- touch: the slots move to the bottom-centre row, the special slot and the weapon name hide
			hud:Step(frame(62 / 60, "Touch"), INFO)
			local slots = gui:FindFirstChild("Screen") and (gui :: any).Screen.GunSlots
			t.expect(slots.Slot4.Visible).toBe(false)
			t.expect((gui :: any).Screen.WeaponName.Visible).toBe(false)
			-- the open map: the plate and the slots step aside
			hud:Step(frame(63 / 60), { Visible = true, MapOpen = true, BoardOpen = false })
			t.expect((gui :: any).Screen.Player.Visible).toBe(false)
			t.expect(slots.Visible).toBe(false)
			hud:Destroy()
			host:Destroy()
		end)

		t.it("the special slot: charge, the live 5 s lock with its seconds, READY", function()
			local host = Instance.new("Folder")
			local gui = copy(host)
			if gui == nil then
				t.fail("no GameplayNew template")
				return
			end
			local store = world(4)
			local hud = GameplayNew.new({ Gui = gui, Store = store }) :: any
			store:ApplyAttribute(1, ATTR.SpecialLockedUntil, Workspace:GetServerTimeNow() + 3.2)
			hud:Step(frame(1), INFO)
			local slot4 = (gui :: any).Screen.GunSlots.Slot4
			t.expect(slot4.Lock.Visible).toBe(true)
			t.expect(slot4.Lock.Text).toBe("4")
			t.expect(slot4.Ready.Visible).toBe(false)
			store:ApplyAttribute(1, ATTR.SpecialLockedUntil, 0)
			store:ApplyAttribute(1, ATTR.SpecialCharge, 1)
			store:ApplyAttribute(1, ATTR.SpecialReady, true)
			hud:Step(frame(2), INFO)
			t.expect(slot4.Lock.Visible).toBe(false)
			t.expect(slot4.Ready.Visible).toBe(true)
			hud:Destroy()
			host:Destroy()
		end)

		t.it("binds nothing on a template without the Figma parts (the parked V1 HUD)", function()
			local gui = Instance.new("ScreenGui")
			local screen = Instance.new("Frame")
			screen.Name = "Screen"
			screen.Parent = gui
			t.expect(GameplayNew.new({ Gui = gui, Store = Store.new() })).toBeNil()
			gui:Destroy()
		end)

		t.it("pure helpers: short mode names, team sizes, health colours, cooldown sweeps, card keys", function()
			t.expect(GameplayNew.shortMode("TeamDeathmatch", "Team Deathmatch")).toBe("TDM")
			t.expect(GameplayNew.shortMode(nil, "Capture The Flag")).toBe("CTF")
			t.expect(GameplayNew.shortMode("TurfWar", "Turf War")).toBe("TURF")
			t.expect(GameplayNew.teamSize(5, 4)).toBe("5v4")
			t.expect(GameplayNew.healthColor(1)).toEqual(Color3.fromRGB(174, 238, 34))
			t.expect(GameplayNew.healthColor(0.9)).toEqual(Color3.fromRGB(174, 238, 34))
			t.expect(GameplayNew.healthColor(0)).toEqual(Color3.fromRGB(226, 40, 66))
			t.expect(GameplayNew.sweep(0.45, 0.9)).toBeCloseTo(0.5, 1e-6)
			t.expect(GameplayNew.sweep(0, 0.9)).toBe(0)
			t.expect(GameplayNew.sweep(nil, nil)).toBe(0)
			t.expect(GameplayNew.cardKey("Ally1")).toBe("Card5")
			t.expect(GameplayNew.cardKey("Enemy5")).toBe("Card10")
		end)
	end)
end
