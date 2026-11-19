local Http = game:GetService("HttpService")
local out = {}
for _, f in { "code/SoonMinimal.lua", "code/PassController.lua", "code/LobbyController.lua", "code/UiScreens.lua" } do
	local src = Http:GetAsync("http://127.0.0.1:8901/" .. f .. "?t=" .. os.clock(), true)
	local fn, err = loadstring(src)
	table.insert(out, f .. " " .. #src .. " " .. (if fn then "compiles" else ("ERROR " .. tostring(err))))
end
return table.concat(out, "\n")
