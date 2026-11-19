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
local function esc(s) return (string.gsub(s, ".", function(c) local b = string.byte(c) if b < 32 or b > 126 or b == 92 or b == 124 then return string.format("\\x%02X", b) end return nil end)) end
local ITEMS = {
	{ 'game.ServerScriptService.Server.Services.StoreService.GiftInbox', 'GiftInbox.lua' },
	{ 'game.ReplicatedStorage.Shared.Networking.RequestSchemas', 'RequestSchemas.lua' },
	{ 'game.ReplicatedStorage.Shared.Networking.Remotes', 'Remotes.lua' },
	{ 'game.ReplicatedStorage.Shared.Types.Net', 'TypesNet.lua' },
	{ 'game.ServerStorage.Tests.QA.Integration.RemoteFuzz.spec', 'RemoteFuzz.spec.lua' },
	{ 'game.ServerStorage.Tests.UIKit.Contracts.spec', 'UIKitContracts.spec.lua' },
	{ 'game.ServerStorage.Tests.Shop.StorePacks.spec', 'StorePacks.spec.lua' },
	{ 'game.ServerStorage.Tests.Data.StoreService.spec', 'StoreService.spec.lua' },
	{ 'game.ServerStorage.Tests.Damage.NoClientDamage.spec', 'NoClientDamage.spec.lua' },
	{ 'game.ServerScriptService.Server.Services.DataService', 'DataService.lua' },
}
local out = {}
for _, it in ITEMS do
	local inst = resolve(it[1])
	if inst == nil or not inst:IsA("LuaSourceContainer") then table.insert(out, "MISSING " .. it[1]) continue end
	local src = inst.Source
	local e = esc(src)
	local pieces = {}
	local i = 1
	while i <= #e do
		local j = math.min(#e, i + 699)
		local w0 = math.max(i, j - 3)
		local k = string.find(string.sub(e, w0, j), "\\", 1, true)
		if k then local pos = w0 + k - 1 if pos + 3 > j then j = pos - 1 end end
		table.insert(pieces, string.sub(e, i, j))
		i = j + 1
	end
	if #pieces == 0 then pieces = { "" } end
	for k, piece in pieces do
		print(string.format("[SV2P:p2] %s %d/%d %s|", it[2], k, #pieces, piece))
	end
	table.insert(out, string.format("%s %d %d", it[2], #src, sum(src)))
end
return table.concat(out, "\n")
