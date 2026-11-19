--!strict
--[[
	UpdateList/UpdateListScreen (2026-11-11, Update List build, ul-screen; reference/update_list/build/ul-screen/CHANGES.md):
	UpdateListController's binder (UpdateListScreen), UpdateListMotion and UpdateListLayout on a CLONE of the template
	StarterGui.UI.UpdateListScreen (else Drafts.UpdateListScreen_Import; neither is edited or enabled here). Everything is
	stepped on a fake clock (Step(now)), never os.clock or TweenService: the cards and pages for the 10 sample updates at 4 (PC
	/ TV) and 3 (touch) a page, the count text and its roll, the "UPDATE N" tags, the wrap (D11) and Wrap off, the wheel's
	0.18 s gate (M4), the swipe threshold and the flick (M5), the opened card (M7: open, its whole text, close), the one-page
	case and a short last page centred (D9), D4's text layout, new cards shining once (D16), the close (M8), the pad's ring
	(M9) and the device layouts (PLAN §6).
]]

local StarterGui = game:GetService("StarterGui")
local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local Module = StarterPlayer.StarterPlayerScripts.Client.Controllers.UpdateListController
local UpdateListScreen = require(Module.UpdateListScreen)
local Motion = require(Module.UpdateListMotion)
local Layout = require(Module.UpdateListLayout)

-- the plan's 10 sample updates (UL.LOG), as UpdateLogModel.entries() returns them: newest Update first
local LOG = {
	{ 5, "WEAPON INSPECT", "Press V to pull out your gun and spin it around. Check every skin you own up close, then jump straight back into the fight.", 80668492854686, "2026-11-10", "10 Nov 2026" },
	{ 5, "PARTIES ARE HERE!", "Team up with up to 3 friends. Invite them from the lobby, pick a mode together and queue as one team. Your party leader starts every match, and you stay together between matches.", 79973072185837, "2026-11-10", "10 Nov 2026" },
	{ 5, "SNIPER REBUILT", "A brand new model, a longer laser and a cleaner charge shot. Line up those long shots!", 136812102879088, "2026-11-10", "10 Nov 2026" },
	{ 5, "THIRD PERSON", "Pick 1st or 3rd person in Settings, under Controls. Your shots still land right on the crosshair.", 103759012617544, "2026-11-10", "10 Nov 2026" },
	{ 4, "FREE FOR ALL", "Everyone for themselves on the Testing Map: 24 spawn points and a 3 second shield every time you drop in.", 98291442862906, "2026-11-04", "4 Nov 2026" },
	{ 4, "SPLASH SPECIAL", "Fill your special meter, then hit Q to burst a wave of ink all around you.", 84329480351948, "2026-11-04", "4 Nov 2026" },
	{ 4, "INK GRENADES", "Press G to throw an ink grenade. It bursts into a big puddle of your team's colour.", 104528174874275, "2026-11-04", "4 Nov 2026" },
	{ 3, "ROCKET LAUNCHER", "The rocket launcher joins the arsenal. A big splash, a slow reload and a lot of fun. Find it on the Weapons screen.", 76316938167879, "2026-10-28", "28 Oct 2026" },
	{ 3, "36 NEW SKINS", "Open crates to collect weapon skins, then wear a different one on every gun.", 102114117333381, "2026-10-28", "28 Oct 2026" },
	{ 3, "RAIN CLOUD", "A new special: call down a cloud that rains your ink across the enemy's turf.", 106138414045781, "2026-10-28", "28 Oct 2026" },
}

local function entries(n: number): { any }
	local list = {}
	for i = 1, n do
		local e = LOG[i]
		table.insert(list, {
			Update = e[1],
			Name = e[2],
			Description = e[3],
			Image = "rbxassetid://" .. tostring(e[4]),
			Date = e[5],
			DateText = e[6],
			Index = 11 - i,
		})
	end
	return list
end

