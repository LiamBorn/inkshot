--!strict
-- (2026-10-12, live fix "streaming pop"; reference/live_fix_streaming/CHANGES.md) Tests for
-- CharacterVisualController/SpawnPop: a puppet bound again plays the spawn pop only when the combatant's life ended in
-- between, never because a living combatant's root streamed out and back in. Pure (a fake clock, plain folders as
-- records); the last group drives the real Binder the way CharacterVisualController wires it.
-- The place uses deferred signals, so record changes watched while unbound are followed by flush() (one task.wait()).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")

local CharacterState = require(ReplicatedStorage.Shared.Types.CharacterState)
local Controllers = StarterPlayer.StarterPlayerScripts.Client.Controllers
local Binder = require(Controllers.CharacterVisualController.Binder)
local SpawnPop = require(Controllers.CharacterVisualController.SpawnPop)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local ID = CharacterState.Id
local WINDOW = 11

type Clock = { Now: number }

local function flush()
	task.wait()
end

local function newRecord(id: number, state: number): Folder
	local record = Instance.new("Folder")
	record.Name = tostring(id)
	record:SetAttribute("Id", id)
	record:SetAttribute("State", state)
	record:SetAttribute("Alive", CharacterState.GetInfo(state).Alive)
	return record
end

local function setState(record: Instance, state: number)
	record:SetAttribute("State", state)
	record:SetAttribute("Alive", CharacterState.GetInfo(state).Alive)
end

local function tracker(clock: Clock): SpawnPop.SpawnPop
	return SpawnPop.new(WINDOW, function(): number
		return clock.Now
	end)
end

