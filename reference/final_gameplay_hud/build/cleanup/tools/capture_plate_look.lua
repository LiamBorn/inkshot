-- HUD cleanup (read-only): the parked plate row's WeaponName look + px size, captured with GameplayHUDCards.spec's own
-- LOOK / show / lookOf (verbatim, spec lines 407-467) before Drafts.GameplayHUDScreen_TrythisPlates is deleted.
local Http = game:GetService("HttpService")
local DevTools = game:GetService("ServerStorage").DevTools
local Controllers = game:GetService("StarterPlayer").StarterPlayerScripts.Client.Controllers
local function find(root: Instance?, path: string): any
	local node = root
	for _, name in string.split(path, ".") do
		if node == nil then
			return nil
		end
		node = node:FindFirstChild(name)
	end
	return node
end
local LOOK: { [string]: { string } } = {
	GuiObject = { "AnchorPoint", "Position", "Size", "Rotation", "ZIndex", "BackgroundTransparency", "BackgroundColor3", "ClipsDescendants" },
	ImageLabel = { "Image", "ImageColor3", "ImageTransparency", "ImageRectOffset", "ImageRectSize", "ScaleType", "SliceCenter", "SliceScale", "ResampleMode" },
	TextLabel = { "FontFace", "TextSize", "TextScaled", "TextColor3", "TextTransparency", "TextXAlignment", "TextYAlignment", "TextStrokeTransparency", "TextStrokeColor3", "TextWrapped", "LineHeight" },
	UIStroke = { "Color", "Thickness", "Transparency", "ApplyStrokeMode", "LineJoinMode", "Enabled" },
	UIGradient = { "Color", "Transparency", "Rotation", "Offset", "Enabled" },
	UITextSizeConstraint = { "MaxTextSize", "MinTextSize" },
	UIAspectRatioConstraint = { "AspectRatio", "AspectType", "DominantAxis" },
}
local function show(value: any): string
	local kind = typeof(value)
	if kind == "number" then
		return string.format("%.4f", value)
	elseif kind == "Color3" then
		return value:ToHex()
	elseif kind == "UDim2" then
		return string.format("%.4f,%.1f,%.4f,%.1f", value.X.Scale, value.X.Offset, value.Y.Scale, value.Y.Offset)
	elseif kind == "Vector2" then
		return string.format("%.4f,%.4f", value.X, value.Y)
	elseif kind == "Rect" then
		return string.format("%.2f,%.2f,%.2f,%.2f", value.Min.X, value.Min.Y, value.Max.X, value.Max.Y)
	elseif kind == "ColorSequence" then
		local parts = {}
		for _, k in value.Keypoints do
			table.insert(parts, string.format("%.3f:%s", k.Time, k.Value:ToHex()))
		end
		return table.concat(parts, " ")
	elseif kind == "NumberSequence" then
		local parts = {}
		for _, k in value.Keypoints do
			table.insert(parts, string.format("%.3f:%.4f", k.Time, k.Value))
		end
		return table.concat(parts, " ")
	end
	return tostring(value)
end
-- every descendant of `root` as "path Class prop=value" lines, in path order
local function lookOf(root: Instance): { string }
	local lines = {}
	local base = #root:GetFullName() + 2
	for _, d in root:GetDescendants() do
		local path = string.sub(d:GetFullName(), base)
		for class, props in LOOK do
			if d:IsA(class) then
				for _, prop in props do
					local ok, value = pcall(function()
						return (d :: any)[prop]
					end)
					if ok then
						table.insert(lines, path .. " " .. d.ClassName .. " " .. prop .. "=" .. show(value))
					end
				end
			end
		end
		if not d:IsA("GuiObject") and LOOK[d.ClassName] == nil then
			table.insert(lines, path .. " " .. d.ClassName)
		end
	end
	table.sort(lines)
	return lines
end

local FreshRequire = loadstring(DevTools.FreshRequire.Source)()
local HudGeometry = FreshRequire.new():Require(Controllers.MobileController.HudGeometry) :: any
local out = {}
for _, entry in { { "plates", game.StarterGui.UI.Drafts:FindFirstChild("GameplayHUDScreen_TrythisPlates") }, { "live", game.StarterGui.UI:FindFirstChild("GameplayHUDScreen") } } do
	local name = find(entry[2], "Screen.GunSlots.WeaponName") :: GuiObject
	local _, size = HudGeometry.solve(name, Vector2.new(1920, 1080))
	out[entry[1]] = { Look = lookOf(name), SizeX = size.X, SizeY = size.Y }
end
local body = Http:JSONEncode(out)
Http:PostAsync("http://127.0.0.1:8897/save?dir=specs&name=plate_name_look.json", body, Enum.HttpContentType.TextPlain)
return string.format("plates %d lines, live %d lines, sizes %.3f x %.3f / %.3f x %.3f, %d bytes", #out.plates.Look, #out.live.Look, out.plates.SizeX, out.plates.SizeY, out.live.SizeX, out.live.SizeY, #body)
