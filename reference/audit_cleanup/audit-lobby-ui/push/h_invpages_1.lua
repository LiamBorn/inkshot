local SES = game:GetService("ScriptEditorService")
local function sum(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return h end
local function resolve(path) local segs = string.split(path, ".") local cur = game local i = 1 while i <= #segs do local found = nil for j = #segs, i, -1 do local child = cur:FindFirstChild(table.concat(segs, ".", i, j)) if child ~= nil then found = child i = j + 1 break end end if found == nil then return nil end cur = found end return cur end
local PATH = "StarterPlayer.StarterPlayerScripts.Client.Controllers.InventoryController.InventoryScreenPages"
local inst = resolve(PATH)
assert(inst ~= nil and inst:IsA("LuaSourceContainer"), "missing " .. PATH)
local src = inst.Source
if sum(src) ~= 500406419 or #src ~= 209491 then return "LIVE CHANGED " .. PATH .. " " .. sum(src) .. " " .. #src end
local H = {}
table.insert(H, { "\t\ttable.insert(self._conns, UserInputService.InputChanged:Connect(function(input: InputObject)\n\t\t\tif self._destroyed then\n\t\t\t\treturn\n\t\t\tend\n\t\t\tif input.UserInputType == Enum.UserInputType.MouseWheel then", "\t\ttable.insert(self._conns, UserInputService.InputChanged:Connect(function(input: InputObject, processed: boolean)\n\t\t\tif self._destroyed then\n\t\t\t\treturn\n\t\t\tend\n\t\t\tif input.UserInputType == Enum.UserInputType.MouseWheel then\n\t\t\t\t-- (2026-11-12, audit client_ui_meta#16) a notch another screen took, away from the card board, is not ours\n\t\t\t\tif processed and not self:_overBoard(input.Position) then\n\t\t\t\t\treturn\n\t\t\t\tend" })
table.insert(H, { "function Binder._inBand(self: any, p: Vector2): boolean", "-- (2026-11-12, audit client_ui_meta#16) the pointer is over the card board (the same space as _inBand's touches)\nfunction Binder._overBoard(self: any, p: Vector3): boolean\n\tlocal board = self._p.Board\n\tif board == nil then\n\t\treturn true\n\tend\n\tlocal at, size = board.AbsolutePosition, board.AbsoluteSize\n\treturn p.X >= at.X and p.X <= at.X + size.X and p.Y >= at.Y and p.Y <= at.Y + size.Y\nend\n\nfunction Binder._inBand(self: any, p: Vector2): boolean" })
for i, h in H do
	local a, b = string.find(src, h[1], 1, true)
	assert(a ~= nil, "hunk " .. i .. " not found")
	assert(string.find(src, h[1], b + 1, true) == nil, "hunk " .. i .. " not unique")
	src = string.sub(src, 1, a - 1) .. h[2] .. string.sub(src, b + 1)
end
if sum(src) ~= 984092272 or #src ~= 210100 then return "AFTER MISMATCH " .. sum(src) .. " " .. #src end
local fn, err = loadstring(src)
if fn == nil then return "COMPILE " .. tostring(err) end
if string.sub(src, 1, 9) ~= "--!strict" then return "NOT STRICT" end
SES:UpdateSourceAsync(inst, function() return src end)
local now = inst.Source
return string.format("%s 500406419 -> 984092272 live=%d bytes=%d", PATH, sum(now), #now)
