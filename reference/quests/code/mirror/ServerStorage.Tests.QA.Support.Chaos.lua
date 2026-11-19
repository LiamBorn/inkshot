--!strict
--[[
	Chaos — a seeded random walk of gameplay actions for live soak / chaos specs (game VM only).

	`Chaos.new(services, seed)` returns a monkey that, on each `:Step(ids)`, picks one bot and one
	action: a real weapon shot at a random enemy (the same SubmitFire a client reaches), a weapon
	action (begin / end / secondary), a dodge roll, a bomb, a special (gauge filled first) and its
	actions, a super jump to a random teammate or the pad, a splat credited to a random other
	combatant, a random paint splat, an ink drain or refill, a legal locomotion state change. Every call is protected:
	a raised error is recorded in `monkey.Raised` (and the action counted in `monkey.Counts`), so a
	soak can finish and report instead of dying on the first failure. Rejections are fine; errors
	are not.
	Owner: Chat 26 (QA).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local CharacterState = require(ReplicatedStorage.Shared.Types.CharacterState)

export type Monkey = {
	Counts: { [string]: number },
	Raised: { string },
	Step: (self: Monkey, ids: { number }) -> (),
}

local ACTIONS = {
	"Fire",
	"Fire",
	"Fire",
	"WeaponAction",
	"Dodge",
	"Throw",
	"Special",
	"Steer",
	"SuperJump",
	"Splat",
	"Paint",
	"Ink",
	"State",
}
local WEAPON_ACTIONS = { "BeginPrimary", "EndPrimary", "Secondary" }
local LOCOMOTION = {
	CharacterState.Id.KidGround,
	CharacterState.Id.KidAir,
	CharacterState.Id.SquidDry,
	CharacterState.Id.SquidSwimming,
	CharacterState.Id.SquidAir,
}

local Chaos = {}

function Chaos.new(S: { [string]: any }, seed: number): Monkey
	local rng = Random.new(seed)
	local monkey: any = { Counts = {}, Raised = {} }
	-- Own sequence counters for the streams without a public getter (fresh bots start at 0).
	local actionSeq: { [number]: number } = {}
	local dodgeSeq: { [number]: number } = {}
	local specialActionSeq: { [number]: number } = {}

	local function alive(id: number): boolean
		return S.CharacterService:GetRootPart(id) ~= nil and CharacterState.GetInfo(S.CharacterService:GetState(id)).Alive
	end

	local function pick(list: { number }): number?
		if #list == 0 then
			return nil
		end
		return list[rng:NextInteger(1, #list)]
	end

	local function others(ids: { number }, id: number, hostile: boolean?): { number }
		local list: { number } = {}
		for _, other in ids do
			if other ~= id and S.CharacterService:GetCombatant(other) ~= nil then
				if hostile == nil or S.TeamService:AreHostile(id, other) == hostile then
					table.insert(list, other)
				end
			end
		end
		return list
	end

	local function directionTo(id: number, target: number?): Vector3
		local from = S.CharacterService:GetPosition(id)
		local to = if target ~= nil then S.CharacterService:GetPosition(target) else nil
		if from ~= nil and to ~= nil and (to - from).Magnitude > 0.5 then
			return (to - from).Unit
		end
		return Vector3.new(rng:NextNumber(-1, 1), rng:NextNumber(-0.2, 0.4), rng:NextNumber(-1, 1)).Unit
	end

	local function act(action: string, id: number, ids: { number })
		local now = Workspace:GetServerTimeNow()
		if action == "Fire" then
			local loadout = S.WeaponService:GetLoadout(id)
			local direction = directionTo(id, pick(others(ids, id, true)))
			S.WeaponService:SubmitFire(id, {
				Seq = S.WeaponService:GetFireSequence(id) + 1,
				WeaponId = if loadout ~= nil then loadout.WeaponId else "InkAK",
				Origin = S.WeaponService:GetMuzzlePosition(id, direction) or Vector3.zero,
				Direction = direction,
				ClientTime = now,
				Charge = rng:NextNumber(0, 1),
			})
		elseif action == "Throw" then
			local direction = (directionTo(id, pick(others(ids, id, true))) + Vector3.new(0, 0.6, 0)).Unit
			S.BombService:SubmitThrow(id, {
				Seq = S.BombService:GetThrowSequence(id) + 1,
				SubWeaponId = "InkGrenade",
				Origin = S.BombService:GetThrowOrigin(id) or Vector3.zero,
				Direction = direction,
				ClientTime = now,
			})
		elseif action == "Special" then
			local loadout = S.WeaponService:GetLoadout(id)
			S.SpecialService:SetCharge(id, 1)
			S.SpecialService:SubmitUse(id, {
				Seq = S.SpecialService:GetUseSequence(id) + 1,
				SpecialId = if loadout ~= nil then loadout.SpecialId else "TidalSlam",
				ClientTime = now,
				AimDirection = (directionTo(id, pick(others(ids, id, true))) + Vector3.new(0, 0.5, 0)).Unit,
			})
		elseif action == "SuperJump" then
			local mate = pick(others(ids, id, false))
			if mate ~= nil and rng:NextNumber() < 0.7 then
				S.SuperJumpService:SubmitJump(id, { TargetKind = "Combatant", TargetCombatantId = mate })
			else
				S.SuperJumpService:SubmitJump(id, { TargetKind = "Spawn" })
			end
		elseif action == "Splat" then
			local killer = pick(others(ids, id))
			S.DamageService:ApplyDamage({
				VictimId = id,
				AttackerId = killer,
				Amount = rng:NextNumber(20, 120),
				SourceKind = if rng:NextNumber() < 0.8 then "Weapon" else "Bomb",
				WeaponId = "InkAK",
			})
		elseif action == "Paint" then
			local position = S.CharacterService:GetPosition(id)
			if position ~= nil then
				S.PaintService:Paint(
					{ OwnerId = S.TeamService:GetPaintOwnerId(id), CombatantId = id, Kind = "System" },
					{
						Position = position + Vector3.new(rng:NextNumber(-12, 12), -3, rng:NextNumber(-12, 12)),
						Radius = rng:NextNumber(1, 9),
						Normal = Vector3.yAxis,
					}
				)
			end
		elseif action == "Ink" then
			if rng:NextNumber() < 0.5 then
				S.CharacterService:TryConsumeInk(id, S.CharacterService:GetInk(id))
			else
				S.CharacterService:AddInk(id, 100)
			end
		elseif action == "WeaponAction" then
			-- Charge / roll / spin streams (Charger, Roller, Splatling, ...): begin, end, secondary.
			local loadout = S.WeaponService:GetLoadout(id)
			actionSeq[id] = (actionSeq[id] or 0) + 1
			S.WeaponService:SubmitAction(id, {
				Seq = actionSeq[id],
				WeaponId = if loadout ~= nil then loadout.WeaponId else "InkAK",
				Action = WEAPON_ACTIONS[rng:NextInteger(1, #WEAPON_ACTIONS)],
				ClientTime = now,
			})
		elseif action == "Dodge" then
			dodgeSeq[id] = (dodgeSeq[id] or 0) + 1
			S.WeaponService:SubmitDodgeRoll(id, {
				Seq = dodgeSeq[id],
				Direction = Vector3.new(rng:NextNumber(-1, 1), 0, rng:NextNumber(-1, 1)),
				ClientTime = now,
			})
		elseif action == "Steer" then
			local loadout = S.WeaponService:GetLoadout(id)
			specialActionSeq[id] = (specialActionSeq[id] or 0) + 1
			S.SpecialService:SubmitAction(id, {
				Seq = specialActionSeq[id],
				SpecialId = if loadout ~= nil then loadout.SpecialId else "TidalSlam",
				Action = if rng:NextNumber() < 0.8 then "Steer" else "Throw",
				ClientTime = now,
				AimDirection = Vector3.new(rng:NextNumber(-1, 1), 0, rng:NextNumber(-1, 1)),
			})
		elseif action == "State" then
			-- A legal server-side state change, only where a client request could make it: never out
			-- of a server-owned state (super jump, special, roll, respawn; Chat 24 fix A). Forcing
			-- KidAir mid-flight released rising bodies without grace (Movement.Speed "rising" reports).
			local current = S.CharacterService:GetState(id)
			local target = LOCOMOTION[rng:NextInteger(1, #LOCOMOTION)]
			if CharacterState.GetInfo(current).ClientRequestable and CharacterState.CanTransition(current, target) then
				S.CharacterService:SetState(id, target, "QaChaos")
			end
		end
	end

	function monkey.Step(this: any, ids: { number })
		local id = pick(ids)
		if id == nil or S.CharacterService:GetCombatant(id) == nil or not alive(id) then
			return
		end
		local action = ACTIONS[rng:NextInteger(1, #ACTIONS)]
		this.Counts[action] = (this.Counts[action] or 0) + 1
		local ok, err = pcall(function(): string?
			act(action, id, ids)
			return nil
		end)
		if not ok then
			table.insert(this.Raised, action .. ": " .. tostring(err))
		end
	end

	return monkey :: Monkey
end

return Chaos
