-- Dry run (Edit): Tests.Hud.FinalV5DamageSpec (not yet a *.spec) cloned into a scratch root as Hud/FinalV5Damage.spec and run
-- through a FreshRequire-like loader that compiles the DRAFT CombatTextScreen (_G.DmgD.Draft) instead of the live one.
-- Result in ServerStorage.DevTools attribute DmgD_Dry (the run is in task.spawn; read it in a later call).
local D = _G.DmgD
assert(D and D.Draft and D.newLoader, "no draft / loader in _G.DmgD")
local module = game.StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.MatchHud.Screens.CombatTextScreen
local tools = game.ServerStorage.DevTools
local source = game.ServerStorage.Tests.Hud:FindFirstChild("FinalV5DamageSpec") or game.ServerStorage.Tests.Hud:FindFirstChild("FinalV5Damage.spec")
assert(source, "no spec")
local old = game.ServerStorage:FindFirstChild("DmgScratch_D")
if old then old:Destroy() end
local scratch = Instance.new("Folder")
scratch.Name = "DmgScratch_D"
scratch.Archivable = false
local hud = Instance.new("Folder")
hud.Name = "Hud"
hud.Parent = scratch
local copy = source:Clone()
copy.Name = "FinalV5Damage.spec"
copy.Archivable = false
copy.Parent = hud
scratch.Parent = game.ServerStorage
tools:SetAttribute("DmgD_Dry", "running")
task.spawn(function()
	local ok, res = pcall(function()
		local L = D.newLoader({ [module] = D.Draft })
		local r = L:Require(tools.TestRunner).RunDetailed({ Roots = { scratch }, Filter = "Hud/FinalV5Damage" })
		local fails = {}
		for _, f in ipairs(r.Failures or {}) do
			table.insert(fails, (f.Name or "?") .. ": " .. tostring(f.Message))
		end
		return string.split(r.Report, "\n")[1] .. " | failures: " .. table.concat(fails, " || ")
	end)
	scratch:Destroy()
	tools:SetAttribute("DmgD_Dry", (ok and "" or "ERROR ") .. string.sub(tostring(res), 1, 6000))
end)
return "started"
