"""Blank join (2026-10-23): spec additions, pull/ -> code/. Run: python3 spec_edits.py"""
def rep(s, old, new, label):
    assert s.count(old) == 1, (label, s.count(old))
    return s.replace(old, new, 1)

d = open('pull/EquipDraft.spec.lua', encoding='utf-8').read()
d = rep(d, '''-- Categories / categoryOf / firstChoiceIn and idle.
''', '''-- Categories / categoryOf / firstChoiceIn and idle.
-- (2026-10-23, blank join; reference/loadout_select/build/lead/CHANGES.md) BLANK slots: the join / prematch frame opens
-- empty, picks fill slots (one-item slots when passed), the stroke walks to the next empty slot (wrapping), Ready only
-- when none is left, the card's items stay under the empty slots for a forced lock.
''', 'header')
d = rep(d, '''	t.describe("EquipSender equip", function()''', '''	t.describe("EquipModel blank join (2026-10-23)", function()
		local function blank(extra: { [string]: any }?): EquipModel.DraftState
			local input: { [string]: any } = { NoRandom = true, Blank = true }
			for k, v in extra or {} do
				input[k] = v
			end
			return fresh(1, input)
		end

		t.it("opens with every slot empty on the first slot with a choice; the card's items stay underneath", function()
			local s = blank()
			t.expect(EquipModel.dBlankKeys(s)).toEqual({ "Primary", "Secondary", "Utility", "Special" })
			t.expect(s.Phase).toBe("Pick")
			t.expect(s.Step).toBe(1)
			for step = 1, 4 do
				t.expect(EquipModel.dCurrent(s, step)).toBe("")
				t.expect(EquipModel.dIsBlank(s, step)).toBe(true)
			end
			t.expect(EquipModel.dFirstBlank(s, 0)).toBe(1)
			t.expect(s.Slots.Primary).toBe("InkAK") -- card 1, what a forced lock (the prematch timer) sends
			t.expect(EquipModel.dEquipPayload(s).Primary).toBe("InkAK")
			t.expect(s.Edited).toBe(false)
		end)

		t.it("a pick fills its slot and the one-item slots it passes; Ready only when none is left", function()
			local s = blank()
			local r = EquipModel.dPick(s, 1, "InkShotgun")
			t.expect(r.Ok).toBe(true)
			t.expect(r.Skipped).toEqual({ 2, 3 })
			t.expect(r.Next).toBe(4)
			t.expect(EquipModel.dBlankKeys(s)).toEqual({ "Special" })
			t.expect(EquipModel.dCurrent(s, 1)).toBe("InkShotgun")
			t.expect(EquipModel.dCurrent(s, 2)).toBe("InkPistol")
			t.expect(EquipModel.dCurrent(s, 3)).toBe("InkGrenade")
			t.expect(s.Phase).toBe("Pick")
			t.expect(s.Step).toBe(4)
			r = EquipModel.dPick(s, 4, "InkTempest")
			t.expect(r.Next).toBeNil()
			t.expect(s.Phase).toBe("Ready")
			t.expect(EquipModel.dBlankKeys(s)).toEqual({})
			t.expect(EquipModel.dFirstBlank(s, 0)).toBeNil()
		end)

		t.it("picking the ability first walks back to the empty weapons, then Ready", function()
			local s = blank()
			EquipModel.go(s, 4)
			local r = EquipModel.dPick(s, 4, "TidalSlam")
			t.expect(r.Next).toBe(1)
			t.expect(s.Step).toBe(1)
			t.expect(s.Phase).toBe("Pick")
			t.expect(EquipModel.dBlankKeys(s)).toEqual({ "Primary", "Secondary", "Utility" })
			r = EquipModel.dPick(s, 1, "InkBurstRifle")
			t.expect(r.Skipped).toEqual({ 2, 3 })
			t.expect(r.Next).toBeNil()
			t.expect(s.Phase).toBe("Ready")
			t.expect(EquipModel.dEquipPayload(s)).toEqual({
				Primary = "InkBurstRifle",
				Secondary = "InkPistol",
				Utility = "InkGrenade",
				Special = "TidalSlam",
			})
		end)

		t.it("once everything is picked, a changed slot goes straight back to Ready", function()
			local s = blank()
			EquipModel.dPick(s, 1, "InkShotgun")
			EquipModel.dPick(s, 4, "InkTempest")
			EquipModel.go(s, 1)
			local r = EquipModel.dPick(s, 1, "InkAK")
			t.expect(r.Next).toBeNil()
			t.expect(s.Phase).toBe("Ready")
		end)

		t.it("a player with one item in the first slots opens on the first choice, those slots already filled", function()
			local s = blank({ Choices = { Primary = { "InkAK" }, Secondary = { "InkPistol" }, Utility = { "InkGrenade" }, Special = { "TidalSlam", "InkTempest" } } })
			t.expect(s.Step).toBe(4)
			t.expect(EquipModel.dBlankKeys(s)).toEqual({ "Special" })
			t.expect(EquipModel.dCurrent(s, 1)).toBe("InkAK")
			-- nothing to choose anywhere: nothing stays empty
			local none = blank({ Choices = { Primary = { "InkAK" }, Secondary = { "InkPistol" }, Utility = { "InkGrenade" }, Special = { "TidalSlam" } } })
			t.expect(EquipModel.dBlankKeys(none)).toEqual({})
			t.expect(EquipModel.dFirstBlank(none, 0)).toBeNil()
		end)

		t.it("is off unless asked for, and loading a whole card clears it", function()
			local s = fresh(1, { NoRandom = true })
			t.expect((s :: any).Blank).toBeNil()
			t.expect(EquipModel.dBlankKeys(s)).toEqual({})
			t.expect(EquipModel.dFirstBlank(s, 0)).toBeNil()
			t.expect(EquipModel.dCurrent(s, 1)).toBe("InkAK")
			local b = blank()
			t.expect(EquipModel.dQuick(b, 2)).toBe(true)
			t.expect((b :: any).Blank).toBeNil()
			t.expect(EquipModel.dCurrent(b, 1)).toBe("InkBurstRifle")
		end)
	end)

	t.describe("EquipSender equip", function()''', 'block')
