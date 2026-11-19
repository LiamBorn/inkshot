-- Pushes proposed/CrosshairSettings.spec.lua (the D23 soft-edge expectations, 5 lines) to
-- ServerStorage.Tests.Hud["CrosshairSettings.spec"], only if Studio still holds the copy it was made from.
-- Needs this session's file server on 127.0.0.1:8863 (or serve build/crosshair yourself on that port).
local H = game:GetService("HttpService")
local function sum(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return h end
local spec = game.ServerStorage.Tests.Hud["CrosshairSettings.spec"]
if #spec.Source ~= 29024 or sum(spec.Source) ~= 558299207 then
	return "CrosshairSettings.spec changed since 2026-10-16 (" .. #spec.Source .. " / " .. sum(spec.Source) .. "): merge by hand"
end
local src = H:GetAsync("http://127.0.0.1:8863/proposed/CrosshairSettings.spec.lua?t=" .. os.clock())
if #src ~= 29437 or sum(src) ~= 2360355356 then
	return "fetched the wrong file: " .. #src .. " / " .. sum(src)
end
assert(loadstring(src))
game:GetService("ScriptEditorService"):UpdateSourceAsync(spec, function() return src end)
return "pushed: " .. #spec.Source .. " / " .. sum(spec.Source)
