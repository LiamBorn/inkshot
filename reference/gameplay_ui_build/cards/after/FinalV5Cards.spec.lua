--!strict
--[[
	Hud/FinalV5Cards (2026-11-18; build reference/gameplay_ui_build/cards/CHANGES.md, plan reference/gameplay_ui_plan/PLAN.md
	§5 M7-M10 + round 3, D8 / D11 / D12): GameplayHUDNew.Cards' "Showcase" look (GunSlots CardLook = "Showcase", the FinalV5
	weapon panel) on script-free copies of the FinalV5 template (the draft StarterGui.UI.Drafts.GameplayHUDScreen_FinalV5
	before the swap, the live StarterGui.UI.GameplayHUDScreen once it says Version "FinalV5"), parked in ServerStorage while a
	case runs (the place is only read). Cards is bound directly with a fake store entry, a fake HudMotion (no beat: at
	rest) and a recording lib, and stepped frame by frame; the last case binds it through GameplayHUDNew on a real Store.
	Covered: the template (the board's boxes and art, the badges outside the card's scale, no ammo parts, anchors), the
	pure helpers, binding (Look "Showcase", never the tier states), M10 (UIScale 0.82 <-> 1 in 0.12 s Quad Out, the 0.08 s
	cross-fade, the name at once), M7 (the dark card at once, the grey gun), M8 (the recede, linear from ReloadEndsAt), M9
	(the silhouette: 0.12 s hold + 0.5 s Quad Out), D8 (a switch cancels the reload: the holstered empty card stays dark and
	reloads back in hand; a cancelled reload with rounds left is not dark), a splat clears it, W1, W6, touch, pad, no ammo
	text, Destroy, and the FinalV4 "Frames" look unchanged (the rollback).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local StarterGui = game:GetService("StarterGui")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")

local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local TestKit = require(ServerStorage.DevTools.TestKit)

local Controllers = StarterPlayer.StarterPlayerScripts.Client.Controllers
local MatchHudFolder = Controllers.UIController.MatchHud
local HudNew = require(MatchHudFolder.Screens.GameplayHUDNew) :: any
local HudMotion = require(MatchHudFolder.HudMotion) :: any
local KeyHints = require(MatchHudFolder.KeyHints) :: any
local Store = require(MatchHudFolder.Store) :: any
local Ui = require(MatchHudFolder.Ui) :: any
local WeaponIcon = require(MatchHudFolder.WeaponIcon) :: any
local ScreenCloner = require(Controllers.UiScreens.ScreenCloner) :: any

local cardsModule = MatchHudFolder.Screens.GameplayHUDNew:FindFirstChild("Cards")
local Cards: any = if cardsModule ~= nil and cardsModule:IsA("ModuleScript") then require(cardsModule) else nil

local ATTR = Keys.CombatantAttributes
local S0 = 1000 -- the fake server clock at T = 0
local SEC = { X = 1360, Y = 873, W = 506, H = 165 } -- GunSlots on the board (px)
local SLOT_X = { 1579.5, 1697.9, 1816.4 }
local SLOT_Y = 944.5
local BADGE_X = { 1579.4, 1698.6, 1815.7 }
local PX, POSE, ALPHA = 0.06, 2e-3, 2e-3 -- board px / UIScale / transparency tolerances
local WEAPONS = { "InkAK", "InkPistol", "InkGrenade" }

local function find(root: Instance?, path: string): any
	local node = root
	for _, name in string.split(path, ".") do
		if node == nil then
			return nil
		end
		node = node:FindFirstChild(name)
	end
	return node
end
local function templates(): Instance?
	return ScreenCloner.FindTemplates(ReplicatedStorage, StarterGui)
end
-- the FinalV5 template: the live one once it says FinalV5, else the draft
local function v5Template(): ScreenGui?
	local ui = templates()
	local live = if ui ~= nil then ui:FindFirstChild("GameplayHUDScreen") else nil
	if live ~= nil and live:IsA("ScreenGui") and live:GetAttribute("Version") == "FinalV5" then
		return live
	end
	local draft = find(ui, "Drafts.GameplayHUDScreen_FinalV5")
	return if draft ~= nil and draft:IsA("ScreenGui") then draft else nil
end
-- the FinalV4 template (the rollback): the live one while it says FinalV4, else the parked one
local function v4Template(): ScreenGui?
	local ui = templates()
	local live = if ui ~= nil then ui:FindFirstChild("GameplayHUDScreen") else nil
	if live ~= nil and live:IsA("ScreenGui") and live:GetAttribute("Version") == "FinalV4" then
		return live
	end
	local parked = find(ui, "Drafts.GameplayHUDScreen_FinalV4")
	return if parked ~= nil and parked:IsA("ScreenGui") and parked:GetAttribute("Version") == "FinalV4" then parked else nil
end
local function keyText(action: string, device: string): string
	local ok, text = pcall(KeyHints.text, action, device)
	return if ok and type(text) == "string" then text else ""
end
-- GameplayHUDNew's slotWeapon rule
local function slotWeapon(entry: any, index: number): string?
	local weapons = entry.Weapons
	local id = if type(weapons) == "table" then weapons[index] else nil
	if (id == nil or id == "") and index == 1 then
		id = entry.WeaponId
	end
	if (id == nil or id == "") and index == 3 then
		id = entry.SubWeaponId
	end
	return if id ~= nil and id ~= "" then id else nil
end

------------------------------------------------------------------------------------------------
-- The direct rig
------------------------------------------------------------------------------------------------

type Log = { Names: { any }, Sounds: { string }, Acts: { string }, Taps: { [Instance]: () -> () } }
local function makeLib(log: Log): any
	return {
		Ui = Ui,
		HudMotion = HudMotion,
		WeaponIcon = WeaponIcon,
		TierOf = HudNew.tierOf,
		ItemName = HudNew.itemName,
		KeyText = keyText,
		SlotWeapon = slotWeapon,
		ShowName = function(text: string, tier: string, alpha: number)
			table.insert(log.Names, { Text = text, Tier = tier, Alpha = alpha })
		end,
		Sound = function(name: string)
			table.insert(log.Sounds, name)
		end,
		Button = function(target: Instance, call: () -> ())
			log.Taps[target] = call
		end,
		Act = function(name: string, ...: any)
			local parts = {}
			for _, value in { ... } do
				table.insert(parts, tostring(value))
			end
			table.insert(log.Acts, name .. "(" .. table.concat(parts, ",") .. ")")
		end,
		TouchSlots = HudNew.TouchSlots,
	}
end
-- HudMotion's two calls: Since("Weapons", now) (nil: no beat, the row at rest) and Inspect (the Reland cue)
local function fakeMotion(): any
	local motion: any = { Beat = nil }
	function motion.Since(self: any, key: string, now: number): number?
		if key ~= "Weapons" or self.Beat == nil then
			return nil
		end
		return now - self.Beat
	end
	function motion.Inspect(_self: any): { [string]: any }
		return {}
	end
	return motion
end
-- GunSlots with an on-screen width (a detached copy has none)
local function sizedRoot(real: Instance, width: number): any
	return setmetatable({}, {
		__index = function(_, key: string): any
			if key == "AbsoluteSize" then
				return Vector2.new(width, width * SEC.H / SEC.W)
			end
			local value = (real :: any)[key]
			if type(value) == "function" then
				return function(_self: any, ...: any): ...any
					return value(real, ...)
				end
			end
			return value
		end,
		__newindex = function(_, key: string, value: any)
			(real :: any)[key] = value
		end,
	})
end
local function entryOf(fields: { [string]: any }?): any
	local entry: any = {
		Weapons = table.clone(WEAPONS),
		Skins = {},
		ActiveSlot = 1,
		Alive = true,
		Reloading = false,
		Ammo = 30,
		MagSize = 30,
	}
	for key, value in fields or {} do
		entry[key] = value
	end
	return entry
end

type Rig = { Host: Folder, Gui: ScreenGui, Slots: any, Cards: any, Log: Log, Motion: any, Entry: any, T: number, Done: () -> () }
local open: { () -> () } = {}
local function rig(source: ScreenGui?, entry: any, options: { Width: number? }?): Rig?
	if Cards == nil or source == nil then
		return nil
	end
	local host = Instance.new("Folder")
	host.Name = "FinalV5CardsSpecRig"
	host.Archivable = false
	local gui = ScreenCloner.CloneScreen(source, host)
	if gui == nil then
		host:Destroy()
		return nil
	end
	host.Parent = ServerStorage -- parked while the case runs
	local slots = find(gui, "Screen.GunSlots")
	local log: Log = { Names = {}, Sounds = {}, Acts = {}, Taps = {} }
	local motion = fakeMotion()
	local width = if options ~= nil then options.Width else nil
	local cards = Cards.new({
		Root = if width ~= nil then sizedRoot(slots, width) else slots,
		Name = slots:FindFirstChild("WeaponName"),
		Motion = motion,
		Lib = makeLib(log),
	})
	local closed = false
	local function close()
		if closed then
			return
		end
		closed = true
		if cards ~= nil then
			pcall(cards.Destroy, cards)
		end
		host:Destroy()
	end
	table.insert(open, close)
	return { Host = host, Gui = gui, Slots = slots, Cards = cards, Log = log, Motion = motion, Entry = entry, T = 0, Done = close }
end
local NO_RIG = "no FinalV5 template (StarterGui.UI.Drafts.GameplayHUDScreen_FinalV5) or no GameplayHUDNew.Cards"

local function frameAt(r: Rig, dt: number, device: string?)
	r.T += dt
	r.Cards:Step({ Dt = dt, Now = r.T, ServerNow = S0 + r.T, Device = device or "KeyboardMouse" }, r.T, r.Entry)
end
local function step(r: Rig, n: number, device: string?)
	for _ = 1, n do
		frameAt(r, 1 / 60, device)
	end
end
-- to the rig time `t`, in frames of at most 1/60 s
local function stepTo(r: Rig, t: number, device: string?)
	while r.T < t - 1e-9 do
		frameAt(r, math.min(1 / 60, t - r.T), device)
	end
end

local function slot(r: Rig, i: number): any
	return r.Slots:FindFirstChild("Slot" .. i)
end
local function pose(s: any): number
	return s.Card.CardPose.Scale
end
local function heldAlpha(s: any): number
	local loaded = s.Card.Loaded
	return if loaded.Visible then 1 - loaded.ImageTransparency else 0
end
local function idleAlpha(s: any): number
	local face = s.Card.Face
	return if face.Visible then 1 - face.BackgroundTransparency else 0
end
-- where the dark card's Cut steps from opaque to clear (0 top .. 1 bottom of its box)
local function cutOf(s: any): number
	for _, k in s.Card.Empty.Cut.Transparency.Keypoints do
		if k.Value >= 0.5 then
			return k.Time
		end
	end
	return 1
end
-- the mounted gun: the ViewportFrame with a Model in Render that is neither the shadow nor the ghost
local function gunView(s: any): ViewportFrame?
	for _, child in s.Card.Render:GetChildren() do
		if child:IsA("ViewportFrame") and child.Name ~= "GunShadow" and child.Name ~= "GunGhost" and child:FindFirstChildWhichIsA("Model") ~= nil then
			return child
		end
	end
	return nil
end
local function ghostOf(s: any): ViewportFrame?
	return s.Card.Render:FindFirstChild("GunGhost")
end
-- a GuiObject's board box (centre x, centre y, w, h) down GunSlots' Scale boxes (UIScales left out)
local function boardBox(gui: Instance, gs: Instance): (number, number, number, number)
	if gui == gs then
		return SEC.X + SEC.W / 2, SEC.Y + SEC.H / 2, SEC.W, SEC.H
	end
	local g = gui :: GuiObject
	local px, py, pw, ph = boardBox(g.Parent :: Instance, gs)
	local w, h = g.Size.X.Scale * pw, g.Size.Y.Scale * ph
	local cx = px - pw / 2 + g.Position.X.Scale * pw + (0.5 - g.AnchorPoint.X) * w
	local cy = py - ph / 2 + g.Position.Y.Scale * ph + (0.5 - g.AnchorPoint.Y) * h
	return cx, cy, w, h
end

------------------------------------------------------------------------------------------------
-- Through GameplayHUDNew on a real Store
------------------------------------------------------------------------------------------------

type HudRig = { Host: Folder, Gui: ScreenGui, Root: any, Store: any, Hud: any, T: number, S0: number, Done: () -> () }
local function hudRig(source: ScreenGui?): HudRig?
	if source == nil then
		return nil
	end
	local host = Instance.new("Folder")
	host.Name = "FinalV5CardsSpecHud"
	host.Archivable = false
	local gui = ScreenCloner.CloneScreen(source, host)
	if gui == nil then
		host:Destroy()
		return nil
	end
	host.Parent = ServerStorage
	local actions = setmetatable({}, {
		__index = function(_, _name: string)
			return function() end
		end,
	})
	local store = Store.new()
	store:SetTeam(1, "Lime", Color3.fromHex("#a6f01a"))
	store:SetTeam(2, "Magenta", Color3.fromHex("#e02cd8"))
	for id = 1, 2 do
		store:ApplyAttribute(id, ATTR.DisplayName, "P" .. id)
		store:ApplyAttribute(id, ATTR.TeamId, id)
		store:ApplyAttribute(id, ATTR.HP, 200)
		store:ApplyAttribute(id, ATTR.MaxHP, 200)
		store:ApplyAttribute(id, ATTR.Alive, true)
	end
	store:SetPlayerAttribute(Keys.PlayerAttributes.CombatantId, 1)
	store:SetPlayerAttribute(Keys.PlayerAttributes.Deployed, true)
	store:ApplyAttribute(1, ATTR.WeaponPrimary, "InkAK")
	store:ApplyAttribute(1, ATTR.WeaponSecondary, "InkPistol")
	store:ApplyAttribute(1, ATTR.WeaponUtility, "InkGrenade")
	store:ApplyAttribute(1, ATTR.ActiveSlot, 1)
	store:ApplyAttribute(1, ATTR.MagSize, 30)
	store:ApplyAttribute(1, ATTR.Ammo, 30)
	local s0 = Workspace:GetServerTimeNow()
	store:OnMatchState({ MatchId = "m1", Phase = "Playing", ModeId = "TeamDeathmatch", MapId = "TidewaterPlaza", MatchEndsAt = s0 + 90, Overtime = false, Data = { ScoreLimit = 100 } })
	local motion = HudMotion.new()
	motion:Intro(0)
	local hud = HudNew.new({ Gui = gui, Store = store, Actions = actions :: any, Motion = motion })
	local closed = false
	local function close()
		if closed then
			return
		end
		closed = true
		if hud ~= nil then
			pcall(hud.Destroy, hud)
		end
		host:Destroy()
	end
	table.insert(open, close)
	return { Host = host, Gui = gui, Root = gui:FindFirstChild("Screen"), Store = store, Hud = hud, T = 0, S0 = s0, Done = close }
end
local function stepHud(r: HudRig, n: number)
	for _ = 1, n do
		r.T += 1 / 60
		r.Hud:Step({ Dt = 1 / 60, Now = r.T, ServerNow = r.S0 + r.T, Device = "KeyboardMouse", Camera = Workspace.CurrentCamera }, { Visible = true, MapOpen = false, BoardOpen = false })
	end
end

------------------------------------------------------------------------------------------------

return function(t: TestKit.Context)
	t.describe("GameplayHUDNew.Cards, look Showcase (the FinalV5 weapon panel)", function()
		t.afterEach(function()
			for _, close in open do
				pcall(close)
			end
			table.clear(open)
		end)

		t.it("the template: the board's weapon panel (section, name, bracket, cards, badges), no ammo parts, anchors 0.5", function()
			local source = v5Template()
			if source == nil then
				t.fail(NO_RIG)
				return
			end
			local gs = find(source, "Screen.GunSlots") :: GuiObject
			t.expect(gs:GetAttribute("SlotStyle")).toBe("Cards")
			t.expect(gs:GetAttribute("CardLook")).toBe("Showcase")
			t.expect(gs:GetAttribute("DesignW")).toBe(SEC.W)
			t.expect(gs:GetAttribute("DesignH")).toBe(SEC.H)
			t.expect(gs.Position.X.Scale * 1920).toBeCloseTo(SEC.X + SEC.W / 2, PX)
			t.expect(gs.Position.Y.Scale * 1080).toBeCloseTo(SEC.Y + SEC.H / 2, PX)
			t.expect(gs.Size.X.Scale * 1920).toBeCloseTo(SEC.W, PX)
			t.expect(gs.Size.Y.Scale * 1080).toBeCloseTo(SEC.H, PX)
			t.expect((gs:FindFirstChildOfClass("UIAspectRatioConstraint") :: UIAspectRatioConstraint).AspectRatio).toBeCloseTo(SEC.W / SEC.H, 1e-4)
			local function box(gui: Instance, cx: number, cy: number, w: number, h: number)
				local bx, by, bw, bh = boardBox(gui, gs)
				t.expect(bx).toBeCloseTo(cx, PX)
				t.expect(by).toBeCloseTo(cy, PX)
				t.expect(bw).toBeCloseTo(w, PX)
				t.expect(bh).toBeCloseTo(h, PX)
			end
			-- the name: LG, white @ 80 %, right-aligned, its box's right edge at x 1492.5, y 966.6-987.6
			local name = gs:FindFirstChild("WeaponName") :: TextLabel
			t.expect(name:IsA("TextLabel")).toBe(true)
			t.expect(name.FontFace.Family).toBe("rbxasset://fonts/families/LuckiestGuy.json")
			t.expect(name.TextXAlignment).toBe(Enum.TextXAlignment.Right)
			t.expect(name.TextScaled).toBe(true)
			t.expect(name.TextTransparency).toBeCloseTo(0.2, 1e-4)
			local nx, ny, nw, nh = boardBox(name, gs)
			t.expect(nx + nw / 2).toBeCloseTo(1492.5, PX)
			t.expect(ny - nh / 2).toBeCloseTo(966.6, PX)
			t.expect(ny + nh / 2).toBeCloseTo(987.6, PX)
			-- the bracket
			local bracket = gs:FindFirstChild("Bracket") :: ImageLabel
			t.expect(bracket.Image).toBe("rbxassetid://140082200408743")
			box(bracket, 1477 + 24, 885.2 + 66, 48, 132)
			for i = 1, 3 do
				local s = gs:FindFirstChild("Slot" .. i) :: any
				t.expect(s:IsA("GuiButton")).toBe(true)
				box(s, SLOT_X[i], SLOT_Y, 121, 121)
				local card = s.Card
				t.expect(card.CardPose.Scale).toBeCloseTo(if i == 1 then 1 else 0.82, 1e-4)
				-- the held look's pictures at their board boxes (moved to this card)
				local dx = SLOT_X[i] - SLOT_X[1]
				t.expect(card.SlotFrame.Image).toBe("rbxassetid://113208646591112")
				box(card.SlotFrame, 1488 + 91.5 + dx, 855.4 + 90, 183, 180)
				t.expect(card.Loaded.Image).toBe("rbxassetid://136432150610227")
				box(card.Loaded, 1519.9 + 60 + dx, 887.8 + 48.5, 120, 97)
				t.expect(card.Empty.Image).toBe("rbxassetid://75843796966333")
				box(card.Empty, 1517 + 62.5 + dx, 884.4 + 50, 125, 100)
				t.expect(card.Empty.Visible).toBe(false)
				t.expect(card.Empty.Cut.Rotation).toBe(90)
				-- the idle face: 121.2 x 121.7 (99.4 x 99.8 at 0.82), gradient top to bottom, a white strip 9.4 (7.7)
				box(card.Face, SLOT_X[i], SLOT_Y - 0.15, 121.2, 121.7)
				local g = card.Face.UIGradient :: UIGradient
				t.expect(g.Rotation).toBe(90)
				t.expect(g.Color.Keypoints[1].Value:ToHex()).toBe("f5f6f5")
				t.expect(g.Color.Keypoints[#g.Color.Keypoints].Value:ToHex()).toBe("c6c5c6")
				local _, sy, _, sh = boardBox(card.Face.Strip, gs)
				t.expect(sh).toBeCloseTo(9.4, PX)
				t.expect(sy + sh / 2).toBeCloseTo(SLOT_Y - 0.15 + 121.7 / 2, PX) -- on the face's bottom
				t.expect(card.SlotFrame.Visible).toBe(i == 1)
				t.expect(card.Loaded.Visible).toBe(i == 1)
				t.expect(card.Face.Visible).toBe(i ~= 1)
				t.expect(card:FindFirstChild("Render") ~= nil).toBe(true)
				-- the key badge: under the card, outside it (the card's UIScale leaves it alone)
				local badge = s.Badge
				t.expect(badge:IsDescendantOf(card)).toBe(false)
				t.expect(badge.BackgroundColor3:ToHex()).toBe("2b3348")
				t.expect(badge.BackgroundTransparency).toBeCloseTo(0.1, 1e-4)
				box(badge, BADGE_X[i], 1023.3, 28.8, 28.8)
				t.expect(badge.Key.Text).toBe(tostring(i))
				t.expect(badge.Key.FontFace.Family).toBe("rbxasset://fonts/families/LuckiestGuy.json")
			end
			-- round 3: no ammo count, divider, infinity or badge numbers; the only texts are the name and the keys
			local texts = {}
			for _, d in gs:GetDescendants() do
				t.expect(table.find({ "Ammo", "Count", "Divider", "Infinity", "Numbers", "Square", "Held", "Title" }, d.Name)).toBeNil()
				if d:IsA("TextLabel") then
					table.insert(texts, d.Name)
				end
				if d:IsA("GuiObject") then
					t.expect(d.AnchorPoint).toEqual(Vector2.new(0.5, 0.5))
				end
			end
			table.sort(texts)
			t.expect(table.concat(texts, " ")).toBe("Key Key Key WeaponName")
		end)

		t.it("the pure helpers: lookOf, className (D11), panelCut / cutSequence (M8), quadOut (M10), ghostAlpha (M9)", function()
			if Cards == nil then
				t.fail(NO_RIG)
				return
			end
			local function frame(look: string?): Frame
				local f = Instance.new("Frame")
				f:SetAttribute("CardLook", look)
				return f
			end
			t.expect(Cards.lookOf(frame("Showcase"))).toBe("Showcase")
			t.expect(Cards.lookOf(frame("Frames"))).toBe("Frames")
			t.expect(Cards.lookOf(frame(nil))).toBe("Classic")
			t.expect(Cards.lookOf(nil)).toBe("Classic")
			local names = { InkAK = "ASSAULT RIFLE", InkBurstRifle = "BURST RIFLE", InkShotgun = "SHOTGUN", InkSniper = "SNIPER", InkPistol = "PISTOL", InkRPG = "LAUNCHER", InkGrenade = "GRENADE" }
			for id, want in names do
				t.expect(Cards.className(id, "x")).toBe(want)
			end
			t.expect(Cards.className("NoSuchGun", "Ink Thing")).toBe("INK THING")
			t.expect(Cards.className(nil, nil)).toBe("")
			local P = Cards.Panel
			t.expect(Cards.panelCut(0)).toBeCloseTo(P.CutBottom, 1e-9)
			t.expect(Cards.panelCut(1)).toBeCloseTo(P.CutTop, 1e-9)
			t.expect(Cards.panelCut(0.5)).toBeCloseTo((P.CutTop + P.CutBottom) / 2, 1e-9)
			local seq = Cards.cutSequence(0.5).Keypoints
			t.expect(#seq).toBe(4)
			t.expect(seq[2].Time).toBeCloseTo(0.499, 1e-6)
			t.expect(seq[2].Value).toBe(0)
			t.expect(seq[3].Time).toBeCloseTo(0.5, 1e-6)
			t.expect(seq[3].Value).toBe(1)
			t.expect(Cards.quadOut(0.06, 0.12, 0.82, 1)).toBeCloseTo(0.82 + 0.18 * 0.75, 1e-9)
			t.expect(Cards.quadOut(0.2, 0.12, 0.82, 1)).toBeCloseTo(1, 1e-12)
			t.expect(Cards.ghostAlpha(-0.1)).toBe(1)
			t.expect(Cards.ghostAlpha(0)).toBe(0)
			t.expect(Cards.ghostAlpha(0.119)).toBe(0)
			t.expect(Cards.ghostAlpha(0.12 + 0.25)).toBeCloseTo(0.75, 1e-9)
			t.expect(Cards.ghostAlpha(0.62)).toBe(1)
			-- the plan's numbers
			t.expect(P.IdleScale).toBe(0.82)
			t.expect(P.ScaleTime).toBe(0.12)
			t.expect(P.FadeTime).toBe(0.08)
			t.expect(P.GhostHold).toBe(0.12)
			t.expect(P.GhostFade).toBe(0.5)
			t.expect(P.GreyAlpha).toBe(0.45)
		end)

		t.it("binds the Showcase look: held card at 1 with the held look, the others at 0.82 idle, guns mounted, the class name, never the tier states", function()
			local r = rig(v5Template(), entryOf())
			if r == nil or r.Cards == nil then
				t.fail(NO_RIG)
				return
			end
			step(r, 2)
			local i = r.Cards:Inspect()
			t.expect(i.Style).toBe("Cards")
			t.expect(i.Look).toBe("Showcase")
			t.expect(i.Held).toBe(1)
			t.expect(table.concat(i.Weapons, " ")).toBe("InkAK InkPistol InkGrenade")
			t.expect(i.Name).toBe("ASSAULT RIFLE")
			t.expect(r.Slots.WeaponName.Text).toBe("ASSAULT RIFLE")
			t.expect(r.Slots.WeaponName.TextTransparency).toBeCloseTo(0.2, ALPHA)
			t.expect(#r.Log.Names).toBe(0) -- the tier states are not used here
			for n = 1, 3 do
				local s = slot(r, n)
				t.expect(pose(s)).toBeCloseTo(if n == 1 then 1 else 0.82, POSE)
				t.expect(heldAlpha(s)).toBeCloseTo(if n == 1 then 1 else 0, ALPHA)
				t.expect(idleAlpha(s)).toBeCloseTo(if n == 1 then 0 else 1, ALPHA)
				t.expect(s.ZIndex).toBe(if n == 1 then 4 else n)
				t.expect(s.Card.Empty.Visible).toBe(false)
				t.expect(s.Card.Render.Visible).toBe(true)
				local view = gunView(s)
				if view ~= nil then
					t.expect(view.ImageTransparency).toBeCloseTo(0, ALPHA) -- (the board) the idle guns stay solid
					local ghost = ghostOf(s)
					t.expect(ghost ~= nil).toBe(true)
					t.expect((ghost :: ViewportFrame).Visible).toBe(false)
					t.expect((ghost :: ViewportFrame):FindFirstChildWhichIsA("Model") ~= nil).toBe(true)
				end
				t.expect(s.Badge.Visible).toBe(true)
				t.expect(s.Badge.Key.Text).toBe(Cards.badgeText(keyText("Slot" .. n, "KeyboardMouse")))
			end
			-- the badges are not scaled with the card
			t.expect(slot(r, 2).Badge.Size.X.Scale).toBeCloseTo(find(v5Template(), "Screen.GunSlots.Slot2.Badge").Size.X.Scale, 1e-6)
			r.Done()
		end)

		t.it("M10: a switch scales the cards 0.82 <-> 1 in 0.12 s Quad Out, cross-fades the looks in 0.08 s, and names the gun at once", function()
			local r = rig(v5Template(), entryOf())
			if r == nil or r.Cards == nil then
				t.fail(NO_RIG)
				return
			end
			step(r, 10)
			r.Entry.ActiveSlot = 2
			r.Entry.Ammo, r.Entry.MagSize = 12, 12
			step(r, 1)
			local t1 = r.T
			t.expect(r.Slots.WeaponName.Text).toBe("PISTOL") -- at once
			t.expect(r.Cards:Inspect().Held).toBe(2)
			t.expect(slot(r, 2).ZIndex).toBe(4)
			stepTo(r, t1 + 0.04)
			t.expect(heldAlpha(slot(r, 2))).toBeCloseTo(0.75, ALPHA) -- Quad Out half way through 0.08 s
			t.expect(idleAlpha(slot(r, 2))).toBeCloseTo(0.25, ALPHA)
			t.expect(heldAlpha(slot(r, 1))).toBeCloseTo(0.25, ALPHA)
			t.expect(pose(slot(r, 2))).toBeCloseTo(0.82 + 0.18 * 5 / 9, POSE) -- a third of 0.12 s
			t.expect(pose(slot(r, 1))).toBeCloseTo(1 - 0.18 * 5 / 9, POSE)
			stepTo(r, t1 + 0.08)
			t.expect(heldAlpha(slot(r, 2))).toBeCloseTo(1, ALPHA)
			t.expect(idleAlpha(slot(r, 1))).toBeCloseTo(1, ALPHA)
			stepTo(r, t1 + 0.12)
			t.expect(pose(slot(r, 2))).toBeCloseTo(1, POSE)
			t.expect(pose(slot(r, 1))).toBeCloseTo(0.82, POSE)
			t.expect(pose(slot(r, 3))).toBeCloseTo(0.82, POSE)
			-- a switch back mid-way starts from where the card is
			r.Entry.ActiveSlot = 3
			step(r, 1)
			local t2 = r.T
			t.expect(r.Slots.WeaponName.Text).toBe("GRENADE")
			stepTo(r, t2 + 0.03)
			r.Entry.ActiveSlot = 2
			step(r, 1)
			local mid = pose(slot(r, 2))
			t.expect(mid < 1 and mid > 0.82).toBe(true)
			stepTo(r, r.T + 0.12)
			t.expect(pose(slot(r, 2))).toBeCloseTo(1, POSE)
			t.expect(pose(slot(r, 3))).toBeCloseTo(0.82, POSE)
			r.Done()
		end)

		t.it("M7 / M8 / M9: empty darkens the card at once and greys the gun; the reload recedes it from the bottom, linear to ReloadEndsAt; the done silhouette holds 0.12 s and fades in 0.5 s Quad Out", function()
			local r = rig(v5Template(), entryOf())
			if r == nil or r.Cards == nil then
				t.fail(NO_RIG)
				return
			end
			step(r, 10)
			local s = slot(r, 1)
			local view, ghost = gunView(s), ghostOf(s)
			-- M7
			r.Entry.Ammo = 0
			step(r, 1)
			local i = r.Cards:Inspect()
			t.expect(i.Dark[1]).toBe(true)
			t.expect(s.Card.Empty.Visible).toBe(true)
			t.expect(s.Card.Empty.ImageTransparency).toBe(0)
			t.expect(cutOf(s)).toBeCloseTo(Cards.Panel.CutBottom, 2e-3) -- all of it
			if view ~= nil and ghost ~= nil then
				t.expect(view.ImageTransparency).toBeCloseTo(1, ALPHA)
				t.expect(ghost.Visible).toBe(true)
				t.expect(ghost.ImageTransparency).toBeCloseTo(0.45, ALPHA)
				t.expect(ghost.LightColor:ToHex()).toBe("ffffff") -- lit: a grey, shaded gun
			end
			-- M8: the auto reload (the store's Reloading / ReloadEndsAt)
			step(r, 12)
			r.Entry.Reloading = true
			r.Entry.ReloadEndsAt = S0 + r.T + 1 / 60 + 1.6
			step(r, 1)
			local t1 = r.T
			t.expect(r.Cards:Inspect().Reloading).toBe(true)
			stepTo(r, t1 + 0.4)
			t.expect(r.Cards:Inspect().Recede[1]).toBeCloseTo(0.25, 1e-3)
			stepTo(r, t1 + 0.8)
			t.expect(r.Cards:Inspect().Recede[1]).toBeCloseTo(0.5, 1e-3)
			t.expect(cutOf(s)).toBeCloseTo(Cards.panelCut(0.5), 2e-3)
			stepTo(r, t1 + 1.2)
			t.expect(cutOf(s)).toBeCloseTo(Cards.panelCut(0.75), 2e-3)
			t.expect(s.Card.Empty.Visible).toBe(true)
			-- M9: the reload ends (the count of 0 still on its way: not empty)
			stepTo(r, t1 + 1.6)
			r.Entry.Reloading = false
			r.Entry.ReloadEndsAt = nil
			step(r, 1)
			local td = r.T
			i = r.Cards:Inspect()
			t.expect(i.Dark[1]).toBe(false)
			t.expect(i.Reloading).toBe(false)
			t.expect(s.Card.Empty.Visible).toBe(false)
			t.expect(i.Ghost[1]).toBe(0)
			if view ~= nil and ghost ~= nil then
				t.expect(view.ImageTransparency).toBeCloseTo(0, ALPHA)
				t.expect(ghost.Visible).toBe(true)
				t.expect(ghost.ImageTransparency).toBeCloseTo(0, ALPHA)
				t.expect(ghost.LightColor:ToHex()).toBe("000000") -- flat
				t.expect(ghost.ImageColor3:ToHex()).toBe(Cards.Panel.GhostColor:ToHex())
			end
			step(r, 2)
			r.Entry.Ammo = 30
			stepTo(r, td + 0.11)
			t.expect(r.Cards:Inspect().Ghost[1]).toBe(0)
			t.expect(r.Cards:Inspect().Dark[1]).toBe(false)
			stepTo(r, td + 0.12 + 0.25)
			t.expect(r.Cards:Inspect().Ghost[1]).toBeCloseTo(0.75, 1e-3)
			if ghost ~= nil then
				t.expect(ghost.ImageTransparency).toBeCloseTo(0.75, ALPHA)
			end
			stepTo(r, td + 0.63)
			t.expect(r.Cards:Inspect().Ghost[1]).toBe(1)
			if ghost ~= nil then
				t.expect(ghost.Visible).toBe(false)
			end
			r.Done()
		end)

		t.it("D8: a switch cancels the reload: the holstered empty card stays dark (all of it), and reloads once back in hand; a cancelled reload with rounds left is not dark; a splat clears it", function()
			local r = rig(v5Template(), entryOf())
			if r == nil or r.Cards == nil then
				t.fail(NO_RIG)
				return
			end
			step(r, 5)
			r.Entry.Ammo = 0
			step(r, 12)
			r.Entry.Reloading = true
			r.Entry.ReloadEndsAt = S0 + r.T + 1 / 60 + 1.6
			step(r, 30)
			t.expect(r.Cards:Inspect().Recede[1] > 0.2).toBe(true)
			-- the switch: the server cancels the reload and hands over the pistol
			r.Entry.ActiveSlot = 2
			r.Entry.Reloading = false
			r.Entry.ReloadEndsAt = nil
			r.Entry.Ammo, r.Entry.MagSize = 12, 12
			step(r, 1)
			local i = r.Cards:Inspect()
			t.expect(i.Dark[1]).toBe(true)
			t.expect(i.Recede[1]).toBe(0)
			t.expect(i.Dark[2]).toBe(false)
			t.expect(i.Reloading).toBe(false)
			t.expect(cutOf(slot(r, 1))).toBeCloseTo(Cards.Panel.CutBottom, 2e-3)
			step(r, 60)
			t.expect(r.Cards:Inspect().Dark[1]).toBe(true)
			t.expect(slot(r, 1).Card.Empty.Visible).toBe(true)
			-- back in hand: still empty, dark; the auto reload recedes it
			r.Entry.ActiveSlot = 1
			r.Entry.Ammo, r.Entry.MagSize = 0, 30
			step(r, 1)
			t.expect(r.Cards:Inspect().Dark[1]).toBe(true)
			t.expect(r.Cards:Inspect().Dark[2]).toBe(false)
			step(r, 12)
			r.Entry.Reloading = true
			r.Entry.ReloadEndsAt = S0 + r.T + 1 / 60 + 1.6
			step(r, 49)
			t.expect(r.Cards:Inspect().Recede[1]).toBeCloseTo(48 / 60 / 1.6, 2e-3)
			-- a manual reload with rounds left, cancelled by a switch: that card is not dark
			r.Entry.Reloading = false
			r.Entry.ReloadEndsAt = nil
			r.Entry.Ammo = 30
			step(r, 40)
			r.Entry.Ammo = 10
			step(r, 2)
			r.Entry.Reloading = true
			r.Entry.ReloadEndsAt = S0 + r.T + 1 / 60 + 1.6
			step(r, 10)
			t.expect(r.Cards:Inspect().Dark[1]).toBe(true) -- reloading
			r.Entry.ActiveSlot = 2
			r.Entry.Reloading = false
			r.Entry.ReloadEndsAt = nil
			r.Entry.Ammo, r.Entry.MagSize = 12, 12
			step(r, 1)
			t.expect(r.Cards:Inspect().Dark[1]).toBe(false)
			-- an empty holstered card, then a splat: the guns come back full
			r.Entry.ActiveSlot = 1
			r.Entry.Ammo, r.Entry.MagSize = 0, 30
			step(r, 1)
			r.Entry.ActiveSlot = 2
			r.Entry.Ammo, r.Entry.MagSize = 12, 12
			step(r, 1)
			t.expect(r.Cards:Inspect().Dark[1]).toBe(true)
			r.Entry.Alive = false
			step(r, 1)
			t.expect(r.Cards:Inspect().Dark[1]).toBe(false)
			t.expect(slot(r, 1).Card.Empty.Visible).toBe(false)
			r.Done()
		end)

		t.it("W1: the cards land at the HUD's Weapons beat (rise + pop, left to right), the badges after them, the name and bracket at 0.42 s", function()
			local r = rig(v5Template(), entryOf())
			if r == nil or r.Cards == nil then
				t.fail(NO_RIG)
				return
			end
			step(r, 2)
			r.Motion.Beat = r.T + 1 / 60
			step(r, 1)
			local beat = r.T
			t.expect(slot(r, 1).Visible).toBe(false)
			stepTo(r, beat + 0.1)
			t.expect(slot(r, 1).Visible).toBe(true)
			t.expect(slot(r, 2).Visible).toBe(true)
			t.expect(slot(r, 3).Visible).toBe(false)
			t.expect(r.Slots.WeaponName.TextTransparency).toBeCloseTo(1, ALPHA)
			stepTo(r, beat + 0.6)
			t.expect(r.Slots.WeaponName.TextTransparency).toBeCloseTo(0.2, ALPHA)
			t.expect(r.Slots.Bracket.Visible).toBe(true)
			stepTo(r, beat + 1.2)
			for n = 1, 3 do
				t.expect(slot(r, n).Visible).toBe(true)
				t.expect(pose(slot(r, n))).toBeCloseTo(if n == 1 then 1 else 0.82, POSE)
				t.expect(slot(r, n).Card.Position.X.Scale).toBeCloseTo(0.5, 1e-4)
				t.expect(slot(r, n).Card.Position.Y.Scale).toBeCloseTo(0.5, 1e-4)
				t.expect(slot(r, n).Badge.CardPose.Scale).toBeCloseTo(1, POSE)
			end
			r.Done()
		end)

		t.it("W6: a refused slot (an empty slot, or splatted) shakes its card, flashes it and its badge red, with the error sound; a tap asks for the slot", function()
			local r = rig(v5Template(), entryOf({ Weapons = { "InkAK", "InkPistol" } }))
			if r == nil or r.Cards == nil then
				t.fail(NO_RIG)
				return
			end
			step(r, 5)
			local s3 = slot(r, 3)
			t.expect(s3.Card.Render.Visible).toBe(false) -- no gun in it
			r.Cards:Pressed(1, r.T) -- the held slot: nothing
			r.Cards:Pressed(2, r.T) -- a gun there: the game switches
			t.expect(#r.Log.Sounds).toBe(0)
			r.Cards:Pressed(3, r.T)
			t.expect(r.Log.Sounds[1]).toBe("Error")
			step(r, 3)
			t.expect(math.abs(s3.Card.Position.X.Scale - 0.5) > 1e-4).toBe(true)
			t.expect(s3.Card.Flash.Visible).toBe(true)
			t.expect(s3.Card.Flash.BackgroundTransparency < 0.7).toBe(true)
			t.expect(s3.Badge.BackgroundColor3:ToHex() ~= Cards.Panel.BadgeColor:ToHex()).toBe(true)
			step(r, 30)
			t.expect(s3.Card.Position.X.Scale).toBeCloseTo(0.5, 1e-4)
			t.expect(s3.Card.Flash.Visible).toBe(false)
			t.expect(s3.Badge.BackgroundColor3:ToHex()).toBe(Cards.Panel.BadgeColor:ToHex())
			-- splatted: every other slot is refused
			r.Entry.Alive = false
			step(r, 1)
			r.Cards:Pressed(2, r.T)
			t.expect(#r.Log.Sounds).toBe(2)
			-- a tap on a card
			local tap = r.Log.Taps[slot(r, 2)]
			t.expect(tap ~= nil).toBe(true)
			if tap ~= nil then
				tap()
			end
			t.expect(table.find(r.Log.Acts, "Slot(2)") ~= nil).toBe(true)
			r.Done()
		end)

		t.it("touch: the live TouchSlots row with the cards centred on it, no badges, no name or bracket; a gamepad shows the d-pad arrows (W9 flip)", function()
			local r = rig(v5Template(), entryOf(), { Width = 600 })
			if r == nil or r.Cards == nil then
				t.fail(NO_RIG)
				return
			end
			local home = r.Slots.Position
			step(r, 2, "Touch")
			local centre = (slot(r, 1).Position.X.Scale + slot(r, 3).Position.X.Scale) / 2
			local spot = HudNew.TouchSlots
			t.expect(r.Slots.Position).toEqual(UDim2.new(spot.X.Scale, spot.X.Offset - math.floor((centre - 0.5) * 600 + 0.5), spot.Y.Scale, spot.Y.Offset))
			t.expect(r.Slots.WeaponName.Visible).toBe(false)
			t.expect(r.Slots.Bracket.Visible).toBe(false)
			for n = 1, 3 do
				t.expect(slot(r, n).Badge.Visible).toBe(false)
				t.expect(slot(r, n).Visible).toBe(true)
			end
			step(r, 2)
			t.expect(r.Slots.Position).toEqual(home)
			t.expect(r.Slots.WeaponName.Visible).toBe(true)
			t.expect(slot(r, 1).Badge.Visible).toBe(true)
			-- the gamepad: the badges flip to the d-pad arrows
			local before = slot(r, 1).Badge.Key.Text
			step(r, 3, "Gamepad")
			t.expect(slot(r, 1).Badge.Key.Text).toBe(before) -- the old key until half way
			step(r, 20, "Gamepad")
			for n = 1, 3 do
				t.expect(slot(r, n).Badge.Key.Text).toBe(Cards.badgeText(keyText("Slot" .. n, "Gamepad")))
				local drawn = find(v5Template(), "Screen.GunSlots.Slot" .. n .. ".Badge").Size
				t.expect(slot(r, n).Badge.Size.Y.Scale).toBeCloseTo(drawn.Y.Scale, 1e-4)
			end
			r.Done()
		end)

		t.it("no ammo anywhere on the panel (round 3: the crosshair bar is the ammo); Destroy leaves no gun views", function()
			local r = rig(v5Template(), entryOf({ Ammo = 17 }))
			if r == nil or r.Cards == nil then
				t.fail(NO_RIG)
				return
			end
			step(r, 5)
			r.Entry.Ammo = 16
			step(r, 2)
			for _, d in r.Slots:GetDescendants() do
				if d:IsA("TextLabel") then
					t.expect(string.find(d.Text, "17", 1, true)).toBeNil()
					t.expect(string.find(d.Text, "16", 1, true)).toBeNil()
				end
			end
			r.Cards:Destroy()
			for n = 1, 3 do
				for _, child in slot(r, n).Card.Render:GetChildren() do
					t.expect(child:IsA("ViewportFrame")).toBe(false)
				end
			end
			r.Done()
		end)

		t.it("FinalV4 unchanged (the rollback): its Frames cards bind and size as before, the name through the tier states", function()
			local source = v4Template()
			if source == nil or Cards == nil then
				t.fail("no FinalV4 template (live or Drafts.GameplayHUDScreen_FinalV4) or no Cards")
				return
			end
			local gs = find(source, "Screen.GunSlots")
			t.expect(gs:GetAttribute("CardLook")).toBe("Frames")
			t.expect(Cards.lookOf(gs)).toBe("Frames")
			-- the classic module numbers
			t.expect(Cards.W).toBe(553)
			t.expect(Cards.H).toBe(134)
			t.expect(Cards.Idle).toBe(115)
			t.expect(Cards.HeldSize).toBe(144)
			t.expect(Cards.IdleGunFade).toBe(0.5)
			local r = rig(source, entryOf())
			if r == nil or r.Cards == nil then
				t.fail("Cards did not bind on FinalV4")
				return
			end
			step(r, 60)
			local i = r.Cards:Inspect()
			t.expect(i.Look).toBe("Frames")
			t.expect(i.Sizes[1]).toBe(Cards.HeldSize)
			t.expect(i.Sizes[2]).toBe(Cards.Idle)
			t.expect(i.Name).toBe(HudNew.itemName("InkAK"))
			t.expect(#r.Log.Names > 0).toBe(true) -- the live tier states, through ShowName
			t.expect(slot(r, 1):FindFirstChild("Square") ~= nil).toBe(true)
			t.expect(slot(r, 1):FindFirstChild("Held") ~= nil).toBe(true)
			t.expect(i.Recede).toBeNil()
			r.Done()
		end)

		t.it("through GameplayHUDNew on a real Store: the Showcase panel binds, names the held gun, switches and darkens an empty gun", function()
			local r = hudRig(v5Template())
			if r == nil or r.Hud == nil then
				t.fail("GameplayHUDNew did not bind the FinalV5 template")
				return
			end
			stepHud(r, 120)
			local i = r.Hud:Inspect()
			t.expect(i.SlotStyle).toBe("Cards")
			local s = i.Slots
			t.expect(s.Look).toBe("Showcase")
			t.expect(s.Held).toBe(1)
			t.expect(s.Name).toBe("ASSAULT RIFLE")
			local gs = r.Root.GunSlots
			t.expect(gs.WeaponName.Text).toBe("ASSAULT RIFLE")
			r.Store:ApplyAttribute(1, ATTR.ActiveSlot, 2)
			r.Store:ApplyAttribute(1, ATTR.MagSize, 12)
			r.Store:ApplyAttribute(1, ATTR.Ammo, 12)
			stepHud(r, 30)
			s = r.Hud:Inspect().Slots
			t.expect(s.Held).toBe(2)
			t.expect(s.Name).toBe("PISTOL")
			t.expect(gs.WeaponName.Text).toBe("PISTOL")
			t.expect(gs.Slot2.Card.CardPose.Scale).toBeCloseTo(1, POSE)
			t.expect(gs.Slot1.Card.CardPose.Scale).toBeCloseTo(0.82, POSE)
			r.Store:ApplyAttribute(1, ATTR.Ammo, 0)
			stepHud(r, 2)
			t.expect(r.Hud:Inspect().Slots.Dark[2]).toBe(true)
			t.expect(gs.Slot2.Card.Empty.Visible).toBe(true)
			r.Hud:Destroy()
			local left = {}
			for _, d in r.Gui:GetDescendants() do
				if d:GetAttribute("HudNewRuntime") then
					table.insert(left, d:GetFullName())
				end
			end
			t.expect(table.concat(left, ", ")).toBe("")
			r.Done()
		end)
	end)
end
