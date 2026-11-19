--!strict
--[[
	Integration (playtest, Server datamodel, through the DevBridge; long: start it in a task.spawn and
	poll the BotWeaponsProgress attribute):
		game.ServerScriptService.Server.DevBridge:Invoke("RunTests", { Filter = "Bots/Integration/BotWeapons" })

	Every weapon in a bot's hands through the LIVE WeaponService (Chat 12 BotUse request streams): a
	free-roam Fierce bot on the lobby SpecArena spawns with the weapon, an anchored enemy target stands
	in front of its pad, and the bot must land accepted requests that hurt it (shooter / blaster /
	slosher lobs, dualies with dodge rolls, roller flick + roll, charger charge -> release, splatling
	spin -> stream) without protocol rejections (ChargeTime, NotCharging, Windup, NoPress, Charge,
	BurstShots). Then the sub and both specials: Ink Grenades thrown with BombService:SubmitThrow, a
	Tidal Slam used in a fight and steered, and an Ink Tempest used through SpecialService.
	Both tests start from a clean state (Support/Live: no match, no bots, paint reset, gauges set by
	the spec) and wait on conditions with windows scaled by the server's load; failures name the unmet
	condition with the bot's state (mode, target, goal, gauge, ink, shots, rejections).
	Unmanaged targets are registered with CharacterService:RegisterBot (BotService never drives them).
	Removes its bots and targets and resets the paint. Skipped in Edit mode.
]]

local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")

local CharacterState = require(ReplicatedStorage.Shared.Types.CharacterState)
local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local CharacterRig = require(ReplicatedStorage.Shared.Movement.CharacterRig)
local WeaponData = require(ReplicatedStorage.Shared.Weapons.WeaponData)
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)
local Live = require(script.Parent.Parent.Support.Live)

