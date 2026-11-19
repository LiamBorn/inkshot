-- Pull exact sources of the scripts the melee touches to the localhost receiver (tools/receiver.py, port 8867),
-- with their (h*31+byte) mod 2^32 checksums; also reports whether the new melee scripts exist yet.
local HttpService = game:GetService("HttpService")
local PORT = 8867

local function checksum(s: string): number
	local h = 0
	for i = 1, #s do
		h = (h * 31 + string.byte(s, i)) % 4294967296
	end
	return h
end

local function find(path: { string }): Instance?
	local node: Instance? = game
	for _, name in path do
		node = if node ~= nil then node:FindFirstChild(name) else nil
	end
	return node
end

local TARGETS: { { string | { string } } } = {
	{ "WeaponController.lua", { "StarterPlayer", "StarterPlayerScripts", "Client", "Controllers", "WeaponController" } },
	{ "WeaponService.lua", { "ServerScriptService", "Server", "Services", "WeaponService" } },
	{ "PuppetAnimator.lua", { "ReplicatedStorage", "Shared", "Characters", "PuppetAnimator" } },
	{ "CharacterVisualController.lua", { "StarterPlayer", "StarterPlayerScripts", "Client", "Controllers", "CharacterVisualController" } },
	{ "Catalog.lua", { "StarterPlayer", "StarterPlayerScripts", "Client", "Controllers", "UIController", "Catalog" } },
	{ "Icons.lua", { "StarterPlayer", "StarterPlayerScripts", "Client", "Controllers", "UIController", "UI", "Icons" } },
	{ "Remotes.lua", { "ReplicatedStorage", "Shared", "Networking", "Remotes" } },
	{ "Net.lua", { "ReplicatedStorage", "Shared", "Types", "Net" } },
	{ "RemoteFuzz.spec.lua", { "ServerStorage", "Tests", "QA", "Integration", "RemoteFuzz.spec" } },
}

local out = {}
for _, target in TARGETS do
	local file = target[1] :: string
	local node = find(target[2] :: { string })
	if node == nil then
		table.insert(out, file .. " MISSING")
		continue
	end
	local source = (node :: any).Source :: string
	local ok, err = pcall(function()
		HttpService:PostAsync(string.format("http://127.0.0.1:%d/put?name=%s", PORT, file), source, Enum.HttpContentType.TextPlain)
	end)
	table.insert(out, string.format("%s %d %d %s", file, checksum(source), #source, if ok then "sent" else tostring(err)))
end

local NEW = {
	MeleeConfig = { "ReplicatedStorage", "Shared", "Config", "MeleeConfig" },
	MeleeMath = { "ReplicatedStorage", "Shared", "Weapons", "MeleeMath" },
	MeleeMotion = { "ReplicatedStorage", "Shared", "Characters", "MeleeMotion" },
	MeleeServer = { "ServerScriptService", "Server", "Services", "WeaponService", "Melee" },
	MeleeSpec = { "ServerStorage", "Tests", "Weapons", "Melee.spec" },
}
for name, path in NEW do
	table.insert(out, name .. (if find(path) ~= nil then " EXISTS" else " absent"))
end
local input = find({ "StarterPlayer", "StarterPlayerScripts", "Client", "Controllers", "InputController" })
table.insert(out, "InputController.MeleePressed in source: " .. tostring(input ~= nil and string.find((input :: any).Source, "MeleePressed", 1, true) ~= nil))
return table.concat(out, "\n")
