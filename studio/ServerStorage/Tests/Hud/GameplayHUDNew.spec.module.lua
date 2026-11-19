--!strict
-- Hud/GameplayHUDNew (2026-10-16; reference/gameplay_hud_new/PLAN.md, build/lead/CHANGES.md) — the user's Figma
-- GameplayHUDNew match HUD (965:1066) on the GameplayHUDScreen template and MatchHud.Screens.GameplayHUDNew drawing a fake
-- 5 v 5 round on a detached, script-free copy (the place is only read): the parts, the live parts kept, the 1080p layout,
-- the roster by team rank in the team inks, the held gun (110 vs 100, right edge fixed) with its name in its tier, the
-- 10 s cooldowns from SpecialLockedUntil / GrenadeLockedUntil, refused presses, Z SOON, the coin feed, the Points splat,
-- Leading!, every button and the pure helpers. The template is the live StarterGui.UI.GameplayHUDScreen while it says
-- Layout = "GameplayHUDNew" with no Design, else the parked StarterGui.UI.Drafts.GameplayHUDScreen_HUDNew.
-- (2026-10-19, reference/gameplay_hud_trythis/build/lead/CHANGES.md) "GameplayHUDNew on the Trythis template": the
-- Design = "Trythis" template (live after the swap, else Drafts.GameplayHUDScreen_Trythis) with a fake 10 v 10 round.
-- (2026-10-19, reference/gameplay_hud_trythis/build/weapons/specs_NOTES.md) the gun row checks take either row: the
-- plates where GunSlots has no SlotStyle (unchanged), the WeaponSlots cards where it says SlotStyle = "Cards" (the cards'
-- own spec is Hud/GameplayHUDCards). (2026-10-19, the user's fixes) the Trythis roster rows' RosterScale (rosterScale).
-- (2026-10-21, reference/final_gameplay_hud/build/specs/CHANGES.md) once the Final template (Design = "Final") is live,
-- the Trythis cases test the parked Drafts.GameplayHUDScreen_TrythisCards (the rollback); the Final template's own spec
-- is Hud/FinalHud.
-- (2026-10-28, reference/final_gameplay_hud/build/cleanup) the parked HUDNew / Trythis / GameplayNew templates are
-- gone: the "GameplayHUDNew" cases run on the live template (Layout = "GameplayHUDNew", Design = "Final"), the ones that
-- only drew the HUDNew design's own parts and every Trythis-template case went with them (the Trythis pure helpers
-- stay: Final runs Trythis in its MapAndKeys mode).
-- (2026-10-28, old HUD cleanup stage 4: build/cleanup/strip/stage4/NOTES.md) GameplayHUDNew lost the old designs'
-- drawing (the HUDNew top, key rows and coin lines, the gun plates, the picture HP bar's crop, flagLine): the gun-row
-- cases check the card row only, the pure helpers lost theirs; + the map rule without the coin feed, and a template
-- without Design (the 10-16 HUDNew) binding safely.
-- (2026-10-29, old HUD cleanup stage 5: build/cleanup/strip/stage5/NOTES.md) Trythis lost its top bar (the clock, the
-- score pills and meter, the player cards, Leading!): its pure case keeps the round map's and the key hints' helpers;
-- + a Design = "Trythis" template binding safely (the map and the hints as on Final, the top bar and badges hidden).

local LogService = game:GetService("LogService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")

local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local Controllers = StarterPlayer.StarterPlayerScripts.Client.Controllers
local MatchHudFolder = Controllers.UIController.MatchHud
local HudNew = require(MatchHudFolder.Screens.GameplayHUDNew)
-- (2026-10-20, WeaponSlots) the card row's sizes (GameplayHUDNew.Cards: 144 / 115 since the x1.15) for its branches
local CARD_HELD, CARD_IDLE = 144, 115
do
	local module = MatchHudFolder.Screens.GameplayHUDNew:FindFirstChild("Cards")
	if module ~= nil and module:IsA("ModuleScript") then
		local ok, value = pcall(require, module)
		if ok and type(value) == "table" and type(value.HeldSize) == "number" and type(value.Idle) == "number" then
			CARD_HELD, CARD_IDLE = value.HeldSize, value.Idle
		end
	end
end
local Store = require(MatchHudFolder.Store)
local Ui = require(MatchHudFolder.Ui)
local GameplayScreen = require(MatchHudFolder.Screens.GameplayScreen) -- (2026-10-28) the no-Design case's map rule
local ScreenCloner = require(Controllers.UiScreens.ScreenCloner)
-- (2026-11-18) FinalV5 is live: this spec keeps testing the FinalV4 template, its parked rollback
-- Drafts.GameplayHUDScreen_FinalV4 (reference/gameplay_ui_build/CHANGES.md; the Hud/FinalV5* specs test FinalV5)
local function v4Hud(folder: Instance): Instance?
	local g = folder:FindFirstChild("GameplayHUDScreen")
	if g ~= nil and g:GetAttribute("Version") == "FinalV5" then
		local drafts = folder:FindFirstChild("Drafts")
		local parked = if drafts ~= nil then drafts:FindFirstChild("GameplayHUDScreen_FinalV4") else nil
		if parked ~= nil then
			return parked
		end
	end
	return g
end


local ATTR = Keys.CombatantAttributes
local LIME = Color3.fromHex("#a6f01a")
local MAGENTA = Color3.fromHex("#e02cd8")
local DW, DH = 1920, 1080

-- (2026-10-19) the GameplayHUDNew template. (2026-10-28, old HUD cleanup) the live one (Layout = "GameplayHUDNew"; it
-- says Design = "Final"): the parked HUDNew and Trythis templates are gone.
local function template(): ScreenGui?
	local folder = ScreenCloner.FindTemplates(ReplicatedStorage, StarterGui)
	local live = if folder ~= nil then v4Hud(folder) else nil
	if live ~= nil and live:IsA("ScreenGui") and live:GetAttribute("Layout") == "GameplayHUDNew" then
		return live
	end
	return nil
end

type Rect = { x: number, y: number, w: number, h: number }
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

-- 10 participants (5 v 5); the viewer is id 1 (team 1); id 3 (team 1) is splatted; scores 70 : 75
local function world(): any
	local store = Store.new()
	store:SetTeam(1, "Lime", LIME)
	store:SetTeam(2, "Magenta", MAGENTA)
	for id = 1, 10 do
		store:ApplyAttribute(id, ATTR.DisplayName, "P" .. id)
		store:ApplyAttribute(id, ATTR.TeamId, if id % 2 == 1 then 1 else 2)
		store:ApplyAttribute(id, ATTR.Kills, if id == 1 then 4 else 20 - id)
		store:ApplyAttribute(id, ATTR.HP, 200)
		store:ApplyAttribute(id, ATTR.MaxHP, 200)
	end
	store:ApplyAttribute(3, ATTR.Alive, false)
	store:SetPlayerAttribute(Keys.PlayerAttributes.CombatantId, 1)
	store:SetPlayerAttribute(Keys.PlayerAttributes.Deployed, true)
	for name, value in {
		[ATTR.HP] = 128,
		[ATTR.Ink] = 62,
		[ATTR.ActiveSlot] = 1,
		[ATTR.WeaponPrimary] = "InkShotgun",
		[ATTR.WeaponSecondary] = "InkPistol",
		[ATTR.WeaponUtility] = "InkGrenade",
		[ATTR.SpecialId] = "TidalSlam",
		[ATTR.SpecialReady] = true,
		[ATTR.SpecialCharge] = 1,
	} :: { [string]: any } do
		store:ApplyAttribute(1, name, value)
	end
	local now = Workspace:GetServerTimeNow()
	store:OnMatchState({ MatchId = "m1", Phase = "Playing", ModeId = "TeamDeathmatch", MapId = "TidewaterPlaza", MatchEndsAt = now + 8.4, Overtime = false, Data = { ScoreLimit = 100 } })
	store:OnScores({ MatchId = "m1", Hidden = false, Teams = { { Id = 1, Score = 70 }, { Id = 2, Score = 75 } }, Combatants = {} })
	return store
end

type Rig = { Host: Folder, Gui: ScreenGui, Root: Instance, Store: any, Hud: any, Calls: { string }, T: number, S0: number }
local function rig(): Rig?
	local source = template()
	if source == nil then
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
			return function(...)
				local parts = {}
				for _, v in { ... } do
					table.insert(parts, tostring(v))
				end
				table.insert(calls, name .. "(" .. table.concat(parts, ",") .. ")")
			end
		end,
	})
	local store = world()
	local hud = HudNew.new({ Gui = gui, Store = store, Actions = actions :: any })
	return { Host = host, Gui = gui, Root = gui:FindFirstChild("Screen") :: Instance, Store = store, Hud = hud, Calls = calls, T = 0, S0 = Workspace:GetServerTimeNow() }
