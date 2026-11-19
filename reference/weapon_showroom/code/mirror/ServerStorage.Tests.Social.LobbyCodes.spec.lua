--!strict
-- LobbyCodes + local CodeRegistry (Chat 21): 5-character room codes from the INKWAVE alphabet,
-- uniqueness, exhaustion, normalisation of typed codes.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local QueueConfig = require(ReplicatedStorage.Shared.Config.QueueConfig)
local Matchmaking = ServerScriptService.Server.Services.MatchmakingService
local CodeRegistry = require(Matchmaking.CodeRegistry)
local LobbyCodes = require(Matchmaking.LobbyCodes)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local ALPHABET = QueueConfig.Custom.CodeAlphabet

return function(t: TestKit.Context)
	t.describe("alphabet", function()
		t.it("is the 28-character INKWAVE alphabet without ambiguous or WASD characters", function()
			t.expect(ALPHABET).toBe("BCEFGHJKLMNPQRTUVXYZ23456789")
			t.expect(#ALPHABET).toBe(28)
			for _, forbidden in { "O", "0", "I", "1", "W", "A", "S", "D" } do
				t.expect((string.find(ALPHABET, forbidden, 1, true))).toBeNil()
			end
			t.expect(QueueConfig.Custom.CodeLength).toBe(5)
		end)
	end)

	t.describe("generation", function()
		t.it("draws 5-character codes only from the alphabet", function()
			local rng = Random.new(1)
			for _ = 1, 500 do
				local code = LobbyCodes.Generate(rng, function()
					return false
				end) :: string
				t.expect(#code).toBe(5)
				t.expect(LobbyCodes.IsValid(code)).toBe(true)
				for index = 1, #code do
					t.expect((string.find(ALPHABET, string.sub(code, index, index), 1, true))).never.toBeNil()
				end
			end
		end)

		t.it("never hands out a code that is already taken", function()
			local rng = Random.new(2)
			local registry = CodeRegistry.newLocal()
			local seen: { [string]: boolean } = {}
			for _ = 1, 2000 do
				local code = LobbyCodes.Generate(rng, function(candidate: string): boolean
					return registry:IsTaken(candidate)
				end) :: string
				t.expect(seen[code]).toBeNil()
				seen[code] = true
				t.expect(registry:Reserve(code)).toBe(true)
			end
		end)

		t.it("retries collisions and gives up when the space is exhausted", function()
			local rng = Random.new(3)
			local taken: { [string]: boolean } = { B = true }
			local options = { Alphabet = "BC", Length = 1, Attempts = 64 }
			local code = LobbyCodes.Generate(rng, function(candidate: string): boolean
				return taken[candidate] == true
			end, options)
			t.expect(code).toBe("C")
			taken.C = true
			t.expect(LobbyCodes.Generate(rng, function(candidate: string): boolean
				return taken[candidate] == true
			end, options)).toBeNil()
		end)

		t.it("is deterministic for a seed", function()
			local never = function(): boolean
				return false
			end
			local a, b = Random.new(99), Random.new(99)
			for _ = 1, 20 do
				t.expect(LobbyCodes.Generate(a, never)).toBe(LobbyCodes.Generate(b, never))
			end
		end)
	end)

	t.describe("normalisation", function()
		t.it("accepts lower case, spaces and dashes", function()
			t.expect(LobbyCodes.Normalize("bcefg")).toBe("BCEFG")
			t.expect(LobbyCodes.Normalize(" bc-ef g ")).toBe("BCEFG")
			t.expect(LobbyCodes.Normalize("23456")).toBe("23456")
		end)

		t.it("rejects anything that cannot be a code", function()
			local bad: { any } = { "ABCDE", "BCEF", "BCEFGH", "BCEF0", "BCEFI", "", 12345, nil, {}, string.rep("B", 40) }
			for _, input in bad do
				t.expect(LobbyCodes.Normalize(input)).toBeNil()
			end
			t.expect(LobbyCodes.IsValid("bcefg")).toBe(false) -- IsValid wants the canonical form
		end)
	end)

	t.describe("local registry", function()
		t.it("reserves, refuses duplicates and releases", function()
			local registry = CodeRegistry.newLocal()
			t.expect(registry.Kind).toBe("Local")
			t.expect(registry:Reserve("BCEFG")).toBe(true)
			t.expect(registry:Reserve("BCEFG")).toBe(false)
			t.expect(registry:IsTaken("BCEFG")).toBe(true)
			t.expect(registry:ConfirmAsync("BCEFG")).toBe(true)
			registry:Release("BCEFG")
			t.expect(registry:IsTaken("BCEFG")).toBe(false)
			t.expect(registry:LookupAsync("BCEFG")).toBeNil()
		end)
	end)
end
