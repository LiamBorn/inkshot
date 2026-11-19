-- (2026-11-18, FinalV5 piece C) FreshRequire with drafts (after reference/tps_polish/tools/studio_draft_loader.lua): the
-- live CrosshairRig / CrosshairConfig compile from the ModuleScripts of the same name in
-- ServerStorage.DevTools.C5Drafts_crosshair (non-Archivable copies the hunks were pushed to first). `script` stays the
-- live module, so relative requires resolve as in the game. Nothing live is written.
return function(useDrafts)
	local base = getfenv(1)
	local folder = game.ServerStorage.DevTools:FindFirstChild("C5Drafts_crosshair")
	local map = {}
	if useDrafts ~= false and folder ~= nil then
		local screens = game.StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.MatchHud.Screens
		map[screens.CrosshairRig] = folder:FindFirstChild("CrosshairRig")
		map[game.ReplicatedStorage.Shared.Config.CrosshairConfig] = folder:FindFirstChild("CrosshairConfig")
		-- (only to try the lead's hunk C1: a draft copy of GameplayScreen when one is there)
		map[screens.GameplayScreen] = folder:FindFirstChild("GameplayScreen")
		-- (the post-swap simulation: a ScreenCloner whose FindTemplates returns a folder holding a copy of the FinalV5
		-- draft as GameplayHUDScreen + FinalV4 parked in Drafts, and the two crosshair specs with the hunks S1 / S2)
		map[game.StarterPlayer.StarterPlayerScripts.Client.Controllers.UiScreens.ScreenCloner] = folder:FindFirstChild("ScreenCloner")
		map[game.ServerStorage.Tests.Hud["CrosshairRig.spec"]] = folder:FindFirstChild("CrosshairRigSpec")
		map[game.ServerStorage.Tests.Hud["CrosshairNew.spec"]] = folder:FindFirstChild("CrosshairNewSpec")
	end
	local self = { _cache = {}, Used = {} }
	function self:Require(module)
		local cached = self._cache[module]
		if cached ~= nil then
			return cached.value
		end
		local name = module:GetFullName()
		local draft = map[module]
		if draft ~= nil then
			table.insert(self.Used, name)
		end
		local chunk, problem = loadstring(if draft ~= nil then draft.Source else module.Source, "=" .. name)
		if chunk == nil then
			error("compile " .. name .. ": " .. tostring(problem), 0)
		end
		local loader = self
		setfenv(chunk, setmetatable({
			script = module,
			require = function(target)
				if typeof(target) == "Instance" and target:IsA("ModuleScript") then
					return loader:Require(target)
				end
				return require(target)
			end,
		}, { __index = base }))
		local ok, result = xpcall(chunk, debug.traceback)
		if not ok then
			error("run " .. name .. ":\n" .. tostring(result), 0)
		end
		self._cache[module] = { value = result }
		return result
	end
	return self
end
