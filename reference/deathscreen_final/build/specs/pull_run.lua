assert(game.PlaceId == 116196356143708, "wrong place")
local Http = game:GetService("HttpService")
local function sum(s)
	local h = 0
	for i = 1, #s do
		h = (h * 31 + string.byte(s, i)) % 4294967296
	end
	return h
end
local function resolve(path: string): (Instance?, string?)
	local segs = string.split(path, ".")
	local i = if segs[1] == "game" then 2 else 1
	local cur: Instance = game
	while i <= #segs do
		local found = nil
		for j = #segs, i, -1 do
			local child = cur:FindFirstChild(table.concat(segs, ".", i, j))
			if child ~= nil then
				found = child
				i = j + 1
				break
			end
		end
		if found == nil then
			return nil, table.concat(segs, ".", i)
		end
		cur = found
	end
	return cur, nil
end
local ITEMS = {
	{ Path = "game.ServerStorage.Tests.Hud.SplattedScreenV2.spec", Name = nil },
	{ Path = "game.ServerStorage.Tests.Hud.SplattedScreen.spec", Name = nil },
	{ Path = "game.ServerStorage.Tests.Hud.RespawnGrace.spec", Name = nil },
	{ Path = "game.ServerStorage.Tests.Hud.DeathFlow.spec", Name = nil },
	{ Path = "game.ServerStorage.Tests.InputCamera.DeathCamRig.spec", Name = nil },
	{ Path = "game.ServerStorage.Tests.Hud.HudCues.spec", Name = nil },
	{ Path = "game.ServerStorage.Tests.Hud.DeathLeave.spec", Name = nil },
}
local out = {}
for _, item in ITEMS do
	local inst, missing = resolve(item.Path)
	if inst == nil or not inst:IsA("LuaSourceContainer") then
		table.insert(out, "MISSING " .. item.Path .. " (" .. tostring(missing or "not a script") .. ")")
		continue
	end
	local name = item.Name or (inst.Name .. ".lua")
	local src = (inst :: any).Source
	local reply = Http:PostAsync("http://127.0.0.1:8876/save?dir=pull&name=" .. Http:UrlEncode(name), src, Enum.HttpContentType.TextPlain)
	assert(reply == "ok " .. #src, name .. ": the server answered " .. tostring(reply))
	table.insert(out, string.format("%s %d %d", name, #src, sum(src)))
end
return table.concat(out, "\n")
