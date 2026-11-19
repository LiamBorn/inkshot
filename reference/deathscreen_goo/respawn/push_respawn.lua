-- Respawn wipe (2026-10-07): pushes RespawnFlow and MatchHud (checksum-guarded), creates Client/UI/GooWipe and fills
-- Tests/UIKit/GooWipe.spec (from the GooWipePlaceholder multi_edit made). Sources: localhost:8806/respawn.
local HttpService = game:GetService("HttpService")
local SES = game:GetService("ScriptEditorService")
local BASE = "http://localhost:8806/respawn/"
local SUMS = HttpService:JSONDecode(HttpService:GetAsync(BASE .. "checksums.json", true))
local Client = game.StarterPlayer.StarterPlayerScripts.Client
local MH = Client.Controllers.UIController.MatchHud
local UIKit = game.ServerStorage.Tests.UIKit

local function checksum(text: string): number
	local h = 0
	for i = 1, #text do
		h = (h * 31 + string.byte(text, i)) % 4294967296
	end
	return h
end

local targets: { [string]: Instance } = { RespawnFlow = MH.RespawnFlow, MatchHud = MH }
local sources = {}
for name, entry in SUMS do
	local target = targets[name]
	if target ~= nil then
		local current = checksum((target :: any).Source)
		if current ~= entry.before and current ~= entry.after then
			error(string.format("%s changed in Studio (%d, expected %d): nothing pushed", target:GetFullName(), current, entry.before))
		end
	end
	local source = HttpService:GetAsync(BASE .. name .. ".lua", true)
	assert(checksum(source) == entry.after, name .. ": the served file is not the expected one")
	local ok, err = loadstring(source)
	assert(ok, name .. " does not compile: " .. tostring(err))
	sources[name] = source
end
assert(Client.UI:FindFirstChild("GooWipe") == nil or checksum(Client.UI.GooWipe.Source) == SUMS.GooWipe.after, "Client.UI.GooWipe exists already")
local spec = UIKit:FindFirstChild("GooWipe.spec") or UIKit:FindFirstChild("GooWipePlaceholder")
assert(spec, "no Tests/UIKit/GooWipePlaceholder: create it with multi_edit first")

local function write(target: Instance, source: string)
	if checksum((target :: any).Source) ~= checksum(source) then
		SES:UpdateSourceAsync(target :: any, function()
			return source
		end)
	end
end
local module = Client.UI:FindFirstChild("GooWipe")
if module == nil then
	module = Instance.new("ModuleScript")
	module.Name = "GooWipe"
	module.Parent = Client.UI
end
write(module, sources.GooWipe)
write(MH.RespawnFlow, sources.RespawnFlow)
write(MH, sources.MatchHud)
write(spec, sources["GooWipe.spec"])
spec.Name = "GooWipe.spec"
local out = {}
for _, target in { module, MH.RespawnFlow, MH, spec } do
	table.insert(out, string.format("%s %d", target:GetFullName(), checksum((target :: any).Source)))
end
return table.concat(out, "\n")
