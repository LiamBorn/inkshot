local f = game.ServerStorage:FindFirstChild("ImportStage")
if not f then f = Instance.new("Folder"); f.Name = "ImportStage"; f.Archivable = true; f.Parent = game.ServerStorage end
local v = f:FindFirstChild("RM_Dispatcher")
if not v then v = Instance.new("StringValue"); v.Name = "RM_Dispatcher"; v.Archivable = true; v.Parent = f end
v.Value = [====[--!strict
--[[
	WeaponsScreen (2026-10-13 .. ; record reference/weapon_loadout_plan/build/CHANGES.md). LobbyController calls
	WeaponsScreen.new(gui, ctx, actions) and types the binder as WeaponsScreen.Binder / its view as WeaponsScreen.View.
	Since 2026-11-18 there is one design: the Weapon Loadout frame (Figma NewInkShot 2214:919; gui attribute
	Design = "Loadout" with Screen.Board.Templates), bound by WeaponsScreenLoadout. The older designs' binders (V1 the
	10-13 temporary frame, V2 the InkShot Loadout, Min the minimal lobby's, Final the FinalWeapons) and their templates
	were removed at the user's request ("Remove the old Weapons screen's code and specs"); the types below are V1's, kept
	as they were, so LobbyController type-checks as before. Any other template, or a binder that fails to load or bind,
	raises: LobbyController contains it and the lobby carries on without the screen.
]]

local ShopModel = require(script.Parent.Parent.ShopModel)
local WeaponPreview = require(script.Parent.Parent.WeaponPreview)

export type Actions = {
	Equip: (itemId: string, skinId: string?) -> (),
	Buy: (entry: ShopModel.Entry) -> (),
	SelectLoadout: (index: number) -> (),
	SetPassives: (itemId: string, passives: { string }) -> (),
	MarkSeen: (keys: { string }) -> (),
	Bundle: (itemId: string) -> (),
	Soon: (button: GuiObject, what: string) -> (),
	Back: () -> (),
	Preview: ((itemId: string, skinId: string?) -> ())?,
	WearSkin: ((itemId: string, skinId: string) -> ())?, -- (2026-10-30, Lobby Minimal W3) RequestWearSkin
}

export type View = {
	Data: any, -- ProfileAdapter.LobbyData (+ Passives, Seen)
	Loadout: any, -- the selected loadout
	Purchase: ShopModel.Purchase,
}

export type Binder = {
	Gui: ScreenGui,
	Preview: WeaponPreview.Preview?,
	Refresh: (self: Binder, view: View) -> (),
	PlayIntro: (self: Binder) -> (),
	SetCategory: (self: Binder, category: string) -> (),
	CycleTab: (self: Binder, direction: number) -> (),
	Select: (self: Binder, itemId: string, skinId: string?) -> (),
	GetSelection: (self: Binder) -> (string?, string?),
	SetCurrency: (self: Binder, coins: number, gems: number?) -> (),
	Step: (self: Binder, dt: number) -> (),
	Notice: (self: Binder, text: string?, kind: string?) -> (),
	SetInkColor: (self: Binder, color: Color3) -> (),
	GetDefault: (self: Binder) -> GuiObject?,
	Inspect: (self: Binder) -> { [string]: any },
	Destroy: (self: Binder) -> (),
}

local WeaponsScreen = {}
WeaponsScreen.LoadoutDesign = "Loadout"

-- the Weapon Loadout design is on (gui attribute Design) and this ScreenGui has its template
function WeaponsScreen.isLoadout(gui: ScreenGui): boolean
	if gui:GetAttribute("Design") ~= WeaponsScreen.LoadoutDesign then
		return false
	end
	local screen = gui:FindFirstChild("Screen")
	local board = if screen ~= nil then screen:FindFirstChild("Board") else nil
	return board ~= nil and board:FindFirstChild("Templates") ~= nil
end

function WeaponsScreen.new(gui: ScreenGui, ctx: any, actions: any): Binder
	if not WeaponsScreen.isLoadout(gui) then
		error("[WeaponsScreen] " .. gui:GetFullName() .. " is not the Weapon Loadout frame (Design \"Loadout\" + Screen.Board.Templates)", 0)
	end
	local ok, binder = pcall(function()
		local Loadout = require(script.Parent.WeaponsScreenLoadout) :: any
		return Loadout.new(gui, ctx, actions)
	end)
	if ok and binder ~= nil then
		return binder :: any
	end
	error("[WeaponsScreen] the Weapon Loadout screen failed to bind: " .. tostring(binder), 0)
end

return table.freeze(WeaponsScreen)
]====]
return "RM_Dispatcher part 1/1: " .. #v.Value
