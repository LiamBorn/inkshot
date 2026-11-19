--!strict
-- Equip/EquipCore (equip frame build, 2026-10-13; reference/equip_frame/PLAN.md §5-§7): the pure parts of
-- Controllers.EquipController — EquipModel (pre-fill, steps, single-choice skip, jump, Random, quick loadouts,
-- lock, reset), EquipSender (debounce, rate limits, flush order) and EquipMotion (curve ends, the flight path).

local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local Equip = StarterPlayer.StarterPlayerScripts.Client.Controllers.EquipController
local EquipModel = require(Equip.EquipModel)
local EquipSender = require(Equip.EquipSender)
local EquipMotion = require(Equip.EquipMotion)

local function loadouts(): { any }
	return {
		{ Primary = "InkAK", Secondary = "InkPistol", Utility = "InkGrenade", Special = "TidalSlam", Skins = { Primary = "InkAK_Koi" } },
		{ Primary = "InkBurstRifle", Secondary = "InkPistol", Utility = "InkGrenade", Special = "InkTempest", Skins = {} },
		{ Primary = "InkSniper", Secondary = "InkPistol", Utility = "InkRPG", Special = "InkTempest", Skins = {} },
		{ Primary = "InkShotgun", Secondary = "InkPistol", Utility = "InkGrenade", Special = "TidalSlam", Skins = {} },
	}
end

local CHOICES = {
	Primary = { "InkAK", "InkBurstRifle", "InkShotgun", "InkSniper" },
	Secondary = { "InkPistol" },
	Utility = { "InkGrenade", "InkRPG" },
	Special = { "TidalSlam", "InkTempest" },
}

local function fresh(selected: number?): EquipModel.State
	return EquipModel.new({ Loadouts = loadouts(), Selected = selected or 1, Choices = CHOICES })
end

