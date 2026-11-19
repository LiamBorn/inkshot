--!strict
--[[
	Hud/FinalHud (2026-10-21, FinalGameplayHUD; reference/final_gameplay_hud/PLAN.md, build/CONTRACT.md, record
	build/specs/CHANGES.md) — the Figma FinalGameplayHUD match HUD (InkShot 1059:1884 + the Points splats and the
	Announcement plate) on the Design = "Final" template: the draft StarterGui.UI.Drafts.GameplayHUDScreen_Final before its
	swap, the live StarterGui.UI.GameplayHUDScreen after it (the Trythis template then parked as
	Drafts.GameplayHUDScreen_TrythisCards). Detached, script-free copies only (the place is only read):
	  * the template: every CONTRACT part (kept, new, removed), its marks (Design / Version / Layout / Redesign), the
	    switches (GooFx, PhoneLayout, KillFeed FeedAnchor = "BottomLeft" + its TouchPosition top right), the countdown at
	    the announcement spot (D23), AnchorPoint 0.5 everywhere;
	  * MatchHud.Screens.GameplayHUDNew binding it: Inspect().Design = "Final", the Final parts, the Final children
	    (Roster / Announce / Coins) that are in the place bound from the template's own parts; Trythis in MapAndKeys mode
	    (the round map + the 4 key hints, no cards, no badges) and its hint buttons; the Trythis template binding no Final
	    parts; nothing left behind;
	  * the Final binder stepping without a warning (LogService) through the intro, a score change, your 5-splat streak, a
	    special coming off its lock, overtime (Match.Overtime + OvertimeStartedAt), the big map and Touch;
	  * Final's pure helpers (D21 "01:51", D22 "+0:12", the clock's colours, the mode's short name, your team left).
	The template cases skip (with the reason) while no Final template exists.
	(2026-10-28, reference/final_gameplay_hud/build/cleanup) the Final draft and the parked Trythis template are gone:
	the template cases read the live StarterGui.UI.GameplayHUDScreen; the "Trythis template binds no Final parts" case
	went with the parked template.
]]

local LogService = game:GetService("LogService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")

local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local Controllers = StarterPlayer.StarterPlayerScripts.Client.Controllers
local MatchHudFolder = Controllers.UIController.MatchHud
local HudNew = require(MatchHudFolder.Screens.GameplayHUDNew) :: any
local HudMotion = require(MatchHudFolder.HudMotion) :: any
local Store = require(MatchHudFolder.Store) :: any
local Ui = require(MatchHudFolder.Ui) :: any
local GameplayScreen = require(MatchHudFolder.Screens.GameplayScreen) :: any
local ScreenCloner = require(Controllers.UiScreens.ScreenCloner) :: any

-- the Final binder (a placeholder before its first push) and the children it binds (CONTRACT.md)
local FinalModule = MatchHudFolder.Screens.GameplayHUDNew:FindFirstChild("Final")
local Final: any = nil
if FinalModule ~= nil and FinalModule:IsA("ModuleScript") then
	local ok, value = pcall(require, FinalModule)
	if ok and type(value) == "table" and type(value.new) == "function" then
		Final = value
	end
end
local CHILDREN = { "Roster", "Announce", "Coins" }
-- the strip feed (the feed piece): its LeftFrame is where a FeedAnchor = "BottomLeft" template puts Screen.KillFeed
local StripFeed: any = nil
do
	local module = MatchHudFolder.Screens.GameplayScreen:FindFirstChild("StripFeed")
	if module ~= nil and module:IsA("ModuleScript") then
		local ok, value = pcall(require, module)
		StripFeed = if ok and type(value) == "table" then value else nil
	end
end

local ATTR = Keys.CombatantAttributes
local STREAK: string = (ATTR :: any).Streak or "Streak" -- (D11) the record's live splat streak
local LIME = Color3.fromHex("#a6f01a")
local MAGENTA = Color3.fromHex("#e02cd8")
local DW, DH = 1920, 1080

------------------------------------------------------------------------------------------------
-- Templates
------------------------------------------------------------------------------------------------

local function liveHud(): ScreenGui?
	local folder = ScreenCloner.FindTemplates(ReplicatedStorage, StarterGui)
	local live = if folder ~= nil then folder:FindFirstChild("GameplayHUDScreen") else nil
	return if live ~= nil and live:IsA("ScreenGui") then live else nil
