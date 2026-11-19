--!strict
--[[
	Inventory/InventoryFinal (FinalInventory build, inv-specs, 2026-11-04; reference/final_inventory/build/CONTRACT.md
	§3 / §4.1 / §7, PLAN.md §4-§6 with every ★ pick): the FinalInventory binder (InventoryController.InventoryScreenFinal,
	picked by the InventoryScreen dispatcher for Look = "Final") on a non-Archivable ScreenGui in ServerStorage that holds
	a stand-in Screen and Minimal plus a clone of the Final frame: StarterGui.UI.InventoryScreen.Final once swapped in,
	else StarterGui.UI.Drafts.InventoryScreen_Final, else the code-built InventoryController.InventoryFinalStandIn. The
	binder only moves with its own Step(dt) and its _press / _hover test hooks (what a click / hover does; false for a
	hidden or unusable part), so every check is deterministic and nothing is drawn.
	The user's rules on real cards: the amounts per count (1, 3, 5, 7, 12) and only those (hidden ones pop in / out),
	CONTENTS toggles and back, a consumable's Desc + its USE chain, Busy / refusals / timeouts, the return to the pop-up
	after the crate frame's Done (PlayEntrance + PunchCount), a stack running out (the card leaves, the rest slide, the
	corners follow), the empty state, a tap outside closes, Esc / B through IsCardOpen / CloseCard, the device layouts
	(PC, Console, Tablet; Wide and Phone with a viewport override), click splats in the button's own colour at its left
	end (none on hover), and no dead buttons. The template checks run on the real template only.
]]

local ServerStorage = game:GetService("ServerStorage")
local StarterGui = game:GetService("StarterGui")
local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local IC = StarterPlayer.StarterPlayerScripts.Client.Controllers.InventoryController

local NOW = 1_800_000_000
local FOLDER = "InventoryFinalSpec"
local DT = 1 / 60
local COINS = 143879

local QUESTS = {
	Enabled = true,
	Week = 1,
	ResetsAt = NOW + 100000,
	Slots = {
		{ Tier = "Easy", Text = "Splat 25 opponents", Target = 25, Progress = 25, Reward = { Kind = "Coins", Amount = 250 }, Done = true },
		{ Tier = "Medium", Text = "Win 3 TDM matches", Target = 3, Progress = 1, Reward = { Kind = "Coins", Amount = 300 }, Done = false },
	},
}

-- The plan's demo profile (PLAN.md "picks applied", D5).
local function state(overrides: { [string]: any }?): any
	local s = {
		Crates = { CosmicVault = 12, KoiCrate = 7, NeonArcade = 3, StreetPaint = 1 },
		Consumables = { XpBoost = 2, CoinBoost = 5, QuestReroll = 1 },
		Boosts = {},
		Now = NOW,
		Coins = COINS,
		Gems = 0,
		OwnedSkins = {},
		New = {},
		Busy = false,
		Quests = QUESTS,
	}
	for k, v in overrides or {} do
		(s :: any)[k] = v
	end
	return s
end

local function crates(overrides: { [string]: number }): { [string]: number }
	local out = { CosmicVault = 12, KoiCrate = 7, NeonArcade = 3, StreetPaint = 1 }
	for k, v in overrides do
		out[k] = v
	end
	return out
end

local function find(root: Instance, path: string): Instance?
	local current: Instance? = root
	for part in string.gmatch(path, "[^%.]+") do
		if current == nil then
			return nil
		end
		current = current:FindFirstChild(part)
	end
	return current
end

-- The Final frame to clone: the live one once swapped in, else the runtime template, else the binder's stand-in.
-- (2026-11-05) ServerStorage.DevTools' attribute InventoryFinalSource = "StandIn" or "Draft" forces that source for a run.
local function source(): (Instance?, string)
	local tools = ServerStorage:FindFirstChild("DevTools")
	local force = if tools ~= nil then tools:GetAttribute("InventoryFinalSource") else nil
	local ui = StarterGui:FindFirstChild("UI")
	local live = if ui ~= nil then ui:FindFirstChild("InventoryScreen") else nil
	-- (2026-11-12, FinalInventory PAGES build lead) Look = "Pages" keeps the live Final frame as the rollback look: test it too
	local look = if live ~= nil then live:GetAttribute("Look") else nil
	-- (2026-11-17, INVENTORY tabs build) Look = "Tabs" keeps the live Final frame too (hidden, an older look): test it
	if force == nil and live ~= nil and (look == "Final" or look == "Pages" or look == "Tabs") and live:FindFirstChild("Final") ~= nil then
		return live:FindFirstChild("Final"), "Live"
	end
	local drafts = if ui ~= nil then ui:FindFirstChild("Drafts") else nil
	local draft = if drafts ~= nil then drafts:FindFirstChild("InventoryScreen_Final") else nil
	if force ~= "StandIn" and draft ~= nil and draft:FindFirstChild("Final") ~= nil then
		return draft:FindFirstChild("Final"), "Draft"
	end
	if IC:FindFirstChild("InventoryFinalStandIn") ~= nil then
		return nil, "StandIn"
	end
	return nil, "None"
end

local Dispatcher: any, Binder: any, Model: any, Layout: any, Motion: any, StandIn: any = nil, nil, nil, nil, nil, nil

local function finalClone(): Instance
	local frame, kind = source()
	if frame ~= nil then
		return frame:Clone()
	end
	assert(kind == "StandIn", "no Final frame to clone")
	local built = StandIn.build()
	local final = if built:IsA("ScreenGui") then built:FindFirstChild("Final") else built
	assert(final ~= nil, "InventoryFinalStandIn.build() gave no Final frame")
	if built ~= final then
		final.Parent = nil
		built:Destroy()
	end
	return final :: Instance
end

type Rig = { Binder: any, Gui: ScreenGui, Final: Frame, Calls: { string }, Uses: { { At: number, Text: string } }, Folder: Folder, Clock: { T: number } }

local function rig(): Rig
	local folder = Instance.new("Folder")
	folder.Name = FOLDER
	folder.Archivable = false
	folder.Parent = ServerStorage
	local gui = Instance.new("ScreenGui")
	gui.Name = "InventoryScreen"
	gui.Archivable = false
	gui.Enabled = true
	gui:SetAttribute("Look", "Final")
	for _, name in { "Screen", "Minimal" } do
		local stand = Instance.new("Frame")
		stand.Name = name
		stand.Visible = true
		stand.Parent = gui
	end
	local final = finalClone()
	final.Archivable = false
	final.Parent = gui
	gui.Parent = folder
	local calls: { string } = {}
	local uses: { { At: number, Text: string } } = {}
	local clock = { T = 0 }
	local binder = Dispatcher.bind(gui, {
		Back = function()
			table.insert(calls, "Back")
		end,
		Open = function(id: string, n: number)
			table.insert(calls, "Open " .. id .. " " .. n)
		end,
		Use = function(id: string, slot: number?)
			local text = "Use " .. id .. " " .. tostring(slot)
			table.insert(calls, text)
			table.insert(uses, { At = clock.T, Text = text })
		end,
		Seen = function(id: string)
			table.insert(calls, "Seen " .. id)
		end,
	})
	-- (2026-11-05) a parked ScreenGui still measures Studio's viewport (1249 x 640 here: "Wide" for a mouse), so every
	-- rig pins a 1920 x 1080 mouse screen; the device cases set their own
	if type(binder.SetViewport) == "function" then
		binder:SetViewport(Vector2.new(1920, 1080))
	end
	binder:SetDevice("Mouse")
	return { Binder = binder, Gui = gui, Final = final :: Frame, Calls = calls, Uses = uses, Folder = folder, Clock = clock }
