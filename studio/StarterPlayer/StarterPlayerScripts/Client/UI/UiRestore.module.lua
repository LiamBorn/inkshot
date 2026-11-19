--!strict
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

-- Puts the captured instances back under their parents first (a template part a bind lifted into a part it made comes
-- out before that part goes), then destroys the marked ones, then writes the values back.
function UiRestore.restore(snapshot: Snapshot, attribute: string?)
	for _, entry in snapshot.Entries do
		local instance = entry.Instance
		if instance ~= snapshot.Root and instance.Parent ~= entry.Parent and entry.Parent ~= nil then
			pcall(function()
				instance.Parent = entry.Parent
			end)
		end
	end
	if attribute ~= nil then
		for _, instance in snapshot.Root:GetDescendants() do
			if instance.Parent ~= nil and instance:GetAttribute(attribute) == true then
				instance:Destroy()
			end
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