return function(t: TestKit.Context)
	t.describe("rules", function()
		local clock: Clock
		local pops: SpawnPop.SpawnPop
		local parent: Folder
		t.beforeEach(function()
			clock = { Now = 100 }
			pops = tracker(clock)
			parent = Instance.new("Folder")
			parent.Name = "SpawnPopSpec"
		end)
		t.afterEach(function()
			pops:Destroy()
			parent:Destroy()
		end)

		t.it("a first bind never pops", function()
			local record = newRecord(1, ID.KidAir)
			record.Parent = parent
			t.expect(pops:Bind(1, record, ID.KidAir)).toBe(false)
		end)

		t.it("a rebind of the same living combatant without a death plays no spawn pop", function()
			local record = newRecord(2, ID.KidGround)
			record.Parent = parent
			pops:Bind(2, record, ID.KidGround)
			clock.Now += 0.2
			pops:Unbind(2, record, ID.KidGround) -- the root streamed out
			setState(record, ID.SquidSwimming) -- alive states only meanwhile
			flush()
			clock.Now += 3
			t.expect(pops:Bind(2, record, ID.SquidSwimming)).toBe(false) -- ... and back in
			local stats = pops:GetStats()
			t.expect(stats.Rebinds).toBe(1)
			t.expect(stats.Pops).toBe(0)
			t.expect(stats.Skipped).toBe(1)
		end)

		t.it("a real respawn still pops: dead when the puppet was lost", function()
			local record = newRecord(3, ID.KidGround)
			record.Parent = parent
			pops:Bind(3, record, ID.KidGround)
			pops:State(3, ID.KidGround, ID.Dead)
			setState(record, ID.Dead)
			pops:Unbind(3, record, ID.Dead) -- the old model is removed
			clock.Now += 4
			setState(record, ID.KidAir) -- the new life on a new model
			t.expect(pops:Bind(3, record, ID.KidAir)).toBe(true)
			t.expect(pops:GetStats().Pops).toBe(1)
		end)

		t.it("a death seen on the record while the puppet was unbound pops at the rebind", function()
			local record = newRecord(4, ID.KidGround)
			record.Parent = parent
			pops:Bind(4, record, ID.KidGround)
			pops:Unbind(4, record, ID.KidGround) -- streamed out while alive
			setState(record, ID.Dead)
			flush()
			setState(record, ID.Respawning)
			flush()
			setState(record, ID.KidAir)
			flush()
			clock.Now += 5
			t.expect(pops:Bind(4, record, ID.KidAir)).toBe(true)
		end)

		t.it("a despawn (None) while unbound pops at the rebind", function()
			local record = newRecord(5, ID.KidGround)
			record.Parent = parent
			pops:Bind(5, record, ID.KidGround)
			pops:Unbind(5, record, ID.KidGround)
			setState(record, ID.None)
			flush()
			setState(record, ID.KidAir)
			flush()
			t.expect(pops:Bind(5, record, ID.KidAir)).toBe(true)
		end)

		t.it("a death that came and went while still bound (before the model swap) pops", function()
			local record = newRecord(6, ID.KidGround)
			record.Parent = parent
			pops:Bind(6, record, ID.KidGround)
			pops:State(6, ID.KidGround, ID.Dead)
			pops:State(6, ID.Dead, ID.KidAir) -- the new life's state arrived before the old model left
			pops:Unbind(6, record, ID.KidAir)
			t.expect(pops:Bind(6, record, ID.KidAir)).toBe(true)
		end)

		t.it("a dead body bound and then swapped for a new model pops", function()
			local record = newRecord(7, ID.Dead)
			record.Parent = parent
			pops:Bind(7, record, ID.Dead)
			pops:State(7, ID.Dead, ID.KidAir)
			pops:Unbind(7, record, ID.KidAir)
			t.expect(pops:Bind(7, record, ID.KidAir)).toBe(true)
		end)

		t.it("a first bind on None that comes alive, then streams out and back, does not pop", function()
			local record = newRecord(8, ID.None)
			record.Parent = parent
			pops:Bind(8, record, ID.None)
			pops:State(8, ID.None, ID.KidAir) -- the first spawn's state (the animator pops it)
			pops:Unbind(8, record, ID.KidAir)
			t.expect(pops:Bind(8, record, ID.KidAir)).toBe(false)
		end)

		t.it("never pops outside the window, while dead, or after a cleared loss", function()
			local record = newRecord(9, ID.KidGround)
			record.Parent = parent
			pops:Bind(9, record, ID.KidGround)
			pops:State(9, ID.KidGround, ID.Dead)
			pops:Unbind(9, record, ID.Dead)
			clock.Now += WINDOW + 0.5
			t.expect(pops:Bind(9, record, ID.KidAir)).toBe(false) -- too late
			pops:State(9, ID.KidAir, ID.Dead)
			pops:Unbind(9, record, ID.Dead)
			t.expect(pops:Bind(9, record, ID.Dead)).toBe(false) -- a dead body streamed back: nothing to pop
			pops:Unbind(9, record, ID.Dead)
			t.expect(pops:Bind(9, record, ID.KidAir)).toBe(true) -- the loss started on a dead body
			t.expect(pops:Bind(9, record, ID.KidAir)).toBe(false) -- consumed: no loss left
		end)

		t.it("a record that left or was replaced counts as a new life", function()
			local record = newRecord(10, ID.KidGround)
			record.Parent = parent
			pops:Bind(10, record, ID.KidGround)
			pops:Unbind(10, record, ID.KidGround)
			local replacement = newRecord(10, ID.KidAir)
			replacement.Parent = parent
			t.expect(pops:Bind(10, replacement, ID.KidAir)).toBe(true)
			pops:Unbind(10, replacement, ID.KidAir)
			replacement.Parent = nil
			t.expect(pops:Bind(10, replacement, ID.KidAir)).toBe(false) -- unbound while it was there: same life
			replacement.Parent = nil
			pops:Unbind(10, replacement, ID.KidAir) -- unbound because it left
			t.expect(pops:Bind(10, replacement, ID.KidAir)).toBe(true)
		end)

		t.it("a death after the rebind is the bound path's (State), and Destroy drops a pending loss", function()
			local record = newRecord(11, ID.KidGround)
			record.Parent = parent
			pops:Bind(11, record, ID.KidGround)
			pops:Unbind(11, record, ID.KidGround)
			t.expect(pops:Bind(11, record, ID.KidGround)).toBe(false)
			setState(record, ID.Dead) -- after the rebind: the bound path (State) owns it now
			flush()
			setState(record, ID.KidAir)
			flush()
			pops:Unbind(11, record, ID.KidAir)
			t.expect(pops:Bind(11, record, ID.KidAir)).toBe(false)
			pops:Unbind(11, record, ID.KidAir)
			pops:Destroy()
			setState(record, ID.Dead)
			flush()
			t.expect(pops:Bind(11, record, ID.KidAir)).toBe(false) -- Destroy dropped the loss
		end)
	end)

	t.describe("with the Binder", function()
		type Rig = {
			Root: Folder,
			Combatants: Folder,
			Bots: Folder,
			Binder: Binder.Binder,
			Pops: SpawnPop.SpawnPop,
			States: { [number]: number },
			Popped: { number },
		}
		local rig: Rig

		local function stateOf(record: Instance): number
			local value = record:GetAttribute("State")
			return if CharacterState.IsValidId(value) then value :: number else ID.None
		end

		t.beforeEach(function()
			local root = Instance.new("Folder")
			root.Name = "SpawnPopBinderSpec"
			local replicated = Instance.new("Folder")
			replicated.Name = "FakeReplicatedStorage"
			replicated.Parent = root
			local world = Instance.new("Folder")
			world.Name = "FakeWorkspace"
			world.Parent = root
			local combatants = Instance.new("Folder")
			combatants.Name = "Combatants"
			combatants.Parent = replicated
			local bots = Instance.new("Folder")
			bots.Name = "BotCharacters"
			bots.Parent = world
			local pops = SpawnPop.new(WINDOW)
			local states: { [number]: number } = {}
			local popped: { number } = {}
			local watches: { [number]: RBXScriptConnection } = {}
			-- wired like CharacterVisualController onBind / onAttribute / onUnbind
			local binder = Binder.new({
				CombatantsParent = replicated,
				BotsParent = world,
				Players = nil,
				OnBind = function(binding)
					local record = binding.Record
					states[binding.Id] = stateOf(record)
					if pops:Bind(binding.Id, record, states[binding.Id]) then
						table.insert(popped, binding.Id)
					end
					watches[binding.Id] = record:GetAttributeChangedSignal("State"):Connect(function()
						local previous = states[binding.Id]
						states[binding.Id] = stateOf(record)
						pops:State(binding.Id, previous, states[binding.Id])
					end)
				end,
				OnUnbind = function(binding)
					local watch = watches[binding.Id]
					watches[binding.Id] = nil
					if watch ~= nil then
						watch:Disconnect()
					end
					pops:Unbind(binding.Id, binding.Record, stateOf(binding.Record))
				end,
			})
			binder:Start()
			flush()
			rig = {
				Root = root,
				Combatants = combatants,
				Bots = bots,
				Binder = binder,
				Pops = pops,
				States = states,
				Popped = popped,
			}
		end)
		t.afterEach(function()
			rig.Binder:Destroy()
			rig.Pops:Destroy()
			rig.Root:Destroy()
		end)

		local function character(id: number): (Model, BasePart)
			local model = Instance.new("Model")
			model.Name = "Bot" .. tostring(id)
			model:SetAttribute("CombatantId", id)
			local root = Instance.new("Part")
			root.Name = "HumanoidRootPart"
			root.Parent = model
			model.Parent = rig.Bots
			flush()
			return model, root
		end

		t.it("an enemy whose root streams out and back in keeps its puppet's life: no pop", function()
			local record = newRecord(21, ID.KidGround)
			record.Parent = rig.Combatants
			flush()
			local model, root = character(21)
			t.expect(rig.Binder:GetBinding(21)).never.toBeNil()
			root.Parent = nil -- streamed out
			flush()
			t.expect(rig.Binder:GetBinding(21)).toBeNil()
			local back = Instance.new("Part") -- streamed back in (a fresh instance)
			back.Name = "HumanoidRootPart"
			back.Parent = model
			flush()
			t.expect(rig.Binder:GetBinding(21)).never.toBeNil()
			t.expect(#rig.Popped).toBe(0)
			t.expect(rig.Pops:GetStats().Skipped).toBe(1)
		end)

		t.it("a splatted enemy that respawns on a new model pops", function()
			local record = newRecord(22, ID.KidGround)
			record.Parent = rig.Combatants
			flush()
			local first = character(22)
			setState(record, ID.Dead)
			flush()
			first:Destroy() -- RespawnService: the old model goes ...
			flush()
			setState(record, ID.KidAir) -- ... the new life (Respawning -> KidAir) ...
			flush()
			character(22) -- ... on a new model
			t.expect(rig.Binder:GetBinding(22)).never.toBeNil()
			t.expect(#rig.Popped).toBe(1)
			t.expect(rig.Popped[1]).toBe(22)
		end)

		t.it("an enemy splatted while streamed out pops when its new model comes in", function()
			local record = newRecord(23, ID.KidGround)
			record.Parent = rig.Combatants
			flush()
			local first, root = character(23)
			root.Parent = nil -- streamed out while alive
			flush()
			setState(record, ID.Dead)
			flush()
			first:Destroy()
			flush()
			setState(record, ID.KidAir)
			flush()
			character(23)
			t.expect(#rig.Popped).toBe(1)
		end)
	end)
end
