local function cs(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return h end
local module = game.StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.MatchHud.Screens.CombatTextScreen
local live = module.Source
assert(#live == 102156 and cs(live) == 1293118163, "live CombatTextScreen changed: " .. #live .. " " .. cs(live))
local text = live
for i, h in ipairs(HUNKS) do
	local a = string.find(text, h[1], 1, true)
	assert(a, "hunk " .. i .. " not found")
	assert(string.find(text, h[1], a + 1, true) == nil, "hunk " .. i .. " found twice")
	text = string.sub(text, 1, a - 1) .. h[2] .. string.sub(text, a + #h[1])
end
local fn, err = loadstring(text, "=CombatTextScreen(draft)")
_G.DmgD = _G.DmgD or {}
_G.DmgD.Draft = text
return "draft " .. #text .. " " .. cs(text) .. " compile " .. tostring(fn ~= nil) .. " " .. tostring(err)
