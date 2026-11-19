--!strict
--[[
	DisplaySettingsController/UiScaler — the UI SCALE setting on one HUD / menu screen (2026-11-02, FinalSettings;
	reference/final_settings/build/systems/CHANGES.md): its parts drawn k times (0.8 - 1.2) their size, on top of
	today's viewport fit.

	Today's fit: the designer screens are laid out in scale units (a full-screen root frame holding parts anchored at
	their centres, or a 16:9 Board / a 1920 x 1080 Canvas with its "Fit" UIScale), and Client/UI/UiScale keeps their
	pixel values (strokes, shadows, big text) at min(width / 1920, height / 1080). So the setting cannot be one UIScale
	per ScreenGui: under the ScreenGui a UIScale leaves scale-sized parts as they are, and on a root frame it would grow
	the screen from its centre (the HUD's corners off the screen) and take the place of Transitions' "UiScreensPop".

	Instead every part of a root frame (a "widget") gets a UIScale named SettingsUiScale, around its own anchor point:
	  * a widget grows at most until it touches the edge of its root (UiScaler.room), and shrinks freely;
	  * a content board ("Board", "Canvas") only shrinks: a full-screen menu cannot grow without leaving the screen;
	  * a part that spans its root (>= 98 % wide or tall: backdrops, scrims, borders, template holders) is left alone.
	Roblox applies only the FIRST UIScale child of an object, and binders put their own (pose / pop / "Fit") UIScales
	on these parts: ours goes first and carries k x the Scale of every other UIScale child (followed live), so their
	animations still show, k times. A value someone else writes into ours (FindFirstChildOfClass("UIScale") users)
	counts as one more factor. At k = 1 nothing is created and nothing is connected (today's look); going back to 1
	removes every SettingsUiScale.
	(2026-11-02, for the LobbyHUD build) A screen that folds UI Scale into its own layout sets the attribute
	UiScaleSelf = true on its ScreenGui (its binder reads the setting and scales each section from its own edge): it
	gets no SettingsUiScale, one already scaled is released the moment the attribute turns on, and it is scaled again if
	the attribute turns off (followed live while the setting is not 1).
	  UiScaler.scalesItself(gui) -> boolean
	  UiScaler.kind(part) -> "Widget" | "Board" | "Skip"
	  UiScaler.room(position, size, anchor) -> number    the largest growth that keeps a part inside its root
	  UiScaler.factorFor(kind, k, room) -> number
	  UiScaler.attach(gui, k) -> Attachment   :SetScale(k)   :GetScale()   :GetWidgets() -> { GuiObject }   :Destroy()
	Owner: FinalSettings systems session (2026-11-02).
]]

local SCALE_NAME = "SettingsUiScale"
local SPAN = 0.98 -- a part this wide or tall (share of its root) is a backdrop / scrim / border: left alone ...
local BOARDS: { [string]: boolean } = { Board = true, Canvas = true } -- ... unless it is a content board
local SELF_ATTRIBUTE = "UiScaleSelf" -- (2026-11-02) on a ScreenGui: it scales itself, leave it alone
local EPSILON = 1e-4

export type Kind = "Widget" | "Board" | "Skip"

export type Attachment = {
	Gui: LayerCollector,
	SetScale: (self: Attachment, k: number) -> (),
	GetScale: (self: Attachment) -> number,
	GetWidgets: (self: Attachment) -> { GuiObject },
	Destroy: (self: Attachment) -> (),
}

type Managed = {
	Part: GuiObject,
	Factor: number, -- this widget's share of the setting (factorFor)
	Mine: UIScale,
	Written: number, -- the value ours should hold
	Foreign: number, -- the last value someone else wrote into ours
	Others: { [UIScale]: RBXScriptConnection },
	Connections: { RBXScriptConnection },
}

local UiScaler = {}

UiScaler.ScaleName = SCALE_NAME
UiScaler.Span = SPAN
UiScaler.SelfAttribute = SELF_ATTRIBUTE

-- (2026-11-02) True when the screen folds UI Scale into its own layout (attribute UiScaleSelf = true).
function UiScaler.scalesItself(gui: Instance): boolean
	return gui:GetAttribute(SELF_ATTRIBUTE) == true
end

function UiScaler.kind(part: GuiObject): Kind
	if BOARDS[part.Name] == true then
		return "Board"
	end
	local size = part.Size
	if size.X.Scale >= SPAN or size.Y.Scale >= SPAN then
		return "Skip"
	end
	return "Widget"
end

-- The largest factor a part can grow by around its anchor point and stay inside its root (scale units; offsets and
-- aspect-ratio constraints aside); math.huge when nothing limits it.
function UiScaler.room(position: UDim2, size: UDim2, anchor: Vector2): number
	local best = math.huge
	local function axis(at: number, extent: number, pivot: number)
		local before = pivot * extent
		local after = (1 - pivot) * extent
		if before > 0 then
			best = math.min(best, at / before)
		end
		if after > 0 then
			best = math.min(best, (1 - at) / after)
		end
	end
	axis(position.X.Scale, size.X.Scale, anchor.X)
	axis(position.Y.Scale, size.Y.Scale, anchor.Y)
	return best
end

-- The scale a part of `kind` with `room` is drawn at for the setting k.
function UiScaler.factorFor(kind: Kind, k: number, room: number): number
	if kind == "Skip" or type(k) ~= "number" or k ~= k or k <= 0 then
		return 1
	elseif kind == "Board" or k <= 1 then
		return math.min(k, 1)
	end
	return math.min(k, math.max(1, room))
end

function UiScaler.attach(gui: LayerCollector, k: number): Attachment
	local scale = 1 -- what is drawn (1 while the screen scales itself)
	local wanted = 1 -- the setting as last given
	local selfWatch: RBXScriptConnection? = nil
	local destroyed = false
	local managed: { [GuiObject]: Managed } = {}
	local rootConnections: { RBXScriptConnection } = {}

	local function refresh(state: Managed)
		local value = state.Factor * state.Foreign
		for other in state.Others do
			value *= other.Scale
		end
		state.Written = value
		if math.abs(state.Mine.Scale - value) > EPSILON then
			state.Mine.Scale = value
		end
	end

	local function watchOther(state: Managed, other: UIScale)
		if other == state.Mine or state.Others[other] ~= nil then
			return
		end
		state.Others[other] = other:GetPropertyChangedSignal("Scale"):Connect(function()
			refresh(state)
		end)
	end

	local function release(part: GuiObject)
		local state = managed[part]
		if state == nil then
			return
		end
		managed[part] = nil
		for _, connection in state.Others do
			connection:Disconnect()
		end
		for _, connection in state.Connections do
			connection:Disconnect()
		end
		state.Mine:Destroy()
	end

	local function manage(part: GuiObject, factor: number)
		local existing = managed[part]
		if existing ~= nil then
			existing.Factor = factor
			refresh(existing)
			return
		end
		local mine = Instance.new("UIScale")
		mine.Name = SCALE_NAME
		mine.Scale = 1
		local state: Managed = {
			Part = part,
			Factor = factor,
			Mine = mine,
			Written = 1,
			Foreign = 1,
			Others = {},
			Connections = {},
		}
		managed[part] = state
		mine.Parent = part
		-- Roblox applies only the first UIScale child: ours goes first, the others after it (their names and the
		-- references their binders hold stay the same; their Scale is followed)
		for _, child in part:GetChildren() do
			if child:IsA("UIScale") and child ~= mine then
				child.Parent = nil
				child.Parent = part
				watchOther(state, child)
			end
		end
		table.insert(
			state.Connections,
			part.ChildAdded:Connect(function(child: Instance)
				if managed[part] == state and child:IsA("UIScale") and child ~= mine then
					watchOther(state, child)
					refresh(state)
				end
			end)
		)
		table.insert(
			state.Connections,
			part.ChildRemoved:Connect(function(child: Instance)
				local connection = state.Others[child :: any]
				if connection ~= nil and child.Parent ~= part then
					connection:Disconnect()
					state.Others[child :: any] = nil
					refresh(state)
				end
			end)
		)
		table.insert(
			state.Connections,
			mine:GetPropertyChangedSignal("Scale"):Connect(function()
				if managed[part] == state and math.abs(mine.Scale - state.Written) > EPSILON then
					state.Foreign = mine.Scale -- someone took ours for theirs: their value is one more factor
					refresh(state)
				end
			end)
		)
		table.insert(
			state.Connections,
			mine.AncestryChanged:Connect(function()
				if mine.Parent ~= part and managed[part] == state then
					release(part) -- removed by someone else: the part goes back to its own UIScales
				end
			end)
		)
		refresh(state)
	end

	local function consider(part: Instance)
		if destroyed or not part:IsA("GuiObject") then
			return
		end
		local object = part :: GuiObject
		local kind = UiScaler.kind(object)
		local factor = UiScaler.factorFor(kind, scale, UiScaler.room(object.Position, object.Size, object.AnchorPoint))
		if math.abs(factor - 1) <= EPSILON then
			release(object)
		else
			manage(object, factor)
		end
	end

	local function eachWidget(callback: (Instance) -> ())
		for _, root in gui:GetChildren() do
			if root:IsA("GuiObject") then
				for _, part in root:GetChildren() do
					callback(part)
				end
			end
		end
	end

	local function connectRoots()
		if #rootConnections > 0 then
			return
		end
		for _, root in gui:GetChildren() do
			if not root:IsA("GuiObject") then
				continue
			end
			table.insert(
				rootConnections,
				root.ChildAdded:Connect(function(child: Instance)
					-- deferred: a cloned part arrives before its children and its final size
					task.defer(function()
						if not destroyed and scale ~= 1 and child.Parent == root then
							consider(child)
						end
					end)
				end)
			)
			table.insert(
				rootConnections,
				root.ChildRemoved:Connect(function(child: Instance)
					if child:IsA("GuiObject") and child.Parent ~= root then
						release(child)
					end
				end)
			)
		end
	end

	local function disconnectRoots()
		for _, connection in rootConnections do
			connection:Disconnect()
		end
		table.clear(rootConnections)
	end

	local function releaseAll()
		for part in managed do
			release(part)
		end
	end

	-- Draws the setting, or nothing while the screen folds UI Scale into its own layout (UiScaleSelf).
	local function apply()
		if destroyed then
			return
		end
		local drawn = if UiScaler.scalesItself(gui) then 1 else wanted
		if math.abs(drawn - 1) <= EPSILON then
			scale = 1
			disconnectRoots()
			releaseAll()
			return
		end
		scale = drawn
		connectRoots()
		eachWidget(consider)
	end

	local attachment = {} :: Attachment
	attachment.Gui = gui

	function attachment.SetScale(_self: Attachment, value: number)
		if destroyed then
			return
		end
		wanted = if type(value) == "number" and value == value and value > 0 then value else 1
		-- the screen's UiScaleSelf is followed only while the setting asks for a scale (k = 1 connects nothing)
		local watching = selfWatch
		if math.abs(wanted - 1) <= EPSILON then
			if watching ~= nil then
				watching:Disconnect()
				selfWatch = nil
			end
		elseif watching == nil then
			selfWatch = gui:GetAttributeChangedSignal(SELF_ATTRIBUTE):Connect(apply)
		end
		apply()
	end

	function attachment.GetScale(_self: Attachment): number
		return scale
	end

	function attachment.GetWidgets(_self: Attachment): { GuiObject }
		local list: { GuiObject } = {}
		for part in managed do
			table.insert(list, part)
		end
		return list
	end

	function attachment.Destroy(_self: Attachment)
		if destroyed then
			return
		end
		local watching = selfWatch
		selfWatch = nil
		if watching ~= nil then
			watching:Disconnect()
		end
		disconnectRoots()
		releaseAll()
		destroyed = true
	end

	attachment:SetScale(k)
	return attachment
end

return table.freeze(UiScaler)
