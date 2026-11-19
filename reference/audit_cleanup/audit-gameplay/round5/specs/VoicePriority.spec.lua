--!strict
--[[
	Audit/Gameplay/VoicePriority (audit 2026-11-13, Round 5, client_gameplay#57 + #58; reference/audit_cleanup/
	audit-gameplay/CHANGES.md "Round 5"): VoiceAllocator's kept voices and HasRoom, used by AudioController's switch
	VoicePriority. Without kept voices nothing changes (the oldest is stolen, as before). A kept voice (the player's own
	2D sound) is never stolen for a voice that is not kept; a kept newcomer may replace the oldest kept one of its kind.
	HasRoom: a new voice would start without stealing (a stolen loop restarts only then). AudioController:CanRestartLoop
	is false while the switch is off.
]]

local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)

local Controllers = StarterPlayer.StarterPlayerScripts.Client.Controllers
local VoiceAllocator = require(Controllers.AudioController.VoiceAllocator) :: any

local OPTIONS = { MaxVoices = 3, MaxLoops = 2, DefaultMax = 6, DefaultMinGap = 0 }

return function(t: TestKit.Context)
	t.describe("VoiceAllocator kept voices (client_gameplay#57)", function()
		t.it("without kept voices the oldest one-shot is stolen, as before", function()
			local a = VoiceAllocator.new(OPTIONS)
			a:Add(1, "Hit", 1, false)
			a:Add(2, "Shot", 2, false)
			a:Add(3, "Shot", 3, false)
			local admission = a:Admit("Splat", {}, 4, false)
			t.expect(admission.Allowed).toBe(true)
			t.expect(admission.Stolen).toEqual({ 1 })
		end)

		t.it("a kept voice is passed over for a newcomer that is not kept", function()
			local a = VoiceAllocator.new(OPTIONS)
			a:Add(1, "Hurt", 1, false, true) -- the player's own 2D sound, the oldest
			a:Add(2, "Shot", 2, false)
			a:Add(3, "Shot", 3, false)
			local admission = a:Admit("Splat", {}, 4, false)
			t.expect(admission.Stolen).toEqual({ 2 })
			t.expect(a:Has(1)).toBe(true)
		end)

		t.it("with only kept voices left: a plain newcomer steals nothing, a kept one takes the oldest kept", function()
			local a = VoiceAllocator.new(OPTIONS)
			a:Add(1, "Hurt", 1, false, true)
			a:Add(2, "Hit", 2, false, true)
			a:Add(3, "Ui", 3, false, true)
			local plain = a:Admit("Splat", {}, 4, false)
			t.expect(plain.Allowed).toBe(true)
			t.expect(#plain.Stolen).toBe(0)
			local kept = a:Admit("Hit", {}, 5, false, true)
			t.expect(kept.Stolen).toEqual({ 1 })
		end)
	end)

	t.describe("VoiceAllocator.HasRoom (client_gameplay#58)", function()
		t.it("is true only while the cue's Max and the loop cap both have room", function()
			local a = VoiceAllocator.new(OPTIONS)
			local charge = { Max = 2 }
			t.expect(a:HasRoom("ChargerCharge", charge, true)).toBe(true)
			a:Add(1, "ChargerCharge", 1, true)
			t.expect(a:HasRoom("ChargerCharge", charge, true)).toBe(true)
			a:Add(2, "ChargerCharge", 2, true)
			t.expect(a:HasRoom("ChargerCharge", charge, true)).toBe(false) -- its Max
			a:Remove(2)
			a:Add(3, "Swim", 3, true)
			t.expect(a:HasRoom("ChargerCharge", charge, true)).toBe(false) -- the loop cap (2)
			a:Remove(3)
			t.expect(a:HasRoom("ChargerCharge", charge, true)).toBe(true)
		end)
	end)

	t.describe("AudioController.CanRestartLoop", function()
		t.it("is false while the switch VoicePriority is off", function()
			if Controllers.AudioController:GetAttribute("VoicePriority") == true then
				return -- on in the place: CanRestartLoop then answers from HasRoom (covered above)
			end
			local AudioController = require(Controllers.AudioController) :: any
			t.expect(AudioController:CanRestartLoop("ChargerCharge")).toBe(false)
		end)
	end)
end
