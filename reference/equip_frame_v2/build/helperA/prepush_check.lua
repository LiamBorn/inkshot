-- helperA pre-push check: compiles the new EquipModel / EquipSender / EquipDraft.spec from the server and runs the
-- spec against the NOT yet pushed modules (loadstring; nothing in the place changes). Also runs EquipCore.spec's
-- live source against the new modules.
local Http = game:GetService("HttpService")
local function get(path)
	return Http:GetAsync("http://127.0.0.1:8872/" .. path .. "?t=" .. os.clock(), true)
end
local TestKit = loadstring(game.ServerStorage.DevTools.TestKit.Source)()
local modelFn, e1 = loadstring(get("helperA/code/EquipModel.lua"))
assert(modelFn, e1)
local senderFn, e2 = loadstring(get("helperA/code/EquipSender.lua"))
assert(senderFn, e2)
local EM = modelFn()
local ES = senderFn()
local Equip = game.StarterPlayer.StarterPlayerScripts.Client.Controllers.EquipController
local EMotion = loadstring(Equip.EquipMotion.Source)()
local out = {}
local function runSpec(name, src)
	src = src:gsub("require%(script%.Parent%.Parent%.Parent%.DevTools%.TestKit%)", "__TK")
	src = src:gsub("require%(Equip%.EquipModel%)", "__EM")
	src = src:gsub("require%(Equip%.EquipSender%)", "__ES")
	src = src:gsub("require%(Equip%.EquipMotion%)", "__EMO")
	local fn, err = loadstring(src)
	assert(fn, name .. ": " .. tostring(err))
	local env = setmetatable({ __TK = TestKit, __EM = EM, __ES = ES, __EMO = EMotion }, { __index = getfenv(0) })
	setfenv(fn, env)
	local spec = fn()
	local cases = TestKit.collect(spec)
	local passed, failed = 0, 0
	for _, case in cases do
		if case.Skipped then continue end
		local ok, msg = pcall(function()
			for _, h in case.Before do h() end
			case.Body()
			for _, h in case.After do h() end
		end)
		if ok then passed += 1 else
			failed += 1
			table.insert(out, "  FAIL " .. case.Name .. "\n    " .. tostring(msg):sub(1, 400))
		end
	end
	table.insert(out, 1, string.format("%s: %d passed, %d failed", name, passed, failed))
end
runSpec("EquipDraft.spec (new)", get("helperA/code/specs/EquipDraft.spec.lua"))
runSpec("EquipCore.spec (live source)", game.ServerStorage.Tests.Equip["EquipCore.spec"].Source)
return table.concat(out, "\n")
