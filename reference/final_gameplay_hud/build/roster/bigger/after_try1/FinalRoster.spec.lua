--!strict
-- Hud/FinalRoster (2026-10-21, FinalGameplayHUD build, piece "roster"; reference/final_gameplay_hud/PLAN.md §5,
-- build/roster/CHANGES.md) — MatchHud.Screens.GameplayHUDNew.Final.Roster on a fake Screen tree with a fake 8 v 8 round,
-- stepped on its own clock: the top 10 by kills across both teams in their inks (D6), you on the 10th card with your real
-- place, a yellow rank and your breathe + gold glow (R5, D7; the user 10-23: no ▼), each headshot straight on its splat
-- (no dark well) or a person icon in the ink, the frame's numbers and the §2b size, the entrance from 1st outward (R1), a splat's
-- punch + spray and the GooFx switch (R2), slides, hops and flips (R3), the trophy's jump to a new 1st (R4), splatted and
-- respawn (R6 / R7), joins and leaves (R8), phones (R9, D29), the open map, the parts built when the template has none,
-- a template's own Top10, Reset and Destroy.
-- (2026-10-29) the row as it ships: x1.15 growing downward, the real top 10 (one card per player, at most 10), no glow and
-- a white rank for you; Top10's YouOnLast / YouHighlight bring the 10-21 / 10-23 looks back (the older cases turn them on).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")
local StarterPlayer = game:GetService("StarterPlayer")

local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local MatchHudFolder = StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.MatchHud
local FinalFolder = MatchHudFolder.Screens.GameplayHUDNew.Final
local Roster = require(FinalFolder.Roster)
local Goo = require(FinalFolder.Goo)
local Store = require(MatchHudFolder.Store)
local Ui = require(MatchHudFolder.Ui)
local KillBarModel = require(MatchHudFolder.Models.KillBarModel)

local ATTR = Keys.CombatantAttributes
local LIME = Color3.fromHex("#a6f01a")
local MAGENTA = Color3.fromHex("#e02cd8")
local GOLD = Color3.fromRGB(255, 222, 54)
local DT = 1 / 60

-- 16 participants (8 v 8, odd ids lime): id i has 20 - i kills (id 2 leads with 18); you are id 1 (lime) with 6 kills,
-- level with id 14 and ahead of it by name: 13th
local function world(): any
	local store = Store.new()
	store:SetTeam(1, "Lime", LIME)
	store:SetTeam(2, "Magenta", MAGENTA)
	for id = 1, 16 do
		store:ApplyAttribute(id, ATTR.DisplayName, string.format("P%02d", id))
		store:ApplyAttribute(id, ATTR.TeamId, if id % 2 == 1 then 1 else 2)
		store:ApplyAttribute(id, ATTR.Kills, if id == 1 then 6 else 20 - id)
		store:ApplyAttribute(id, ATTR.HP, 200)
		store:ApplyAttribute(id, ATTR.MaxHP, 200)
		store:ApplyAttribute(id, ATTR.Alive, true)
	end
	store:SetPlayerAttribute(Keys.PlayerAttributes.CombatantId, 1)
	return store
end

-- a detached HUD copy: ScreenGui > Screen (1920 x 1080 design)
local function screen(): (ScreenGui, Frame)
	local gui = Instance.new("ScreenGui")
	gui.Name = "FinalRosterSpec"
	gui:SetAttribute("DesignWidth", 1920)
	gui:SetAttribute("DesignHeight", 1080)
	local root = Instance.new("Frame")
	root.Name = "Screen"
	root.AnchorPoint = Vector2.new(0.5, 0.5)
	root.Position = UDim2.fromScale(0.5, 0.5)
	root.Size = UDim2.fromScale(1, 1)
	root.BackgroundTransparency = 1
	root.Parent = gui
	return gui, root
end

type Rig = { Gui: ScreenGui, Root: Frame, Store: any, Roster: any, T: number, Device: string, MapOpen: boolean }

-- (2026-10-29) `fresh`: the row as it ships (no glow or yellow rank, the real top 10). Without it the rig turns on Top10's
-- YouOnLast and YouHighlight: the 10-21 / 10-23 rules these cases were written for, now the switches' old looks.
local function rig(store: any?, motion: any?, root: Frame?, gui: ScreenGui?, reduced: (() -> boolean)?, fresh: boolean?): Rig
	local g, r = gui, root
	if g == nil or r == nil then
		g, r = screen()
	end
	local s = store or world()
	local roster = Roster.new({
		Root = r,
		Store = s,
		Goo = Goo,
		Motion = motion,
		Reduced = reduced,
		Lib = { Ui = Ui, KillBarModel = KillBarModel },
	})
	local top = (r :: Frame):FindFirstChild("Top10")
	if not fresh and top ~= nil then
		top:SetAttribute("YouOnLast", true)
		top:SetAttribute("YouHighlight", true)
	end
	return { Gui = g :: ScreenGui, Root = r :: Frame, Store = s, Roster = roster, T = 0, Device = "KeyboardMouse", MapOpen = false }
end

-- step the row `seconds` on the rig's clock (60 fps)
local function run(x: Rig, seconds: number)
	local stop = x.T + seconds
	while x.T < stop - 1e-9 do
		local dt = math.min(DT, stop - x.T)
		x.T += dt
		x.Roster:Step({ Dt = dt, Now = x.T, ServerNow = x.T, Device = x.Device }, { MapOpen = x.MapOpen }, nil)
	end
end

local function top10(x: Rig): Instance
	return x.Root:FindFirstChild("Top10") :: Instance
end
local function cardsIn(x: Rig): { Instance }
	local out = {}
	for _, c in top10(x):GetChildren() do
		if string.sub(c.Name, 1, 5) == "Card_" then
			table.insert(out, c)
		end
	end
	return out
end
local function textOf(node: Instance?): string
	if node == nil then
		return ""
	end
	local label = if node:IsA("TextLabel") then node else node:FindFirstChild("Text")
	return if label ~= nil and label:IsA("TextLabel") then label.Text else ""
end
local function colorOf(node: Instance?): Color3?
	if node == nil then
		return nil
	end
	local label = if node:IsA("TextLabel") then node else node:FindFirstChild("Text")
	return if label ~= nil and label:IsA("TextLabel") then label.TextColor3 else nil
end
local function screenX(frameX: number): number
	return (Roster.toScreen(frameX, Roster.CardY))
end

-- the Final template: the live GameplayHUDScreen once it says Design = "Final", else the draft
local function finalTemplate(): ScreenGui?
	local ui = StarterGui:FindFirstChild("UI")
	local live = if ui ~= nil then ui:FindFirstChild("GameplayHUDScreen") else nil
	if live ~= nil and live:IsA("ScreenGui") and live:GetAttribute("Design") == "Final" then
		return live
	end
	local drafts = if ui ~= nil then ui:FindFirstChild("Drafts") else nil
	local draft = if drafts ~= nil then drafts:FindFirstChild("GameplayHUDScreen_Final") else nil
	return if draft ~= nil and draft:IsA("ScreenGui") then draft else nil
end

