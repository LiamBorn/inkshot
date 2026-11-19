--!strict
--[[
	Chat 24 fix in CharacterService/CombatantStore.HandleStateRequest: a client may not LEAVE a
	server-owned state (DodgeRoll, SuperJumpCharge, SuperJumpTravel, SpecialLocked, Respawning, None)
	by requesting a locomotion state, even though the transition table allows the server to make that
	move. Before the fix, { State = KidAir } ended a charging super jump (bypassing
	AllowPlayerCancel = false), bailed out of the flight arc, or left SpecialLocked mid Tidal Slam.
	Detached instances, fake players and clocks, like Tests/Character/CombatantStore.spec.
	(2026-10-08) AdminLocked, the admin freeze, is a quiet hold: the same correction, but no report (the
	client never sees one coming, so only requests in flight at the switch land there).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local CharacterState = require(ReplicatedStorage.Shared.Types.CharacterState)
local CombatantStore = require(ServerScriptService.Server.Services.CharacterService.CombatantStore)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local Id = CharacterState.Id
local SERVER_TIME = 5000

type Report = { Category: string, Severity: CombatantStore.Severity, Detail: string? }

local function fakePlayer(name: string, userId: number): any
	local attributes: { [string]: any } = {}
	return {
		Name = name,
		DisplayName = name,
		UserId = userId,
		SetAttribute = function(_self: any, key: string, value: any)
			attributes[key] = value
		end,
		GetAttribute = function(_self: any, key: string): any
			return attributes[key]
		end,
	}
end

local function harness(): (CombatantStore.Store, { Report }, Folder)
	local folder = Instance.new("Folder")
	local reports: { Report } = {}
	local store = CombatantStore.new({
		RecordsFolder = folder,
		Clock = function(): number
			return 100
		end,
		ServerClock = function(): number
			return SERVER_TIME
		end,
		Report = function(_player: Player?, category: string, severity: CombatantStore.Severity, detail: string?)
			table.insert(reports, { Category = category, Severity = severity, Detail = detail })
		end,
	})
	return store, reports, folder
end

local function spawnPlayer(store: CombatantStore.Store): (any, number)
	local player = fakePlayer("Alice", 1001)
	local combatant = store:RegisterPlayer(player)
	local model = Instance.new("Model")
	local root = Instance.new("Part")
	root.Name = "HumanoidRootPart"
	root.Parent = model
	store:AttachCharacter(combatant.Id, model, root)
	return player, combatant.Id
end

-- Legal server paths from the spawn state (KidAir) into each server-owned state.
local PATHS: { [string]: { number } } = {
	DodgeRoll = { Id.KidGround, Id.DodgeRoll },
	SuperJumpCharge = { Id.SuperJumpCharge },
	SuperJumpTravel = { Id.SuperJumpCharge, Id.SuperJumpTravel },
	SpecialLocked = { Id.SpecialLocked },
	Respawning = { Id.Dead, Id.Respawning },
	None = { Id.None },
}

return function(t: TestKit.Context)
	t.describe("RequestCharacterState from a server-owned state", function()
		for name, path in PATHS do
			t.it("cannot leave " .. name .. " by requesting a locomotion state", function()
				local store, reports, folder = harness()
				local player, id = spawnPlayer(store)
				for _, state in path do
					t.expect(store:SetState(id, state, "spec")).toBe(true)
				end
				local owned = path[#path]
				local seq = 0
				for _, requested in { Id.KidAir, Id.KidGround, Id.SquidDry, Id.SquidAir } do
					if CharacterState.CanTransition(owned, requested) then
						seq += 1
						local ok, correction = store:HandleStateRequest(player, {
							Seq = seq,
							State = requested,
							ClientTime = SERVER_TIME,
						})
						t.expect(ok).toBe(false)
						t.expect(correction and correction.Reason).toBe("ServerOwned")
						t.expect(correction and correction.State).toBe(owned)
						t.expect(store:GetState(id)).toBe(owned)
					end
				end
				t.expect(seq).toBeGreaterThan(0) -- at least one transition the table allows was refused
				local found = false
				for _, report in reports do
					if report.Category == "Character.ServerOwned" then
						found = true
						t.expect(report.Severity).toBe("Low")
					end
				end
				t.expect(found).toBe(true)
				folder:Destroy()
			end)
		end

		t.it("still accepts locomotion requests from locomotion states and the server's own exits", function()
			local store, _, folder = harness()
			local player, id = spawnPlayer(store)
			t.expect((store:HandleStateRequest(player, { Seq = 1, State = Id.KidGround, ClientTime = SERVER_TIME }))).toBe(true)
			t.expect(store:GetState(id)).toBe(Id.KidGround)
			t.expect(store:SetState(id, Id.SpecialLocked, "spec")).toBe(true)
			t.expect(store:SetState(id, Id.KidAir, "SpecialEnd")).toBe(true) -- the server leaves it
			t.expect((store:HandleStateRequest(player, { Seq = 2, State = Id.KidGround, ClientTime = SERVER_TIME }))).toBe(true)
			folder:Destroy()
		end)

		t.it("corrects every request during AdminLocked without a report (quiet hold)", function()
			local store, reports, folder = harness()
			local player, id = spawnPlayer(store)
			t.expect(store:SetState(id, Id.AdminLocked, "spec")).toBe(true)
			local seq = 0
			for _, requested in { Id.KidAir, Id.KidGround, Id.KidEnemyInk, Id.SquidDry, Id.SquidSwimming, Id.SquidWallSwimming, Id.SquidAir } do
				seq += 1
				local ok, correction = store:HandleStateRequest(player, { Seq = seq, State = requested, ClientTime = SERVER_TIME })
				t.expect(ok).toBe(false)
				t.expect(correction and correction.Reason).toBe("ServerOwned")
				t.expect(correction and correction.State).toBe(Id.AdminLocked)
				t.expect(store:GetState(id)).toBe(Id.AdminLocked)
			end
			t.expect(#reports).toBe(0)
			-- Malformed requests and asks for a server-owned state are still reported.
			store:HandleStateRequest(player, { Seq = seq + 1, State = Id.SpecialLocked, ClientTime = SERVER_TIME })
			t.expect(#reports).toBe(1)
			t.expect(reports[1].Category).toBe("Character.StateOwnership")
			-- The server's own exit hands control back.
			t.expect(store:SetState(id, Id.KidAir, "AdminUnfreeze")).toBe(true)
			t.expect((store:HandleStateRequest(player, { Seq = seq + 2, State = Id.KidGround, ClientTime = SERVER_TIME }))).toBe(true)
			folder:Destroy()
		end)

		t.it("keeps reporting illegal transitions (Dead -> KidGround) as before", function()
			local store, _, folder = harness()
			local player, id = spawnPlayer(store)
			store:SetState(id, Id.Dead, "spec")
			local _, correction = store:HandleStateRequest(player, { Seq = 1, State = Id.KidGround, ClientTime = SERVER_TIME })
			t.expect(correction and correction.Reason).toBe("IllegalTransition")
			folder:Destroy()
		end)
	end)
end
