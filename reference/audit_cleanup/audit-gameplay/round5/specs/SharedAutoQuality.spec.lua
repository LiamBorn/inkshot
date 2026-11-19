--!strict
--[[
	Audit/Gameplay/SharedAutoQuality (audit 2026-11-13, Round 5, client_gameplay#8; reference/audit_cleanup/
	audit-gameplay/CHANGES.md "Round 5"): one meaning of "Auto" graphics quality behind the switch SharedAuto on
	FXController.Quality. Off (unset): the helpers give nil and every caller (FX, shots, puppets, paint, diagnostics)
	keeps its own rule. On: the Roblox graphics level the player set wins, else the screen (Small Low, Medium Medium,
	Large High). Pinned for whichever value the switch has in the place; the "on" case runs on a compiled copy.
]]

local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)

local MODULE = StarterPlayer.StarterPlayerScripts.Client.Controllers.FXController.Quality
local Quality = require(MODULE) :: any

local TIERS = { Low = true, Medium = true, High = true }

-- Quality compiled from its Source with `script` = a detached copy whose SharedAuto is `on`.
local function loadWith(on: boolean): (any, Instance)
	local copy = MODULE:Clone()
	copy:SetAttribute("SharedAuto", on)
	local chunk = (loadstring :: any)((MODULE :: any).Source, "=Quality (spec copy)")
	setfenv(chunk, setmetatable({ script = copy }, { __index = getfenv() }))
	return chunk(), copy
end

return function(t: TestKit.Context)
	t.describe("FXController.Quality: the shared Auto tier (client_gameplay#8)", function()
		t.it("maps a screen size to a tier", function()
			t.expect(Quality.deviceTier("Small")).toBe("Low")
			t.expect(Quality.deviceTier("Medium")).toBe("Medium")
			t.expect(Quality.deviceTier("Large")).toBe("High")
			t.expect(Quality.deviceTier(nil)).toBe("High")
			local ok, small = pcall(function(): any
				return (Enum :: any).DisplaySize.Small
			end)
			if ok then
				t.expect(Quality.deviceTier(small)).toBe("Low")
			end
		end)

		t.it("resolve: a device tier fills in for Automatic only", function()
			local rules = { Default = "Medium", LowMax = 3, MediumMax = 6 }
			t.expect(Quality.resolve("Auto", nil, rules)).toBe("Medium") -- today's rule
			t.expect(Quality.resolve("Auto", nil, rules, "Low")).toBe("Low")
			t.expect(Quality.resolve("Auto", nil, rules, "High")).toBe("High")
			t.expect(Quality.resolve("Auto", 2, rules, "High")).toBe("Low") -- the Roblox level the player set wins
			t.expect(Quality.resolve("Auto", 9, rules, "Low")).toBe("High")
			t.expect(Quality.resolve("High", nil, rules, "Low")).toBe("High") -- an explicit setting wins
			t.expect(Quality.resolve("Low", 9, rules, "High")).toBe("Low")
		end)

		t.it("follows the switch in the place: nil while it is off, a tier while it is on", function()
			if MODULE:GetAttribute("SharedAuto") == true then
				t.expect(TIERS[Quality.sharedDevice()]).toBe(true)
				t.expect(TIERS[Quality.sharedAuto()]).toBe(true)
			else
				t.expect(Quality.sharedDevice()).toBeNil()
				t.expect(Quality.sharedAuto()).toBeNil()
			end
		end)

		t.it("on (a compiled copy): both helpers give a tier; off: nil", function()
			local on, onCopy = loadWith(true)
			t.expect(TIERS[on.sharedDevice()]).toBe(true)
			t.expect(TIERS[on.sharedAuto()]).toBe(true)
			onCopy:Destroy()
			local off, offCopy = loadWith(false)
			t.expect(off.sharedDevice()).toBeNil()
			t.expect(off.sharedAuto()).toBeNil()
			offCopy:Destroy()
		end)
	end)
end
