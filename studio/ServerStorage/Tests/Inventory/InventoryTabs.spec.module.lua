--!strict
--[[
	InventoryTabs.spec (INVENTORY tabs build, 2026-11-17; plan reference/inventory_v3/PLAN.md §3–§6, §8; record
	reference/inventory_v3/build/CHANGES.md): the user's Figma INVENTORY frame (NewInkShot 2214:1093) as the live
	Inventory's "Tabs" look.
	  * The template: StarterGui.UI.InventoryScreen's Tabs frame once swapped, else StarterGui.UI.Drafts.InventoryScreen_Tabs
	    (skips cleanly when neither is in the place): every part the binder reads, the switches, anchors 0.5, 0.5, pictures.
	  * InventoryTabsData: what each tab lists (D4–D8, D12, D15, D16, D27), the slots (D6), the default card, the action.
	  * InventoryTabsLayout: PC / Wide / Console / Tablet / Phone (§6).
	  * The binder (InventoryController.InventoryScreenTabs) bound onto a clone parked in ServerStorage with fake actions:
	    time moves only through Step(dt). Opens on ALL; tabs switch (M2) and CycleTab wraps; a crate shows OPEN, its usable
	    amounts and CONTENTS; CONTENTS opens the odds and Back closes them first; OPEN sends the chosen amount; NAME TAG opens
	    on the worn title with UNEQUIP, which is optimistic and answered by Feedback; EMOTES opens on Dance with no button;
	    the X closes; every device; a clean Destroy.
	  * (2026-11-18 phone + console playtest, r6) the board fits the gui's safe area; a phone keeps the item info where its
	    layout puts it; every touch target is at least 44 pt; the pad's focus follows LB / RB; the ring frames the card
	    you see.
	Owner: INVENTORY tabs build, 2026-11-17.
]]

local ServerStorage = game:GetService("ServerStorage")
local StarterGui = game:GetService("StarterGui")
local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local IC = StarterPlayer.StarterPlayerScripts.Client.Controllers:FindFirstChild("InventoryController")
local BinderModule = if IC ~= nil then IC:FindFirstChild("InventoryScreenTabs") else nil
local DataModule = if IC ~= nil then IC:FindFirstChild("InventoryTabsData") else nil
local LayoutModule = if IC ~= nil then IC:FindFirstChild("InventoryTabsLayout") else nil
local FOLDER = "InventoryTabsSpec"

local function find(root: Instance?, path: string): any
	local node: Instance? = root
	for part in string.gmatch(path, "[^%.]+") do
		node = if node ~= nil then node:FindFirstChild(part) else nil
	end
	return node
end

-- the Tabs frame to test: the live screen's once swapped, else the draft
local function source(): Frame?
	local ui = StarterGui:FindFirstChild("UI")
	local live = if ui ~= nil then ui:FindFirstChild("InventoryScreen") else nil
	if live ~= nil and live:FindFirstChild("Tabs") ~= nil then
		return live.Tabs
	end
	local draft = find(ui, "Drafts.InventoryScreen_Tabs.Tabs")
	return draft
end

local function fakeState(): any
	return {
		Crates = { KoiCrate = 7, CosmicVault = 12, NeonArcade = 3, StreetPaint = 1 },
		Consumables = { XpBoost = 2 },
		Boosts = {},
		Now = 1800000000,
		Coins = 143879,
		Gems = 25,
		OwnedSkins = {},
		New = {},
		Busy = false,
		Skins = {},
		SkinByGun = {},
		Titles = { FreshInk = true, FrostGlint = true, ToxicOoze = true },
		EquippedTitle = "FreshInk",
		Seen = {},
	}
end

type Rig = { Gui: ScreenGui, Folder: Folder, Binder: any, Calls: { string } }

