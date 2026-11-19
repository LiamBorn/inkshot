--!strict
-- Lobby/LobbyLayout (Chat 38, user report 2026-10-04: "the left side buttons look cut off at the left
-- edge"): every element of the four lobby screens (the designer's art and the lobby's runtime additions) at
-- fake screens — 16:9, 21:9, 4:3, a 19.5:9 phone with its notch / home-bar insets and narrow windows — stays
-- fully inside the screen's safe frame (the screens use ScreenInsets = DeviceSafeInsets), clear of Roblox's
-- top bar (GuiService:GetGuiInset(); the top-anchored elements move down with Common.clearTopbar), and the
-- lobby's own additions never cover its buttons. Detached, script-free clones; the place is only read.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")
local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local Controllers = StarterPlayer.StarterPlayerScripts.Client.Controllers
local Lobby = Controllers.LobbyController
local ScreenCloner = require(Controllers.UiScreens.ScreenCloner)
local UiFx = require(StarterPlayer.StarterPlayerScripts.Client.UI.UiFx)
local Common = require(Lobby.Common)
local Layout = require(Lobby.Layout)
local LobbyScreen = require(Lobby.Screens.LobbyScreen)

type Insets = Layout.Insets

local TOPBAR = 58 -- Roblox's top bar (GuiService:GetGuiInset().Y), the tallest it gets
local BLEED = 2.5 -- px of art overhang tolerated at the screen edge
local NONE: Insets = { Left = 0, Top = 0, Right = 0, Bottom = 0 }

local SCREENS: { { Name: string, Size: Vector2, Insets: Insets } } = {
	{ Name = "16:9 1080p", Size = Vector2.new(1920, 1080), Insets = NONE },
	{ Name = "16:9 720p", Size = Vector2.new(1280, 720), Insets = NONE },
	{ Name = "21:9", Size = Vector2.new(2560, 1080), Insets = NONE },
	{ Name = "4:3", Size = Vector2.new(1024, 768), Insets = NONE },
	-- an iPhone in landscape: 844 x 390 points, the notch on the left / right, the home bar at the bottom
	{ Name = "19.5:9 phone", Size = Vector2.new(844, 390), Insets = { Left = 47, Top = 0, Right = 47, Bottom = 21 } },
	{ Name = "narrow window", Size = Vector2.new(900, 1000), Insets = NONE },
	{ Name = "small window", Size = Vector2.new(800, 600), Insets = NONE },
}

-- Elements that move down under the top bar at runtime (Common.fitScreenTopbar in the binders).
-- (Lobby HUD, 2026-10-12) the LobyHUD lobby's Players list is one too (its binder fits it with the gear)
local TOP_ELEMENTS: { [string]: boolean } = { LobbySettingsBtn = true, CloseBtn = true, Tabs = true, Header = true, Players = true }
-- Not lobby content: the backdrop is larger than the screen by design; drips are hidden at rest (UiFx).
-- (2026-11-02, LobbyHUDNewPolished) a part marked LayoutDecor (the lit splat's soft glow) runs past the edge by design.
local function skipped(object: GuiObject): boolean
	return Layout.ignored(object) or object:GetAttribute("LayoutDecor") == true
end
-- (2026-11-02, LobbyHUDNewPolished) the user's Figma puts the status line and the top bar level with Roblox's top bar,
-- at the right (Roblox's own buttons sit at the left): these groups may use the top strip on the right half.
local STRIP_GROUPS: { [string]: boolean } = { Status = true, TopBar = true, Players = true }

local function topElements(root: Instance): { GuiObject }
	local list: { GuiObject } = {}
	for _, child in root:GetChildren() do
		if child:IsA("GuiObject") and TOP_ELEMENTS[child.Name] then
			table.insert(list, child)
		end
	end
	return list
end

-- A stand-in for the ScreenGui at a screen: Common.fitTopbar reads only its size / position. Like the
-- engine, AbsolutePosition is measured from below the top bar (a screen that ignores the GUI inset starts
-- at -inset): `position` is in screen pixels from the very top, `inset` the top bar height.
local function fakeGui(position: Vector2, size: Vector2, inset: number): any
	return {
		AbsoluteSize = size,
		AbsolutePosition = position - Vector2.new(0, inset),
		GetPropertyChangedSignal = function()
			return {
				Connect = function()
					return { Disconnect = function() end }
				end,
			}
		end,
	}
end

local function template(name: string): ScreenGui?
	local folder = ScreenCloner.FindTemplates(ReplicatedStorage, StarterGui)
	local found = if folder ~= nil then folder:FindFirstChild(name) else nil
	return if found ~= nil and found:IsA("ScreenGui") then found else nil
end

local function clone(name: string): ScreenGui?
	local source = template(name)
	return if source ~= nil then ScreenCloner.CloneScreen(source, nil, 40) else nil
end

type Problem = string

-- Every visible element of `gui` on a screen: inside the safe frame, below the top bar (after the runtime
-- clearance, Common.fitTopbar, applied for that screen). Returns the problems found.
local function audit(gui: ScreenGui, screen: { Name: string, Size: Vector2, Insets: Insets }): { Problem }
	local problems: { Problem } = {}
	local root = gui:FindFirstChild("Screen") :: GuiObject
	local framePos, frameSize = Layout.safeFrame(screen.Size, screen.Insets)
	Common.fitTopbar(fakeGui(framePos, frameSize, TOPBAR), root, topElements(root), function(): number
		return TOPBAR
	end)()
	local rootPos, rootSize = Layout.rect(root, framePos, frameSize)
	local stripOk: { [string]: boolean } = if gui:GetAttribute("Version") == "LobbyHUDNewPolished" then STRIP_GROUPS else {}
	local function check(object: GuiObject, pos: Vector2, size: Vector2, path: string, group: string)
		-- BLEED: a decorative trim may overhang its panel by up to 2 px (the shop's NetWorthPanel trim does at
		-- the left edge): invisible; anything more is a cut-off element
		if pos.X < framePos.X - BLEED or pos.Y < framePos.Y - BLEED
			or pos.X + size.X > framePos.X + frameSize.X + BLEED or pos.Y + size.Y > framePos.Y + frameSize.Y + BLEED then
			table.insert(problems, string.format("%s %s leaves the screen at %s (%d,%d %dx%d)", gui.Name, path, screen.Name, pos.X, pos.Y, size.X, size.Y))
		end
		if pos.Y < TOPBAR + 0.5 and not (stripOk[group] and pos.X >= framePos.X + frameSize.X * 0.5) then
			table.insert(problems, string.format("%s %s is under the top bar at %s (top %d)", gui.Name, path, screen.Name, pos.Y))
		end
	end
	for _, child in root:GetChildren() do
		if not child:IsA("GuiObject") or not child.Visible or skipped(child) then
			continue
		end
		local pos, size = Layout.rect(child, rootPos, rootSize)
		check(child, pos, size, child.Name, child.Name)
		Layout.walk(child, pos, size, function(object: GuiObject, objectPos: Vector2, objectSize: Vector2): boolean?
			if skipped(object) then
				return false
			end
			check(object, objectPos, objectSize, child.Name .. "/" .. object.Name, child.Name)
			return true
		end)
	end
	return problems
end

return function(t: TestKit.Context)
	if template("LobbyScreen") == nil then
		t.skip("lobby layout (the designer's screens are not in this place)", function() end)
		return
	end

	t.describe("lobby layout", function()
		t.it("the lobby screen (side buttons, SPAWN, settings, notice) fits every screen, clear of the top bar", function()
			local gui = clone("LobbyScreen") :: ScreenGui
			-- (Group 364) the lobby template carries its own settings button (the shop has a BACK button now)
			local binder = LobbyScreen.new(gui, {
				Open = function() end,
				Deploy = function() end,
				Settings = function() end,
				Soon = function() end,
			}, nil)
			local problems: { Problem } = {}
			for _, screen in SCREENS do
				for _, problem in audit(gui, screen) do
					table.insert(problems, problem)
				end
			end
			t.expect(problems).toEqual({})
			-- the side buttons (the LobyHUD lobby: the coin rows) start right of the safe frame's left edge (the notch on a phone)
			for _, screen in SCREENS do
				local framePos, frameSize = Layout.safeFrame(screen.Size, screen.Insets)
				local rootPos, rootSize = Layout.rect(gui:FindFirstChild("Screen") :: GuiObject, framePos, frameSize)
				local side = (Common.find(gui, "Screen.SideButtons") or Common.find(gui, "Screen.Currency")) :: GuiObject
				local sidePos = Layout.rect(side, rootPos, rootSize)
				t.expect(sidePos.X >= framePos.X + 4).toBe(true)
			end
			binder:Destroy()
			gui:Destroy()
		end)

		-- (2026-10-13, reference/weapons_redesign) the Weapons screen replaced the loadout screen and its editor
		t.it("the weapons and shop screens fit every screen, clear of the top bar", function()
			local problems: { Problem } = {}
			for _, name in { "WeaponsScreen", "WeaponShopScreen" } do
				local gui = clone(name)
				if gui == nil then
					table.insert(problems, "no template " .. name)
					continue
				end
				-- (2026-11-05, Shop build) the Final shop (Version "ShopFinal") lays itself out per device with its own
				-- ShopFinal.ShopLayout; Tests.Shop.ShopLayout.spec audits it (44 device layouts: the safe frame + the top bar)
				if gui:GetAttribute("Version") == "ShopFinal" then
					gui:Destroy()
					continue
				end
				for _, screen in SCREENS do
					for _, problem in audit(gui, screen) do
						table.insert(problems, problem)
					end
				end
				gui:Destroy()
			end
			t.expect(problems).toEqual({})
		end)

		t.it("(Weapons / Group 364) the weapons screen's and the shop's whole content moves below the top bar; the bottom edge stays", function()
			-- their titles / tabs and coin rows sit under the bar in Figma, the cards / lists right below them: the
			-- content moves (a centre-anchored Screen root: the position moves by the part of the shrink above the anchor)
			for _, name in { "WeaponsScreen", "WeaponShopScreen" } do
				local gui = clone(name) :: ScreenGui
				-- (2026-11-05, Shop build) the Final shop clears the top bar with its own ShopFinal.ShopLayout (ClearTopbar)
				if gui:GetAttribute("Version") == "ShopFinal" then
					gui:Destroy()
					continue
				end
				local root = gui:FindFirstChild("Screen") :: GuiObject
				local authoredPos, authoredSize = root.Position, root.Size
				for _, size in { Vector2.new(1920, 1080), Vector2.new(750, 369) } do
					root.Position, root.Size = authoredPos, authoredSize
					local beforePos, beforeSize = Layout.rect(root, Vector2.zero, size)
					local stop = Common.fitTopbar(fakeGui(Vector2.zero, size, TOPBAR), root, {}, function(): number
						return TOPBAR
					end)
					local pos, extent = Layout.rect(root, Vector2.zero, size)
					t.expect(pos.Y >= TOPBAR + Layout.TopbarMargin - 0.5).toBe(true)
					t.expect(math.abs(pos.Y + extent.Y - (beforePos.Y + beforeSize.Y)) <= 0.5).toBe(true)
					stop()
				end
				gui:Destroy()
			end
		end)

		-- (Group 357) the live loadout screen has no close button: this check uses the Group 326 screen parked in
		-- StarterGui.UI.Drafts (its close button reaches under the bar; its tall loadouts panel does on a phone)
		local folder = ScreenCloner.FindTemplates(ReplicatedStorage, StarterGui)
		local drafts = if folder ~= nil then folder:FindFirstChild("Drafts") else nil
		local previous = if drafts ~= nil then drafts:FindFirstChild("LoadoutScreen_Group326") else nil
		if previous ~= nil and previous:IsA("ScreenGui") then t.it("fitTopbar moves just the top elements down on a PC screen, the whole content on a phone", function()
			local gui = ScreenCloner.CloneScreen(previous, nil, 40)
			local root = gui:FindFirstChild("Screen") :: GuiObject
			local button = Common.find(gui, "Screen.CloseBtn") :: GuiObject
			local authoredButton, authoredRoot = button.Position, root.Position
			local inset = TOPBAR
			local function fit(size: Vector2)
				Common.fitTopbar(fakeGui(Vector2.zero, size, inset), root, { button }, function(): number
					return inset
				end)()
			end
			-- 1080p: the close button's art reached under the bar: it moves down just enough
			fit(Vector2.new(1920, 1080))
			t.expect(root.Position).toBe(authoredRoot)
			local rootPos, rootSize = Layout.rect(root, Vector2.zero, Vector2.new(1920, 1080))
			local pos, size = Layout.rect(button, rootPos, rootSize)
			local top = Layout.topOf(button, pos, size)
			t.expect(top >= TOPBAR + Layout.TopbarMargin - 0.5).toBe(true)
			t.expect(top < TOPBAR + Layout.TopbarMargin + 1.5).toBe(true) -- just below, not further
			-- a phone: the tall loadouts panel reaches up there too: the content starts below the bar
			fit(Vector2.new(750, 369))
			t.expect(root.Position.Y.Offset).toBe(TOPBAR + Layout.TopbarMargin)
			t.expect(root.Size.Y.Offset).toBe(-(TOPBAR + Layout.TopbarMargin))
			t.expect(button.Position).toBe(authoredButton)
			-- no top bar: everything as authored again
			inset = 0
			fit(Vector2.new(1920, 1080))
			t.expect(button.Position).toBe(authoredButton)
			t.expect(root.Position).toBe(authoredRoot)
			t.expect(Layout.topbarOffset(80, 58)).toBe(0)
			t.expect(Layout.topbarOffset(40, 58)).toBe(24)
			gui:Destroy()
		end) end

		t.it("the side buttons always come home in the idle lobby (an exit cut short never leaves them out)", function()
			local gui = clone("LobbyScreen") :: ScreenGui
			local binder = LobbyScreen.new(gui, {
				Open = function() end,
				Deploy = function() end,
				Settings = function() end,
				Soon = function() end,
			}, nil)
			UiFx.Configure({ ReducedMotion = true }) -- no tweens: positions are set at once
			if Common.find(gui, "Screen.Hotbar") ~= nil then
				-- (Lobby HUD, 2026-10-12) the LobyHUD lobby: after an exit that was taken back, the opening plays again
				local hud = binder :: any
				hud:PlayExit()
				hud:EnsureRest()
				t.expect(hud:Inspect().Cue).toBe("Open")
				UiFx.ResetConfiguration()
				binder:Destroy()
				gui:Destroy()
				return
			end
			local button = Common.find(gui, "Screen.SideButtons.LoadoutBtn") :: GuiObject
			local home = button.Position
			button.Position = home + UDim2.fromScale(-1.2, 0) -- left mid-way out by an exit
			binder:EnsureRest()
			t.expect(button.Position).toBe(home)
			UiFx.ResetConfiguration()
			binder:Destroy()
			gui:Destroy()
		end)
	end)
end
