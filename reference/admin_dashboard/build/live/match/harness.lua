-- Match live checks (2026-10-14): the harness used on the SERVER datamodel (execute_luau, Play mode).
-- A temporary non-Archivable Script in ServerScriptService runs `body` inside the live game VM (so `require`
-- returns the live services), writes a JSON result to its attribute Result, and is destroyed after the read.
local function run(body: string, timeout: number?): string?
	local s = Instance.new("Script")
	s.Name = "MatchLiveProbe"
	s.Archivable = false
	s.Source = "local OUT = script\nlocal H = game:GetService('HttpService')\n"
		.. "local S = game.ServerScriptService.Server.Services\n"
		.. "local function done(v) OUT:SetAttribute('Result', H:JSONEncode(v)) end\n"
		.. "local ok, e = pcall(function()\n" .. body .. "\nend)\n"
		.. "if not ok then OUT:SetAttribute('Result', 'ERR ' .. tostring(e)) end"
	s.Parent = game.ServerScriptService
	local t0 = os.clock()
	while s:GetAttribute("Result") == nil and os.clock() - t0 < (timeout or 20) do
		task.wait(0.1)
	end
	local result = s:GetAttribute("Result")
	s:Destroy()
	return result
end
-- Long checks: the same Script left running (not destroyed by the call), read back in a later call by name.
return run
