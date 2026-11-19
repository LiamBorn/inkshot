-- shop2-import diag (04:1xZ): ShopPageLayout.spec round-trip messages name what changed (checked hunks)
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
new = hunk(new, [==[			before[d] = { Parent = d.Parent, Position = d.Position, Size = d.Size, ZIndex = d.ZIndex, Visible = d.Visible }
]==], [==[			before[d] = { Parent = d.Parent, Position = d.Position, Size = d.Size, ZIndex = d.ZIndex, Visible = d.Visible, BaseSize = d:GetAttribute("BaseSize") }
]==])
new = hunk(new, [==[local function settle(L: any)
]==], [==[-- what differs from the snapshot (the round trip's messages): parent / box / visibility, plus the BaseSize attribute
-- (UiScale's FitLine box) and a BigText scale, which explain a text label's box
local function diffOf(d: GuiObject, was: any): string?
	local parts = {}
	if d.Parent ~= was.Parent then
		table.insert(parts, "Parent " .. (if was.Parent then was.Parent.Name else "nil") .. " -> " .. (if d.Parent then d.Parent.Name else "nil"))
	end
	if d.Position ~= was.Position then
		table.insert(parts, "Position " .. tostring(was.Position) .. " -> " .. tostring(d.Position))
	end
	if d.Size ~= was.Size then
		table.insert(parts, "Size " .. tostring(was.Size) .. " -> " .. tostring(d.Size))
	end
	if d.Visible ~= was.Visible then
		table.insert(parts, "Visible " .. tostring(was.Visible) .. " -> " .. tostring(d.Visible))
	end
	if #parts == 0 then
		return nil
	end
	table.insert(parts, "BaseSize " .. tostring(was.BaseSize) .. " -> " .. tostring(d:GetAttribute("BaseSize")))
	if d:FindFirstChild("BigText") ~= nil then
		table.insert(parts, "BigText")
	end
	return (d:GetFullName():gsub("^.-Screen%.", "")) .. ": " .. table.concat(parts, ", ")
end

local function settle(L: any)
]==])
new = hunk(new, [==[						if d.Parent ~= was.Parent or d.Position ~= was.Position or d.Size ~= was.Size or d.Visible ~= was.Visible then
							table.insert(errs, (d:GetFullName():gsub("^.-Screen%.", "")))
						end
]==], [==[						local why = diffOf(d, was)
						if why ~= nil then
							table.insert(errs, why)
						end
]==])
new = hunk(new, [==[					if d.Parent ~= nil and d.Name ~= "Thumb" and (d.Parent ~= was.Parent or d.Position ~= was.Position or d.Size ~= was.Size or d.Visible ~= was.Visible) then
						table.insert(errs, (d:GetFullName():gsub("^.-Screen%.", "")))
					end
]==], [==[					local why = if d.Parent ~= nil and d.Name ~= "Thumb" then diffOf(d, was) else nil
					if why ~= nil then
						table.insert(errs, why)
					end
]==])
assert(#new == 28277 and sum(new) == 1182086095, "result " .. #new .. " " .. sum(new))
assert(loadstring(new), "does not compile")
SES:UpdateSourceAsync(target, function() return new end)
local got = target.Source
return "ShopPageLayout.spec " .. #got .. " " .. sum(got)
