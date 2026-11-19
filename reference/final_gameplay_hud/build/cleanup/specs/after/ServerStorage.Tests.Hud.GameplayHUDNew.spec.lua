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

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")

local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local Controllers = StarterPlayer.StarterPlayerScripts.Client.Controllers
local MatchHudFolder = Controllers.UIController.MatchHud
local HudNew = require(MatchHudFolder.Screens.GameplayHUDNew)
local GameplayNew = require(MatchHudFolder.Screens.GameplayNew)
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
local ScreenCloner = require(Controllers.UiScreens.ScreenCloner)

local ATTR = Keys.CombatantAttributes
local LIME = Color3.fromHex("#a6f01a")
local MAGENTA = Color3.fromHex("#e02cd8")
local DW, DH = 1920, 1080

-- (2026-10-19) the GameplayHUDNew template. (2026-10-28, old HUD cleanup) the live one (Layout = "GameplayHUDNew"; it
-- says Design = "Final"): the parked HUDNew and Trythis templates are gone.
local function template(): ScreenGui?
	local folder = ScreenCloner.FindTemplates(ReplicatedStorage, StarterGui)
	local live = if folder ~= nil then folder:FindFirstChild("GameplayHUDScreen") else nil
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
local function step(r: Rig, n: number, device: string?)
	for _ = 1, n do
		r.T += 1 / 60
		r.Hud:Step({ Dt = 1 / 60, Now = r.T, ServerNow = r.S0 + r.T, Device = device or "KeyboardMouse", Camera = Workspace.CurrentCamera }, { Visible = true, MapOpen = false, BoardOpen = false })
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
			-- the row's right edge is 545 of GunSlots' 553 design px; key badges instead of the number row
			local cardRow = (r.Root :: any).GunSlots:GetAttribute("SlotStyle") == "Cards"
			local held, idle = if cardRow then CARD_HELD else 110, if cardRow then CARD_IDLE else 100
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
			if cardRow then
				-- the cards' right edge 545 / 553 design px of GunSlots, bottom on its bottom; each badge above its faces
				t.expect((s3.Position.X.Scale + s3.Size.X.Scale / 2) * 553).toBeCloseTo(545, 0.5)
				t.expect(s3.Position.Y.Scale + s3.Size.Y.Scale / 2).toBeCloseTo(1, 0.005)
				t.expect(s3.Badge.ZIndex > s3.Square.ZIndex and s3.Badge.ZIndex > s3.Held.ZIndex).toBe(true)
			else
				-- right edge of the row = GunSlots' right edge; bottom edge = its bottom
				t.expect(s3.Position.X.Scale + s3.Size.X.Scale / 2).toBeCloseTo(1, 0.005)
				t.expect(s3.Position.Y.Scale + s3.Size.Y.Scale / 2).toBeCloseTo(1, 0.005)
				t.expect(root.GunSlots.Numbers.ZIndex > root.GunSlots.Slot3.ZIndex).toBe(true)
			end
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
			t.expect(i.Slots.Sizes[2]).toBeCloseTo(if root.GunSlots:GetAttribute("SlotStyle") == "Cards" then CARD_HELD else 110, 0.5) -- (2026-10-19) a card: Cards.HeldSize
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
			t.expect(i.Abilities.X.Level).toBeCloseTo(0.975, 0.03)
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

		t.it("pure helpers: tiers, slot layout, crop, liquid level, coin text, flag call-outs", function()
			t.expect(HudNew.tierOf("InkAK")).toBe("Common")
			t.expect(HudNew.tierOf("InkBurstRifle")).toBe("Uncommon")
			t.expect(HudNew.tierOf("InkShotgun")).toBe("Rare")
			t.expect(HudNew.tierOf("InkSniper")).toBe("Epic")
			t.expect(HudNew.tierOf("InkRPG")).toBe("Legendary")
			t.expect(HudNew.tierOf("InkTempest")).toBe("Epic")
			t.expect(HudNew.tierOf(nil)).toBe("Common")
			local layout = HudNew.slotLayout({ 100, 100, 110 }, 529, 110, 18)
			t.expect(layout[3].X).toBe(419)
			t.expect(layout[2].X).toBe(301)
			t.expect(layout[1].X).toBe(183)
			t.expect(layout[3].Y).toBe(0)
			t.expect(layout[1].Y).toBe(10)
			t.expect(#HudNew.cropSequence(0).Keypoints).toBe(2)
			t.expect(HudNew.cropSequence(0).Keypoints[1].Value).toBe(1)
			t.expect(HudNew.cropSequence(1).Keypoints[1].Value).toBe(0)
			t.expect(HudNew.cropSequence(0.5).Keypoints[2].Time).toBeCloseTo(0.5, 0.001)
			t.expect(HudNew.liquidLevel(5, 10)).toBeCloseTo(0.5, 0.001)
			t.expect(HudNew.liquidLevel(-1, 10)).toBe(0)
			t.expect(HudNew.liquidLevel(nil, 10)).toBe(0)
			-- (2026-10-16) the roster: top of the team + the last place in the outermost card
			local function team(n: number): { any }
				local list = {}
				for id = 1, n do
					table.insert(list, { Id = id, Name = "P" .. id, TeamId = 1, Kills = 100 - id, Deaths = 0, Assists = 0 })
				end
				return list
			end
			local ten = HudNew.rosterSlots(team(10), 99, 6)
			t.expect(#ten).toBe(6)
			t.expect(ten[5].Rank).toBe(5)
			t.expect(ten[6].Rank).toBe(10)
			t.expect(ten[6].Entry.Id).toBe(10)
			local mid = HudNew.rosterSlots(team(10), 8, 6) -- the viewer is #8: slot 5 shows them, slot 6 the last place
			t.expect(mid[5].Rank).toBe(8)
			t.expect(mid[5].IsLocal).toBe(true)
			t.expect(mid[6].Rank).toBe(10)
			local last = HudNew.rosterSlots(team(10), 10, 6) -- the viewer is last: the outermost card is theirs
			t.expect(last[6].IsLocal).toBe(true)
			t.expect(last[5].Rank).toBe(5)
			local six = HudNew.rosterSlots(team(6), 1, 6)
			t.expect(six[6].Rank).toBe(6)
			local five = HudNew.rosterSlots(team(5), 3, 6) -- 5v5: #5 is the last place; no sixth card
			t.expect(#five).toBe(5)
			t.expect(five[6]).toBeNil()
			t.expect(HudNew.leadSpot(1, 302, 184, 12)).toBe(222)
			t.expect(HudNew.leadSpot(2, 1590, 184, 12)).toBe(1670)
			-- (2026-10-16) a name's glow: the text's width + 16 design px a side, centred on the words
			local gx, gw = HudNew.glowBox(100, 50, 0, 200, 1)
			t.expect(gx).toBeCloseTo(0.625, 1e-6)
			t.expect(gw).toBeCloseTo(0.41, 1e-6)
			local hx, hw = HudNew.glowBox(1021, 88, 753, 350, 0.5)
			t.expect(hx).toBeCloseTo((1065 - 753) / 350, 1e-6)
			t.expect(hw).toBeCloseTo((88 + 16) / 350, 1e-6)
			t.expect(HudNew.coinText("Splat", 5)).toBe("[+5 Coins] Kill")
			t.expect(HudNew.coinText("Assist", 3)).toBe("[+3 Coins] Assist")
			local names = function(id: number): string
				return if id == 1 then "Lime" else "Magenta"
			end
			local word, rest, who = HudNew.flagLine("FlagTaken", names, 1, 2, 1)
			t.expect(word).toBe("Magenta")
			t.expect(rest).toBe("Took Your Flag!")
			t.expect(who).toBe(2)
			word, rest = HudNew.flagLine("FlagTaken", names, 1, 1, 2)
			t.expect(word).toBe("Lime")
			t.expect(rest).toBe("Took The Flag!")
			word, rest = HudNew.flagLine("FlagCaptured", names, 1, 1, 2)
			t.expect(rest).toBe("Captured The Flag!")
			word, rest, who = HudNew.flagLine("FlagReturned", names, 1, 1, 2)
			t.expect(word).toBe("Magenta")
			t.expect(who).toBe(2)
			t.expect((HudNew.flagLine("RoundWon", names, 1, 1, 2))).toBeNil()
			t.expect(GameplayNew ~= nil).toBe(true)
		end)
	end)

	-- (2026-10-19, reference/gameplay_hud_trythis/build/lead/CHANGES.md) GameplayHUDNew.Trythis. (2026-10-28) only its pure
	-- helpers: the Trythis template is gone (Final runs Trythis in its MapAndKeys mode: Hud/FinalHud)
	t.describe("GameplayHUDNew.Trythis (pure)", function()
		t.it("pure helpers: share, lead side, fill spans, clock roll, RichText strokes, the sweep, curves", function()
			local T = require(MatchHudFolder.Screens.GameplayHUDNew.Trythis) :: any
			t.expect(T.share(0, 0)).toBe(0.5)
			t.expect(T.share(3, 7)).toBeCloseTo(0.3, 1e-6)
			t.expect(T.leadSide(3, 7)).toBe(2)
			t.expect(T.leadSide(7, 3)).toBe(1)
			t.expect(T.leadSide(5, 5)).toBe(0)
			local aL, aR, eL, eR = T.fillSpan(0.3, 1, 0.005, 0.995, 0.003)
			t.expect(aL).toBeCloseTo(0.005, 1e-6)
			t.expect(eR).toBeCloseTo(0.995, 1e-6)
			t.expect(aR).toBeCloseTo(0.005 + 0.3 * 0.99 - 0.003, 1e-6)
			t.expect(eL).toBeCloseTo(0.005 + 0.3 * 0.99 + 0.003, 1e-6)
			aL, aR, eL, eR = T.fillSpan(0.3, 0, 0.005, 0.995, 0.003)
			t.expect(aR - aL).toBeCloseTo(0, 1e-6)
			local whole, prefix, last = T.clockSplit("2:09", "2:08")
			t.expect(whole).toBe(false)
			t.expect(prefix).toBe("2:0")
			t.expect(last).toBe("8")
			t.expect((T.clockSplit("2:10", "2:09"))).toBe(true)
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
			local s, _, a = T.land(10, 3, 1)
			t.expect(s).toBeCloseTo(1, 1e-6)
			t.expect(a).toBe(1)
			local ds, da = T.dry(0.32, 2)
			t.expect(ds).toBeCloseTo(0.85, 1e-6)
			t.expect(da).toBeCloseTo(0, 1e-6)
		end)
	end)
end
