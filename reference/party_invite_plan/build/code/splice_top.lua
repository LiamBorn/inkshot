local function sum(src) local h = 0 for i = 1, #src do h = (h * 31 + string.byte(src, i)) % 4294967296 end return h end
local m = game.StarterPlayer.StarterPlayerScripts.Client.Controllers.PartyController.PartyInviteScreen
local src = m.Source
if #src ~= 45981 or sum(src) ~= 1762935114 then return "before mismatch " .. #src .. " " .. sum(src) end
local H = {
{ "\tlocal T = PartyInviteScreen.TopRow\n\tlocal sT = math.min(if phone then 1.3 else 1.1, (W - m - xL) / T.W)\n\tlocal top = { cx = xL + T.W * sT / 2, cy = m + T.H * sT / 2, w = T.W * sT, h = T.H * sT }\n\tlocal gy = m + T.H * sT + 6 * f", "\tlocal T = PartyInviteScreen.TopRow\n\t-- the top row runs from the grid's left edge to the screen's right margin: SEARCH and the tabs from the left, the X at\n\t-- the right edge (PLAN §6); SEARCH narrows first when the row is short\n\tlocal sT = if phone then 1.3 else 1.15\n\tlocal avail = W - m - xL\n\tlocal wl = avail / sT\n\tlocal sw = math.clamp(wl - (71 + 288 + 24 + 95.1), 200, 382.6)\n\tlocal top = { cx = xL + avail / 2, cy = m + T.H * sT / 2, w = avail, h = T.H * sT, LocalW = wl, Kids = {\n\t\tSearchBox = { cx = sw / 2, cy = 62.9, w = sw, h = 45.2 },\n\t\tTabs = { cx = sw + 71 + 144, cy = 62.2, w = 288, h = 44.6 },\n\t\tCloseBtn = { cx = wl - 95.1 / 2, cy = 43.3, w = 95.1, h = 86.7 },\n\t} }\n\tlocal gy = m + T.H * sT + 6 * f" },
{ "\tlocal closeBtn = need(\"Screen.Board.TopRow.CloseBtn\")\n\tlocal padGlyphs = find(\"Screen.Board.TopRow.PadGlyphs\")", "\tlocal closeBtn = need(\"Screen.Board.TopRow.CloseBtn\")\n\tlocal tabsFrame = need(\"Screen.Board.TopRow.Tabs\")\n\tlocal padGlyphs = find(\"Screen.Board.TopRow.PadGlyphs\")" },
{ "\t-- ------------------------------------------------------------------ devices and layouts (PLAN §6)\n\tlocal ar = board:FindFirstChildOfClass(\"UIAspectRatioConstraint\")\n\tlocal home: { [Instance]: { Position: UDim2, Size: UDim2 } } = {}\n\tfor _, inst in { party, topRow, grid, empty, squares, statusRoot } do\n\t\tif inst ~= nil then", "\t-- ------------------------------------------------------------------ devices and layouts (PLAN §6)\n\tlocal groups = {} -- M1's parts (filled below)\n\tlocal ar = board:FindFirstChildOfClass(\"UIAspectRatioConstraint\")\n\tlocal home: { [Instance]: { Position: UDim2, Size: UDim2 } } = {}\n\tfor _, inst in { party, topRow, grid, empty, squares, statusRoot, searchBox, tabsFrame, closeBtn } do\n\t\tif inst ~= nil then" },
{ "\t\t\trectOn(empty, g.Empty, g.W)\n\t\t\tif squares ~= nil then", "\t\t\trectOn(empty, g.Empty, g.W)\n\t\t\tfor kid, r in g.Top.Kids do\n\t\t\t\tlocal inst = topRow:FindFirstChild(kid)\n\t\t\t\tif inst ~= nil then\n\t\t\t\t\tinst.Position = UDim2.fromScale(r.cx / g.Top.LocalW, r.cy / PartyInviteScreen.TopRow.H)\n\t\t\t\t\tinst.Size = UDim2.fromScale(r.w / g.Top.LocalW, r.h / PartyInviteScreen.TopRow.H)\n\t\t\t\tend\n\t\t\tend\n\t\t\tif squares ~= nil then" },
{ "\t\t\tslotParts[i].DeviceKey = \"\"\n\t\tend", "\t\t\tslotParts[i].DeviceKey = \"\"\n\t\tend\n\t\tfor _, g in groups do -- the entrance slides to the parts' places in this layout\n\t\t\tif g.Inst == searchBox or g.Inst == closeBtn then\n\t\t\t\tg.Home = g.Inst.Position\n\t\t\tend\n\t\tend" },
{ "\t-- M1: the entrance once the screen is in view (times after the wipe's reveal)\n\tlocal groups = {}\n\tlocal function group(inst: GuiObject?, dx: number, dy: number, delay: number, seconds: number, popFrom: number?)", "\t-- M1: the entrance once the screen is in view (times after the wipe's reveal)\n\tlocal function group(inst: GuiObject?, dx: number, dy: number, delay: number, seconds: number, popFrom: number?)" },
}
for i, pair in H do
  local a, b = string.find(src, pair[1], 1, true)
  if not a or string.find(src, pair[1], b + 1, true) then return "hunk " .. i .. " not unique" end
  src = string.sub(src, 1, a - 1) .. pair[2] .. string.sub(src, b + 1)
end
if #src ~= 47056 or sum(src) ~= 956035856 then return "after mismatch " .. #src .. " " .. sum(src) end
local fn, err = loadstring(src)
if not fn then return "compile error: " .. tostring(err) end
local CHS = game:GetService("ChangeHistoryService")
local rec = CHS:TryBeginRecording("splice " .. m.Name)
local ok, e = pcall(function() game:GetService("ScriptEditorService"):UpdateSourceAsync(m, function() return src end) end)
if rec then CHS:FinishRecording(rec, if ok then Enum.FinishRecordingOperation.Commit else Enum.FinishRecordingOperation.Cancel) end
if not ok then return "write failed: " .. tostring(e) end
return m:GetFullName() .. " " .. #m.Source .. " " .. sum(m.Source) .. " (want 47056 956035856)"
