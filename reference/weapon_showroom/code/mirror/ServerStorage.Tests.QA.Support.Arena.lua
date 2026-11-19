--!strict
--[[
	Arena — live bot fixtures for Chat 26's QA scenario specs (game VM only, through the DevBridge).

	* Arena.new(): loads the live services. `arena:Begin()` remembers RespawnService's switch and
	  delay, turns respawns on with a short delay; `arena:Cleanup()` unregisters every bot it made and
	  restores both (call it from t.afterEach).
	* `arena:SpawnBot(name, teamId, feet?)` registers a real CharacterService bot, puts it on the team,
	  waits for RespawnService's spawn and optionally holds it (anchored) with its feet at `feet`.
	* Requests exactly like a client's (bots use the same Submit* entry points): `Fire`, `Throw`,
	  `UseSpecial`, `SpecialAction`, `SuperJump`, each with the combatant's next sequence number.
	Owner: Chat 26 (QA).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local CharacterRig = require(ReplicatedStorage.Shared.Movement.CharacterRig)
local CharacterState = require(ReplicatedStorage.Shared.Types.CharacterState)
local QaKit = require(script.Parent.QaKit)

local FEET = CharacterRig.GetFeetOffset()

export type Arena = {
	S: { [string]: any },
	Bots: { number },
	Begin: (self: Arena, respawnDelay: number?) -> (),
	Cleanup: (self: Arena) -> (),
	SpawnBot: (self: Arena, name: string, teamId: number, feet: Vector3?) -> number,
	Remove: (self: Arena, id: number) -> (),
	Hold: (self: Arena, id: number, feet: Vector3, anchored: boolean?) -> (),
	Feet: (self: Arena, id: number) -> Vector3?,
	Alive: (self: Arena, id: number) -> boolean,
	WaitAlive: (self: Arena, id: number, timeout: number) -> boolean,
	Fire: (self: Arena, id: number, direction: Vector3, overrides: { [string]: any }?) -> (boolean, string?),
	Throw: (self: Arena, id: number, direction: Vector3) -> (boolean, string?),
	UseSpecial: (self: Arena, id: number, specialId: string, overrides: { [string]: any }?) -> (boolean, string?),
	SpecialAction: (self: Arena, id: number, specialId: string, action: string, aim: Vector3?) -> (boolean, string?),
	SuperJump: (self: Arena, id: number, targetKind: string, targetId: number?) -> (boolean, string?),
}

local SERVICE_NAMES = {
	"BombService",
	"CharacterService",
	"DamageService",
	"MatchService",
	"MovementValidationService",
	"ObjectiveService",
	"RespawnService",
	"SpawnService",
	"SpecialService",
	"SuperJumpService",
	"TeamService",
	"TurfGridService",
	"WeaponService",
}

local Arena = {}

function Arena.new(): Arena
	local S = QaKit.services(SERVICE_NAMES)
	local self: any = {
		S = S,
		Bots = {},
		_respawnEnabled = nil,
		_respawnDelay = nil,
		_actionSeq = {},
	}

	function self.Begin(this: any, respawnDelay: number?)
		this._respawnEnabled = S.RespawnService:IsEnabled()
		this._respawnDelay = S.RespawnService:GetDelay()
		S.RespawnService:SetEnabled(true)
		S.RespawnService:SetDelay(respawnDelay or 1)
	end

	function self.Remove(this: any, id: number)
		if S.CharacterService:GetCombatant(id) ~= nil then
			S.CharacterService:UnregisterBot(id)
		end
		local index = table.find(this.Bots, id)
		if index ~= nil then
			table.remove(this.Bots, index)
		end
	end

	function self.Cleanup(this: any)
		for _, id in table.clone(this.Bots) do
			pcall(function()
				if S.SuperJumpService:IsJumping(id) then
					S.SuperJumpService:Cancel(id, "QaCleanup")
				end
			end)
			this:Remove(id)
		end
		table.clear(this.Bots)
		if this._respawnEnabled ~= nil then
			S.RespawnService:SetEnabled(this._respawnEnabled)
			S.RespawnService:SetDelay(this._respawnDelay)
			this._respawnEnabled = nil
		end
	end

	function self.Feet(_this: any, id: number): Vector3?
		local root = S.CharacterService:GetRootPart(id)
		return if root ~= nil then root.Position - Vector3.new(0, FEET, 0) else nil
	end

	function self.Alive(_this: any, id: number): boolean
		return S.CharacterService:GetRootPart(id) ~= nil and CharacterState.GetInfo(S.CharacterService:GetState(id)).Alive
	end

	function self.WaitAlive(this: any, id: number, timeout: number): boolean
		return QaKit.waitFor(function(): boolean
			return this:Alive(id)
		end, timeout)
	end

	-- Stands the bot with its feet at `feet` (anchored unless told otherwise), grounded and out of
	-- spawn protection, like the owners' live specs do (bots have no driver until BotService lands).
	function self.Hold(_this: any, id: number, feet: Vector3, anchored: boolean?)
		S.MovementValidationService:GrantGrace(id, 3)
		local root = S.CharacterService:GetRootPart(id) :: BasePart
		root.Anchored = anchored ~= false
		root.AssemblyLinearVelocity = Vector3.zero
		local model = S.CharacterService:GetCharacter(id) :: Model
		model:PivotTo(CFrame.new(feet + Vector3.new(0, FEET + 0.05, 0)))
		S.CharacterService:RemoveModifier(id, CharacterState.Modifier.SpawnProtected)
		if S.CharacterService:GetState(id) ~= CharacterState.Id.KidGround then
			S.CharacterService:SetState(id, CharacterState.Id.KidGround, "QaArena")
		end
	end

	function self.SpawnBot(this: any, name: string, teamId: number, feet: Vector3?): number
		local bot = S.CharacterService:RegisterBot(name)
		table.insert(this.Bots, bot.Id)
		if S.TeamService:GetTeam(bot.Id) ~= teamId then
			S.TeamService:SetTeam(bot.Id, teamId)
		end
		assert(this:WaitAlive(bot.Id, 8), "bot " .. name .. " never spawned")
		if feet ~= nil then
			this:Hold(bot.Id, feet, true)
		end
		return bot.Id
	end

	function self.Fire(_this: any, id: number, direction: Vector3, overrides: { [string]: any }?): (boolean, string?)
		local loadout = S.WeaponService:GetLoadout(id)
		local unit = direction.Unit
		local request: { [string]: any } = {
			Seq = S.WeaponService:GetFireSequence(id) + 1,
			WeaponId = if loadout ~= nil then loadout.WeaponId else "InkAK",
			Origin = S.WeaponService:GetMuzzlePosition(id, unit) or Vector3.zero,
			Direction = unit,
			ClientTime = Workspace:GetServerTimeNow(),
		}
		if overrides ~= nil then
			for key, value in overrides do
				request[key] = value
			end
		end
		return S.WeaponService:SubmitFire(id, request)
	end

	function self.Throw(_this: any, id: number, direction: Vector3): (boolean, string?)
		return S.BombService:SubmitThrow(id, {
			Seq = S.BombService:GetThrowSequence(id) + 1,
			SubWeaponId = "InkGrenade",
			Origin = S.BombService:GetThrowOrigin(id) or Vector3.zero,
			Direction = direction.Unit,
			ClientTime = Workspace:GetServerTimeNow(),
		})
	end

	function self.UseSpecial(_this: any, id: number, specialId: string, overrides: { [string]: any }?): (boolean, string?)
		local request: { [string]: any } = {
			Seq = S.SpecialService:GetUseSequence(id) + 1,
			SpecialId = specialId,
			ClientTime = Workspace:GetServerTimeNow(),
		}
		if overrides ~= nil then
			for key, value in overrides do
				request[key] = value
			end
		end
		return S.SpecialService:SubmitUse(id, request)
	end

	function self.SpecialAction(this: any, id: number, specialId: string, action: string, aim: Vector3?): (boolean, string?)
		this._actionSeq[id] = (this._actionSeq[id] or 0) + 1
		return S.SpecialService:SubmitAction(id, {
			Seq = this._actionSeq[id],
			SpecialId = specialId,
			Action = action,
			ClientTime = Workspace:GetServerTimeNow(),
			AimDirection = aim,
		})
	end

	function self.SuperJump(_this: any, id: number, targetKind: string, targetId: number?): (boolean, string?)
		return S.SuperJumpService:SubmitJump(id, { TargetKind = targetKind, TargetCombatantId = targetId })
	end

	return self :: Arena
end

return Arena