local PROGRESS_ATTRIBUTE = "BotWeaponsProgress"
local PAD_FEET = Vector3.new(0, 1, -84) -- SpecArena team 1 pad (faces +Z)
local FIGHT_SECONDS = 12 -- per weapon at 60 fps (x the load scale, at most 45)
-- Target distance per weapon (x = -12: clear of the centre ramp, outside the pad's spawn barrier).
-- (Chat 29, 2026-10-03) The Ivory arsenal: the Twinfin Dualies became the Ink Burst Rifle (a Shooter, no
-- dodge rolls) and the Ink Pistol / Ink RPG joined; the dualies checks below apply to Dualies-archetype
-- weapons only (none in WeaponConfig today).
local LINEUP: { { Weapon: string, Distance: number } } = {
	{ Weapon = "InkAK", Distance = 26 },
	-- (Chat 26) Dualies fight from 0.7 x range (31 studs) and never roll within DualiesRollWaterRadius
	-- (12.8) of the floor's edge (BotBrain: Navigator.NearWater). At 16 studs the bot backed off onto
	-- the rear of the pad (z < -83.2; the floor ends at z = -96), so a roll depended on where strafing
	-- took it: intermittent "no dodge roll" in full runs. At 40 it fights around z = -72, clear of it.
	{ Weapon = "InkBurstRifle", Distance = 40 },
	{ Weapon = "SwellRoller", Distance = 14 },
	{ Weapon = "InkShotgun", Distance = 24 },
	{ Weapon = "TidebucketSlosher", Distance = 22 },
	{ Weapon = "InkSniper", Distance = 44 },
	{ Weapon = "GyreSplatling", Distance = 30 },
	{ Weapon = "InkPistol", Distance = 26 },
	{ Weapon = "InkRPG", Distance = 24 },
}
local PROTOCOL_REJECTS = { "ChargeTime", "NotCharging", "Windup", "NoPress", "Charge", "BurstShots", "Variant", "Malformed" }

return function(t: TestKit.Context)
	if
		not RunService:IsRunning()
		or not RunService:IsServer()
		or ServerScriptService.Server:GetAttribute(Keys.BootAttributes.BootState) ~= "Ready"
	then
		t.skip("bot weapons integration (needs a playtest: Server datamodel)", function() end)
		return
	end
	local S = Live.Services()
	local FEET = CharacterRig.GetFeetOffset()
	-- (Chat 26) The brain's water rule for dualies rolls, sampled for the failure message.
	local BotConfig = require(ReplicatedStorage.Shared.Config.BotConfig) :: any
	local Navigator = require(ServerScriptService.Server.Bots.Navigator) :: any
	local ROLL_WATER_RADIUS: number = BotConfig.Weapons.DualiesRollWaterRadius

	local function progress(text: string?)
		ServerScriptService.Server:SetAttribute(PROGRESS_ATTRIBUTE, text)
	end

	-- An unmanaged enemy (team 2) anchored at `feet`, facing `facing`, vulnerable.
	local function placeTarget(name: string, feet: Vector3, facing: Vector3, scale: number): any
		local target = S.CharacterService:RegisterBot(name)
		S.TeamService:SetTeam(target.Id, 2)
		if #Live.WaitAlive(S, { target.Id }, 15 * scale) > 0 then
			t.fail(string.format("target %s did not spawn (respawns %s)", name, tostring(S.RespawnService:IsEnabled())))
		end
		S.MovementValidationService:GrantGrace(target.Id, 600)
		local model = S.CharacterService:GetCharacter(target.Id)
		local root = S.CharacterService:GetRootPart(target.Id)
		root.Anchored = true
		local at = feet + Vector3.new(0, FEET, 0)
		model:PivotTo(CFrame.lookAt(at, at + facing))
		S.CharacterService:RemoveModifier(target.Id, CharacterState.Modifier.SpawnProtected)
		S.DamageService:ResetHealth(target.Id)
		return target
	end

	local function describeTarget(id: number): string
		local root = S.CharacterService:GetRootPart(id)
		return string.format(
			"target %d alive %s hp %.0f at %s",
			id,
			tostring(S.DamageService:IsAlive(id)),
			S.DamageService:GetHealth(id),
			if root ~= nil then string.format("(%.0f,%.0f,%.0f)", root.Position.X, root.Position.Y, root.Position.Z) else "no root"
		)
	end

	-- Rejection keys are "<Request>:<Reason>" (BotWeapon stats).
	local function isProtocolReject(key: string): boolean
		local reason = string.match(key, ":(.+)$")
		return reason ~= nil and table.find(PROTOCOL_REJECTS, reason) ~= nil
	end

	t.it("fights with every weapon through the live WeaponService (BotUse streams, hits, no protocol rejects)", function()
		local scale = Live.LoadScale()
		local created: { number } = {}
		local targets: { number } = {}
		local lines: { string } = {}
		local failures: { string } = {}
		local hits: { [number]: number } = {} -- attacker -> damage dealt to targets
		local connection = S.DamageService.Damaged:Connect(function(request: any, result: any)
			if request.AttackerId ~= nil and table.find(targets, request.VictimId) ~= nil and (result.Applied or 0) > 0 then
				hits[request.AttackerId] = (hits[request.AttackerId] or 0) + result.Applied
			end
		end)
		local ok, problem = pcall(function()
			local unclean = Live.Clean(S, scale)
			if unclean ~= nil then
				t.fail("clean start: " .. unclean)
			end
			S.BotService:SetFreeRoam(true)
			local window = math.min(FIGHT_SECONDS * scale, 45)
			for index, entry in LINEUP do
				progress(string.format("%d/%d %s", index, #LINEUP, entry.Weapon))
				local id = S.BotService:SpawnBot(1, "Fierce", entry.Weapon)
				table.insert(created, id)
				if #Live.WaitAlive(S, { id }, 15 * scale) > 0 then
					table.insert(failures, entry.Weapon .. ": the bot did not spawn: " .. Live.Describe(S, id))
					S.BotService:RemoveBot(id)
					continue
				end
				local loadout = S.WeaponService:GetLoadout(id)
				if loadout == nil or loadout.WeaponId ~= entry.Weapon then
					table.insert(failures, string.format("%s: equipped %s", entry.Weapon, tostring(loadout and loadout.WeaponId)))
				end
				local isDualies = WeaponData.Require(entry.Weapon).Archetype == "Dualies"
				local spot = Vector3.new(-12, 0, PAD_FEET.Z + entry.Distance)
				local target = placeTarget("Target" .. entry.Weapon, spot, Vector3.new(0, 0, -1), scale)
				table.insert(targets, target.Id)
				local started = os.clock()
				local nextHit = started + 2
				local done = false
				local graph = S.BotService:GetNavGraph()
				local samples, wetSamples = 0, 0
				while os.clock() - started < window do
					if S.DamageService:IsAlive(target.Id) then
						S.DamageService:ResetHealth(target.Id) -- keep the fight going (dualies need time to roll)
					end
					if isDualies then
						-- (Chat 26) A roll costs ink: a tank emptied by the long fight must not decide the case.
						S.CharacterService:AddInk(id, 100)
						local feet = (S.BotService:GetBotInfo(id) or {}).Feet
						if graph ~= nil and typeof(feet) == "Vector3" then
							samples += 1
							if Navigator.NearWater(graph, feet, ROLL_WATER_RADIUS) then
								wetSamples += 1
							end
						end
					end
					if isDualies and os.clock() >= nextHit and S.DamageService:IsAlive(id) then
						-- INKWAVE dualies roll when hit (< 0.3 s ago): the target "shoots back" a little.
						nextHit = os.clock() + 0.4
						S.DamageService:ApplyDamage({
							VictimId = id,
							AttackerId = target.Id,
							Amount = 2,
							SourceKind = "Weapon",
							WeaponId = "InkAK",
							SourcePosition = spot,
						})
					end
					local info = S.BotService:GetBotInfo(id)
					done = (hits[id] or 0) > 0 and info.Shots >= 2
					if isDualies then
						done = done and info.Rolls >= 1
					end
					-- (Chat 29) Stop only once the weapon's own checks below can pass: the loop used to stop at
					-- 2 shots, so a splatling stream still at 4 of its shots failed "no full stream" (full run,
					-- 2026-10-03; it passed alone).
					if entry.Weapon == "GyreSplatling" then
						done = done and info.Presses >= 1 and info.Charged >= 1 and info.Shots >= 5
					elseif entry.Weapon == "InkSniper" then
						done = done and info.Presses >= 1 and info.Charged >= 1
					elseif entry.Weapon == "SwellRoller" then
						done = done and info.Presses >= 1 and info.Flicks >= 1
					end
					if done then
						break
					end
					task.wait(0.2)
				end
				local info = S.BotService:GetBotInfo(id)
				local damage = hits[id] or 0
				table.insert(
					lines,
					string.format(
						"%s: shots %d presses %d flicks %d rolls %d charged %d damage %.0f rejects %s mode %s in %.1f s",
						entry.Weapon,
						info.Shots,
						info.Presses,
						info.Flicks,
						info.Rolls,
						info.Charged,
						damage,
						HttpService:JSONEncode(info.ShotRejects),
						info.Mode,
						os.clock() - started
					)
				)
				local unmet: { string } = {}
				if info.Shots < 1 then
					table.insert(unmet, "no accepted shot")
				end
				if damage <= 0 then
					table.insert(unmet, "no damage to the target")
				end
				if isDualies and info.Rolls < 1 then
					local decisions = if type(info.Counters) == "table" then info.Counters.Rolls or 0 else 0
					table.insert(unmet, string.format("no dodge roll (roll decisions %d, samples near water %d of %d)", decisions, wetSamples, samples))
				end
				if entry.Weapon == "InkSniper" and (info.Presses < 1 or info.Charged < 1) then
					table.insert(unmet, "no charged shot")
				end
				if entry.Weapon == "GyreSplatling" and (info.Presses < 1 or info.Charged < 1 or info.Shots < 5) then
					table.insert(unmet, "no full stream")
				end
				if entry.Weapon == "SwellRoller" and (info.Presses < 1 or info.Flicks < 1) then
					table.insert(unmet, "no flick")
				end
				for key in info.ShotRejects do
					if isProtocolReject(key) then
						table.insert(unmet, "protocol rejection " .. key)
					end
				end
				if #unmet > 0 then
					table.insert(
						failures,
						string.format(
							"%s: %s within %.0f s (load x%.2f): %s; %s",
							entry.Weapon,
							table.concat(unmet, ", "),
							window,
							scale,
							Live.Describe(S, id),
							describeTarget(target.Id)
						)
					)
				end
				S.BotService:RemoveBot(id)
				S.CharacterService:UnregisterBot(target.Id)
				S.TurfGridService:ResetPaint()
			end
			print("[BotWeapons] " .. table.concat(lines, " | "))
			if #failures > 0 then
				t.fail(table.concat(failures, "\n"))
			end
		end)
		connection:Disconnect()
		S.BotService:SetFreeRoam(false)
		for _, id in created do
			S.BotService:RemoveBot(id)
		end
		for _, id in targets do
			pcall(function()
				S.CharacterService:UnregisterBot(id)
			end)
		end
		S.TurfGridService:ResetPaint()
		progress(nil)
		if not ok then
			error(problem, 0)
		end
	end)

	t.it("throws Ink Grenades and uses a steered Tidal Slam and an Ink Tempest through Chat 11's services", function()
		local scale = Live.LoadScale()
		local created: { number } = {}
		local targets: { number } = {}
		local function actionCount(key: string): number
			return S.BotService:GetStats().Actions[key]
		end
		--[[
			One phase: a bot with `weaponId` (gauge set to 0), an invulnerable target `distance` ahead,
			`each(id, targetId)` every 0.1 s until `done()` or `timeout`. Returns nil, or the unmet
			condition with the bot's state. The bot and target are removed afterwards.
		]]
		local function phase(
			name: string,
			weaponId: string,
			distance: number,
			timeout: number,
			condition: string,
			each: (id: number, targetId: number) -> (),
			done: () -> boolean
		): string?
			progress(name)
			local id = S.BotService:SpawnBot(1, "Fierce", weaponId)
			table.insert(created, id)
			if #Live.WaitAlive(S, { id }, 15 * scale) > 0 then
				return name .. ": the bot did not spawn: " .. Live.Describe(S, id)
			end
			S.SpecialService:SetCharge(id, 0)
			local target = placeTarget(name .. "Target", Vector3.new(-12, 0, PAD_FEET.Z + distance), Vector3.new(0, 0, -1), scale)
			table.insert(targets, target.Id)
			S.CharacterService:AddModifier(target.Id, CharacterState.Modifier.Invulnerable, timeout + 30)
			local started = os.clock()
			local success = false
			while os.clock() - started < timeout do
				each(id, target.Id)
				if done() then
					success = true
					break
				end
				task.wait(0.1)
			end
			local failure: string? = nil
			if not success then
				failure = string.format(
					"%s: %s not met within %.0f s (load x%.2f): %s; %s; actions %s",
					name,
					condition,
					timeout,
					scale,
					Live.Describe(S, id),
					describeTarget(target.Id),
					HttpService:JSONEncode(S.BotService:GetStats().Actions)
				)
			end
			-- A running special finishes before the bot leaves.
			Live.WaitFor(function()
				return S.SpecialService:GetActive(id) == nil
			end, 5 * scale)
			S.BotService:RemoveBot(id)
			S.CharacterService:UnregisterBot(target.Id)
			return failure
		end
		local failures: { string } = {}
		local ok, problem = pcall(function()
			local unclean = Live.Clean(S, scale)
			if unclean ~= nil then
				t.fail("clean start: " .. unclean)
			end
			S.BotService:SetFreeRoam(true)
			S.BotService:ResetStats() -- also zeroes the Actions counters
			-- Bombs: a target inside the Ink Grenade's bot window (20-56 studs); the tank is kept above the
			-- bot rule's MinInk (78) so the throw depends on the window, the cooldown and the rate only.
			local bombsBefore = actionCount("Bombs")
			local bombs = phase("Bombs", "InkAK", 36, math.min(40 * scale, 120), "a Ink Grenade throw", function(id: number, _targetId: number)
				S.CharacterService:AddInk(id, 100)
			end, function(): boolean
				return actionCount("Bombs") > bombsBefore
			end)
			if bombs ~= nil then
				table.insert(failures, bombs)
			end
			-- Tidal Slam (Swell Roller kit): the gauge fills only once the roller fights the target, so the
			-- slam is used within its 18-stud range in that fight and its rise is steered at the target.
			local steersBefore = actionCount("Steers")
			local slams = phase("Slam", "SwellRoller", 30, math.min(45 * scale, 150), "a steered Tidal Slam", function(id: number, targetId: number)
				local info = S.BotService:GetBotInfo(id)
				if
					info ~= nil
					and info.Mode == "Fight"
					and info.TargetId == targetId
					and S.SpecialService:GetActive(id) == nil
					and not S.SpecialService:IsReady(id)
				then
					S.SpecialService:SetCharge(id, 1)
				end
			end, function(): boolean
				return actionCount("Steers") > steersBefore
			end)
			if slams ~= nil then
				table.insert(failures, slams)
			end
			-- Ink Tempest (Gyre Splatling kit): a full gauge and an enemy within 64 studs.
			local before = actionCount("Specials")
			local storms = phase("Tempest", "GyreSplatling", 40, math.min(40 * scale, 120), "an Ink Tempest use", function(id: number, _targetId: number)
				if S.SpecialService:GetActive(id) == nil and not S.SpecialService:IsReady(id) then
					S.SpecialService:SetCharge(id, 1)
				end
			end, function(): boolean
				return actionCount("Specials") > before
			end)
			if storms ~= nil then
				table.insert(failures, storms)
			end
			local stats = S.BotService:GetStats()
			print("[BotWeapons] actions " .. HttpService:JSONEncode(stats.Actions))
			for _, key in { "Bomb:Origin", "Bomb:Malformed", "Special:Malformed", "Steer:Malformed" } do
				if stats.Actions.Rejected[key] ~= nil then
					table.insert(failures, string.format("unexpected rejection %s x%d", key, stats.Actions.Rejected[key]))
				end
			end
			if #failures > 0 then
				t.fail(table.concat(failures, "\n"))
			end
		end)
		S.BotService:SetFreeRoam(false)
		for _, id in created do
			S.BotService:RemoveBot(id)
		end
		for _, id in targets do
			pcall(function()
				S.CharacterService:UnregisterBot(id)
			end)
		end
		S.TurfGridService:ResetPaint()
		progress(nil)
		if not ok then
			error(problem, 0)
		end
	end)
end