end
-- the Final template: the live one while it says Design = "Final" (nil and why otherwise; no Final draft or parked
-- Trythis template since the 2026-10-28 cleanup)
local function finalTemplate(): (ScreenGui?, string)
	local live = liveHud()
	if live ~= nil and live:GetAttribute("Design") == "Final" then
		return live, "GameplayHUDScreen"
	end
	return nil, "no Final template (the live GameplayHUDScreen does not say Design = \"Final\")"
end

-- (CONTRACT.md "Template tree under Screen") the parts kept from today's template, as the binders read them
local KEPT = {
	"GunSlots.Slot1", "GunSlots.Slot2", "GunSlots.Slot3", "GunSlots.WeaponName", "Abilities.AbilityX", "Abilities.AbilityG",
	"Abilities.AbilityZ", "KeyBar.SettingsBtn.Keycap", "KeyBar.BoardBtn.Keycap", "KeyBar.GrenadeBtn.Keycap", "KeyBar.LobbyBtn.Keycap",
	"KeyBar.InspectBtn.Keycap", -- (2026-11-10, weapon inspect) the row's last pill; LobbyBtn stays for LastPill = "Lobby"
	"Player.Track", "Player.Trail", "Player.Fill", "Crosshair", "IncomingShot.Indicator", "EnemyHealthbar", "EnemyInkBorder", "Callout",
	"KillBanner", "ToastSlot", "Actions", "Version", "ModeLabel", "Countdown.Number", "Countdown.Ring", "Minimap.MapScreen.MapClip",
	"Minimap.Keycap", "KillFeed", "SpecialPrompt",
}
-- the new parts, as the template was built and the binders read them: the lead's (the clock + mode, the Points splats,
-- the tag counter; the M MAP plate is the round map's Pill + Keycap under the circle), the roster's top 10, the
-- announce piece's two lanes (as Final.Announce binds them) and the coins piece's feed, pill and flying coins
local NEW = {
	"Timer.Panel", "Timer.Glow", "Timer.Time", "Timer.RollOld", "Timer.RollNew", "Timer.Mode", "Timer.ModeIcon",
	"TagCounter.Panel", "TagCounter.Gloss", "TagCounter.Icon", "TagCounter.Shine", "TagCounter.Kills", "TagCounter.KillsOld",
	"TagCounter.Streak", "TagCounter.StreakOld",
	"Minimap.Pill.Panel", "Minimap.Pill.Gloss", "Minimap.Pill.Label", "Minimap.Keycap.Key",
	"Top10.CardTemplate", "Top10.Trophy", "Top10.YouGlow",
	"Announce.LaneA.Unit.Stretch.Plate.Body", "Announce.LaneA.Unit.Line", "Announce.LaneB.Unit.Plate.Body", "Announce.LaneB.Unit.Icon",
	"Announce.LaneB.Unit.AbilityName", "Announce.LaneB.Unit.Rest", "Announce.LaneB.Unit.Key",
	"CoinFeed.Unit.Plate", "CoinFeed.Unit.Coin", "CoinFeed.Unit.Amount", "CoinFeed.Unit.Reason", "CoinFeed.Unit.Smear",
	"Currency.Panel", "Currency.Gloss", "Currency.Coin", "Currency.Amount", "Currency.Shine", "FlyingCoins",
}
for _, side in { "PointsL", "PointsR" } do
	for _, part in { "Splat", "Gloss", "Label", "Score", "ScoreOld" } do
		table.insert(NEW, side .. "." .. part)
	end
	for index = 1, 4 do
		table.insert(NEW, side .. ".Drop" .. index .. ".Gloss")
	end
end
for index = 1, 5 do
	table.insert(NEW, "Announce.LaneA.Unit.Stretch.Plate.Drop" .. index)
	table.insert(NEW, "Announce.LaneB.Unit.Plate.Drop" .. index)
	table.insert(NEW, "CoinFeed.Unit.Plate.Drop" .. index)
end
for _, row in { "Bonus1", "Bonus2", "Bonus3", "Bonus4", "Hist1", "Hist2" } do
	for _, part in { "Coin", "Amount", "Reason" } do
		table.insert(NEW, "CoinFeed." .. row .. "." .. part)
	end