local function template(): ScreenGui
	local ui = StarterGui:FindFirstChild("UI")
	local live = if ui ~= nil then ui:FindFirstChild("UpdateListScreen") else nil
	local drafts = if ui ~= nil then ui:FindFirstChild("Drafts") else nil
	local draft = if drafts ~= nil then drafts:FindFirstChild("UpdateListScreen_Import") else nil
	local source = if live ~= nil and live:IsA("ScreenGui") then live else draft
	assert(source ~= nil and source:IsA("ScreenGui"), "no UpdateListScreen template in StarterGui.UI")
	local gui = (source :: ScreenGui):Clone()
	gui.Enabled = false
	return gui
end

type World = { Gui: ScreenGui, Binder: any, Now: { number }, Closes: { number }, Switches: { [string]: boolean } }

local function world(opts: { Size: Vector2?, Device: string?, TenFoot: boolean?, N: number?, Switches: { [string]: boolean }? }?): World
	local o = opts or {}
	local gui = template()
	gui:SetAttribute("PreviewSize", o.Size or Vector2.new(1920, 1080))
	gui:SetAttribute("ForceDevice", o.Device or "PC")
	gui:SetAttribute("ForceTenFoot", o.TenFoot == true)
	local w: World = { Gui = gui, Binder = nil, Now = { 100 }, Closes = { 0 }, Switches = o.Switches or {} }
	w.Binder = UpdateListScreen.bind(gui, {
		Now = function(): number
			return w.Now[1]
		end,
		Device = function(): string
			return "PC"
		end,
		TenFoot = function(): boolean
			return false
		end,
		Close = function()
			w.Closes[1] += 1
		end,
		Switch = function(name: string): boolean
			return w.Switches[name] ~= false
		end,
		Preload = false,
	})
	w.Binder:SetEntries(entries(o.N or 10))
	return w
end

local function destroy(w: World)
	w.Binder:Destroy()
	w.Gui:Destroy()
end

-- the binder's clock forward in 60 fps frames
local function step(w: World, seconds: number)
	local target = w.Now[1] + seconds
	while w.Now[1] < target - 1e-9 do
		w.Now[1] = math.min(target, w.Now[1] + 1 / 60)
		w.Binder:Step(w.Now[1])
	end
end

-- an open from the top bar: under the wipe (Present(true)), M1 at the reveal + 0.05 s, then everything at rest
local function open(w: World, lastSeen: number?)
	w.Binder:Prepare(lastSeen or 5)
	w.Binder:SetShown(true)
	w.Binder:Present(true)
	w.Binder:PlayOpen(w.Now[1] + Motion.T.Open.Start)
	step(w, 0.9)
end

local function state(w: World): any
	return w.Binder:Inspect()
end

local function board(w: World): any
	return (w.Gui :: any).Screen.Board
end

local function card(w: World, index: number): any
	return board(w).Strip:FindFirstChild("Card_" .. index)
end

