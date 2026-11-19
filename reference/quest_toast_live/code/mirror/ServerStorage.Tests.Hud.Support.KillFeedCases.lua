--!strict
--[[
	KillFeedCases — every kind of splat the kill feed must show (Chat 42; the user's live-session bugs: a row
	with an empty killer side and no icon, killer rows with no icon), made on the LIVE services with spec bots
	standing on a temporary platform high above the active map (runtime parts, removed in Cleanup):

	  Weapons     Ink AK (a head-zone splat), Ink Pistol, Ink Burst Rifle, Ink Shotgun, Ink Sniper, Ink RPG blast:
	              DamageService:ApplyDamage with the request shape each archetype sends
	  Utility     Ink Grenade (SourceKind Bomb + SubWeaponId, the BombService request)
	  Specials    Tidal Slam, Ink Tempest (SourceKind Special + SpecialId, the SpecialService requests)
	  Sea         a victim moved below PlayerConfig.SeaDeath.Height far from any ground: the REAL world check
	              (DamageModel._checkWorld) splats it — alone (nobody to credit) and credited (hit by a killer
	              first, within SeaDeath.KillCreditWindow)
	  KillerGone  a killer registered, splatting and unregistered in the same frame: its record never reaches
	              the clients (a bot removed when a human deploys, a player who left)
	Every case returns the EliminationEvent DamageService.Eliminated fired (the same table the clients get).

		local cases = KillFeedCases.new(services, { Prefix = "KF" })
		cases.Begin()
		local event, info = cases.Run("TidalSlam")   -- info = { Killer = combatant?, Victim = combatant }
		cases.Cleanup()
	RespawnService is suspended while the spec bots exist (restored in Cleanup). Owner: Chat 42.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local CharacterState = require(ReplicatedStorage.Shared.Types.CharacterState)
local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local PlayerConfig = require(ReplicatedStorage.Shared.Config.PlayerConfig)
local CharacterRig = require(ReplicatedStorage.Shared.Movement.CharacterRig)

local KillFeedCases = {}

-- The cases in the order the scenes show them (5 per feed screen).
KillFeedCases.Batches = table.freeze({
	table.freeze({ "AkHead", "TidalSlam", "SeaAlone", "SeaCredited", "Pistol" }),
	table.freeze({ "Grenade", "Rpg", "InkTempest", "Sniper", "KillerGone" }),
	table.freeze({ "BurstRifle", "Shotgun" }),
})

-- What each case must produce: the source kind, whether a killer is credited, the feed icon (a model id of
-- ReplicatedStorage.WeaponModels or a pictogram in brackets) and the killer side's text when nobody did it.
KillFeedCases.Expected = table.freeze({
	AkHead = { Kind = "Weapon", Killer = true, Icon = "InkAK" },
	Pistol = { Kind = "Weapon", Killer = true, Icon = "InkPistol" },
	BurstRifle = { Kind = "Weapon", Killer = true, Icon = "InkBurstRifle" },
	Shotgun = { Kind = "Weapon", Killer = true, Icon = "InkShotgun" },
	Sniper = { Kind = "Weapon", Killer = true, Icon = "InkSniper" },
	Rpg = { Kind = "Weapon", Killer = true, Icon = "InkRPG" },
	Grenade = { Kind = "Bomb", Killer = true, Icon = "InkGrenade" },
	TidalSlam = { Kind = "Special", Killer = true, Icon = "[TidalSlam]" },
	InkTempest = { Kind = "Special", Killer = true, Icon = "[InkTempest]" },
	SeaAlone = { Kind = "Environment", Killer = false, Icon = "[Skull]", Cause = "The sea" },
	SeaCredited = { Kind = "Environment", Killer = true, Icon = "[Skull]" },
	KillerGone = { Kind = "Weapon", Killer = true, Icon = "InkAK" },
} :: { [string]: { Kind: string, Killer: boolean, Icon: string, Cause: string? } })

local FEET = CharacterRig.GetFeetOffset()
local PLATFORM_LIFT = 140 -- studs above the top of the active map
local SEA_DROP = 6 -- studs below SeaDeath.Height
local SEA_AWAY = 4000 -- studs from the map: no ground below

export type Options = { Prefix: string? }

function KillFeedCases.new(services: any, options: Options?): any
	local S = services
	local prefix = if options ~= nil and options.Prefix ~= nil then options.Prefix else "KF"
	local runner: any = {
		Ready = false,
		Created = {} :: { number },
		Events = {} :: { any },
	}
	local platform: Part? = nil
	local centre = Vector3.zero
	local slot = 0
	local counter = 0
	local killers: { [number]: any } = {}
	local connection: any = nil
	local respawnsWereEnabled = true

	local function rootCFrame(feet: Vector3): CFrame
		local root = feet + Vector3.new(0, FEET + 0.05, 0)
		return CFrame.lookAt(root, root + Vector3.xAxis)
	end

	local function place(combatant: any, feet: Vector3)
		S.MovementValidationService:GrantGrace(combatant.Id, 60)
		local root = S.CharacterService:GetRootPart(combatant.Id)
		local model = S.CharacterService:GetCharacter(combatant.Id)
		assert(root ~= nil and model ~= nil, "KillFeedCases: a spec bot has no character")
		root.Anchored = true
		model:PivotTo(rootCFrame(feet))
	end

	-- A fresh bot of `teamId` standing on the platform: alive, no spawn protection, full health.
	local function spawnBot(role: string, teamId: number): any
		counter += 1
		local combatant = S.CharacterService:RegisterBot(string.format("%s%s%d", prefix, role, counter))
		table.insert(runner.Created, combatant.Id)
		S.TeamService:SetTeam(combatant.Id, teamId)
		slot += 1
		local feet = centre + Vector3.new((slot % 8) * 6 - 21, 0, math.floor(slot / 8) * 6 - 9)
		S.CharacterService:SpawnCharacter(combatant.Id, rootCFrame(feet))
		place(combatant, feet)
		S.CharacterService:RemoveModifier(combatant.Id, CharacterState.Modifier.SpawnProtected)
		S.CharacterService:SetState(combatant.Id, CharacterState.Id.KidGround, "Chat42KillFeed")
		S.DamageService:ResetHealth(combatant.Id)
		return combatant
	end

	local function lastEventFor(victimId: number): any
		for index = #runner.Events, 1, -1 do
			local event = runner.Events[index]
			if event.VictimId == victimId then
				return event
			end
		end
		return nil
	end

	local function waitEvent(victimId: number, timeout: number): any
		local deadline = os.clock() + timeout
		local event = lastEventFor(victimId)
		while event == nil and os.clock() < deadline do
			task.wait(0.05)
			event = lastEventFor(victimId)
		end
		return event
	end

	local function damage(killer: any, victim: any, fields: { [string]: any }, amount: number?)
		local request: { [string]: any } = {
			VictimId = victim.Id,
			AttackerId = killer.Id,
			Amount = amount or 400,
			SourcePosition = centre,
		}
		for key, value in fields do
			request[key] = value
		end
		return S.DamageService:ApplyDamage(request)
	end

	-- Below the sea, far from every map part: the next DamageService step splats it (Environment).
	local function drown(victim: any)
		local map = Workspace:FindFirstChild(Keys.Instances.ActiveMap)
		local origin = if map ~= nil and map:IsA("Model") then map:GetPivot().Position else centre
		place(victim, Vector3.new(origin.X + SEA_AWAY + victim.Id, PlayerConfig.SeaDeath.Height - SEA_DROP, origin.Z))
	end

	function runner.Begin()
		if runner.Ready then
			return
		end
		runner.Ready = true
		respawnsWereEnabled = S.RespawnService:IsEnabled()
		S.RespawnService:SetEnabled(false)
		local map = Workspace:FindFirstChild(Keys.Instances.ActiveMap)
		local top = 60
		local middle = Vector3.zero
		if map ~= nil and map:IsA("Model") then
			local frame, size = map:GetBoundingBox()
			top = frame.Position.Y + size.Y / 2
			middle = frame.Position
		end
		centre = Vector3.new(middle.X, top + PLATFORM_LIFT, middle.Z)
		local part = Instance.new("Part")
		part.Name = "Chat42KillFeedPlatform"
		part.Anchored = true
		part.Size = Vector3.new(60, 2, 40)
		part.CFrame = CFrame.new(centre - Vector3.new(0, 1, 0))
		part.Parent = Workspace
		platform = part
		connection = S.DamageService.Eliminated:Connect(function(event: any)
			table.insert(runner.Events, event)
		end)
		killers[1] = spawnBot("Ace", 1)
		killers[2] = spawnBot("Bolt", 2)
	end

	local WEAPON_CASES: { [string]: { [string]: any } } = {
		AkHead = { SourceKind = "Weapon", WeaponId = "InkAK", Tags = { "Direct", "Head" } },
		Pistol = { SourceKind = "Weapon", WeaponId = "InkPistol", Tags = { "Direct", "Body" } },
		BurstRifle = { SourceKind = "Weapon", WeaponId = "InkBurstRifle", Tags = { "Direct", "Body" } },
		Shotgun = { SourceKind = "Weapon", WeaponId = "InkShotgun", Tags = { "Direct", "Limb" } },
		Sniper = { SourceKind = "Weapon", WeaponId = "InkSniper", Tags = { "FullCharge", "Body" } },
		Rpg = { SourceKind = "Weapon", WeaponId = "InkRPG", Tags = { "Splash" } },
		Grenade = { SourceKind = "Bomb", SubWeaponId = "InkGrenade", Tags = { "Blast" } },
		TidalSlam = { SourceKind = "Special", SpecialId = "TidalSlam", Tags = { "Slam" } },
		InkTempest = { SourceKind = "Special", SpecialId = "InkTempest", Tags = { "Storm" } },
	}

	-- A case's victim (a fresh bot of the other team; the teams alternate so the feed shows both inks).
	local prepared: { [string]: { KillerTeam: number, Victim: any } } = {}
	local function setup(name: string): { KillerTeam: number, Victim: any }
		local ready = prepared[name]
		if ready ~= nil then
			prepared[name] = nil
			return ready
		end
		local killerTeam = if counter % 2 == 0 then 1 else 2
		return { KillerTeam = killerTeam, Victim = spawnBot("Target", if killerTeam == 1 then 2 else 1) }
	end

	-- Spawns the victims of `names` ahead (spawning a character takes a moment), so a batch's splats land
	-- back to back and all its rows are on screen together.
	function runner.Prepare(names: { string })
		assert(runner.Ready, "KillFeedCases: Begin first")
		for _, name in names do
			prepared[name] = setup(name)
		end
	end

	-- Runs case `name` (KillFeedCases.Expected); returns (event?, { Killer = combatant?, Victim = combatant }).
	function runner.Run(name: string): (any, any)
		assert(runner.Ready, "KillFeedCases: Begin first")
		local case = setup(name)
		local killerTeam = case.KillerTeam
		local killer = killers[killerTeam]
		local victim = case.Victim
		local fields = WEAPON_CASES[name]
		if fields ~= nil then
			damage(killer, victim, fields)
			return waitEvent(victim.Id, 1), { Killer = killer, Victim = victim }
		elseif name == "SeaAlone" then
			drown(victim)
			return waitEvent(victim.Id, 3), { Killer = nil, Victim = victim }
		elseif name == "SeaCredited" then
			damage(killer, victim, { SourceKind = "Weapon", WeaponId = "InkAK", Tags = { "Direct", "Body" } }, 40)
			drown(victim)
			return waitEvent(victim.Id, 3), { Killer = killer, Victim = victim }
		elseif name == "KillerGone" then
			-- registered, splatting and gone within one frame: no client ever sees its record
			counter += 1
			local ghost = S.CharacterService:RegisterBot(string.format("%sGhost%d", prefix, counter))
			S.TeamService:SetTeam(ghost.Id, killerTeam)
			damage(ghost, victim, { SourceKind = "Weapon", WeaponId = "InkAK", Tags = { "Direct", "Body" } })
			S.CharacterService:UnregisterBot(ghost.Id)
			return waitEvent(victim.Id, 1), { Killer = ghost, Victim = victim }
		end
		error("KillFeedCases: unknown case " .. tostring(name))
	end

	function runner.Cleanup()
		if not runner.Ready then
			return
		end
		runner.Ready = false
		if connection ~= nil then
			connection:Disconnect()
			connection = nil
		end
		for _, id in runner.Created do
			pcall(function()
				S.CharacterService:UnregisterBot(id)
			end)
		end
		table.clear(runner.Created)
		if platform ~= nil then
			(platform :: Part):Destroy()
			platform = nil
		end
		S.RespawnService:SetEnabled(respawnsWereEnabled)
	end

	return runner
end

return KillFeedCases
