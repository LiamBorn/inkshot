-- (2026-11-11, third-person polish) FreshRequire with drafts: a module whose full name has a StringValue in
-- ServerStorage.DevTools.TpsDrafts is compiled from that draft instead of its Source. Nothing is written.
return function(useDrafts)
	local base = getfenv(1)
	local drafts = if useDrafts == false then nil else game.ServerStorage.DevTools:FindFirstChild("TpsDrafts")
	local self = { _cache = {}, Used = {} }
	function self:Require(module)
		local cached = self._cache[module]
		if cached ~= nil then
			return cached.value
		end
		local name = module:GetFullName()
		local draft = if drafts ~= nil then drafts:FindFirstChild(name) else nil
		if draft ~= nil then
			table.insert(self.Used, name)
		end
		local chunk, problem = loadstring(if draft ~= nil then draft.Value else module.Source, "=" .. name)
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
