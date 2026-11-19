--!strict
--[[
	Deps — optional gameplay configs owned by chats that are built in parallel (WeaponConfig from
	Chats 07/12, SubWeaponConfig from Chat 11, ModeCatalog from Chat 09). The HUD reads display data
	from them when they exist and falls back to Catalog's tables otherwise, so it boots and previews
	on any base.
	(Signal, Maid and Net come from Shared/Utilities and Shared/Networking directly.)
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Deps = {}

local resolved: { [string]: any } = {}

local function findModule(path: { string }): ModuleScript?
	local current: Instance? = ReplicatedStorage
	for _, name in path do
		if current == nil then
			return nil
		end
		current = current:FindFirstChild(name)
	end
	if current ~= nil and current:IsA("ModuleScript") then
		return current
	end
	return nil
end

-- Requires `module` if present; a module that fails to load is reported once and treated as absent.
function Deps.tryRequire(module: ModuleScript?): any
	if module == nil then
		return nil
	end
	local ok, result = pcall(function()
		return (require :: any)(module)
	end)
	if ok then
		return result
	end
	warn(string.format("[UIController] optional module %s failed to load: %s", module:GetFullName(), tostring(result)))
	return nil
end

-- Optional gameplay config table (e.g. "SubWeaponConfig"); nil when that chat has not landed yet.
function Deps.config(name: string): any
	local key = "Config." .. name
	local cached = resolved[key]
	if cached ~= nil then
		return if cached == false then nil else cached
	end
	local value = Deps.tryRequire(findModule({ "Shared", "Config", name }))
	if type(value) == "table" then
		resolved[key] = value
		return value
	end
	resolved[key] = false
	return nil
end

-- Optional shared module by path under ReplicatedStorage.Shared (e.g. { "Modes", "ModeCatalog" }).
function Deps.shared(path: { string }): any
	local key = "Shared." .. table.concat(path, ".")
	local cached = resolved[key]
	if cached ~= nil then
		return if cached == false then nil else cached
	end
	local full = { "Shared" }
	for _, name in path do
		table.insert(full, name)
	end
	local value = Deps.tryRequire(findModule(full))
	if type(value) == "table" then
		resolved[key] = value
		return value
	end
	resolved[key] = false
	return nil
end

-- Tests only: forget cached lookups.
function Deps.reset()
	table.clear(resolved)
end

return Deps