return function(t: TestKit.Context)
	t.describe("cards and pages (D9 / D10)", function()
		t.it("PC: 10 updates are 10 Card1 clones, 4 a page, 3 pages, newest first, the template's cards hidden", function()
			local w = world()
			open(w)
			local s = state(w)
			t.expect(s.Layout).toBe("PC")
			t.expect(s.Cards).toBe(10)
			t.expect(s.Per).toBe(4)
			t.expect(s.Pages).toBe(3)
			t.expect(s.Count).toBe("1/3")
			t.expect(#s.PageCards).toBe(4)
			t.expect(s.Names[1]).toBe("WEAPON INSPECT")
			t.expect(s.Names[4]).toBe("THIRD PERSON")
			t.expect(s.Names[10]).toBe("RAIN CLOUD")
			t.expect(board(w).Cards.Visible).toBe(false)
			local c1 = card(w, 1)
			t.expect(c1).never.toBeNil()
			t.expect(c1.Inner.Art.Image).toBe("rbxassetid://80668492854686")
			t.expect(c1.Inner.UpdateName.Text).toBe("WEAPON INSPECT")
			t.expect(c1.Visible).toBe(true)
			t.expect(card(w, 5).Visible).toBe(false) -- page 2 sits off the board (edge fade 0)
			destroy(w)
		end)

		t.it("phone: 3 a page, 4 pages, names only (D10)", function()
			local w = world({ Size = Vector2.new(844, 390), Device = "Touch" }) -- an iPhone 14 in points (the preview's 1097 x 507 board)
			open(w)
			local s = state(w)
			t.expect(s.Layout).toBe("Phone")
			t.expect(s.Per).toBe(3)
			t.expect(s.Pages).toBe(4)
			t.expect(s.Count).toBe("1/4")
			t.expect(card(w, 1).Inner.Description.Visible).toBe(false)
			t.expect(board(w):FindFirstChildOfClass("UIAspectRatioConstraint")).toBeNil() -- the touch board fills the safe area
			destroy(w)
		end)

		t.it("tablet: 3 a page with the description; TV: the board x 0.92, 4 a page, the pad glyphs", function()
			local tab = world({ Size = Vector2.new(1067, 800), Device = "Touch" })
			open(tab)
			t.expect(state(tab).Layout).toBe("Tablet")
			t.expect(state(tab).Per).toBe(3)
			t.expect(card(tab, 1).Inner.Description.Visible).toBe(true)
			destroy(tab)
			local tv = world({ Device = "Pad", TenFoot = true })
			open(tv)
			t.expect(state(tv).Layout).toBe("TV")
			t.expect(state(tv).Per).toBe(4)
			t.expect(board(tv).Size).toEqual(UDim2.fromScale(0.92, 0.92))
			t.expect(board(tv):FindFirstChildOfClass("UIAspectRatioConstraint")).never.toBeNil()
			local chips = 0
			for _, d in tv.Gui:GetDescendants() do
				if d.Name == "PadChip" and d.Visible then
					chips += 1
				end
			end
			t.expect(chips).toBe(4) -- LB, RB, B, A
			destroy(tv)
		end)

		t.it("the layout rules: touch by height, a ten-foot pad is the TV", function()
			t.expect(Layout.kind("Touch", 390, false)).toBe("Phone")
			t.expect(Layout.kind("Touch", 768, false)).toBe("Tablet")
			t.expect(Layout.kind("Pad", 1080, true)).toBe("TV")
			t.expect(Layout.kind("Pad", 1080, false)).toBe("PC")
			t.expect(Layout.kind("PC", 1080, false)).toBe("PC")
			t.expect(Motion.pageCount(10, 4)).toBe(3)
			t.expect(Motion.pageCount(10, 3)).toBe(4)
			t.expect(Motion.pageCount(0, 4)).toBe(1)
		end)
	end)

	t.describe("the tags and the text (item 5, D4)", function()
		t.it("each card reads UPDATE N, rotated -90 with its bottom end kept", function()
			local w = world()
			open(w)
			local s = state(w)
			t.expect(s.Tags[1]).toBe("UPDATE 5")
			t.expect(s.Tags[5]).toBe("UPDATE 4")
			t.expect(s.Tags[10]).toBe("UPDATE 3")
			local tag = card(w, 1).Inner.Tag
			t.expect(tag.Rotation).toBe(-90)
			-- its bottom end at card y 413.05 (centre + half its length); a longer number only grows the length
			t.expect(Layout.tagLength("UPDATE 5")).toBe(82)
			t.expect(Layout.tagLength("UPDATE 12")).toBeGreaterThan(82)
			t.expect(tag.Position.Y.Scale * 459 + tag.Size.X.Scale * 350 / 2).toBeCloseTo(413.05, 0.01)
			destroy(w)
		end)

		t.it("the name and the description are sized text, the description right under the name, cut with an ellipsis", function()
			local w = world()
			open(w)
			for i = 1, 4 do
				local inner = card(w, i).Inner
				local name, desc = inner.UpdateName, inner.Description
				t.expect(name.TextScaled).toBe(false)
				t.expect(desc.TextScaled).toBe(false)
				t.expect(desc.TextWrapped).toBe(true)
				t.expect(desc.TextTruncate).toBe(Enum.TextTruncate.AtEnd)
				t.expect(desc.TextYAlignment).toBe(Enum.TextYAlignment.Top)
				t.expect(name:FindFirstChildOfClass("UITextSizeConstraint")).toBeNil()
				t.expect(name.TextSize).toBeLessThanOrEqual(25)
				t.expect(name.TextSize).toBeGreaterThanOrEqual(18) -- 70 % at most (D4)
				t.expect(desc.TextSize).toBe(16) -- 13.7 x 1.155 at 1080p
				local nameTop = (name.Position.Y.Scale - name.Size.Y.Scale / 2) * 459
				local nameBottom = (name.Position.Y.Scale + name.Size.Y.Scale / 2) * 459
				local descTop = (desc.Position.Y.Scale - desc.Size.Y.Scale / 2) * 459
				t.expect(nameTop).toBeCloseTo(332, 0.01)
				t.expect(descTop).toBeGreaterThan(nameTop + 20)
				t.expect(descTop).toBeLessThanOrEqual(nameBottom + 1)
			end
			destroy(w)
		end)

		t.it("a description too long for its lines is cut at a whole word and ends in an ellipsis; the opened card keeps it whole", function()
			local w = world()
			open(w)
			local text = card(w, 2).Inner.Description.Text -- PARTIES ARE HERE!: 5+ lines at 1080p, 4 fit
			t.expect(string.sub(text, -3)).toBe("\u{2026}")
			local cut = string.sub(text, 1, #text - 3)
			t.expect(#cut > 40 and #cut < #LOG[2][3]).toBe(true)
			t.expect(string.sub(LOG[2][3], 1, #cut)).toBe(cut) -- whole words of the original, in order
			t.expect(string.match(cut, "[%s%.,;:!%?%-]$")).toBeNil()
			t.expect(card(w, 3).Inner.Description.Text).toBe(LOG[3][3]) -- a short one stays whole
			w.Binder:OpenCard(1)
			step(w, 0.9)
			t.expect(state(w).Detail.Full).toBe(LOG[2][3])
			destroy(w)
		end)
	end)

	t.describe("turning pages (M3, D11)", function()
		t.it("› › › wraps to page 1 and ‹ on page 1 goes to the last; the count follows", function()
			local w = world()
			open(w)
			t.expect(w.Binder:Turn(1, "key")).toBe(true)
			step(w, 0.4)
			t.expect(state(w).Count).toBe("2/3")
			t.expect(board(w).Pager.Count.Roll.LabA.Text).toBe("2/3")
			w.Binder:Turn(1, "key")
			step(w, 0.4)
			t.expect(state(w).Count).toBe("3/3")
			t.expect(#state(w).PageCards).toBe(2)
			w.Binder:Turn(1, "key")
			step(w, 0.4)
			t.expect(state(w).Count).toBe("1/3")
			w.Binder:Turn(-1, "key")
			step(w, 0.4)
			t.expect(state(w).Count).toBe("3/3")
			t.expect(state(w).Page).toBe(3)
			destroy(w)
		end)

		t.it("Wrap off stops at the ends", function()
			local w = world({ Switches = { Wrap = false } })
			open(w)
			t.expect(w.Binder:Turn(-1, "key")).toBe(false)
			step(w, 0.4)
			t.expect(state(w).Count).toBe("1/3")
			w.Binder:Turn(1, "key")
			w.Binder:Turn(1, "key")
			step(w, 0.4)
			t.expect(state(w).Count).toBe("3/3")
			t.expect(w.Binder:Turn(1, "key")).toBe(false)
			step(w, 0.4)
			t.expect(state(w).Count).toBe("3/3")
			destroy(w)
		end)

		t.it("a short last page is centred (D9)", function()
			local w = world()
			open(w)
			w.Binder:Turn(-1, "key") -- page 3: two cards
			step(w, 0.5)
			local c9 = card(w, 9)
			-- span = 400 + 350; the first card's left edge = 960 - 375 = 585, its anchor 0.5 of 350 px further
			t.expect(c9.Position.X.Scale * 1920).toBeCloseTo(585 + 175, 0.05)
			t.expect(card(w, 10).Position.X.Scale * 1920).toBeCloseTo(985 + 175, 0.05)
			destroy(w)
		end)

		t.it("the relPage rule wraps the nearer way round", function()
			t.expect(Motion.relPage(2, 0, 3, true)).toBe(-1)
			t.expect(Motion.relPage(1, 0, 3, true)).toBe(1)
			t.expect(Motion.relPage(2, 0, 3, false)).toBe(2)
			t.expect(Motion.relPage(0, 0, 1, true)).toBe(0)
			t.expect(Motion.edge(1000, 358, 1558, 210)).toBe(1)
			t.expect(Motion.edge(1558 + 210, 358, 1558, 210)).toBe(0)
			t.expect(Motion.edge(1558 + 105, 358, 1558, 210)).toBeCloseTo(0.5, 1e-6)
		end)
	end)

	t.describe("the wheel (M4)", function()
		t.it("one page per notch, at most one per 0.18 s, none while a card is open", function()
			local w = world()
			open(w)
			t.expect(w.Binder:Wheel(1)).toBe(true)
			step(w, 0.1)
			t.expect(w.Binder:Wheel(1)).toBe(false)
			t.expect(state(w).Count).toBe("2/3")
			step(w, 0.1)
			t.expect(w.Binder:Wheel(1)).toBe(true)
			step(w, 0.4)
			t.expect(state(w).Count).toBe("3/3")
			t.expect(Motion.wheelOk(10, 10.17)).toBe(false)
			t.expect(Motion.wheelOk(10, 10.18)).toBe(true)
			w.Binder:OpenCard(0)
			step(w, 0.5)
			t.expect(w.Binder:Wheel(-1)).toBe(false)
			destroy(w)
		end)
	end)

	t.describe("the swipe (M5)", function()
		t.it("the threshold: 18 % of a page or a flick turns it, less settles back", function()
			t.expect(Motion.swipeTarget(0, 0.17, false, 3, true)).toBe(0)
			t.expect(Motion.swipeTarget(0, 0.19, false, 3, true)).toBe(1)
			t.expect(Motion.swipeTarget(0, -0.19, false, 3, true)).toBe(-1)
			t.expect(Motion.swipeTarget(0, 0.05, true, 3, true)).toBe(1)
			t.expect(Motion.swipeTarget(0, -0.19, false, 3, false)).toBe(0)
			t.expect(Motion.swipeTarget(0, 0.5, false, 1, true)).toBe(0)
		end)

		t.it("the strip follows the finger and settles on the right page", function()
			local w = world() -- PC: a page is 1600 board px, 1 px a board px at 1080p
			open(w)
			w.Binder:DragTo(0.17 * 1600)
			t.expect(state(w).Drag).toBeCloseTo(0.17, 1e-6)
			w.Binder:Release(0)
			step(w, 0.4)
			t.expect(state(w).Count).toBe("1/3")
			t.expect(state(w).Target).toBe(0)
			w.Binder:DragTo(0.19 * 1600)
			w.Binder:Release(0)
			step(w, 0.4)
			t.expect(state(w).Count).toBe("2/3")
			w.Binder:DragTo(-80)
			w.Binder:Release(-1.3 * 1600) -- a flick back
			step(w, 0.4)
			t.expect(state(w).Count).toBe("1/3")
			destroy(w)
		end)
	end)

	t.describe("the opened card (M7, D8, D21)", function()
		t.it("a card grows into the whole update, the others dim, B closes it first", function()
			local w = world()
			open(w)
			t.expect(w.Binder:OpenCard(1)).toBe(true)
			t.expect(w.Binder:IsCardOpen()).toBe(true)
			step(w, 0.6)
			local s = state(w)
			t.expect(s.Detail).never.toBeNil()
			t.expect(s.Detail.Name).toBe("PARTIES ARE HERE!")
			t.expect(s.Detail.Full).toBe(LOG[2][3])
			t.expect(s.Detail.Date).toBe("Update 5 · 10 Nov 2026")
			t.expect(s.Detail.PanelH).toBeGreaterThan(152)
			local opened = board(w).Detail:FindFirstChild("OpenedCard")
			t.expect(opened).never.toBeNil()
			t.expect(opened.Panel.ScaleType).toBe(Enum.ScaleType.Slice)
			t.expect(opened.Panel.SliceCenter).toEqual(Rect.new(40, 60, 664, 264))
			t.expect(opened.Full.TextTruncate).toBe(Enum.TextTruncate.None)
			t.expect(card(w, 1).Inner.Art.ImageTransparency).toBeCloseTo(0.7, 0.01) -- the others at 30 %
			t.expect(card(w, 2).Visible).toBe(false) -- its own slot is empty while it is open
			t.expect(w.Binder:Turn(1, "key")).toBe(false) -- no page turns while a card is open
			t.expect(board(w).Pager.NextBtn.Visible).toBe(false)
			t.expect(w.Binder:HandleBack()).toBe(true)
			step(w, 0.5)
			t.expect(w.Binder:IsCardOpen()).toBe(false)
			t.expect(state(w).Detail).toBeNil()
			t.expect(board(w).Detail:FindFirstChild("OpenedCard")).toBeNil()
			t.expect(card(w, 2).Visible).toBe(true)
			t.expect(card(w, 1).Inner.Art.ImageTransparency).toBeCloseTo(0, 0.01)
			t.expect(w.Binder:HandleBack()).toBe(false) -- nothing open: the controller closes the screen
			destroy(w)
		end)

		t.it("on a phone it lies sideways: the panel beside the picture", function()
			local w = world({ Size = Vector2.new(844, 390), Device = "Touch" }) -- an iPhone 14 in points (the preview's 1097 x 507 board)
			open(w)
			w.Binder:OpenCard(0)
			step(w, 0.6)
			local opened = board(w).Detail:FindFirstChild("OpenedCard")
			t.expect(opened).never.toBeNil()
			-- the panel's left edge sits right of the picture's middle (Side.Px 330 of 350)
			local left = (opened.Panel.Position.X.Scale - opened.Panel.Size.X.Scale / 2) * 350
			t.expect(left).toBeGreaterThan(300)
			destroy(w)
		end)

		t.it("DetailCard off: cards don't open", function()
			local w = world({ Switches = { DetailCard = false } })
			open(w)
			t.expect(w.Binder:OpenCard(0)).toBe(false)
			destroy(w)
		end)
	end)

	t.describe("one page (D9)", function()
		t.it("1/1 alone, no arrows, nothing to turn; the short page centred", function()
			local w = world({ N = 3 })
			open(w)
			local s = state(w)
			t.expect(s.Pages).toBe(1)
			t.expect(s.Count).toBe("1/1")
			t.expect(s.Arrows).toBe(false)
			t.expect(board(w).Pager.PrevBtn.Visible).toBe(false)
			t.expect(board(w).Pager.NextBtn.Visible).toBe(false)
			t.expect(w.Binder:Turn(1, "key")).toBe(false)
			step(w, 0.4)
			t.expect(state(w).Count).toBe("1/1")
			-- three cards centred: 960 - (2 x 400 + 350) / 2 = 385
			t.expect(card(w, 1).Position.X.Scale * 1920).toBeCloseTo(385 + 175, 0.05)
			destroy(w)
		end)

		t.it("two pages show both arrows", function()
			local w = world({ N = 5 })
			open(w)
			t.expect(state(w).Arrows).toBe(true)
			t.expect(board(w).Pager.NextBtn.Visible).toBe(true)
			destroy(w)
		end)
	end)

	t.describe("new updates shine once (D16)", function()
		t.it("the cards above LastSeenUpdate shine as the page drops in, then never again", function()
			local w = world()
			w.Binder:Prepare(4)
			t.expect(state(w).New).toEqual({ 1, 2, 3, 4 })
			w.Binder:SetShown(true)
			w.Binder:Present(true)
			w.Binder:PlayOpen(w.Now[1] + 0.05)
			step(w, 0.6)
			t.expect(card(w, 1).Inner.Shine.Visible).toBe(true)
			t.expect(#state(w).New).toBe(0)
			step(w, 1.5)
			t.expect(card(w, 1).Inner.Shine.Visible).toBe(false)
			destroy(w)
			local seen = world()
			seen.Binder:Prepare(5)
			t.expect(#state(seen).New).toBe(0)
			destroy(seen)
		end)
	end)

	t.describe("closing (M8)", function()
		t.it("the cards fold up, then everything fades; the lobby may come back first", function()
			local w = world()
			open(w)
			local fadeAt, lobbyAt, doneAt = w.Binder:PlayClose()
			local t0 = w.Now[1]
			t.expect(fadeAt - t0).toBeCloseTo(0.02 * 4 + 0.06, 1e-6)
			t.expect(lobbyAt - fadeAt).toBeCloseTo(0.12, 1e-6)
			t.expect(doneAt - fadeAt).toBeCloseTo(0.24, 1e-6)
			step(w, 0.5)
			local b = board(w)
			t.expect(b.Title.Text.TextTransparency).toBeCloseTo(1, 1e-3)
			t.expect((w.Gui :: any).Screen.Scrim.BackgroundTransparency).toBeCloseTo(1, 1e-3)
			t.expect(card(w, 1).Visible).toBe(false)
			t.expect(b.UpdateListZoom.Scale).toBeCloseTo(0.985, 1e-3)
			w.Binder:Rest(false)
			t.expect(state(w).Closing).toBe(false)
			destroy(w)
		end)

		t.it("with a card open it closes the card first", function()
			local w = world()
			open(w)
			w.Binder:OpenCard(0)
			step(w, 0.5)
			local fadeAt = w.Binder:PlayClose()
			t.expect(fadeAt - w.Now[1]).toBeCloseTo(0.20 + 0.02 * 4 + 0.06, 1e-6)
			t.expect(state(w).Detail).toBeNil()
			destroy(w)
		end)
	end)

	t.describe("the pad's ring (M9)", function()
		t.it("starts on the newest card, ▶ past the last card turns the page, A opens the focused card", function()
			local w = world({ Device = "Pad", TenFoot = true })
			open(w)
			local s = state(w)
			t.expect(s.Focus).toBe(0)
			t.expect(s.Ring).toBe(true)
			t.expect(board(w).Ring.Visible).toBe(true)
			w.Binder:PadMove(1)
			w.Binder:PadMove(1)
			w.Binder:PadMove(1)
			t.expect(state(w).Focus).toBe(3)
			w.Binder:PadMove(1)
			step(w, 0.4)
			t.expect(state(w).Count).toBe("2/3")
			t.expect(state(w).Focus).toBe(0)
			w.Binder:PadMove(-1) -- ◀ past the first: back a page, the ring on its last card
			step(w, 0.4)
			t.expect(state(w).Count).toBe("1/3")
			t.expect(state(w).Focus).toBe(3)
			w.Binder:PadA()
			step(w, 0.5)
			t.expect(state(w).Detail.Name).toBe("THIRD PERSON")
			t.expect(state(w).Ring).toBe(false) -- hidden while a card is open
			w.Binder:HandleBack()
			step(w, 0.5)
			t.expect(state(w).Ring).toBe(true) -- and back on it
			destroy(w)
		end)
	end)

	t.describe("the motion data", function()
		t.it("keeps the plan's numbers", function()
			local T = Motion.T
			t.expect(T.Turn.Time).toBe(0.30)
			t.expect(T.Turn.Style).toBe("Cubic")
			t.expect(T.Wheel.Gap).toBe(0.18)
			t.expect(T.Swipe.Threshold).toBe(0.18)
			t.expect(T.Swipe.Time).toBe(0.26)
			t.expect(T.Swipe.Back).toBe(0.22)
			t.expect(T.Open.ArtPop.Style).toBe("Back")
			t.expect(T.Detail.Grow.Time).toBe(0.24)
			t.expect(T.Arrows.In.Time).toBe(0.28)
			t.expect(T.Blur.Size).toBe(6)
			t.expect(Motion.ease("Back", "Out", 0.5)).toBeGreaterThan(1) -- Roblox's overshoot
			t.expect(Motion.ease("Cubic", "Out", 0.5)).toBeCloseTo(0.875, 1e-9)
			local v = Motion.Val.new(0)
			v:to(0, 1, 0.3, "Cubic", "Out")
			t.expect(v:step(0.15)).toBeCloseTo(0.875, 1e-9)
			v:to(0.15, 2, 0.3, "Linear", "Out") -- a retarget starts where it is
			t.expect(v:step(0.15)).toBeCloseTo(0.875, 1e-9)
			t.expect(v:step(0.45)).toBeCloseTo(2, 1e-9)
		end)
	end)
end
