--!nocheck
-- DEV ONLY (walk anim polish): compiles every draft and runs specs against the drafts injected into one FreshRequire
-- loader (nothing is pushed). Args via the global table ARGS = { Filters = {...}, Compile = bool }.
local Http = game:GetService("HttpService")
local RS = game:GetService("ReplicatedStorage")
local SS = game:GetService("ServerStorage")
local SP = game:GetService("StarterPlayer")
local BRIDGE = "http://127.0.0.1:8851/"
local CVC = SP.StarterPlayerScripts.Client.Controllers.CharacterVisualController
local CAM = SP.StarterPlayerScripts.Client.Controllers.CameraController
local DRAFTS = {
	{ RS.Shared.Config.CameraConfig, "ReplicatedStorage.Shared.Config.CameraConfig.lua" },
	{ RS.Shared.Config.CharacterVisualConfig, "ReplicatedStorage.Shared.Config.CharacterVisualConfig.lua" },
	{ RS.Shared.Characters.AvatarRig, "ReplicatedStorage.Shared.Characters.AvatarRig.lua" },
	{ RS.Shared.Characters.InspectMotion, "ReplicatedStorage.Shared.Characters.InspectMotion.lua" },
	{ RS.Shared.Characters.KidPoser, "ReplicatedStorage.Shared.Characters.KidPoser.lua" },
	{ RS.Shared.Characters.PuppetAnimator, "ReplicatedStorage.Shared.Characters.PuppetAnimator.lua" },
	{ CVC.AvatarKid, "StarterPlayer.StarterPlayerScripts.Client.Controllers.CharacterVisualController.AvatarKid.lua" },
	{ CVC.Puppet, "StarterPlayer.StarterPlayerScripts.Client.Controllers.CharacterVisualController.Puppet.lua" },
	{ CVC.ViewGun, "StarterPlayer.StarterPlayerScripts.Client.Controllers.CharacterVisualController.ViewGun.lua" },
	{ CAM.FirstPerson, "StarterPlayer.StarterPlayerScripts.Client.Controllers.CameraController.FirstPerson.lua" },
	{ SS.Tests.Characters["ViewGun.spec"], "ServerStorage.Tests.Characters.ViewGun.spec.lua" },
	{ SS.Tests.Characters["InspectMotion.spec"], "ServerStorage.Tests.Characters.InspectMotion.spec.lua" },
}
local COMPILE_ONLY = {
	"StarterPlayer.StarterPlayerScripts.Client.Controllers.CharacterVisualController.lua",
	"StarterPlayer.StarterPlayerScripts.Client.Controllers.CameraController.lua",
}
local out = {}
return function(args)
	args = args or {}
	for _, file in COMPILE_ONLY do
		local src = Http:GetAsync(BRIDGE .. file, true)
		local fn, err = loadstring(src, "=" .. file)
		table.insert(out, (fn and "compiles: " or "COMPILE ERROR: ") .. file .. (err and (" " .. err) or ""))
	end
	local F = loadstring(SS.DevTools.FreshRequire.Source)()
	local loader = F.new()
	local baseEnv = getfenv(1)
	for _, item in DRAFTS do
		local module, file = item[1], item[2]
		local src = Http:GetAsync(BRIDGE .. file, true)
		local chunk, err = loadstring(src, "=" .. file)
		if not chunk then
			table.insert(out, "COMPILE ERROR: " .. file .. " " .. tostring(err))
		else
			setfenv(chunk, setmetatable({
				script = module,
				require = function(target)
					if typeof(target) == "Instance" and target:IsA("ModuleScript") then
						return loader:Require(target)
					end
					return require(target)
				end,
			}, { __index = baseEnv }))
			local ok, value = pcall(chunk)
			if ok then
				loader._cache[module] = { value = value }
			else
				table.insert(out, "RUN ERROR: " .. file .. " " .. tostring(value))
			end
		end
	end
	local runner = loader:Require(SS.DevTools.TestRunner)
	-- new specs not in the place yet: collected and run here, as if they sat next to `As`
	for _, extra in args.NewSpecs or {} do
		local src = Http:GetAsync(BRIDGE .. extra.File, true)
		local chunk, err = loadstring(src, "=" .. extra.File)
		if not chunk then
			table.insert(out, "COMPILE ERROR: " .. extra.File .. " " .. tostring(err))
			continue
		end
		setfenv(chunk, setmetatable({
			script = extra.As,
			require = function(target)
				if typeof(target) == "Instance" and target:IsA("ModuleScript") then
					return loader:Require(target)
				end
				return require(target)
			end,
		}, { __index = baseEnv }))
		local TestKit = loader:Require(SS.DevTools.TestKit)
		local cases = TestKit.collect(chunk())
		local passed, failed = 0, 0
		for _, case in cases do
			local ok, e = xpcall(function()
				for _, h in case.Before do h() end
				local r = table.pack(xpcall(case.Body, debug.traceback))
				for _, h in case.After do h() end
				if not r[1] then error(r[2], 0) end
			end, debug.traceback)
			if ok then
				passed += 1
			else
				failed += 1
				table.insert(out, "  FAIL " .. extra.File .. " > " .. case.Name .. ": " .. string.sub(tostring(e), 1, 700))
			end
		end
		table.insert(out, string.format("NEW SPEC %s: %d passed, %d failed", extra.File, passed, failed))
	end
	for _, filter in args.Filters or {} do
		local r = runner.RunDetailed({ Filter = filter })
		table.insert(out, string.split(r.Report, "\n")[1])
		for _, f in r.Failures do
			table.insert(out, "  FAIL " .. f.Name .. ": " .. string.sub(f.Message, 1, 600))
		end
	end
	return table.concat(out, "\n")
end
