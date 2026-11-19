-- dump_tree.lua (lhp-matchbar, 2026-11-02): an exact, property-level copy of a GUI tree as JSON, POSTed to the
-- build server (serve.py: /save?dir=<dir>&name=<name>). Returns "<name> <bytes> <checksum> (<n> instances)".
-- Usage (Edit): local dump = loadstring(<this source>)(); return dump(root, "MatchmakingScreen_tree.json", "pull", 8741)
local Http = game:GetService("HttpService")

local function sum(s: string): number
	local h = 0
	for i = 1, #s do
		h = (h * 31 + string.byte(s, i)) % 4294967296
	end
	return h
end

local function round(x: number): number
	return math.floor(x * 10000 + 0.5) / 10000
end

local function enc(v: any): any
	local t = typeof(v)
	if t == "number" then
		return round(v)
	elseif t == "string" or t == "boolean" then
		return v
	elseif t == "UDim2" then
		return { round(v.X.Scale), v.X.Offset, round(v.Y.Scale), v.Y.Offset }
	elseif t == "UDim" then
		return { round(v.Scale), v.Offset }
	elseif t == "Vector2" then
		return { round(v.X), round(v.Y) }
	elseif t == "Color3" then
		return v:ToHex()
	elseif t == "Rect" then
		return { round(v.Min.X), round(v.Min.Y), round(v.Max.X), round(v.Max.Y) }
	elseif t == "EnumItem" then
		return tostring(v)
	elseif t == "Font" then
		return { v.Family, tostring(v.Weight), tostring(v.Style) }
	elseif t == "ColorSequence" then
		local out = {}
		for _, k in v.Keypoints do
			table.insert(out, { round(k.Time), k.Value:ToHex() })
		end
		return out
	elseif t == "NumberSequence" then
		local out = {}
		for _, k in v.Keypoints do
			table.insert(out, { round(k.Time), round(k.Value), round(k.Envelope) })
		end
		return out
	elseif t == "Instance" then
		return v:GetFullName()
	end
	return tostring(v)
end

local PROPS = {
	"Size", "Position", "AnchorPoint", "Rotation", "ZIndex", "Visible", "LayoutOrder", "ClipsDescendants", "Active",
	"Selectable", "AutoButtonColor", "AutomaticSize", "SizeConstraint",
	"BackgroundColor3", "BackgroundTransparency", "BorderSizePixel",
	"Image", "ImageColor3", "ImageTransparency", "ImageRectOffset", "ImageRectSize", "ScaleType", "SliceCenter",
	"SliceScale", "ResampleMode", "HoverImage", "PressedImage",
	"Text", "FontFace", "TextSize", "TextColor3", "TextTransparency", "TextStrokeTransparency", "TextScaled",
	"TextWrapped", "TextXAlignment", "TextYAlignment", "RichText", "LineHeight", "MaxVisibleGraphemes",
	-- ScreenGui
	"DisplayOrder", "IgnoreGuiInset", "ScreenInsets", "ZIndexBehavior", "ResetOnSpawn", "Enabled", "SafeAreaCompatibility",
	-- modifiers
	"Color", "Thickness", "Transparency", "ApplyStrokeMode", "LineJoinMode", "CornerRadius", "Offset", "Scale",
	"AspectRatio", "AspectType", "DominantAxis", "MaxTextSize", "MinTextSize", "MaxSize", "MinSize",
	-- CanvasGroup
	"GroupColor3", "GroupTransparency",
	-- UIShadow-like / misc
	"Spread", "BlurRadius",
}

return function(root: Instance, name: string, dir: string?, port: number?): string
	local list = {}
	local function walk(inst: Instance, depth: number)
		local rec: { [string]: any } = {
			Path = inst:GetFullName(),
			Class = inst.ClassName,
			Name = inst.Name,
			Depth = depth,
		}
		local props = {}
		for _, p in PROPS do
			local ok, v = pcall(function()
				return (inst :: any)[p]
			end)
			if ok and v ~= nil and typeof(v) ~= "Instance" and typeof(v) ~= "RBXScriptSignal" and typeof(v) ~= "function" then
				props[p] = enc(v)
			end
		end
		rec.Props = props
		local attrs = {}
		for k, v in inst:GetAttributes() do
			attrs[k] = enc(v)
		end
		if next(attrs) then
			rec.Attributes = attrs
		end
		if inst:IsA("LuaSourceContainer") then
			local src = (inst :: any).Source
			rec.Source = { Bytes = #src, Sum = sum(src) }
		end
		table.insert(list, rec)
		local kids = inst:GetChildren()
		table.sort(kids, function(a, b)
			if a.Name == b.Name then
				return a.ClassName < b.ClassName
			end
			return a.Name < b.Name
		end)
		for _, c in kids do
			walk(c, depth + 1)
		end
	end
	walk(root, 0)
	local json = Http:JSONEncode(list)
	local url = string.format("http://127.0.0.1:%d/save?dir=%s&name=%s", port or 8741, dir or "pull", Http:UrlEncode(name))
	local reply = Http:PostAsync(url, json, Enum.HttpContentType.TextPlain)
	assert(reply == "ok " .. #json, "server answered " .. tostring(reply))
	return string.format("%s %d %d (%d instances)", name, #json, sum(json), #list)
end
