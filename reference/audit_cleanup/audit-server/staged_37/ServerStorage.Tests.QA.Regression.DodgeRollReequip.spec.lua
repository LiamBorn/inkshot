--!strict
--[[
	QA-05 regression (Chat 26): a dodge roll must end even when the weapon runtime that started it is
	replaced or reset mid-roll. Only the Dualies runtime ends the server-owned DodgeRoll state (its
	Step, at the roll's clear time); WeaponService:Equip (Gun Game step-ups, loadout changes) and
	:ResetCombatant (specials, Duels rounds, match start, joins) replaced that runtime state, so the
	character stayed in DodgeRoll, refused every shot ("CannotFire") and locomotion request, until it
	died (reported by Chat 24B after a live spec aborted mid-roll).
	Live (playtest, Server datamodel, through the DevBridge); skipped in Edit mode:
		game.ServerScriptService.Server.DevBridge:Invoke("RunTests", { Filter = "QA/Regression/DodgeRollReequip" })
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local CharacterState = require(ReplicatedStorage.Shared.Types.CharacterState)
local BotUse = require(game:GetService("ServerScriptService").Server.Bots.BotUse) -- (audit 2026-11-13, round 4: shared#37) server only
local DualiesRules = require(ReplicatedStorage.Shared.Weapons.Archetypes.Common.DualiesRules)
local WeaponData = require(ReplicatedStorage.Shared.Weapons.WeaponData)
local Arena = require(script.Parent.Parent.Support.Arena)
local QaKit = require(script.Parent.Parent.Support.QaKit)
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)

-- (Chat 29, 2026-10-03) The Ivory arsenal turned the Twinfin Dualies into the Ink Burst Rifle (a Shooter, no
-- dodge roll): the regression runs with the first WeaponConfig weapon of the Dualies archetype and is
-- skipped while there is none.
local function firstDualies(): string?
	for _, id in WeaponData.GetIds() do
		local candidate = WeaponData.Get(id)
		if candidate ~= nil and candidate.Archetype == "Dualies" then
			return id
		end
	end
	return nil
end

local DUALIES: string? = firstDualies()
local KIT_SPRITZER = { WeaponId = "InkAK", SubWeaponId = "InkGrenade", SpecialId = "TidalSlam" }

return function(t: TestKit.Context)
	if not QaKit.live() then
		t.skip("dodge roll re-equip (needs a running playtest)", function() end)
		return
	end
	if DUALIES == nil then
		t.skip("dodge roll re-equip (no WeaponConfig weapon uses the Dualies archetype)", function() end)
		return
	end
	local dualies: string = DUALIES
	local KIT_DUALIES = { WeaponId = dualies, SubWeaponId = "", SpecialId = "" }

	local arena = Arena.new()
	local S = arena.S
	local definition = WeaponData.Get(dualies)
	assert(definition ~= nil, "no " .. dualies)
	local rollDuration = DualiesRules.Params(definition :: any).RollDuration

	t.beforeEach(function()
		arena:Begin(1)
	end)

	t.afterEach(function()
		arena:Cleanup()
	end)

	local function groundNear(x: number, z: number): Vector3
		local map = Workspace:FindFirstChild("ActiveMap")
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Include
		params.FilterDescendantsInstances = { map :: Instance }
		local hit = Workspace:Raycast(Vector3.new(x, 120, z), Vector3.new(0, -400, 0), params)
		assert(hit ~= nil, "no ground")
		return hit.Position
	end

	local function outcome(ok: boolean, reason: string?): string
		return if ok then "ok" else tostring(reason)
	end

	-- A Dualies bot that is rolling on the server (trigger held, then a sideways roll).
	local function rollingBot(name: string): number
		local id = arena:SpawnBot(name, 1, groundNear(-30, 30))
		assert(S.WeaponService:Equip(id, KIT_DUALIES), "equip dualies")
		local now = Workspace:GetServerTimeNow()
		local held, heldReason = S.WeaponService:SubmitAction(
			id,
			BotUse.Action(dualies, S.WeaponService:GetSequence(id, "Action") + 1, "BeginPrimary", now)
		)
		assert(held, "BeginPrimary refused: " .. tostring(heldReason))
		local rolled, rollReason = S.WeaponService:SubmitDodgeRoll(
			id,
			BotUse.Dodge(S.WeaponService:GetSequence(id, "Dodge") + 1, Vector3.new(0, 0, 1), now)
		)
		t.expect(outcome(rolled, rollReason)).toBe("ok")
		t.expect(S.CharacterService:GetState(id)).toBe(CharacterState.Id.DodgeRoll)
		return id
	end

	t.it("equipping another weapon during a dodge roll still ends the roll", function()
		local id = rollingBot("QaRollEquip")
		-- A Gun Game step-up (or any Equip) lands while the roll runs.
		t.expect(S.WeaponService:Equip(id, KIT_SPRITZER)).toBe(true)
		task.wait(rollDuration + 0.5)
		t.expect(S.CharacterService:GetState(id)).toBe(CharacterState.Id.KidGround)
		local ok, reason = arena:Fire(id, Vector3.new(0, -0.2, -1))
		t.expect(outcome(ok, reason)).toBe("ok")
	end)

	t.it("a weapon reset during a dodge roll (special, Duels round, match start) still ends the roll", function()
		local id = rollingBot("QaRollReset")
		S.WeaponService:ResetCombatant(id)
		task.wait(rollDuration + 0.5)
		t.expect(S.CharacterService:GetState(id)).toBe(CharacterState.Id.KidGround)
		local ok, reason = arena:Fire(id, Vector3.new(0, -0.2, -1))
		t.expect(outcome(ok, reason)).toBe("ok")
	end)
end
