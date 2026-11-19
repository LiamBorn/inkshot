local m = game.ServerStorage.Tests.Lobby["LobbyHudPolished.spec"]
local function sum(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return #s .. " " .. h end
local old = m.Source
assert(sum(old) == "69998 2101357803", "spec changed: " .. sum(old))
local function splice(src, find, put)
	local i = string.find(src, find, 1, true)
	assert(i ~= nil and string.find(src, find, i + 1, true) == nil, "anchor not unique")
	return string.sub(src, 1, i - 1) .. put .. string.sub(src, i + #find)
end
local O0 = [==[motion: the opening stamps PLAY; hover turns the border lime and lifts the fill; a press]==]
local N0 = [==[motion: the opening stamps PLAY; hover keeps Figma's colours (PlayTint: lime); a press]==]
local O1 = [==[			t.expect(i.Play.Lime).toBeCloseTo(1, 1e-3)
			t.expect(sameColor(i.Play.Border, Motion.Play.Border)).toBe(true)
			t.expect(sameColor(i.Play.Fill, Motion.Play.Fill)).toBe(true)
]==]
local N1 = [==[			-- (2026-11-06, later) Figma's colours while hovered (white border, #141418 fill); gui PlayTint = true: the lime option
			t.expect(i.Play.Lime).toBeCloseTo(0, 1e-3)
			t.expect(sameColor(i.Play.Border, Color3.new(1, 1, 1))).toBe(true)
			t.expect(sameColor(i.Play.Fill, Color3.fromRGB(20, 20, 24))).toBe(true)
			gui:SetAttribute("PlayTint", true)
			run(binder, clock, 0.1)
			i = binder:Inspect()
			t.expect(i.Play.Lime).toBeCloseTo(1, 1e-3)
			t.expect(sameColor(i.Play.Border, Motion.Play.Border)).toBe(true)
			t.expect(sameColor(i.Play.Fill, Motion.Play.Fill)).toBe(true)
			gui:SetAttribute("PlayTint", nil)
]==]
local new = splice(old, O0, N0)
new = splice(new, O1, N1)
if sum(new) ~= "70436 1212131092" then return "MISMATCH " .. sum(new) end
m.Source = new
return "pushed " .. sum(m.Source)
