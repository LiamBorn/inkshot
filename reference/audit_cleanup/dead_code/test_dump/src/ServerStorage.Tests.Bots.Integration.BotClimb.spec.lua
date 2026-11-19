--!strict
--[[
	Integration (playtest, Server datamodel, through the DevBridge):
		game.ServerScriptService.Server.DevBridge:Invoke("RunTests", { Filter = "Bots/Integration/BotClimb" })

	Wall swimming on the live SpecArena: a free-roam bot is sent to the top of the south ClimbWall
	(20 studs high, 4 wide: only reachable by climbing). It follows the nav climb edge, inks the wall
	with real shots from the lowest un-inked strip up, turns squid, wall swims up (the server confirms
	SquidWallSwimming through MovementValidationService) and ledge-pops onto the top.
	Restores free roam, removes its bot and resets the paint. Skipped in Edit mode.
]]

local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")

local CharacterRig = require(ReplicatedStorage.Shared.Movement.CharacterRig)
local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)
local Live = require(script.Parent.Parent.Support.Live)

-- SpecArena's ClimbWall_South: 32 x 20 x 4 at (-36, 10, -70), top y = 20 (no ramp, no step).
local WALL_TOP = Vector3.new(-34, 20, -70)
local TOP_REACHED = 18

local function waitFor(predicate: () -> boolean, timeout: number): boolean
	local deadline = os.clock() + timeout
	while not predicate() do
		if os.clock() > deadline then
			return false
		end
		task.wait(0.1)
	end
	return true
end

return function(t: TestKit.Context)
	if
		not RunService:IsRunning()
		or not RunService:IsServer()
		or ServerScriptService.Server:GetAttribute(Keys.BootAttributes.BootState) ~= "Ready"
	then
		t.skip("bot climb integration (needs a playtest: Server datamodel)", function() end)
		return
	end
	local Services = ServerScriptService.Server.Services
	local BotService = require(Services.BotService) :: any
	local CharacterService = require(Services.CharacterService) :: any
	local MapService = require(Services.MapService) :: any
	local MovementValidationService = require(Services.MovementValidationService) :: any
	local TurfGridService = require(Services.TurfGridService) :: any

	t.it("climbs a 20-stud wall: inks it, wall swims up and ledge-pops onto the top", function()
		local scale = Live.LoadScale()
		local S = Live.Services()
		local unclean = Live.Clean(S, scale)
		if unclean ~= nil then
			t.fail("clean start: " .. unclean)
		end
		t.expect(MapService:GetActiveMapId()).toBe("SpecArena")

		local bot: number? = nil
		local flags: { string } = {}
		local trace: { string } = {}
		local connection = MovementValidationService.Flagged:Connect(function(id: number, category: string, _severity: string, detail: string)
			if id == bot then
				table.insert(flags, category .. " " .. detail)
			end
		end)
		local ok, problem = pcall(function()
			TurfGridService:ResetPaint()
			BotService:SetFreeRoam(true)
			local id = BotService:SpawnBot(1, "Fierce", "InkAK")
			bot = id
			if #Live.WaitAlive(S, { id }, 15 * scale) > 0 then
				t.fail("the bot did not spawn: " .. Live.Describe(S, id))
			end
			task.wait(1.5 * scale) -- the respawn drop lands
			BotService:_SetGoal(id, WALL_TOP, 30)
			local feet = CharacterRig.GetFeetOffset()
			local started = os.clock()
			local nextTrace = 0
			local reached = waitFor(function()
				local elapsed = os.clock() - started
				if elapsed >= nextTrace then
					nextTrace += 0.5
					local info = BotService:GetBotInfo(id)
					local climb = info.Climb
					table.insert(
						trace,
						string.format(
							"%.1f %s %s (%.0f,%.1f,%.0f) hops%d%s",
							elapsed,
							info.Mode,
							info.MotorState,
							if info.Feet then info.Feet.X else 0,
							if info.Feet then info.Feet.Y else -1,
							if info.Feet then info.Feet.Z else 0,
							info.Counters.StuckHops or 0,
							if climb
								then string.format(" climb[low %s wall %.1f capped %s]", tostring(climb.Lowest), climb.FromWall, tostring(climb.Capped))
								else ""
						)
					)
				end
				local root = CharacterService:GetRootPart(id)
				return root ~= nil and root.Position.Y - feet > TOP_REACHED
			end, math.min(25 * scale, 75))
			local info = BotService:GetBotInfo(id)
			local visited: { string } = {}
			for name in info.StatesVisited do
				table.insert(visited, name)
			end
			table.sort(visited)
			print(
				string.format(
					"[BotClimb] reached %s in %.1f s, states %s, counters %s, shots %d, rejects %s",
					tostring(reached),
					os.clock() - started,
					table.concat(visited, ","),
					HttpService:JSONEncode(info.Counters),
					info.Shots,
					HttpService:JSONEncode(info.StateRejects)
				)
			)
			local traceText = table.concat(trace, " | ", math.max(1, #trace - 40))
			print("[BotClimb] trace: " .. traceText)
			local unmet: { string } = {}
			if not reached then
				table.insert(unmet, string.format("the wall top was not reached within %.0f s (load x%.2f)", math.min(25 * scale, 75), scale))
			end
			if not info.StatesVisited.SquidWallSwimming then
				table.insert(unmet, "SquidWallSwimming was never confirmed")
			end
			if (info.Counters.Climbs or 0) < 1 then
				table.insert(unmet, "no climb edge was followed")
			end
			if info.Shots <= 0 then
				table.insert(unmet, "the wall was never inked (no shot)")
			end
			if #unmet > 0 then
				t.fail(table.concat(unmet, ", ") .. ": " .. Live.Describe(S, id) .. "\ntrace: " .. traceText)
			end
			t.expect(table.concat(flags, "; ")).toBe("")
		end)
		connection:Disconnect()
		BotService:SetFreeRoam(false)
		if bot ~= nil then
			BotService:RemoveBot(bot)
		end
		TurfGridService:ResetPaint()
		if not ok then
			error(problem, 0)
		end
	end)
end