end
-- the top 10's card template: these anywhere under it (Final.Roster finds Kills / Rank at any depth; since 2026-10-23 no
-- dark Well: the round Avatar straight on the splat, Hit on it, Glyph = the person icon when there's no headshot)
local CARD_PARTS = { "Splat", "Gloss", "Avatar", "Glyph", "Rank", "Kills", "Cross", "Ring", "Hit" }
-- a part also present under its other name: the CONTRACT's lane B "Name" is built as AbilityName (a child called "Name"
-- hides the Name property in dot access); Final.Announce reads either
local EITHER: { [string]: string } = { ["Announce.LaneB.Unit.AbilityName"] = "Announce.LaneB.Unit.Name" }
-- (D8) the Trythis bar and its Leading! badges are gone; the old coin feed stays hidden for the rollback; (2026-10-23,
-- the user) the top 10's ▼ and its cards' dark well are gone too
local GONE = { "Top", "Leading", "LeadingR", "Top10.YouMark", "Top10.CardTemplate.Well" }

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

------------------------------------------------------------------------------------------------
-- A 10 v 10 round on a copy
------------------------------------------------------------------------------------------------

-- 20 combatants (10 v 10 TDM); the viewer is id 1 (team 1, 4 kills); scores 0 : 0; the clock at 1:15
local function world(): any
	local store = Store.new()
	store:SetTeam(1, "Lime", LIME)
	store:SetTeam(2, "Magenta", MAGENTA)
	for id = 1, 20 do
		store:ApplyAttribute(id, ATTR.DisplayName, "P" .. id)
		store:ApplyAttribute(id, ATTR.TeamId, if id <= 10 then 1 else 2)
		store:ApplyAttribute(id, ATTR.Kills, if id == 1 then 4 else (id * 7) % 13)
		store:ApplyAttribute(id, ATTR.HP, 200)
		store:ApplyAttribute(id, ATTR.MaxHP, 200)
		store:ApplyAttribute(id, ATTR.Alive, true)
	end
	store:SetPlayerAttribute(Keys.PlayerAttributes.CombatantId, 1)
	store:SetPlayerAttribute(Keys.PlayerAttributes.Deployed, true)
	for name, value in {
		[ATTR.WeaponPrimary] = "InkShotgun",
		[ATTR.WeaponSecondary] = "InkPistol",
		[ATTR.WeaponUtility] = "InkGrenade",
		[ATTR.ActiveSlot] = 1,
		[ATTR.SpecialId] = "TidalSlam",
		[ATTR.SpecialReady] = true,
		[ATTR.SpecialCharge] = 1,
	} :: { [string]: any } do
		store:ApplyAttribute(1, name, value)
	end
	local now = Workspace:GetServerTimeNow()
	store:OnMatchState({ MatchId = "m1", Phase = "Playing", ModeId = "TeamDeathmatch", MapId = "TidewaterPlaza", MatchEndsAt = now + 75, Overtime = false, Data = { ScoreLimit = 100 } })
	store:OnScores({ MatchId = "m1", Hidden = false, Teams = { { Id = 1, Score = 0 }, { Id = 2, Score = 0 } }, Combatants = {} })
	return store
end

type Rig = { Host: Folder, Gui: ScreenGui, Root: Instance, Store: any, Hud: any, Screen: any?, Calls: { string }, T: number, S0: number }

-- GameplayHUDNew on a copy of `source` with a fake Actions recorder and HudMotion's intro at 0; `withScreen` also binds
-- GameplayScreen on it, as MatchHud does (its device layouts move KillFeed to its TouchPosition)
local function rig(source: ScreenGui, withScreen: boolean?): Rig?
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
	local store = world()
	local motion = HudMotion.new()
	motion:Intro(0)
	local screen = if withScreen == true then GameplayScreen.new({ Gui = gui, Store = store }) else nil
	local hud = HudNew.new({ Gui = gui, Store = store, Actions = actions :: any, Motion = motion })
	return { Host = host, Gui = gui, Root = gui:FindFirstChild("Screen") :: Instance, Store = store, Hud = hud, Screen = screen, Calls = calls, T = 0, S0 = Workspace:GetServerTimeNow() }
end
local function stepT(r: Rig, n: number, info: { [string]: any }?)
	local i = info or {}
	for _ = 1, n do
		r.T += 1 / 60
		local frame = { Dt = 1 / 60, Now = r.T, ServerNow = r.S0 + r.T, Device = i.Device or "KeyboardMouse", Camera = Workspace.CurrentCamera }
		if r.Screen ~= nil then
			r.Screen:Step(frame)
		end
		r.Hud:Step(frame, { Visible = true, MapOpen = i.MapOpen == true, BoardOpen = false })
	end
