--!strict
-- (2026-10-12, live fix "streaming pop"; reference/live_fix_streaming/CHANGES.md) Tests for
-- CharacterService/KeepStreamed: combatant character models are ModelStreamingMode Persistent after a spawn (bots
-- before they are parented; players' characters one deferred step after they are in the world, so a ChildAdded
-- listener like RespawnService.ClientArea's still sees the default mode), plus a source check that CharacterService
-- applies it on both spawn paths. Edit mode, plain folders stand in for the Workspace (deferred signals: flush()).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local CharacterRig = require(ReplicatedStorage.Shared.Movement.CharacterRig)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local Services = ServerScriptService.Server.Services
local KeepStreamed = require(Services.CharacterService.KeepStreamed)

local PERSISTENT = Enum.ModelStreamingMode.Persistent
local DEFAULT = Enum.ModelStreamingMode.Default

local function flush()
	task.wait()
end

return function(t: TestKit.Context)
	local world: Folder
	local seen: { [Instance]: Enum.ModelStreamingMode }
	local listener: RBXScriptConnection
	t.beforeEach(function()
		world = Instance.new("Folder")
		world.Name = "KeepStreamedSpecWorld"
		seen = {}
		-- like RespawnService.ClientArea: reads the mode of each model added to the world when its handler runs
		listener = world.ChildAdded:Connect(function(child)
			if child:IsA("Model") then
				seen[child] = child.ModelStreamingMode
			end
		end)
	end)
	t.afterEach(function()
		listener:Disconnect()
		world:Destroy()
	end)

	t.it("apply makes a bot rig Persistent before it is parented", function()
		local model = CharacterRig.BuildBotCharacter("KeepStreamedSpecBot")
		t.expect(model.ModelStreamingMode).never.toBe(PERSISTENT)
		KeepStreamed.apply(model)
		t.expect(model.ModelStreamingMode).toBe(PERSISTENT)
		KeepStreamed.apply(model) -- idempotent
		t.expect(model.ModelStreamingMode).toBe(PERSISTENT)
		model:Destroy()
	end)

	t.it("a character already in the world turns Persistent one deferred step later, after ChildAdded listeners", function()
		local model = Instance.new("Model")
		model.Name = "PlayerCharacter"
		model.Parent = world -- the engine parents it, then CharacterAdded runs
		KeepStreamed.applyInWorld(model, function(): boolean
			return true
		end, world)
		t.expect(model.ModelStreamingMode).toBe(DEFAULT) -- not in the same step
		flush()
		t.expect(model.ModelStreamingMode).toBe(PERSISTENT)
		t.expect(seen[model]).toBe(DEFAULT) -- the "new map" listener never saw a Persistent model
	end)

	t.it("a character parented after the call turns Persistent only once it is in the world", function()
		local model = Instance.new("Model")
		model.Name = "LateCharacter"
		KeepStreamed.applyInWorld(model, function(): boolean
			return true
		end, world)
		flush()
		flush()
		t.expect(model.ModelStreamingMode).toBe(DEFAULT)
		model.Parent = world
		flush()
		flush()
		t.expect(model.ModelStreamingMode).toBe(PERSISTENT)
		t.expect(seen[model]).toBe(DEFAULT)
	end)

	t.it("leaves a model that is no longer the player's character alone, and can be cancelled", function()
		local stale = Instance.new("Model")
		stale.Parent = world
		KeepStreamed.applyInWorld(stale, function(): boolean
			return false
		end, world)
		local cancelled = Instance.new("Model")
		cancelled.Parent = world
		local cancel = KeepStreamed.applyInWorld(cancelled, function(): boolean
			return true
		end, world)
		cancel()
		flush()
		t.expect(stale.ModelStreamingMode).toBe(DEFAULT)
		t.expect(cancelled.ModelStreamingMode).toBe(DEFAULT)
	end)

	-- Source is plugin-only: in a playtest's server VM (DevBridge RunTests) this check is skipped
	local readable, source = pcall(function(): string
		return (Services.CharacterService :: ModuleScript).Source
	end)
	if not readable then
		t.skip("CharacterService applies it on both spawn paths (needs Source: Edit mode)", function() end)
		return
	end
	t.it("CharacterService applies it to bots before parenting and to players' characters", function()
		local applyAt = string.find(source, "KeepStreamed.apply(model)", 1, true)
		local parentAt = string.find(source, "model.Parent = getBotFolder()", 1, true)
		t.expect(applyAt).never.toBeNil()
		t.expect(parentAt).never.toBeNil()
		if applyAt ~= nil and parentAt ~= nil then
			t.expect(applyAt < parentAt).toBe(true)
		end
		local addedAt = string.find(source, "local function onCharacterAdded", 1, true)
		local inWorldAt = string.find(source, "KeepStreamed.applyInWorld(model", 1, true)
		t.expect(addedAt).never.toBeNil()
		t.expect(inWorldAt).never.toBeNil()
		if addedAt ~= nil and inWorldAt ~= nil then
			t.expect(inWorldAt > addedAt).toBe(true)
		end
	end)
end
