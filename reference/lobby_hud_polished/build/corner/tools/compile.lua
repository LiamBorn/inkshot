-- compile check only (no push): loadstring the served module
local src = game:GetService("HttpService"):GetAsync("http://127.0.0.1:8731/code/HudCorner.lua?t=" .. os.clock(), true)
local h = 0 for i = 1, #src do h = (h * 31 + string.byte(src, i)) % 4294967296 end
local fn, err = loadstring(src)
return #src .. " " .. h .. " " .. (if fn then "compiles" else ("ERROR " .. tostring(err)))
