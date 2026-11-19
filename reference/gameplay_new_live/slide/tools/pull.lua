-- Edit mode (execute_luau): posts the exact sources of every script the slide touches to the local receiver
-- (tools/recv.py on 127.0.0.1:8872) into <dir>/<Name>.lua and returns "Name checksum bytes" lines.
-- Checksum = (h * 31 + byte) mod 2^32, the project's usual one. Set DIR to "before" or "after".
local DIR = "before"
local Http = game:GetService("HttpService")
local function checksum(s: string): number
	local h = 0
	for i = 1, #s do
		h = (h * 31 + string.byte(s, i)) % 4294967296
	end
	return h
end
local C = game.StarterPlayer.StarterPlayerScripts.Client.Controllers
local S = game.ServerScriptService.Server.Services
local list = {
	{ "MovementController", C.MovementController },
	{ "TestHooks", C.MovementController.TestHooks },
	{ "FXController", C.FXController },
	{ "PuppetAnimator", game.ReplicatedStorage.Shared.Characters.PuppetAnimator },
	{ "Remotes", game.ReplicatedStorage.Shared.Networking.Remotes },
	{ "MovementValidationService", S.MovementValidationService },
	{ "MovementValidator", S.MovementValidationService.MovementValidator },
	{ "RemoteFuzz.spec", game.ServerStorage.Tests.QA.Integration:FindFirstChild("RemoteFuzz.spec") },
	{ "SlideConfig", game.ReplicatedStorage.Shared.Config:FindFirstChild("SlideConfig") },
	{ "Slide", game.ReplicatedStorage.Shared.Movement:FindFirstChild("Slide") },
	{ "Slide.spec", game.ServerStorage.Tests.Movement:FindFirstChild("Slide.spec") },
}
local out = {}
for _, entry in list do
	local instance = entry[2]
	if instance == nil then
		table.insert(out, entry[1] .. " missing")
		continue
	end
	local source = (instance :: any).Source
	Http:PostAsync("http://127.0.0.1:8872/" .. entry[1] .. ".lua?dir=" .. DIR, source, Enum.HttpContentType.TextPlain)
	table.insert(out, string.format("%s %d %d", entry[1], checksum(source), #source))
end
return table.concat(out, "\n")
