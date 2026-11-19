--!strict
--[[
	CrosshairPreview (2026-10-15, InkShot Settings: reference/settings_inkshot/build/crosshair/CHANGES.md) — the live
	crosshair in the Settings panel's info box (Figma InkShotSettings2, "Preview" 885:591). It draws the REAL match rig
	(CrosshairRig, the same code path), idle and centred in any Frame: no bloom, no hostile red, no tilt, no gauge. It
	works in a match, in the lobby (no character) and in Edit-mode previews (no SettingsController there: the defaults,
	or the values given to Apply).

	  local preview = CrosshairPreview.new(frame, { Style = "Rifle" })
	  preview:Apply({ CrosshairDot = 5 })  -- on every slider change: only the keys given change (the others keep theirs);
	                                       -- Apply() re-reads every Crosshair* value from the settings source
	  preview:Pop()                        -- x1.25 -> 1 over 0.18 s (a UIScale on its own holder)
	  preview:SetStyle("Sniper")           -- another class (Rifle / SMG / Sniper / Explosive / Shotgun / Pistol)
	  preview:Destroy()

	(2026-10-28, old HUD cleanup stage 1: reference/final_gameplay_hud/build/cleanup) The look is the match's: the holder
	carries the CrosshairStyle of the live HUD template's crosshair box (GameplayHUDScreen.Screen.Crosshair in
	ScreenCloner.FindTemplates: ReplicatedStorage.UITemplates in a running client, StarterGui.UI in Edit), read once at
	new, so the rig decides exactly as it does in the match, its NewStyle kill switch included. "New" (the FinalV2
	template) draws NewCrossHair; anything else draws the per-class rig ("Classic" too: its old reticle is a template
	picture the rig can't draw, and the Crosshair settings never reached it). No template, or no Crosshair box in it:
	"New", today's live look. opts.Templates reads another folder (specs).
	SetStyle on NewCrossHair: the class only moves the four lines to its rest spread (the Rest of
	CrosshairConfig.New.Classes: Pistol x0.85, SMG x1.1, Shotgun x1.3, the others x1); the rig starts over first, so the
	new spread is drawn at once.

	Size: the crosshair draws at match size. The rig's 200-px design box is 200 / 269.76 of the frame's height (the Figma
	Preview box is 395.52 x 269.76 design px; the HUD's Crosshair box is 200 x 200 of the same 1920 x 1080 design). For
	another frame pass opts.DesignHeight (its height in design px); opts.Scale multiplies on top. The frame's layout
	height is its AbsoluteSize without its own and its ancestors' UIScales, so a panel scaled (or easing in) by a UIScale
	doesn't scale the crosshair twice.
	Settings: opts.Settings = a source with GetValue + Changed (nil = SettingsController in a running client; false =
	none: Apply only). The preview follows its Changed (a Crosshair* key) by itself.
	The rig's UseSettings switch (attribute on CrosshairRig) applies here too: off = today's fixed look.
	Owner: settings-crosshair session (2026-10-15).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")
local TweenService = game:GetService("TweenService")

local Keys = require(ReplicatedStorage.Shared.Types.Keys)

local CrosshairRig = require(script.Parent.CrosshairRig)
local ScreenCloner = require(script.Parent.Parent.Parent.Parent.UiScreens.ScreenCloner) -- (2026-10-28) the templates

local BOX = 200 -- the rig's design box (the HUD's Crosshair box, design px)
local DESIGN_HEIGHT = 269.76 -- the Figma Preview box's height (885:591), design px
local POP_SCALE = 1.25
local POP_TIME = 0.18
local STYLES = { "Rifle", "SMG", "Sniper", "Explosive", "Shotgun", "Pistol" }
local FALLBACK_STYLE = "New" -- (2026-10-28) no template to read: the live look (the FinalV2 box's NewCrossHair)

export type Options = {
	Style: string?, -- the class drawn (default "Rifle")
	Settings: any?, -- a settings source (GetValue + Changed); nil = SettingsController in a running client; false = none
	DesignHeight: number?, -- the frame's height in HUD design px (default 269.76, the Figma Preview box)
	Scale: number?, -- x on top of the match size (default 1)
	ZIndex: number?, -- the holder's ZIndex (default the frame's + 1)
	Templates: Instance?, -- (2026-10-28) the templates folder to follow (default ScreenCloner.FindTemplates)
}

type PreviewData = {
	_frame: GuiObject,
	_holder: Frame,
	_pop: UIScale,
	_rig: any,
	_style: string,
	_crosshairStyle: string?, -- (2026-10-28) the match's CrosshairStyle the holder carries
	_fromTemplate: boolean, -- (2026-10-28) it came from a template's Crosshair box (false: FALLBACK_STYLE)
	_values: { [string]: any },
	_source: any,
	_designHeight: number,
	_scale: number,
	_tween: Tween?,
	_connections: { any },
	_destroyed: boolean,
}

local CrosshairPreview = {}
CrosshairPreview.__index = CrosshairPreview
CrosshairPreview.Styles = STYLES
CrosshairPreview.FallbackStyle = FALLBACK_STYLE

export type Preview = typeof(setmetatable({} :: PreviewData, CrosshairPreview))

local IS_SETTING: { [string]: boolean } = {}
for _, key in CrosshairRig.SettingKeys do
	IS_SETTING[key] = true
end

-- The product of the UIScales on `object` and its ancestors (AbsoluteSize includes them all).
function CrosshairPreview.uiScaleOf(object: Instance): number
	local product = 1
	local node: Instance? = object
	while node ~= nil and not node:IsA("LayerCollector") do
		for _, child in node:GetChildren() do
			if child:IsA("UIScale") then
				product *= child.Scale
			end
		end
		node = node.Parent
	end
	return product
end

-- The rig's box in layout px for a frame `layoutHeight` px tall that is `designHeight` design px tall (nil: no size yet).
function CrosshairPreview.boxFor(layoutHeight: number, designHeight: number?, scale: number?): number?
	local design = if type(designHeight) == "number" and designHeight > 0 then designHeight else DESIGN_HEIGHT
	if layoutHeight ~= layoutHeight or layoutHeight <= 0 then
		return nil
	end
	return BOX * layoutHeight / design * (if type(scale) == "number" and scale > 0 then scale else 1)
end

-- (2026-10-28, old HUD cleanup stage 1) The CrosshairStyle of the match's crosshair box: the attribute of
-- GameplayHUDScreen.Screen.Crosshair in `templates` (nil when the box has none, as the match reads it), and true; or
-- FALLBACK_STYLE and false when there is no such box.
function CrosshairPreview.matchStyle(templates: Instance?): (string?, boolean)
	local gui = if templates ~= nil then templates:FindFirstChild(Keys.UiScreens.GameplayHUDScreen) else nil
	local screen = if gui ~= nil then gui:FindFirstChild("Screen") else nil
	local box = if screen ~= nil then screen:FindFirstChild("Crosshair") else nil
	if box == nil then
		return FALLBACK_STYLE, false
	end
	local style = box:GetAttribute("CrosshairStyle")
	if type(style) ~= "string" then
		return nil, true
	end
	return style, true
end

-- Merges the source's Crosshair* values into `into` (CrosshairRig.readSettings: its GetValue per key).
local function readSource(source: any, into: { [string]: any })
	for key, value in CrosshairRig.readSettings(source) do
		into[key] = value
	end
end

local function styleOf(name: any): string
	return if type(name) == "string" and table.find(STYLES, name) ~= nil then name else "Rifle"
end

function CrosshairPreview.new(frame: GuiObject, opts: Options?): Preview
	local options: Options = opts or {}
	local zIndex, designHeight, scale = options.ZIndex, options.DesignHeight, options.Scale
	-- (2026-10-28) the match's look: the live template's Crosshair CrosshairStyle, set before the rig is built
	local templates = if options.Templates ~= nil then options.Templates else ScreenCloner.FindTemplates(ReplicatedStorage, StarterGui)
	local crosshairStyle, fromTemplate = CrosshairPreview.matchStyle(templates)
	local holder = Instance.new("Frame")
	holder.Name = "CrosshairPreview"
	holder.Archivable = false
	holder.BackgroundTransparency = 1
	holder.BorderSizePixel = 0
	holder.AnchorPoint = Vector2.new(0.5, 0.5)
	holder.Position = UDim2.fromScale(0.5, 0.5)
	holder.Size = UDim2.fromScale(1, 1)
	holder.ZIndex = if type(zIndex) == "number" then zIndex else frame.ZIndex + 1
	holder.Active = false
	holder:SetAttribute("CrosshairStyle", crosshairStyle)
	local pop = Instance.new("UIScale")
	pop.Name = "PreviewPop"
	pop.Parent = holder
	holder.Parent = frame
	local source: any = options.Settings
	if source == nil then
		source = CrosshairRig.liveSettings()
	end
	local data: PreviewData = {
		_frame = frame,
		_holder = holder,
		_pop = pop,
		_rig = CrosshairRig.new(holder, { Settings = false }),
		_style = styleOf(options.Style),
		_crosshairStyle = crosshairStyle,
		_fromTemplate = fromTemplate,
		_values = {},
		_source = if type(source) == "table" then source else nil,
		_designHeight = if type(designHeight) == "number" and designHeight > 0 then designHeight else DESIGN_HEIGHT,
		_scale = if type(scale) == "number" and scale > 0 then scale else 1,
		_tween = nil,
		_connections = {},
		_destroyed = false,
	}
	local self: Preview = setmetatable(data, CrosshairPreview) :: any
	local settings = self._source
	if settings ~= nil then
		readSource(settings, self._values)
		local changed = settings.Changed
		if type(changed) == "table" or typeof(changed) == "RBXScriptSignal" then
			local ok, connection = pcall(function(): any
				return changed:Connect(function(key: any, value: any)
					if type(key) == "string" and IS_SETTING[key] == true and not self._destroyed then
						self:Apply({ [key] = value })
					end
				end)
			end)
			if ok then
				table.insert(self._connections, connection)
			end
		end
	end
	-- a resized frame (the panel's layout, a phone rotation, a UIScale ease) redraws at the new size
	table.insert(self._connections, frame:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		self:Render()
	end))
	self._rig:ApplySettings(self._values)
	self:_idle()
	return self
end

-- One idle Step: the class only (no weapon, spread, charge, tilt, reload or swing-in).
function CrosshairPreview._idle(self: Preview)
	self._rig:Step(os.clock(), 0, {
		Style = self._style,
		Spread = 0,
		Charge = 0,
		Zoom = 0,
		Hostile = false,
		Squid = false,
		Swim = 0,
		Lateral = 0,
		Reloading = false,
		Reduced = true,
	})
	self:Render()
end

-- Draws the rig at the frame's current size (cheap: only changed properties are written).
function CrosshairPreview.Render(self: Preview)
	if self._destroyed then
		return
	end
	local frame = self._frame
	local scale = CrosshairPreview.uiScaleOf(frame)
	local layoutHeight = if scale > 1e-3 then frame.AbsoluteSize.Y / scale else 0
	self._rig:SetBoxSize(CrosshairPreview.boxFor(layoutHeight, self._designHeight, self._scale))
	self._rig:Render(os.clock(), false)
end

-- Redraws with these Crosshair* values (only the keys given change); nil re-reads them all from the settings source.
function CrosshairPreview.Apply(self: Preview, values: { [string]: any }?)
	if self._destroyed then
		return
	end
	if values == nil then
		if self._source ~= nil then
			readSource(self._source, self._values)
		end
	else
		for key, value in values do
			if IS_SETTING[key] == true then
				self._values[key] = value
			end
		end
	end
	self._rig:ApplySettings(self._values)
	self:Render()
end

-- The change pop: x1.25 -> 1 over 0.18 s.
function CrosshairPreview.Pop(self: Preview)
	if self._destroyed then
		return
	end
	if self._tween ~= nil then
		self._tween:Cancel()
	end
	self._pop.Scale = POP_SCALE
	local tween = TweenService:Create(self._pop, TweenInfo.new(POP_TIME, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Scale = 1 })
	self._tween = tween
	tween:Play()
end

-- Another class, drawn idle at once. (2026-10-28) The rig starts over first: NewCrossHair eases its lines to a new
-- class's rest over frames the preview never draws, Reset makes the next frame take it at once (the per-class rig draws
-- it at once either way).
function CrosshairPreview.SetStyle(self: Preview, style: string)
	local name = styleOf(style)
	if name == self._style or self._destroyed then
		return
	end
	self._style = name
	self._rig:Reset()
	self:_idle()
end

-- The rig's Inspect() plus the values drawn, the holder, the pop's scale and (2026-10-28) the CrosshairStyle followed.
function CrosshairPreview.Inspect(self: Preview): { [string]: any }
	local view = self._rig:Inspect()
	view.Values = table.clone(self._values)
	view.Holder = self._holder
	view.Pop = self._pop.Scale
	view.CrosshairStyle = self._crosshairStyle
	view.FromTemplate = self._fromTemplate
	return view
end

function CrosshairPreview.Destroy(self: Preview)
	if self._destroyed then
		return
	end
	self._destroyed = true
	for _, connection in self._connections do
		pcall(function()
			connection:Disconnect()
		end)
	end
	table.clear(self._connections)
	if self._tween ~= nil then
		self._tween:Cancel()
		self._tween = nil
	end
	self._rig:Destroy()
	self._holder:Destroy()
end

return CrosshairPreview
