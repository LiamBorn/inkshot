-- read the diag runs' result (waits up to 25 s while they still run)
local dev = game.ServerStorage.DevTools
local key = "Run_shop2import_diag"
local t0 = os.clock()
while string.sub(tostring(dev:GetAttribute(key)), 1, 7) == "running" and os.clock() - t0 < 25 do task.wait(0.25) end
return tostring(dev:GetAttribute(key)) .. string.format("\n(read after %.1f s; leftover rig folders: %s / %s)", os.clock() - t0, tostring(game.ServerStorage:FindFirstChild("ShopPageLayoutSpec") ~= nil), tostring(game.ServerStorage:FindFirstChild("ShopPageSpec") ~= nil))
