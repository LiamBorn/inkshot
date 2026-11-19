--!strict
-- Tests for Shared/Types/CharacterState (Chat 00 contract; AdminLocked added 2026-10-08 for the admin panel).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CharacterState = require(ReplicatedStorage.Shared.Types.CharacterState)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local Id = CharacterState.Id

return function(t: TestKit.Context)
	t.describe("definitions", function()
		t.it("has info for every id from 0 to MaxId, with matching Id and Name", function()
			for stateId = 0, CharacterState.MaxId do
				local info = CharacterState.GetInfo(stateId)
				t.expect(info.Id).toBe(stateId)
				t.expect(CharacterState.FromName(info.Name)).toBe(stateId)
			end
		end)

		t.it("keeps form consistent with the state name", function()
			for stateId = 0, CharacterState.MaxId do
				local info = CharacterState.GetInfo(stateId)
				if string.sub(info.Name, 1, 3) == "Kid" then
					t.expect(info.Form).toBe("Kid")
				elseif string.sub(info.Name, 1, 5) == "Squid" then
					t.expect(info.Form).toBe("Squid")
				end
			end
		end)

		t.it("only lets living kid states fire or throw bombs", function()
			for stateId = 0, CharacterState.MaxId do
				local info = CharacterState.GetInfo(stateId)
				if info.CanFire or info.CanThrowBomb then
					t.expect(info.Alive).toBe(true)
					t.expect(info.Form).toBe("Kid")
				end
			end
		end)

		t.it("only submerges squids, and only they refill fast", function()
			for stateId = 0, CharacterState.MaxId do
				local info = CharacterState.GetInfo(stateId)
				if info.Submerged or info.RefillsInkFast then
					t.expect(info.Form).toBe("Squid")
				end
			end
		end)

		t.it("never lets a client request server-owned states", function()
			for _, stateId in { Id.None, Id.Dead, Id.Respawning, Id.SuperJumpCharge, Id.SuperJumpTravel, Id.SpecialLocked, Id.DodgeRoll, Id.AdminLocked } do
				t.expect(CharacterState.GetInfo(stateId).ClientRequestable).toBe(false)
			end
		end)

		t.it("keeps the existing ids and adds AdminLocked as 15", function()
			t.expect(Id.KidGround).toBe(1)
			t.expect(Id.SpecialLocked).toBe(12)
			t.expect(Id.Dead).toBe(13)
			t.expect(Id.Respawning).toBe(14)
			t.expect(Id.AdminLocked).toBe(15)
			t.expect(CharacterState.MaxId).toBe(15)
		end)

		t.it("makes AdminLocked a living, server-owned kid hold with no actions (admin freeze)", function()
			local info = CharacterState.GetInfo(Id.AdminLocked)
			t.expect(info.Name).toBe("AdminLocked")
			t.expect(info.Form).toBe("Kid")
			t.expect(info.Alive).toBe(true)
			t.expect(info.Speed).toBe("Locked")
			t.expect(info.ClientRequestable).toBe(false)
			t.expect(info.CanFire).toBe(false)
			t.expect(info.CanThrowBomb).toBe(false)
			t.expect(info.CanUseSpecial).toBe(false)
			t.expect(info.CanSuperJump).toBe(false)
			t.expect(info.Submerged).toBe(false)
			t.expect(info.RefillsInkFast).toBe(false)
		end)

		t.it("freezes the definitions", function()
			t.expect(function()
				(CharacterState.Info :: any)[Id.KidGround].CanFire = false
			end).toThrow()
			t.expect(function()
				(CharacterState :: any).Id.KidGround = 99
			end).toThrow()
		end)
	end)

	t.describe("transitions", function()
		t.it("allows free movement between kid and squid locomotion states", function()
			t.expect(CharacterState.CanTransition(Id.KidGround, Id.SquidSwimming)).toBe(true)
			t.expect(CharacterState.CanTransition(Id.SquidSwimming, Id.SquidWallSwimming)).toBe(true)
			t.expect(CharacterState.CanTransition(Id.SquidWallSwimming, Id.SquidAir)).toBe(true)
			t.expect(CharacterState.CanTransition(Id.SquidAir, Id.KidAir)).toBe(true)
		end)

		t.it("never allows self transitions", function()
			for stateId = 0, CharacterState.MaxId do
				t.expect(CharacterState.CanTransition(stateId, stateId)).toBe(false)
			end
		end)

		t.it("allows every living state to die, and nothing else to follow death but respawning", function()
			for stateId = 0, CharacterState.MaxId do
				local info = CharacterState.GetInfo(stateId)
				if info.Alive then
					t.expect(CharacterState.CanTransition(stateId, Id.Dead)).toBe(true)
				end
			end
			t.expect(CharacterState.GetTransitions(Id.Dead)).toEqual({ Id.None, Id.Respawning })
		end)

		t.it("respawns only into kid ground or air (the spawn drop)", function()
			t.expect(CharacterState.GetTransitions(Id.Respawning)).toEqual({ Id.None, Id.KidGround, Id.KidAir })
		end)

		t.it("restricts dodge rolls to kid form", function()
			t.expect(CharacterState.CanTransition(Id.KidGround, Id.DodgeRoll)).toBe(true)
			t.expect(CharacterState.CanTransition(Id.SquidSwimming, Id.DodgeRoll)).toBe(false)
			t.expect(CharacterState.CanTransition(Id.DodgeRoll, Id.SquidDry)).toBe(false)
		end)

		t.it("routes super jumps through charge then travel", function()
			t.expect(CharacterState.CanTransition(Id.SquidSwimming, Id.SuperJumpCharge)).toBe(true)
			t.expect(CharacterState.CanTransition(Id.SuperJumpCharge, Id.SuperJumpTravel)).toBe(true)
			t.expect(CharacterState.CanTransition(Id.KidGround, Id.SuperJumpTravel)).toBe(false)
			t.expect(CharacterState.CanTransition(Id.SuperJumpTravel, Id.KidAir)).toBe(true)
		end)

		t.it("enters AdminLocked from free locomotion or a roll, and leaves it only to kid ground / air or death", function()
			for _, from in { Id.KidGround, Id.KidAir, Id.KidEnemyInk, Id.SquidDry, Id.SquidSwimming, Id.SquidWallSwimming, Id.SquidAir, Id.SquidEnemyInk, Id.DodgeRoll } do
				t.expect(CharacterState.CanTransition(from, Id.AdminLocked)).toBe(true)
			end
			for _, from in { Id.SuperJumpCharge, Id.SuperJumpTravel, Id.SpecialLocked, Id.Dead, Id.Respawning, Id.None } do
				t.expect(CharacterState.CanTransition(from, Id.AdminLocked)).toBe(false)
			end
			t.expect(CharacterState.GetTransitions(Id.AdminLocked)).toEqual({ Id.None, Id.KidGround, Id.KidAir, Id.Dead })
		end)

		t.it("does not let a dead combatant move", function()
			t.expect(CharacterState.CanTransition(Id.Dead, Id.KidGround)).toBe(false)
			t.expect(CharacterState.CanTransition(Id.Dead, Id.SquidSwimming)).toBe(false)
		end)
	end)

	t.describe("input validation helpers", function()
		t.it("accepts only integer ids in range", function()
			t.expect(CharacterState.IsValidId(0)).toBe(true)
			t.expect(CharacterState.IsValidId(CharacterState.MaxId)).toBe(true)
			t.expect(CharacterState.IsValidId(CharacterState.MaxId + 1)).toBe(false)
			t.expect(CharacterState.IsValidId(-1)).toBe(false)
			t.expect(CharacterState.IsValidId(1.5)).toBe(false)
			t.expect(CharacterState.IsValidId(0 / 0)).toBe(false)
			t.expect(CharacterState.IsValidId(math.huge)).toBe(false)
			t.expect(CharacterState.IsValidId("1")).toBe(false)
			t.expect(CharacterState.IsValidId(nil)).toBe(false)
		end)

		t.it("errors on invalid GetInfo ids", function()
			t.expect(function()
				CharacterState.GetInfo(999)
			end).toThrow("invalid state id")
		end)

		t.it("recognises modifiers", function()
			t.expect(CharacterState.IsModifier("SpawnProtected")).toBe(true)
			t.expect(CharacterState.IsModifier("Swimming")).toBe(false)
		end)
	end)
end