end
local function done(r: Rig)
	if r.Hud ~= nil then
		r.Hud:Destroy()
	end
	if r.Screen ~= nil then
		r.Screen:Destroy()
	end
	r.Host:Destroy()
end

-- the warnings / errors the HUD's binders print (each stage is pcall'd and warns), by their prefixes
local BINDER_PREFIXES = { "[GameplayHUDNew", "[GameplayScreen", "[Final", "[Announce", "[Roster", "[Coins", "[Goo", "[StripFeed", "[Trythis" }
local function binderMessage(message: string): boolean
	for _, prefix in BINDER_PREFIXES do
		if string.find(message, prefix, 1, true) ~= nil then
			return true
		end
	end
	return false
end
-- `body` run with LogService listening; the binders' warnings it printed (LogService delivers them a resumption late)
local function warningsDuring(body: () -> ()): { string }
	local seen: { string } = {}
	local connection = LogService.MessageOut:Connect(function(message: string, kind: Enum.MessageType)
		if (kind == Enum.MessageType.MessageWarning or kind == Enum.MessageType.MessageError) and binderMessage(message) then
			table.insert(seen, message)
		end
	end)
	local ok, err = pcall(body)
	task.wait()
	task.wait()
	connection:Disconnect()
	if not ok then
		error(err, 0)
	end
	return seen
end

local function runtimeLeft(gui: Instance): number
	local left = 0
	for _, d in gui:GetDescendants() do
		for name, value in d:GetAttributes() do
			if value == true and string.sub(name, -7) == "Runtime" then
				left += 1
				break
			end
		end
	end
	return left
end

