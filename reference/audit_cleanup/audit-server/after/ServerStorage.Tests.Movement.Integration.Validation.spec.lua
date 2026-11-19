--!strict
--[[
	Integration (playtest, Server): the live MovementValidationService flags a simulated teleport and
	a simulated overspeed on a server-owned test bot, reports them through SecurityService and the
	Flagged signal, and serves ground samples.

	Needs the RUNNING services: run it inside the game server VM through the Studio DevBridge
	(DEV_WORKFLOW §2): Server.DevBridge:Invoke("RunTests", { Filter = "Integration" }). Anywhere else
	it is reported as skipped.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")

local CharacterState = require(ReplicatedStorage.Shared.Types.CharacterState)
local PlayerConfig = require(ReplicatedStorage.Shared.Config.PlayerConfig)
local CharacterService = require(ServerScriptService.Server.Services.CharacterService)
local MovementValidationService = require(ServerScriptService.Server.Services.MovementValidationService)
local RespawnService = require(ServerScriptService.Server.Services.RespawnService)
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)

local V = require(game:GetService("ServerScriptService").Server.Services.SecurityService.ValidationConfig).Movement -- (audit 2026-11-12, D4 / shared#3) server only

type Flag = { Id: number, Category: string, Severity: string }

local function withBot(body: (id: number, root: BasePart, flags: { Flag }) -> ())
	-- RespawnService gives every new combatant its first spawn on the team pad; this spec places its
	-- bot by hand, so respawns are suspended while the bot exists and restored afterwards.
	local respawnsWereEnabled = RespawnService:IsEnabled()
	RespawnService:SetEnabled(false)
	local bot = CharacterService:RegisterBot("ValidationBot")
	local flags: { Flag } = {}
	local connection = MovementValidationService.Flagged:Connect(function(id: number, category: string, severity: string)
		if id == bot.Id then
			table.insert(flags, { Id = id, Category = category, Severity = severity })
		end
	end)
	local ok, err = pcall(function()
		CharacterService:SpawnCharacter(bot.Id, CFrame.new(-5000, 400, -5000)) -- far from any test geometry
		local root = CharacterService:GetRootPart(bot.Id)
		assert(root ~= nil, "bot has no root")
		root.Anchored = true -- move it by hand; no physics noise
		task.wait(V.SpawnGrace + 0.2)
		body(bot.Id, root, flags)
	end)
	connection:Disconnect()
	CharacterService:UnregisterBot(bot.Id)
	if respawnsWereEnabled then
		RespawnService:SetEnabled(true)
	end
	if not ok then
		error(err, 0)
	end
end

local function find(flags: { Flag }, category: string): Flag?
	for _, flag in flags do
		if flag.Category == category then
			return flag
		end
	end
	return nil
end

local function waitFor(flags: { Flag }, category: string, timeout: number): Flag?
	local deadline = os.clock() + timeout
	local found = find(flags, category)
	while found == nil and os.clock() < deadline do
		task.wait()
		found = find(flags, category)
	end
	return found
end

return function(t: TestKit.Context)
	if not CharacterService:IsStarted() then
		t.skip("requires the running MovementValidationService (run inside the game server VM)", function() end)
		return
	end

	t.it("flags a simulated teleport of a bot character", function()
		withBot(function(_id, root, flags)
			t.expect(#flags).toBe(0)
			root.CFrame = root.CFrame + Vector3.new(400, 0, 0)
			local flag = waitFor(flags, "Movement.Teleport", 1)
			t.expect(flag).never.toBeNil()
			t.expect(flag and flag.Severity).toBe("High")
		end)
	end)

	t.it("flags a simulated overspeed (80 studs/s on foot-level envelopes)", function()
		withBot(function(_id, root, flags)
			local deadline = os.clock() + 1.5
			local connection = RunService.Heartbeat:Connect(function(dt: number)
				root.CFrame = root.CFrame + Vector3.new(80 * dt, 0, 0)
			end)
			local flag = waitFor(flags, "Movement.Speed", 1.5)
			connection:Disconnect()
			t.expect(os.clock()).toBeLessThanOrEqual(deadline + 0.1)
			t.expect(flag).never.toBeNil()
			t.expect(find(flags, "Movement.Teleport")).toBeNil() -- 80 studs/s is a speed hack, not a teleport
		end)
	end)

	t.it("serves ground samples and rejects implausible state requests", function()
		withBot(function(id, _root, _flags)
			local sample = MovementValidationService:GetGroundSample(id)
			t.expect(sample.Grounded).toBe(false) -- nothing below it
			t.expect(sample.Relation).toBe("Neutral")
			local ok, reason = MovementValidationService:ValidateStateRequest(id, CharacterState.Id.KidGround)
			t.expect(ok).toBe(false)
			t.expect(reason).toBe("NotGrounded")
		end)
	end)
end
