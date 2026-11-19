--!strict
-- Lobby/LobbyScreens (Chat 33): the four screen binders on detached, script-free clones of the
-- designer's screens (StarterGui.UI in Edit, ReplicatedStorage.UITemplates in a playtest; never edited)
-- with mock data: what each binder hides / adds / writes and which action each button sends; plus the
-- runtime layout (previews, settings button) against the authored panels at fake viewports
-- (16:9, 21:9, 4:3, phone landscape and portrait).
-- (2026-10-13, Weapons screen) The WEAPONS screen replaced the loadout cards (Group 357) and the loadout editor
-- (Group 362). Both are parked in StarterGui.UI.Drafts (LoadoutScreen_Group357 / LoadoutEditScreen_Group362) and their
-- binders stay, so their describes are rollback checks on the parked copies (skipped when a copy is gone). The WEAPONS
-- screen's binder has its own spec, Lobby/WeaponsScreen.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")
local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local ItemCatalog = require(ReplicatedStorage.Shared.Config.ItemCatalog)
local SubWeaponConfig = require(ReplicatedStorage.Shared.Config.SubWeaponConfig)
local WeaponConfig = require(ReplicatedStorage.Shared.Config.WeaponConfig)

local Controllers = StarterPlayer.StarterPlayerScripts.Client.Controllers
local Lobby = Controllers.LobbyController
local ScreenCloner = require(Controllers.UiScreens.ScreenCloner)
local UiFx = require(StarterPlayer.StarterPlayerScripts.Client.UI.UiFx)
local Common = require(Lobby.Common)
local LoadoutRules = require(Lobby.LoadoutRules)
local ProfileAdapter = require(Lobby.ProfileAdapter)
local ShopModel = require(Lobby.ShopModel)
local WeaponModels = require(Lobby.WeaponModels)
local LobbyScreen = require(Lobby.Screens.LobbyScreen)
local LoadoutScreen = require(Lobby.Screens.LoadoutScreen)
local LoadoutEditScreen = require(Lobby.Screens.LoadoutEditScreen)
local WeaponShopScreen = require(Lobby.Screens.WeaponShopScreen)

local WEAPONS: { [string]: any } = WeaponConfig.Weapons :: any
local CATALOG: { [string]: any } = ItemCatalog.Items :: any

local function templates(): Instance?
	return (ScreenCloner.FindTemplates(ReplicatedStorage, StarterGui))
end

local function clone(name: string): ScreenGui?
	local folder = templates()
	local template = if folder ~= nil then folder:FindFirstChild(name) else nil
	if template == nil or not template:IsA("ScreenGui") then
		return nil
	end
	return ScreenCloner.CloneScreen(template, nil, 40)
end

-- (Lobby HUD, 2026-10-12) Group 367's binder tests: the live lobby while it is Group 367, else its parked copy
-- Drafts.LobbyScreen_Group367 (the rollback path). The LobyHUD lobby (Screen.Hotbar) has Lobby/LobbyHud.spec.
local function cloneLobby367(): ScreenGui?
	local folder = templates()
	local live = if folder ~= nil then folder:FindFirstChild("LobbyScreen") else nil
	local screen = if live ~= nil then live:FindFirstChild("Screen") else nil
	if screen ~= nil and screen:FindFirstChild("BottomPlates") ~= nil then
		return clone("LobbyScreen")
	end
	local drafts = if folder ~= nil then folder:FindFirstChild("Drafts") else nil
	local parked = if drafts ~= nil then drafts:FindFirstChild("LobbyScreen_Group367") else nil
	return if parked ~= nil and parked:IsA("ScreenGui") then ScreenCloner.CloneScreen(parked, nil, 40) else nil
end

-- (2026-10-13, Weapons screen) A screen parked in StarterGui.UI.Drafts (a rollback copy), or nil.
local function drafted(name: string): ScreenGui?
	local folder = templates()
	local drafts = if folder ~= nil then folder:FindFirstChild("Drafts") else nil
	local parked = if drafts ~= nil then drafts:FindFirstChild(name) else nil
	return if parked ~= nil and parked:IsA("ScreenGui") then parked else nil
end