return function(t: TestKit.Context)
	t.describe("FinalRoster", function()
		t.it("keeps the frame's numbers: slots, the x0.85 row 12 px under the Points splats grown x1.15 downward, ranks, the spring, the grey", function()
			t.expect(Roster.slotX(1, 7)).toBeCloseTo(690, 1e-6)
			t.expect(Roster.slotX(2, 7)).toBeCloseTo(792, 1e-6)
			t.expect(Roster.slotX(7, 7)).toBeCloseTo(1236, 1e-6)
			-- every count stays centred on the drawn row (963 frame px; a lone 1st card at 956.4)
			for _, n in { 2, 4, 6, 10 } do
				t.expect((Roster.slotX(1, n) + Roster.slotX(n, n)) / 2).toBeCloseTo(963, 1e-6)
			end
			t.expect(Roster.slotX(1, 1)).toBeCloseTo(956.4, 1e-6)
			-- (§2b) x0.85 toward (960, 176), the row's top (176 as drawn) 12 px under the x0.9 Points splats (164); (2026-10-29,
			-- the user's "a little bit bigger") x1.15 more (Roster.Grow), the cards' top kept where x0.85 put it: the row grows down
			t.expect(Roster.Grow).toBe(1.15)
			t.expect(Roster.Scale).toBeCloseTo(0.85 * 1.15, 1e-9)
			local cardTop = Roster.CardY - Roster.CardSize / 2
			local _, topY = Roster.toScreen(960, cardTop)
			t.expect(topY).toBeCloseTo(176 + (cardTop - 176) * 0.85 + (10 + (164 - 10) * 0.9 + 12 - 176), 1e-6)
			t.expect(topY).toBeCloseTo(153.375, 1e-6)
			t.expect(select(2, Roster.toScreen(960, Roster.CardY))).toBeCloseTo(211.0475, 1e-6)
			local ax, ay = Roster.toScreen(960, 176)
			t.expect(ax).toBeCloseTo(960, 1e-6)
			local bx, by = Roster.toScreen(1060, 276)
			t.expect(bx).toBeCloseTo(960 + 100 * 0.9775, 1e-6)
			t.expect(by).toBeCloseTo(ay + 97.75, 1e-6)
			for _, case in { { 1, 1, "1st" }, { 2, 2, "2nd" }, { 3, 3, "3rd" }, { 4, 4, "4th" }, { 10, 11, "11th" }, { 10, 12, "12th" }, { 10, 13, "13th" }, { 10, 21, "21st" }, { 10, 22, "22nd" }, { 10, 23, "23rd" }, { 10, 111, "111th" } } do
				t.expect(Roster.rankText(case[1], case[2])).toBe(case[3])
			end
			-- the slide (k 170, c 26): there in about 0.35 s, never past it
			local x, v, most = 0, 0, 0
			for _ = 1, 21 do
				x, v = Roster.spring(x, v, 100, 170, 26, DT)
				most = math.max(most, x)
			end
			t.expect(x > 80).toBe(true)
			for _ = 1, 60 do
				x, v = Roster.spring(x, v, 100, 170, 26, DT)
				most = math.max(most, x)
			end
			t.expect(most <= 100.01).toBe(true)
			t.expect(x).toBeCloseTo(100, 0.5)
			-- a splatted card: grey and darker
			t.expect(Roster.filter(LIME, 0)).toBe(LIME)
			local grey = Roster.filter(LIME, 1)
			t.expect(math.abs(grey.R - grey.G) < 0.12 and math.abs(grey.G - grey.B) < 0.12).toBe(true)
			t.expect(grey.G < LIME.G).toBe(true)
		end)

		t.it("builds Top10, its hidden CardTemplate, the trophy and your glow when the template has none; Destroy takes them", function()
			local x = rig()
			local top = top10(x)
			t.expect(top ~= nil).toBe(true)
			t.expect(top:FindFirstChildOfClass("UIAspectRatioConstraint") ~= nil).toBe(true)
			local template = top:FindFirstChild("CardTemplate") :: GuiObject
			t.expect(template ~= nil and template.Visible == false).toBe(true)
			for _, name in { "Splat", "Gloss", "Avatar", "Glyph", "Hit", "Cross", "Ring", "Rank", "Kills" } do
				if template:FindFirstChild(name, true) == nil then
					t.fail("CardTemplate has no " .. name)
				end
			end
			-- (10-23) no dark well: the headshot straight on the card, its hit flash on it
			t.expect(template:FindFirstChild("Well", true)).toBeNil()
			local avatar = template:FindFirstChild("Avatar") :: Instance
			t.expect(avatar ~= nil and avatar:FindFirstChild("Hit") ~= nil).toBe(true)
			t.expect((template:FindFirstChild("Splat") :: Instance):GetAttribute("InkTint")).toBe(true)
			t.expect((template:FindFirstChild("Cross", true) :: TextLabel).Text).toBe("X") -- (Fredoka One has no ✕)
			-- the trophy is the import's picture (R36)
			local trophy = top:FindFirstChild("Trophy") :: Instance
			t.expect(trophy ~= nil and trophy:IsA("ImageLabel")).toBe(true)
			t.expect((trophy :: ImageLabel).Image).toBe(Roster.Art.Trophy)
			t.expect(top:FindFirstChild("YouGlow") ~= nil).toBe(true)
			t.expect(top:FindFirstChild("YouMark")).toBeNil()
			local off = 0
			for _, d in top:GetDescendants() do
				if d:IsA("GuiObject") and (d.AnchorPoint.X ~= 0.5 or d.AnchorPoint.Y ~= 0.5) then
					off += 1
				end
			end
			t.expect(off).toBe(0)
			local built = x.Roster:Inspect().Built
			t.expect(built.Top10 and built.CardTemplate and built.Trophy and built.YouGlow).toBe(true)
			run(x, 1.2)
			t.expect(#cardsIn(x)).toBe(10)
			x.Roster:Destroy()
			task.wait()
			t.expect(x.Root:FindFirstChild("Top10")).toBeNil()
			x.Gui:Destroy()
		end)

		t.it("ranks the top 10 by kills across both teams in their inks; you are the 10th card as 13th, yellow, with your glow", function()
			local x = rig()
			run(x, 1.2)
			local i = x.Roster:Inspect()
			t.expect(i.Count).toBe(10)
			t.expect(i.Slots).toBe(10)
			for slot = 1, 9 do
				t.expect(i.Cards[slot].Id).toBe(slot + 1) -- id 2 (18) 1st ... id 10 (10) 9th
				t.expect(i.Cards[slot].Place).toBe(slot)
				t.expect(i.Cards[slot].Local).toBe(false)
			end
			t.expect(i.Cards[1].Rank).toBe("1st")
			t.expect(i.Cards[2].Rank).toBe("2nd")
			t.expect(i.Cards[9].Rank).toBe("9th")
			t.expect(i.Cards[10].Id).toBe(1)
			t.expect(i.Cards[10].Place).toBe(13)
			t.expect(i.Cards[10].Rank).toBe("13th")
			t.expect(i.Cards[10].Local).toBe(true)
			t.expect(i.You.Slot).toBe(10)
			-- team inks (id 2 magenta, id 3 lime); kills in the ink
			t.expect(i.Cards[1].Ink).toBe(MAGENTA:ToHex())
			t.expect(i.Cards[2].Ink).toBe(LIME:ToHex())
			local card3 = top10(x):FindFirstChild("Card_3") :: Instance
			t.expect(textOf(card3:FindFirstChild("Kills", true))).toBe("17")
			t.expect(colorOf(card3:FindFirstChild("Kills", true))).toBe(LIME)
			t.expect(textOf(card3:FindFirstChild("Rank", true))).toBe("2nd")
			t.expect(colorOf(card3:FindFirstChild("Rank", true))).toBe(Color3.new(1, 1, 1))
			local splat = card3:FindFirstChild("Splat", true) :: ImageLabel
			t.expect(splat.ImageColor3).toBe(LIME)
			-- the 1st card has no rank text (the trophy); yours is yellow
			local first = top10(x):FindFirstChild("Card_2") :: Instance
			t.expect((first:FindFirstChild("Rank", true) :: GuiObject).Visible).toBe(false)
			local mine = top10(x):FindFirstChild("Card_1") :: Instance
			t.expect(textOf(mine:FindFirstChild("Rank", true))).toBe("13th")
			t.expect(colorOf(mine:FindFirstChild("Rank", true))).toBe(GOLD)
			-- sizes (x0.85 x1.15): the 1st card 136, the rest 118; the row centred on the drawn row
			t.expect(i.Cards[1].Size).toBeCloseTo(136 * Roster.Scale, 0.05)
			t.expect(i.Cards[2].Size).toBeCloseTo(118 * Roster.Scale, 0.05)
			t.expect((i.Cards[1].X + i.Cards[10].X) / 2).toBeCloseTo(screenX(963), 0.1)
			t.expect(i.Cards[1].Y).toBeCloseTo(select(2, Roster.toScreen(0, Roster.CardY)), 0.1)
			-- the trophy rides the 1st card (top left)
			t.expect(i.Trophy.Shown).toBe(true)
			local tx, ty = Roster.toScreen(Roster.slotX(1, 10) - 32.5, Roster.CardY - 32)
			t.expect(i.Trophy.X).toBeCloseTo(tx, 0.2)
			t.expect(i.Trophy.Y).toBeCloseTo(ty, 0.2)
			-- (D7, 10-23) yours: a gold glow centred under your card, below every card (it never covers one), greyed with it
			t.expect(i.YouGlow.Shown).toBe(true)
			local glow = top10(x):FindFirstChild("YouGlow") :: GuiObject
			local r = i.Rect
			t.expect(r.X + glow.Position.X.Scale * r.W).toBeCloseTo(i.Cards[10].X, 0.2)
			t.expect(r.Y + glow.Position.Y.Scale * r.H).toBeCloseTo(i.Cards[10].Y, 0.2)
			t.expect(glow.BackgroundColor3).toBe(GOLD)
			for _, card in cardsIn(x) do
				t.expect(glow.ZIndex < (card :: GuiObject).ZIndex).toBe(true)
			end
			x.Store:ApplyAttribute(1, ATTR.Alive, false)
			run(x, 0.5)
			t.expect(glow.BackgroundColor3).toBe(Roster.filter(GOLD, 1))
			-- each card lives in Top10's rect
			local frame = top10(x):FindFirstChild("Card_2") :: GuiObject
			t.expect(r.X + frame.Position.X.Scale * r.W).toBeCloseTo(i.Cards[1].X, 0.05)
			t.expect(frame.Size.X.Scale * r.W).toBeCloseTo(136 * Roster.Scale, 0.05)
			x.Roster:Destroy()
			x.Gui:Destroy()
		end)

		t.it("on phones shows the top 5 + you (D29); PhoneLayout = false keeps 10", function()
			local x = rig()
			x.Device = "Touch"
			run(x, 1.2)
			local i = x.Roster:Inspect()
			t.expect(i.Slots).toBe(6)
			t.expect(i.Count).toBe(6)
			t.expect(i.Cards[5].Id).toBe(6)
			t.expect(i.Cards[6].Id).toBe(1)
			t.expect(i.Cards[6].Rank).toBe("13th")
			t.expect(#cardsIn(x)).toBe(6)
			t.expect((i.Cards[1].X + i.Cards[6].X) / 2).toBeCloseTo(screenX(963), 0.1)
			x.Root:SetAttribute("PhoneLayout", false)
			run(x, 1)
			t.expect(x.Roster:Inspect().Count).toBe(10)
			x.Root:SetAttribute("PhoneLayout", nil)
			run(x, 0.6) -- the four extra cards dry away
			t.expect(#cardsIn(x)).toBe(6)
			x.Roster:Destroy()
			x.Gui:Destroy()
		end)

		t.it("pops the cards in from 1st outward at the HUD's entrance, then drops the trophy on (R1)", function()
			local introAt = 0.0
			local motion = {
				Since = function(_self: any, _key: string, now: number): number?
					return now - introAt
				end,
			}
			local x = rig(nil, motion)
			run(x, 0.42) -- 0.07 s into the row's entrance (0.35 s after the cue)
			local i = x.Roster:Inspect()
			t.expect(i.Cards[1].Scale > 0).toBe(true)
			t.expect(i.Cards[1].Visible).toBe(true)
			t.expect(i.Cards[3].Visible).toBe(false) -- (its turn comes 0.1 s after the 1st's)
			t.expect(i.Cards[10].Visible).toBe(false)
			t.expect(i.Trophy.Shown).toBe(false)
			run(x, 0.43) -- 0.5 s in: the trophy has dropped on, the last cards are popping
			i = x.Roster:Inspect()
			t.expect(i.Trophy.Shown).toBe(true)
			t.expect(i.Cards[10].Visible).toBe(true)
			run(x, 1.2)
			i = x.Roster:Inspect()
			for slot = 1, 9 do
				t.expect(i.Cards[slot].Scale).toBeCloseTo(1, 0.001)
			end
			t.expect(i.Cards[10].Scale).toBeCloseTo(1 + Roster.Breathe * i.YouGlow.Breath, 0.002) -- (yours breathes)
			x.Roster:Destroy()
			x.Gui:Destroy()
		end)

		t.it("punches and sprays the killer's card once per splat, whichever comes first (R2); GooFx = false sprays nothing", function()
			local x = rig()
			run(x, 1.2)
			-- the event first, then the record
			x.Roster:OnEvent("CombatantEliminated", { KillerId = 3, VictimId = 16 }, x.T)
			t.expect(x.Roster:Inspect().Sprays).toBe(1)
			run(x, 0.08)
			t.expect(x.Roster:Inspect().Cards[2].Scale > 1.05).toBe(true)
			local drops = 0
			for _, d in (top10(x):FindFirstChild("RosterFx") :: Instance):GetChildren() do
				if d:IsA("Frame") and d.Visible then
					drops += 1
				end
			end
			t.expect(drops > 0).toBe(true)
			x.Store:ApplyAttribute(3, ATTR.Kills, 18)
			run(x, 0.5)
			t.expect(x.Roster:Inspect().Sprays).toBe(1)
			t.expect(x.Roster:Inspect().Cards[2].Scale).toBeCloseTo(1, 0.001)
			-- the record first, then the event
			x.Store:ApplyAttribute(5, ATTR.Kills, 16)
			run(x, 0.05)
			t.expect(x.Roster:Inspect().Sprays).toBe(2)
			x.Roster:OnEvent("CombatantEliminated", { KillerId = 5, VictimId = 15 }, x.T)
			t.expect(x.Roster:Inspect().Sprays).toBe(2)
			-- the flat look (D26)
			run(x, 1)
			x.Root:SetAttribute("GooFx", false)
			x.Roster:OnEvent("CombatantEliminated", { KillerId = 7, VictimId = 15 }, x.T)
			t.expect(x.Roster:Inspect().Sprays).toBe(2)
			x.Roster:Destroy()
			x.Gui:Destroy()
		end)

		t.it("greys, shrinks and droops a splatted card under an ✕; a respawn brings the colour back with a pop and a ring (R6, R7)", function()
			local x = rig()
			run(x, 1.2)
			-- id 4 (magenta, 3rd) splatted by the event; the record follows
			x.Roster:OnEvent("CombatantEliminated", { KillerId = 3, VictimId = 4 }, x.T)
			run(x, 0.1)
			x.Store:ApplyAttribute(4, ATTR.Alive, false)
			run(x, 0.4)
			local c = x.Roster:Inspect().Cards[3]
			t.expect(c.Id).toBe(4)
			t.expect(c.Grey).toBeCloseTo(1, 0.001)
			t.expect(c.Scale).toBeCloseTo(0.86, 0.001)
			t.expect(c.Rotation).toBeCloseTo(7, 0.01) -- theirs droop right
			local card4 = top10(x):FindFirstChild("Card_4") :: Instance
			local cross = card4:FindFirstChild("Cross", true) :: TextLabel
			t.expect(cross.Visible).toBe(true)
			t.expect(cross.TextTransparency).toBeCloseTo(0, 0.001)
			local splat = card4:FindFirstChild("Splat", true) :: ImageLabel
			t.expect(splat.ImageColor3).toBe(Roster.filter(MAGENTA, 1))
			-- a teammate of yours droops left
			x.Store:ApplyAttribute(3, ATTR.Alive, false)
			run(x, 0.5)
			t.expect(x.Roster:Inspect().Cards[2].Rotation).toBeCloseTo(-7, 0.01)
			-- the respawn
			x.Store:ApplyAttribute(4, ATTR.Alive, true)
			run(x, 0.2)
			c = x.Roster:Inspect().Cards[3]
			t.expect(c.Scale > 1.1).toBe(true)
			t.expect((card4:FindFirstChild("Ring", true) :: GuiObject).Visible).toBe(true)
			run(x, 0.5)
			c = x.Roster:Inspect().Cards[3]
			t.expect(c.Grey).toBe(0)
			t.expect(c.Scale).toBeCloseTo(1, 0.001)
			t.expect(c.Rotation).toBeCloseTo(0, 0.01)
			t.expect(cross.Visible).toBe(false)
			t.expect((card4:FindFirstChild("Ring", true) :: GuiObject).Visible).toBe(false)
			t.expect(splat.ImageColor3).toBe(MAGENTA)
			-- someone splatted at first sight is grey at once
			local store = world()
			store:ApplyAttribute(5, ATTR.Alive, false)
			local y = rig(store)
			run(y, 1.2)
			t.expect(y.Roster:Inspect().Cards[4].Grey).toBe(1)
			y.Roster:Destroy()
			y.Gui:Destroy()
			x.Roster:Destroy()
			x.Gui:Destroy()
		end)

		t.it("slides a climber on a spring with a hop and hands the trophy to a new 1st in an arc with two sparkles (R3, R4)", function()
			local x = rig()
			run(x, 1.2)
			local before = x.Roster:Inspect()
			local restY = before.Cards[3].Y
			local trophyY = before.Trophy.Y
			-- id 4 (3rd) takes 1st
			x.Store:ApplyAttribute(4, ATTR.Kills, 19)
			run(x, 0.15)
			local i = x.Roster:Inspect()
			t.expect(i.FirstId).toBe(4)
			t.expect(i.Cards[1].Id).toBe(4)
			t.expect(i.Cards[1].Rank).toBe("1st")
			t.expect(i.Cards[2].Id).toBe(2)
			t.expect(i.Cards[2].Rank).toBe("2nd")
			t.expect(i.Cards[1].X > screenX(Roster.slotX(1, 10)) + 5).toBe(true) -- still sliding
			t.expect(i.Cards[1].X < before.Cards[3].X).toBe(true)
			local card4 = top10(x):FindFirstChild("Card_4") :: GuiObject
			local r = i.Rect
			t.expect(r.Y + card4.Position.Y.Scale * r.H < restY - 3).toBe(true) -- the hop
			t.expect(i.Trophy.Jumping).toBe(true)
			t.expect(i.Trophy.Y < trophyY - 10).toBe(true) -- up in its arc
			t.expect(i.Sparkles).toBe(0)
			run(x, 0.6)
			i = x.Roster:Inspect()
			t.expect(i.Trophy.Jumping).toBe(false)
			t.expect(i.Sparkles).toBe(2)
			t.expect(i.Cards[1].X).toBeCloseTo(screenX(Roster.slotX(1, 10)), 0.5)
			t.expect(r.Y + card4.Position.Y.Scale * r.H).toBeCloseTo(restY, 0.2)
			local tx, ty = Roster.toScreen(Roster.slotX(1, 10) - 32.5, Roster.CardY - 32)
			t.expect(i.Trophy.X).toBeCloseTo(tx, 0.6)
			t.expect(i.Trophy.Y).toBeCloseTo(ty, 0.6)
			t.expect(i.Cards[1].Size).toBeCloseTo(136 * Roster.Scale, 0.05)
			t.expect(i.Cards[2].Size).toBeCloseTo(118 * Roster.Scale, 0.05)
			t.expect(textOf((top10(x):FindFirstChild("Card_2") :: Instance):FindFirstChild("Rank", true))).toBe("2nd")
			x.Roster:Destroy()
			x.Gui:Destroy()
		end)

		t.it("slides you up to your place when you climb, the real 10th takes the last card; drop back and the 10th card is you (R5)", function()
			local x = rig()
			run(x, 1.2)
			local before = x.Roster:Inspect()
			t.expect(before.Cards[9].Id).toBe(10)
			t.expect(before.Cards[9].Rank).toBe("9th")
			local fromX = before.Cards[10].X
			x.Store:ApplyAttribute(1, ATTR.Kills, 15) -- level with id 5 and ahead by name: 4th
			run(x, 0.12)
			local i = x.Roster:Inspect()
			t.expect(i.You.Slot).toBe(4)
			t.expect(i.Cards[4].Rank).toBe("4th")
			t.expect(i.Cards[4].X < fromX and i.Cards[4].X > screenX(Roster.slotX(4, 10)) + 5).toBe(true)
			-- the real 10th (id 10, 9th before) takes the last card
			t.expect(i.Cards[10].Id).toBe(10)
			t.expect(i.Cards[10].Rank).toBe("10th")
			t.expect(i.Leaving).toBe(0)
			run(x, 0.8)
			i = x.Roster:Inspect()
			t.expect(i.Cards[4].X).toBeCloseTo(screenX(Roster.slotX(4, 10)), 0.5)
			t.expect(i.Cards[10].X).toBeCloseTo(screenX(Roster.slotX(10, 10)), 0.5)
			local glow = top10(x):FindFirstChild("YouGlow") :: GuiObject
			t.expect(i.Rect.X + glow.Position.X.Scale * i.Rect.W).toBeCloseTo(i.Cards[4].X, 0.6) -- (your glow came along)
			local mine = top10(x):FindFirstChild("Card_1") :: Instance
			t.expect(textOf(mine:FindFirstChild("Rank", true))).toBe("4th")
			t.expect(colorOf(mine:FindFirstChild("Rank", true))).toBe(GOLD)
			-- back down: the 10th card is you again, with your real place
			x.Store:ApplyAttribute(1, ATTR.Kills, 6)
			run(x, 0.8)
			i = x.Roster:Inspect()
			t.expect(i.Cards[10].Id).toBe(1)
			t.expect(i.Cards[10].Rank).toBe("13th")
			t.expect(i.Cards[9].Id).toBe(10)
			t.expect(#cardsIn(x)).toBe(10)
			x.Roster:Destroy()
			x.Gui:Destroy()
		end)

		t.it("pops in a new card at its place and dries a leaver away (R8); the trophy follows the new 1st", function()
			local x = rig()
			run(x, 1.2)
			x.Store:MarkRemoved(2) -- the leader leaves: id 11 (now 9th) gets a card
			run(x, DT)
			local i = x.Roster:Inspect()
			t.expect(i.FirstId).toBe(3)
			t.expect(i.Leaving).toBe(1)
			t.expect(i.Trophy.Jumping).toBe(true)
			t.expect(i.Cards[9].Id).toBe(11)
			t.expect(i.Cards[9].Scale < 1).toBe(true) -- popping in
			t.expect(i.Cards[9].X).toBeCloseTo(screenX(Roster.slotX(9, 10)), 0.06) -- placed, not slid (Inspect rounds to 0.1 px)
			run(x, 0.5)
			t.expect(top10(x):FindFirstChild("Card_2")).toBeNil()
			t.expect(x.Roster:Inspect().Cards[9].Scale).toBeCloseTo(1, 0.001)
			-- a newcomer with 30 kills pops in at 1st; id 11 drops out again
			x.Store:ApplyAttribute(17, ATTR.DisplayName, "P17")
			x.Store:ApplyAttribute(17, ATTR.TeamId, 2)
			x.Store:ApplyAttribute(17, ATTR.Kills, 30)
			run(x, DT)
			i = x.Roster:Inspect()
			t.expect(i.Cards[1].Id).toBe(17)
			t.expect(i.Cards[1].Scale < 1).toBe(true)
			t.expect(i.Cards[1].X).toBeCloseTo(screenX(Roster.slotX(1, 10)), 0.06)
			t.expect(i.Leaving).toBe(1)
			run(x, 0.6)
			t.expect(x.Roster:Inspect().Cards[1].Scale).toBeCloseTo(1, 0.001)
			t.expect(top10(x):FindFirstChild("Card_11")).toBeNil()
			t.expect(#cardsIn(x)).toBe(10)
			x.Roster:Destroy()
			x.Gui:Destroy()
		end)

		t.it("flashes a card's icon when its player loses HP; hides under the open big map", function()
			local x = rig()
			run(x, 1.2)
			x.Store:ApplyAttribute(3, ATTR.HP, 120)
			run(x, DT)
			local hit = (top10(x):FindFirstChild("Card_3") :: Instance):FindFirstChild("Hit", true) :: GuiObject
			t.expect(hit.BackgroundTransparency).toBeCloseTo(0.2, 0.001)
			run(x, 0.2)
			t.expect(hit.BackgroundTransparency).toBeCloseTo(1, 0.001)
			x.MapOpen = true
			run(x, DT)
			t.expect((top10(x) :: GuiObject).Visible).toBe(false)
			t.expect(x.Roster:Inspect().Hidden).toBe(true)
			x.MapOpen = false
			run(x, DT)
			t.expect((top10(x) :: GuiObject).Visible).toBe(true)
			x.Roster:Destroy()
			x.Gui:Destroy()
		end)

		t.it("binds a template's own Top10 (its rect, card, trophy and glow) and leaves them in place on Destroy", function()
			local gui, root = screen()
			local top = Instance.new("Frame")
			top.Name = "Top10"
			top.AnchorPoint = Vector2.new(0.5, 0.5)
			top.Position = UDim2.fromScale(960 / 1920, 200 / 1080)
			top.Size = UDim2.fromScale(1000 / 1920, 160 / 1080)
			top.BackgroundTransparency = 1
			top.Parent = root
			local card = Instance.new("Frame")
			card.Name = "CardTemplate"
			card.AnchorPoint = Vector2.new(0.5, 0.5)
			card.BackgroundTransparency = 1
			card.Parent = top
			local splat = Instance.new("ImageLabel")
			splat.Name = "Splat"
			splat.AnchorPoint = Vector2.new(0.5, 0.5)
			splat.Size = UDim2.fromScale(1, 1)
			splat:SetAttribute("InkTint", true)
			splat.Parent = card
			local avatar = Instance.new("ImageLabel")
			avatar.Name = "Avatar"
			avatar.AnchorPoint = Vector2.new(0.5, 0.5)
			avatar.Parent = card
			for _, name in { "Rank", "Kills", "Cross" } do
				local label = Instance.new("TextLabel")
				label.Name = name
				label.AnchorPoint = Vector2.new(0.5, 0.5)
				label.Parent = card
			end
			local trophy = Instance.new("ImageLabel")
			trophy.Name = "Trophy"
			trophy.AnchorPoint = Vector2.new(0.5, 0.5)
			trophy.Parent = top
			local you = Instance.new("Frame")
			you.Name = "YouGlow"
			you.AnchorPoint = Vector2.new(0.5, 0.5)
			you.Parent = top
			local x = rig(nil, nil, root, gui)
			local i = x.Roster:Inspect()
			t.expect(next(i.Built)).toBeNil()
			t.expect(i.Rect.X).toBeCloseTo(460, 1e-3)
			t.expect(i.Rect.W).toBeCloseTo(1000, 1e-3)
			run(x, 1.2)
			i = x.Roster:Inspect()
			t.expect(i.Count).toBe(10)
			local first = top:FindFirstChild("Card_2") :: GuiObject
			t.expect(460 + first.Position.X.Scale * 1000).toBeCloseTo(i.Cards[1].X, 0.05)
			t.expect(first.Size.X.Scale * 1000).toBeCloseTo(136 * Roster.Scale, 0.05)
			t.expect((first:FindFirstChild("Splat") :: ImageLabel).ImageColor3).toBe(MAGENTA)
			t.expect(textOf(first:FindFirstChild("Kills"))).toBe("18")
			t.expect(trophy.Visible).toBe(true)
			t.expect(trophy.ZIndex > first.ZIndex).toBe(true)
			-- the parts the template's card lacked were added (ring, hit flash, gloss); its own stay as authored
			t.expect(first:FindFirstChild("Ring", true) ~= nil).toBe(true)
			t.expect(first:FindFirstChild("Hit", true) ~= nil).toBe(true)
			t.expect(card:FindFirstChild("Ring", true) ~= nil).toBe(true)
			x.Roster:Destroy()
			task.wait()
			t.expect(root:FindFirstChild("Top10")).toBe(top)
			t.expect(top:FindFirstChild("CardTemplate")).toBe(card)
			t.expect(top:FindFirstChild("Trophy")).toBe(trophy)
			t.expect(top:FindFirstChild("YouGlow")).toBe(you)
			t.expect(top:FindFirstChild("Card_2")).toBeNil()
			t.expect(top:FindFirstChild("RosterFx")).toBeNil()
			-- what it added to the template's card went with it
			t.expect(card:FindFirstChild("Ring", true)).toBeNil()
			t.expect(card:FindFirstChild("Hit", true)).toBeNil()
			t.expect(card:FindFirstChild("Gloss", true)).toBeNil()
			t.expect(card:FindFirstChild("Glyph", true)).toBeNil()
			for _, name in { "Splat", "Avatar", "Rank", "Kills", "Cross" } do
				t.expect(card:FindFirstChild(name, true) ~= nil).toBe(true)
			end
			gui:Destroy()
		end)

		t.it("takes an import's numbered cards as art: all hidden, Card1 the template when there's no CardTemplate", function()
			local gui, root = screen()
			local top = Instance.new("Frame")
			top.Name = "Top10"
			top.AnchorPoint = Vector2.new(0.5, 0.5)
			top.Position = UDim2.fromScale(0.5, 205 / 1080)
			top.Size = UDim2.fromScale(1200 / 1920, 190 / 1080)
			top.BackgroundTransparency = 1
			top.Parent = root
			for n = 1, 3 do
				local card = Instance.new("Frame")
				card.Name = "Card" .. n
				card.AnchorPoint = Vector2.new(0.5, 0.5)
				card.BackgroundTransparency = 1
				card.Parent = top
				local splat = Instance.new("ImageLabel")
				splat.Name = "Splat"
				splat.AnchorPoint = Vector2.new(0.5, 0.5)
				splat:SetAttribute("InkTint", true)
				splat.Parent = card
			end
			local x = rig(nil, nil, root, gui)
			run(x, 1.2)
			for n = 1, 3 do
				t.expect((top:FindFirstChild("Card" .. n) :: GuiObject).Visible).toBe(false)
			end
			t.expect(top:FindFirstChild("CardTemplate")).toBeNil()
			t.expect(x.Roster:Inspect().Count).toBe(10)
			local first = top:FindFirstChild("Card_2") :: Instance
			t.expect((first:FindFirstChild("Splat") :: ImageLabel).ImageColor3).toBe(MAGENTA)
			t.expect(first:FindFirstChild("Avatar") ~= nil and first:FindFirstChild("Glyph") ~= nil).toBe(true) -- completed from the drawn card
			x.Roster:Destroy()
			gui:Destroy()
		end)

		t.it("bakes Top10 as authored parts (Archivable, no runtime mark) that the row then binds instead of building its own", function()
			local gui, root = screen()
			local top = Roster.bake(root) :: Frame
			t.expect(top ~= nil and top.Parent == root).toBe(true)
			t.expect(Roster.bake(root)).toBeNil() -- one already
			local marked, frozen, off = 0, 0, 0
			for _, d in top:GetDescendants() do
				if d:GetAttribute("HudNewRuntime") ~= nil then
					marked += 1
				end
				if not d.Archivable then
					frozen += 1
				end
				if d:IsA("GuiObject") and (d.AnchorPoint.X ~= 0.5 or d.AnchorPoint.Y ~= 0.5) then
					off += 1
				end
			end
			t.expect(marked).toBe(0)
			t.expect(frozen).toBe(0)
			t.expect(off).toBe(0)
			t.expect(top:GetAttribute("HudNewRuntime")).toBeNil()
			local card = top:FindFirstChild("CardTemplate") :: GuiObject
			t.expect(card.Visible).toBe(false)
			t.expect((card:FindFirstChild("Splat") :: ImageLabel).Image).toBe(Roster.Art.CardSplat)
			t.expect((card:FindFirstChild("Gloss") :: ImageLabel).Image).toBe(Roster.Art.CardGloss)
			t.expect(textOf(card:FindFirstChild("Rank"))).toBe("2nd")
			local trophy = top:FindFirstChild("Trophy") :: ImageLabel
			t.expect(trophy.Image).toBe(Roster.Art.Trophy)
			local you = top:FindFirstChild("YouGlow") :: GuiObject
			t.expect(top:FindFirstChild("YouMark")).toBeNil()
			t.expect(card:FindFirstChild("Well", true)).toBeNil()
			-- (2026-10-29) both switches written off, the glow baked hidden (it shows only with YouHighlight)
			t.expect(top:GetAttribute("YouHighlight")).toBe(false)
			t.expect(top:GetAttribute("YouOnLast")).toBe(false)
			t.expect(you.Visible).toBe(false)
			t.expect((card:FindFirstChild("Glyph") :: ImageLabel).Image).toBe(Roster.Art.Glyph)
			-- a clone of the template keeps every part
			local copy = top:Clone()
			t.expect(copy:FindFirstChild("CardTemplate") ~= nil and copy:FindFirstChild("Trophy") ~= nil and copy:FindFirstChild("YouGlow") ~= nil).toBe(true)
			copy:Destroy()
			-- the row binds the baked parts: nothing built, the same trophy and marker
			local x = rig(nil, nil, root, gui)
			t.expect(next(x.Roster:Inspect().Built)).toBeNil()
			run(x, 1.2)
			local i = x.Roster:Inspect()
			t.expect(i.Count).toBe(10)
			t.expect(i.Trophy.Shown).toBe(true)
			t.expect(trophy.Visible).toBe(true)
			t.expect(i.YouGlow.Shown).toBe(true)
			t.expect(you.Visible).toBe(true)
			local first = top:FindFirstChild("Card_2") :: Instance
			t.expect((first:FindFirstChild("Splat") :: ImageLabel).ImageColor3).toBe(MAGENTA)
			t.expect((first:FindFirstChild("Rank") :: GuiObject).Visible).toBe(false) -- (1st: the trophy instead)
			t.expect(textOf((top:FindFirstChild("Card_3") :: Instance):FindFirstChild("Rank"))).toBe("2nd")
			x.Roster:Destroy()
			task.wait()
			-- Destroy leaves the authored parts as they were (no runtime parts left behind)
			t.expect(top.Parent).toBe(root)
			t.expect(top:FindFirstChild("CardTemplate")).toBe(card)
			t.expect(top:FindFirstChild("Trophy")).toBe(trophy)
			t.expect(top:FindFirstChild("YouGlow")).toBe(you)
			for _, d in top:GetDescendants() do
				if d:GetAttribute("HudNewRuntime") ~= nil then
					t.fail("left behind: " .. d:GetFullName())
				end
			end
			gui:Destroy()
		end)

		t.it("binds the Final template's own Top10 (a detached copy): nothing built, 10 cards, the template's trophy", function()
			local template = finalTemplate()
			if template == nil then
				t.fail("no Final template (live GameplayHUDScreen with Design = Final, or Drafts.GameplayHUDScreen_Final)")
				return
			end
			local gui = template:Clone()
			local root = gui:FindFirstChild("Screen") :: Frame
			local top = root:FindFirstChild("Top10") :: GuiObject
			t.expect(top ~= nil).toBe(true)
			t.expect(top:FindFirstChildOfClass("UIAspectRatioConstraint") ~= nil).toBe(true)
			for _, name in { "CardTemplate", "Trophy", "YouGlow" } do
				local part = top:FindFirstChild(name)
				t.expect(part ~= nil).toBe(true)
				t.expect(part ~= nil and part:GetAttribute("HudNewRuntime")).toBeNil()
			end
			-- (10-23) no ▼ and no dark well
			t.expect(top:FindFirstChild("YouMark")).toBeNil()
			t.expect((top:FindFirstChild("CardTemplate") :: Instance):FindFirstChild("Well", true)).toBeNil()
			-- (2026-10-29) rebaked: no glow or yellow rank, the real top 10
			t.expect(top:GetAttribute("YouHighlight")).toBe(false)
			t.expect(top:GetAttribute("YouOnLast")).toBe(false)
			t.expect((top:FindFirstChild("YouGlow") :: GuiObject).Visible).toBe(false)
			local trophy = top:FindFirstChild("Trophy")
			local x = rig(nil, nil, root, gui)
			t.expect(next(x.Roster:Inspect().Built)).toBeNil()
			run(x, 1.2)
			local i = x.Roster:Inspect()
			t.expect(i.Count).toBe(10)
			t.expect(i.Cards[10].Rank).toBe("13th")
			t.expect(top:FindFirstChild("Trophy")).toBe(trophy)
			t.expect(i.Trophy.Shown).toBe(true)
			-- its row's top sits under the Points splats (their bottom at y 148.6); the cards on y 211.0 since they grew x1.15
			t.expect(i.Cards[1].Y).toBeCloseTo(select(2, Roster.toScreen(0, Roster.CardY)), 0.1)
			x.Roster:Destroy()
			gui:Destroy()
		end)

		-- (2026-10-29, the user on the live row: "Remove the glow around the player list to represent you ... & remove the
		-- yellow ..., it should just be the regular color like everything else", "make the Player List a little bit bigger &
		-- it should also show however many players are in the server (If there is more than 10 players then it should just
		-- show the top 10 players")
		t.it("(2026-10-29) shows the real top 10, one card per player, x1.15, no glow and a white rank for you; Top10's switches bring the old looks back", function()
			local x = rig(nil, nil, nil, nil, nil, true)
			run(x, 1.2)
			local i = x.Roster:Inspect()
			t.expect(i.YouHighlight).toBe(false)
			t.expect(i.YouOnLast).toBe(false)
			-- 16 players: the top 10; you (13th) aren't among them
			t.expect(i.Count).toBe(10)
			for slot = 1, 10 do
				t.expect(i.Cards[slot].Id).toBe(slot + 1)
				t.expect(i.Cards[slot].Local).toBe(false)
			end
			t.expect(i.Cards[10].Rank).toBe("10th")
			t.expect(i.You).toBeNil()
			t.expect(top10(x):FindFirstChild("Card_1")).toBeNil()
			t.expect(i.YouGlow.Shown).toBe(false)
			-- x1.15: the 1st card 132.9 px, the rest 115.3, their top where it was (y 153.4), the centre line y 211.0
			t.expect(i.Cards[1].Size).toBeCloseTo(136 * 0.85 * 1.15, 0.05)
			t.expect(i.Cards[2].Size).toBeCloseTo(118 * 0.85 * 1.15, 0.05)
			t.expect(i.Cards[2].Y - i.Cards[2].Size / 2).toBeCloseTo(153.375, 0.1)
			t.expect(i.Cards[1].Y).toBeCloseTo(211.05, 0.1)
			t.expect((i.Cards[1].X + i.Cards[10].X) / 2).toBeCloseTo(screenX(963), 0.1)
			-- phones: the top 6
			x.Device = "Touch"
			run(x, 0.8)
			i = x.Roster:Inspect()
			t.expect(i.Count).toBe(6)
			t.expect(i.Cards[6].Id).toBe(7)
			t.expect(i.You).toBeNil()
			x.Device = "KeyboardMouse"
			run(x, 0.8)
			-- YouOnLast = true: the 10th card is you again (13th); off: the real 10th comes back
			top10(x):SetAttribute("YouOnLast", true)
			run(x, 0.8)
			i = x.Roster:Inspect()
			t.expect(i.YouOnLast).toBe(true)
			t.expect(i.Cards[10].Id).toBe(1)
			t.expect(i.Cards[10].Rank).toBe("13th")
			top10(x):SetAttribute("YouOnLast", false)
			run(x, 0.8)
			t.expect(x.Roster:Inspect().Cards[10].Id).toBe(11)
			-- in the top 10 you're on your own card, white like the rest, no glow, still breathing (the 10-23 animation)
			x.Store:ApplyAttribute(1, ATTR.Kills, 15) -- level with id 5 and ahead by name: 4th
			run(x, 0.8)
			i = x.Roster:Inspect()
			t.expect(i.You.Slot).toBe(4)
			t.expect(i.Cards[4].Local).toBe(true)
			t.expect(i.Cards[10].Id).toBe(10)
			local mine = top10(x):FindFirstChild("Card_1") :: Instance
			t.expect(colorOf(mine:FindFirstChild("Rank", true))).toBe(Color3.new(1, 1, 1))
			t.expect(i.YouGlow.Shown).toBe(false)
			t.expect((top10(x):FindFirstChild("YouGlow") :: GuiObject).Visible).toBe(false)
			t.expect(i.Cards[4].Scale).toBeCloseTo(1 + Roster.Breathe * i.YouGlow.Breath, 0.002)
			-- YouHighlight = true: the gold glow and the yellow rank come back
			top10(x):SetAttribute("YouHighlight", true)
			run(x, DT)
			i = x.Roster:Inspect()
			t.expect(i.YouGlow.Shown).toBe(true)
			t.expect(colorOf(mine:FindFirstChild("Rank", true))).toBe(GOLD)
			top10(x):SetAttribute("YouHighlight", nil)
			run(x, DT)
			t.expect(x.Roster:Inspect().YouGlow.Shown).toBe(false)
			-- 8 players: 8 cards, centred
			for id = 9, 16 do
				x.Store:MarkRemoved(id)
			end
			run(x, 0.8)
			i = x.Roster:Inspect()
			t.expect(i.Count).toBe(8)
			t.expect(#cardsIn(x)).toBe(8)
			t.expect((i.Cards[1].X + i.Cards[8].X) / 2).toBeCloseTo(screenX(963), 0.1)
			x.Roster:Destroy()
			x.Gui:Destroy()
		end)

		-- (2026-10-21 live bug, the lead's playtest) the HUD's show fade (UiScreens.Transitions) drives every part it recorded,
		-- the hidden CardTemplate too, and writes the recorded values back when it ends: the cards must still draw
		t.it("redraws the cards after a screen fade writes its recorded transparencies back over them", function()
			local x = rig()
			run(x, 1.2)
			-- the fade's write-back: every fadeable part of every card at 1 (as recorded while they were hidden)
			for _, card in cardsIn(x) do
				for _, d in card:GetDescendants() do
					if d:IsA("ImageLabel") then
						d.ImageTransparency = 1
					elseif d:IsA("TextLabel") and d.Name ~= "Cross" then
						d.TextTransparency = 1
					elseif d:IsA("UIStroke") then
						d.Transparency = 1
					end
				end
			end
			run(x, DT)
			local card = top10(x):FindFirstChild("Card_3") :: Instance
			t.expect((card:FindFirstChild("Splat", true) :: ImageLabel).ImageTransparency).toBeCloseTo(0, 1e-3)
			t.expect((card:FindFirstChild("Gloss", true) :: ImageLabel).ImageTransparency).toBeCloseTo(0, 1e-3)
			t.expect((card:FindFirstChild("Avatar", true) :: ImageLabel).ImageTransparency).toBeCloseTo(0, 1e-3)
			t.expect((card:FindFirstChild("Glyph", true) :: ImageLabel).ImageTransparency).toBeCloseTo(0, 1e-3)
			local kills = card:FindFirstChild("Kills", true) :: Instance
			t.expect((kills:FindFirstChild("Text") :: TextLabel).TextTransparency).toBeCloseTo(0, 1e-3)
			t.expect((kills:FindFirstChild("Shadow") :: TextLabel).TextTransparency).toBeCloseTo(0.35, 1e-3)
			t.expect(((kills:FindFirstChild("Text") :: Instance):FindFirstChildOfClass("UIStroke") :: UIStroke).Transparency).toBeCloseTo(0, 1e-3)
			x.Roster:Destroy()
			x.Gui:Destroy()
		end)

		t.it("gives cards cloned while the template is mid-fade the template's look at rest", function()
			local x = rig()
			-- the fade has the hidden CardTemplate at 1 when the first cards are cloned
			local template = top10(x):FindFirstChild("CardTemplate") :: Instance
			local restore = {}
			for _, d in template:GetDescendants() do
				if d:IsA("ImageLabel") then
					restore[d] = { "ImageTransparency", d.ImageTransparency }
					d.ImageTransparency = 1
				elseif d:IsA("TextLabel") then
					restore[d] = { "TextTransparency", d.TextTransparency }
					d.TextTransparency = 1
				end
			end
			run(x, 1.2)
			local card = top10(x):FindFirstChild("Card_2") :: Instance
			t.expect((card:FindFirstChild("Splat", true) :: ImageLabel).ImageTransparency).toBeCloseTo(0, 1e-3)
			t.expect((card:FindFirstChild("Gloss", true) :: ImageLabel).ImageTransparency).toBeCloseTo(0, 1e-3)
			local kills = card:FindFirstChild("Kills", true) :: Instance
			t.expect((kills:FindFirstChild("Text") :: TextLabel).TextTransparency).toBeCloseTo(0, 1e-3)
			t.expect((kills:FindFirstChild("Shadow") :: TextLabel).TextTransparency).toBeCloseTo(0.35, 1e-3)
			-- (the template back as it was)
			for inst, item in restore do
				(inst :: any)[item[1]] = item[2]
			end
			x.Roster:Destroy()
			x.Gui:Destroy()
		end)

		-- (2026-10-23, the user: "remove the black circle, have it just show the player icon. Remove the arrow right above the
		-- player that represents you (give a different animation)")
		t.it("shows each headshot straight on its splat (no dark well), a person icon in the ink without one; the hit flash on the icon", function()
			local store = world()
			store:ApplyAttribute(3, ATTR.AvatarUserId, 156)
			local x = rig(store)
			run(x, 1.2)
			for _, card in cardsIn(x) do
				t.expect(card:FindFirstChild("Well", true)).toBeNil()
			end
			local withPhoto = top10(x):FindFirstChild("Card_3") :: Instance
			local photo = withPhoto:FindFirstChild("Avatar", true) :: ImageLabel
			t.expect(photo.Parent).toBe(withPhoto)
			t.expect(photo.Image).toBe(Ui.headshot(156))
			t.expect((withPhoto:FindFirstChild("Glyph", true) :: GuiObject).Visible).toBe(false)
			t.expect((withPhoto:FindFirstChild("Hit", true) :: Instance).Parent).toBe(photo)
			local none = top10(x):FindFirstChild("Card_2") :: Instance
			local glyph = none:FindFirstChild("Glyph", true) :: ImageLabel
			t.expect(glyph.Visible).toBe(true)
			t.expect(glyph.Image).toBe(Roster.Art.Glyph)
			t.expect(glyph.ImageColor3).toBe(Color3.new(1, 1, 1):Lerp(MAGENTA, 0.3))
			t.expect(x.Roster:Inspect().Cards[1].Glyph).toBe(true)
			t.expect(x.Roster:Inspect().Cards[2].Glyph).toBe(false)
			-- splatted: the person icon greys with the card, the cross over it
			x.Store:ApplyAttribute(2, ATTR.Alive, false)
			run(x, 0.5)
			t.expect(glyph.ImageColor3).toBe(Roster.filter(Color3.new(1, 1, 1):Lerp(MAGENTA, 0.3), 1))
			t.expect((none:FindFirstChild("Cross", true) :: GuiObject).Visible).toBe(true)
			x.Roster:Destroy()
			x.Gui:Destroy()
		end)

		t.it("marks your card with a breathe and a gold glow pulsing in step (D7, 10-23); reduced motion: a steady glow", function()
			local x = rig()
			run(x, 2.4) -- the breathe's top (1.5 periods of 1.6 s)
			local i = x.Roster:Inspect()
			t.expect(i.YouGlow.Breath).toBeCloseTo(1, 0.002)
			t.expect(i.Cards[10].Scale).toBeCloseTo(1 + Roster.Breathe, 0.002)
			t.expect(i.Cards[9].Scale).toBeCloseTo(1, 0.001) -- (only yours)
			t.expect(i.YouGlow.Alpha).toBeCloseTo(Roster.GlowAlpha[2], 0.002)
			t.expect(i.YouGlow.Size).toBeCloseTo(Roster.CardSize * Roster.GlowSize * Roster.Scale * (1 + Roster.Breathe), 0.2)
			local glow = top10(x):FindFirstChild("YouGlow") :: GuiObject
			t.expect(glow.BackgroundTransparency).toBeCloseTo(1 - Roster.GlowAlpha[2] * Roster.GlowDisc, 0.002)
			t.expect((glow:FindFirstChildOfClass("UIStroke") :: UIStroke).Transparency).toBeCloseTo(1 - Roster.GlowAlpha[2], 0.002)
			local halo = glow:FindFirstChild("Halo") :: any
			t.expect(halo ~= nil and halo.ClassName == "UIShadow").toBe(true)
			t.expect(halo.Transparency).toBeCloseTo(1 - Roster.GlowAlpha[2], 0.002)
			run(x, 0.8) -- its bottom
			i = x.Roster:Inspect()
			t.expect(i.YouGlow.Breath).toBeCloseTo(0, 0.002)
			t.expect(i.Cards[10].Scale).toBeCloseTo(1, 0.002)
			t.expect(i.YouGlow.Alpha).toBeCloseTo(Roster.GlowAlpha[1], 0.002)
			t.expect((glow:FindFirstChildOfClass("UIStroke") :: UIStroke).Transparency).toBeCloseTo(1 - Roster.GlowAlpha[1], 0.002)
			t.expect(halo.Transparency).toBeCloseTo(1 - Roster.GlowAlpha[1], 0.002)
			x.Roster:Destroy()
			x.Gui:Destroy()
			-- reduced motion: no breathe, the glow steady at its brightest
			local y = rig(nil, nil, nil, nil, function(): boolean
				return true
			end)
			run(y, 2.4)
			local j = y.Roster:Inspect()
			t.expect(j.Cards[10].Scale).toBeCloseTo(1, 0.001)
			t.expect(j.YouGlow.Alpha).toBeCloseTo(Roster.GlowAlpha[2], 0.001)
			run(y, 0.8)
			j = y.Roster:Inspect()
			t.expect(j.Cards[10].Scale).toBeCloseTo(1, 0.001)
			t.expect(j.YouGlow.Alpha).toBeCloseTo(Roster.GlowAlpha[2], 0.001)
			y.Roster:Destroy()
			y.Gui:Destroy()
		end)

		t.it("empties on Reset and refills at once with no slides", function()
			local x = rig()
			run(x, 1.2)
			x.Roster:Reset()
			t.expect(#cardsIn(x)).toBe(0)
			t.expect(x.Roster:Inspect().Count).toBe(0)
			x.Store:ApplyAttribute(16, ATTR.Kills, 40) -- the next round's order differs
			run(x, DT)
			local i = x.Roster:Inspect()
			t.expect(i.Cards[1].Id).toBe(16)
			t.expect(i.Trophy.Jumping).toBe(false)
			for slot = 1, 10 do
				t.expect(i.Cards[slot].X).toBeCloseTo(screenX(Roster.slotX(slot, 10)), 0.06)
			end
			x.Roster:Destroy()
			x.Gui:Destroy()
		end)
	end)
end
