--!strict
-- SettingsSystems/Shadows (2026-11-02, FinalSettings systems; reference/final_settings/build/systems/CHANGES.md):
-- DisplaySettingsController/Shadows on a fake Lighting. Off forces GlobalShadows false; on gives back the place's own
-- value; nothing is written while shadows are on; a change made by someone else while forced off becomes the value
-- to give back and stays off; Destroy gives the value back.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)
local Signal = require(ReplicatedStorage.Shared.Utilities.Signal)

local Controllers = StarterPlayer.StarterPlayerScripts.Client.Controllers
local Shadows = require(Controllers.DisplaySettingsController.Shadows)

type Fake = { Value: boolean, Writes: number, Lighting: any }

-- A Lighting stand-in: GlobalShadows plus its changed signal (fired after every real change, like the engine's).
local function fakeLighting(initial: boolean): Fake
	local fake: Fake = { Value = initial, Writes = 0, Lighting = nil }
	local changed = Signal.new()
	fake.Lighting = setmetatable({}, {
		__index = function(_, key: string): any
			if key == "GlobalShadows" then
				return fake.Value
			elseif key == "GetPropertyChangedSignal" then
				return function(_self: any, _property: string): any
					return changed
				end
			end
			return nil
		end,
		__newindex = function(_, key: string, value: any)
			assert(key == "GlobalShadows", "unexpected write " .. key)
			fake.Writes += 1
			if fake.Value ~= value then
				fake.Value = value
				changed:Fire()
			end
		end,
	})
	return fake
end

-- someone else (a map's lighting, the showroom) writing GlobalShadows
local function external(fake: Fake, value: boolean)
	fake.Lighting.GlobalShadows = value
	task.wait() -- deferred signals
end

return function(t: TestKit.Context)
	t.describe("Shadows keeper", function()
		t.it("writes nothing while shadows are on (today's lighting)", function()
			local fake = fakeLighting(true)
			local keeper = Shadows.new(fake.Lighting)
			keeper:Set(true)
			t.expect(fake.Writes).toBe(0)
			t.expect(keeper:IsForced()).toBe(false)
			keeper:Destroy()
			t.expect(fake.Writes).toBe(0)
		end)

		t.it("off forces GlobalShadows false; on gives back the place's value", function()
			local fake = fakeLighting(true)
			local keeper = Shadows.new(fake.Lighting)
			keeper:Set(false)
			t.expect(fake.Value).toBe(false)
			t.expect(keeper:IsForced()).toBe(true)
			t.expect(keeper:GetAuthored()).toBe(true)
			keeper:Set(false) -- again: nothing new
			t.expect(fake.Writes).toBe(1)
			keeper:Set(true)
			t.expect(fake.Value).toBe(true)
			t.expect(keeper:IsForced()).toBe(false)
			keeper:Destroy()
		end)

		t.it("a place without shadows stays without them after off / on", function()
			local fake = fakeLighting(false)
			local keeper = Shadows.new(fake.Lighting)
			keeper:Set(false)
			keeper:Set(true)
			t.expect(fake.Value).toBe(false)
			t.expect(fake.Writes).toBe(0)
			keeper:Destroy()
		end)

		t.it("while forced off, someone turning shadows on is kept off and remembered", function()
			local fake = fakeLighting(false)
			local keeper = Shadows.new(fake.Lighting)
			keeper:Set(false)
			external(fake, true) -- e.g. the showroom putting the lobby's lighting back
			t.expect(fake.Value).toBe(false)
			t.expect(keeper:GetAuthored()).toBe(true)
			keeper:Set(true)
			t.expect(fake.Value).toBe(true)
			keeper:Destroy()
		end)

		t.it("while on, someone else's change becomes the value to give back", function()
			local fake = fakeLighting(true)
			local keeper = Shadows.new(fake.Lighting)
			external(fake, false) -- a map without shadows
			t.expect(keeper:GetAuthored()).toBe(false)
			keeper:Set(false)
			keeper:Set(true)
			t.expect(fake.Value).toBe(false)
			keeper:Destroy()
		end)

		t.it("Destroy gives the value back and stops following", function()
			local fake = fakeLighting(true)
			local keeper = Shadows.new(fake.Lighting)
			keeper:Set(false)
			keeper:Destroy()
			t.expect(fake.Value).toBe(true)
			external(fake, false)
			keeper:Set(false)
			t.expect(fake.Value).toBe(false)
			t.expect(fake.Writes).toBe(3) -- force, give back, the external write: nothing after Destroy
		end)

		t.it("follows the real Lighting service by default", function()
			local source = (Controllers.DisplaySettingsController.Shadows :: ModuleScript).Source
			t.expect(string.find(source, "local lighting: any = target or Lighting", 1, true)).never.toBeNil()
		end)
	end)
end
