-- audit-hud-ui round 8, window A: Client.UI.UiRestore (new) + the teardown of MatchHud, MatchEndShow, StageMapScreen,
-- CombatTextScreen, ResultsScreen, JudgingMeterScreen (client_ui_hud#10). Gated; runs -> DevTools attribute HudR8A.
local SES = game:GetService("ScriptEditorService")
local function sum(s)
	local h = 0
	for i = 1, #s do
		h = (h * 31 + string.byte(s, i)) % 4294967296
	end
	return h
end
local PLAN = {}
table.insert(PLAN, { Inst = game.StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.MatchHud, Base = 28609225, After = 2728395085, Swaps = {
	{ [==[	_destroyed: boolean,
}]==], [==[	_destroyed: boolean,
	_bindThread: thread?, -- (2026-11-14, audit client_ui_hud#10; DECISIONS_OVERNIGHT Round 8) the screens' bind pass (Destroy cancels it)
}]==], 1 },
	{ [==[		_destroyed = false,
	}
	local self = setmetatable(fields, MatchHud)]==], [==[		_destroyed = false,
		_bindThread = nil,
	}
	local self = setmetatable(fields, MatchHud)]==], 1 },
	{ [==[	task.spawn(function()
		self:_bindScreens()
	end)
]==], [==[	self._bindThread = task.spawn(function()
		self:_bindScreens()
	end)
]==], 1 },
	{ [==[	self._destroyed = true
	for _, connection in self._connections do]==], [==[	self._destroyed = true
	-- (2026-11-14, audit client_ui_hud#10; DECISIONS_OVERNIGHT Round 8) a bind pass still waiting for its screens stops here (it bound
	-- nothing after Destroy, but went on waiting up to 40 s per screen)
	local bindThread = self._bindThread
	self._bindThread = nil
	if bindThread ~= nil and bindThread ~= coroutine.running() and coroutine.status(bindThread) == "suspended" then
		pcall(task.cancel, bindThread)
	end
	for _, connection in self._connections do]==], 1 },
	{ [==[	if screens.EnemyBars ~= nil then
		screens.EnemyBars:Destroy()
	end
end

return MatchHud
]==], [==[	if screens.EnemyBars ~= nil then
		screens.EnemyBars:Destroy()
	end
	-- (2026-11-14, audit client_ui_hud#10; DECISIONS_OVERNIGHT Round 8) the combat text, the stage map and the show's 3D stage go too
	for _, screen in { screens.CombatText, screens.StageMap } :: { any } do
		if screen ~= nil and type(screen.Destroy) == "function" then
			screen:Destroy()
		end
	end
	local show: any = self._show
	self._show = nil
	if show ~= nil and type(show.Destroy) == "function" then
		show:Destroy()
	end
end

return MatchHud
]==], 1 },
} })
table.insert(PLAN, { Inst = game.StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.MatchHud.MatchEndShow, Base = 1888169900, After = 1411969839, Swaps = {
	{ [==[type Fields = {
]==], [==[type Fields = {
	_destroyed: boolean?, -- (2026-11-14, audit client_ui_hud#10; DECISIONS_OVERNIGHT Round 8) Destroy ran
]==], 1 },
	{ [==[		_panels = nil,
	}
	return setmetatable(fields, MatchEndShow)
end]==], [==[		_panels = nil,
		_destroyed = false,
	}
	return setmetatable(fields, MatchEndShow)
end]==], 1 },
	{ [==[
return MatchEndShow
]==], [==[
-- (2026-11-14, audit client_ui_hud#10; DECISIONS_OVERNIGHT Round 8) MatchHud's teardown: the stage comes down as Leave takes it
-- down (the puppets, the lights and post effects, the camera given back, the probe gui) and nothing of the show
-- outlives the HUD
function MatchEndShow.Destroy(self: MatchEndShow)
	if self._destroyed then
		return
	end
	self._destroyed = true
	local ok, problem = pcall(MatchEndShow.Leave, self)
	if not ok then
		noteError(self, "Destroy", problem)
	end
	table.clear(self._queue)
	self._map = nil
	self._screens = nil
end

return MatchEndShow
]==], 1 },
} })
table.insert(PLAN, { Inst = game.StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.MatchHud.Screens.StageMapScreen, Base = 306643393, After = 10018151, Swaps = {
	{ [==[	_lastNow: number,
}]==], [==[	_lastNow: number,
	_connections: { RBXScriptConnection }, -- (2026-11-14, audit client_ui_hud#10; DECISIONS_OVERNIGHT Round 8) the close well's handlers
	_destroyed: boolean,
	_titleFit: UIScale?, -- the title's fit scale, when this binder made it
}]==], 1 },
	{ [==[		_openAt = 0,
		_lastNow = 0,
	}]==], [==[		_openAt = 0,
		_lastNow = 0,
		_connections = {},
		_destroyed = false,
		_titleFit = nil,
	}]==], 1 },
	{ [==[	close.MouseEnter:Connect(function()
		self._hovered = true
	end)
	close.MouseLeave:Connect(function()
		self._hovered = false
	end)
	close.SelectionGained:Connect(function()
		self._hovered = true
	end)
	close.SelectionLost:Connect(function()
		self._hovered = false
	end)
	close.Activated:Connect(function()
		self._pressAt = os.clock()
	end)
]==], [==[	-- (2026-11-14, audit client_ui_hud#10; DECISIONS_OVERNIGHT Round 8) kept, so Destroy ends them
	table.insert(self._connections, close.MouseEnter:Connect(function()
		self._hovered = true
	end))
	table.insert(self._connections, close.MouseLeave:Connect(function()
		self._hovered = false
	end))
	table.insert(self._connections, close.SelectionGained:Connect(function()
		self._hovered = true
	end))
	table.insert(self._connections, close.SelectionLost:Connect(function()
		self._hovered = false
	end))
	table.insert(self._connections, close.Activated:Connect(function()
		self._pressAt = os.clock()
	end))
]==], 1 },
	{ [==[		local created = Instance.new("UIScale")
		created.Name = TITLE_SCALE_NAME
		created.Parent = title
]==], [==[		local created = Instance.new("UIScale")
		created.Name = TITLE_SCALE_NAME
		created.Parent = title
		self._titleFit = created -- (2026-11-14, audit client_ui_hud#10; DECISIONS_OVERNIGHT Round 8) Destroy removes it
]==], 1 },
	{ [==[
return StageMapScreen
]==], [==[
-- (2026-11-14, audit client_ui_hud#10; DECISIONS_OVERNIGHT Round 8) teardown (MatchHud:Destroy): the close well's handlers end and
-- what this binder made goes (the ink rim, its drips, the title's Pose and fit scales, the bar's segments and
-- prototypes), so a later bind on the same ScreenGui starts from the template. It had no Destroy before.
function StageMapScreen.Destroy(self: StageMapScreen)
	if self._destroyed then
		return
	end
	self._destroyed = true
	for _, connection in self._connections do
		connection:Disconnect()
	end
	table.clear(self._connections)
	for _, segment in self._segments do
		segment:Destroy()
	end
	table.clear(self._segments)
	for _, drip in self._closeDrips do
		drip:Destroy()
	end
	table.clear(self._closeDrips)
	for _, made in { self._closeRim, self._titlePose, self._titleFit, self._keyProto, self._labelProto } :: { Instance? } do
		if made ~= nil then
			made:Destroy()
		end
	end
	self._closeRim, self._titlePose, self._titleFit, self._keyProto, self._labelProto = nil, nil, nil, nil, nil
end

return StageMapScreen
]==], 1 },
} })
table.insert(PLAN, { Inst = game.StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.MatchHud.Screens.CombatTextScreen, Base = 1382609662, After = 1293118163, Swaps = {
	{ [==[local function popTemplate(holder: GuiObject, zIndex: number): GuiObject]==], [==[-- (2026-11-14, audit client_ui_hud#10; DECISIONS_OVERNIGHT Round 8) RUNTIME marks everything this binder makes on the screen
-- (Destroy removes them); ownScale is Ui.scaleOf that marks a scale it had to add
local RUNTIME = "CombatTextRuntime"
local function mark(instance: any): any
	instance:SetAttribute(RUNTIME, true)
	return instance
end
local function ownScale(object: Instance, name: string): UIScale
	local had = object:FindFirstChild(name)
	local scale = Ui.scaleOf(object, name)
	if had == nil then
		mark(scale)
	end
	return scale
end

local function popTemplate(holder: GuiObject, zIndex: number): GuiObject]==], 1 },
	{ [==[	frame.Parent = holder
	return frame
end]==], [==[	mark(frame)
	frame.Parent = holder
	return frame
end]==], 1 },
	{ [==[made.Parent = image
					wipe = made]==], [==[mark(made)
					made.Parent = image
					wipe = made]==], 1 },
	{ [==[copy.Parent = feedRoot
]==], [==[mark(copy)
				copy.Parent = feedRoot
]==], 1 },
	{ [==[	frame.Parent = holder
	local label = Ui.textLabel(frame)]==], [==[	mark(frame)
	frame.Parent = holder
	local label = Ui.textLabel(frame)]==], 1 },
	{ [==[	image.Parent = holder
	local shard: Shard = {]==], [==[	mark(image)
	image.Parent = holder
	local shard: Shard = {]==], 1 },
	{ [==[	_popTemplate: GuiObject?, -- (2026-11-06) the Pop look's number (built in code under DamageNumbers)
}]==], [==[	_popTemplate: GuiObject?, -- (2026-11-06) the Pop look's number (built in code under DamageNumbers)
	_destroyed: boolean?, -- (2026-11-14, audit client_ui_hud#10; DECISIONS_OVERNIGHT Round 8) Destroy ran
}]==], 1 },
	{ [==[
return CombatTextScreen
]==], [==[
-- (2026-11-14, audit client_ui_hud#10; DECISIONS_OVERNIGHT Round 8) teardown (MatchHud:Destroy): every number, shard and pool row
-- this binder made goes, with the PopHit template, the FeedWipe gradients, the scales it added and the feed's
-- droplet layer, so a later bind on the same ScreenGui starts from the template (no second set of rows). It had no
-- Destroy before.
function CombatTextScreen.Destroy(self: CombatTextScreen)
	if self._destroyed then
		return
	end
	self._destroyed = true
	pcall(CombatTextScreen.Reset, self)
	local spray: any = self._spray
	self._spray = nil
	if spray ~= nil then
		pcall(function()
			spray:Destroy()
		end)
	end
	local drops = self._root:FindFirstChild("FeedDrops")
	if drops ~= nil and drops:GetAttribute("InkSplatFx") == true then
		drops:Destroy()
	end
	for _, descendant in self._gui:GetDescendants() do
		if descendant.Parent ~= nil and descendant:GetAttribute(RUNTIME) == true then
			descendant:Destroy()
		end
	end
	table.clear(self._numbers)
	table.clear(self._shards)
	self._feed = nil
	self._popTemplate = nil
	self._locate = nil
end

return CombatTextScreen
]==], 1 },
	{ [==[Ui.scaleOf(killRow, "FeedPunch")]==], [==[ownScale(killRow, "FeedPunch")]==], 1 },
	{ [==[Scale = Ui.scaleOf(frame, "HudPop"),]==], [==[Scale = ownScale(frame, "HudPop"),]==], 1 },
	{ [==[local scale = Ui.scaleOf(inst.Points :: Instance, "HudPop")]==], [==[local scale = ownScale(inst.Points :: Instance, "HudPop")]==], 1 },
	{ [==[			Ui.scaleOf(points, "HudPop").Scale = ]==], [==[			ownScale(points, "HudPop").Scale = ]==], 2 },
} })
table.insert(PLAN, { Inst = game.StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.MatchHud.Screens.ResultsScreen, Base = 1146465780, After = 2000824335, Swaps = {
	{ [==[local SCALE_NAME = "ResultsSeq"
]==], [==[local SCALE_NAME = "ResultsSeq"
-- (2026-11-14, audit client_ui_hud#10; DECISIONS_OVERNIGHT Round 8) RUNTIME marks what this binder makes on the screen (Destroy
-- removes them); ownScale is Ui.scaleOf that marks a scale it had to add
local RUNTIME = "ResultsRuntime"
local function mark(instance: any): any
	instance:SetAttribute(RUNTIME, true)
	return instance
end
local function ownScale(object: Instance, name: string): UIScale
	local had = object:FindFirstChild(name)
	local scale = Ui.scaleOf(object, name)
	if had == nil then
		mark(scale)
	end
	return scale
end
]==], 1 },
	{ [==[		assists.Parent = bg
]==], [==[		mark(assists)
		assists.Parent = bg
]==], 1 },
	{ [==[		local you = youTemplate:Clone()
		you.Parent = frame
]==], [==[		local you = youTemplate:Clone()
		mark(you)
		you.Parent = frame
]==], 1 },
	{ [==[		tag.Parent = frame
]==], [==[		mark(tag)
		tag.Parent = frame
]==], 1 },
	{ [==[			copy.Visible = false
			copy.Parent = frame
]==], [==[			copy.Visible = false
			mark(copy)
			copy.Parent = frame
]==], 1 },
	{ [==[		header.Parent = frame
]==], [==[		mark(header)
		header.Parent = frame
]==], 1 },
	{ [==[		copy.Name = "Row" .. (#team.Rows + 1)
		copy.Parent = frame
]==], [==[		copy.Name = "Row" .. (#team.Rows + 1)
		mark(copy)
		copy.Parent = frame
]==], 1 },
	{ [==[			table.insert(view.Homes, { Position = row.Position, Size = row.Size })
]==], [==[			table.insert(view.Homes, { Position = row.Position, Size = row.Size, Visible = row.Visible })
]==], 1 },
	{ [==[	Homes: { { Position: UDim2, Size: UDim2 } },
]==], [==[	Homes: { { Position: UDim2, Size: UDim2, Visible: boolean } }, -- (2026-11-14) + Visible: Destroy puts the rows back
]==], 1 },
	{ [==[function ResultsScreen.Destroy(self: ResultsScreen)
	for _, connection in self._connections do
		connection:Disconnect()
	end
	table.clear(self._connections)
end
]==], [==[function ResultsScreen.Destroy(self: ResultsScreen)
	for _, connection in self._connections do
		connection:Disconnect()
	end
	table.clear(self._connections)
	-- (2026-11-14, audit client_ui_hud#10; DECISIONS_OVERNIGHT Round 8) a later bind on the same ScreenGui starts from the template:
	-- the LOBBY button's UiFx handle goes; every part is back at its authored transparency (a fade cut short would be
	-- the next bind's authored look); the authored rows are back at their homes; the copies this binder made go
	local lobby = self._lobby
	local handle = if lobby ~= nil then UiFx.Get(lobby) else nil
	if handle ~= nil then
		handle:Destroy()
	end
	for _, group in { self._bannerGroup, self._barGroup, self._crownGroup, self._xpGroup, self._lobbyGroup } do
		setAlpha(group, 1, true)
	end
	for _, team in { self._left, self._right } do
		if team.HeaderGroup ~= nil then
			setAlpha(team.HeaderGroup :: FadeGroup, 1, true)
		end
		for index, row in team.Rows do
			setAlpha(row.Group, 1, true)
			local home = team.Homes[index]
			if home ~= nil then
				row.Frame.Position = home.Position
				row.Frame.Size = home.Size
				row.Frame.Visible = home.Visible
			end
			local highlight, base = row.Highlight, row.HighlightBase
			if highlight ~= nil and base ~= nil then
				highlight.Color = base.Color
				highlight.Transparency = base.Transparency
			end
		end
	end
	for _, descendant in self._gui:GetDescendants() do
		if descendant.Parent ~= nil and descendant:GetAttribute(RUNTIME) == true then
			descendant:Destroy()
		end
	end
end
]==], 1 },
	{ [==[Scale = Ui.scaleOf(part, SCALE_NAME)]==], [==[Scale = ownScale(part, SCALE_NAME)]==], 1 },
	{ [==[Scale = Ui.scaleOf(drop, SCALE_NAME)]==], [==[Scale = ownScale(drop, SCALE_NAME)]==], 1 },
	{ [==[then Ui.scaleOf(winBadge, SCALE_NAME) else nil]==], [==[then ownScale(winBadge, SCALE_NAME) else nil]==], 1 },
} })
table.insert(PLAN, { Inst = game.StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.MatchHud.Screens.JudgingMeterScreen, Base = 2315566671, After = 1549430475, Swaps = {
	{ [==[local SCALE_NAME = "JudgeMeter" -- the UIScales this module adds at bind
]==], [==[local SCALE_NAME = "JudgeMeter" -- the UIScales this module adds at bind
local RUNTIME = "JudgeMeterRuntime" -- (2026-11-14, audit client_ui_hud#10; DECISIONS_OVERNIGHT Round 8) on those scales (Destroy removes them)
]==], 1 },
	{ [==[	return Ui.scaleOf(object, SCALE_NAME)
end
]==], [==[	local had = object:FindFirstChild(SCALE_NAME)
	local scale = Ui.scaleOf(object, SCALE_NAME)
	if had == nil then
		scale:SetAttribute(RUNTIME, true)
	end
	return scale
end
]==], 1 },
	{ [==[			table.insert(dots, { Object = dot, Home = dot.Position, Bob = Ui.scaleOf(dot, SCALE_NAME) })
]==], [==[			table.insert(dots, { Object = dot, Home = dot.Position, Bob = scaleOf(dot) :: UIScale })
]==], 1 },
	{ [==[	MarkerGroup: FadeGroup,
]==], [==[	MarkerGroup: FadeGroup,
	FillHome: { [string]: any }?, -- (2026-11-14, audit client_ui_hud#10; DECISIONS_OVERNIGHT Round 8) authored, put back by Destroy
	MarkerHome: { [string]: any }?,
]==], 1 },
	{ [==[	-- the fill: its span along the track (meter scale); the rotation does not change its box
]==], [==[	-- (2026-11-14, audit client_ui_hud#10; DECISIONS_OVERNIGHT Round 8) the fill's and the marker's authored places, put back by
	-- Destroy (this bind re-anchors the fill and lifts the marker into the meter; a later bind reads them again)
	local fillHome = if fill ~= nil then { AnchorPoint = fill.AnchorPoint, Position = fill.Position, Size = fill.Size, Visible = fill.Visible } else nil
	local markerHome = if marker ~= nil
		then { Parent = marker.Parent, Name = marker.Name, AnchorPoint = marker.AnchorPoint, Size = marker.Size, Position = marker.Position, ZIndex = marker.ZIndex, Visible = marker.Visible }
		else nil

	-- the fill: its span along the track (meter scale); the rotation does not change its box
]==], 1 },
	{ [==[		MarkerGroup = fadeGroup({ marker }),
]==], [==[		MarkerGroup = fadeGroup({ marker }),
		FillHome = fillHome,
		MarkerHome = markerHome,
]==], 1 },
	{ [==[function JudgingMeterScreen.Destroy(self: JudgingMeterScreen)
	self._destroyed = true
	self._data = nil
	self._info = nil
end
]==], [==[function JudgingMeterScreen.Destroy(self: JudgingMeterScreen)
	self._destroyed = true
	self._data = nil
	self._info = nil
	-- (2026-11-14, audit client_ui_hud#10; DECISIONS_OVERNIGHT Round 8) the template as authored again, so a later bind on the
	-- same ScreenGui draws: this bind faded every part out (Reset) and a new bind took those faded values for the
	-- authored ones (nothing left to fade in: it drew nothing); the fills and markers go back to their places and
	-- parents, the moved parts to their homes; the scales this module added go
	for _, group in self._groups do
		setAlpha(group, 1, true)
	end
	local function put(object: Instance?, values: { [string]: any }?)
		if object == nil or values == nil then
			return
		end
		local target: any = object
		if values.Parent ~= nil and target.Parent ~= values.Parent then
			pcall(function()
				target.Parent = values.Parent
			end)
		end
		for property, value in values do
			if property ~= "Parent" then
				pcall(function()
					target[property] = value
				end)
			end
		end
	end
	for _, side in { self._left, self._right } do
		put(side.Fill, side.FillHome)
		put(side.Marker, side.MarkerHome)
		put(side.Pill, { Position = side.PillHome })
		put(side.Value, { Size = side.ValueSize })
	end
	put(self._label, { Position = self._labelHome, Size = self._labelSize, Rotation = self._labelRotation })
	for _, dot in self._dots do
		put(dot.Object, { Position = dot.Home })
	end
	put(self._scores, { Position = self._scoresHome })
	put(self._bar, { Position = self._barHome })
	put(self._meter, { Position = self._meterHome })
	local splash = self._splash
	if splash ~= nil then
		put(splash, { Position = UDim2.new(splash.Position.X, self._splashY) })
	end
	for _, descendant in self._gui:GetDescendants() do
		if descendant.Parent ~= nil and descendant:GetAttribute(RUNTIME) == true then
			descendant:Destroy()
		end
	end
end
]==], 1 },
} })
local ready = {}
for _, p in PLAN do
	if p.Inst == nil then
		return "REFUSED (nothing landed): a script is missing"
	end
	local text = p.Inst.Source
	if sum(text) ~= p.Base then
		return string.format("REFUSED (nothing landed): %s live %d, expected base %d", p.Inst:GetFullName(), sum(text), p.Base)
	end
	for i, swap in p.Swaps do
		local count, from = 0, 1
		while true do
			local a, b = string.find(text, swap[1], from, true)
			if a == nil then
				break
			end
			count += 1
			from = b + 1
		end
		if count ~= swap[3] then
			return string.format("REFUSED (nothing landed): %s swap %d found %d times, expected %d", p.Inst:GetFullName(), i, count, swap[3])
		end
		local pieces, at = {}, 1
		while true do
			local a, b = string.find(text, swap[1], at, true)
			if a == nil then
				break
			end
			table.insert(pieces, string.sub(text, at, a - 1))
			table.insert(pieces, swap[2])
			at = b + 1
		end
		table.insert(pieces, string.sub(text, at))
		text = table.concat(pieces)
	end
	if sum(text) ~= p.After then
		return string.format("REFUSED (nothing landed): %s draft %d, predicted %d", p.Inst:GetFullName(), sum(text), p.After)
	end
	local fn, cerr = loadstring(text, "=" .. p.Inst.Name)
	if fn == nil then
		return "REFUSED (nothing landed): " .. p.Inst:GetFullName() .. " does not compile: " .. tostring(cerr)
	end
	table.insert(ready, { Inst = p.Inst, Text = text, P = p })
end
local rollback = game.ServerStorage.AuditRollback.Hud
local copies = {}
for _, r in ready do
	local full = r.Inst:GetFullName()
	for _, c in rollback:GetChildren() do
		if c:GetAttribute("Path") == full then
			copies[r] = c
		end
	end
	if copies[r] ~= nil and copies[r]:GetAttribute("AfterSum") ~= r.P.Base then
		return string.format("REFUSED (nothing landed): %s copy AfterSum %s, expected %d", full, tostring(copies[r]:GetAttribute("AfterSum")), r.P.Base)
	end
end
local NEW = { Name = "UiRestore", Parent = game.StarterPlayer.StarterPlayerScripts.Client.UI, Sum = 3068645382, Text = [==[--!strict
--[[
	UiRestore — (2026-11-14, audit client_ui_hud#10; DECISIONS_OVERNIGHT Round 8) a screen binder's teardown helper, so a
	later bind on the same ScreenGui reads the template as authored (no second set of rows, nothing faded or moved).

	  local snap = UiRestore.capture(gui)        -- the first thing in the bind, before it changes anything
	  ...bind...
	  UiRestore.markNew(snap, RUNTIME)           -- what the bind made (its helpers' parts too) carries the binder's mark
	  ...the screen's life...
	  UiRestore.restore(snap, RUNTIME)           -- in Destroy

	restore() (1) destroys the descendants carrying the mark, (2) puts every captured instance back under its captured
	parent with its captured name (a part the bind lifted out or moved comes home), and (3) writes back the captured look
	and layout (place, size, anchor, rotation, z, visibility, colours, transparencies, texts, images, strokes, scales,
	gradients). An instance destroyed since is skipped; nothing else under the gui is touched (another module's parts stay).
	markNew() marks only what appeared since the capture: call it before anything else can add to the gui.
]]

local UiRestore = {}

local GUI = { "Name", "Position", "Size", "AnchorPoint", "Rotation", "ZIndex", "Visible", "BackgroundColor3", "BackgroundTransparency" }
local TEXT = { "Text", "TextColor3", "TextTransparency", "TextStrokeTransparency", "TextStrokeColor3", "TextSize", "TextXAlignment", "TextYAlignment" }
local IMAGE = { "Image", "ImageColor3", "ImageTransparency", "ImageRectOffset", "ImageRectSize" }
local OTHER: { [string]: { string } } = {
	UIStroke = { "Name", "Color", "Transparency", "Thickness", "Enabled" },
	UIScale = { "Name", "Scale" },
	UIGradient = { "Name", "Enabled", "Offset", "Rotation", "Color", "Transparency" },
	UIAspectRatioConstraint = { "Name", "AspectRatio" },
	UICorner = { "Name", "CornerRadius" },
	UIPadding = { "Name", "PaddingTop", "PaddingBottom", "PaddingLeft", "PaddingRight" },
}

export type Entry = { Instance: Instance, Parent: Instance?, Values: { [string]: any } }
export type Snapshot = { Root: Instance, Entries: { Entry }, Known: { [Instance]: boolean } }

local function propertiesOf(instance: Instance): { { string } }?
	if instance:IsA("GuiObject") then
		local lists = { GUI }
		if instance:IsA("TextLabel") or instance:IsA("TextButton") or instance:IsA("TextBox") then
			table.insert(lists, TEXT)
		elseif instance:IsA("ImageLabel") or instance:IsA("ImageButton") then
			table.insert(lists, IMAGE)
		elseif instance:IsA("CanvasGroup") then
			table.insert(lists, { "GroupTransparency", "GroupColor3" })
		end
		return lists
	end
	local other = OTHER[instance.ClassName]
	return if other ~= nil then { other } else { { "Name" } }
end

-- Records the instances under root (and root itself), their parents and their look and layout.
function UiRestore.capture(root: Instance): Snapshot
	local entries: { Entry } = {}
	local known: { [Instance]: boolean } = {}
	local all = root:GetDescendants()
	table.insert(all, 1, root)
	for _, instance in all do
		known[instance] = true
		local values: { [string]: any } = {}
		local lists = propertiesOf(instance)
		if lists ~= nil then
			local target: any = instance
			for _, list in lists do
				for _, property in list do
					values[property] = target[property]
				end
			end
		end
		table.insert(entries, { Instance = instance, Parent = instance.Parent, Values = values })
	end
	return { Root = root, Entries = entries, Known = known }
end

-- Marks (attribute = true) every instance under the snapshot's root that was not there at the capture.
function UiRestore.markNew(snapshot: Snapshot, attribute: string): number
	local count = 0
	for _, instance in snapshot.Root:GetDescendants() do
		if not snapshot.Known[instance] then
			instance:SetAttribute(attribute, true)
			count += 1
		end
	end
	return count
end

-- Destroys the marked instances, then puts the captured ones back (parent and name first, then the values).
function UiRestore.restore(snapshot: Snapshot, attribute: string?)
	if attribute ~= nil then
		for _, instance in snapshot.Root:GetDescendants() do
			if instance.Parent ~= nil and instance:GetAttribute(attribute) == true then
				instance:Destroy()
			end
		end
	end
	for _, entry in snapshot.Entries do
		local instance = entry.Instance
		if instance ~= snapshot.Root and instance.Parent ~= entry.Parent and entry.Parent ~= nil then
			pcall(function()
				instance.Parent = entry.Parent
			end)
		end
	end
	for _, entry in snapshot.Entries do
		local target: any = entry.Instance
		for property, value in entry.Values do
			if target[property] ~= value then
				pcall(function()
					target[property] = value
				end)
			end
		end
	end
end

return UiRestore
]==] }
local fnNew, cerrNew = loadstring(NEW.Text, "=" .. NEW.Name)
if fnNew == nil then
	return "REFUSED (nothing landed): new module " .. NEW.Name .. " does not compile: " .. tostring(cerrNew)
end
if sum(NEW.Text) ~= NEW.Sum then
	return "REFUSED (nothing landed): new module text checksum"
end
local existingNew = NEW.Parent:FindFirstChild(NEW.Name)
if existingNew ~= nil and sum(existingNew.Source) ~= NEW.Sum then
	return "REFUSED (nothing landed): " .. NEW.Name .. " exists with other text"
end
local out = {}
do
	local m = NEW.Parent:FindFirstChild(NEW.Name)
	if m == nil then
		m = Instance.new("ModuleScript")
		m.Name = NEW.Name
		m.Parent = NEW.Parent
		local text = NEW.Text
		SES:UpdateSourceAsync(m, function()
			return text
		end)
	end
	table.insert(out, string.format("NEW %s %d%s", m:GetFullName(), sum(m.Source), if sum(m.Source) == NEW.Sum then "" else " MISMATCH"))
end

for _, r in ready do
	local copy = copies[r]
	if copy == nil then
		copy = Instance.new("ModuleScript")
		copy.Name = r.Inst.Name .. "_before"
		copy.Archivable = true
		copy.Source = r.Inst.Source
		copy:SetAttribute("Path", r.Inst:GetFullName())
		copy:SetAttribute("BeforeSum", sum(r.Inst.Source))
		copy.Parent = rollback
	end
	local text = r.Text
	SES:UpdateSourceAsync(r.Inst, function()
		return text
	end)
	local now = sum(r.Inst.Source)
	copy:SetAttribute("AfterSum", now)
	table.insert(out, string.format("LIVE %s %d -> %d%s", r.Inst.Name, r.P.Base, now, if now == r.P.After then "" else " MISMATCH"))
end
local DevTools = game.ServerStorage.DevTools
DevTools:SetAttribute("HudR8A", "running")
task.delay(0.2, function()
	local lines = {}
	for _, filter in { "Hud/HudScreens > ", "Hud/ResultsBoard > ", "Hud/ResultsColumns > ", "Hud/ResultsTimeline > ", "Hud/RoundEnd > ", "MatchEnd/JudgingMeterScreen > ", "MatchEnd/MatchEndShow > ", "MatchEnd/MatchEndShowcase > ", "MatchEnd/RoundEndShow > ", "Hud/HudRedesignCallouts > ", "Audit/Hud/HudLifecycle > ", "Audit/Hud/LeaveTiming > ", "Hud/DeathLeave > " } do
		local ok, run = pcall(function()
			return loadstring(DevTools.FreshRequire.Source)().new():Require(DevTools.TestRunner).RunDetailed({ Filter = filter })
		end)
		if not ok then
			table.insert(lines, filter .. "ERROR " .. string.sub(tostring(run), 1, 400))
		else
			table.insert(lines, filter .. (string.match(tostring(run.Report), "^[^\n]*") or "?"))
			for i, f in run.Failures do
				if i > 10 then
					break
				end
				table.insert(lines, "  FAIL " .. string.sub(string.gsub(tostring(f.Name) .. " :: " .. tostring(f.Message), "\n", " | "), 1, 360))
			end
		end
		task.wait()
	end
	DevTools:SetAttribute("HudR8A", table.concat(lines, "\n"))
end)
return table.concat(out, "\n") .. string.format("\ncopies now %d; runs in 0.2 s", #rollback:GetChildren())