return function(t: TestKit.Context)
	t.describe("EquipModel", function()
		t.it("opens pre-filled with the selected loadout, on PRIMARY", function()
			local s = fresh(2)
			t.expect(s.Phase).toBe("Pick")
			t.expect(s.Step).toBe(1)
			t.expect(EquipModel.current(s, 1)).toBe("InkBurstRifle")
			t.expect(EquipModel.current(s, 4)).toBe("InkTempest")
			t.expect(s.Changed).toBe(false)
		end)

		t.it("puts Random first only where two or more are owned", function()
			local s = fresh()
			t.expect(EquipModel.choices(s, 1)[1]).toBe("Random")
			t.expect(#EquipModel.choices(s, 1)).toBe(5)
			t.expect(#EquipModel.choices(s, 2)).toBe(1)
			t.expect(EquipModel.choices(s, 2)[1]).toBe("InkPistol")
		end)

		t.it("saves a pick into the selected loadout and skips the single-choice SECONDARY", function()
			local s = fresh()
			local r = EquipModel.pick(s, 1, "InkSniper")
			t.expect(r.Ok).toBe(true)
			t.expect(r.Saved).toBe(true)
			t.expect(r.Next).toBe(3)
			t.expect(#r.Skipped).toBe(1)
			t.expect(r.Skipped[1]).toBe(2)
			t.expect(s.Loadouts[1].Primary).toBe("InkSniper")
			t.expect(s.Loadouts[1].Skins.Primary).toBeNil() -- a new gun starts on its default skin
			t.expect(s.Loadouts[2].Primary).toBe("InkBurstRifle") -- other loadouts untouched
		end)

		t.it("is Ready after the last category, and a slot reopens it", function()
			local s = fresh()
			EquipModel.pick(s, 1, "InkAK")
			EquipModel.pick(s, 3, "InkRPG")
			local r = EquipModel.pick(s, 4, "InkTempest")
			t.expect(r.Next).toBeNil()
			t.expect(s.Phase).toBe("Ready")
			EquipModel.go(s, 1)
			t.expect(s.Phase).toBe("Pick")
			t.expect(s.Step).toBe(1)
		end)

		t.it("refuses items that are not owned or do not fit", function()
			local s = fresh()
			t.expect(EquipModel.pick(s, 1, "InkRPG").Ok).toBe(false)
			t.expect(EquipModel.pick(s, 1, "SwellRoller").Ok).toBe(false)
			t.expect(EquipModel.pick(s, 2, "Random").Ok).toBe(false)
			t.expect(s.Loadouts[1].Primary).toBe("InkAK")
		end)

		t.it("rolls Random at the lock among owned items only", function()
			local s = fresh()
			EquipModel.pick(s, 1, "Random")
			t.expect(EquipModel.current(s, 1)).toBe("Random")
			local rolled = EquipModel.lock(s, function(list)
				return list[#list]
			end)
			t.expect(rolled.Primary).toBe("InkSniper")
			t.expect(s.Loadouts[1].Primary).toBe("InkSniper")
			t.expect(s.Phase).toBe("Locked")
			t.expect(EquipModel.pick(s, 3, "InkRPG").Ok).toBe(false) -- nothing changes after the lock
			local s2 = fresh()
			EquipModel.pick(s2, 1, "Random")
			EquipModel.lock(s2, function()
				return "NotOwned"
			end)
			t.expect(s2.Loadouts[1].Primary).toBe("InkAK") -- a bad roll falls back to the first owned item
		end)

		t.it("keeps a session Random only where there is still a choice", function()
			local s = EquipModel.new({ Loadouts = loadouts(), Selected = 1, Choices = CHOICES, Random = { Primary = true, Secondary = true } })
			t.expect(s.Random.Primary).toBe(true)
			t.expect(s.Random.Secondary).toBeNil()
		end)

		t.it("swaps all four with a quick loadout and goes Ready", function()
			local s = fresh()
			EquipModel.pick(s, 1, "Random")
			t.expect(EquipModel.quick(s, 3)).toBe(true)
			t.expect(s.Selected).toBe(3)
			t.expect(s.Phase).toBe("Ready")
			t.expect(EquipModel.current(s, 1)).toBe("InkSniper")
			t.expect(EquipModel.current(s, 3)).toBe("InkRPG")
			t.expect(EquipModel.quick(s, 9)).toBe(false)
		end)

		t.it("finds the next step with a choice in both directions", function()
			local s = fresh()
			t.expect(EquipModel.next(s, 1, 1)).toBe(3)
			t.expect(EquipModel.next(s, 3, -1)).toBe(1)
			t.expect(EquipModel.next(s, 4, 1)).toBeNil()
			t.expect(EquipModel.next(s, 0, 1)).toBe(1)
		end)

		t.it("takes the server's loadouts back on reset", function()
			local s = fresh()
			EquipModel.pick(s, 1, "InkShotgun")
			EquipModel.reset(s, loadouts(), 4)
			t.expect(s.Selected).toBe(4)
			t.expect(s.Loadouts[1].Primary).toBe("InkAK")
			t.expect(s.Changed).toBe(false)
		end)
	end)

	t.describe("EquipSender", function()
		local function make(): (EquipSender.Sender, { { Name: string, Payload: any } })
			local sent: { { Name: string, Payload: any } } = {}
			local sender = EquipSender.new(function(name: string, payload: any): boolean
				table.insert(sent, { Name = name, Payload = payload })
				return true
			end)
			return sender, sent
		end

		t.it("waits the debounce and merges saves for one loadout", function()
			local sender, sent = make()
			sender:Save(1, { Index = 1, Primary = "InkAK" }, 0)
			sender:Save(1, { Index = 1, Primary = "InkSniper" }, 0.1)
			sender:Step(0.2)
			t.expect(#sent).toBe(0)
			sender:Step(0.5)
			t.expect(#sent).toBe(1)
			t.expect(sent[1].Name).toBe("RequestSaveLoadout")
			t.expect(sent[1].Payload.Primary).toBe("InkSniper")
		end)

		t.it("flushes at once, select before saves", function()
			local sender, sent = make()
			sender:Save(2, { Index = 2 }, 10)
			sender:Select(2, 10)
			sender:Flush(10)
			t.expect(sent[1].Name).toBe("RequestSelectLoadout")
			t.expect(sent[2].Name).toBe("RequestSaveLoadout")
			t.expect(sender:Pending()).toBe(0)
		end)

		t.it("never sends more saves than the server's limit (burst 4, 1 per second)", function()
			local sender, sent = make()
			for index = 1, 4 do
				sender:Save(index, { Index = index }, 0)
			end
			sender:Flush(0)
			t.expect(#sent).toBe(4)
			sender:Save(1, { Index = 1 }, 0.1)
			sender:Flush(0.2)
			t.expect(#sent).toBe(4) -- no token yet
			sender:Step(1.3)
			t.expect(#sent).toBe(5)
		end)
	end)

	t.describe("EquipMotion", function()
		t.it("lands at rest and dries to nothing", function()
			local p = EquipMotion.Presets.Splat
			local done = EquipMotion.land(EquipMotion.landEnd(p, 4) + 0.01, p, 4)
			t.expect(math.abs(done.Scale - 1) < 1e-6).toBe(true)
			t.expect(done.Alpha).toBe(1)
			t.expect(EquipMotion.land(0, p, 4).Alpha).toBe(0)
			t.expect(EquipMotion.dry(EquipMotion.dryEnd(1.5), 1.5).Alpha).toBe(0)
		end)

		t.it("keeps feedback at full speed (short)", function()
			t.expect(EquipMotion.press(0.3)).toBe(1)
			t.expect(EquipMotion.punch(0.25, 1.18, 1)).toBe(1)
			t.expect(EquipMotion.T.Fly <= 0.3).toBe(true)
			t.expect(EquipMotion.T.Interactive <= 0.2).toBe(true)
		end)

		t.it("ends the flight exactly on the slot", function()
			local from, to = Vector2.new(700, 604), Vector2.new(726, 282)
			local p, rot = EquipMotion.fly(1, from, to, 150)
			t.expect((p - to).Magnitude < 1e-6).toBe(true)
			t.expect(rot).toBe(0)
			local mid = EquipMotion.fly(0.5, from, to, 150)
			t.expect(mid.Y < to.Y).toBe(true) -- it arcs above the slot row
		end)

		t.it("flips the slot picture halfway", function()
			local _, before = EquipMotion.flip(EquipMotion.T.Flip * 0.4)
			local _, after = EquipMotion.flip(EquipMotion.T.Flip * 0.6)
			t.expect(before).toBe(false)
			t.expect(after).toBe(true)
		end)
	end)
end
