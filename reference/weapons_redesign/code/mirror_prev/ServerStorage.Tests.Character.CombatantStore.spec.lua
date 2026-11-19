--!strict
--[[
	CharacterService core specs (CombatantStore): registry (players and bots, ids never reused),
	replicated records, characters, the state machine (every transition goes through
	CharacterState.CanTransition), modifiers with expiry, the ink tank and RequestCharacterState
	processing. Uses detached instances, fake players and a fake clock: nothing touches the place.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local CharacterState = require(ReplicatedStorage.Shared.Types.CharacterState)
local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local NetworkConfig = require(ReplicatedStorage.Shared.Config.NetworkConfig)
local PlayerConfig = require(ReplicatedStorage.Shared.Config.PlayerConfig)
local CharacterServiceFolder = ServerScriptService.Server.Services.CharacterService
local CombatantStore = require(CharacterServiceFolder.CombatantStore)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local Id = CharacterState.Id
local ATTR = Keys.CombatantAttributes
local INK = PlayerConfig.Ink
local SERVER_TIME = 5000

type Report = { Category: string, Severity: CombatantStore.Severity, Detail: string? }

type Harness = {
	Store: CombatantStore.Store,
	Folder: Folder,
	Reports: { Report },
	Now: { Value: number },
	Advance: (seconds: number) -> (),
}

local function fakePlayer(name: string, userId: number): any
	local attributes: { [string]: any } = {}
	return {
		Name = name,
		DisplayName = name .. "Display",
		UserId = userId,
		SetAttribute = function(_self: any, key: string, value: any)
			attributes[key] = value
		end,
		GetAttribute = function(_self: any, key: string): any
			return attributes[key]
		end,
	}
end

local function harness(): Harness
	local folder = Instance.new("Folder")
	local reports: { Report } = {}
	local now = { Value = 100 }
	local store = CombatantStore.new({
		RecordsFolder = folder,
		Clock = function(): number
			return now.Value
		end,
		ServerClock = function(): number
			return SERVER_TIME
		end,
		Report = function(_player: Player?, category: string, severity: CombatantStore.Severity, detail: string?)
			table.insert(reports, { Category = category, Severity = severity, Detail = detail })
		end,
	})
	local h: Harness = {
		Store = store,
		Folder = folder,
		Reports = reports,
		Now = now,
		Advance = function(seconds: number)
			-- Tick in small steps like the Heartbeat does.
			local remaining = seconds
			while remaining > 1e-9 do
				local dt = math.min(1 / 60, remaining)
				now.Value += dt
				store:Tick(dt)
				remaining -= dt
			end
		end,
	}
	return h
end

local function spawnPlayer(h: Harness, name: string?, userId: number?): (any, number, Model)
	local player = fakePlayer(name or "Alice", userId or 1001)
	local combatant = h.Store:RegisterPlayer(player)
	local model = Instance.new("Model")
	local root = Instance.new("Part")
	root.Name = "HumanoidRootPart"
	root.Parent = model
	h.Store:AttachCharacter(combatant.Id, model, root)
	return player, combatant.Id, model
end

local function recordOf(h: Harness, id: number): Folder
	local combatant = h.Store:GetCombatant(id)
	assert(combatant ~= nil, "no combatant " .. tostring(id))
	return combatant.Record
end

-- Shortest legal path of states from None to `target` (BFS over CanTransition).
local function pathTo(target: number): { number }?
	if target == Id.None then
		return {}
	end
	local previous: { [number]: number } = {}
	local queue = { Id.None }
	local seen = { [Id.None] = true }
	while #queue > 0 do
		local from = table.remove(queue, 1) :: number
		for _, to in CharacterState.GetTransitions(from) do
			if not seen[to] then
				seen[to] = true
				previous[to] = from
				if to == target then
					local path = { to }
					local node = from
					while node ~= Id.None do
						table.insert(path, 1, node)
						node = previous[node]
					end
					return path
				end
				table.insert(queue, to)
			end
		end
	end
	return nil
end

local function request(h: Harness, player: any, seq: number, state: number, clientTime: number?)
	return h.Store:HandleStateRequest(player, { Seq = seq, State = state, ClientTime = clientTime or SERVER_TIME })
end

local function hasReport(h: Harness, category: string): boolean
	for _, report in h.Reports do
		if report.Category == category then
			return true
		end
	end
	return false
end

return function(t: TestKit.Context)
	t.describe("registry", function()
		t.it("assigns increasing ids that are never reused and lists combatants by id", function()
			local h = harness()
			local a = h.Store:RegisterPlayer(fakePlayer("A", 1))
			local b = h.Store:RegisterBot("Botty")
			t.expect(a.Id).toBe(1)
			t.expect(b.Id).toBe(2)
			h.Store:UnregisterPlayer(a.Player :: any)
			local c = h.Store:RegisterPlayer(fakePlayer("C", 3))
			t.expect(c.Id).toBe(3)
			local ids = {}
			for _, combatant in h.Store:GetCombatants() do
				table.insert(ids, combatant.Id)
			end
			t.expect(ids).toEqual({ 2, 3 })
			h.Folder:Destroy()
		end)

		t.it("creates the replicated record and the Player attribute, and removes them", function()
			local h = harness()
			local player = fakePlayer("Alice", 1001)
			local added, removing = 0, 0
			h.Store.CombatantAdded:Connect(function()
				added += 1
			end)
			h.Store.CombatantRemoving:Connect(function()
				removing += 1
			end)
			local combatant = h.Store:RegisterPlayer(player)
			t.expect(h.Store:RegisterPlayer(player)).toBe(combatant)
			local record = h.Folder:FindFirstChild(tostring(combatant.Id))
			t.expect(record).toBe(combatant.Record)
			t.expect(combatant.Record:GetAttribute(ATTR.Id)).toBe(combatant.Id)
			t.expect(combatant.Record:GetAttribute(ATTR.Kind)).toBe("Player")
			t.expect(combatant.Record:GetAttribute(ATTR.UserId)).toBe(1001)
			t.expect(combatant.Record:GetAttribute(ATTR.DisplayName)).toBe("AliceDisplay")
			t.expect(combatant.Record:GetAttribute(ATTR.TeamId)).toBe(0)
			t.expect(combatant.Record:GetAttribute(ATTR.PaintOwnerId)).toBe(0)
			t.expect(combatant.Record:GetAttribute(ATTR.State)).toBe(Id.None)
			t.expect(combatant.Record:GetAttribute(ATTR.Alive)).toBe(false)
			t.expect(combatant.Record:GetAttribute(ATTR.Ink)).toBe(INK.Max)
			t.expect(combatant.Record:GetAttribute(ATTR.MaxInk)).toBe(INK.Max)
			t.expect(player:GetAttribute(Keys.PlayerAttributes.CombatantId)).toBe(combatant.Id)
			t.expect(h.Store:GetCombatantByPlayer(player)).toBe(combatant)
			t.expect(added).toBe(1)

			h.Store:UnregisterPlayer(player)
			t.expect(removing).toBe(1)
			t.expect(player:GetAttribute(Keys.PlayerAttributes.CombatantId)).toBeNil()
			t.expect(h.Store:GetCombatant(combatant.Id)).toBeNil()
			t.expect(combatant.Record.Parent).toBeNil()
			h.Folder:Destroy()
		end)

		t.it("registers bots without a Player and validates bot calls", function()
			local h = harness()
			local bot = h.Store:RegisterBot("Inkbot")
			t.expect(bot.Kind).toBe("Bot")
			t.expect(bot.Player).toBeNil()
			t.expect(bot.DisplayName).toBe("Inkbot")
			t.expect(bot.Record:GetAttribute(ATTR.UserId)).toBeNil()
			t.expect(function()
				h.Store:RegisterBot("")
			end).toThrow("displayName")
			local player = h.Store:RegisterPlayer(fakePlayer("P", 7))
			t.expect(function()
				h.Store:UnregisterBot(player.Id)
			end).toThrow("not a bot")
			h.Store:UnregisterBot(999) -- unknown: no-op
			h.Store:UnregisterBot(bot.Id)
			t.expect(h.Store:GetCombatant(bot.Id)).toBeNil()
			h.Folder:Destroy()
		end)

		t.it("resolves any descendant of a character model, including nested models", function()
			local h = harness()
			local _, id, model = spawnPlayer(h)
			local weapon = Instance.new("Model")
			local handle = Instance.new("Part")
			handle.Parent = weapon
			weapon.Parent = model
			local combatant = h.Store:GetCombatant(id)
			t.expect(h.Store:GetCombatantByInstance(handle)).toBe(combatant)
			t.expect(h.Store:GetCombatantByInstance(model)).toBe(combatant)
			t.expect(h.Store:GetCombatantByInstance(Instance.new("Part"))).toBeNil()
			model:Destroy()
			h.Folder:Destroy()
		end)

		t.it("sets team and paint owner with validation", function()
			local h = harness()
			local combatant = h.Store:RegisterBot("B")
			h.Store:SetTeam(combatant.Id, 2, 2)
			t.expect(combatant.TeamId).toBe(2)
			t.expect(combatant.PaintOwnerId).toBe(2)
			t.expect(combatant.Record:GetAttribute(ATTR.TeamId)).toBe(2)
			t.expect(combatant.Record:GetAttribute(ATTR.PaintOwnerId)).toBe(2)
			for _, bad in { -1, 256, 1.5, 0 / 0 } do
				t.expect(function()
					h.Store:SetTeam(combatant.Id, bad, 1)
				end).toThrow("teamId")
				t.expect(function()
					h.Store:SetTeam(combatant.Id, 1, bad)
				end).toThrow("paintOwnerId")
			end
			h.Store:SetTeam(12345, 1, 1) -- unknown: no-op
			h.Folder:Destroy()
		end)
	end)

	t.describe("characters", function()
		t.it("attaches a character: spawn state KidAir, alive, marker attribute, full ink, signal", function()
			local h = harness()
			local player = fakePlayer("A", 1)
			local combatant = h.Store:RegisterPlayer(player)
			local spawned: Model? = nil
			h.Store.CharacterSpawned:Connect(function(_c, model)
				spawned = model
			end)
			local model = Instance.new("Model")
			h.Store:AttachCharacter(combatant.Id, model, nil)
			t.expect(spawned).toBe(model)
			t.expect(h.Store:GetState(combatant.Id)).toBe(Id.KidAir)
			t.expect(combatant.Record:GetAttribute(ATTR.Alive)).toBe(true)
			t.expect(model:GetAttribute(Keys.CharacterAttributes.CombatantId)).toBe(combatant.Id)
			t.expect(combatant.Character).toBe(model)
			model:Destroy()
			h.Folder:Destroy()
		end)

		t.it("detaches idempotently; living states become None, Dead is kept", function()
			local h = harness()
			local _, id, model = spawnPlayer(h)
			local removed = 0
			h.Store.CharacterRemoving:Connect(function()
				removed += 1
			end)
			h.Store:DetachCharacter(id, model)
			h.Store:DetachCharacter(id, model)
			t.expect(removed).toBe(1)
			t.expect(h.Store:GetState(id)).toBe(Id.None)

			local _, id2, model2 = spawnPlayer(h, "B", 2)
			t.expect(h.Store:SetState(id2, Id.Dead, "test")).toBe(true)
			h.Store:DetachCharacter(id2, model2)
			t.expect(h.Store:GetState(id2)).toBe(Id.Dead)
			-- Respawning a dead combatant goes Dead -> Respawning -> KidAir.
			local seen = {}
			h.Store.StateChanged:Connect(function(_c, new)
				table.insert(seen, new)
			end)
			local fresh = Instance.new("Model")
			h.Store:AttachCharacter(id2, fresh, nil)
			t.expect(seen).toEqual({ Id.Respawning, Id.KidAir })
			model:Destroy()
			model2:Destroy()
			fresh:Destroy()
			h.Folder:Destroy()
		end)
	end)

	t.describe("state machine", function()
		t.it("never lets a state change bypass CharacterState.CanTransition (exhaustive)", function()
			for from = 0, CharacterState.MaxId do
				local path = pathTo(from)
				if path == nil then
					continue
				end
				for to = 0, CharacterState.MaxId do
					local h = harness()
					local bot = h.Store:RegisterBot("B")
					for _, step in path do
						t.expect(h.Store:SetState(bot.Id, step, "walk")).toBe(true)
					end
					t.expect(h.Store:GetState(bot.Id)).toBe(from)
					local changed = 0
					h.Store.StateChanged:Connect(function()
						changed += 1
					end)
					local ok = h.Store:SetState(bot.Id, to, "probe")
					local legal = CharacterState.CanTransition(from, to)
					if from == to then
						t.expect(ok).toBe(true)
						t.expect(changed).toBe(0)
					else
						t.expect(ok).toBe(legal)
						t.expect(h.Store:GetState(bot.Id)).toBe(if legal then to else from)
						t.expect(bot.Record:GetAttribute(ATTR.State)).toBe(if legal then to else from)
						t.expect(changed).toBe(if legal then 1 else 0)
					end
					h.Folder:Destroy()
				end
			end
		end)

		t.it("fires StateChanged(new, old) and mirrors Alive", function()
			local h = harness()
			local _, id = spawnPlayer(h)
			local got: { any } = {}
			h.Store.StateChanged:Connect(function(_c, new, old)
				got = { new, old }
			end)
			h.Store:SetState(id, Id.KidGround, "test")
			t.expect(got).toEqual({ Id.KidGround, Id.KidAir })
			h.Store:SetState(id, Id.Dead, "test")
			t.expect(recordOf(h, id):GetAttribute(ATTR.Alive)).toBe(false)
			h.Folder:Destroy()
		end)

		t.it("validates SetState inputs", function()
			local h = harness()
			local bot = h.Store:RegisterBot("B")
			t.expect(function()
				h.Store:SetState(bot.Id, 99, "x")
			end).toThrow("invalid state id")
			t.expect(function()
				h.Store:SetState(bot.Id, Id.KidAir, nil :: any)
			end).toThrow("reason")
			t.expect(h.Store:SetState(4242, Id.KidAir, "x")).toBe(false)
			h.Folder:Destroy()
		end)
	end)

	t.describe("modifiers", function()
		t.it("adds, refreshes, reads and expires timed modifiers", function()
			local h = harness()
			local _, id = spawnPlayer(h)
			local changes: { string } = {}
			h.Store.ModifierChanged:Connect(function(_c, name, active)
				table.insert(changes, name .. "=" .. tostring(active))
			end)
			h.Store:AddModifier(id, "Armored", 1, 0.25)
			t.expect(h.Store:HasModifier(id, "Armored")).toBe(true)
			t.expect(h.Store:GetModifierValue(id, "Armored")).toBe(0.25)
			h.Advance(0.5)
			h.Store:AddModifier(id, "Armored", 0.2, 0.5) -- shorter refresh keeps the later expiry
			t.expect(h.Store:GetModifierValue(id, "Armored")).toBe(0.5)
			h.Advance(0.45)
			t.expect(h.Store:HasModifier(id, "Armored")).toBe(true)
			h.Advance(0.1)
			t.expect(h.Store:HasModifier(id, "Armored")).toBe(false)
			t.expect(h.Store:GetModifierValue(id, "Armored")).toBeNil()
			t.expect(changes).toEqual({ "Armored=true", "Armored=false" })

			h.Store:AddModifier(id, "SpawnProtected", math.huge)
			h.Store:RemoveModifier(id, "SpawnProtected")
			t.expect(h.Store:HasModifier(id, "SpawnProtected")).toBe(false)
			h.Folder:Destroy()
		end)

		t.it("rejects unknown modifiers and bad durations, and clears modifiers on death", function()
			local h = harness()
			local _, id = spawnPlayer(h)
			t.expect(function()
				h.Store:AddModifier(id, "Swimming", 1)
			end).toThrow("unknown modifier")
			t.expect(function()
				h.Store:AddModifier(id, "Invulnerable", 0)
			end).toThrow("duration")
			t.expect(function()
				h.Store:AddModifier(id, "Armored", 1, 0 / 0)
			end).toThrow("value")
			h.Store:AddModifier(id, "Invulnerable", 5)
			h.Store:SetState(id, Id.Dead, "test")
			t.expect(h.Store:HasModifier(id, "Invulnerable")).toBe(false)
			h.Folder:Destroy()
		end)
	end)

	t.describe("ink tank", function()
		t.it("spends only when there is enough and clamps additions", function()
			local h = harness()
			local _, id = spawnPlayer(h)
			t.expect(h.Store:TryConsumeInk(id, 70)).toBe(true)
			t.expect(h.Store:GetInk(id)).toBe(30)
			t.expect(h.Store:TryConsumeInk(id, 31)).toBe(false)
			t.expect(h.Store:GetInk(id)).toBe(30)
			h.Store:AddInk(id, 500)
			t.expect(h.Store:GetInk(id)).toBe(INK.Max)
			h.Store:AddInk(id, -500)
			t.expect(h.Store:GetInk(id)).toBe(0)
			for _, bad in { -1, 0 / 0, math.huge } do
				t.expect(function()
					h.Store:TryConsumeInk(id, bad)
				end).toThrow("amount")
			end
			t.expect(function()
				h.Store:AddInk(id, 0 / 0)
			end).toThrow("amount")
			h.Folder:Destroy()
		end)

		t.it("refills a kid at 9/s only after 0.9 s without ink use (also in the air)", function()
			local h = harness()
			local _, id = spawnPlayer(h) -- KidAir
			h.Store:TryConsumeInk(id, 50)
			h.Advance(0.85)
			t.expect(h.Store:GetInk(id)).toBeCloseTo(50, 1e-9)
			h.Store:MarkInkUse(id)
			h.Advance(0.85)
			t.expect(h.Store:GetInk(id)).toBeCloseTo(50, 1e-9)
			h.Advance(0.05 + 1)
			-- 0.9 s after the mark, then ~1 s at 9/s.
			t.expect(h.Store:GetInk(id)).toBeCloseTo(50 + INK.RefillKid * 1, 0.2)
			h.Folder:Destroy()
		end)

		t.it("refills by state: exposed squid 4.5/s (no delay), swimming 42/s, none while locked or dead", function()
			local h = harness()
			local _, id = spawnPlayer(h)
			local function refillOver(state: number, seconds: number): number
				t.expect(h.Store:SetState(id, state, "test")).toBe(true)
				h.Store:TryConsumeInk(id, h.Store:GetInk(id)) -- empty and mark use
				h.Advance(seconds)
				return h.Store:GetInk(id)
			end
			t.expect(refillOver(Id.SquidDry, 1)).toBeCloseTo(INK.RefillSquidExposed, 0.1)
			t.expect(refillOver(Id.SquidSwimming, 1)).toBeCloseTo(INK.RefillSubmerged, 0.1)
			t.expect(refillOver(Id.KidGround, 0.5)).toBeCloseTo(0, 1e-9)
			t.expect(refillOver(Id.DodgeRoll, 2)).toBeCloseTo(0, 1e-9)
			h.Store:SetState(id, Id.KidGround, "test")
			h.Store:AddModifier(id, "InkRefillLocked", 10)
			h.Store:TryConsumeInk(id, h.Store:GetInk(id))
			h.Advance(2)
			t.expect(h.Store:GetInk(id)).toBe(0)
			h.Store:RemoveModifier(id, "InkRefillLocked")
			h.Store:SetState(id, Id.Dead, "test")
			h.Advance(2)
			t.expect(h.Store:GetInk(id)).toBe(0)
			h.Folder:Destroy()
		end)

		t.it("publishes the Ink attribute quantised and at most every InkAttributeInterval", function()
			local h = harness()
			local _, id, model = spawnPlayer(h)
			local record = recordOf(h, id)
			h.Store:SetState(id, Id.SquidSwimming, "test")
			h.Store:TryConsumeInk(id, 80)
			-- 60 ticks of refill in 1 s; every write changes the value, so count the changes.
			local writes, lastWriteAt = 0, -math.huge
			local previous = record:GetAttribute(ATTR.Ink)
			for _ = 1, 60 do
				h.Advance(1 / 60)
				local current = record:GetAttribute(ATTR.Ink)
				if current ~= previous then
					writes += 1
					t.expect(h.Now.Value - lastWriteAt).toBeGreaterThanOrEqual(NetworkConfig.InkAttributeInterval - 1e-6)
					lastWriteAt = h.Now.Value
					previous = current
				end
			end
			t.expect(writes).toBeGreaterThan(5)
			t.expect(writes).toBeLessThanOrEqual(math.ceil(1 / NetworkConfig.InkAttributeInterval) + 1)
			local value = record:GetAttribute(ATTR.Ink) :: number
			t.expect(math.abs(value * 10 - math.floor(value * 10 + 0.5))).toBeLessThan(1e-6)
			t.expect(value).toBeCloseTo(h.Store:GetInk(id), 0.1 + INK.RefillSubmerged * NetworkConfig.InkAttributeInterval)
			model:Destroy()
			h.Folder:Destroy()
		end)

		t.it("refills to full on (re)spawn", function()
			local h = harness()
			local _, id, model = spawnPlayer(h)
			h.Store:TryConsumeInk(id, 90)
			local fresh = Instance.new("Model")
			h.Store:AttachCharacter(id, fresh, nil)
			t.expect(h.Store:GetInk(id)).toBe(INK.Max)
			model:Destroy()
			fresh:Destroy()
			h.Folder:Destroy()
		end)
	end)

	t.describe("state requests", function()
		t.it("confirms a valid request by writing the State attribute", function()
			local h = harness()
			local player, id = spawnPlayer(h)
			local asked: number? = nil
			h.Store:SetStateRequestValidator(function(_id: number, requested: number): (boolean, string?)
				asked = requested
				return true, nil
			end)
			local ok, correction = request(h, player, 1, Id.KidGround)
			t.expect(ok).toBe(true)
			t.expect(correction).toBeNil()
			t.expect(asked).toBe(Id.KidGround)
			t.expect(recordOf(h, id):GetAttribute(ATTR.State)).toBe(Id.KidGround)
			-- Re-requesting the current state is a silent no-op.
			local again = request(h, player, 2, Id.KidGround)
			t.expect(again).toBe(true)
			h.Folder:Destroy()
		end)

		t.it("drops stale sequences and corrects sequence jumps", function()
			local h = harness()
			local player = spawnPlayer(h)
			t.expect((request(h, player, 5, Id.KidGround))).toBe(true)
			local stale, staleCorrection = request(h, player, 5, Id.KidAir)
			t.expect(stale).toBe(false)
			t.expect(staleCorrection).toBeNil()
			t.expect(hasReport(h, "Character.Sequence")).toBe(true)
			local _, jump = request(h, player, 5 + NetworkConfig.MaxSequenceJump + 1, Id.KidAir)
			t.expect(jump and jump.Reason).toBe("SequenceJump")
			t.expect(jump and jump.State).toBe(Id.KidGround)
			h.Folder:Destroy()
		end)

		t.it("rejects malformed payloads, clock skew and server-owned states", function()
			local h = harness()
			local player, id = spawnPlayer(h)
			t.expect((h.Store:HandleStateRequest(player, "nope"))).toBe(false)
			t.expect((h.Store:HandleStateRequest(player, { Seq = 1.5, State = 1, ClientTime = SERVER_TIME }))).toBe(false)
			local _, invalid = request(h, player, 1, 77)
			t.expect(invalid and invalid.Reason).toBe("InvalidState")
			local _, skew = request(h, player, 2, Id.KidGround, SERVER_TIME + NetworkConfig.MaxClientTimeSkew + 0.5)
			t.expect(skew and skew.Reason).toBe("ClockSkew")
			local _, owned = request(h, player, 3, Id.Dead)
			t.expect(owned and owned.Reason).toBe("NotRequestable")
			t.expect(owned and owned.State).toBe(Id.KidAir)
			t.expect(h.Store:GetState(id)).toBe(Id.KidAir)
			t.expect(hasReport(h, "Character.StateOwnership")).toBe(true)
			t.expect(hasReport(h, "Character.ClockSkew")).toBe(true)
			local stranger = fakePlayer("Nobody", 99)
			t.expect((request(h, stranger, 1, Id.KidGround))).toBe(false)
			h.Folder:Destroy()
		end)

		t.it("corrects illegal transitions and validator rejections with the authoritative state", function()
			local h = harness()
			local player, id = spawnPlayer(h)
			h.Store:SetStateRequestValidator(function(_id: number, requested: number): (boolean, string?)
				if requested == Id.SquidSwimming then
					return false, "NoFriendlyInk"
				end
				return true, nil
			end)
			local ok, rejected = request(h, player, 1, Id.SquidSwimming)
			t.expect(ok).toBe(false)
			t.expect(rejected and rejected.Reason).toBe("NoFriendlyInk")
			t.expect(rejected and rejected.Seq).toBe(1)
			t.expect(h.Store:GetState(id)).toBe(Id.KidAir)
			t.expect(hasReport(h, "Movement.State")).toBe(true)

			h.Store:SetState(id, Id.Dead, "test")
			local _, illegal = request(h, player, 2, Id.KidGround)
			t.expect(illegal and illegal.Reason).toBe("IllegalTransition")
			t.expect(illegal and illegal.State).toBe(Id.Dead)
			t.expect(h.Store:GetState(id)).toBe(Id.Dead)
			h.Folder:Destroy()
		end)

		t.it("marks a client ready once", function()
			local h = harness()
			local player, id = spawnPlayer(h)
			local fired = 0
			h.Store.ClientReady:Connect(function()
				fired += 1
			end)
			t.expect(h.Store:MarkClientReady(player)).toBe(true)
			t.expect(h.Store:MarkClientReady(player)).toBe(false)
			t.expect(h.Store:IsClientReady(id)).toBe(true)
			t.expect(fired).toBe(1)
			h.Folder:Destroy()
		end)
	end)
end
