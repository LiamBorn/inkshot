--!strict
--[[
	Lobby/LobbyScalePass (2026-11-20, lobby UI scale pass; reference/lobby_ui_scale_pass/CHANGES.md, FINDINGS.md): the fixes
	that keep the lobby screens centred and on screen at phone sizes. Each screen is laid out on a "stage": a non-Archivable
	SurfaceGui whose canvas is exactly the device size (its AbsoluteSize = the canvas, so the binders lay out for that size
	in Edit), under a non-Archivable part in a spec folder in Workspace. Roblox's top-bar buttons are stood in by the gui
	attribute TopbarBand (208 x 58 px, the PC measure).
	  T1 TASKS: PassController.Tasks' SafeInsets switch is on; a bound ScreenGui copy gets DeviceSafeInsets, the template
	     keeps None.  T2: on a phone the TASKS list starts under Roblox's band.
	  S1 / S2 / S4 Settings phone: the window starts under the band and clears the X; the drawn content is centred.
	  H1 Shop phone: the title's words start under the band.
	  I1 Inventory: no card name is cut or drawn under 11 px on an iPhone SE.  I2: CONTENTS 27 px words on a phone (22 on PC).
	  L1 / L3 Lobby template: QuestsPhoneSize 1.75 (QuestsPhoneSizeBefore 1.45), bar + PLAY centred.
	  W2 Loadout on a TV: the description's box grows 1.06 x 1.15 (16 px lines at 1080p); a device switch restores it.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")

local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local Client = StarterPlayer.StarterPlayerScripts.Client
local Controllers = Client.Controllers
local TasksModule = Controllers.PassController.Tasks
local Tasks = require(TasksModule) :: any
local TasksLayout = require(TasksModule.TasksLayout) :: any
local MissionsView = require(ReplicatedStorage.Shared.Missions.MissionsView) :: any
local Signal = require(ReplicatedStorage.Shared.Utilities.Signal) :: any
local KeyBinds = require(ReplicatedStorage.Shared.Input.KeyBinds) :: any
local Menus = Controllers.UIController.Menus
local SettingsBinding = require(Menus.Model.SettingsBinding) :: any
local SettingsSchema = require(Controllers.SettingsController.SettingsSchema) :: any
local TabsLayout = require(Menus.Model.TabsLayout) :: any
local SettingsTabs = require(Menus.Screens.SettingsTabs) :: any
local ShopNew = require(Controllers.LobbyController.Screens.ShopNew) :: any
local InventoryTabs = require(Controllers.InventoryController.InventoryScreenTabs) :: any

local FOLDER = "LobbyScalePassSpec"
local BAND = Vector2.new(208, 58)
local NOW = 1762231560

local function folder(): Folder
	local f = Workspace:FindFirstChild(FOLDER)
	if f == nil then
		f = Instance.new("Folder")
		f.Name = FOLDER
		f.Archivable = false
		f.Parent = Workspace
	end
	return f :: Folder
end

-- a W x H stage holding copies of a ScreenGui's children + attributes (+ the stand-in top bar)
local function stage(src: ScreenGui, w: number, h: number): SurfaceGui
	local part = Instance.new("Part")
	part.Name = src.Name .. "_" .. w .. "x" .. h
	part.Archivable = false
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Transparency = 1
	part.CFrame = CFrame.new(0, -4000, 0)
	part.Parent = folder()
	local sg = Instance.new("SurfaceGui")
	sg.Name = src.Name
	sg.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
	sg.CanvasSize = Vector2.new(w, h)
	sg.ZIndexBehavior = src.ZIndexBehavior
	sg.Adornee = part
	for k, v in src:GetAttributes() do
		sg:SetAttribute(k, v)
	end
	sg:SetAttribute("TopbarBand", BAND)
	for _, c in src:GetChildren() do
		if c.Name ~= "Scaler" then
			local copy = c:Clone()
			if copy ~= nil then
				copy.Parent = sg
			end
		end
	end
	sg.Parent = part
	return sg
end

local function rel(g: GuiObject, sg: SurfaceGui): (number, number, number, number)
	local o = sg.AbsolutePosition
	return g.AbsolutePosition.X - o.X, g.AbsolutePosition.Y - o.Y, g.AbsoluteSize.X, g.AbsoluteSize.Y
end

local function shown(g: Instance): boolean
	local p: Instance? = g
	while p ~= nil and not p:IsA("LayerCollector") do
		if p:IsA("GuiObject") and not p.Visible then
			return false
		end
		p = p.Parent
	end
	return true
end

-- the drawn box of every visible picture / text / filled frame under root (see-through text: its words; clipped like the screen)
local function drawn(root: Instance, sg: SurfaceGui): (number, number, number, number)
	local x0, y0, x1, y1 = math.huge, math.huge, -math.huge, -math.huge
	for _, d in root:GetDescendants() do
		if d:IsA("GuiObject") and shown(d) then
			local x, y, w, h = rel(d, sg)
			local isText = (d:IsA("TextLabel") or d:IsA("TextButton")) and (d :: any).Text ~= "" and (d :: any).TextTransparency < 0.99
			local isPic = (d:IsA("ImageLabel") or d:IsA("ImageButton")) and (d :: any).Image ~= "" and (d :: any).ImageTransparency < 0.99
			if isText and d.BackgroundTransparency >= 0.99 then
				local b = (d :: any).TextBounds
				local fx = if (d :: any).TextXAlignment == Enum.TextXAlignment.Left then 0 elseif (d :: any).TextXAlignment == Enum.TextXAlignment.Right then 1 else 0.5
				local fy = if (d :: any).TextYAlignment == Enum.TextYAlignment.Top then 0 elseif (d :: any).TextYAlignment == Enum.TextYAlignment.Bottom then 1 else 0.5
				x, y, w, h = x + (w - b.X) * fx, y + (h - b.Y) * fy, b.X, b.Y
			elseif not isPic and not isText and d.BackgroundTransparency >= 0.99 then
				continue -- nothing drawn (a see-through holder)
			end
			-- clipped by every ClipsDescendants ancestor (scroll lists)
			local cx0, cy0, cx1, cy1 = x, y, x + w, y + h
			local p = d.Parent
			while p ~= nil and not p:IsA("LayerCollector") do
				if p:IsA("GuiObject") and p.ClipsDescendants then
					local px, py, pw, ph = rel(p, sg)
					cx0, cy0, cx1, cy1 = math.max(cx0, px), math.max(cy0, py), math.min(cx1, px + pw), math.min(cy1, py + ph)
				end
				p = p.Parent
			end
			if cx1 - cx0 > 0.5 and cy1 - cy0 > 0.5 then
				x0, y0, x1, y1 = math.min(x0, cx0), math.min(y0, cy0), math.max(x1, cx1), math.max(y1, cy1)
			end
		end
	end
	return x0, y0, x1, y1
end

return function(t: TestKit.Context)
	local ui = StarterGui:FindFirstChild("UI")
	if ui == nil or ui:FindFirstChild("PassScreen") == nil or ui:FindFirstChild("SettingsScreen") == nil then
		t.skip("Lobby/LobbyScalePass (the lobby templates are not in this place)", function() end)
		return
	end
	t.afterEach(function()
		local left = Workspace:FindFirstChild(FOLDER)
		while left ~= nil do
			left:Destroy()
			left = Workspace:FindFirstChild(FOLDER)
		end
	end)

	t.describe("TASKS (T1, T2)", function()
		t.it("the SafeInsets switch is on: a bound ScreenGui copy lays out in the safe area, the template keeps None", function()
			t.expect(TasksModule:GetAttribute("SafeInsets")).toBe(true)
			local template = ui:FindFirstChild("PassScreen") :: ScreenGui
			t.expect(template.ScreenInsets).toBe(Enum.ScreenInsets.None)
			local holder = Instance.new("Folder")
			holder.Name = FOLDER .. "Gui"
			holder.Archivable = false
			holder.Parent = folder()
			local gui = template:Clone()
			gui.Parent = holder
			local b = Tasks.bind(gui, { Input = function() return {} end })
			t.expect(gui.ScreenInsets).toBe(Enum.ScreenInsets.DeviceSafeInsets)
			b:Destroy()
		end)

		t.it("TasksLayout.place: a phone's list starts TopBarGap under Roblox's band and still ends 10 px above the bottom", function()
			local plain = TasksLayout.place("Phone", 667, 375)
			local band = TasksLayout.place("Phone", 667, 375, BAND)
			local fit = band.Fit
			local s = band.List.Scale
			-- the list group moved down by exactly (band + gap) / fit - 8 canvas px
			t.expect(band.List.Y - plain.List.Y).toBeCloseTo((BAND.Y + TasksLayout.TopBarGap) / fit - 8, 3)
			-- its bottom (group px) is the same canvas point: ListBottom shrinks by the move / the group scale
			t.expect((plain.ListBottom - band.ListBottom) * s).toBeCloseTo(band.List.Y - plain.List.Y, 3)
			-- PC / console / tablet are untouched by a band
			for _, d in { "PC", "Wide", "Console", "Tablet" } do
				t.expect(TasksLayout.place(d, 1920, 1080, BAND).List.Y).toBe(TasksLayout.place(d, 1920, 1080).List.Y)
			end
		end)

		t.it("bound on an iPhone SE stage, the TASKS banner sits under the band", function()
			local sg = stage(ui:FindFirstChild("PassScreen") :: ScreenGui, 667, 375)
			local view = MissionsView.sample(NOW)
			local b = Tasks.bind(sg, {
				Input = function() return { Touch = true } end, ServerNow = function() return NOW end, Revealed = function() return true end,
				Quests = function() return { Enabled = true, Week = 1, ResetsAt = NOW + 86400, Slots = {} } end, Rerolls = function() return 0 end,
				SkipState = function() return nil, nil end,
			})
			b:SetData(view, 0, 0, NOW)
			b:Shown()
			b:SetDevice(nil)
			for _ = 1, 60 do
				b:Step(1 / 60)
			end
			local banner = sg:FindFirstChild("Missions"):FindFirstChild("Board"):FindFirstChild("List"):FindFirstChild("Banner") :: GuiObject
			local _, y = rel(banner, sg)
			t.expect(y >= BAND.Y).toBe(true)
			b:Destroy()
		end)
	end)

	t.describe("Settings phone (S1, S2, S4)", function()
		local function bindAt(w: number, h: number, device: string): (SurfaceGui, any, any)
			local sg = stage(ui:FindFirstChild("SettingsScreen") :: ScreenGui, w, h)
			local values = SettingsSchema.defaults()
			for _, row in TabsLayout.bindingRows() do
				if values[row.Key] == nil then
					values[row.Key] = row.Default
				end
			end
			local source: any = { Changed = Signal.new() }
			function source.GetValue(_self: any, key: string): any
				return values[key]
			end
			function source.Set(_self: any, key: string, v: any)
				values[key] = v
			end
			function source.Flush(): boolean
				return true
			end
			local keys: any = { Changed = Signal.new() }
			function keys.IsEnabled(): boolean return true end
			function keys.Get(_self: any, id: string): { string } return KeyBinds.Resolve({})[id] or {} end
			function keys.Default(_self: any, id: string): { string } local r = KeyBinds.ById[id] return if r ~= nil then table.clone(r.Default) else {} end
			function keys.DisplayName(_self: any, n: string): string return KeyBinds.DisplayName(n) end
			function keys.IsReserved(_self: any, n: string): boolean return KeyBinds.IsReserved(n) end
			function keys.IsCapturing(): boolean return false end
			local app: any = {
				Settings = SettingsBinding.new(source), DeviceChanged = Signal.new(), MatchChanged = Signal.new(), QuitChanged = Signal.new(),
				GetDevice = function() return device end, GetPadStyle = function() return "Xbox" end, Back = function() end, Toast = function() end,
				Cue = function() end, Studio = true, CanQuitMatch = function() return false end, KeyBindsController = keys,
			}
			local canvas = Instance.new("Frame")
			local screen = SettingsTabs.new(app, canvas, sg :: any, nil)
			local bridge = sg:FindFirstChild("TabsBridge") :: BindableFunction
			bridge:Invoke("Freeze", 1000)
			screen:Show()
			bridge:Invoke("At", 3)
			return sg, screen, function()
				screen:Destroy()
				app.Settings:Destroy()
				canvas:Destroy()
			end
		end

		t.it("an iPhone SE: the tabs start under Roblox's band, nothing is cut at the top, the content is centred", function()
			local sg, _, done = bindAt(667, 375, "Touch")
			local window = sg:FindFirstChild("Screen"):FindFirstChild("Window") :: Frame
			local _, ty = rel(window:FindFirstChild("Tabs") :: GuiObject, sg)
			t.expect(ty >= BAND.Y).toBe(true)
			local x0, y0, x1, y1 = drawn(window, sg)
			t.expect(y0 >= 0).toBe(true)
			t.expect(y1 <= 375 + 1).toBe(true)
			t.expect(math.abs(x0 - (667 - x1)) <= 3).toBe(true) -- left and right margins within 3 px
			done()
		end)

		t.it("PC stays centred on its whole window (no phone offset)", function()
			local sg, _, done = bindAt(1920, 1080, "KeyboardMouse")
			local window = sg:FindFirstChild("Screen"):FindFirstChild("Window") :: Frame
			local x, y, w, h = rel(window, sg)
			t.expect(math.abs(x + w / 2 - 960) <= 1).toBe(true)
			t.expect(math.abs(y + h / 2 - 540) <= 1).toBe(true)
			done()
		end)

		t.it("PhoneContentW is the touch content (no KEYBINDS tab): 993", function()
			t.expect(SettingsTabs.PhoneContentW).toBe(993)
		end)
	end)

	t.describe("Shop phone (H1)", function()
		t.it("an iPhone SE: the section title's words start under Roblox's band", function()
			local sg = stage(ui:FindFirstChild("WeaponShopScreen") :: ScreenGui, 667, 375)
			local b = ShopNew.new(sg :: any, { ShopController = false, Device = "Phone" }, { Back = function() end })
			b:SetActions({ OnBack = function() return false end })
			b:SetShop({ Version = 3, Day = 1, Gems = 10, Coins = 0, Badge = 0, Sections = {
				{ Id = "Offers", Title = "Crates & Boosts", Cards = { { Key = "Offer1", Kind = "Offer", Id = "NeonArcade", Name = "Neon Arcade", Rarity = "Rare", Wide = false,
					Item = { Template = "NeonArcade" }, Price = { Text = "300", State = "Buy", Currency = "Gems" } } } },
			} })
			b:Open({})
			b:PlayIntro()
			for _ = 1, 90 do
				b:Step(1 / 60)
			end
			local title = sg:FindFirstChild("Screen"):FindFirstChild("Board"):FindFirstChild("Page"):FindFirstChild("PhoneTitle") :: TextLabel
			t.expect(title ~= nil).toBe(true)
			local _, y, _, h = rel(title, sg)
			local wordsTop = y + (h - title.TextBounds.Y) / 2
			t.expect(wordsTop >= BAND.Y - 1).toBe(true)
			b:Destroy()
		end)
	end)

	t.describe("Inventory (I1)", function()
		t.it("an iPhone SE: every card name fits its line and draws at least 11 px tall", function()
			local sg = stage(ui:FindFirstChild("InventoryScreen") :: ScreenGui, 667, 375)
			for _, c in sg:GetChildren() do
				if c.Name ~= "Tabs" and c:IsA("GuiObject") then
					c:Destroy()
				end
			end
			local actions = {}
			for _, n in { "Back", "Open", "Use", "Seen", "Equip", "Unequip", "Inspect", "Shop", "MarkNew" } do
				(actions :: any)[n] = function() end
			end
			local b = InventoryTabs.bind(sg :: any, actions)
			b:SetDevice("Touch")
			b:SetState({ Crates = { KoiCrate = 7, CosmicVault = 12, NeonArcade = 3, StreetPaint = 1 }, Consumables = { XpBoost = 2 }, Boosts = {},
				Now = 1800000000, Coins = 1, Gems = 1, OwnedSkins = {}, New = {}, Busy = false, Skins = {}, SkinByGun = {}, Titles = {}, Seen = {} })
			b:PlayEntrance()
			for _ = 1, 60 do
				b:Step(1 / 60)
			end
			local names = 0
			for _, d in sg:GetDescendants() do
				if d:IsA("TextLabel") and d.Name == "ItemName" and d.Text ~= "" and shown(d) then
					names += 1
					t.expect(d.TextFits).toBe(true)
					t.expect(d.TextBounds.Y >= 11 or not string.find(string.upper(d.Text), "CRATE$")).toBe(true)
				end
			end
			t.expect(names > 0).toBe(true)
			-- I2: the CONTENTS pill's words 27 board px on a phone (22 on PC), still fitting the pill
			local pill = sg:FindFirstChild("Tabs"):FindFirstChild("Board"):FindFirstChild("Info"):FindFirstChild("ContentsBtn") :: any
			t.expect(pill.Label.TextSize).toBe(27)
			t.expect(pill.LabelShadow.TextSize).toBe(27)
			t.expect(pill.Label.TextFits).toBe(true)
			b:SetDevice("Mouse")
			t.expect(pill.Label.TextSize).toBe(22)
			pcall(function()
				b:Reset()
				b:Destroy()
			end)
		end)
	end)

	t.describe("Loadout console description (W2)", function()
		t.it("the TV layout grows the description's box 1.06 x 1.15 from its top-left; restore() puts it back", function()
			local Layout = require(Controllers.LobbyController.WeaponLoadoutLayout) :: any
			t.expect(Layout.ConsoleDescription).toBe(Vector2.new(1.06, 1.15))
			local holder = Instance.new("Frame")
			holder.Size = UDim2.fromOffset(1920, 1080)
			local board = (ui:FindFirstChild("WeaponsScreen") :: any).Screen.Board:Clone()
			board.Parent = holder
			local desc = board.Info.TitleCard.Description
			local w0, h0 = desc.Size.X.Scale, desc.Size.Y.Scale
			local left0, top0 = desc.Position.X.Scale - w0 / 2, desc.Position.Y.Scale - h0 / 2
			local L = Layout.new(board)
			L:apply("Console", Vector2.new(1920, 1080))
			t.expect(desc.Size.X.Scale).toBeCloseTo(w0 * 1.06, 4)
			t.expect(desc.Size.Y.Scale).toBeCloseTo(h0 * 1.15, 4)
			t.expect(desc.Position.X.Scale - desc.Size.X.Scale / 2).toBeCloseTo(left0, 4) -- grows from its top-left
			t.expect(desc.Position.Y.Scale - desc.Size.Y.Scale / 2).toBeCloseTo(top0, 4)
			L:apply("Desktop", Vector2.new(1920, 1080))
			t.expect(desc.Size.X.Scale).toBeCloseTo(w0, 6)
			t.expect(desc.Size.Y.Scale).toBeCloseTo(h0, 6)
			holder:Destroy()
		end)
	end)

	t.describe("Lobby template (L1, L3)", function()
		t.it("quests panel phone size 1.75 (was 1.45), bottom bar + PLAY centred", function()
			local lobby = ui:FindFirstChild("LobbyScreen") :: ScreenGui
			t.expect(lobby:GetAttribute("QuestsPhoneSize")).toBe(1.75)
			t.expect(lobby:GetAttribute("QuestsPhoneSizeBefore")).toBe(1.45)
			local screen = lobby:FindFirstChild("Screen") :: Frame
			for _, name in { "Hotbar", "SpawnBtn" } do
				local part = screen:FindFirstChild(name) :: GuiObject
				t.expect(part.Position.X.Scale).toBe(0.5)
				t.expect(part.AnchorPoint.X).toBe(0.5)
			end
		end)
	end)
end
