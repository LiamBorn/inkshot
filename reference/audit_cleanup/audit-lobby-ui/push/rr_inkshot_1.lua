local SES = game:GetService("ScriptEditorService")
local function sum(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return h end
local function resolve(path) local segs = string.split(path, ".") local cur = game local i = 1 while i <= #segs do local found = nil for j = #segs, i, -1 do local child = cur:FindFirstChild(table.concat(segs, ".", i, j)) if child ~= nil then found = child i = j + 1 break end end if found == nil then return nil end cur = found end return cur end
local PATH = "StarterPlayer.StarterPlayerScripts.Client.Controllers.GamemodesController.GamemodesScreen"
local inst = resolve(PATH)
assert(inst ~= nil and inst:IsA("LuaSourceContainer"), "missing " .. PATH)
local src = inst.Source
if sum(src) ~= 285405956 or #src ~= 23643 then return "LIVE CHANGED " .. PATH .. " " .. sum(src) .. " " .. #src end
local H = {}
table.insert(H, { "\tlocal join: Card? = nil\n\tfor index, spec in Model.Cards do\n\t\tlocal button = need(screen, spec.Section .. \".\" .. spec.Name, \"GuiButton\") :: GuiButton\n", "\tlocal join: Card? = nil\n\t-- (2026-11-13, round 4, Remove Ranked) RankedConfig.Enabled = false: the Ranked card is hidden and not bound (gone,\n\t-- not greyed; the template keeps its place, so no other card moves); Destroy shows it again\n\tlocal rankedShown = type((Model :: any).rankedShown) ~= \"function\" or (Model :: any).rankedShown()\n\tlocal hiddenRanked: GuiButton? = nil\n\tfor index, spec in Model.Cards do\n\t\tlocal button = need(screen, spec.Section .. \".\" .. spec.Name, \"GuiButton\") :: GuiButton\n\t\tif spec.ModeId == \"Ranked\" and not rankedShown then\n\t\t\tbutton.Visible = false\n\t\t\thiddenRanked = button\n\t\t\tcontinue\n\t\tend\n" })
table.insert(H, { "\t\tspray:Destroy()\n\t\tring:Destroy()\n\t\tlayer:Destroy()\n", "\t\tspray:Destroy()\n\t\tring:Destroy()\n\t\tlayer:Destroy()\n\t\tif hiddenRanked ~= nil then -- (2026-11-13, round 4, Remove Ranked) the gui as it was\n\t\t\thiddenRanked.Visible = true\n\t\tend\n" })
for i, h in H do
	local a, b = string.find(src, h[1], 1, true)
	assert(a ~= nil, "hunk " .. i .. " not found")
	assert(string.find(src, h[1], b + 1, true) == nil, "hunk " .. i .. " not unique")
	src = string.sub(src, 1, a - 1) .. h[2] .. string.sub(src, b + 1)
end
if sum(src) ~= 54758107 or #src ~= 24241 then return "AFTER MISMATCH " .. sum(src) .. " " .. #src end
local fn, err = loadstring(src)
if fn == nil then return "COMPILE " .. tostring(err) end
if string.sub(src, 1, 9) ~= "--!strict" then return "NOT STRICT" end
SES:UpdateSourceAsync(inst, function() return src end)
local now = inst.Source
return string.format("%s 285405956 -> 54758107 live=%d bytes=%d", PATH, sum(now), #now)
