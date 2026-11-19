local function sum(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return h end
local function resolve(path)
	local segs = string.split(path, ".")
	local i = if segs[1] == "game" then 2 else 1
	local cur = game
	while i <= #segs do
		local found = nil
		for j = #segs, i, -1 do
			local child = cur:FindFirstChild(table.concat(segs, ".", i, j))
			if child ~= nil then found = child; i = j + 1; break end
		end
		if found == nil then return nil end
		cur = found
	end
	return cur
end
local ss = game:GetService("ServerStorage")
local sv = ss:FindFirstChild('SV2Push')
if sv == nil then return "no holder" end
local src = sv.Value
if #src ~= 36711 or sum(src) ~= 2063095439 then return "joined mismatch " .. #src .. " " .. sum(src) end
local m = resolve('game.ReplicatedStorage.Shared.Config.ShopCatalog')
if m == nil then return "missing script" end
local old = m.Source
if not (#old == 19449 and sum(old) == 1132528643) then return "before mismatch " .. #old .. " " .. sum(old) end
local f, err = loadstring(src)
if not f then return "compile error: " .. tostring(err) end
game:GetService("ScriptEditorService"):UpdateSourceAsync(m, function() return src end)
sv:Destroy()
local now = m.Source
return string.format("pushed %d %d", #now, sum(now))
