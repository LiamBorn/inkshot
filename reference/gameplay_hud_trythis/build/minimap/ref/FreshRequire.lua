--!nocheck
--!nolint DeprecatedApi
--[[
	FreshRequire — loads ModuleScripts from their CURRENT Source, bypassing Roblox's require cache.

	Why: in Studio Edit mode the plugin / MCP execution context caches require() results for the
	whole session, so after an InkSync it would keep running stale code. Each FreshRequire loader
	owns an isolated module graph: every module (and everything it requires) is compiled from its
	current Source exactly once per loader.

	DevTools only — game code never uses this (it needs loadstring/getfenv/setfenv).
	Owner: Chat 00 (tooling).

	Usage (Edit mode, via execute_luau):
		local FreshRequire = loadstring(game.ServerStorage.DevTools.FreshRequire.Source)()
		local loader = FreshRequire.new()
		local Module = loader:Require(game.ReplicatedStorage.Shared.Core.Loader)
]]

local FreshRequire = {}
FreshRequire.__index = FreshRequire

local baseEnvironment = getfenv(1)

function FreshRequire.new()
	return setmetatable({ _cache = {}, _loading = {} }, FreshRequire)
end

function FreshRequire:Require(module)
	assert(typeof(module) == "Instance" and module:IsA("ModuleScript"), "FreshRequire: expected a ModuleScript")
	local cached = self._cache[module]
	if cached ~= nil then
		return cached.value
	end
	if self._loading[module] then
		error("FreshRequire: cyclic require involving " .. module:GetFullName(), 0)
	end

	local chunk, compileError = loadstring(module.Source, "=" .. module:GetFullName())
	if chunk == nil then
		error("FreshRequire: compile error in " .. module:GetFullName() .. ": " .. tostring(compileError), 0)
	end

	local loader = self
	local environment = setmetatable({
		script = module,
		require = function(target)
			if typeof(target) == "Instance" and target:IsA("ModuleScript") then
				return loader:Require(target)
			end
			return require(target)
		end,
	}, { __index = baseEnvironment })
	setfenv(chunk, environment)

	self._loading[module] = true
	local ok, result = xpcall(chunk, debug.traceback)
	self._loading[module] = nil
	if not ok then
		error("FreshRequire: error while running " .. module:GetFullName() .. ":\n" .. tostring(result), 0)
	end
	if result == nil then
		error("FreshRequire: " .. module:GetFullName() .. " returned nil (a module must return exactly one value)", 0)
	end
	self._cache[module] = { value = result }
	return result
end

return FreshRequire
