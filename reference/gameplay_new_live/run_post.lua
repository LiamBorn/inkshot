-- Runs the TestRunner (Edit datamodel) for each filter and returns the reports + the first failures.
-- Fill FILTERS, e.g. { "Inventory", "UIKit", "Lobby" }. A full run (FILTERS = { false }) takes ~90-100 s and times
-- the execute_luau call out, but keeps running: read "TESTS PASSED/FAILED" from get_console_output afterwards.
local FILTERS = { "Hud", "Touch", "Input", "Quests", "Weapons" }
local MAX_FAILURES = 6
local DevTools = game:GetService("ServerStorage").DevTools
local FreshRequire = loadstring(DevTools.FreshRequire.Source)()
local p = game.StarterGui:FindFirstChild("GameplayNewPreview") if p then p:Destroy() end
local out = {}
for _, filter in FILTERS do
	local summary = FreshRequire.new():Require(DevTools.TestRunner).RunDetailed(if filter then { Filter = filter } else {})
	table.insert(out, summary.Report)
	for i, failure in summary.Failures or {} do
		if i > MAX_FAILURES then
			table.insert(out, "  ... " .. (#summary.Failures - MAX_FAILURES) .. " more")
			break
		end
		table.insert(out, "  FAIL " .. tostring(failure.Name) .. "\n    " .. string.sub(tostring(failure.Message), 1, 220))
	end
end
return table.concat(out, "\n")
