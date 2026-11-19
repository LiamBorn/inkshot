-- shop2-import fix 2: ShopPageLayout.spec round trip compares the drawn size (Size x BigText) and names what changed
local SES = game:GetService("ScriptEditorService")
local function sum(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return h end
local function hunk(src, old, new)
	local i, j = string.find(src, old, 1, true)
	assert(i and not string.find(src, old, j + 1, true), "hunk not found once: " .. string.sub(old, 1, 60))
	return string.sub(src, 1, i - 1) .. new .. string.sub(src, j + 1)
end
local target = game.ServerStorage.Tests.Shop["ShopPageLayout.spec"]
local cur = target.Source
assert(#cur == 27266 and sum(cur) == 2642327464, "spec changed: " .. #cur .. " " .. sum(cur))
local new = cur
new = hunk(new, [==[					if d.Parent ~= nil and d.Name ~= "Thumb" and (d.Parent ~= was.Parent or d.Position ~= was.Position or d.Size ~= was.Size or d.Visible ~= was.Visible) then
						table.insert(errs, (d:GetFullName():gsub("^.-Screen%.", "")))
]==], [==[					local why = if d.Parent ~= nil and d.Name ~= "Thumb" then diffOf(d, was) else nil
					if why ~= nil then
						table.insert(errs, why)
]==])
new = hunk(new, [==[						if d.Parent ~= was.Parent or d.Position ~= was.Position or d.Size ~= was.Size or d.Visible ~= was.Visible then
							table.insert(errs, (d:GetFullName():gsub("^.-Screen%.", "")))
]==], [==[						local why = diffOf(d, was)
						if why ~= nil then
							table.insert(errs, why)
]==])
new = hunk(new, [==[	return if type(v) == "number" then v else default
]==], [==[	return if type(v) == "number" then v else default
end

-- what differs from the snapshot (the round trip's messages): parent / box / visibility, plus the BaseSize attribute
-- (UiScale's FitLine box) and a BigText scale, which explain a text label's box
local function diffOf(d: GuiObject, was: any): string?
	local parts = {}
	if d.Parent ~= was.Parent then
		table.insert(parts, "Parent " .. (if was.Parent then was.Parent.Name else "nil") .. " -> " .. (if d.Parent then d.Parent.Name else "nil"))
	end
	if d.Position ~= was.Position then
		table.insert(parts, "Position " .. tostring(was.Position) .. " -> " .. tostring(d.Position))
	end
	if not sameSize(drawnSize(d), was.Drawn) then
		table.insert(parts, "Size " .. tostring(was.Size) .. " -> " .. tostring(d.Size) .. " (drawn " .. tostring(was.Drawn) .. " -> " .. tostring(drawnSize(d)) .. ")")
	end
	if d.Visible ~= was.Visible then
		table.insert(parts, "Visible " .. tostring(was.Visible) .. " -> " .. tostring(d.Visible))
	end
	if #parts == 0 then
		return nil
	end
	table.insert(parts, "BaseSize " .. tostring(was.BaseSize) .. " -> " .. tostring(d:GetAttribute("BaseSize")))
	local big = d:FindFirstChild("BigText")
	if big ~= nil and big:IsA("UIScale") then
		table.insert(parts, "BigText " .. big.Scale)
	end
	return (d:GetFullName():gsub("^.-Screen%.", "")) .. ": " .. table.concat(parts, ", ")
]==])
new = hunk(new, [==[			before[d] = { Parent = d.Parent, Position = d.Position, Size = d.Size, ZIndex = d.ZIndex, Visible = d.Visible }
]==], [==[			before[d] = { Parent = d.Parent, Position = d.Position, Size = d.Size, ZIndex = d.ZIndex, Visible = d.Visible, BaseSize = d:GetAttribute("BaseSize"), Drawn = drawnSize(d) }
]==])
new = hunk(new, [==[local SECTIONS = { "Featured", "DailyDeals", "CratesBoosts", "GemPacks", "CoinPacks" }
]==], [==[local SECTIONS = { "Featured", "DailyDeals", "CratesBoosts", "GemPacks", "CoinPacks" }

-- the box a part draws: its Size, times its "BigText" UIScale when UiScale.FitLine drew a tall FitLine label at 100 px
-- and scaled it up (Size = BaseSize / scale then). Whether FitLine does that depends on the parent's on-screen height at
-- that moment (the Studio window, a reparent not laid out yet), so the round trip compares what is drawn, not Size.
local function drawnSize(d: GuiObject): UDim2
	local big = d:FindFirstChild("BigText")
	local k = if big ~= nil and big:IsA("UIScale") then big.Scale else 1
	local z = d.Size
	return UDim2.new(z.X.Scale * k, z.X.Offset * k, z.Y.Scale * k, z.Y.Offset * k)
end

local function sameSize(a: UDim2, b: UDim2): boolean
	return math.abs(a.X.Scale - b.X.Scale) < 1e-5 and math.abs(a.Y.Scale - b.Y.Scale) < 1e-5
		and math.abs(a.X.Offset - b.X.Offset) < 1e-3 and math.abs(a.Y.Offset - b.Y.Offset) < 1e-3
end
]==])
assert(#new == 29311 and sum(new) == 4273278697, "result " .. #new .. " " .. sum(new))
assert(loadstring(new), "does not compile")
SES:UpdateSourceAsync(target, function() return new end)
local got = target.Source
return "ShopPageLayout.spec " .. #got .. " " .. sum(got)
