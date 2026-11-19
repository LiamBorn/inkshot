--!strict
--[[
	MatchEnd/Top3Screen (Top 3 build, t3-screen, 2026-10-21; reference/top3_show/build/screen/CHANGES.md): the Figma Top3
	plates binder (Screens.Top3Screen, picked by the Top5PlayersScreen dispatcher for a gui whose Version is "Top3") on
	a non-Archivable clone of the new template (StarterGui.UI.Top5PlayersScreen when its Version is "Top3", else
	Drafts.Top5PlayersScreen_Top3) whose Screen is laid out at a fixed size in a parent-less folder (Edit: nothing is
	drawn, nothing stays). The binder's clock is Render's part time l only, so every check is deterministic.
	From roblox-ui-go-live's spec template (dispatcher, binding, lifecycle, template rules) plus the plan's flows: the
	template parts, Prepare for 0-5 entries, the 3rd -> 2nd -> 1st order (F12), the splat / droplets / stamp / slide
	(F1-F4), the count-ups and "+N" (F5-F6, D19), the bot fold (D12), the "Using" tiers and skins (R1-R5, D9-D10), the
	1st's glow, jelly, glint and the exit (F8-F11), low quality and reduced motion, the rest spots (3 / 2 / 1 players,
	SecondSide), the plates riding the feet and staying on screen (D6, M6), the phone minimum, long names (E5),
	LOBBY + the XP strip (unchanged), purity, Reset and Destroy.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")
local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local Client = StarterPlayer.StarterPlayerScripts.Client
local Screens = Client.Controllers.UIController.MatchHud.Screens
local Dispatcher = require(Screens.Top5PlayersScreen) :: any
local Top3Screen = require(Screens.Top3Screen) :: any
local ResultsTimeline = require(Client.Controllers.UIController.MatchHud.Models.ResultsTimeline) :: any
local UiFx = require(Client.UI.UiFx) :: any
local ItemRarity = require(ReplicatedStorage.Shared.Config.ItemRarity) :: any
local MatchEndConfig = require(ReplicatedStorage.Shared.Config.MatchEndConfig) :: any

local TOP3 = MatchEndConfig.Top3
local B = Top3Screen.Beats
local GROUP = Vector2.new(375, 208)
local REST = 5.5 -- every plate landed, counted and settled; before the exit (ExitAt 6.0)

local function template(): ScreenGui?
	local ui = StarterGui:FindFirstChild("UI")
	if ui == nil then
		return nil
	end
	local live = ui:FindFirstChild("Top5PlayersScreen")
	if live ~= nil and live:IsA("ScreenGui") and live:GetAttribute("Version") == "Top3" then
		return live
	end
	local drafts = ui:FindFirstChild("Drafts")
	local draft = if drafts ~= nil then drafts:FindFirstChild("Top5PlayersScreen_Top3") else nil
	return if draft ~= nil and draft:IsA("ScreenGui") then draft else nil
end

-- The 10-09 top-5 template (parked or still live), for the dispatcher's V1 branch.
local function oldTemplate(): ScreenGui?
	local ui = StarterGui:FindFirstChild("UI")
	local drafts = if ui ~= nil then ui:FindFirstChild("Drafts") else nil
	for _, candidate in { if drafts ~= nil then drafts:FindFirstChild("Top5PlayersScreen_Top5") else nil, if ui ~= nil then ui:FindFirstChild("Top5PlayersScreen") else nil } do
		if candidate ~= nil and candidate:IsA("ScreenGui") and candidate:GetAttribute("Version") ~= "Top3" then
			return candidate
		end
	end
	return nil
end

local function node(root: Instance?, path: string): any
	local current: Instance? = root
	for name in string.gmatch(path, "[^%.]+") do
		current = if current ~= nil then current:FindFirstChild(name) else nil
	end
	return current
end

local function entry(id: number, team: number, rank: number, kills: number, weapon: string?, skin: string?, lifetime: number?, add: number?): any
	return {
		CombatantId = id,
		TeamId = team,
		Rank = rank,
		Score = kills * 100,
		Kills = kills,
		Deaths = 3,
		Assists = 2,
		Captures = 0,
		Returns = 0,
		Headshots = 0,
		Dominations = 0,
		BestStreak = 4,
		WeaponId = weapon,
		Skin = skin,
		Awards = { "Mvp" },
		AwardValues = { 0 },
		DisplayName = "Bot" .. id,
		Lifetime = lifetime,
		LifetimeAdd = add,
	}
end

-- 1st Epic (Ink Sniper), 2nd Rare (Ink Shotgun), 3rd Common (Ink AK); a 4th and 5th the screen never shows.
local ENTRIES = {
	entry(12, 1, 1, 137, "InkSniper", nil, 36203, 137),
	entry(4, 2, 2, 118, "InkShotgun", nil, 12940, 118),
	entry(7, 1, 3, 96, "InkAK", nil, 8411, 96),
	entry(2, 2, 4, 9, "InkPistol", nil, 900, 9),
	entry(9, 1, 5, 3, "InkAK", nil, 40, 3),
}
local NAMES: { [number]: string } = { [12] = "LIAMBORN", [4] = "NightCode", [7] = "Milkyway", [2] = "A1STEAKO", [9] = "diff" }

local function nameOf(id: number): string
	return NAMES[id] or ""
end

type Rig = { Screen: any, Gui: ScreenGui, Host: Folder }

-- A clone whose Screen is laid out at `size` (default 1920 x 1080), bound through the dispatcher.
local function rig(onLobby: (() -> ())?, size: Vector2?, options: any?): Rig
	local host = Instance.new("Folder")
	host.Name = "Top3ScreenSpec"
	host.Archivable = false
	local gui = (template() :: ScreenGui):Clone()
	gui.Archivable = false
	local screen = gui:FindFirstChild("Screen") :: Frame
	local px = size or Vector2.new(1920, 1080)
	screen.AnchorPoint = Vector2.new(0.5, 0.5)
	screen.Position = UDim2.fromOffset(px.X / 2, px.Y / 2)
	screen.Size = UDim2.fromOffset(px.X, px.Y)
	gui.Parent = host
	local binder = Dispatcher.new(gui, onLobby, options or { LowQuality = function()
		return false
	end })
	return { Screen = binder, Gui = gui, Host = host }
end

local function prepared(entries: { any }?, size: Vector2?, options: any?): Rig
	local r = rig(nil, size, options)
	r.Screen:Prepare({ Entries = entries or ENTRIES, NameOf = nameOf, Colors = {} })
	return r
end

local function done(r: Rig)
	r.Screen:Destroy()
	r.Host:Destroy()
end

-- l when rank r's plate is p seconds old
local function lAt(rank: number, p: number): number
	return Top3Screen.plateAt(rank) + p
end

local function centreOf(object: GuiObject): Vector2
	return object.AbsolutePosition + object.AbsoluteSize / 2
end

return function(t: TestKit.Context)
	if template() == nil then
		t.skip("MatchEnd/Top3Screen (the Top3 template is not in this place)", function() end)
		return
	end

	t.describe("Top3Screen template", function()
		t.it("has every part the binder drives, marked Version Top3, disabled, every anchor 0.5", function()
			local gui = template() :: ScreenGui
			t.expect(gui:GetAttribute("Version")).toBe("Top3")
			t.expect(gui.Enabled).toBe(false)
			for _, rank in { "First", "Second", "Third" } do
				local body = "Screen." .. rank .. ".Body"
				for _, path in {
					".Pose",
					".Glow",
					".Plate.Goo",
					".Plate.Glint.UIGradient",
					".Plate.Drop1",
					".Plate.Drop5",
					".Title.Fit",
					".Title.PlaceWord.Text.UIGradient",
					".Title.PlaceWord.Shadow",
					".Title.PlaceWord.Shine.UIGradient",
					".Title.PlaceWord.Pose",
					".Title.PlayerName.Text",
					".Title.PlayerName.Shadow",
					".Splatters.Text",
					".Splatters.Pose",
					".Lifetime.Text.UIGradient",
					".Lifetime.Pose",
					".Using.Fit",
					".Using.Label.Text",
					".Using.Weapon.Text.UIGradient",
					".Using.Weapon.Shine",
					".Using.Weapon.Glow.UIStroke",
					".Using.Weapon.Pose",
					".Plus.Text",
					".Plus.Pose",
					".Sparkles.Spark1.Rim",
					".Sparkles.Spark5.Rim",
				} do
					if node(gui, body .. path) == nil then
						t.fail("the template is missing " .. body .. path)
					end
				end
			end
			t.expect((node(gui, "Screen.LobbyBtn") :: Instance):IsA("GuiButton")).toBe(true)
			t.expect(node(gui, "Screen.XpStrip.LevelUp.Text")).never.toBeNil()
			t.expect((node(gui, "Screen.Version") :: Instance):IsA("TextLabel")).toBe(true)
			for _, d in gui:GetDescendants() do
				if d:IsA("GuiObject") and d.AnchorPoint ~= Vector2.new(0.5, 0.5) then
					t.fail("anchor not 0.5, 0.5: " .. d:GetFullName())
				end
				if d:GetAttribute(Top3Screen.RuntimeAttribute) ~= nil then
					t.fail("runtime mark in the template: " .. d:GetFullName())
				end
				if d:IsA("TextLabel") and d:GetAttribute("FitLine") == true and d:FindFirstAncestor("Body") ~= nil then
					t.fail("a plate label is still FitLine (UiScale would turn TextScaled back on): " .. d:GetFullName())
				end
			end
		end)

		t.it("keeps the live screen's ScreenGui settings and today's LOBBY / XP strip in the same place", function()
			local gui = template() :: ScreenGui
			local old = oldTemplate()
			if old == nil then
				return
			end
			for _, property in { "IgnoreGuiInset", "ScreenInsets", "ResetOnSpawn", "ZIndexBehavior", "DisplayOrder" } do
				t.expect((gui :: any)[property]).toBe((old :: any)[property])
			end
			for _, path in { "Screen.LobbyBtn", "Screen.XpStrip", "Screen.XpStrip.LevelUp", "Screen.LobbyBtn.Label" } do
				local a, b = node(gui, path) :: GuiObject, node(old, path) :: GuiObject
				t.expect(a.Position).toEqual(b.Position)
				t.expect(a.Size).toEqual(b.Size)
				t.expect(a.ZIndex).toBe(b.ZIndex)
			end
		end)

		t.it("sizes the place groups by the screen's height at the Figma spots", function()
			local gui = template() :: ScreenGui
			local spots = { First = Vector2.new(790, 791), Second = Vector2.new(1277, 669), Third = Vector2.new(303, 669) }
			for name, topLeft in spots do
				local group = node(gui, "Screen." .. name) :: Frame
				local aspect = group:FindFirstChildOfClass("UIAspectRatioConstraint") :: UIAspectRatioConstraint
				t.expect(aspect.AspectType).toBe(Enum.AspectType.ScaleWithParentSize)
				t.expect(aspect.DominantAxis).toBe(Enum.DominantAxis.Height)
				t.expect(group.Position.X.Scale * 1920).toBeCloseTo(topLeft.X + GROUP.X / 2, 0.5)
				t.expect(group.Position.Y.Scale * 1080).toBeCloseTo(topLeft.Y + GROUP.Y / 2, 0.5)
				t.expect(group.Size.Y.Scale * 1080).toBeCloseTo(GROUP.Y, 0.5)
			end
		end)
	end)

	t.describe("Top3Screen dispatcher", function()
		t.it("binds the Top3 design with Top3Screen and the 10-09 one with Top5PlayersScreenV1", function()
			local gui = template() :: ScreenGui
			t.expect(Dispatcher.designOf(gui)).toBe("V2")
			t.expect(Dispatcher.moduleFor(gui).Name).toBe("Top3Screen")
			local old = oldTemplate()
			if old ~= nil then
				t.expect(Dispatcher.designOf(old)).toBe("V1")
				t.expect(Dispatcher.moduleFor(old).Name).toBe("Top5PlayersScreenV1")
			end
			t.expect(Dispatcher.designOf(nil)).toBe("V1")
			t.expect(type(Dispatcher.popAt)).toBe("function") -- V1's statics through the dispatcher
			t.expect(type(Dispatcher.levelAt)).toBe("function")
		end)

		t.it("binds with everything hidden and LOBBY not clickable", function()
			local r = rig()
			local view = r.Screen:Inspect()
			t.expect(view.Design).toBe("Top3")
			t.expect(view.Built).toBe(true)
			t.expect((node(r.Gui, "Screen.First.Body.Plate.Goo") :: ImageLabel).ImageTransparency).toBe(1)
			t.expect((node(r.Gui, "Screen.First.Body.Title.PlayerName.Text") :: TextLabel).TextTransparency).toBe(1)
			t.expect((node(r.Gui, "Screen.LobbyBtn") :: GuiButton).Visible).toBe(false)
			t.expect((node(r.Gui, "Screen.XpStrip") :: GuiObject).Visible).toBe(false)
			done(r)
		end)
	end)

	t.describe("Top3Screen content", function()
		t.it("Prepare shows ranks 1..3 only (0-5 entries) with their names, place words and final numbers", function()
			for count = 0, 5 do
				local r = prepared(table.move(ENTRIES, 1, count, 1, {}))
				local view = r.Screen:Inspect()
				t.expect(view.Count).toBe(math.min(count, 3))
				for rank = 1, 3 do
					t.expect(view.Places[rank].Shown).toBe(rank <= count)
				end
				if count >= 1 then
					t.expect(view.Places[1].Place).toBe("1st")
					t.expect(view.Places[1].Name).toBe("LIAMBORN")
					t.expect((node(r.Gui, "Screen.First.Body.Title.PlayerName.Shadow") :: TextLabel).Text).toBe("LIAMBORN")
				end
				if count >= 3 then
					t.expect(view.Places[3].Place).toBe("3rd")
					t.expect(view.Places[3].Name).toBe("Milkyway")
				end
				done(r)
			end
		end)

		t.it("falls back to the entry's DisplayName when NameOf has none", function()
			local r = rig()
			r.Screen:Prepare({ Entries = { ENTRIES[1] }, NameOf = function(_id: number): string
				return ""
			end, Colors = {} })
			t.expect(r.Screen:Inspect().Places[1].Name).toBe("Bot12")
			done(r)
		end)

		t.it("splatters text: thousands separators and '1 Splatter' (D19)", function()
			t.expect(Top3Screen.splattersText(137)).toBe("137 Splatters")
			t.expect(Top3Screen.splattersText(1)).toBe("1 Splatter")
			t.expect(Top3Screen.splattersText(0)).toBe("0 Splatters")
			t.expect(Top3Screen.splattersText(1234)).toBe("1,234 Splatters")
			t.expect(Top3Screen.lifetimeText(36203)).toBe("36,203 Lifetime")
		end)

		t.it("the gun: name and tier from the catalog, a skin's name first in the skin's tier (R1, R4, D9)", function()
			local name, tier = Top3Screen.weaponOf("InkAK", nil)
			t.expect(name).toBe("Ink AK")
			t.expect(tier).toBe("Common")
			t.expect(select(2, Top3Screen.weaponOf("InkShotgun", nil))).toBe("Rare")
			t.expect(select(2, Top3Screen.weaponOf("InkSniper", nil))).toBe("Epic")
			t.expect(select(2, Top3Screen.weaponOf("InkRPG", nil))).toBe("Legendary")
			t.expect(select(2, Top3Screen.weaponOf("InkBurstRifle", nil))).toBe("Uncommon")
			local koi, koiTier = Top3Screen.weaponOf("InkAK", "InkAK_Koi")
			t.expect(koi).toBe("Koi Ink AK")
			t.expect(koiTier).toBe("Legendary") -- the skin's tier, though the gun is Common
			t.expect(Top3Screen.weaponOf("InkAK", "Default")).toBe("Ink AK")
			t.expect(Top3Screen.weaponOf("InkAK", "NoSuchSkin")).toBe("Ink AK")
			t.expect(Top3Screen.weaponOf(nil, nil)).toBe("Ink AK") -- nil = the puppet's default gun
		end)

		t.it("paints the gun's name in its tier: the frame's top-to-bottom look in ItemRarity's light -> middle stops", function()
			local r = prepared({ entry(1, 1, 1, 5, "InkRPG", nil, 10, 5), entry(2, 1, 2, 4, "InkAK", nil, 10, 4) })
			local legendary = node(r.Gui, "Screen.First.Body.Using.Weapon.Text.UIGradient") :: UIGradient
			local keys = ItemRarity.Gradient.Legendary.Keypoints
			t.expect(legendary.Color.Keypoints[1].Value).toEqual(keys[1].Value)
			t.expect(legendary.Color.Keypoints[#legendary.Color.Keypoints].Value).toEqual(keys[2].Value)
			t.expect(legendary.Rotation).toBe(90)
			local common = node(r.Gui, "Screen.Second.Body.Using.Weapon.Text.UIGradient") :: UIGradient
			t.expect(common.Color.Keypoints[1].Value).toEqual(Color3.fromHex("FFFFFF"))
			t.expect(common.Color.Keypoints[#common.Color.Keypoints].Value).toEqual(Color3.fromHex("999999"))
			local view = r.Screen:Inspect()
			t.expect(view.Places[1].Weapon).toBe("\u{201C}Ink RPG\u{201D}")
			t.expect(view.Places[1].Using).toBe("Using \u{201C}Ink RPG\u{201D}")
			t.expect(view.Places[1].Tier).toBe("Legendary")
			done(r)
		end)
	end)

	t.describe("Top3Screen motion", function()
		t.it("reveals 3rd -> 2nd -> 1st, each PlateDelay after its landing (F12, D2)", function()
			local r = prepared()
			for _, rank in { 3, 2, 1 } do
				local at = Top3Screen.plateAt(rank)
				t.expect(at).toBeCloseTo(TOP3.Land[rank] + TOP3.PlateDelay, 1e-9)
				r.Screen:Render(at - 0.001, false, nil)
				t.expect(r.Screen:Inspect().Places[rank].Alpha).toBe(0)
				r.Screen:Render(at + 0.08, false, nil)
				local view = r.Screen:Inspect()
				t.expect(view.Places[rank].Alpha).toBeGreaterThan(0)
				for better = 1, rank - 1 do
					t.expect(view.Places[better].Alpha).toBe(0) -- better ranks come later
				end
			end
			t.expect(Top3Screen.plateAt(3)).toBeLessThan(Top3Screen.plateAt(2))
			t.expect(Top3Screen.plateAt(2)).toBeLessThan(Top3Screen.plateAt(1))
			done(r)
		end)

		t.it("F1 the goo splats on small, overshoots, settles at 1 with no turn; F2 the droplets fly out", function()
			local r = prepared()
			r.Screen:Render(lAt(1, 0.05), false, nil)
			local early = r.Screen:Inspect().Places[1]
			t.expect(early.PlateScale).toBeLessThan(0.9)
			t.expect(math.abs(early.Rotation)).toBeGreaterThan(1)
			t.expect(early.Drops).toBe(0) -- the droplets wait until p 0.08
			r.Screen:Render(lAt(1, 0.36), false, nil)
			t.expect(r.Screen:Inspect().Places[1].PlateScale).toBeGreaterThan(1.05)
			r.Screen:Render(lAt(1, 1.0), false, nil)
			local settled = r.Screen:Inspect().Places[1]
			t.expect(settled.PlateScale).toBeCloseTo(1, 1e-3)
			t.expect(settled.Rotation).toBeCloseTo(0, 1e-3)
			t.expect(settled.Alpha).toBe(1)
			t.expect(settled.Drops).toBe(5)
			-- the droplets end where Figma draws them
			local drop = node(r.Gui, "Screen.First.Body.Plate.Drop1") :: ImageLabel
			local source = node(template(), "Screen.First.Body.Plate.Drop1") :: ImageLabel
			t.expect(drop.Position).toEqual(source.Position)
			t.expect(drop.Size).toEqual(source.Size)
			done(r)
		end)

		t.it("F3 the place word stamps in then shines; F4 the name slides in", function()
			local r = prepared()
			r.Screen:Render(lAt(1, B.WordAt + 0.05), false, nil)
			local stamp = r.Screen:Inspect().Places[1]
			t.expect(stamp.WordScale).toBeGreaterThan(1.05)
			t.expect(stamp.NameAlpha).toBe(0)
			r.Screen:Render(lAt(1, B.WordShineAt + B.WordShine / 2), false, nil)
			t.expect(r.Screen:Inspect().Places[1].WordShine).toBe(true)
			r.Screen:Render(lAt(1, B.WordShineAt + B.WordShine + 0.05), false, nil)
			local rest = r.Screen:Inspect().Places[1]
			t.expect(rest.WordShine).toBe(false)
			t.expect(rest.WordScale).toBeCloseTo(1, 1e-3)
			t.expect(rest.NameAlpha).toBe(1)
			done(r)
		end)

		-- (2026-10-21, after the live playtest) the name came in from the left and showed under the place word
		t.it("F4 the name slides in from the right and never sits under the place word", function()
			local r = prepared()
			local word = node(r.Gui, "Screen.First.Body.Title.PlaceWord") :: GuiObject
			local name = node(r.Gui, "Screen.First.Body.Title.PlayerName") :: GuiObject
			local function edges(): (number, number)
				local place = r.Screen:Inspect().Places[1]
				local row = place.TitleWidth
				local wordRight = word.Position.X.Scale * row + word.Size.X.Scale * row / 2 * math.max(place.WordScale, 1)
				return wordRight, name.Position.X.Scale * row - name.Size.X.Scale * row / 2
			end
			local first: number? = nil
			for _, dp in { 0, 0.01, 0.03, 0.06, 0.1, 0.15, 0.2, 0.3, 0.5 } do
				r.Screen:Render(lAt(1, B.NameAt + dp), false, nil)
				local wordRight, nameLeft = edges()
				t.expect(nameLeft - wordRight).toBeGreaterThan(9.99)
				first = first or nameLeft
			end
			r.Screen:Render(lAt(1, B.NameAt + B.NameSlide + 0.05), false, nil)
			local wordRight, rest = edges()
			t.expect(rest - wordRight).toBeCloseTo(10, 1e-3)
			t.expect((first :: number) - rest).toBeGreaterThan(B.NameFrom * 0.9)
			done(r)
		end)

		t.it("F5 counts the splatters up from 0 and punches; F6 counts the lifetime from Lifetime - LifetimeAdd under '+N'", function()
			local r = prepared()
			r.Screen:Render(lAt(1, B.SplattersAt), false, nil)
			t.expect(r.Screen:Inspect().Places[1].Splatters).toBe("0 Splatters")
			r.Screen:Render(lAt(1, B.SplattersAt + B.SplattersCount * 0.3), false, nil)
			local middle = tonumber((string.match(r.Screen:Inspect().Places[1].Splatters, "^(%d+)"))) :: number
			t.expect(middle).toBeGreaterThan(0)
			t.expect(middle).toBeLessThan(137)
			r.Screen:Render(lAt(1, B.SplattersPunch + 0.12), false, nil)
			local punch = r.Screen:Inspect().Places[1]
			t.expect(punch.Splatters).toBe("137 Splatters")
			t.expect((node(r.Gui, "Screen.First.Body.Splatters.Pose") :: UIScale).Scale).toBeGreaterThan(1)
			-- lifetime: 36,203 - 137 = 36,066 -> 36,203; "+137" floats over it
			r.Screen:Render(lAt(1, B.LifetimeCountAt), false, nil)
			t.expect(r.Screen:Inspect().Places[1].Lifetime).toBe("36,066 Lifetime")
			r.Screen:Render(lAt(1, B.PlusAt + 0.3), false, nil)
			local plus = r.Screen:Inspect().Places[1]
			t.expect(plus.Plus).toBe("+137")
			t.expect(plus.PlusAlpha).toBeGreaterThan(0.5)
			r.Screen:Render(lAt(1, B.LifetimeCountAt + B.LifetimeCount + 0.01), false, nil)
			t.expect(r.Screen:Inspect().Places[1].Lifetime).toBe("36,203 Lifetime")
			r.Screen:Render(lAt(1, B.PlusAt + B.PlusTime + 0.01), false, nil)
			t.expect(r.Screen:Inspect().Places[1].Plus).toBeNil()
			r.Screen:Render(lAt(1, 3), false, nil)
			t.expect((node(r.Gui, "Screen.First.Body.Splatters.Pose") :: UIScale).Scale).toBe(1)
			t.expect((node(r.Gui, "Screen.First.Body.Lifetime.Pose") :: UIScale).Scale).toBe(1)
			done(r)
		end)

		t.it("a bot (no Lifetime) folds the Lifetime line away and 'Using' moves up a line (D12); no '+N' for 0 added", function()
			local r = prepared({ entry(1, 1, 1, 1, "InkAK", nil, nil, nil), entry(2, 1, 2, 4, "InkAK", nil, 500, 0) })
			r.Screen:Render(lAt(1, 2), false, nil)
			local bot = r.Screen:Inspect().Places[1]
			t.expect(bot.Lifetime).toBeNil()
			t.expect(bot.LifetimeShown).toBe(false)
			t.expect(bot.Splatters).toBe("1 Splatter")
			local lifetimeY = (node(template(), "Screen.First.Body.Lifetime") :: Frame).Position.Y.Scale * GROUP.Y
			t.expect(bot.UsingY).toBeCloseTo(lifetimeY, 0.01)
			r.Screen:Render(lAt(2, B.PlusAt + 0.3), false, nil)
			local none = r.Screen:Inspect().Places[2]
			t.expect(none.Plus).toBeNil()
			t.expect(none.Lifetime).toBe("500 Lifetime")
			done(r)
		end)

		t.it("F7 + R2 / R3: Rare shines once; Epic / Legendary shine again every 3 s with sparkles; Common has none", function()
			local r = prepared()
			-- 1st Epic, 2nd Rare, 3rd Common
			for rank = 1, 3 do
				r.Screen:Render(lAt(rank, B.TierShineAt + 0.2), false, nil)
				local view = r.Screen:Inspect().Places[rank]
				t.expect(view.WeaponShine).toBe(rank ~= 3)
				t.expect(view.WeaponGlow).toBe(rank ~= 3)
			end
			local again = B.TierShineAt + B.TierShine + B.TierEvery + 0.1 -- the second pass
			r.Screen:Render(lAt(1, again), false, nil)
			t.expect(r.Screen:Inspect().Places[1].WeaponShine).toBe(true)
			r.Screen:Render(lAt(2, again), false, nil)
			t.expect(r.Screen:Inspect().Places[2].WeaponShine).toBe(false)
			r.Screen:Render(lAt(1, 2.0), false, nil)
			t.expect(r.Screen:Inspect().Places[1].Sparkles).toBeGreaterThan(0)
			r.Screen:Render(lAt(3, 2.0), false, nil)
			t.expect(r.Screen:Inspect().Places[3].Sparkles).toBe(0)
			t.expect(r.Screen:Inspect().Places[2].Sparkles).toBe(0)
			done(r)
		end)

		t.it("F8 the 1st's glow and F10 the glint come once settled; F9 the plates breathe", function()
			local r = prepared()
			r.Screen:Render(lAt(1, B.IdleAt - 0.01), false, nil)
			t.expect(r.Screen:Inspect().Places[1].Glow).toBe(false)
			r.Screen:Render(lAt(1, B.IdleAt + B.GlintAfter + B.GlintTime / 2), false, nil)
			local view = r.Screen:Inspect()
			t.expect(view.Places[1].Glow).toBe(true)
			t.expect(view.Places[1].Glint).toBe(true)
			t.expect(math.abs(view.Places[1].PlateScale - 1)).toBeGreaterThan(1e-4) -- breathing
			r.Screen:Render(lAt(2, B.IdleAt + 2), false, nil)
			t.expect(r.Screen:Inspect().Places[2].Glow).toBe(false) -- the 1st's only
			r.Screen:Render(lAt(1, B.IdleAt + B.GlintAfter + B.GlintTime + 0.5), false, nil)
			t.expect(r.Screen:Inspect().Places[1].Glint).toBe(false)
			done(r)
		end)

		t.it("F11 the plates dry away at ExitAt", function()
			local r = prepared()
			r.Screen:Render(TOP3.ExitAt - 0.01, false, nil)
			t.expect(r.Screen:Inspect().Places[1].Exit).toBe(1)
			r.Screen:Render(TOP3.ExitAt + 0.15, false, nil)
			local drying = r.Screen:Inspect().Places[1]
			t.expect(drying.Exit).toBeLessThan(1)
			t.expect(drying.Alpha).toBeLessThan(1)
			r.Screen:Render(TOP3.ExitAt + 1, false, nil)
			local gone = r.Screen:Inspect()
			for rank = 1, 3 do
				t.expect(gone.Places[rank].Alpha).toBe(0)
				t.expect(gone.Places[rank].NameAlpha).toBe(0)
			end
			done(r)
		end)

		t.it("low quality: no gold glow and no sparkles (contract rule 9)", function()
			local r = prepared(nil, nil, { LowQuality = function()
				return true
			end })
			t.expect(r.Screen:Inspect().LowQuality).toBe(true)
			r.Screen:Render(lAt(1, 2.5), false, nil)
			local view = r.Screen:Inspect().Places[1]
			t.expect(view.Glow).toBe(false)
			t.expect(view.Sparkles).toBe(0)
			t.expect(view.WeaponGlow).toBe(true) -- the tier glow stays (cheap)
			done(r)
		end)

		t.it("reduced motion: fades only (no splat scale, stamp, shine, glint, flight)", function()
			local r = prepared()
			for _, p in { 0.05, 0.36, B.WordAt + 0.05, B.TierShineAt + 0.2, 2.2 } do
				r.Screen:Render(lAt(1, p), true, nil)
				local view = r.Screen:Inspect().Places[1]
				t.expect(view.PlateScale).toBeCloseTo(1, 1e-6)
				t.expect(view.Rotation).toBe(0)
				t.expect(view.WordScale).toBe(1)
				t.expect(view.WordShine).toBe(false)
				t.expect(view.WeaponShine).toBe(false)
				t.expect(view.Glint).toBe(false)
			end
			done(r)
		end)

		t.it("is pure in time: the same l draws the same frame", function()
			local r = prepared()
			local xp = { Xp = 120, Coins = 40, LeveledUp = true }
			r.Screen:Render(2.3, false, xp)
			local first = r.Screen:Inspect()
			r.Screen:Render(REST, false, xp)
			r.Screen:Render(0.7, false, xp)
			r.Screen:Render(2.3, false, xp)
			local again = r.Screen:Inspect()
			first.Version, again.Version = nil, nil -- the version line carries the live ping
			t.expect(again).toEqual(first)
			done(r)
		end)

		t.it("Reset hides everything again (LOBBY not clickable)", function()
			local r = prepared()
			r.Screen:Render(REST, false, { Xp = 120 })
			r.Screen:Reset()
			local view = r.Screen:Inspect()
			for rank = 1, 3 do
				t.expect(view.Places[rank].Alpha).toBe(0)
				t.expect(view.Places[rank].NameAlpha).toBe(0)
			end
			t.expect(view.Lobby).toBe(false)
			t.expect(view.Xp).toBeNil()
			done(r)
		end)
	end)

	t.describe("Top3Screen placement", function()
		t.it("gives the Figma anchors at rest: the Goo's centre x, FeetDown under each group's top (16:9)", function()
			local r = prepared()
			local points = r.Screen:GetCardPoints()
			t.expect(#points).toBe(3)
			local gooX = (node(template(), "Screen.First.Body.Plate") :: Frame).Position.X.Scale * GROUP.X
			local expected = { Vector2.new(790, 791), Vector2.new(1277, 669), Vector2.new(303, 669) }
			if TOP3.SecondSide == "Left" then
				expected[2], expected[3] = expected[3], expected[2]
			end
			for rank, topLeft in expected do
				t.expect(points[rank].X).toBeCloseTo(topLeft.X + gooX, 0.6)
				t.expect(points[rank].Y).toBeCloseTo(topLeft.Y + TOP3.FeetDown, 0.6)
			end
			-- at rest the plates are drawn there
			r.Screen:Render(REST, false, nil)
			for rank, name in { "First", "Second", "Third" } do
				local group = node(r.Gui, "Screen." .. name) :: Frame
				t.expect(group.AbsolutePosition.X).toBeCloseTo(expected[rank].X, 0.6)
				t.expect(group.AbsolutePosition.Y).toBeCloseTo(expected[rank].Y, 0.6)
			end
			done(r)
		end)

		t.it("2 players split round the centre (D15), 1 in the centre (E2); SecondSide Left swaps the sides", function()
			local spots = { Vector2.new(974, 831), Vector2.new(1461, 709), Vector2.new(487, 709) }
			t.expect(Top3Screen.restAnchor(2, 3, spots, "Right")).toEqual(spots[2])
			t.expect(Top3Screen.restAnchor(2, 3, spots, "Left")).toEqual(spots[3])
			t.expect(Top3Screen.restAnchor(3, 3, spots, "Left")).toEqual(spots[2])
			t.expect(Top3Screen.restAnchor(1, 2, spots, "Right")).toEqual(Vector2.new(730, 831))
			t.expect(Top3Screen.restAnchor(2, 2, spots, "Right")).toEqual(Vector2.new(1190, 709))
			t.expect(Top3Screen.restAnchor(1, 2, spots, "Left")).toEqual(Vector2.new(1190, 831))
			t.expect(Top3Screen.restAnchor(1, 1, spots, "Right")).toEqual(Vector2.new(960, 831))
			local r = prepared(table.move(ENTRIES, 1, 2, 1, {}))
			local points = r.Screen:GetCardPoints()
			t.expect(#points).toBe(2)
			t.expect(points[1].Y).toBeGreaterThan(points[2].Y) -- the 1st in front (lower)
			done(r)
		end)

		t.it("rides the feet: plate r's anchor on feet[r] (D6, M6), nil = its rest spot", function()
			local r = prepared()
			local feet = { Vector2.new(900, 760), nil, Vector2.new(420, 640) }
			r.Screen:Render(REST, false, nil, feet)
			local view = r.Screen:Inspect()
			t.expect(view.Places[1].Anchor.X).toBeCloseTo(900, 0.01)
			t.expect(view.Places[1].Anchor.Y).toBeCloseTo(760, 0.01)
			t.expect(view.Places[3].Anchor.X).toBeCloseTo(420, 0.01)
			local rest = r.Screen:GetCardPoints()
			t.expect(view.Places[2].Anchor.X).toBeCloseTo(rest[2].X, 0.01)
			local group = node(r.Gui, "Screen.First") :: Frame
			local gooX = (node(template(), "Screen.First.Body.Plate") :: Frame).Position.X.Scale * GROUP.X
			t.expect(group.AbsolutePosition.X + gooX).toBeCloseTo(900, 0.6)
			t.expect(group.AbsolutePosition.Y + TOP3.FeetDown).toBeCloseTo(760, 0.6)
			done(r)
		end)

		t.it("keeps the plates on screen when the feet are near an edge", function()
			local r = prepared()
			r.Screen:Render(REST, false, nil, { Vector2.new(-200, 1100), Vector2.new(2100, -50) })
			for _, name in { "First", "Second" } do
				local group = node(r.Gui, "Screen." .. name) :: Frame
				t.expect(group.AbsolutePosition.X).toBeGreaterThan(-0.6)
				t.expect(group.AbsolutePosition.Y).toBeGreaterThan(-0.6)
				t.expect(group.AbsolutePosition.X + group.AbsoluteSize.X).toBeLessThan(1920.6)
				t.expect(group.AbsolutePosition.Y + group.AbsoluteSize.Y).toBeLessThan(1080.6)
			end
			done(r)
		end)

		t.it("scales with the screen's height; a phone gets the PhoneScale minimum", function()
			local tablet = prepared(nil, Vector2.new(1440, 1080))
			tablet.Screen:Render(REST, false, nil)
			t.expect(tablet.Screen:Inspect().Factor).toBeCloseTo(1, 0.01)
			t.expect((node(tablet.Gui, "Screen.First") :: Frame).AbsoluteSize.Y).toBeCloseTo(GROUP.Y, 1)
			done(tablet)
			local phone = prepared(nil, Vector2.new(844, 390))
			phone.Screen:Render(REST, false, nil)
			local view = phone.Screen:Inspect()
			t.expect(view.Phone).toBe(true)
			t.expect(view.Factor).toBeCloseTo(390 / 1080 * Top3Screen.PhoneScale, 0.01)
			t.expect((node(phone.Gui, "Screen.First") :: Frame).AbsoluteSize.Y).toBeCloseTo(GROUP.Y * view.Factor, 1)
			local text = node(phone.Gui, "Screen.First.Body.Splatters.Text") :: TextLabel
			t.expect(text.TextSize).toBe(math.round(28.9 * view.Factor))
			done(phone)
		end)

		t.it("a long name shrinks the title row to fit the bar (E5)", function()
			local r = rig()
			r.Screen:Prepare({ Entries = { ENTRIES[1] }, NameOf = function(_id: number): string
				return "Milkyway_Long_Name20"
			end, Colors = {} })
			r.Screen:Render(REST, false, nil)
			local view = r.Screen:Inspect().Places[1]
			t.expect(view.TitleScale).toBeLessThan(1)
			t.expect(view.TitleWidth * view.TitleScale).toBeLessThan(300.01)
			done(r)
		end)
	end)

	t.describe("Top3Screen LOBBY and XP", function()
		t.it("LOBBY is hidden and inert until ButtonsAt, then calls onLobby", function()
			local calls = 0
			local r = rig(function()
				calls += 1
			end)
			r.Screen:Prepare({ Entries = ENTRIES, NameOf = nameOf, Colors = {} })
			local lobby = node(r.Gui, "Screen.LobbyBtn") :: GuiButton
			local buttons = r.Screen:GetButtons()
			t.expect(#buttons).toBe(1)
			t.expect(buttons[1]).toBe(lobby)
			r.Screen:Render(TOP3.ButtonsAt - 0.01, false, nil)
			t.expect(lobby.Visible).toBe(false)
			UiFx.Activate(lobby)
			t.expect(calls).toBe(0)
			r.Screen:Render(TOP3.ButtonsAt + ResultsTimeline.Beats.XpFade, false, nil)
			t.expect(lobby.Visible).toBe(true)
			t.expect(r.Screen:Inspect().LobbyAlpha).toBe(1)
			UiFx.Activate(lobby)
			t.expect(calls).toBe(1)
			r.Screen:Reset()
			UiFx.Activate(lobby)
			t.expect(calls).toBe(1)
			r.Screen:Destroy()
			UiFx.Activate(lobby)
			t.expect(calls).toBe(1)
			r.Host:Destroy()
		end)

		t.it("the XP strip: hidden without a reward, counts from 0 at ButtonsAt, LEVEL UP! after the count", function()
			local r = prepared()
			local strip = node(r.Gui, "Screen.XpStrip") :: GuiObject
			r.Screen:Render(REST, false, nil)
			t.expect(strip.Visible).toBe(false)
			local xp = { Xp = 120, Coins = 40, LeveledUp = false }
			r.Screen:Render(TOP3.ButtonsAt, false, xp)
			t.expect(strip.Visible).toBe(true)
			t.expect((node(r.Gui, "Screen.XpStrip.Text") :: TextLabel).Text).toBe("+0 XP  +0 COINS")
			r.Screen:Render(Top3Screen.levelAt(), false, xp)
			t.expect((node(r.Gui, "Screen.XpStrip.Text") :: TextLabel).Text).toBe("+120 XP  +40 COINS")
			t.expect(r.Screen:Inspect().LevelUp).toBe(0)
			local leveled = { Xp = 1250, Coins = 0, LeveledUp = true }
			r.Screen:Render(Top3Screen.levelAt() + 0.02, false, leveled)
			t.expect(r.Screen:Inspect().LevelScale).toBeGreaterThan(1)
			r.Screen:Render(Top3Screen.levelAt() + 0.5, false, leveled)
			t.expect(r.Screen:Inspect().LevelUp).toBe(1)
			t.expect((node(r.Gui, "Screen.XpStrip.Text") :: TextLabel).Text).toBe("+1,250 XP")
			done(r)
		end)

		t.it("the version line shows from the reveal (D17)", function()
			local r = prepared()
			r.Screen:Render(-1, false, nil)
			t.expect(r.Screen:Inspect().VersionAlpha).toBe(0)
			r.Screen:Render(0.5, false, nil)
			local view = r.Screen:Inspect()
			t.expect(view.VersionAlpha).toBe(1)
			t.expect(string.sub(view.Version, 1, 1)).toBe("v")
			done(r)
		end)
	end)

	t.describe("Top3Screen lifecycle", function()
		t.it("Destroy puts the authored look back and leaves no runtime instance", function()
			local r = prepared()
			r.Screen:Render(lAt(1, 0.4), false, nil, { Vector2.new(600, 700) })
			r.Screen:Destroy()
			local source = template() :: ScreenGui
			for _, path in { "Screen.First", "Screen.First.Body", "Screen.First.Body.Plate", "Screen.First.Body.Plate.Drop2", "Screen.First.Body.Title" } do
				local a, b = node(r.Gui, path) :: GuiObject, node(source, path) :: GuiObject
				t.expect(a.Position).toEqual(b.Position)
				t.expect(a.Size).toEqual(b.Size)
				t.expect(a.Rotation).toBe(b.Rotation)
			end
			t.expect((node(r.Gui, "Screen.First.Body.Plate.Goo") :: ImageLabel).ImageTransparency).toBe(0)
			for _, d in r.Gui:GetDescendants() do
				if d:GetAttribute(Top3Screen.RuntimeAttribute) == true then
					t.fail("runtime instance left: " .. d:GetFullName())
				end
			end
			r.Host:Destroy()
		end)
	end)
end