return function(t: TestKit.Context)
	local template, why = finalTemplate()
	local itFinal: (string, () -> ()) -> () = if template ~= nil and Final ~= nil
		then t.it
		else function(name: string, _body: () -> ())
			t.skip(name .. " [skipped: " .. (if Final == nil then "GameplayHUDNew.Final is still a placeholder" else why) .. "]", function() end)
		end

	t.describe("FinalHud: the Design = \"Final\" template", function()
		itFinal("has every CONTRACT part, the kept live parts, none of the Trythis bar; its marks and switches; anchors 0.5", function()
			local gui = template :: ScreenGui
			t.expect(gui:GetAttribute("Design")).toBe("Final")
			-- (2026-10-27 polish) FinalV2 = the XP Feed + NewCrossHair template (build/polish), FinalV1 its parked rollback
			local version = gui:GetAttribute("Version")
			-- (2026-11-07) FinalV3 = the Weapons Frame & Settings cards / name / pill hints (reference/weapons_frame_settings), FinalV2
			-- its parked rollback (Drafts.GameplayHUDScreen_FinalV2)
			t.expect(if version == "FinalV1" or version == "FinalV2" or version == "FinalV3" or version == "FinalV4" or version == "FinalV5" then "FinalV1 / FinalV2 / FinalV3" else tostring(version)).toBe("FinalV1 / FinalV2 / FinalV3") -- (2026-11-09) FinalV4 = GameplayShowcase
			t.expect(gui:GetAttribute("Layout")).toBe("GameplayHUDNew")
			t.expect(gui:GetAttribute("Redesign")).toBe(true) -- MatchHud's hudFeedback (crosshair tint) needs it
			local screen = gui:FindFirstChild("Screen") :: Instance
			local missing = {}
			for _, list in { KEPT, NEW } do
				for _, path in list do
					local other = EITHER[path]
					if Ui.find(screen, path) == nil and (other == nil or Ui.find(screen, other) == nil) then
						table.insert(missing, path)
					end
				end
			end
			local card = Ui.find(screen, "Top10.CardTemplate")
			if card ~= nil then
				for _, name in CARD_PARTS do
					if card:FindFirstChild(name, true) == nil then
						table.insert(missing, "Top10.CardTemplate…" .. name)
					end
				end
			end
			t.expect(table.concat(missing, ", ")).toBe("")
			for _, gone in GONE do
				t.expect(Ui.find(screen, gone)).toBeNil()
			end
			-- hidden: the old coin feed (kept for the rollback) and the top 10's card template (GameplayHUDNew hides the
			-- mode label at runtime: the binding case checks it)
			local function shown(path: string): string
				local part = Ui.find(screen, path)
				return path .. " " .. (if part == nil then "missing" elseif part:IsA("GuiObject") then tostring(part.Visible) else part.ClassName)
			end
			for _, path in { "CoinFeedOld", "Top10.CardTemplate" } do
				t.expect(shown(path)).toBe(path .. " false")
			end
			-- switches: GooFx and PhoneLayout default on; the feed bottom left
			for _, name in { "GooFx", "PhoneLayout" } do
				local value = screen:GetAttribute(name)
				t.expect(name .. " " .. tostring(if value == nil then "default" else value)).never.toBe(name .. " false")
			end
			local function attr(path: string, name: string): any
				local part = Ui.find(screen, path)
				return if part ~= nil then part:GetAttribute(name) else "missing " .. path
			end
			t.expect(attr("KillFeed", "FeedAnchor")).toBe("BottomLeft")
			t.expect(attr("KillFeed", "FeedStyle")).toBe("Strip")
			-- the round map stays round, the gauge an arc
			t.expect(attr("Minimap", "MapStyle")).toBe("Round")
			t.expect(attr("Crosshair", "GaugeStyle")).toBe("Arc")
			local clip = Ui.find(screen, "Minimap.MapScreen.MapClip")
			t.expect(clip ~= nil and clip:IsA("CanvasGroup")).toBe(true)
			-- the labels the binders write text to, and the pictures they tint in team ink (InkTint grey art)
			for path, class in {
				["Timer.Time"] = "TextLabel",
				["Timer.Mode"] = "TextLabel",
				["TagCounter.Kills"] = "TextLabel",
				["TagCounter.Streak"] = "TextLabel",
				["PointsL.Score"] = "TextLabel",
				["PointsL.Splat"] = "ImageLabel",
				["PointsR.Splat"] = "ImageLabel",
				["Top10.CardTemplate.Splat"] = "ImageLabel",
			} do
				local part = Ui.find(screen, path)
				t.expect(path .. " " .. (if part ~= nil then part.ClassName else "missing")).toBe(path .. " " .. class)
			end
			local off = {}
			for _, d in gui:GetDescendants() do
				if d:IsA("GuiObject") and d.AnchorPoint ~= Vector2.new(0.5, 0.5) and d.Name ~= "LightClip" and d.Name ~= "Light" then
					local path = string.gsub(d:GetFullName(), "^.-%.Screen%.", "")
					table.insert(off, path .. " (" .. tostring(d.AnchorPoint) .. ")")
				end
			end
			if #off > 0 then
				t.fail(#off .. " parts not anchored at 0.5, 0.5: " .. table.concat(off, ", ", 1, math.min(#off, 12)))
			end
		end)

		itFinal("at 1920 x 1080: the countdown at the announcement spot (D23), the map top left, the feed bottom left, its touch spot top right", function()
			local screen = (template :: ScreenGui):FindFirstChild("Screen") :: Instance
			for _, path in { "Countdown", "Minimap", "KillFeed", "Player.Track" } do
				if Ui.find(screen, path) == nil then
					t.fail("missing " .. path)
					return
				end
			end
			local countdown = rectOf(Ui.find(screen, "Countdown") :: Instance, screen)
			t.expect(countdown.x + countdown.w / 2).toBeCloseTo(960, 1)
			t.expect(countdown.y + countdown.h / 2).toBeCloseTo(356.5, 1)
			t.expect(countdown.w).toBeCloseTo(140, 1)
			t.expect(countdown.h).toBeCloseTo(140, 1)
			local map = rectOf(Ui.find(screen, "Minimap") :: Instance, screen)
			t.expect(map.x + map.w / 2 < DW / 4).toBe(true)
			t.expect(map.y + map.h / 2 < DH / 3).toBe(true)
			-- the kill feed (D1): its frame where StripFeed.LeftFrame says (bottom left, above the HP bar), its TouchPosition
			-- top right (D29); the region rules when this StripFeed has no LeftFrame
			local feed = Ui.find(screen, "KillFeed") :: GuiObject
			local f = rectOf(feed, screen)
			local hp = rectOf(Ui.find(screen, "Player.Track") :: Instance, screen)
			local cx, cy = f.x + f.w / 2, f.y + f.h / 2
			if not (cx < DW / 2 and cy > DH / 2 and f.y + f.h <= hp.y + 0.5) then
				t.fail(string.format("KillFeed's centre is (%.1f, %.1f), bottom %.1f: not bottom left above the HP bar (top %.1f)", cx, cy, f.y + f.h, hp.y))
			end
			-- (2026-11-18, FinalV5) above the slanted health bar too, where the template has one
			local bar = Ui.find(screen, "HealthBar")
			if bar ~= nil then
				local b = rectOf(bar :: Instance, screen)
				if f.y + f.h > b.y + 0.5 then
					t.fail(string.format("KillFeed's bottom %.1f is below the HealthBar's top %.1f", f.y + f.h, b.y))
				end
			end
			local touch = feed:GetAttribute("TouchPosition")
			if typeof(touch) ~= "UDim2" then
				t.fail("KillFeed has no TouchPosition attribute (UDim2): on touch the feed would stay bottom left (D29)")
			elseif not (touch.X.Scale > 0.5 and touch.Y.Scale < 0.5) then
				t.fail("KillFeed's TouchPosition " .. tostring(touch) .. " is not top right (D29)")
			end
			local left: any = if StripFeed ~= nil then StripFeed.LeftFrame else nil
			if type(left) == "table" and typeof(left.Position) == "UDim2" and typeof(touch) == "UDim2" then
				-- (2026-11-09) GameplayShowcase: the kill counter moved 45 px down, the touch feed with it (TouchPositionV3 = its old spot)
				-- (2026-11-18, FinalV5: reference/gameplay_ui_build/round/CHANGES.md) FinalV5's feed sits at the board's spot above
				-- the slanted health bar; its PositionV4 keeps the spot StripFeed.LeftFrame names
				for _, pair in { { "Position", feed:GetAttribute("PositionV4") or feed.Position, left.Position }, { "TouchPosition", feed:GetAttribute("TouchPositionV3") or touch, left.TouchPosition } } do
					local got, want = pair[2] :: UDim2, pair[3] :: UDim2
					if math.abs(got.X.Scale - want.X.Scale) > 1e-4 or math.abs(got.Y.Scale - want.Y.Scale) > 1e-4 then
						t.fail("KillFeed " .. pair[1] .. " " .. tostring(got) .. " is not StripFeed.LeftFrame's " .. tostring(want))
					end
				end
			end
		end)
	end)

	t.describe("FinalHud: GameplayHUDNew on the Final template", function()
		itFinal("binds it: Design = Final, the Final parts, the children in the place from the template's own parts", function()
			local r = rig(template :: ScreenGui)
			if r == nil or r.Hud == nil then
				t.fail("no binder for the Final template")
				return
			end
			stepT(r, 30)
			local i = r.Hud:Inspect()
			t.expect(i.Design).toBe("Final")
			t.expect(i.Final ~= nil and i.Final.Design == "Final").toBe(true)
			if i.Final == nil then
				done(r)
				return
			end
			t.expect(i.Final.Parts.Timer).toBe(true)
			t.expect(i.Final.Parts.Points).toBe(2)
			t.expect(i.Final.Parts.TagCounter).toBe(true)
			-- the Trythis-era mode label stays hidden (the clock's Mode line replaces it)
			t.expect((Ui.find(r.Root, "ModeLabel") :: GuiObject).Visible).toBe(false)
			for _, name in CHILDREN do
				local module = if FinalModule ~= nil then FinalModule:FindFirstChild(name) else nil
				if module == nil or not module:IsA("ModuleScript") then
					continue -- that piece isn't in the place yet
				end
				local child = i.Final.Children[name]
				t.expect(if child == nil then name .. " not bound" else "bound").toBe("bound")
				if type(child) == "string" and string.sub(child, 1, 6) == "error:" then
					t.fail(name .. ":Inspect " .. child)
				end
				-- bound to the template's own parts, never its runtime stand-ins (Inspect().Built: Announce a boolean, Roster
				-- true per part it built, Coins "Runtime" per part it built)
				if type(child) == "table" then
					local built = child.Built
					if built == true then
						t.fail(name .. " built its own parts: the template lacks some of them")
					elseif type(built) == "table" then
						for part, how in built do
							if how == true or how == "Runtime" then
								t.fail(name .. " built its own " .. tostring(part) .. ": the template lacks it")
							end
						end
					end
				end
			end
			done(r)
		end)

		itFinal("runs Trythis for the round map and the 4 key hints only (MapAndKeys: no cards, no badges); the hints still fire", function()
			local r = rig(template :: ScreenGui)
			if r == nil or r.Hud == nil then
				t.fail("no binder for the Final template")
				return
			end
			stepT(r, 60)
			local tr = r.Hud:Inspect().Trythis
			t.expect(tr ~= nil).toBe(true)
			if tr == nil then
				done(r)
				return
			end
			t.expect(tr.CardCount).toBe(0)
			t.expect(tr.BadgeCount).toBe(0)
			t.expect(tr.HintCount).toBe(4)
			t.expect(tr.MapRound).toBe(true)
			table.clear(r.Calls)
			-- (2026-11-10, weapon inspect) the row's last pill is V Inspect (KeyBar LastPill = "Inspect"); the hidden Lobby pill
			-- is not bound, so its click does nothing (Hud/InspectPill has the "Lobby" row)
			t.expect(tr.LastPill).toBe("Inspect")
			for _, name in { "SettingsBtn", "BoardBtn", "GrenadeBtn", "InspectBtn", "LobbyBtn" } do
				Ui.Fx.Activate(Ui.find(r.Root, "KeyBar." .. name) :: GuiButton)
			end
			task.wait()
			t.expect(table.concat(r.Calls, " ")).toBe("Settings Board Grenade Inspect")
			-- (P7) the big map: the circle flies off and hides, closing brings it home
			local map = Ui.find(r.Root, "Minimap") :: GuiObject
			local home = map.Position
			stepT(r, 40, { MapOpen = true })
			t.expect(map.Visible).toBe(false)
			stepT(r, 60)
			t.expect(map.Visible).toBe(true)
			t.expect(map.Position.X.Scale).toBeCloseTo(home.X.Scale, 0.001)
			done(r)
		end)

		itFinal("steps without a warning through the intro, a score, your 5-splat streak, a special ready, overtime, the big map and Touch", function()
			local r = rig(template :: ScreenGui, true)
			if r == nil or r.Hud == nil then
				t.fail("no binder for the Final template")
				return
			end
			local warnings = warningsDuring(function()
				-- the intro (HudMotion's Intro at 0): the clock drops in, the Points splat on, the tag counter slides in
				stepT(r, 180)
				local i = r.Hud:Inspect()
				t.expect(i.Design).toBe("Final")
				if i.Final == nil then
					t.fail("no Final parts bound")
					return
				end
				t.expect(string.match(i.Final.Time or "", "^%d%d:%d%d$") ~= nil).toBe(true) -- D21 "01:12"
				t.expect(i.Final.Mode).toBe("TDM")
				t.expect((Ui.find(r.Root, "Timer") :: GuiObject).Visible).toBe(true)
				t.expect((Ui.find(r.Root, "PointsL") :: GuiObject).Visible).toBe(true)
				t.expect((Ui.find(r.Root, "TagCounter") :: GuiObject).Visible).toBe(true)
				-- a score: yours leads (yours left, D28)
				r.Store:OnScores({ MatchId = "m1", Hidden = false, Teams = { { Id = 1, Score = 3 }, { Id = 2, Score = 1 } }, Combatants = {} })
				stepT(r, 60)
				i = r.Hud:Inspect()
				t.expect(i.Final.Scores[1]).toBe(3)
				t.expect(i.Final.Scores[2]).toBe(1)
				t.expect(i.Final.Lead).toBe(1)
				-- your 5-splat streak: five splats (the record's Streak, D11), each with its elimination event and coins
				for k = 1, 5 do
					local victim = 10 + k
					r.Store:ApplyAttribute(1, ATTR.Kills, 4 + k)
					r.Store:ApplyAttribute(1, STREAK, k)
					r.Store:ApplyAttribute(victim, ATTR.Alive, false)
					r.Hud:OnEvent("CombatantEliminated", { VictimId = victim, KillerId = 1, VictimName = "P" .. victim, KillerName = "P1", WeaponId = "InkShotgun", Position = Vector3.zero }, r.T)
					r.Hud:OnReward({ { Kind = "Splat", Amount = 5 } }, r.T)
					stepT(r, 30)
				end
				stepT(r, 60)
				i = r.Hud:Inspect()
				t.expect(i.Final.Kills).toBe(9)
				t.expect(i.Final.Streak).toBe(5)
				-- the special comes off a lock (the ready banner, N8)
				r.Store:ApplyAttribute(1, ATTR.SpecialLockedUntil, r.S0 + r.T + 1)
				stepT(r, 120)
				-- overtime: the clock counts up from when it began (D22), the mode reads OVERTIME
				r.Store:OnMatchState({ MatchId = "m1", Phase = "Playing", ModeId = "TeamDeathmatch", MapId = "TidewaterPlaza", MatchEndsAt = r.S0 + r.T - 1, Overtime = true, Data = { ScoreLimit = 100, OvertimeStartedAt = r.S0 + r.T - 2 } })
				stepT(r, 60)
				i = r.Hud:Inspect()
				t.expect(i.Final.Mode).toBe("OVERTIME")
				t.expect(string.match(i.Final.Time or "", "^%+%d+:%d%d$") ~= nil).toBe(true)
				-- the big map hides the Points splats and the tag counter; closing it brings them back
				stepT(r, 30, { MapOpen = true })
				t.expect((Ui.find(r.Root, "PointsL") :: GuiObject).Visible).toBe(false)
				t.expect((Ui.find(r.Root, "TagCounter") :: GuiObject).Visible).toBe(false)
				stepT(r, 30)
				t.expect((Ui.find(r.Root, "PointsL") :: GuiObject).Visible).toBe(true)
				-- Touch (D29): the feed rides to its TouchPosition (GameplayScreen) and back
				local feed = Ui.find(r.Root, "KillFeed") :: GuiObject
				local home = feed.Position
				stepT(r, 60, { Device = "Touch" })
				local touch = feed:GetAttribute("TouchPosition")
				if typeof(touch) == "UDim2" then
					t.expect(feed.Position).toEqual(touch)
				end
				stepT(r, 30)
				t.expect(feed.Position).toEqual(home)
			end)
			t.expect(table.concat(warnings, " | ")).toBe("")
			-- nothing it built is left behind. (2026-11-14, audit client_ui_hud#10; DECISIONS_OVERNIGHT Round 8) GameplayScreen marks its
			-- own parts too (GameplayRuntime), so both HUD binders this rig bound go before the count
			r.Hud:Destroy()
			r.Hud = nil
			if r.Screen ~= nil then
				r.Screen:Destroy()
				r.Screen = nil
			end
			task.wait() -- Destroying handlers run deferred
			t.expect(runtimeLeft(r.Gui)).toBe(0)
			done(r)
		end)
	end)

	t.describe("FinalHud: Final's pure helpers", function()
		local itPure: (string, () -> ()) -> () = if Final ~= nil
			then t.it
			else function(name: string, _body: () -> ())
				t.skip(name .. " [skipped: GameplayHUDNew.Final is still a placeholder]", function() end)
			end
		itPure("the clock (D21 01:51, D22 +0:12), its colours, the mode's short name, your team on the left (D28)", function()
			t.expect(Final.mmss(111)).toBe("01:51")
			t.expect(Final.mmss(110.2)).toBe("01:51") -- whole seconds, rounded up
			t.expect(Final.mmss(0)).toBe("00:00")
			t.expect(Final.mmss(-3)).toBe("00:00")
			t.expect(Final.overtimeText(12.5)).toBe("+0:12")
			t.expect(Final.overtimeText(75)).toBe("+1:15")
			t.expect(Final.clockColor(120, false):ToHex()).toBe("ffffff")
			t.expect(Final.clockColor(60, false):ToHex()).toBe("ffe240") -- yellow from 1:00
			t.expect(Final.clockColor(10, false):ToHex()).toBe("ff4b4b") -- red in the last 10 s
			t.expect(Final.clockColor(5, true):ToHex()).toBe("ffffff") -- overtime
			t.expect(Final.modeShort("TeamDeathmatch")).toBe("TDM")
			t.expect(Final.modeShort("CaptureTheFlag")).toBe("CTF")
			t.expect(Final.modeShort(nil)).toBe("")
			local store = Store.new()
			store:ApplyAttribute(1, ATTR.TeamId, 2)
			store:SetPlayerAttribute(Keys.PlayerAttributes.CombatantId, 1)
			local left, right = Final.sides(store)
			t.expect(left).toBe(2)
			t.expect(right).toBe(1)
		end)
	end)
end