local function rig(): Rig
	local folder = Instance.new("Folder")
	folder.Name = FOLDER
	folder.Archivable = false
	folder.Parent = ServerStorage
	local gui = Instance.new("ScreenGui")
	gui.Name = "InventoryScreen"
	gui:SetAttribute("Look", "Tabs")
	local tabs = (source() :: any):Clone()
	tabs.Visible = false
	tabs.Parent = gui
	gui.Parent = folder
	local calls: { string } = {}
	local function rec(s: string)
		table.insert(calls, s)
	end
	local actions = {
		Back = function()
			rec("Back")
		end,
		Open = function(id: string, n: number)
			rec("Open " .. id .. " " .. n)
		end,
		Use = function(id: string)
			rec("Use " .. id)
		end,
		Seen = function(id: string)
			rec("Seen " .. id)
		end,
		Equip = function(kind: string, id: string)
			rec("Equip " .. kind .. " " .. id)
		end,
		Unequip = function(kind: string, id: string)
			rec("Unequip " .. kind .. " " .. id)
		end,
		Inspect = function(kind: string, id: string)
			rec("Inspect " .. kind .. " " .. id)
		end,
		Shop = function(where: string)
			rec("Shop " .. tostring(where))
		end,
		MarkNew = function(keys: { string })
			rec("MarkNew " .. #keys)
		end,
	}
	local Binder = require(BinderModule :: ModuleScript) :: any
	local b = Binder.bind(gui, actions)
	b:SetViewport(Vector2.new(1920, 1080))
	b:SetDevice("Mouse")
	return { Gui = gui, Folder = folder, Binder = b, Calls = calls }
end

local function steps(r: Rig, seconds: number)
	for _ = 1, math.max(1, math.ceil(seconds * 60 - 1e-6)) do
		r.Binder:Step(1 / 60)
	end
end

local function open(r: Rig)
	r.Binder:SetState(fakeState())
	r.Binder:PlayEntrance()
	steps(r, 1.0)
end

local function done(r: Rig)
	pcall(function()
		r.Binder:Reset()
		r.Binder:Destroy()
	end)
	r.Folder:Destroy()
end

local function has(list: { string }, text: string): boolean
	return table.find(list, text) ~= nil
end

return function(t: TestKit.Context)
	local src = source()
	if src == nil or BinderModule == nil or DataModule == nil or LayoutModule == nil then
		t.skip("InventoryTabs (no Tabs template or no InventoryScreenTabs / InventoryTabsData / InventoryTabsLayout)", function() end)
		return
	end
	local Data = require(DataModule) :: any
	local Layout = require(LayoutModule) :: any

	t.afterEach(function()
		local left = ServerStorage:FindFirstChild(FOLDER)
		while left ~= nil do
			left:Destroy()
			left = ServerStorage:FindFirstChild(FOLDER)
		end
	end)

	local problems: { string } = {}
	local function want(label: string, actual: any, expected: any, tol: number?)
		local ok
		if type(expected) == "number" and type(actual) == "number" then
			ok = math.abs(actual - expected) <= (tol or 1e-6)
		else
			ok = actual == expected
		end
		if not ok then
			table.insert(problems, string.format("%s = %s, expected %s", label, tostring(actual), tostring(expected)))
		end
	end
	local function it(name: string, body: () -> ())
		t.it(name, function()
			table.clear(problems)
			local ok, err = xpcall(body, debug.traceback)
			local lines = table.clone(problems)
			table.clear(problems)
			if not ok then
				table.insert(lines, 1, "error: " .. tostring(err))
			end
			if #lines > 0 then
				error(string.format("failed: %d problem(s):\n    %s", #lines, table.concat(lines, "\n    ")), 0)
			end
		end)
	end

	t.describe("the template (Figma 2214:1093)", function()
		it("the switches and every part the binder reads", function()
			local s = src :: any
			want("Version", s:GetAttribute("Version"), "InventoryTabs")
			for k, v in { SelectPop = true, OutlineByRarity = false, AvatarStage = true, CountOnAll = true, Shine = true,
				Contents = true, Pages = false, InkFx = false } do
				want("switch " .. k, s:GetAttribute(k), v)
			end
			for _, path in {
				"Scrim", "Board.Fit", "Board.Stage.View", "Board.Stage.Picture", "Board.Stage.SkinView", "Board.Stage.Tag",
				"Board.Stage.Burst", "Board.Stage.Odds.Row5.Track.Fill", "Board.Header.Title.Text", "Board.Header.Underline",
				"Board.Close.CloseBtn", "Board.TabBar.Tab1.White", "Board.TabBar.Tab5.Label", "Board.Grid.Scroller",
				"Board.Grid.Track.Thumb", "Board.Info.NameClip.NameA", "Board.Info.NameClip.NameB", "Board.Info.Description",
				"Board.Info.ContentsBtn", "Board.Action.ActionBtn.Clip.LabelA", "Board.Amounts.Chip3", "Board.Amounts.InspectBtn",
				"Board.Wallet.Coins.Amount", "Board.Wallet.Gems.PlusBtn", "Board.Fx.Toast", "Board.Fx.FocusRing",
				"Templates.Card.RestLook.Clip.Art", "Templates.Card.RestLook.Count.Label", "Templates.Card.SelLook.Outline",
				"Templates.Card.SelLook.Face", "Templates.Card.Badge",
			} do
				want("part " .. path, find(s, path) ~= nil, true)
			end
			want("no child named Selected on the card", find(s, "Templates.Card.Selected"), nil)
			-- (2026-11-17 playtest) Roblox still draws a 1 px scroll line at ScrollBarThickness 0: its image is hidden too
			local sc = find(s, "Board.Grid.Scroller") :: any
			want("the grid draws no scroll bar of its own", if sc ~= nil then sc.ScrollBarImageTransparency else nil, 1)
		end)
		it("anchors 0.5, 0.5 and every picture set", function()
			local off, empty = 0, 0
			for _, d in (src :: any):GetDescendants() do
				if d:IsA("GuiObject") and d.AnchorPoint ~= Vector2.new(0.5, 0.5) then
					off += 1
				end
				if d:IsA("ImageLabel") and d.Image == "" and d.Name ~= "Art" and d.Name ~= "Picture" then
					empty += 1
				end
			end
			want("anchors off", off, 0)
			want("empty pictures", empty, 0)
		end)
	end)

	t.describe("InventoryTabsData and InventoryTabsLayout (§4, §6, §8)", function()
		it("what each tab lists", function()
			local st = fakeState()
			local all = Data.cards(st, "All")
			local crates = Data.cards(st, "Crates")
			local tags = Data.cards(st, "NameTag")
			local emotes = Data.cards(st, "Emotes")
			local effects = Data.cards(st, "Effects")
			want("crates tab = 4 crates + 1 boost (D27)", #crates, 5)
			want("first crate = Cosmic Vault (by value)", crates[1] and crates[1].Key, "Crate:CosmicVault")
			want("emotes = 6", #emotes, 6)
			want("effects = GOO BURST", effects[1] and effects[1].Key, "Effect:GooBurst")
			want("GOO BURST worn", effects[1] and effects[1].Equipped, true)
			want("ALL = owned + emotes + effects, nothing locked", #all, 5 + 3 + 6 + 1)
			for _, c in all do
				want("ALL owned " .. c.Key, c.Owned, true)
			end
			-- NAME TAG: 3 owned titles + Tidal Wave locked (Fresh Ink is owned here)
			want("name tags", #tags, 4)
			local last = tags[#tags]
			want("locked Tidal Wave last", last and last.Key, "Title:TidalWave")
			want("locked line", last and last.Desc, "A Missions reward (tier 16)")
			want("locked: no button (D8)", Data.actionOf(last), nil)
			want("worn title: UNEQUIP", Data.actionOf(tags[1] and (function()
				for _, c in tags do
					if c.Id == "FreshInk" then
						return c
					end
				end
				return nil
			end)()), "UNEQUIP")
			want("emote: no button (D15)", Data.actionOf(emotes[1]), nil)
			want("crate: OPEN", Data.actionOf(crates[1]), "OPEN")
			want("boost: USE", Data.actionOf(crates[5]), "USE")
			want("counts on crates (D12)", crates[1] and crates[1].ShowCount, true)
			want("no count on emotes (D12)", emotes[1] and emotes[1].ShowCount, false)
			want("EMOTES opens on Dance (D20)", Data.defaultKey(emotes, "Emotes"), "Emote:Dance")
			want("NAME TAG opens on the worn title", Data.defaultKey(tags, "NameTag"), "Title:FreshInk")
			want("slots: 0 -> 6", Data.slots(0), 6)
			want("slots: 7 -> 9", Data.slots(7), 9)
			want("slots: 15 -> 15", Data.slots(15), 15)
		end)
		it("every device", function()
			local pc = Layout.of("PC", Vector2.new(1920, 1080))
			want("PC fit", pc.Fit, 1)
			local tv = Layout.of("Console", Vector2.new(1920, 1080))
			want("TV fit (0.92 title-safe)", tv.Fit, 0.92, 1e-6)
			want("TV glyphs", tv.Glyphs, true)
			local wide = Layout.of("Wide", Vector2.new(2560, 1080))
			want("ultrawide keeps full height", wide.Fit, 1)
			local tablet = Layout.of("Tablet", Vector2.new(1024, 768))
			want("tablet fit", tablet.Fit, 1024 / 1920, 1e-6)
			want("tablet hit frames", tablet.Touch, true)
			local phone = Layout.of("Phone", Vector2.new(844, 390))
			want("phone canvas", phone.Canvas, Vector2.new(1097, 507))
			want("phone grid 80 %", phone.Groups.Grid.S, 0.8)
			want("phone wallet row", phone.WalletRow, true)
			want("phone taller grid", phone.ClipH, 478)
		end)
	end)

	t.describe("the binder (InventoryScreenTabs)", function()
		it("binds; opens on ALL with the first card selected; the wallet shows", function()
			local r = rig()
			open(r)
			local v = r.Binder:Inspect()
			want("design", v.Design, "Tabs")
			want("tab", v.Tab, "All")
			want("selected", v.Selected, "Crate:CosmicVault")
			want("action", v.Action, "OPEN")
			want("coins", v.Coins, "143,879")
			want("gems", v.Gems, "25")
			want("slots (15 cards -> 15)", v.Slots, 15)
			done(r)
		end)
		it("tabs switch (M2) and CycleTab wraps", function()
			local r = rig()
			open(r)
			r.Binder:_press("Tab4")
			steps(r, 0.8)
			local v = r.Binder:Inspect()
			want("tab", v.Tab, "Emotes")
			want("EMOTES opens on Dance", v.Selected, "Emote:Dance")
			want("no button on an emote", v.Action, nil)
			want("the stage plays the emote (D9; no puppet in a spec)", v.Stage.Emote, "Dance")
			r.Binder:CycleTab(1)
			steps(r, 0.8)
			want("next = NAME TAG", r.Binder:Inspect().Tab, "NameTag")
			r.Binder:CycleTab(1)
			steps(r, 0.8)
			want("wraps to ALL", r.Binder:Inspect().Tab, "All")
			done(r)
		end)
		it("a click right after a tab switch leaves one card selected (2026-11-17 playtest)", function()
			local r = rig()
			open(r)
			local before = r.Binder:Inspect().Count
			r.Binder:_press("Tab2")
			for _ = 1, 120 do -- step until CRATES' cards are built: the default card's grow is still waiting
				steps(r, 1 / 60)
				if r.Binder:Inspect().Count ~= before then
					break
				end
			end
			want("CRATES built", r.Binder:Inspect().Count ~= before, true)
			r.Binder:_press("Card_Crate:KoiCrate")
			steps(r, 1)
			local big = {}
			for _, c in r.Binder:Inspect().Cards do
				if c.Sel > 0.5 then
					table.insert(big, c.Key)
				end
			end
			want("one enlarged card", table.concat(big, ","), "Crate:KoiCrate")
			done(r)
		end)
		it("the stage camera backs off to fit a tall avatar (2026-11-17 playtest)", function()
			local r = rig()
			open(r)
			local b = r.Binder
			local part = Instance.new("Part")
			part.Size = Vector3.new(2, 7.4, 1)
			part.CFrame = CFrame.new(0, 3.55, 0) -- feet at -0.15, antlers at 7.25 (the playtest avatar)
			part.Parent = b.world
			local stray = Instance.new("Part") -- a part mid-load, far from the body: skipped (the second playtest)
			stray.Size = Vector3.new(1, 1, 1)
			stray.CFrame = CFrame.new(0, 21, 0)
			stray.Parent = b.world
			b.puppet = { SetEmote = function() end, Destroy = function() end }
			steps(r, 1)
			stray:Destroy()
			local cam = b:Inspect().Stage.Camera
			want("camera measured", cam ~= nil, true)
			if cam ~= nil then
				local half = cam.Distance * math.tan(math.rad(15))
				want("the antlers in view", cam.Height + half >= 7.25, true)
				want("the feet in view", cam.Height - half <= -0.15, true)
				want("never closer than the plan's 12.6", cam.Distance >= 12.6, true)
				want("the stray part was skipped (not backed off to the 20 limit)", cam.Distance < 19, true)
			end
			b.puppet = nil
			part:Destroy()
			done(r)
		end)
		it("a crate: amounts, CONTENTS, the odds, Back closes them first, OPEN sends the amount", function()
			local r = rig()
			open(r)
			r.Binder:_press("Card_Crate:KoiCrate")
			steps(r, 0.6)
			local v = r.Binder:Inspect()
			want("selected Koi", v.Selected, "Crate:KoiCrate")
			want("OPEN", v.Action, "OPEN")
			want("amounts x1 x5 x7", table.concat(v.Chips, " "), "1 5 7")
			want("CONTENTS pill", v.Contents, true)
			r.Binder:_press("Contents")
			steps(r, 0.6)
			want("odds open", r.Binder:Inspect().Odds, true)
			want("IsCardOpen", r.Binder:IsCardOpen(), true)
			want("Back closes the odds", r.Binder:HandleBack(), true)
			steps(r, 0.3)
			want("odds closed", r.Binder:Inspect().Odds, false)
			want("Back then goes on", r.Binder:HandleBack(), false)
			r.Binder:_press("Chip2")
			r.Binder:_press("Action")
			steps(r, 0.2)
			want("OPEN x5", has(r.Calls, "Open KoiCrate 5"), true)
			done(r)
		end)
		it("NAME TAG: the worn title, UNEQUIP optimistic, answered by Feedback", function()
			local r = rig()
			open(r)
			r.Binder:_press("Tab5")
			steps(r, 0.8)
			local v = r.Binder:Inspect()
			want("tab", v.Tab, "NameTag")
			want("opens on the worn title", v.Selected, "Title:FreshInk")
			want("UNEQUIP", v.Action, "UNEQUIP")
			r.Binder:_press("Action")
			steps(r, 0.4)
			want("Unequip sent", has(r.Calls, "Unequip Title FreshInk"), true)
			want("label rolls to EQUIP", r.Binder:Inspect().ActionText, "EQUIP")
			local st = fakeState()
			st.EquippedTitle = ""
			r.Binder:SetState(st)
			r.Binder:Feedback("Unequipped", "Title:FreshInk")
			steps(r, 0.4)
			v = r.Binder:Inspect()
			want("no override left", v.Overrides, 0)
			want("EQUIP now", v.Action, "EQUIP")
			r.Binder:_press("Card_Title:TidalWave")
			steps(r, 0.4)
			want("locked: no button", r.Binder:Inspect().Action, nil)
			done(r)
		end)
		it("the board fits the gui's safe area, not the whole screen (2026-11-18 phone playtest)", function()
			local Binder = require(BinderModule :: ModuleScript) :: any
			local safe = Binder.screenSize({ AbsoluteSize = Vector2.new(750, 369) }, { ViewportSize = Vector2.new(844, 390) })
			want("an iPhone's safe area, not its 844 x 390 screen", safe, Vector2.new(750, 369))
			local early = Binder.screenSize({ AbsoluteSize = Vector2.zero }, { ViewportSize = Vector2.new(844, 390) })
			want("the camera until the gui has a size", early, Vector2.new(844, 390))
			local phone = Layout.of("Phone", safe)
			want("the phone board fits the safe width", phone.Canvas.X * phone.Fit <= 750 + 1e-6, true)
			want("the phone board fits the safe height", phone.Canvas.Y * phone.Fit <= 369 + 1e-6, true)
		end)
		it("a phone keeps the item info where its layout puts it (2026-11-18 phone playtest)", function()
			local r = rig()
			open(r)
			local b = r.Binder
			local vp = Vector2.new(750, 369)
			b:SetViewport(vp)
			b:SetDevice("Touch")
			steps(r, 0.5)
			local spot = Layout.of("Phone", vp).Groups.Info
			local pos = b.groups.Info.frame.Position
			want("Info x on a phone", pos.X.Offset, spot.X, 0.5)
			want("Info y on a phone", pos.Y.Offset, spot.Y, 0.5)
			b:SetViewport(Vector2.new(1920, 1080))
			b:SetDevice("Mouse")
			steps(r, 0.5)
			local pc = b.groups.Info.frame.Position
			want("Info back at the PC spot x", pc.X.Offset, 960, 0.5)
			want("Info back at the PC spot y", pc.Y.Offset, 540, 0.5)
			done(r)
		end)
		it("every touch target is at least 44 pt on a phone; hidden with a mouse (2026-11-18 phone playtest)", function()
			local r = rig()
			open(r)
			local b = r.Binder
			b:SetViewport(Vector2.new(750, 369))
			b:SetDevice("Touch")
			local small = {}
			local count = 0
			for _, h in b.hits do
				count += 1
				local k = b:_screenK(h.btn)
				local w, hh = h.hit.Size.X.Offset * k, h.hit.Size.Y.Offset * k
				want(h.btn.Name .. " hit shown", h.hit.Visible, true)
				if w < 44 - 1e-3 or hh < 44 - 1e-3 then
					table.insert(small, string.format("%s %.1fx%.1f", h.btn:GetFullName(), w, hh))
				end
			end
			want("hits (5 tabs + X, the button, CONTENTS, INSPECT, 3 chips, 2 plus)", count, 14)
			want("under 44 pt", table.concat(small, "; "), "")
			b:SetViewport(Vector2.new(1920, 1080))
			b:SetDevice("Mouse")
			for _, h in b.hits do
				want(h.btn.Name .. " hit hidden with a mouse", h.hit.Visible, false)
			end
			done(r)
		end)
		it("the pad's focus follows LB / RB to the new tab's card (2026-11-18 console playtest)", function()
			local r = rig()
			local b = r.Binder
			b:SetDevice("Gamepad")
			open(r)
			want("first focus: the selected card", b:Inspect().PadFocus, "Card_Crate:CosmicVault")
			b:CycleTab(1)
			steps(r, 1)
			want("CRATES", b:Inspect().Tab, "Crates")
			want("focus on CRATES' selected card", b:Inspect().PadFocus, "Card_" .. tostring(b:Inspect().Selected))
			b:SetTab("Effects")
			steps(r, 1)
			want("focus on EFFECTS' card", b:Inspect().PadFocus, "Card_" .. tostring(b:Inspect().Selected))
			local rec = b:_recOf(b:Inspect().Selected)
			want("the focus is a live card", rec ~= nil and rec.inst.Parent ~= nil and b.padFocus == rec.inst, true)
			done(r)
		end)
		it("the focus ring frames the card you see (2026-11-18 console playtest)", function()
			local r = rig()
			open(r)
			local b = r.Binder
			local sel = b:_recOf(b:Inspect().Selected)
			want("the selected card: its SelLook", sel ~= nil and b:_ringTarget(sel.inst) == sel.selFrame, true)
			local other = nil
			for _, rec in b.cards do
				if not rec.empty and rec ~= sel then
					other = rec
					break
				end
			end
			want("another card: its RestLook", other ~= nil and b:_ringTarget(other.inst) == other.rest, true)
			want("a tab: itself", b:_ringTarget(b.R.tabs[2]), b.R.tabs[2])
			done(r)
		end)
		it("UiFx stands down on this screen's buttons: one ring, no tap area on top (2026-11-18 r6d)", function()
			local UiFxModule = StarterPlayer.StarterPlayerScripts.Client:FindFirstChild("UI")
			UiFxModule = if UiFxModule ~= nil then UiFxModule:FindFirstChild("UiFx") else nil
			local UiFx = if UiFxModule ~= nil then (require(UiFxModule :: ModuleScript) :: any) else nil
			local r = rig()
			open(r)
			local b = r.Binder
			local rec = b:_recOf(b:Inspect().Selected)
			if UiFx ~= nil and rec ~= nil then
				UiFx.Button(rec.inst) -- what UiScreens' DescendantAdded does once a card joins the screen
			end
			local sio = if rec ~= nil then rec.inst.SelectionImageObject else nil
			want("the card keeps the screen's empty selection box", sio ~= nil and sio.Name == "NoSelectionBox", true)
			local close = b.R.close
			if UiFx ~= nil then
				UiFx.Button(close)
			end
			want("the X keeps its empty selection box", close.SelectionImageObject ~= nil and close.SelectionImageObject.Name == "NoSelectionBox", true)
			want("no UiFx tap area on the X", close:FindFirstChild("UiFxHitArea"), nil)
			done(r)
		end)
		it("the X closes (Back); every device lays out; Destroy cleans up", function()
			local r = rig()
			open(r)
			for _, d in { { "Gamepad", Vector2.new(1920, 1080), "Console" }, { "Touch", Vector2.new(844, 390), "Phone" },
				{ "Touch", Vector2.new(1024, 768), "Tablet" }, { "Mouse", Vector2.new(2560, 1080), "Wide" } } do
				r.Binder:SetViewport(d[2])
				r.Binder:SetDevice(d[1])
				want(d[3] .. " mode", r.Binder:Inspect().Mode, d[3])
			end
			r.Binder:SetViewport(Vector2.new(1920, 1080))
			r.Binder:SetDevice("Mouse")
			r.Binder:_press("Close")
			steps(r, 0.2)
			want("Back", has(r.Calls, "Back"), true)
			r.Binder:Reset()
			r.Binder:Destroy()
			local cards = 0
			for _, d in r.Gui:GetDescendants() do
				if d:GetAttribute("InventoryRuntime") == true and d:IsA("GuiObject") and string.sub(d.Name, 1, 5) == "Card_" then
					cards += 1
				end
			end
			want("cards gone", cards, 0)
			r.Folder:Destroy()
		end)
	end)
end