end

local function done(r: Rig)
	r.Binder:Destroy()
	r.Folder:Destroy()
end

local function steps(r: Rig, seconds: number)
	for _ = 1, math.max(1, math.ceil(seconds / DT - 1e-6)) do
		r.Binder:Step(DT)
		r.Clock.T += DT
	end
end

-- Steps until check() is true (or `limit` seconds): whether it came true.
local function stepUntil(r: Rig, limit: number, check: () -> boolean): boolean
	local left = limit
	while left > 0 do
		if check() then
			return true
		end
		steps(r, DT)
		left -= DT
	end
	return check()
end

local function has(list: { string }, value: string): boolean
	return table.find(list, value) ~= nil
end

local function count(list: { string }, prefix: string): number
	local n = 0
	for _, value in list do
		if string.sub(value, 1, #prefix) == prefix then
			n += 1
		end
	end
	return n
end

local function I(r: Rig): any
	return r.Binder:Inspect()
end

local function press(r: Rig, name: string): boolean
	return r.Binder:_press(name) == true
end

local function ids(r: Rig): { string }
	local out = {}
	for _, card in I(r).Cards do
		table.insert(out, card.Id)
	end
	return out
end

local function cardOf(r: Rig, id: string): any
	for _, card in I(r).Cards do
		if card.Id == id then
			return card
		end
	end
	return nil
end

-- the pop-up's shown amounts as numbers and as their labels
local function amounts(r: Rig): { number }
	local out = {}
	for _, a in I(r).Popup.Amounts do
		table.insert(out, a.Amount)
	end
	return out
end
local function labels(r: Rig): { string }
	local out = {}
	for _, a in I(r).Popup.Amounts do
		table.insert(out, a.Text)
	end
	return out
end
local function xs(list: { number }): { string }
	local out = {}
	for _, n in list do
		table.insert(out, "x" .. n)
	end
	return out
end

local function board(r: Rig, path: string): Instance?
	return find(r.Final, "Board." .. path)
end

local function near(a: number, b: number, tol: number): boolean
	return math.abs(a - b) <= tol
end

local function boxNear(got: any, want: any, tol: number): boolean
	return got ~= nil and want ~= nil and near(got.X, want.X, tol) and near(got.Y, want.Y, tol) and near(got.W, want.W, tol) and near(got.H, want.H, tol)
end

-- Opens an item's pop-up and lets it land.
local function openOn(r: Rig, id: string): boolean
	local ok = r.Binder:OpenCard(id)
	steps(r, 0.6)
	return ok == true
end

local function closeNow(r: Rig)
	r.Binder:CloseCard()
	steps(r, 0.5)
end

-- On screen, as InventoryController does it: the state, then the entrance (M1) once the screen shows. Before an
-- entrance the binder applies a state at rest; on screen it plays M12 (counts roll, amounts pop in / out).
local function ready(r: Rig, overrides: { [string]: any }?)
	r.Binder:SetState(state(overrides))
	r.Binder:PlayEntrance()
	steps(r, 1)
end

return function(t: TestKit.Context)
	local _, kind = source()
	if IC:FindFirstChild("InventoryScreenFinal") == nil or IC:FindFirstChild("InventoryMotion") == nil or kind == "None" then
		t.skip("InventoryFinal (the binder or its template / stand-in is not in this place yet)", function() end)
		return
	end
	Dispatcher = require(IC.InventoryScreen)
	Binder = require(IC.InventoryScreenFinal)
	Model = require(IC.InventoryModel)
	Motion = require(IC.InventoryMotion)
	Layout = if IC:FindFirstChild("InventoryLayout") ~= nil then require(IC.InventoryLayout) else nil
	StandIn = if IC:FindFirstChild("InventoryFinalStandIn") ~= nil then require(IC.InventoryFinalStandIn) else nil

	t.afterEach(function()
		local left = ServerStorage:FindFirstChild(FOLDER)
		while left ~= nil do
			left:Destroy()
			left = ServerStorage:FindFirstChild(FOLDER)
		end
	end)

	t.describe("dispatcher", function()
		t.it("binds Look = Final with a Final frame to InventoryScreenFinal, checked before Min / V2 / V1", function()
			local r = rig()
			t.expect(Dispatcher.designOf(r.Gui)).toBe("Final")
			t.expect(Dispatcher.moduleFor(r.Gui).Name).toBe("InventoryScreenFinal")
			t.expect(I(r).Design).toBe("Final")
			t.expect(Dispatcher.RuntimeAttribute).toBe(Binder.RuntimeAttribute)
			-- the rollback: no Look -> the Lobby Minimal Inventory (or V2 / V1); the Final frame stays, hidden
			r.Gui:SetAttribute("Look", nil)
			t.expect(Dispatcher.designOf(r.Gui)).never.toBe("Final")
			r.Gui:SetAttribute("Look", "Final")
			local final = r.Gui:FindFirstChild("Final") :: Instance
			final.Parent = nil
			t.expect(Dispatcher.designOf(r.Gui)).never.toBe("Final") -- Look without the frame
			final.Parent = r.Gui
			t.expect(Dispatcher.designOf(nil)).toBe("V1")
			local live = StarterGui.UI:FindFirstChild("InventoryScreen")
			if live ~= nil and live:GetAttribute("Look") == "Final" then
				t.expect(Dispatcher.designOf(live)).toBe("Final")
			end
			done(r)
		end)
	end)

	t.describe("binding", function()
		t.it("shows Final and hides Screen + Minimal while bound (the SPAWN wipe plays); takes a state, plays the entrance, steps", function()
			local r = rig()
			local b = r.Binder
			t.expect((r.Gui:FindFirstChild("Screen") :: GuiObject).Visible).toBe(false)
			t.expect((r.Gui:FindFirstChild("Minimal") :: GuiObject).Visible).toBe(false) -- UiScreens.showsMinimal: false
			t.expect(r.Final.Visible).toBe(true)
			t.expect(I(r).ScreenHidden).toBe(true)
			b:SetState(state())
			b:PlayEntrance()
			steps(r, 2)
			b:SetState(state())
			steps(r, 1)
			t.expect(I(r).Design).toBe("Final")
			t.expect(I(r).Version).toBe("InventoryFinal")
			t.expect(b:IsCardOpen()).toBe(false)
			t.expect(b:CardItem()).toBeNil()
			t.expect(b:Throw("KoiCrate")).toBe(0)
			b:SetTab("Crate") -- no tabs here: no-ops
			b:CycleTab(1)
			t.expect(#ids(r)).toBe(7)
			t.expect(I(r).Helpers.Model).toBe(true) -- reads the model's Final section
			done(r)
		end)
	end)

	t.describe("cards (D2-D5)", function()
		t.it("shows one card per item type in the model's order, in the user's colours, with names, subtitles, xN and pictures", function()
			local r = rig()
			local b = r.Binder
			b:SetState(state())
			b:PlayEntrance()
			steps(r, 1.5)
			local items = Model.items(state())
			local want = {}
			for _, item in items do
				table.insert(want, item.Id)
			end
			t.expect(ids(r)).toEqual(want)
			for _, item in items do
				local colour = Model.finalColor(item)
				local card = cardOf(r, item.Id)
				t.expect(card.Color).toBe(colour.Name)
				t.expect(card.Count).toBe(Model.finalCountText(item.Count))
				t.expect(card.Name).toBe(item.Name)
				t.expect(card.Subtitle).toBe(Model.finalSubtitle(item))
				t.expect(card.Alpha).toBeCloseTo(1, 0.01) -- M1 is over
				local inst = board(r, "Grid.Card_" .. item.Id) :: Instance
				t.expect(inst).never.toBeNil()
				t.expect((inst:FindFirstChild("Plate") :: ImageLabel).ImageColor3:ToHex()).toBe(colour.Plate:ToHex())
				t.expect((inst:FindFirstChild("Face") :: ImageLabel).ImageColor3:ToHex()).toBe(colour.Face:ToHex())
				t.expect((inst:FindFirstChild("Art") :: ImageLabel).Image).toBe(Model.finalIcon(item))
			end
			done(r)
		end)

		-- (2026-11-08) the Legendary shine: the lobby PLAY button's band (UI.CardShine) on cards in the Legendary colour
		t.it("a card in the Legendary colour has the band, 0.8 s every 2 s, behind its picture; the other colours none", function()
			local r = rig()
			local b = r.Binder
			b:SetState(state())
			b:PlayEntrance()
			steps(r, 1.5)
			t.expect(cardOf(r, "KoiCrate").Color).toBe("Orange")
			t.expect(cardOf(r, "KoiCrate").Shine).toBe(true)
			t.expect(cardOf(r, "CosmicVault").Shine).toBe(false)
			local koi = board(r, "Grid.Card_KoiCrate") :: Instance
			local picture = koi:FindFirstChild("LegendaryShine") :: ImageLabel
			local plain = (board(r, "Grid.Card_CosmicVault") :: Instance):FindFirstChild("LegendaryShine") :: ImageLabel
			t.expect(picture.ZIndex).toBeGreaterThan((koi:FindFirstChild("Texture") :: GuiObject).ZIndex)
			t.expect(picture.ZIndex).toBeLessThan((koi:FindFirstChild("Art") :: GuiObject).ZIndex)
			local band = picture:FindFirstChildOfClass("UIGradient") :: UIGradient
			local shown, low, high, plainSeen = 0, math.huge, -math.huge, false
			for _ = 1, 120 do
				steps(r, DT)
				if picture.Visible then
					shown += DT
					low = math.min(low, band.Offset.X)
					high = math.max(high, band.Offset.X)
				end
				plainSeen = plainSeen or plain.Visible
			end
			t.expect(shown).toBeGreaterThan(0.75)
			t.expect(shown).toBeLessThan(0.85)
			t.expect(low).toBeLessThan(-0.9)
			t.expect(high).toBeGreaterThan(0.9)
			t.expect(plainSeen).toBe(false)
			done(r)
		end)

		t.it("hovering a card lights its Selected halftone, no ink (I4); a click opens its pop-up", function()
			local r = rig()
			local b = r.Binder
			b:SetState(state())
			b:PlayEntrance()
			steps(r, 1)
			-- (2026-11-05) Ink.Count is the ink alive now and the entrance's ink fades: let it go, then a hover adds none
			stepUntil(r, 5, function()
				return I(r).Ink.Count == 0
			end)
			local ink = I(r).Ink.Count
			t.expect(b:_hover("Card_KoiCrate", true)).toBe(true)
			steps(r, 0.3)
			t.expect(cardOf(r, "KoiCrate").Selected).toBe(true)
			t.expect(I(r).Ink.Count <= ink).toBe(true)
			b:_hover("Card_KoiCrate", false)
			steps(r, 0.3)
			t.expect(cardOf(r, "KoiCrate").Selected).toBe(false)
			t.expect(press(r, "Card_NeonArcade")).toBe(true)
			steps(r, 0.6)
			t.expect(b:IsCardOpen()).toBe(true)
			t.expect(I(r).Popup.Item).toBe("NeonArcade")
			t.expect(cardOf(r, "NeonArcade").Selected).toBe(true) -- D27: the crate whose pop-up is open
			t.expect(press(r, "Card_KoiCrate")).toBe(false) -- the catcher is over the grid
			done(r)
		end)
	end)

	t.describe("the pop-up (D6-D8)", function()
		t.it("opens on the crate with its title, xN and only the amounts you can open (1, 3, 5, 7, 12)", function()
			local r = rig()
			local b = r.Binder
			ready(r)
			for _, have in { 1, 3, 5, 7, 12 } do
				b:SetState(state({ Crates = crates({ KoiCrate = have }) }))
				steps(r, 0.4)
				t.expect(openOn(r, "KoiCrate")).toBe(true)
				local want = Model.finalAmounts("KoiCrate", have)
				local p = I(r).Popup
				t.expect(p.Open).toBe(true)
				t.expect(p.Item).toBe("KoiCrate")
				t.expect(p.Scale).toBeCloseTo(1, 0.01) -- grown in
				t.expect(amounts(r)).toEqual(want)
				t.expect(labels(r)).toEqual(xs(want))
				t.expect(p.Title).toBe("Koi Crate")
				t.expect(p.Owned).toBe("x" .. have)
				t.expect(p.ContentsShown).toBe(true)
				t.expect(p.Desc).toBeNil()
				for j = #want + 1, 3 do
					t.expect(press(r, "Open" .. j)).toBe(false) -- a hidden amount can't be pressed
				end
				closeNow(r)
			end
			done(r)
		end)

		t.it("pops a new amount in (M12) and shrinks one you can no longer use out", function()
			local r = rig()
			local b = r.Binder
			ready(r, { Crates = crates({ KoiCrate = 3 }) })
			openOn(r, "KoiCrate")
			t.expect(labels(r)).toEqual({ "x1", "x3" })
			b:SetState(state({ Crates = crates({ KoiCrate = 7 }) })) -- a reward arrives
			steps(r, Motion.T.Arrive.PopDelay + Motion.T.Arrive.Pop.Time + 0.15)
			t.expect(amounts(r)).toEqual({ 1, 5, 7 })
			t.expect(labels(r)).toEqual({ "x1", "x5", "x7" })
			t.expect(I(r).Popup.Owned).toBe("x7")
			local pose = board(r, "Popup.Open3.Pose") :: UIScale?
			if pose ~= nil then
				t.expect(pose.Scale).toBeCloseTo(1, 0.02)
			end
			b:SetState(state({ Crates = crates({ KoiCrate = 2 }) }))
			steps(r, Motion.T.Arrive.Shrink.Time + Motion.T.Arrive.Slide.Time + 0.15)
			t.expect(amounts(r)).toEqual({ 1, 2 })
			t.expect(labels(r)).toEqual({ "x1", "x2" })
			t.expect(press(r, "Open3")).toBe(false)
			done(r)
		end)

		t.it("closes with X, a tap outside (D32) and CloseCard (Esc / B), IsCardOpen false at once; then BACK goes Back", function()
			local r = rig()
			local b = r.Binder
			b:SetState(state())
			b:PlayEntrance()
			steps(r, 1)
			for _, how in { "Close", "Outside", "CloseCard" } do
				openOn(r, "KoiCrate")
				t.expect(b:IsCardOpen()).toBe(true)
				t.expect(b:CardItem()).toBe("KoiCrate")
				t.expect(I(r).Catcher).toBe(true)
				t.expect(press(r, "Back")).toBe(false) -- the catcher covers BACK while the pop-up is open
				if how == "CloseCard" then
					b:CloseCard()
				else
					t.expect(press(r, how)).toBe(true)
				end
				t.expect(b:IsCardOpen()).toBe(false) -- LobbyController's Esc reads this right away
				steps(r, 0.6)
				local p = I(r).Popup
				t.expect(p.Open).toBe(false)
				t.expect(p.Visible).toBe(false)
				t.expect(I(r).Catcher).toBe(false)
			end
			t.expect(has(r.Calls, "Back")).toBe(false) -- closing the pop-up never goes Back
			t.expect(press(r, "Back")).toBe(true)
			steps(r, Motion.T.CloseScreen.CardFold.Stagger * 7 + Motion.T.CloseScreen.AllAfter + 0.1)
			t.expect(has(r.Calls, "Back")).toBe(true) -- after the cards fold (M13)
			done(r)
		end)

		-- (2026-11-05, the lead's live playtest) B / Backspace went Back at once with no fold: LobbyController now asks
		-- HandleBack after its CloseCard
		t.it("HandleBack (B / Backspace): the pop-up first, then M13 folds the cards bottom-first and goes Back once", function()
			local r = rig()
			local b = r.Binder
			b:SetState(state())
			b:PlayEntrance()
			steps(r, 1)
			r.Gui.Enabled = false
			t.expect(b:HandleBack()).toBe(false) -- not on screen: LobbyController goes Back itself
			r.Gui.Enabled = true
			openOn(r, "KoiCrate")
			t.expect(b:HandleBack()).toBe(true)
			steps(r, 0.5)
			t.expect(I(r).Popup.Open).toBe(false)
			t.expect(count(r.Calls, "Back")).toBe(0) -- the pop-up first (D23)
			t.expect(b:HandleBack()).toBe(true)
			t.expect(I(r).Closing).toBe(true)
			t.expect(I(r).Moment).toBe("Close")
			steps(r, 0.05)
			local cards = I(r).Cards
			t.expect(cards[#cards].Alpha < 1).toBe(true) -- the last card folds first
			t.expect(cards[1].Alpha).toBe(1)
			t.expect(b:HandleBack()).toBe(true) -- pressed again while folding: handled, no second Back
			steps(r, Motion.T.CloseScreen.CardFold.Stagger * 7 + Motion.T.CloseScreen.AllAfter + 0.1)
			t.expect(count(r.Calls, "Back")).toBe(1)
			done(r)
		end)

		-- (2026-11-05, the user: "Yes, move it") every game picture reached into the xN; the count now sits under it
		t.it("the xN sits under its picture: every item's art ends above the count, and the Koi keeps its size", function()
			local r = rig()
			local b = r.Binder
			b:SetState(state())
			b:PlayEntrance()
			steps(r, 1)
			local art = board(r, "Popup.Art") :: ImageLabel
			local owned = board(r, "Popup.Owned") :: TextLabel
			local fresh = finalClone()
			local restArtH = ((fresh :: any).Board.Popup.Art :: ImageLabel).Size.Y.Scale
			fresh:Destroy()
			local bottoms: { [string]: number } = Binder.ArtBottom
			t.expect(bottoms).never.toBeNil()
			for _, item in Model.items(state()) do
				t.expect(openOn(r, item.Id)).toBe(true)
				-- in the Popup frame's scale: the picture's visible bottom vs the count's glyph top (~70 % of its box)
				local artTop = art.Position.Y.Scale - art.Size.Y.Scale / 2
				local visibleBottom = artTop + (bottoms[art.Image] or 1) * art.Size.Y.Scale
				local glyphTop = owned.Position.Y.Scale - 0.35 * owned.Size.Y.Scale
				t.expect(visibleBottom <= glyphTop + 1e-4).toBe(true)
				if item.Id == "KoiCrate" then
					t.expect(art.Size.Y.Scale / restArtH > 0.99).toBe(true)
				end
				closeNow(r)
			end
			done(r)
		end)

		t.it("CONTENTS toggles the crate for its odds (the tiers best first in the five colours) and back; the amounts stay", function()
			local r = rig()
			local b = r.Binder
			ready(r)
			openOn(r, "NeonArcade")
			t.expect(press(r, "Contents")).toBe(true)
			steps(r, 0.8)
			local p = I(r).Popup
			t.expect(p.Contents).toBe(true)
			local tiers = Model.finalTiers("NeonArcade", {})
			t.expect(#p.Rows).toBe(#tiers)
			for j, row in tiers do
				t.expect(p.Rows[j].Tier).toBe(row.Label)
				t.expect(p.Rows[j].Chance).toBe(row.Text)
				t.expect(p.Rows[j].Skins).toBe(row.SkinsText)
				t.expect((board(r, "Popup.List.Row" .. j .. ".Tier") :: TextLabel).TextColor3:ToHex()).toBe(row.Color:ToHex())
			end
			t.expect(labels(r)).toEqual({ "x1", "x3" })
			t.expect(press(r, "Contents")).toBe(true)
			steps(r, 0.6)
			t.expect(I(r).Popup.Contents).toBe(false)
			t.expect(I(r).Popup.Open).toBe(true)
			done(r)
		end)
	end)

	t.describe("opening and using", function()
		t.it("Open xN asks for N once (one request at a time), a refusal frees it with a notice (E5), so does the timeout", function()
			local r = rig()
			local b = r.Binder
			ready(r)
			openOn(r, "KoiCrate")
			t.expect(press(r, "Open3")).toBe(true)
			t.expect(has(r.Calls, "Open KoiCrate 7")).toBe(true)
			t.expect(press(r, "Open1")).toBe(false) -- waiting for the answer: nothing more is sent
			t.expect(count(r.Calls, "Open ")).toBe(1)
			t.expect(I(r).Sending).toBe("Open")
			b:Feedback("OpenRefused", "KoiCrate", "Your crates are still opening")
			steps(r, 0.3)
			t.expect(I(r).Popup.Notice).toBe("Your crates are still opening")
			t.expect(I(r).Sending).toBeNil()
			t.expect(press(r, "Open1")).toBe(true)
			t.expect(has(r.Calls, "Open KoiCrate 1")).toBe(true)
			steps(r, Motion.T.OpenN.Timeout + 0.1) -- no answer: the buttons free again
			t.expect(I(r).Sending).toBeNil()
			t.expect(press(r, "Open2")).toBe(true)
			t.expect(has(r.Calls, "Open KoiCrate 5")).toBe(true)
			done(r)
		end)

		t.it("Busy refuses every Open until it clears", function()
			local r = rig()
			local b = r.Binder
			ready(r)
			openOn(r, "StreetPaint")
			b:SetState(state({ Busy = true }))
			steps(r, 0.1)
			t.expect(I(r).Busy).toBe(true)
			t.expect(press(r, "Open1")).toBe(false)
			t.expect(count(r.Calls, "Open ")).toBe(0)
			b:SetState(state())
			steps(r, 0.1)
			t.expect(press(r, "Open1")).toBe(true)
			t.expect(has(r.Calls, "Open StreetPaint 1")).toBe(true)
			done(r)
		end)

		t.it("a consumable shows its Desc where CONTENTS is; USE x5 is five Uses, one per answer, paced after the 3rd", function()
			local r = rig()
			local b = r.Binder
			ready(r)
			openOn(r, "CoinBoost")
			local p = I(r).Popup
			t.expect(p.ContentsShown).toBe(false)
			t.expect(p.Desc).toEqual(Model.finalDesc("CoinBoost"))
			t.expect(labels(r)).toEqual({ "x1", "x5" })
			t.expect(press(r, "Open2")).toBe(true)
			-- (2026-11-05) as in the game, each answer comes with its profile update (one boost fewer, 30 min more), so the
			-- count drops on screen while the chain runs (what broke the chain in 128449: the _popOwned name clash)
			for k = 1, 5 do
				t.expect(stepUntil(r, 2, function()
					return #r.Uses >= k
				end)).toBe(true)
				t.expect(#r.Uses).toBe(k) -- the next one waits for this one's answer
				b:SetState(state({
					Consumables = { XpBoost = 2, CoinBoost = 5 - k, QuestReroll = 1 },
					Boosts = { Coins = NOW + k * 30 * 60 },
				}))
				b:Feedback("Used", "CoinBoost")
			end
			steps(r, 3)
			t.expect(#r.Uses).toBe(5)
			for k, use in r.Uses do
				t.expect(use.Text).toBe("Use CoinBoost nil")
				if k >= 4 then
					-- RequestUseItem: a burst of 3 at 1 / s, so the 4th and the 5th each wait 1.05 s (UseGap)
					local gap = use.At - r.Uses[k - 1].At
					t.expect(string.format("use %d after %.3f s: %s", k, gap, tostring(gap >= 1.05 - 1e-3)))
						.toBe(string.format("use %d after %.3f s: true", k, gap))
				end
			end
			t.expect(I(r).Use).toBeNil()
			-- the last Coin Boost is used, but its boost runs (150 min): the card stays at x0 (PLAN D2: "consumables with a
			-- count or a running boost"), its pop-up at x0 with no amount left to use
			t.expect(I(r).Popup.Owned).toBe("x0")
			t.expect(amounts(r)).toEqual({})
			t.expect(cardOf(r, "CoinBoost")).never.toBeNil()
			t.expect(cardOf(r, "CoinBoost").Count).toBe(Model.finalCountText(0))
			done(r)
		end)

		t.it("a refused Use stops the chain and says why; Quest Reroll uses one, with no slot", function()
			local r = rig()
			local b = r.Binder
			ready(r)
			openOn(r, "CoinBoost")
			press(r, "Open2")
			t.expect(stepUntil(r, 1, function()
				return #r.Uses >= 1
			end)).toBe(true)
			b:Feedback("UseRefused", "CoinBoost", "That boost is at its 10 hour limit")
			steps(r, 3)
			t.expect(#r.Uses).toBe(1)
			t.expect(I(r).Use).toBeNil()
			closeNow(r)
			openOn(r, "QuestReroll")
			t.expect(labels(r)).toEqual({ "x1" })
			t.expect(I(r).Popup.Desc).toEqual({ "Swaps one", "weekly quest" })
			t.expect(press(r, "Open1")).toBe(true)
			t.expect(has(r.Calls, "Use QuestReroll nil")).toBe(true)
			-- (2026-11-05) its answer with the profile update: the last Quest Reroll is gone and nothing keeps it (no boost),
			-- so the stack ran out: the pop-up shuts and the card leaves (M11, D12)
			b:SetState(state({ Consumables = { XpBoost = 2, CoinBoost = 5, QuestReroll = 0 } }))
			b:Feedback("Used", "QuestReroll")
			t.expect(stepUntil(r, 3, function()
				return not I(r).Popup.Open and cardOf(r, "QuestReroll") == nil
			end)).toBe(true)
			t.expect(#ids(r)).toBe(6)
			done(r)
		end)

		t.it("hides a maxed boost's amounts (hide what can't be used)", function()
			local r = rig()
			local b = r.Binder
			ready(r, { Boosts = { Coins = NOW + 10 * 3600 } })
			openOn(r, "CoinBoost")
			t.expect(amounts(r)).toEqual({})
			t.expect(press(r, "Open1")).toBe(false)
			done(r)
		end)
	end)

	t.describe("back from the crate frame (D11, M10, M11)", function()
		local function openAndReturn(r: Rig, left: number, refund: number)
			local b = r.Binder
			b:SetState(state())
			b:PlayEntrance()
			steps(r, 1)
			openOn(r, "KoiCrate")
			press(r, "Open2")
			t.expect(has(r.Calls, "Open KoiCrate 5")).toBe(true)
			b:Throw("KoiCrate") -- CrateResult Ok: today's crate frame takes over
			-- the frame shows over the hidden Inventory; its Done brings it back in the controller's order
			b:Reset()
			steps(r, 0.2)
			b:SetState(state({ Crates = crates({ KoiCrate = left }), Coins = COINS + refund }))
			b:PlayEntrance()
			b:PunchCount("KoiCrate")
		end

		t.it("comes back with the pop-up still on that crate, the count rolled, the row re-laid and the refund counted up", function()
			local r = rig()
			openAndReturn(r, 2, 2500)
			steps(r, DT)
			t.expect(I(r).Popup.Open).toBe(true)
			t.expect(I(r).Popup.Item).toBe("KoiCrate")
			t.expect(I(r).Popup.Scale).toBeCloseTo(1, 0.01) -- at rest: no grow from the card (M10)
			-- (2026-11-05, the lead) M10's timings, which 128449 missed (the _popOwned name clash): back as it went (x7,
			-- x1 x5 x7, 143,879), at +0.3 s the new count and row, at +1.3 s the refund counted up
			t.expect(I(r).Popup.Owned).toBe("x7")
			t.expect(labels(r)).toEqual({ "x1", "x5", "x7" })
			t.expect(I(r).Coins).toBe(Model.commas(COINS))
			steps(r, 0.3 - DT)
			t.expect(I(r).Popup.Owned).toBe("x2")
			t.expect(labels(r)).toEqual({ "x1", "x2" })
			t.expect(cardOf(r, "KoiCrate").Count).toBe("x2")
			steps(r, 1.0)
			t.expect(I(r).Coins).toBe(Model.commas(COINS + 2500)) -- 146,379
			steps(r, 0.5)
			t.expect(amounts(r)).toEqual({ 1, 2 })
			t.expect(I(r).Popup.Owned).toBe("x2")
			t.expect(ids(r)[2]).toBe("KoiCrate")
			done(r)
		end)

		t.it("a stack that runs out: the pop-up closes, the card leaves, the rest slide back, the corners follow (D12, D31)", function()
			local r = rig()
			openAndReturn(r, 0, 0)
			steps(r, Motion.T.Return.EmptyClose - 0.1)
			t.expect(I(r).Popup.Open).toBe(true)
			steps(r, 2)
			t.expect(I(r).Popup.Open).toBe(false)
			t.expect(table.find(ids(r), "KoiCrate")).toBeNil()
			t.expect(board(r, "Grid.Card_KoiCrate")).toBeNil()
			t.expect(#ids(r)).toBe(6)
			if Layout ~= nil then
				local geo = Layout.geometry(I(r).Mode, 6, nil)
				local cards = I(r).Cards
				for i, card in cards do
					t.expect(boxNear(card.Box, geo.Cards[i], 1)).toBe(true)
				end
				for j, splat in geo.Splats do
					local corner = I(r).Corners[j]
					t.expect(corner.Shown).toBe(Motion.CornerSplats ~= false)
					t.expect(near(corner.X, splat.GX or (splat.CX - geo.Grid.X), 1)).toBe(true)
					t.expect(near(corner.Y, splat.GY or (splat.CY - geo.Grid.Y), 1)).toBe(true)
				end
			end
			done(r)
		end)
	end)

	t.describe("the empty state and the soon buttons (D13, Shop D11)", function()
		t.it("shows No crates yet + SHOP with no cards and no corner splats; SHOP and the + buttons say Soon! and call nothing", function()
			local r = rig()
			local b = r.Binder
			b:SetState(state({ Crates = {}, Consumables = {} }))
			b:PlayEntrance()
			steps(r, 1)
			t.expect(I(r).Empty).never.toBeNil()
			t.expect(I(r).Empty.Title).toBe("No crates yet")
			t.expect(#ids(r)).toBe(0)
			for _, corner in I(r).Corners do
				t.expect(corner.Shown).toBe(false)
			end
			local before, fx = #r.Calls, I(r).Fx.Count
			for _, name in { "Shop", "CoinsPlus", "GemsPlus" } do
				t.expect(press(r, name)).toBe(true)
				steps(r, 0.1)
			end
			t.expect(#r.Calls).toBe(before)
			if I(r).Fx.Real then
				t.expect(I(r).Fx.Count >= fx).toBe(true)
			end
			b:SetState(state())
			steps(r, 1)
			t.expect(I(r).Empty).toBeNil()
			t.expect(press(r, "Shop")).toBe(false) -- gone with the empty state
			done(r)
		end)
	end)

	t.describe("the user's click rule (D7, D26) and no dead buttons", function()
		t.it("a click lands the button's own splat at its LEFT end in its colour; a hover only turns it (M6), no ink", function()
			local r = rig()
			local b = r.Binder
			ready(r)
			openOn(r, "KoiCrate")
			local contents = board(r, "Popup.ContentsBtn") :: GuiObject
			local splat = contents:FindFirstChild("Splat") :: ImageLabel
			-- (2026-11-05) the open's ink fades first (Ink.Count is the ink alive now), then a hover adds none
			stepUntil(r, 5, function()
				return I(r).Ink.Count == 0
			end)
			local ink = I(r).Ink.Count
			t.expect(b:_hover("Contents", true)).toBe(true)
			steps(r, 0.3)
			t.expect(contents.Rotation).toBeCloseTo(Motion.T.Select.Turn.To, 0.1) -- SelectedBuy: turned 2 deg
			t.expect(I(r).Ink.Count <= ink).toBe(true)
			t.expect(splat.Visible and splat.ImageTransparency < 1).toBe(false)
			b:_hover("Contents", false)
			steps(r, 0.3)
			for _, case in { { "Contents", "Popup.ContentsBtn", Motion.C.Contents }, { "Open1", "Popup.Open1", Motion.C.Buy } } do
				press(r, case[1])
				steps(r, DT)
				local s = (board(r, case[2]) :: Instance):FindFirstChild("Splat") :: ImageLabel
				if Motion.InkFx ~= false then
					t.expect(s.Visible).toBe(true)
					t.expect(s.ImageColor3:ToHex()).toBe(case[3]:ToHex())
					t.expect(s.Position.X.Scale < 0.5).toBe(true) -- its left end (the user's 11-04 rule)
				end
				if case[1] == "Open1" then
					b:Feedback("OpenRefused", "KoiCrate", "spec")
				end
			end
			done(r)
		end)

		t.it("every button that shows does something (a call, the pop-up, CONTENTS, a notice or a Soon!)", function()
			local r = rig()
			local b = r.Binder
			b:SetState(state())
			b:PlayEntrance()
			steps(r, 1)
			local dead = {}
			for _, item in Model.items(state()) do
				if not press(r, "Card_" .. item.Id) then
					table.insert(dead, "Card_" .. item.Id)
				end
				steps(r, 0.6)
				if not b:IsCardOpen() then
					table.insert(dead, "Card_" .. item.Id .. " (no pop-up)")
				end
				for _, name in { "Contents", "Open1", "Open2", "Open3" } do
					local before, list = #r.Calls, I(r).Popup.Contents
					if press(r, name) then
						steps(r, 0.1)
						if #r.Calls == before and I(r).Popup.Contents == list then
							table.insert(dead, item.Id .. "." .. name)
						end
						if name ~= "Contents" then
							b:Feedback(if item.Kind == "Crate" then "OpenRefused" else "UseRefused", item.Id, "spec")
						end
						steps(r, 0.3)
					end
				end
				if not press(r, "Close") then
					table.insert(dead, item.Id .. ".Close")
				end
				steps(r, 0.6)
			end
			for _, name in { "CoinsPlus", "GemsPlus" } do
				if not press(r, name) then
					table.insert(dead, name)
				end
			end
			t.expect(dead).toEqual({})
			done(r)
		end)
	end)

	t.describe("devices (PLAN §6, D15-D17)", function()
		t.it("lays out PC, Console and Tablet (and Wide / Phone with a viewport) as InventoryLayout says", function()
			local r = rig()
			local b = r.Binder
			ready(r)
			local cases = {
				{ Device = "Mouse", Mode = "PC", Viewport = Vector2.new(1920, 1080) },
				{ Device = "Gamepad", Mode = "Console", Viewport = Vector2.new(1920, 1080) },
				{ Device = "Touch", Mode = "Tablet", Viewport = Vector2.new(1024, 768) },
			}
			local viewport = type(b.SetViewport) == "function"
			if viewport then
				table.insert(cases, { Device = "Mouse", Mode = "Wide", Viewport = Vector2.new(2520, 1080) })
				table.insert(cases, { Device = "Touch", Mode = "Phone", Viewport = Vector2.new(844, 390) })
			end
			local wrong = {}
			for _, case in cases do
				if viewport then
					b:SetViewport((case :: any).Viewport)
				end
				b:SetDevice(case.Device)
				steps(r, 0.3)
				local i = I(r)
				if i.Mode ~= case.Mode then
					table.insert(wrong, case.Mode .. ": mode " .. tostring(i.Mode))
				elseif Layout ~= nil then
					local geo = Layout.geometry(case.Mode, #i.Cards, if viewport then (case :: any).Viewport else nil)
					for k, card in i.Cards do
						if not boxNear(card.Box, geo.Cards[k], 1) then
							table.insert(wrong, string.format("%s: card %d at %.1f,%.1f want %.1f,%.1f", case.Mode, k, card.Box.X, card.Box.Y, geo.Cards[k].X, geo.Cards[k].Y))
						end
					end
					-- (2026-11-05) the title-safe x0.92 on a TV rides the Board's Size (Inspect's BoardScale is the motion's
					-- share, 1 at rest)
					local frame = find(r.Final, "Board") :: GuiObject
					local want = geo.BoardScale * i.BoardScale
					if not near(frame.Size.X.Scale, want, 1e-3) or not near(frame.Size.Y.Scale, want, 1e-3) then
						table.insert(wrong, string.format("%s: board size %.3f want %.3f", case.Mode, frame.Size.X.Scale, want))
					end
					if case.Mode == "Console" then
						t.expect(geo.BoardScale).toBeCloseTo(0.92, 1e-3)
						t.expect(i.BoardScale).toBeCloseTo(1, 1e-3) -- at rest
					end
				end
			end
			t.expect(wrong).toEqual({})
			if viewport then
				b:SetViewport(nil)
			end
			b:SetDevice(nil)
			done(r)
		end)

		t.it("on a gamepad the default is the first card; the pop-up's is its first amount (x1)", function()
			local r = rig()
			local b = r.Binder
			b:SetState(state())
			b:SetDevice("Gamepad")
			b:PlayEntrance()
			steps(r, 1)
			local first = b:GetDefault()
			t.expect(first).never.toBeNil()
			t.expect((first :: Instance).Name).toBe("Card_" .. Model.items(state())[1].Id)
			openOn(r, "KoiCrate")
			local inPop = b:GetDefault()
			t.expect(inPop ~= nil and (inPop :: Instance).Name).toBe("Open1")
			b:CloseCard()
			steps(r, 0.5)
			b:SetDevice(nil)
			done(r)
		end)

		-- (2026-11-05, the lead's live playtest) Step wrote the row's Visible a frame late; Roblox won't select a hidden
		-- button, so after a pop-up that hid x1 (a stack that ran out) the selection fell to CONTENTS
		t.it("a pop-up's row is Visible on the frame it opens, so a pad's x1 can be selected at once", function()
			local r = rig()
			local b = r.Binder
			b:SetState(state())
			b:SetDevice("Gamepad")
			b:PlayEntrance()
			steps(r, 1)
			local open1 = board(r, "Popup.Open1") :: GuiObject
			local contents = board(r, "Popup.ContentsBtn") :: GuiObject
			open1.Visible = false -- as a run-out left them
			contents.Visible = false
			-- what Roblox sees: a pad focus on a hidden pop-up button can't become the selection (the first one live
			-- came from _popAmounts, before _popOpen's own focus)
			local pad: any = (b :: any)._pad
			local popup = board(r, "Popup") :: Instance
			local hiddenAtFocus: { string } = {}
			if pad ~= nil then
				local focus = pad.Focus
				pad.Focus = function(self: any, obj: any)
					if obj ~= nil and obj:IsDescendantOf(popup) and not obj.Visible then
						table.insert(hiddenAtFocus, obj.Name)
					end
					return focus(self, obj)
				end
			end
			t.expect(press(r, "Card_KoiCrate")).toBe(true)
			if pad ~= nil then
				pad.Focus = nil -- the class method again
			end
			t.expect(table.concat(hiddenAtFocus, ",")).toBe("")
			t.expect(open1.Visible).toBe(true) -- no Step yet
			t.expect(contents.Visible).toBe(true)
			t.expect(I(r).Pad.Focus).toBe("Open1")
			b:CloseCard()
			steps(r, 0.5)
			b:SetDevice(nil)
			done(r)
		end)

		-- (2026-11-05, the lead's Edit preview) with a mouse the pop-up opened with x1 in its SelectedBuy look: the pad
		-- tracked focus while disabled and its OnFocus set Focus
		t.it("a mouse selects only what it hovers; a gamepad's ring selects x1, and switching to the mouse clears it", function()
			local r = rig() -- a 1920 x 1080 mouse screen
			local b = r.Binder
			ready(r)
			local function selected(): { string }
				local out = {}
				for _, a in I(r).Popup.Amounts do
					if a.Selected then
						table.insert(out, a.Text)
					end
				end
				return out
			end
			local function cardsLit(): { string }
				local out = {}
				for _, card in I(r).Cards do
					if card.Selected or card.Hover or card.Hov or (card.Scale ~= nil and card.Scale > 1.005) then
						table.insert(out, card.Id)
					end
				end
				return out
			end
			-- the mouse: a click opens the pop-up with nothing selected; a hover selects only what it is over
			t.expect(press(r, "Card_KoiCrate")).toBe(true)
			steps(r, 0.6)
			t.expect(b:IsCardOpen()).toBe(true)
			t.expect(labels(r)).toEqual({ "x1", "x5", "x7" })
			t.expect(selected()).toEqual({})
			t.expect(b:_hover("Open2", true)).toBe(true)
			steps(r, 0.3)
			t.expect(selected()).toEqual({ "x5" })
			b:_hover("Open2", false)
			steps(r, 0.3)
			t.expect(selected()).toEqual({})
			-- closing leaves no card hovered or selected
			t.expect(press(r, "Close")).toBe(true)
			steps(r, 0.6)
			t.expect(b:IsCardOpen()).toBe(false)
			t.expect(cardsLit()).toEqual({})
			-- OpenCard (Esc / B's partner) on a mouse selects nothing either
			t.expect(openOn(r, "KoiCrate")).toBe(true)
			t.expect(selected()).toEqual({})
			closeNow(r)
			t.expect(cardsLit()).toEqual({})
			-- a gamepad: the ring starts on x1, which shows selected; the mouse taking over while open clears it
			b:SetDevice("Gamepad")
			steps(r, 0.3)
			t.expect(openOn(r, "KoiCrate")).toBe(true)
			t.expect(selected()).toEqual({ "x1" })
			b:SetDevice("Mouse")
			steps(r, 0.3)
			t.expect(selected()).toEqual({})
			closeNow(r)
			t.expect(cardsLit()).toEqual({})
			done(r)
		end)
	end)

	t.describe("lifecycle", function()
		t.it("Reset keeps the pop-up on its item for the return (at rest); a fresh entrance starts closed; Destroy cleans up", function()
			local r = rig()
			local b = r.Binder
			b:SetState(state())
			b:PlayEntrance()
			steps(r, 1)
			openOn(r, "KoiCrate")
			press(r, "Contents")
			steps(r, 0.3)
			b:Reset()
			t.expect(b:IsCardOpen()).toBe(true) -- kept for M10 (the crate frame's Done comes back to it)
			t.expect(I(r).Popup.Contents).toBe(false) -- back on the crate view at rest
			t.expect(I(r).Sending).toBeNil()
			b:PlayEntrance() -- a fresh open (no PunchCount): M1 with the pop-up closed
			steps(r, DT)
			t.expect(b:IsCardOpen()).toBe(false)
			steps(r, 1)
			b:Destroy()
			local left = {}
			for _, descendant in r.Gui:GetDescendants() do
				if descendant:GetAttribute(Binder.RuntimeAttribute) == true and not descendant:IsA("UIScale") then
					table.insert(left, descendant:GetFullName())
				end
			end
			t.expect(left).toEqual({})
			r.Folder:Destroy()
		end)
	end)

	t.describe("the template (CONTRACT §3)", function()
		local frame, where = source()
		if frame == nil then
			t.skip("the runtime template (Drafts.InventoryScreen_Final) is not in this place yet", function() end)
			return
		end
		t.it("holds the §3 tree, hidden at rest, every GuiObject anchored 0.5, 0.5, nothing runtime or unarchivable (" .. where .. ")", function()
			local f = frame :: Instance
			local missing = {}
			for _, path in {
				"Background", "Background.Pattern", "Board", "Board.SplatsBehind.TopRight", "Board.SplatsBehind.BottomRight",
				"Board.SplatsBehind.BottomLeft", "Board.Grid", "Board.Left.BackBtn", "Board.Left.BackBtn.Label",
				"Board.Left.BackBtn.Splat", "Board.Left.BackBtn.Pose", "Board.Right.Coins.Amount", "Board.Right.Coins.PlusBtn",
				"Board.Right.Coins.Gain", "Board.Right.Gems.Amount", "Board.Right.Gems.PlusBtn", "Board.Popup", "Board.Popup.Pose",
				"Board.Popup.Flash.Ink1", "Board.Popup.Flash.Ink2", "Board.Popup.Box",
				"Board.Popup.CloseBtn.Splat", "Board.Popup.CloseBtn.X", "Board.Popup.Title", "Board.Popup.Art", "Board.Popup.Owned",
				"Board.Popup.Desc.Line1", "Board.Popup.Desc.Line2", "Board.Popup.List.Row1.Track.Fill", "Board.Popup.List.Row5.Chance",
				"Board.Popup.ContentsBtn.Pose", "Board.Popup.ContentsBtn.Art", "Board.Popup.ContentsBtn.Texture",
				"Board.Popup.ContentsBtn.Splat", "Board.Popup.ContentsBtn.Label", "Board.Popup.Open1.Spinner",
				"Board.Popup.Open2.Label", "Board.Popup.Open3.Splat", "Board.Popup.Notice", "Board.Empty.ShopBtn",
				"Board.FlyLayer", "Board.FocusRing", "Templates.Card.Pose", "Templates.Card.Plate", "Templates.Card.Face",
				"Templates.Card.Shade", "Templates.Card.Texture", "Templates.Card.Art", "Templates.Card.ItemName",
				"Templates.Card.Subtitle", "Templates.Card.Count.Splat", "Templates.Card.Count.Label",
			} do
				if find(f, path) == nil then
					table.insert(missing, path)
				end
			end
			t.expect(missing).toEqual({})
			-- (2026-11-04, lead) the border splat left the user's frame (Figma 1637:51), so it is optional; when present it
			-- must be its own ImageLabel, so CornerSplats = false can hide it
			local border = find(f, "Board.Popup.BorderSplat")
			if border ~= nil then
				t.expect(border:IsA("ImageLabel")).toBe(true)
			end
			t.expect((f :: GuiObject).Visible).toBe(false)
			t.expect((find(f, "Templates") :: GuiObject).Visible).toBe(false)
			t.expect((find(f, "Board.Popup") :: GuiObject).Visible).toBe(false)
			t.expect(f:GetAttribute("Version")).toBe("InventoryFinal")
			t.expect(f:GetAttribute("DesignWidth")).toBe(1920)
			t.expect(f:GetAttribute("DesignHeight")).toBe(1080)
			local bad = {}
			for _, d in f:GetDescendants() do
				if d:IsA("GuiObject") and d.AnchorPoint ~= Vector2.new(0.5, 0.5) then
					table.insert(bad, "anchor " .. d:GetFullName())
				end
				if d:GetAttribute(Binder.RuntimeAttribute) ~= nil then
					table.insert(bad, "runtime " .. d:GetFullName())
				end
				if not d.Archivable then
					table.insert(bad, "unarchivable " .. d:GetFullName()) -- UiScreens' clone would drop it
				end
				if d:IsA("ImageLabel") and (d.Image == "" or string.match(d.Image, "^rbxassetid://0*$") ~= nil) then
					table.insert(bad, "no picture " .. d:GetFullName())
				end
			end
			t.expect(bad).toEqual({})
			t.expect(ServerStorage:FindFirstChild(FOLDER)).toBeNil()
		end)
	end)
end