-- (2026-11-04, Shop build; reference/shop/build/lead/CHANGES.md) Group 364's shop binder tests: the live shop while it is
-- Group 364, else its parked copy Drafts.WeaponShopScreen_Group364 (the rollback path). The Final Shop has Shop/*.spec.
local function cloneShop364(): ScreenGui?
	local folder = templates()
	local live = if folder ~= nil then folder:FindFirstChild("WeaponShopScreen") else nil
	-- (Shop v2, 2026-11-12) the page design (Version "ShopPage") isn't Group 364 either
	if live ~= nil and live:IsA("ScreenGui") and live:GetAttribute("Version") ~= "ShopFinal" and live:GetAttribute("Version") ~= "ShopPage" then
		return clone("WeaponShopScreen")
	end
	local parked = drafted("WeaponShopScreen_Group364")
	return if parked ~= nil then ScreenCloner.CloneScreen(parked, nil, 40) else nil
end

local function mockData(): ProfileAdapter.LobbyData
	return ProfileAdapter.fromView({
		Level = 3,
		Currency = 2000,
		Loadouts = {
			{ Primary = "InkAK", Secondary = "InkPistol", Utility = "InkGrenade", Special = "TidalSlam", Skins = { Primary = "Gold" } },
			{ Primary = "InkSniper", Secondary = "InkPistol", Utility = "InkRPG", Special = "InkTempest" },
		} :: { any },
		SelectedLoadout = 2,
		Inventory = {
			Items = {
				{ ItemId = "InkAK", SkinId = "Ivory", Serial = 11 },
				{ ItemId = "InkAK", SkinId = "Gold", Serial = 4 }, -- a made-up future skin (only the default exists)
				{ ItemId = "InkPistol", SkinId = "Ivory", Serial = 12 },
				{ ItemId = "InkGrenade", SkinId = "Ivory", Serial = 13 },
				{ ItemId = "InkSniper", SkinId = "Ivory", Serial = 2 },
				{ ItemId = "InkRPG", SkinId = "Ivory", Serial = 3 },
			},
		},
		NetWorth = 3500,
		Exists = { InkAK = 1200, ["InkAK/Gold"] = 90 },
	}, { Weapons = WEAPONS, Catalog = CATALOG })
end

local PRICING: ShopModel.Pricing = {
	ItemPrice = function(itemId: string): number?
		return ({ InkBurstRifle = 900, InkShotgun = 700, InkSniper = 1500, InkRPG = 2000 } :: { [string]: number })[itemId] or 0
	end,
	SkinPrice = function(_itemId: string, skinId: string): number?
		return if skinId == "Gold" then 500 else nil
	end,
	Premium = function(_itemId: string): { { SkinId: string, Price: number? } }
		return { { SkinId = "Gold", Price = 500 } } -- a made-up future premium skin
	end,
	UnlockLevel = function(itemId: string): number?
		local item = CATALOG[itemId]
		return if item ~= nil then item.UnlockLevel else nil
	end,
}

-- Absolute rect of a GuiObject inside a parent rect (scale + offset, AnchorPoint, and a
-- UIAspectRatioConstraint with the default FitWithinMaxSize), like the engine lays it out.
local function rect(object: GuiObject, parentPos: Vector2, parentSize: Vector2): (Vector2, Vector2)
	local size = Vector2.new(
		object.Size.X.Scale * parentSize.X + object.Size.X.Offset,
		object.Size.Y.Scale * parentSize.Y + object.Size.Y.Offset
	)
	local aspect = object:FindFirstChildOfClass("UIAspectRatioConstraint")
	if aspect ~= nil and aspect.AspectType == Enum.AspectType.FitWithinMaxSize and size.Y > 0 then
		local ratio = aspect.AspectRatio
		if size.X / size.Y > ratio then
			size = Vector2.new(size.Y * ratio, size.Y)
		else
			size = Vector2.new(size.X, size.X / ratio)
		end
	end
	local origin = parentPos
		+ Vector2.new(
			object.Position.X.Scale * parentSize.X + object.Position.X.Offset,
			object.Position.Y.Scale * parentSize.Y + object.Position.Y.Offset
		)
		- object.AnchorPoint * size
	return origin, size
end

local function overlaps(aPos: Vector2, aSize: Vector2, bPos: Vector2, bSize: Vector2): boolean
	return aPos.X < bPos.X + bSize.X - 0.5
		and bPos.X < aPos.X + aSize.X - 0.5
		and aPos.Y < bPos.Y + bSize.Y - 0.5
		and bPos.Y < aPos.Y + aSize.Y - 0.5
end

local VIEWPORTS: { { Name: string, Size: Vector2 } } = {
	{ Name = "16:9", Size = Vector2.new(1920, 1080) },
	{ Name = "21:9", Size = Vector2.new(2560, 1080) },
	{ Name = "4:3", Size = Vector2.new(1440, 1080) },
	{ Name = "phone landscape", Size = Vector2.new(844, 390) },
	{ Name = "phone portrait", Size = Vector2.new(390, 844) },
}

-- Checks that `runtime` (a frame the lobby adds) stays on screen and off the named authored panels.
local function checkLayout(t: TestKit.Context, gui: ScreenGui, runtime: GuiObject, panels: { string })
	local screen = gui:FindFirstChild("Screen") :: GuiObject
	for _, viewport in VIEWPORTS do
		local rootPos, rootSize = rect(screen, Vector2.zero, viewport.Size)
		local pos, size = rect(runtime, rootPos, rootSize)
		if pos.X < -0.5 or pos.Y < -0.5 or pos.X + size.X > viewport.Size.X + 0.5 or pos.Y + size.Y > viewport.Size.Y + 0.5 then
			t.fail(string.format("%s: %s leaves the screen at %s", gui.Name, runtime.Name, viewport.Name))
		end
		for _, name in panels do
			local panel = screen:FindFirstChild(name)
			if panel ~= nil and panel:IsA("GuiObject") and panel.Visible then
				local panelPos, panelSize = rect(panel, rootPos, rootSize)
				if overlaps(pos, size, panelPos, panelSize) then
					t.fail(string.format("%s: %s overlaps %s at %s", gui.Name, runtime.Name, name, viewport.Name))
				end
			end
		end
	end
end

return function(t: TestKit.Context)
	if templates() == nil then
		t.skip("lobby screens (the designer's screens are not in this place)", function() end)
		return
	end

	t.describe("LobbyScreen", function()
		t.it("(Group 367) shows GAMEMODES / PASS as soon, labels SPAWN, counts coins, follows the deploy state and routes every button", function()
			local gui = cloneLobby367() :: ScreenGui
			-- (Group 364) the shop has a BACK button as well now: the lobby template carries its own settings button
			local opened: { string } = {}
			local soonFor: { string } = {}
			local deploys, settings = 0, 0
			local binder = LobbyScreen.new(gui, {
				Open = function(screen: string)
					table.insert(opened, screen)
				end,
				Deploy = function()
					deploys += 1
				end,
				Settings = function()
					settings += 1
				end,
				Soon = function(_button: GuiObject, what: string)
					table.insert(soonFor, what)
				end,
			}, nil)
			local info = binder:Inspect()
			-- every plate shows; GAMEMODES and PASS have no screen yet: "Soon" on their pills (F is SPAWN's key)
			t.expect(info.HiddenPlates.OrangePlate).toBe(false)
			t.expect(info.HiddenPlates.PurplePlate).toBe(false)
			t.expect(info.Plates.OrangePlate.Title).toBe("GAMEMODES")
			t.expect(info.Plates.OrangePlate.Pill).toBe(LobbyScreen.SoonPill)
			t.expect(info.Plates.PurplePlate.Title).toBe("PASS")
			t.expect(info.Plates.PurplePlate.Pill).toBe(LobbyScreen.SoonPill)
			t.expect(info.SpawnTitle).toBe("SPAWN")
			t.expect(info.SideButtons).toBe(3)
			t.expect(info.AddButtons).toBe(2)
			t.expect(info.Settings).toBe(true)
			-- (Group 364) the designer's settings button (its own art), not a runtime copy
			t.expect((Common.find(gui, "Screen.LobbySettingsBtn") :: Instance):GetAttribute(Common.RuntimeAttribute)).toBeNil()
			binder:SetSpawn("Ready", true, "Press X")
			t.expect(binder:Inspect().Prompt).toBe("Press X")
			t.expect(binder:Inspect().SpawnDisabled).toBe(false)
			binder:SetSpawn("Spawning", false, "Press X")
			t.expect(binder:Inspect().Prompt).toBe("Spawning...")
			t.expect(binder:Inspect().SpawnDisabled).toBe(true)
			t.expect(UiFx.Activate(binder.Spawn :: GuiButton)).toBe(false) -- disabled: no deploy
			binder:SetSpawn("Ready", true, "Press F")
			t.expect(UiFx.Activate(binder.Spawn :: GuiButton)).toBe(true)
			t.expect(deploys).toBe(1)
			UiFx.Activate(Common.find(gui, "Screen.SideButtons.LoadoutBtn") :: Instance)
			UiFx.Activate(Common.find(gui, "Screen.SideButtons.ShopBtn") :: Instance)
			UiFx.Activate(Common.find(gui, "Screen.SideButtons.InventoryBtn") :: Instance)
			UiFx.Activate(Common.find(gui, "Screen.LobbySettingsBtn") :: Instance)
			UiFx.Activate(Common.find(gui, "Screen.BottomPlates.OrangePlate") :: Instance)
			UiFx.Activate(Common.find(gui, "Screen.BottomPlates.PurplePlate") :: Instance)
			UiFx.Activate(Common.find(gui, "Screen.Currency.Gems.AddBtn") :: Instance)
			UiFx.Activate(Common.find(gui, "Screen.Currency.Coins.AddBtn") :: Instance)
			t.expect(opened).toEqual({ "Loadouts", "Shop" })
			t.expect(soonFor).toEqual({ "Inventory", "Game modes", "Pass", "Gems", "Buying coins" })
			t.expect(settings).toBe(1)
			-- gamepad: starts on SPAWN; the plates form a row, the + buttons end the left column
			t.expect(binder:GetDefault()).toBe(binder.Spawn)
			local spawn = binder.Spawn :: GuiButton
			local orange = Common.find(gui, "Screen.BottomPlates.OrangePlate")
			t.expect((spawn :: any).NextSelectionLeft).toBe(orange)
			t.expect((spawn :: any).NextSelectionRight).toBe(Common.find(gui, "Screen.BottomPlates.PurplePlate"))
			t.expect((orange :: any).NextSelectionLeft).toBe(Common.find(gui, "Screen.Currency.Coins.AddBtn"))
			t.expect((Common.find(gui, "Screen.SideButtons.InventoryBtn") :: any).NextSelectionDown).toBe(Common.find(gui, "Screen.Currency.Gems.AddBtn"))
			-- the coin counters: the profile's coins; gems 0 (the game has none yet)
			binder:SetCurrency(1250, nil)
			t.expect(binder:Inspect().Currency).toEqual({ Coins = "1,250", Gems = "0" })
			binder:SetCurrency(2229879, nil)
			t.expect(binder:Inspect().Currency.Coins).toBe("2,229,879") -- the clone is not shown: no count-up
			-- white side-button drips (Group 315's; Group 367 has none) get the lobby ink gradient
			local drip = Common.find(gui, "Screen.SideButtons.LoadoutBtn.Drip1")
			if drip ~= nil then
				t.expect(drip:FindFirstChildOfClass("UIGradient") ~= nil).toBe(true)
			end
			checkLayout(t, gui, Common.find(gui, "Screen.LobbySettingsBtn") :: GuiObject, { "SideButtons", "BottomPlates", "Currency" })
			binder:Destroy()
			gui:Destroy()
		end)

		t.it("(Chat 43) turns GAMEMODES into VOTE while a map vote runs: it reopens the vote and takes the selection", function()
			local gui = cloneLobby367() :: ScreenGui
			local votes, soon = 0, 0
			local binder = LobbyScreen.new(gui, {
				Open = function(_screen: string) end,
				Deploy = function() end,
				Settings = function() end,
				Soon = function()
					soon += 1
				end,
				Vote = function()
					votes += 1
				end,
			}, nil)
			local plate = binder.Vote
			t.expect(plate).never.toBeNil()
			if plate == nil then
				gui:Destroy()
				return
			end
			t.expect(plate.Name).toBe("OrangePlate")
			t.expect(plate.Visible).toBe(true) -- GAMEMODES between votes: "soon"
			t.expect(binder:Inspect().Vote.Shown).toBe(false)
			t.expect(UiFx.Activate(plate)).toBe(true)
			t.expect(soon).toBe(1)
			t.expect(votes).toBe(0)
			binder:SetVote(true, "7s")
			t.expect(plate.Visible).toBe(true)
			local info = binder:Inspect()
			t.expect(info.Vote.Shown).toBe(true)
			t.expect(info.Vote.Text).toBe("7s")
			t.expect(info.HiddenPlates.OrangePlate).toBe(false)
			t.expect(info.Plates.OrangePlate.Title).toBe("VOTE")
			t.expect(info.Plates.OrangePlate.Pill).toBe("7s")
			binder:SetVote(true, "6s")
			t.expect(binder:Inspect().Vote.Text).toBe("6s")
			t.expect(binder:GetDefault()).toBe(plate) -- after closing the vote, gamepads land on VOTE
			t.expect((binder.Spawn :: any).NextSelectionLeft).toBe(plate)
			t.expect((plate :: any).NextSelectionRight).toBe(binder.Spawn)
			t.expect(UiFx.Activate(plate)).toBe(true)
			t.expect(votes).toBe(1)
			t.expect(soon).toBe(1)
			binder:SetVote(false, nil)
			t.expect(plate.Visible).toBe(true)
			info = binder:Inspect()
			t.expect(info.Vote.Shown).toBe(false)
			t.expect(info.Plates.OrangePlate.Title).toBe("GAMEMODES")
			t.expect(info.Plates.OrangePlate.Pill).toBe(LobbyScreen.SoonPill)
			t.expect(binder:GetDefault()).toBe(binder.Spawn)
			binder:Destroy()
			gui:Destroy()
		end)

		-- The previous lobby (Group 315), parked in StarterGui.UI.Drafts: the binder still handles it, so it can
		-- be swapped back (unlabelled Modes / Pass plates hide, SPAWN gets a runtime title, VOTE rises in).
		local folder = templates()
		local drafts = if folder ~= nil then folder:FindFirstChild("Drafts") else nil
		local previous = if drafts ~= nil then drafts:FindFirstChild("LobbyScreen_Group315") else nil
		if previous ~= nil and previous:IsA("ScreenGui") then
			t.it("(rollback) still binds the Group 315 lobby: plates without a title hide, VOTE rises in", function()
				local gui = ScreenCloner.CloneScreen(previous, nil, 40) :: ScreenGui
				local votes = 0
				local binder = LobbyScreen.new(gui, {
					Open = function(_screen: string) end,
					Deploy = function() end,
					Settings = function() end,
					Soon = function() end,
					Vote = function()
						votes += 1
					end,
				}, nil)
				local info = binder:Inspect()
				t.expect(info.HiddenPlates.OrangePlate).toBe(true)
				t.expect(info.HiddenPlates.PurplePlate).toBe(true)
				t.expect(info.SpawnTitle).toBe("SPAWN")
				t.expect(info.SideButtons).toBe(3)
				t.expect(info.AddButtons).toBe(0)
				local drip = Common.find(gui, "Screen.SideButtons.LoadoutBtn.Drip1")
				t.expect(drip ~= nil and drip:FindFirstChildOfClass("UIGradient") ~= nil).toBe(true)
				local plate = binder.Vote :: GuiButton
				t.expect(plate.Visible).toBe(false)
				t.expect((binder.Spawn :: any).NextSelectionLeft).never.toBeNil()
				binder:SetVote(true, "7s")
				t.expect(plate.Visible).toBe(true)
				local title = Common.find(plate, "Plate.VoteTitle") or Common.find(plate, "VoteTitle")
				t.expect(title ~= nil and title:IsA("TextLabel") and (title :: TextLabel).Text == "VOTE").toBe(true)
				t.expect(binder:Inspect().Vote.Text).toBe("7s")
				t.expect((binder.Spawn :: any).NextSelectionLeft).toBe(plate)
				t.expect(UiFx.Activate(plate)).toBe(true)
				t.expect(votes).toBe(1)
				binder:SetVote(false, nil)
				t.expect(plate.Visible).toBe(false)
				t.expect((binder.Spawn :: any).NextSelectionLeft).never.toBe(plate)
				binder:Destroy()
				gui:Destroy()
			end)
		end
	end)

	t.describe("LoadoutScreen", function()
		-- (2026-10-13) Group 357 is the rollback now: Drafts.LoadoutScreen_Group357
		local parked357 = drafted("LoadoutScreen_Group357")
		local itParked357 = if parked357 ~= nil then t.it else t.skip
		itParked357("(Group 357, rollback) shows the four loadouts with weapon renders and specials, marks the equipped one, equips and edits", function()
			local gui = ScreenCloner.CloneScreen(parked357 :: ScreenGui, nil, 40)
			local selected: { number } = {}
			local edited: { number } = {}
			local soonFor: { string } = {}
			local backs = 0
			local binder = LoadoutScreen.new(gui, {
				Select = function(index: number)
					table.insert(selected, index)
				end,
				Edit = function(index: number)
					table.insert(edited, index)
				end,
				Back = function()
					backs += 1
				end,
				Soon = function(_button: GuiObject, what: string)
					table.insert(soonFor, what)
				end,
			})
			local data = mockData()
			binder:Refresh(data, CATALOG)
			local info = binder:Inspect()
			t.expect(info.Design).toBe("Group357")
			t.expect(binder.HasPreview).toBe(true) -- the lobby's avatar steps out on this screen
			t.expect(info.Rows).toBe(4)
			t.expect(info.Selected).toBe(2)
			t.expect(info.Tags).toEqual({ false, true, false, false })
			t.expect(info.PrimaryIcons[1]).toBe("InkAK/Gold")
			t.expect(info.PrimaryIcons[2]).toBe("InkSniper/Default")
			t.expect(info.Specials[1]).toBe("TidalSlam")
			t.expect(info.Specials[2]).toBe("InkTempest")
			t.expect(info.Render).toBe("InkSniper/Default") -- the equipped loadout's primary, big
			t.expect(info.Currency).toEqual({ Coins = ShopModel.formatCoins(data.Coins), Gems = "0" })
			t.expect(info.Page).toBe("PAGE 1/1")
			-- the designer's placeholder art is hidden under the models
			t.expect((Common.find(gui, "Screen.Render") :: ImageLabel).ImageTransparency).toBe(1)
			t.expect((Common.find(gui, "Screen.Loadouts.Loadout1Btn.Primary.Render") :: ImageLabel).ImageTransparency).toBe(1)
			-- the selected look (card 2 / Edit2 as authored) follows the equipped loadout; the others look like card 1
			local template = parked357 :: Instance
			local function glow(root: Instance, path: string): number
				return (Common.find(root, "Screen.Loadouts." .. path .. ".Glow") :: any).Transparency
			end
			local function firstColour(root: Instance, path: string): Color3
				local gradient = (Common.find(root, "Screen.Loadouts." .. path) :: Instance):FindFirstChildOfClass("UIGradient") :: UIGradient
				return gradient.Color.Keypoints[1].Value
			end
			t.expect(glow(gui, "Loadout2Btn") < 1).toBe(true)
			t.expect(glow(gui, "Loadout1Btn")).toBe(1)
			t.expect(glow(gui, "Edit2Btn") < 1).toBe(true)
			t.expect(glow(gui, "Edit3Btn")).toBe(1)
			local moved = table.clone(data)
			moved.Selected = 3
			binder:Refresh(moved, CATALOG)
			t.expect(binder:Inspect().Tags).toEqual({ false, false, true, false })
			t.expect(glow(gui, "Loadout3Btn")).toBe(glow(template, "Loadout2Btn"))
			t.expect(glow(gui, "Loadout2Btn")).toBe(1)
			t.expect(firstColour(gui, "Loadout3Btn")).toBe(firstColour(template, "Loadout2Btn"))
			t.expect(firstColour(gui, "Loadout2Btn")).toBe(firstColour(template, "Loadout1Btn"))
			t.expect(firstColour(gui, "Edit3Btn")).toBe(firstColour(template, "Edit2Btn"))
			t.expect(binder:Inspect().Render).toBe("InkAK/Default") -- loadout 3 is the default loadout
			-- clicks: a card equips, EDIT edits, BACK goes back; + buttons and emotes are soon; one page: no paging
			UiFx.Activate(Common.find(gui, "Screen.Loadouts.Loadout3Btn") :: Instance)
			UiFx.Activate(Common.find(gui, "Screen.Loadouts.Edit1Btn") :: Instance)
			UiFx.Activate(Common.find(gui, "Screen.BackBtn") :: Instance)
			UiFx.Activate(Common.find(gui, "Screen.Currency.Gems.AddBtn") :: Instance)
			UiFx.Activate(Common.find(gui, "Screen.Currency.Coins.AddBtn") :: Instance)
			UiFx.Activate(Common.find(gui, "Screen.EmoteWheel.Emote1Btn") :: Instance)
			t.expect(UiFx.Activate(Common.find(gui, "Screen.Loadouts.PageNav.NextBtn") :: Instance)).toBe(false)
			t.expect(selected).toEqual({ 3 })
			t.expect(edited).toEqual({ 1 })
			t.expect(backs).toBe(1)
			t.expect(soonFor).toEqual({ "Gems", "Buying coins", "Emotes" })
			-- gamepad: rows [card, EDIT], starting on the equipped card
			t.expect(binder:GetDefault()).toBe(Common.find(gui, "Screen.Loadouts.Loadout3Btn"))
			t.expect((Common.find(gui, "Screen.Loadouts.Loadout1Btn") :: any).NextSelectionRight).toBe(Common.find(gui, "Screen.Loadouts.Edit1Btn"))
			binder:Notice("Emotes - coming soon", nil)
			t.expect(binder:Inspect().Notice).toBe("Emotes - coming soon")
			binder:Destroy()
			gui:Destroy()
		end)

		-- The previous loadout screen (Group 326), parked in StarterGui.UI.Drafts: the binder still handles it, so it
		-- can be swapped back.
		local folder = templates()
		local drafts = if folder ~= nil then folder:FindFirstChild("Drafts") else nil
		local previous = if drafts ~= nil then drafts:FindFirstChild("LoadoutScreen_Group326") else nil
		if previous ~= nil and previous:IsA("ScreenGui") then
			t.it("(rollback) still binds the Group 326 loadout screen: slots equip, EDIT, close, the EQUIPPED glow", function()
				local gui = ScreenCloner.CloneScreen(previous, nil, 40) :: ScreenGui
				local selected: { number } = {}
				local edited: { number } = {}
				local backs = 0
				local binder = LoadoutScreen.new(gui, {
					Select = function(index: number)
						table.insert(selected, index)
					end,
					Edit = function(index: number)
						table.insert(edited, index)
					end,
					Back = function()
						backs += 1
					end,
				})
				local data = mockData()
				binder:Refresh(data, CATALOG)
				local info = binder:Inspect()
				t.expect(info.Design).toBe("Group326")
				t.expect(binder.HasPreview).toBe(false)
				t.expect(info.Rows).toBe(4)
				t.expect(info.Selected).toBe(2)
				t.expect(info.Tags).toEqual({ false, true, false, false })
				t.expect(info.PrimaryIcons[1]).toBe("InkAK/Gold")
				t.expect(info.PrimaryIcons[2]).toBe("InkSniper/Default")
				t.expect((Common.find(gui, "Screen.EquipBtn") :: GuiObject).Visible).toBe(false)
				UiFx.Activate(Common.find(gui, "Screen.Loadouts.Loadout3.Panel.WideSlot2") :: Instance)
				UiFx.Activate(Common.find(gui, "Screen.Loadouts.Loadout1.EditBtn") :: Instance)
				UiFx.Activate(Common.find(gui, "Screen.CloseBtn") :: Instance)
				t.expect(selected).toEqual({ 3 })
				t.expect(edited).toEqual({ 1 })
				t.expect(backs).toBe(1)
				t.expect(binder:GetDefault()).toBe(Common.find(gui, "Screen.Loadouts.Loadout2.Panel.WideSlot1"))
				binder:Destroy()
				gui:Destroy()
			end)
		end
	end)

	t.describe("LoadoutEditScreen", function()
		-- (2026-10-13) Group 362 is the rollback now: Drafts.LoadoutEditScreen_Group362
		local parked362 = drafted("LoadoutEditScreen_Group362")
		local itParked362 = if parked362 ~= nil then t.it else t.skip
		itParked362("(Group 362, rollback) fills the cards, previews the focused weapon, and routes picks / special / soon / back", function()
			local gui = ScreenCloner.CloneScreen(parked362 :: ScreenGui, nil, 40)
			local picks: { string } = {}
			local soonFor: { string } = {}
			local specials, backs = 0, 0
			local binder = LoadoutEditScreen.new(gui, {
				Pick = function(slot: string)
					table.insert(picks, slot)
				end,
				CycleSpecial = function()
					specials += 1
				end,
				CycleSkin = function(_slot: string) end,
				Soon = function(_button: GuiObject, what: string)
					table.insert(soonFor, what)
				end,
				Back = function()
					backs += 1
				end,
			})
			local data = mockData()
			binder:Refresh(1, data.Loadouts[1], CATALOG)
			local info = binder:Inspect()
			t.expect(info.Title).toBe("LOADOUT 1")
			t.expect(info.Names.Primary).toBe("INK AK  (GOLD)")
			t.expect(info.Names.Secondary).toBe("INK PISTOL")
			t.expect(info.Names.Utility).toBe("INK GRENADE") -- the design's MELEE card holds the Utility item
			t.expect(info.Special).toBe("TIDAL SLAM")
			t.expect(info.SoonButtons).toBe(8)
			t.expect(info.DesignedRenderHidden).toBe(true)
			t.expect(info.Preview.ItemId).toBe("InkAK")
			t.expect(info.Preview.SkinId).toBe("Gold")
			t.expect(info.Preview.HasModel).toBe(WeaponModels.source("InkAK") ~= nil)
			-- the cards show the game's renders: the designer's placeholder pictures go, the knife is set straight
			local utilityIcon = Common.find(gui, "Screen.Slots.UtilityBtn.Icon") :: ImageLabel
			t.expect(utilityIcon.Image).toBe("")
			t.expect(utilityIcon.Rotation).toBe(0)
			binder:SetFocus("Utility")
			t.expect(binder:Inspect().Preview.ItemId).toBe("InkGrenade")
			UiFx.Activate(Common.find(gui, "Screen.Slots.SecondaryBtn") :: Instance)
			UiFx.Activate(Common.find(gui, "Screen.Abilities.Ability1Btn") :: Instance)
			for _, path in { "Abilities.Ability2Btn", "Abilities.Ability3Btn", "Passives.Passive1Btn", "Passives.Passive2Btn", "Kill.KillEffectBtn", "Kill.KillIconBtn", "Currency.Gems.AddBtn", "Currency.Coins.AddBtn" } do
				UiFx.Activate(Common.find(gui, "Screen." .. path) :: Instance)
			end
			UiFx.Activate(Common.find(gui, "Screen.Footer.BackBtn") :: Instance)
			t.expect(picks).toEqual({ "Secondary" })
			t.expect(binder:GetFocus()).toBe("Secondary") -- the pick focused it
			t.expect(binder:GetDefault()).toBe(Common.find(gui, "Screen.Slots.SecondaryBtn"))
			t.expect(specials).toBe(1)
			t.expect(soonFor).toEqual({ "Abilities", "Abilities", "Passive abilities", "Passive abilities", "Kill effects", "Kill icons", "Gems", "Buying coins" })
			t.expect(backs).toBe(1)
			-- the coin counters: the profile's coins; gems 0 (the game has none yet)
			binder:SetCurrency(1250, nil)
			t.expect(binder:Inspect().Currency).toEqual({ Coins = "1,250", Gems = "0" })
			-- the preview fills the Preview area and spins on its own once idle
			local preview = binder.Preview :: any
			t.expect(preview.Frame.Parent).toBe(Common.find(gui, "Screen.Preview"))
			local before = preview:GetState().Look
			for _ = 1, 240 do
				binder:Step(1 / 60)
			end
			local after = preview:GetState().Look
			t.expect(math.abs(after[1] - before[1]) + math.abs(after[3] - before[3]) > 1e-3).toBe(true)
			checkLayout(t, gui, Common.find(gui, "Screen.Preview") :: GuiObject, { "Slots", "Abilities", "Passives", "Kill", "Header", "Currency", "Footer" })
			binder:Destroy()
			gui:Destroy()
		end)
	end)

	t.describe("WeaponShopScreen", function()
		local ctx: WeaponShopScreen.Context = {
			Weapons = WEAPONS,
			Catalog = CATALOG,
			Pricing = PRICING,
			SortOrder = nil,
			Stats = { Weapons = WEAPONS, Subs = SubWeaponConfig.Subs :: any, HeadMultiplier = nil, MaxInk = 100 },
		}

		local function newShop(gui: ScreenGui, log: { string }, context: WeaponShopScreen.Context?)
			return WeaponShopScreen.new(gui, context or ctx, {
				Equip = function(itemId: string, skinId: string)
					table.insert(log, "Equip " .. itemId .. "/" .. skinId)
				end,
				Buy = function(entry: ShopModel.Entry)
					table.insert(log, "Buy " .. entry.ItemId .. "/" .. entry.SkinId)
				end,
				Soon = function(_button: GuiObject, what: string)
					table.insert(log, "Soon " .. what)
				end,
				Back = function()
					table.insert(log, "Back")
				end,
			})
		end

		t.it("(Group 364) shop: the list per tab, selected / equipped / locked slots, stats card, coins, BUY / EQUIP, tabs, skins", function()
			local gui = cloneShop364() :: ScreenGui
			local log: { string } = {}
			local binder = newShop(gui, log)
			local data = mockData()
			binder:Open({ Mode = "Shop", Slot = nil, Data = data, Loadout = data.Loadouts[2], Purchase = ShopModel.idle() })
			local info = binder:Inspect()
			t.expect(info.Design).toBe("Group364")
			t.expect(info.Tab).toBe("Snipers") -- the equipped loadout's primary (Ink Sniper)
			t.expect(info.Grid.Owned).toEqual({ "InkSniper/Default" })
			t.expect(info.Grid.ForSale).toEqual({})
			t.expect(info.Grid.Premium).toEqual({ "InkSniper/Gold" }) -- the made-up premium skin: NORMAL CHEST
			t.expect(info.Headers).toEqual({ Owned = "OWNED", ForSale = false, Premium = "NORMAL CHEST" })
			t.expect(info.Item).toBe("InkSniper")
			t.expect(info.Selected).toBe("Owned1Btn")
			t.expect(info.Checks).toEqual({ "Owned1Btn" }) -- loadout 2's primary
			t.expect(info.Locks).toEqual({ "NormalChest1Btn" })
			t.expect(info.Title).toBe("INK SNIPER")
			t.expect(info.ButtonKind).toBe("Equipped")
			t.expect(#info.Stats).toBe(6)
			t.expect(info.Stats[6]).toBe("Charge")
			t.expect(info.Coins).toBe("2,000")
			t.expect(info.Gems).toBe("0")
			t.expect(info.SoonTabs).toEqual({ "SMGs" }) -- the game has no SMG yet
			t.expect(info.DesignedRenderHidden).toBe(true)
			-- the slots show 3D renders in place of the designer's pictures
			local render = Common.find(gui, "Screen.WeaponList.Content.Owned.Owned1Btn.Render") :: ImageLabel
			t.expect(render.Image).toBe("")
			if WeaponModels.source("InkSniper") ~= nil then
				t.expect(render:FindFirstChild(WeaponModels.IconName)).never.toBeNil()
			end
			binder:SelectTab("Rifles")
			info = binder:Inspect()
			t.expect(info.Grid.Owned).toEqual({ "InkAK/Default" })
			t.expect(info.Grid.ForSale).toEqual({ "InkBurstRifle/Default" })
			t.expect(info.Chip).toBe("#11 OF 1.2K")
			binder:Select("InkBurstRifle", nil)
			info = binder:Inspect()
			t.expect(info.Selected).toBe("ForSale1Btn")
			t.expect(info.ButtonKind).toBe("Buy")
			t.expect(info.Button).toBe("BUY  900")
			t.expect(table.find(info.Locks, "ForSale1Btn") ~= nil).toBe(true)
			UiFx.Activate(Common.find(gui, "Screen.StatsCard.Panel.EquipBtn") :: Instance)
			t.expect(log[#log]).toBe("Buy InkBurstRifle/Default")
			-- skins: the Ink AK's owned (made-up) Gold skin is its premium entry
			binder:Select("InkAK", nil)
			t.expect(binder:CycleSkin()).toBe(true)
			info = binder:Inspect()
			t.expect(info.Skin).toBe("Gold")
			t.expect(info.Preview.SkinId).toBe("Gold")
			t.expect(info.ButtonKind).toBe("Equip") -- loadout 2 has the Sniper
			UiFx.Activate(Common.find(gui, "Screen.StatsCard.Panel.EquipBtn") :: Instance)
			t.expect(log[#log]).toBe("Equip InkAK/Gold")
			-- tabs: Q / E skip SMGS, which is "soon"
			binder:CycleTab(1)
			t.expect(binder:Inspect().Tab).toBe("Shotguns")
			binder:SelectTab("SMGs")
			t.expect(binder:Inspect().Tab).toBe("Shotguns")
			UiFx.Activate(Common.find(gui, "Screen.Tabs.SmgsBtn") :: Instance)
			t.expect(log[#log]).toBe("Soon SMGs")
			for _, path in { "Categories.ContractsBtn", "Currency.Gems.AddBtn", "Currency.Coins.AddBtn", "BackBtn" } do
				UiFx.Activate(Common.find(gui, "Screen." .. path) :: Instance)
			end
			t.expect({ log[#log - 3], log[#log - 2], log[#log - 1], log[#log] }).toEqual({ "Soon Contracts", "Soon Gems", "Soon Buying coins", "Back" })
			local panels = { "WeaponList", "StatsCard", "Tabs", "Categories", "BackBtn", "Currency" }
			checkLayout(t, gui, (binder.Preview :: any).Frame, panels)
			checkLayout(t, gui, Common.find(gui, "Screen.LobbyNotice") :: GuiObject, panels)
			binder:Destroy()
			gui:Destroy()
		end)

		t.it("(Group 364) today's catalog: NORMAL CHEST is two locked soon slots; MISC lists the pistol, grenade and RPG", function()
			local gui = cloneShop364() :: ScreenGui
			local log: { string } = {}
			local plain = table.clone(ctx)
			plain.Pricing = { ItemPrice = PRICING.ItemPrice, SkinPrice = PRICING.SkinPrice, UnlockLevel = PRICING.UnlockLevel }
			local binder = newShop(gui, log, plain)
			local data = mockData()
			binder:Open({ Mode = "Shop", Slot = nil, Data = data, Loadout = data.Loadouts[1], Purchase = ShopModel.idle() })
			local info = binder:Inspect()
			t.expect(info.Tab).toBe("Rifles") -- loadout 1's primary (Ink AK)
			t.expect(info.Grid.Premium).toEqual({})
			t.expect(info.ChestSoon).toBe(2)
			t.expect(info.Headers.Premium).toBe("NORMAL CHEST")
			t.expect(table.find(info.Locks, "NormalChest2Btn") ~= nil).toBe(true)
			UiFx.Activate(Common.find(gui, "Screen.WeaponList.Content.NormalChest.NormalChest1Btn") :: Instance)
			t.expect(log[#log]).toBe("Soon Chests")
			binder:SelectTab("Misc")
			info = binder:Inspect()
			t.expect(info.Grid.Owned).toEqual({ "InkPistol/Default", "InkGrenade/Default", "InkRPG/Default" })
			t.expect(info.Headers.ForSale).toBe(false) -- nothing left to buy here
			-- three owned: a third slot is copied from the designer's, and the row stays centred
			local content = Common.find(gui, "Screen.WeaponList.Content") :: Instance
			local first = Common.find(content, "Owned.Owned1Btn") :: GuiObject
			local third = Common.find(content, "Owned.Owned3Btn") :: GuiObject
			t.expect(third).never.toBeNil()
			t.expect(third:GetAttribute(Common.RuntimeAttribute)).toBe(true)
			t.expect(math.abs(first.Position.X.Scale + third.Position.X.Scale - 1) < 1e-6).toBe(true)
			binder:Destroy()
			gui:Destroy()
		end)

		t.it("(Group 364) picker: only the slot's owned items under its name, FOR SALE / NORMAL CHEST hidden, EQUIP the pick", function()
			local gui = cloneShop364() :: ScreenGui
			local log: { string } = {}
			local binder = newShop(gui, log)
			local data = mockData()
			binder:Open({ Mode = "Picker", Slot = "Utility", Data = data, Loadout = data.Loadouts[1], Purchase = ShopModel.idle() })
			local info = binder:Inspect()
			t.expect(info.Mode).toBe("Picker")
			t.expect(info.Tab).toBe("Misc")
			t.expect(info.Grid.Owned).toEqual({ "InkGrenade/Default", "InkRPG/Default" })
			t.expect(info.Headers).toEqual({ Owned = "UTILITY", ForSale = false, Premium = false })
			t.expect(info.Item).toBe("InkGrenade") -- the slot's equipped item
			t.expect(info.ButtonKind).toBe("Equipped")
			t.expect(info.DisabledTabs).toEqual({ "Rifles", "Shotguns", "Snipers" }) -- no owned utility item there
			binder:Select("InkRPG", nil)
			t.expect(binder:Inspect().ButtonKind).toBe("Equip")
			UiFx.Activate(Common.find(gui, "Screen.StatsCard.Panel.EquipBtn") :: Instance)
			t.expect(log[#log]).toBe("Equip InkRPG/Default")
			-- the picker cycles owned skins only: the RPG has just its default
			t.expect(binder:CycleSkin()).toBe(false)
			t.expect(binder:Inspect().Skin).toBe("Default")
			binder:Destroy()
			gui:Destroy()
		end)
	end)

	t.it("never leaves anything in the designer templates", function()
		local folder = templates() :: Instance
		-- (2026-10-13) the WEAPONS screen replaced LoadoutScreen / LoadoutEditScreen
		for _, name in { "LobbyScreen", "WeaponsScreen", "WeaponShopScreen" } do
			local template = folder:FindFirstChild(name)
			t.expect(template).never.toBeNil()
			for _, descendant in (template :: Instance):GetDescendants() do
				if descendant:GetAttribute(Common.RuntimeAttribute) ~= nil or descendant.Name == WeaponModels.IconName then
					t.fail("runtime instance in the template: " .. descendant:GetFullName())
				end
			end
		end
		-- (2026-10-13) the parked loadout screens the rollback checks above clone
		for _, name in { "LoadoutScreen_Group357", "LoadoutEditScreen_Group362" } do
			local parked = drafted(name)
			for _, descendant in (if parked ~= nil then parked:GetDescendants() else {}) do
				if descendant:GetAttribute(Common.RuntimeAttribute) ~= nil or descendant.Name == WeaponModels.IconName then
					t.fail("runtime instance in the parked template: " .. descendant:GetFullName())
				end
			end
		end
		t.expect(LoadoutRules.LoadoutCount).toBe(4)
	end)
end