open('code/EquipDraft.spec.lua', 'w', encoding='utf-8').write(d)

v = open('pull/EquipViewV3.spec.lua', encoding='utf-8').read()
v = rep(v, '''		t.it("ShowArrows = true brings''', '''		t.it("a blank-start join (2026-10-23) draws empty slots and checks no tile; picks fill them; Incomplete says what to pick", function()
			local state = EquipModel.draft({ Loadouts = loadouts(), Selected = 1, Choices = OWNED, All = ALL, Prices = PRICES, NoRandom = true, Blank = true } :: any)
			withWorld(state, function(world)
				open(world, "Join")
				local info = world.View:Inspect()
				t.expect(table.concat(info.Slots.Weapons, ",")).toBe(",,")
				t.expect(table.concat(info.Slots.Abilities, ",")).toBe(",Rain Cloud,Splash")
				local checked = 0
				for _, one in tiles(world) do
					if visible(find(one, "Check")) then
						checked += 1
					end
				end
				t.expect(checked).toBe(0)
				t.expect((find(slot(world, "Weapons", 1), "Render") :: ImageLabel).Image).toBe("")
				world.View:Incomplete(world.State, 1, world.T)
				run(world, 0.1)
				t.expect(world.View:Inspect().Toast).toBe("Pick your primary first")
				pick(world, "InkBurstRifle")
				run(world, PHASE)
				info = world.View:Inspect()
				t.expect(table.concat(info.Slots.Weapons, ",")).toBe("Burst Rifle,Pistol,") -- the Pistol passed; Utility still empty
				t.expect(world.State.Step).toBe(3)
				pick(world, "InkRPG")
				run(world, PHASE)
				t.expect(world.View:Inspect().Slots.Abilities[1]).toBe("")
				local _, readyAt = pick(world, "TidalSlam")
				t.expect(readyAt).never.toBeNil()
				run(world, PHASE)
				t.expect(world.View:Inspect().Slots.Abilities[1]).toBe(EquipViewV3.shortName("TidalSlam"))
				t.expect(world.State.Phase).toBe("Ready")
			end)
		end)

		t.it("ShowArrows = true brings''', 'view case')
open('code/EquipViewV3.spec.lua', 'w', encoding='utf-8').write(v)
print('ok')
