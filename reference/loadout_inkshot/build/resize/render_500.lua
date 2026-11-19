-- one-off: the Render frame 1000x420 -> 1000x500 (y 248-748), guarded
local r = game.StarterGui.UI.WeaponsScreen.Screen.Board.Render
local function near(x, y) return math.abs(x - y) < 1e-4 end
local p, s = r.Position, r.Size
assert(near(p.X.Scale, 0.500000000) and near(p.Y.Scale, 0.500000000) and near(s.X.Scale, 0.520833333) and near(s.Y.Scale, 0.388888889), "Render is not at the 1000x420 step: " .. tostring(p) .. " " .. tostring(s))
local CHS = game:GetService("ChangeHistoryService")
local rec = CHS:TryBeginRecording("InkShot Loadout gun frame 1000x500")
r.Position = UDim2.fromScale(0.500000000, 0.461111111)
r.Size = UDim2.fromScale(0.520833333, 0.462962963)
if rec then CHS:FinishRecording(rec, Enum.FinishRecordingOperation.Commit) end
return "Render now " .. tostring(r.Position) .. " " .. tostring(r.Size)
