--!strict
--[[
	Showroom — the weapon showcase room (weapon showroom, user request 2026-10-08; plan in
	reference/weapon_showroom/PLAN.md §§3-5, 7; work split in reference/weapon_showroom/WORKPLAN.md).

	API CONTRACT. Stream D (room) implements it; stream C (screens) calls it from the bundle card and the
	showcase HUD. Until stream D lands, this stub keeps the API callable: Open and Close run their callbacks at
	once and draw nothing.

	  Showroom.new(deps: Deps) -> Showroom
	  showroom:Open(args: OpenArgs)          TV-on transition. args.OnCovered() runs while the screen is fully
	                                         dark (the caller swaps its screens there); args.OnOpened() runs when
	                                         the reveal ends. Builds the room, takes the camera, shows the
	                                         player's character holding Items[Index].
	  showroom:Close(args: CloseArgs?)       TV-off transition. args.OnCovered() while dark (the caller swaps
	                                         screens back), args.OnClosed() at the end. Restores camera/lighting.
	  showroom:SetItem(index: number)        switch the gun/skin in the character's hands (plays Draw)
	  showroom:SetView(view: View)           "Shoulder" | "Front" | "Item"
	  showroom:CycleView() -> View           Shoulder -> Front -> Item -> Shoulder
	  showroom:SetFiring(on: boolean)        hold / release the trigger (touch FIRE button; mouse/RT are bound
	                                         by the room itself while open)
	  showroom:Reload()                      play the reload (touch RELOAD button)
	  showroom:Inspect()                     play the inspect (touch INSPECT button)
	  showroom:Celebrate()                   purchase success moment (inspect + rarity flash)
	  showroom:IsOpen() -> boolean
	  showroom:GetState() -> State
	  showroom:Destroy()
	  showroom.Changed: Signal<(State)>      item or view changed (Q/E, V, or the calls above)
	  showroom.ExitRequested: Signal<()>     Esc / ButtonB in the room; the screen owner calls Close
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Signal = require(ReplicatedStorage.Shared.Utilities.Signal)

export type View = "Shoulder" | "Front" | "Item"

export type Item = { ItemId: string, SkinId: string }

export type Deps = {
	View: any, -- the LobbyView instance (LobbyController owns it); the room suspends it while open
	CharacterVisualController: any,
	CameraController: any,
}

export type OpenArgs = {
	BundleId: string,
	Items: { Item },
	Index: number?, -- default 1
	InkColor: Color3?, -- the player's ink (character and test-fire splats)
	OnCovered: (() -> ())?,
	OnOpened: (() -> ())?,
}

export type CloseArgs = {
	OnCovered: (() -> ())?,
	OnClosed: (() -> ())?,
}

export type State = {
	Open: boolean,
	BundleId: string?,
	Index: number,
	Item: Item?,
	View: View,
}

export type Showroom = {
	Changed: Signal.Signal<State>,
	ExitRequested: Signal.Signal<()>,
	Open: (self: Showroom, args: OpenArgs) -> (),
	Close: (self: Showroom, args: CloseArgs?) -> (),
	SetItem: (self: Showroom, index: number) -> (),
	SetView: (self: Showroom, view: View) -> (),
	CycleView: (self: Showroom) -> View,
	SetFiring: (self: Showroom, on: boolean) -> (),
	Reload: (self: Showroom) -> (),
	Inspect: (self: Showroom) -> (),
	Celebrate: (self: Showroom) -> (),
	IsOpen: (self: Showroom) -> boolean,
	GetState: (self: Showroom) -> State,
	Destroy: (self: Showroom) -> (),
}

local VIEWS: { View } = { "Shoulder", "Front", "Item" }

local Showroom = {}

function Showroom.new(_deps: Deps): Showroom
	local state: State = { Open = false, BundleId = nil, Index = 1, Item = nil, View = "Shoulder" }
	local items: { Item } = {}
	local changed = Signal.new() :: any
	local exitRequested = Signal.new() :: any

	local self = {} :: any
	self.Changed = changed
	self.ExitRequested = exitRequested

	local function snapshot(): State
		return table.clone(state)
	end

	function self.Open(_self: Showroom, args: OpenArgs)
		items = args.Items
		state.Open = true
		state.BundleId = args.BundleId
		state.Index = math.clamp(args.Index or 1, 1, math.max(1, #items))
		state.Item = items[state.Index]
		state.View = "Shoulder"
		if args.OnCovered then
			args.OnCovered()
		end
		if args.OnOpened then
			args.OnOpened()
		end
		changed:Fire(snapshot())
	end

	function self.Close(_self: Showroom, args: CloseArgs?)
		state.Open = false
		if args and args.OnCovered then
			args.OnCovered()
		end
		if args and args.OnClosed then
			args.OnClosed()
		end
	end

	function self.SetItem(_self: Showroom, index: number)
		if not state.Open or items[index] == nil then
			return
		end
		state.Index = index
		state.Item = items[index]
		changed:Fire(snapshot())
	end

	function self.SetView(_self: Showroom, view: View)
		if state.View ~= view then
			state.View = view
			changed:Fire(snapshot())
		end
	end

	function self.CycleView(this: Showroom): View
		local at = table.find(VIEWS, state.View) or 1
		local nextView = VIEWS[at % #VIEWS + 1]
		this:SetView(nextView)
		return nextView
	end

	function self.SetFiring(_self: Showroom, _on: boolean) end

	function self.Reload(_self: Showroom) end

	function self.Inspect(_self: Showroom) end

	function self.Celebrate(_self: Showroom) end

	function self.IsOpen(_self: Showroom): boolean
		return state.Open
	end

	function self.GetState(_self: Showroom): State
		return snapshot()
	end

	function self.Destroy(_self: Showroom)
		state.Open = false
	end

	return self :: Showroom
end

return Showroom
