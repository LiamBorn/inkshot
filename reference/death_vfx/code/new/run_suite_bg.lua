--!strict
-- The full spec suite takes ~60 s, longer than an execute_luau call may run ("Request timed out"; the timed-out
-- run keeps going inside Studio). Run this in Edit: the first call starts the suite on a background thread and
-- returns "started"; each later call waits up to 25 s and returns "running" or the result (passed / failed /
-- skipped, seconds, the first 10 failures). The result is then cleared, so the next call starts a new run.
-- Don't start a second run while one is going: two suites at once make timing specs flaky.
-- While it runs, Studio's main thread is mostly busy (the specs rarely yield): execute_luau calls made meanwhile can
-- time out (2026-10-09: two did, and right after, Studio answered under a NEW studio_id - a reconnect or a restart,
-- not confirmed; call list_roblox_studios again). So tell the peers first (it ties Studio up for about a minute),
-- start it, do local work for 60-90 s, then collect once.
local STATE_KEY = "VfxSuiteRun"
local G = _G :: any
local state = G[STATE_KEY]
if state == nil then
	G[STATE_KEY] = { Running = true }
	task.spawn(function()
		local runner = loadstring(game.ServerStorage.DevTools.FreshRequire.Source)().new():Require(game.ServerStorage.DevTools.TestRunner)
		local started = os.clock()
		local ok, result = pcall(runner.RunDetailed, {})
		local line: string
		if ok then
			line = ("%s passed, %s failed, %s skipped, %.0f s"):format(tostring(result.Passed), tostring(result.Failed), tostring(result.Skipped), os.clock() - started)
			for index, failure in result.Failures or {} do
				if index > 10 then
					break
				end
				local f = failure :: any
				line ..= "\n   " .. tostring(f.Name or f.name or f[1]) .. ": " .. string.sub(tostring(f.Message or f.message or f[2]), 1, 200)
			end
		else
			line = "runner error: " .. tostring(result)
		end
		G[STATE_KEY] = { Running = false, Result = line }
	end)
	return "started"
end
local waited = os.clock()
while G[STATE_KEY].Running and os.clock() - waited < 25 do
	task.wait(0.5)
end
local current = G[STATE_KEY]
if current.Running then
	return "running"
end
G[STATE_KEY] = nil
return current.Result
