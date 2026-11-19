--!strict
--[[
	Crates/CrateOpenModel (Lobby Minimal, lm-crates 2026-10-29; reference/lobby_minimal/screens/crates/NOTES.md C5-C12,
	build record reference/lobby_minimal/build/crates/CHANGES.md): the crate frame's pure rules. Item order (lowest
	rarity first, drop order on ties), names and refunds, titles, the "Open ×N" count, the summary line, the timing plan
	(build-up 1 s, 260 / 160 ms steps, the Legendary beat) and the layout boxes (desktop / phone, 1-10 crates: inside
	the content, touch targets kept).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local Model = require(StarterPlayer.StarterPlayerScripts.Client.Controllers.CrateController.CrateOpenModel) :: any
local CrateConfig = require(ReplicatedStorage.Shared.Config.CrateConfig) :: any

-- the Koi ×5 the plan's video shows (drop order shuffled on purpose)
local function koi5(): any
	return {
		SessionId = "K5",
		CrateId = "KoiCrate",
		Items = {
			{ SkinId = "InkAK_KoiPond", ItemId = "InkAK", Rarity = "Legendary", Refund = 0 },
			{ SkinId = "InkShotgun_Bamboo", ItemId = "InkShotgun", Rarity = "Common", Refund = 2500, Dupe = true },
			{ SkinId = "InkShotgun_Lotus", ItemId = "InkShotgun", Rarity = "Rare", Refund = 0 },
			{ SkinId = "InkPistol_RiverStone", ItemId = "InkPistol", Rarity = "Common", Refund = 0 },
			{ SkinId = "InkSniper_Tide", ItemId = "InkSniper", Rarity = "Uncommon", Refund = 0 },
		},
	}
end

local function strip(rich: string): string
	return (string.gsub(rich, "<[^>]+>", ""))
end

return function(t: TestKit.Context)
	t.describe("CrateOpenModel", function()
		t.it("orders the items lowest rarity first, drop order on ties, with names and refunds", function()
			local items = Model.items(koi5())
			t.expect(#items).toBe(5)
			local names = {}
			for i, item in items do
				names[i] = item.Name
			end
			t.expect(names).toEqual({ "Bamboo", "River Stone", "Tide", "Lotus", "Koi Pond" })
			t.expect(items[1].Dupe).toBe(true)
			t.expect(items[1].Refund).toBe(2500)
			t.expect(items[1].Gun).toBe("Ink Shotgun")
			t.expect(items[2].Dupe).toBe(false)
			t.expect(items[5].Gun).toBe("Ink AK")
			t.expect(items[5].Order).toBe(5)
			t.expect(Model.best(items).Name).toBe("Koi Pond")
			t.expect(Model.refund(items)).toBe(2500)
			-- broken entries are skipped, never an error
			t.expect(#Model.items({ Items = { 1, {}, { SkinId = 5 } } })).toBe(0)
			t.expect(#Model.items(nil)).toBe(0)
		end)

		t.it("names the gun, the crate, the frame title and the build-up line", function()
			t.expect(Model.gunName("InkBurstRifle")).toBe("Ink Burst Rifle")
			t.expect(Model.gunName("InkRPG")).toBe("Ink RPG")
			t.expect(Model.gunName(nil)).toBe("Gun")
			t.expect(Model.title("KoiCrate", 5)).toBe("Koi Crate ×5")
			t.expect(Model.title("StreetPaint", 1)).toBe("Street Paint Crate")
			t.expect(Model.buildLine("KoiCrate", 5)).toBe("Opening 5 Koi Crates")
			t.expect(Model.buildLine("StreetPaint", 1)).toBe("Opening 1 Street Paint Crate")
			t.expect(Model.crateIcon("KoiCrate")).toBe("rbxassetid://84947905280829")
			for _, crate in CrateConfig.List do
				t.expect(Model.crateIcon(crate.Id) ~= "").toBe(true)
			end
		end)

		t.it("offers Open ×N again for what's left: the same count, or the rest, or nothing (C10)", function()
			t.expect(Model.again(5, 7)).toBe(5)
			t.expect(Model.again(5, 2)).toBe(2)
			t.expect(Model.again(5, 0)).toBe(0)
			t.expect(Model.again(1, 11)).toBe(1)
			t.expect(Model.again(10, 30)).toBe(10)
			for count = 1, 10 do
				for left = 0, 30 do
					local n = Model.again(count, left)
					t.expect(n >= 0 and n <= count and n <= left and n <= CrateConfig.MaxOpen).toBe(true)
				end
			end
		end)

		t.it("writes the summary line: counts, duplicates with their coins, the best, none left", function()
			local items = Model.items(koi5())
			t.expect(strip(Model.summary(items, "KoiCrate", 2))).toBe("5 opened  ·  4 new  ·  1 duplicate +2,500 coins  ·  Best: Koi Pond")
			t.expect(strip(Model.summary(items, "KoiCrate", 0))).toBe(
				"5 opened  ·  4 new  ·  1 duplicate +2,500 coins  ·  Best: Koi Pond  ·  No Koi Crates left"
			)
			local one = Model.items({ Items = { { SkinId = "InkRPG_HazardTape", ItemId = "InkRPG", Rarity = "Rare" } } })
			t.expect(strip(Model.summary(one, "StreetPaint", 11))).toBe("New skin for the Ink RPG  ·  pick it in Loadout")
			local dupe = Model.items({ Items = { { SkinId = "InkRPG_HazardTape", ItemId = "InkRPG", Rarity = "Rare", Refund = 750 } } })
			t.expect(strip(Model.summary(dupe, "StreetPaint", 11))).toBe("Duplicate +750 coins")
			local all = {}
			for k = 1, 3 do
				all[k] = { SkinId = "InkPistol_PrimerGrey", ItemId = "InkPistol", Rarity = "Common", Refund = 750 }
			end
			t.expect(strip(Model.summary(Model.items({ Items = all }), "StreetPaint", 4))).toBe(
				"3 opened  ·  3 duplicates +2,250 coins  ·  Best: Primer Grey"
			)
			-- phone, 6+ crates: the best goes (the line must fit)
			local ten = {}
			for k = 1, 10 do
				ten[k] = { SkinId = "InkPistol_PrimerGrey", ItemId = "InkPistol", Rarity = "Common" }
			end
			t.expect(string.find(strip(Model.summary(Model.items({ Items = ten }), "StreetPaint", 1, true)), "Best", 1, true)).toBeNil()
		end)

		t.it("plans the build-up, the reveals and the Legendary beat (C5, C7, C8)", function()
			local plan = Model.plan(Model.items(koi5()))
			t.expect(plan.Thumps).toEqual({ 0.25, 0.5, 0.75 })
			t.expect(plan.CardsIn).toBe(1)
			local want = { 1.3, 1.56, 1.82, 2.08, 2.64 }
			for i, at in want do
				t.expect(plan.Flips[i]).toBeCloseTo(at, 1e-9)
			end
			t.expect(plan.Big).toEqual({ false, false, false, false, true })
			t.expect(plan.Summary).toBeCloseTo(2.64 + 0.42, 1e-9)
			-- ×10 without a Legendary: 160 ms steps, the plain tail
			local ten = {}
			for k = 1, 10 do
				ten[k] = { SkinId = "InkPistol_PrimerGrey", ItemId = "InkPistol", Rarity = if k == 10 then "Epic" else "Common" }
			end
			local p10 = Model.plan(Model.items({ Items = ten }))
			t.expect(p10.Flips[2] - p10.Flips[1]).toBeCloseTo(0.16, 1e-9)
			t.expect(p10.Summary).toBeCloseTo(1.3 + 9 * 0.16 + 0.24, 1e-9)
			-- ×1: the first result 1.3 s after the frame opens
			local p1 = Model.plan(Model.items({ Items = { ten[1] } }))
			t.expect(p1.Flips[1]).toBeCloseTo(1.3, 1e-9)
			t.expect(p1.Summary).toBeCloseTo(1.54, 1e-9)
		end)

		t.it("lays out ×5 on desktop as the plan's still (NOTES §3)", function()
			local L = Model.layout(5, "Desktop")
			t.expect(L.W).toBe(1792)
			t.expect(L.H).toBe(832)
			local xs = {}
			for i, box in L.Cards do
				xs[i] = box.X
				t.expect(box.Y).toBe(136)
				t.expect(box.W).toBe(296)
				t.expect(box.H).toBe(400)
			end
			t.expect(xs).toEqual({ 108, 428, 748, 1068, 1388 })
			t.expect(L.Line.Y).toBe(580)
			t.expect(L.Row.Y).toBe(640)
			local one = Model.layout(1, "Desktop")
			t.expect(one.Cards[1]).toEqual({ X = 686, Y = 76, W = 420, H = 520 })
			local ten = Model.layout(10, "Desktop")
			t.expect(ten.Cards[6].Y - ten.Cards[1].Y).toBe(320)
		end)

		t.it("keeps every count inside the content on desktop and phone, with 44 px touch targets", function()
			for _, mode in { "Desktop", "Phone" } do
				for n = 1, 10 do
					local L = Model.layout(n, mode)
					for _, box in L.Cards do
						t.expect(box.X >= 0 and box.Y >= 0 and box.X + box.W <= L.W and box.Y + box.H <= L.H).toBe(true)
					end
					t.expect(L.Row.Y + L.Row.H <= L.H).toBe(true)
					t.expect(L.Line.Y + L.Line.H <= L.Row.Y).toBe(true)
					t.expect(L.Row.H >= 44 and L.AgainW >= 44 and L.DoneW >= 44).toBe(true)
					t.expect(L.Crate.Y >= 0 and L.Crate.Y + L.Crate.H <= L.Row.Y).toBe(true)
					t.expect(L.Dims.NameSize >= 14).toBe(true)
				end
			end
			local phone = Model.layout(5, "Phone")
			t.expect(phone.W).toBe(983)
			t.expect(phone.H).toBe(411)
			t.expect(phone.Cards[5].X + phone.Cards[5].W).toBe(983)
		end)
	end)
end