end
local function step(r: Rig, n: number, device: string?, mapOpen: boolean?)
	for _ = 1, n do
		r.T += 1 / 60
		r.Hud:Step({ Dt = 1 / 60, Now = r.T, ServerNow = r.S0 + r.T, Device = device or "KeyboardMouse", Camera = Workspace.CurrentCamera }, { Visible = true, MapOpen = mapOpen == true, BoardOpen = false })
	end
end
local function done(r: Rig)
	r.Hud:Destroy()
	r.Host:Destroy()
end

return function(t: TestKit.Context)
	t.describe("GameplayHUDNew", function()
		t.it("the held gun is 110 (a card 144), the others 100 (a card 115; right edge fixed), its name in its tier; numbers / badges sit on top", function()
			local r = rig()
			if r == nil or r.Hud == nil then
				t.fail("no template / binder")
				return
			end
			-- (2026-10-19, WeaponSlots) a card row (GunSlots.SlotStyle = "Cards"): the held card is Cards.HeldSize (144) and
			-- the row's right edge is 545 of GunSlots' 553 design px; key badges instead of the number row. (2026-10-28, old
			-- HUD cleanup stage 4) the only gun row GameplayHUDNew draws now: the plates (110 / 100) went
			t.expect((r.Root :: any).GunSlots:GetAttribute("SlotStyle")).toBe("Cards")
			local held, idle = CARD_HELD, CARD_IDLE
			step(r, 40)
			local i = r.Hud:Inspect()
			t.expect(i.Slots.Held).toBe(1)
			t.expect(i.Slots.Sizes[1]).toBeCloseTo(held, 0.5)
			t.expect(i.Slots.Sizes[3]).toBeCloseTo(idle, 0.5)
			t.expect(i.Slots.Name).toBe("Ink Shotgun")
			t.expect(i.Slots.Tier).toBe("Rare")
			r.Store:ApplyAttribute(1, ATTR.ActiveSlot, 3)
			r.Store:ApplyAttribute(1, ATTR.WeaponUtility, "InkRPG")
			step(r, 40)
			i = r.Hud:Inspect()
			t.expect(i.Slots.Sizes[3]).toBeCloseTo(held, 0.5)
			t.expect(i.Slots.Sizes[1]).toBeCloseTo(idle, 0.5)
			t.expect(i.Slots.Name).toBe("Ink RPG")
			t.expect(i.Slots.Tier).toBe("Legendary")
			local root = r.Root :: any
			local s3 = root.GunSlots.Slot3
			-- the cards' right edge 545 / 553 design px of GunSlots, bottom on its bottom; each badge above its faces
			t.expect((s3.Position.X.Scale + s3.Size.X.Scale / 2) * 553).toBeCloseTo(545, 0.5)
			t.expect(s3.Position.Y.Scale + s3.Size.Y.Scale / 2).toBeCloseTo(1, 0.005)
			t.expect(s3.Badge.ZIndex > s3.Square.ZIndex and s3.Badge.ZIndex > s3.Held.ZIndex).toBe(true)
			-- the visible tier state only
			t.expect(root.GunSlots.WeaponName.Legendary.Visible).toBe(true)
			t.expect(root.GunSlots.WeaponName.Rare.Visible).toBe(false)
			-- (2026-10-16, user) the glow sits centred under the words, the text's width + the blur margin (once laid out)
			task.wait()
			step(r, 2)
			local state = root.GunSlots.WeaponName.Legendary
			local main = state.Text:FindFirstChild("Text") :: TextLabel
			local bar = state.Bar :: ImageLabel
			if state.AbsoluteSize.X > 1 and main.TextBounds.X > 0 then
				local textRight = main.AbsolutePosition.X + main.AbsoluteSize.X
				local textCentre = textRight - main.TextBounds.X / 2
				local barCentre = bar.AbsolutePosition.X + bar.AbsoluteSize.X / 2
				t.expect(math.abs(barCentre - textCentre) < 2).toBe(true)
				local pad = 16 * state.AbsoluteSize.Y / 29
				t.expect(math.abs(bar.AbsoluteSize.X - (main.TextBounds.X + 2 * pad)) < 2).toBe(true)
			end
			done(r)
		end)

		t.it("(playtest) at 2 fps the slots stay finite and settle; texts dimmed mid-fade come back to their authored look", function()
			local r = rig()
			if r == nil or r.Hud == nil then
				t.fail("no template / binder")
				return
			end
			local root = r.Root :: any
			-- a fade-in in progress: every text at 1 (UiScreens' transitions) when the first Step runs
			for _, d in root:GetDescendants() do
				if d:IsA("TextLabel") then
					d.TextTransparency = 1
				end
			end
			r.Store:ApplyAttribute(1, ATTR.ActiveSlot, 2)
			for _ = 1, 20 do
				r.T += 0.5
				r.Hud:Step({ Dt = 0.5, Now = r.T, ServerNow = r.S0 + r.T, Device = "KeyboardMouse", Camera = Workspace.CurrentCamera }, { Visible = true, MapOpen = false, BoardOpen = false })
			end
			local i = r.Hud:Inspect()
			for index = 1, 3 do
				t.expect(i.Slots.Sizes[index] == i.Slots.Sizes[index]).toBe(true)
			end
			t.expect(i.Slots.Sizes[2]).toBeCloseTo(CARD_HELD, 0.5) -- (2026-10-19) a card: Cards.HeldSize (2026-10-28: no plates)
			local slot = root.GunSlots.Slot2
			t.expect(math.abs(slot.Position.X.Scale) < 2 and math.abs(slot.Size.X.Scale) < 2).toBe(true)
			local key = root.Abilities.AbilityX.Key
			local label = if key:IsA("TextLabel") then key else key:FindFirstChild("Text")
			t.expect(label.TextTransparency).toBe(0)
			done(r)
		end)

		t.it("10 s cooldowns from the ServerTime attributes; a press while cooling or on Z (SOON) is refused", function()
			local r = rig()
			if r == nil or r.Hud == nil then
				t.fail("no template / binder")
				return
			end
			step(r, 10)
			local i = r.Hud:Inspect()
			t.expect(i.Abilities.X.Locked).toBe(false)
			t.expect(i.Abilities.X.Tier).toBe("Rare")
			t.expect(i.Abilities.G.Item).toBe("InkGrenade")
			t.expect(i.Abilities.Z.Soon).toBe(true)
			t.expect(i.Abilities.Z.Count).toBe("SOON")
			-- ready: a click uses it
			local root = r.Root :: any
			Ui.Fx.Activate(root.Abilities.AbilityX)
			Ui.Fx.Activate(root.Abilities.AbilityG)
			Ui.Fx.Activate(root.Abilities.AbilityZ)
			task.wait()
			t.expect(table.find(r.Calls, "Special()") ~= nil).toBe(true)
			t.expect(table.find(r.Calls, "Grenade()") ~= nil).toBe(true)
			-- used: 10 s on X, 6 s left on G
			r.Store:ApplyAttribute(1, ATTR.SpecialLockedUntil, r.S0 + r.T + 10)
			r.Store:ApplyAttribute(1, "GrenadeLockedUntil", r.S0 + r.T + 6)
			step(r, 15)
			i = r.Hud:Inspect()
			t.expect(i.Abilities.X.Locked).toBe(true)
			t.expect(i.Abilities.X.Count).toBe("10")
			-- (2026-11-03, weapon balance) a special with its own Cooldown (BalanceConfig: the Slam's) is the X slot's total
			local slamTotal = (require(ReplicatedStorage.Shared.Config.SpecialConfig) :: any).Specials.TidalSlam.Cooldown or 10
			t.expect(i.Abilities.X.Level).toBeCloseTo(9.75 / slamTotal, 0.03)
			t.expect(i.Abilities.G.Count).toBe("6")
			t.expect(i.Abilities.G.Level).toBeCloseTo(0.575, 0.03)
			table.clear(r.Calls)
			Ui.Fx.Activate(root.Abilities.AbilityX)
			task.wait()
			t.expect(#r.Calls).toBe(0) -- refused: nothing fires
			step(r, 60 * 7)
			i = r.Hud:Inspect()
			t.expect(i.Abilities.G.Locked).toBe(false)
			t.expect(i.Abilities.X.Count).toBe("3")
			done(r)
		end)

		t.it("(user) the HP bar is Figma's 1042:600 in the old bar's box: native pills, the fill shrinks with its round end", function()
			local gui = template()
			if gui == nil then
				t.fail("no GameplayHUDNew template")
				return
			end
			local screen = gui:FindFirstChild("Screen") :: Instance
			local track = Ui.find(screen, "Player.Track") :: GuiObject
			local fill = Ui.find(screen, "Player.Fill") :: GuiObject
			local bar = rectOf(track, screen)
			-- (fix 8) in the old picture bar's box: 400 x 50 at (14, 971) with the 2.5 px outline, so the pill is 395 x 45
			for key, want in { x = 16.5, y = 973.5, w = 395, h = 45 } do
				t.expect((bar :: any)[key]).toBeCloseTo(want, 0.6)
			end
			local outline = track:FindFirstChildOfClass("UIStroke") :: UIStroke
			t.expect(outline:GetAttribute("BaseThickness")).toBe(2.5)
			t.expect(bar.x - 2.5).toBeCloseTo(14, 0.6)
			t.expect(bar.w + 5).toBeCloseTo(400, 0.6)
			for _, part in { track, fill, Ui.find(screen, "Player.Trail") :: GuiObject } do
				t.expect(part:IsA("Frame")).toBe(true)
				local corner = part:FindFirstChildOfClass("UICorner")
				t.expect(corner ~= nil and corner.CornerRadius.Scale).toBe(0.5)
			end
			local paint = fill:FindFirstChildOfClass("UIGradient") :: UIGradient
			t.expect(paint.Rotation).toBe(90)
			t.expect(paint.Color.Keypoints[1].Value:ToHex()).toBe("dafa19")
			t.expect(paint.Color.Keypoints[2].Value:ToHex()).toBe("6af105")
			local rim = fill:FindFirstChildOfClass("UIStroke") :: UIStroke
			t.expect(rim.BorderStrokePosition).toBe(Enum.BorderStrokePosition.Inner)
			t.expect(rim.Transparency).toBeCloseTo(0.6, 0.001)
			t.expect((track:FindFirstChildOfClass("UIStroke") :: UIStroke).BorderStrokePosition).toBe(Enum.BorderStrokePosition.Outer)
			local top, bottom = HudNew.fillColors(1)
			t.expect(top:ToHex()).toBe("dafa19")
			t.expect(bottom:ToHex()).toBe("6af105")
			local lowTop = HudNew.fillColors(0.1)
			t.expect(lowTop.R > lowTop.G).toBe(true) -- red at 10 %

			local r = rig()
			if r == nil or r.Hud == nil then
				t.fail("no template / binder")
				return
			end
			step(r, 90)
			r.Store:ApplyAttribute(1, ATTR.HP, 100)
			step(r, 3)
			local i = r.Hud:Inspect()
			t.expect(i.Hp.Native).toBe(true)
			t.expect(i.Hp.Width).toBeCloseTo(0.5, 0.001)
			local root = r.Root :: any
			local liveFill, liveTrack = root.Player.Fill, root.Player.Track
			local function left(g: GuiObject): number
				return g.Position.X.Scale - g.Size.X.Scale * g.AnchorPoint.X
			end
			t.expect(left(liveFill)).toBeCloseTo(left(liveTrack), 1e-4) -- shrinks toward its left end
			t.expect(liveFill:FindFirstChildOfClass("UICorner").CornerRadius.Scale).toBe(0.5) -- the round end stays
			local halfTop = HudNew.fillColors(0.5)
			t.expect((liveFill:FindFirstChildOfClass("UIGradient") :: UIGradient).Color.Keypoints[1].Value:ToHex()).toBe(halfTop:ToHex())
			t.expect(root.Player.Trail.Size.X.Scale > liveFill.Size.X.Scale).toBe(true) -- the hit trail drains after
			done(r)
		end)

		t.it("leaves nothing behind", function()
			local r = rig()
			if r == nil or r.Hud == nil then
				t.fail("no template / binder")
				return
			end
			step(r, 20)
			r.Hud:OnReward({ { Kind = "Splat", Amount = 5 } }, r.T)
			r.Store:OnScores({ MatchId = "m1", Hidden = false, Teams = { { Id = 1, Score = 80 }, { Id = 2, Score = 75 } }, Combatants = {} })
			step(r, 2)
			r.Hud:Destroy()
			local left = 0
			for _, d in r.Gui:GetDescendants() do
				if d:GetAttribute("HudNewRuntime") then
					left += 1
				end
			end
			t.expect(left).toBe(0)
			r.Host:Destroy()
		end)

		-- (2026-10-28, old HUD cleanup stage 4) the map rule: GameplayHUDNew used to show the coin feed every frame the map
		-- was closed, and Final.Coins hid it again in the same Step (two writes a frame, finding 4); now nothing shows it
		t.it("(2026-10-28) the open map hides the HP bar, gun row, abilities, version and kill feed; the coin feed stays hidden, never written", function()
			local r = rig()
			if r == nil or r.Hud == nil then
				t.fail("no template / binder")
				return
			end
			local root = r.Root :: any
			local feed = root:FindFirstChild("CoinFeed") :: GuiObject?
			if feed == nil then
				t.fail("no Screen.CoinFeed on the template")
				done(r)
				return
			end
			local writes = 0
			local watch = feed:GetPropertyChangedSignal("Visible"):Connect(function()
				writes += 1
			end)
			local function shown(): string
				local out = {}
				-- (2026-11-09) GameplayShowcase: the Server Status row is the version line of a template that has it
				local line = if root:FindFirstChild("ServerStatus") ~= nil then "ServerStatus" else "Version"
				for _, name in { "Player", "GunSlots", "Abilities", line, "KillFeed" } do
					table.insert(out, (if name == line then "Version" else name) .. " " .. tostring(root[name].Visible))
				end
				return table.concat(out, ", ")
			end
			step(r, 30)
			t.expect(feed.Visible).toBe(false)
			t.expect(shown()).toBe("Player true, GunSlots true, Abilities true, Version true, KillFeed true")
			step(r, 30, nil, true)
			t.expect(feed.Visible).toBe(false)
			t.expect(shown()).toBe("Player false, GunSlots false, Abilities false, Version false, KillFeed false")
			step(r, 30)
			t.expect(feed.Visible).toBe(false)
			t.expect(shown()).toBe("Player true, GunSlots true, Abilities true, Version true, KillFeed true")
			watch:Disconnect()
			t.expect(writes).toBe(0)
			done(r)
		end)

		-- (2026-10-28, old HUD cleanup stage 4) an old template (they are .rbxm backups now) still binds without an error and
		-- shows nothing half-drawn: a copy of the live template made to look like the 10-16 HUDNew one (no Design; its top:
		-- Top.Score / Ally / Enemy, the AllyPoints / EnemyPoints splats, Leading; its key rows; the coin lines; a gun row
		-- without SlotStyle, as the plates had), stepped beside GameplayScreen as MatchHud does (its map rule shows Top and
		-- the KeyBar again). The copy's Final parts and Trythis hints stay as drawn: no binder takes them without a Design
		t.it("(2026-10-28) a template without Design (the 10-16 HUDNew) binds safely: what nothing draws any more stays hidden; the HP bar, abilities and version work", function()
			local source = template()
			if source == nil then
				t.fail("no template")
				return
			end
			local host = Instance.new("Folder")
			local gui = ScreenCloner.CloneScreen(source, host) :: ScreenGui
			gui:SetAttribute("Design", nil)
			local root = gui:FindFirstChild("Screen") :: Instance
			-- (2026-11-09) an old template has no Server Status row: its version line works
			if root:FindFirstChild("ServerStatus") ~= nil then
				(root :: any).ServerStatus:Destroy()
			end
			-- the HUDNew parts (a Frame per missing name; the template's own KeyBar.BoardBtn and CoinFeed are reused)
			local old = { "Top.Score", "Top.Ally", "Top.Enemy", "AllyPoints", "EnemyPoints", "Leading", "CoinFeed.Line1", "CoinFeed.Line2" }
			for _, row in { "BoardBtn", "MeleeBtn", "EmoteBtn", "MenuBtn" } do
				table.insert(old, "KeyBar." .. row)
			end
			for _, path in old do
				local parent: Instance = root
				for _, name in string.split(path, ".") do
					local found = parent:FindFirstChild(name)
					if found == nil then
						local made = Instance.new("Frame")
						made.Name = name
						made.BackgroundTransparency = 1
						made.Parent = parent
						found = made
					end
					parent = found :: Instance
				end
				(parent :: GuiObject).Visible = true
			end
			local slots = root:FindFirstChild("GunSlots") :: GuiObject
			slots:SetAttribute("SlotStyle", nil)
			local store = world()
			local warnings: { string } = {}
			local listen = LogService.MessageOut:Connect(function(message: string, kind: Enum.MessageType)
				if (kind == Enum.MessageType.MessageWarning or kind == Enum.MessageType.MessageError) and string.find(message, "[GameplayHUDNew", 1, true) ~= nil then
					table.insert(warnings, message)
				end
			end)
			local screen = GameplayScreen.new({ Gui = gui, Store = store })
			local hud = HudNew.new({ Gui = gui, Store = store, Actions = {} })
			t.expect(hud ~= nil).toBe(true)
			if hud == nil then
				listen:Disconnect()
				screen:Destroy()
				host:Destroy()
				return
			end
			local now, s0 = 0, Workspace:GetServerTimeNow()
			local function run(n: number, mapOpen: boolean)
				screen:SetMapOpen(mapOpen)
				for _ = 1, n do
					now += 1 / 60
					local frame = { Dt = 1 / 60, Now = now, ServerNow = s0 + now, Device = "KeyboardMouse", Camera = Workspace.CurrentCamera }
					screen:Step(frame)
					hud:Step(frame, { Visible = true, MapOpen = mapOpen, BoardOpen = false })
				end
			end
			-- the old parts on screen (itself and every holder up to Screen shown)
			local function showing(): { string }
				local out = {}
				for _, list in { old, { "CoinFeed", "GunSlots", "ModeLabel" } } do
					for _, path in list do
						local node: Instance? = Ui.find(root, path)
						while node ~= nil and node ~= root and not (node:IsA("GuiObject") and not (node :: GuiObject).Visible) do
							node = node.Parent
						end
						if node == root then
							table.insert(out, path)
						end
					end
				end
				return out
			end
			run(30, false)
			local i = hud:Inspect()
			t.expect(i.Design).toBe("GameplayHUDNew")
			t.expect(i.Trythis == nil and i.Final == nil).toBe(true)
			t.expect(i.SlotStyle).toBeNil()
			t.expect(i.SlotCount).toBe(0)
			t.expect(table.concat(showing(), ", ")).toBe("")
			-- the coins reach no one: nothing is made in the coin feed
			local before = #(root:FindFirstChild("CoinFeed") :: Instance):GetDescendants()
			hud:OnReward({ { Kind = "Splat", Amount = 5 }, { Kind = "Headshot", Amount = 3 } }, now)
			run(10, false)
			t.expect(#(root:FindFirstChild("CoinFeed") :: Instance):GetDescendants()).toBe(before)
			-- the big map and back (GameplayScreen shows Top and the KeyBar again, nothing in them)
			run(20, true)
			t.expect((root :: any).Player.Visible).toBe(false)
			run(20, false)
			t.expect((root :: any).Player.Visible).toBe(true)
			t.expect((root :: any).Top.Visible).toBe(true)
			t.expect(table.concat(showing(), ", ")).toBe("")
			-- the live parts: the HP bar (the pills), the abilities, the version line
			i = hud:Inspect()
			t.expect(i.Hp.Native).toBe(true)
			t.expect(i.Hp.Width).toBeCloseTo(128 / 200 * (Ui.find(root, "Player.Track") :: GuiObject).Size.X.Scale, 1e-4)
			t.expect(i.Abilities.X.Tier).toBe("Rare")
			t.expect(i.Abilities.Z.Soon).toBe(true)
			t.expect(type(i.Version) == "string" and string.sub(i.Version, 1, 1) == "v").toBe(true)
			hud:Destroy()
			screen:Destroy()
			task.wait()
			task.wait()
			listen:Disconnect()
			t.expect(table.concat(warnings, " | ")).toBe("")
			local left = 0
			for _, d in gui:GetDescendants() do
				if d:GetAttribute("HudNewRuntime") then
					left += 1
				end
			end
			t.expect(left).toBe(0)
			host:Destroy()
		end)

		-- (2026-10-29, old HUD cleanup stage 5) a Design = "Trythis" template (TrythisCards / TrythisPlates are
		-- .rbxm backups now) still binds without an error and shows nothing half-drawn: a copy of the live template made
		-- to look like one (Design = "Trythis"; its top bar's Top.TimerPill / AllyScore / EnemyScore / Meter / Tick /
		-- Ally / Enemy and the Leading / LeadingR badges, as visible Frames), stepped beside GameplayScreen as MatchHud
		-- does (its map rule shows Top again). Trythis binds the round map and the 4 key hints as on Final. The copy's
		-- Final parts stay as drawn: no Final binder without Design = "Final"
		t.it("(2026-10-29) a Design = \"Trythis\" template binds safely: the round map and the 4 key hints as on Final; its top bar and Leading! badges stay hidden", function()
			local source = template()
			if source == nil then
				t.fail("no template")
				return
			end
			local host = Instance.new("Folder")
			local gui = ScreenCloner.CloneScreen(source, host) :: ScreenGui
			gui:SetAttribute("Design", "Trythis")
			local root = gui:FindFirstChild("Screen") :: Instance
			-- (2026-11-10, weapon inspect) a Trythis-era template has no Inspect pill and no LastPill switch: its row ends in
			-- L Lobby, shown (a template without the Inspect pill keeps today's row)
			local oldBar = root:FindFirstChild("KeyBar") :: Instance
			oldBar:SetAttribute("LastPill", nil)
			if oldBar:FindFirstChild("InspectBtn") ~= nil then
				(oldBar :: any).InspectBtn:Destroy()
			end
			if oldBar:FindFirstChild("LobbyBtn") ~= nil then
				(oldBar :: any).LobbyBtn.Visible = true
			end
			-- the Trythis top bar's parts and its badges (a Frame per missing name)
			local old = { "Top.TimerPill", "Top.AllyScore", "Top.EnemyScore", "Top.Meter", "Top.Tick", "Top.Ally", "Top.Enemy", "Leading", "LeadingR" }
			for _, path in old do
				local parent: Instance = root
				for _, name in string.split(path, ".") do
					local found = parent:FindFirstChild(name)
					if found == nil then
						local made = Instance.new("Frame")
						made.Name = name
						made.BackgroundTransparency = 1
						made.Parent = parent
						found = made
					end
					parent = found :: Instance
				end
				(parent :: GuiObject).Visible = true
			end
			local store = world()
			local calls: { string } = {}
			local actions: { [string]: any } = {}
			for _, name in { "Settings", "Board", "Grenade", "Lobby" } do
				actions[name] = function()
					table.insert(calls, name)
				end
			end
			local warnings: { string } = {}
			local listen = LogService.MessageOut:Connect(function(message: string, kind: Enum.MessageType)
				if (kind == Enum.MessageType.MessageWarning or kind == Enum.MessageType.MessageError) and string.find(message, "[GameplayHUDNew", 1, true) ~= nil then
					table.insert(warnings, message)
				end
			end)
			local screen = GameplayScreen.new({ Gui = gui, Store = store })
			local hud = HudNew.new({ Gui = gui, Store = store, Actions = actions })
			t.expect(hud ~= nil).toBe(true)
			if hud == nil then
				listen:Disconnect()
				screen:Destroy()
				host:Destroy()
				return
			end
			local now, s0 = 0, Workspace:GetServerTimeNow()
			local function run(n: number, mapOpen: boolean)
				screen:SetMapOpen(mapOpen)
				for _ = 1, n do
					now += 1 / 60
					local frame = { Dt = 1 / 60, Now = now, ServerNow = s0 + now, Device = "KeyboardMouse", Camera = Workspace.CurrentCamera }
					screen:Step(frame)
					hud:Step(frame, { Visible = true, MapOpen = mapOpen, BoardOpen = false })
				end
			end
			-- the parts on screen (itself and every holder up to Screen shown)
			local function showing(list: { string }): string
				local out = {}
				for _, path in list do
					local node: Instance? = Ui.find(root, path)
					while node ~= nil and node ~= root and not (node:IsA("GuiObject") and not (node :: GuiObject).Visible) do
						node = node.Parent
					end
					if node == root then
						table.insert(out, path)
					end
				end
				return table.concat(out, ", ")
			end
			local hints = { "KeyBar.SettingsBtn", "KeyBar.BoardBtn", "KeyBar.GrenadeBtn", "KeyBar.LobbyBtn" }
			run(60, false)
			local i = hud:Inspect()
			t.expect(i.Design).toBe("Trythis")
			t.expect(i.Final).toBeNil()
			local tr = i.Trythis
			t.expect(tr ~= nil).toBe(true)
			if tr ~= nil then
				t.expect(tr.HintCount).toBe(4)
				t.expect(tr.MapRound).toBe(true)
				t.expect(tr.CardCount).toBe(0)
				t.expect(tr.BadgeCount).toBe(0)
				t.expect(tr.Time).toBeNil() -- no clock
			end
			t.expect(showing(old)).toBe("")
			t.expect(showing({ "CoinFeed", "ModeLabel" })).toBe("")
			-- the round map and the hints are drawn (their own Visible: the KeyBar's is GameplayScreen's)
			local map = Ui.find(root, "Minimap") :: GuiObject
			t.expect(map.Visible).toBe(true)
			for _, path in hints do
				t.expect(path .. " " .. tostring((Ui.find(root, path) :: GuiObject).Visible)).toBe(path .. " true")
			end
			-- the hints still fire
			for _, path in hints do
				Ui.Fx.Activate(Ui.find(root, path) :: GuiButton)
			end
			task.wait()
			t.expect(table.concat(calls, " ")).toBe("Settings Board Grenade Lobby")
			-- the big map and back: the circle flies off and comes home; GameplayScreen shows Top again, nothing in it
			local home = map.Position
			run(40, true)
			t.expect(map.Visible).toBe(false)
			t.expect(showing(old)).toBe("")
			run(60, false)
			t.expect(map.Visible).toBe(true)
			t.expect(map.Position.X.Scale).toBeCloseTo(home.X.Scale, 0.001)
			t.expect((root :: any).Top.Visible).toBe(true)
			t.expect(showing(old)).toBe("")
			hud:Destroy()
			screen:Destroy()
			task.wait()
			task.wait()
			listen:Disconnect()
			t.expect(table.concat(warnings, " | ")).toBe("")
			local left = 0
			for _, d in gui:GetDescendants() do
				if d:GetAttribute("HudNewRuntime") then
					left += 1
				end
			end
			t.expect(left).toBe(0)
			host:Destroy()
		end)

		t.it("(user) the incoming-damage arc is painted in the shooting enemy's team ink, its gloss stays white", function()
			local source = template()
			if source == nil then
				t.fail("no template")
				return
			end
			local DamageArcs = require(MatchHudFolder.Screens.DamageArcs) :: any
			local host = Instance.new("Folder")
			local gui = ScreenCloner.CloneScreen(source, host) :: ScreenGui
			local indicator = Ui.image(gui:FindFirstChild("Screen"), "IncomingShot.Indicator") :: ImageLabel
			local stage = Instance.new("Frame")
			stage.Size = UDim2.fromOffset(1920, 1080)
			stage.Parent = host
			local overlay = DamageArcs.new(stage, { Indicator = indicator })
			local view = Instance.new("Camera")
			view.CFrame = CFrame.lookAt(Vector3.zero, Vector3.new(0, 0, -1))
			t.expect(overlay:Inspect().Tinted).toBe(true)
			for _, ink in { Color3.fromHex("#2f5bff"), Color3.fromHex("#ff8a14") } do
				overlay:OnDamage(4, Vector3.new(0, 0, -20), ink, 40, 1)
				overlay:Step({ Now = 1, Dt = 1 / 60, Camera = view, Origin = Vector3.zero })
				overlay:Step({ Now = 1.05, Dt = 1 / 60, Camera = view, Origin = Vector3.zero })
				t.expect(overlay:Inspect().Arcs[1].Tint).toBe(ink:ToHex())
			end
			local shine: ImageLabel? = nil
			for _, d in stage:GetDescendants() do
				if d:IsA("ImageLabel") and d.Name == "Shine" then
					shine = d
				end
			end
			t.expect(shine ~= nil).toBe(true)
			t.expect((shine :: ImageLabel).ImageColor3:ToHex()).toBe("ffffff")
			overlay:Destroy()
			host:Destroy()
		end)

		t.it("pure helpers: tiers, liquid level, a name's glow box", function()
			t.expect(HudNew.tierOf("InkAK")).toBe("Common")
			t.expect(HudNew.tierOf("InkBurstRifle")).toBe("Uncommon")
			t.expect(HudNew.tierOf("InkShotgun")).toBe("Rare")
			t.expect(HudNew.tierOf("InkSniper")).toBe("Epic")
			t.expect(HudNew.tierOf("InkRPG")).toBe("Legendary")
			t.expect(HudNew.tierOf("InkTempest")).toBe("Epic")
			t.expect(HudNew.tierOf(nil)).toBe("Common")
			t.expect(HudNew.liquidLevel(5, 10)).toBeCloseTo(0.5, 0.001)
			t.expect(HudNew.liquidLevel(-1, 10)).toBe(0)
			t.expect(HudNew.liquidLevel(nil, 10)).toBe(0)
			-- (2026-10-16) a name's glow: the text's width + 16 design px a side, centred on the words
			local gx, gw = HudNew.glowBox(100, 50, 0, 200, 1)
			t.expect(gx).toBeCloseTo(0.625, 1e-6)
			t.expect(gw).toBeCloseTo(0.41, 1e-6)
			local hx, hw = HudNew.glowBox(1021, 88, 753, 350, 0.5)
			t.expect(hx).toBeCloseTo((1065 - 753) / 350, 1e-6)
			t.expect(hw).toBeCloseTo((88 + 16) / 350, 1e-6)
			-- (2026-10-28, old HUD cleanup stage 4) slotLayout, cropSequence, rosterSlots, leadSpot, coinText and flagLine
			-- went with the plates, the picture HP bar, the HUDNew roster / Leading!, its coin lines and its call-outs
			for _, gone in { "slotLayout", "cropSequence", "rosterSlots", "leadSpot", "coinText", "flagLine" } do
				t.expect((HudNew :: any)[gone]).toBeNil()
			end
		end)
	end)

	-- (2026-10-19, reference/gameplay_hud_trythis/build/lead/CHANGES.md) GameplayHUDNew.Trythis. (2026-10-28) only its pure
	-- helpers: the Trythis template is gone (Final runs Trythis in its MapAndKeys mode: Hud/FinalHud). (2026-10-29, old
	-- HUD cleanup stage 5) the top bar's helpers and numbers went with it: the round map's and the key hints' stay
	t.describe("GameplayHUDNew.Trythis (pure)", function()
		t.it("pure helpers: RichText strokes, the sweep, curves; the top bar's are gone", function()
			local T = require(MatchHudFolder.Screens.GameplayHUDNew.Trythis) :: any
			t.expect(T.strokeText("4", "2:1", true, 6, 0)).toBe('<font transparency="1">2:1</font><stroke color="#0A0712" thickness="6.00" transparency="0.00">4</stroke>')
			local showA, rotA, rotB = T.sweep(90)
			t.expect(showA).toBe(true)
			t.expect(rotA).toBe(270)
			t.expect(rotB).toBe(0)
			showA, rotA, rotB = T.sweep(270)
			t.expect(showA).toBe(false)
			t.expect(rotB).toBe(90)
			t.expect(T.pop(0, 0.3, 0, 1.18)).toBe(0)
			t.expect(T.pop(0.3, 0.3, 0, 1.18)).toBe(1)
			t.expect(T.bump(0.1, 0.28, 1.22) > 1).toBe(true)
			-- (2026-10-29, old HUD cleanup stage 5) the meter's, Leading!'s, the clock's and the player cards'
			-- helpers and numbers went with the top bar
			local gone = { "share", "leadSide", "fillSpan", "clockSplit", "land", "dry", "rosterScale" }
			for _, name in { "EnemyHpWindow", "TrailHold", "TrailRate", "LeadInset", "TopAt", "LeadAt", "RosterScale", "RosterRoom", "RosterRate" } do
				table.insert(gone, name)
			end
			for _, name in gone do
				t.expect(if T[name] == nil then "gone" else name).toBe("gone")
			end
		end)
	end)
end
