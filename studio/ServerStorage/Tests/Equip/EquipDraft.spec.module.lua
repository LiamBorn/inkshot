--!strict
-- Equip/EquipDraft (2026-10-14, Equip frame v2; reference/equip_frame_v2/PLAN.md §5-§7, D2 A / D3 A / D6 A / D7 A): the
-- draft rules of Controllers.EquipController.EquipModel (picks change only the slots, EDITED, Save Loadout, loading a
-- card drops the draft, saved Random, locked tiles with prices, payloads, lock, reset, session) and EquipSender's
-- RequestEquipLoadout / SaveNow (only the latest equip, select -> equip -> saves, rate limits). The v1 rules stay in
-- EquipCore.spec.
-- (2026-10-17, LoadoutSelect; reference/loadout_select/build/CONTRACT.md, build/flow/CHANGES.md) the V3 additions:
-- NoRandom (no Random tile, flag or payload; a card's old flags show as a difference until saved), dReset keepSlots,
-- Categories / categoryOf / firstChoiceIn and idle.
-- (2026-10-23, blank join; reference/loadout_select/build/lead/CHANGES.md) BLANK slots: the join / prematch frame opens
-- empty, picks fill slots (one-item slots when passed), the stroke walks to the next empty slot (wrapping), Ready only
-- when none is left, the card's items stay under the empty slots for a forced lock.

local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local Equip = StarterPlayer.StarterPlayerScripts.Client.Controllers.EquipController
local EquipModel = require(Equip.EquipModel)
local EquipSender = require(Equip.EquipSender)

local KEYS = { "Primary", "Secondary", "Utility", "Special" }

local function loadouts(): { any }
	return {
		{ Primary = "InkAK", Secondary = "InkPistol", Utility = "InkGrenade", Special = "TidalSlam", Skins = { Primary = "InkAK_Koi" } },
		{
			Primary = "InkBurstRifle",
			Secondary = "InkPistol",
			Utility = "InkGrenade",
			Special = "InkTempest",
			Skins = {},
			Random = { Primary = true, Secondary = true, Special = false },
		},
		{ Primary = "InkSniper", Secondary = "InkPistol", Utility = "InkRPG", Special = "InkTempest", Skins = {}, Random = { Utility = true } },
		{ Primary = "InkShotgun", Secondary = "InkPistol", Utility = "InkGrenade", Special = "TidalSlam", Skins = { Utility = "Default" } },
	}
end

-- owned: 3 primaries (the Sniper is not), the Pistol only, the Grenade only (the RPG is not), both abilities
local function choices(): { [string]: { string } }
	return {
		Primary = { "InkAK", "InkBurstRifle", "InkShotgun" },
		Secondary = { "InkPistol" },
		Utility = { "InkGrenade" },
		Special = { "TidalSlam", "InkTempest" },
	}
end

local function all(): { [string]: { string } }
	return {
		Primary = { "InkAK", "InkBurstRifle", "InkShotgun", "InkSniper" },
		Secondary = { "InkPistol" },
		Utility = { "InkGrenade", "InkRPG" },
		Special = { "TidalSlam", "InkTempest" },
	}
end

local PRICES = { InkBurstRifle = 1500, InkShotgun = 2000, InkSniper = 3000, InkRPG = 3500 }

local function fresh(selected: number?, extra: { [string]: any }?): EquipModel.DraftState
	local input: { [string]: any } = { Loadouts = loadouts(), Selected = selected or 1, Choices = choices(), All = all(), Prices = PRICES }
	for k, v in extra or {} do
		input[k] = v
	end
	return EquipModel.draft(input :: any)
end

local function deepCopy(value: any): any
	if type(value) ~= "table" then
		return value
	end
	local out = {}
	for k, v in value do
		out[k] = deepCopy(v)
	end
	return out
end

-- An independent reading of "the slots differ from the highlighted card" (PLAN §5): items, Random (a card's flag only
-- counts where 2+ are owned, as on loading the card) and gun skins (nil = "Default").
local function differs(s: EquipModel.DraftState): boolean
	local card: any = s.Loadouts[s.Selected]
	local slots: any = s.Slots
	for _, k in KEYS do
		if slots[k] ~= card[k] then
			return true
		end
		local cardFlag = type(card.Random) == "table" and card.Random[k] == true and #s.Choices[k] >= 2
		if (s.Random[k] == true) ~= cardFlag then
			return true
		end
		if k ~= "Special" then
			local a = slots.Skins[k]
			local b = card.Skins[k]
			if (if a == nil then "Default" else a) ~= (if b == nil then "Default" else b) then
				return true
			end
		end
	end
	return false
end

return function(t: TestKit.Context)
	t.describe("EquipModel draft", function()
		t.it("opens on the highlighted card with its saved Random (only where 2+ are owned)", function()
			local s = fresh(2)
			t.expect(s.Draft).toBe(true)
			t.expect(s.Selected).toBe(2)
			t.expect(s.Phase).toBe("Pick")
			t.expect(s.Step).toBe(1)
			t.expect(s.Slots.Primary).toBe("InkBurstRifle")
			t.expect(s.Slots.Special).toBe("InkTempest")
			t.expect(s.Random.Primary).toBe(true)
			t.expect(s.Random.Secondary).toBeNil() -- one owned: no Random
			t.expect(s.Random.Special).toBeNil() -- false is not a flag
			t.expect(s.Edited).toBe(false)
			t.expect(EquipModel.dEdited(s)).toBe(false)
			t.expect(s.Changed).toBe(false)
			t.expect(s.Revision).toBe(1)
			t.expect(s.Prices.InkSniper).toBe(3000)
			-- the card copies keep Random, true entries only
			t.expect((s.Loadouts[2] :: any).Random).toEqual({ Primary = true, Secondary = true })
			t.expect((s.Loadouts[1] :: any).Random).toBeNil()
			-- the slots are a copy, not the card
			t.expect(s.Slots == s.Loadouts[2]).toBe(false)
			t.expect((s.Slots :: any).Random).toBeNil()
		end)

		t.it("defaults All to the owned items and Prices to none, and starts on the first step with a choice", function()
			local only = choices()
			only.Primary = { "InkAK" }
			local s = EquipModel.draft({ Loadouts = loadouts(), Selected = 1, Choices = only })
			t.expect(s.All.Primary).toEqual({ "InkAK" })
			t.expect(s.All.Special).toEqual({ "TidalSlam", "InkTempest" })
			t.expect((next(s.Prices))).toBeNil()
			t.expect(s.Step).toBe(4) -- Primary, Secondary and Utility have one owned each
			local none = EquipModel.draft({ Loadouts = loadouts(), Selected = 9, Choices = {} })
			t.expect(none.Step).toBe(1)
			t.expect(none.Selected).toBe(4)
		end)

		t.it("gives an owned item the shop list misses a tile anyway", function()
			local s = fresh(1, { All = { Primary = { "InkSniper", "InkAK" } } })
			t.expect(s.All.Primary).toEqual({ "InkSniper", "InkAK", "InkBurstRifle", "InkShotgun" })
		end)

		t.it("reopens with a session's slots and their Random (EDITED shows)", function()
			local slots = { Primary = "InkShotgun", Secondary = "InkPistol", Utility = "InkGrenade", Special = "TidalSlam", Skins = {} }
			local s = fresh(1, { Slots = slots, SlotsRandom = { Special = true, Secondary = true } })
			t.expect(s.Slots.Primary).toBe("InkShotgun")
			t.expect(s.Random.Special).toBe(true)
			t.expect(s.Random.Secondary).toBeNil()
			t.expect(s.Edited).toBe(true)
			t.expect(s.Loadouts[1].Primary).toBe("InkAK") -- the card is untouched
			-- slots equal to the card: not edited; SlotsRandom is only read with Slots
			local same = fresh(1, { Slots = loadouts()[1] })
			t.expect(same.Edited).toBe(false)
			local ignored = fresh(1, { SlotsRandom = { Primary = true } })
			t.expect(ignored.Random.Primary).toBeNil()
		end)

		t.it("never changes the tables it was given", function()
			local input = { Loadouts = loadouts(), Selected = 2, Choices = choices(), All = all(), Prices = table.clone(PRICES) }
			local slots = { Primary = "InkShotgun", Secondary = "InkPistol", Utility = "InkGrenade", Special = "TidalSlam", Skins = { Primary = "X" } }
			local flags = { Primary = true }
			local inputCopy = deepCopy(input)
			local slotsCopy = deepCopy(slots)
			local s = EquipModel.draft({
				Loadouts = input.Loadouts,
				Selected = input.Selected,
				Choices = input.Choices,
				All = input.All,
				Prices = input.Prices,
				Slots = slots,
				SlotsRandom = flags,
			})
			EquipModel.dPick(s, 1, "InkAK")
			EquipModel.dPick(s, 4, "Random")
			EquipModel.dSave(s)
			EquipModel.dQuick(s, 3)
			local server = loadouts()
			local serverCopy = deepCopy(server)
			EquipModel.dReset(s, server, 2)
			EquipModel.dPick(s, 1, "InkShotgun")
			EquipModel.dSave(s)
			t.expect(input).toEqual(inputCopy)
			t.expect(slots).toEqual(slotsCopy)
			t.expect(flags).toEqual({ Primary = true })
			t.expect(server).toEqual(serverCopy)
			t.expect(EquipModel.copyDraftLoadout(server[2]).Random == server[2].Random).toBe(false)
		end)

		t.it("lists Random first, then every item in shop order, locked ones with their price", function()
			local s = fresh()
			local primary = EquipModel.dChoices(s, 1)
			t.expect(#primary).toBe(5)
			t.expect(primary[1]).toEqual({ Item = "Random", Locked = false })
			t.expect(primary[2]).toEqual({ Item = "InkAK", Locked = false })
			t.expect(primary[4]).toEqual({ Item = "InkShotgun", Locked = false })
			t.expect(primary[5]).toEqual({ Item = "InkSniper", Locked = true, Price = 3000 })
			local utility = EquipModel.dChoices(s, 3)
			t.expect(#utility).toBe(2) -- one owned: no Random
			t.expect(utility[1]).toEqual({ Item = "InkGrenade", Locked = false })
			t.expect(utility[2]).toEqual({ Item = "InkRPG", Locked = true, Price = 3500 })
			t.expect(#EquipModel.dChoices(s, 2)).toBe(1)
			t.expect(#EquipModel.dChoices(s, 0)).toBe(0)
			t.expect(#EquipModel.dChoices(s, 5)).toBe(0)
			local unpriced = fresh(1, { Prices = {} })
			t.expect(EquipModel.dChoices(unpriced, 1)[5]).toEqual({ Item = "InkSniper", Locked = true })
		end)

		t.it("shows the dice while a slot's Random is on, else the slot's item", function()
			local s = fresh(2)
			t.expect(EquipModel.dCurrent(s, 1)).toBe("Random")
			t.expect(EquipModel.dCurrent(s, 2)).toBe("InkPistol")
			t.expect(EquipModel.dCurrent(s, 4)).toBe("InkTempest")
			t.expect(EquipModel.dCurrent(s, 9)).toBe("")
		end)

		t.it("puts a pick into the slots only, shows EDITED and skips the single-choice categories", function()
			local s = fresh()
			local r = EquipModel.dPick(s, 1, "InkShotgun")
			t.expect(r.Ok).toBe(true)
			t.expect(r.Item).toBe("InkShotgun")
			t.expect(r.Saved).toBe(true) -- EDITED came on
			t.expect(r.Next).toBe(4)
			t.expect(r.Skipped).toEqual({ 2, 3 })
			t.expect(s.Step).toBe(4)
			t.expect(s.Phase).toBe("Pick")
			t.expect(s.Slots.Primary).toBe("InkShotgun")
			t.expect(s.Loadouts[1].Primary).toBe("InkAK") -- the card keeps its item (D2 A)
			t.expect(s.Edited).toBe(true)
			t.expect(s.Revision).toBe(2)
			local same = EquipModel.dPick(s, 4, "InkTempest")
			t.expect(same.Saved).toBe(false) -- still edited: no change
			t.expect(same.Next).toBeNil()
			t.expect(s.Phase).toBe("Ready")
			t.expect(s.Step).toBe(0)
			EquipModel.dPick(s, 4, "TidalSlam")
			local back = EquipModel.dPick(s, 1, "InkAK")
			t.expect(back.Saved).toBe(true) -- EDITED went away
			t.expect(s.Edited).toBe(false)
		end)

		-- (2026-10-30, Lobby Minimal W3) the profile's SkinByGun: a gun the card doesn't hold wears its saved skin
		t.it("a gun picked off its card wears its saved skin; the card's own gun keeps the card's skin", function()
			local saved = { InkShotgun = "InkShotgun_Lotus", InkAK = "InkAK_Other", InkBurstRifle = "Default" }
			local s = fresh(1, { SkinByGun = saved })
			t.expect(EquipModel.dSavedSkin(s, "InkShotgun")).toBe("InkShotgun_Lotus")
			t.expect(EquipModel.dSavedSkin(s, "InkBurstRifle")).toBeNil() -- "Default" = no saved skin
			t.expect(EquipModel.dSavedSkin(s, nil)).toBeNil()
			EquipModel.dPick(s, 1, "InkShotgun")
			t.expect(s.Slots.Skins.Primary).toBe("InkShotgun_Lotus")
			t.expect((EquipModel.dEquipPayload(s).Skins :: any).Primary).toBe("InkShotgun_Lotus")
			EquipModel.dPick(s, 1, "InkBurstRifle")
			t.expect(s.Slots.Skins.Primary).toBeNil()
			EquipModel.dPick(s, 1, "InkAK")
			t.expect(s.Slots.Skins.Primary).toBe("InkAK_Koi") -- the card holds the AK: its skin, not the saved one
			t.expect(saved).toEqual({ InkShotgun = "InkShotgun_Lotus", InkAK = "InkAK_Other", InkBurstRifle = "Default" })
			-- no SkinByGun: as before, a new gun starts on its default skin
			local plain = fresh(1)
			EquipModel.dPick(plain, 1, "InkShotgun")
			t.expect(plain.Slots.Skins.Primary).toBeNil()
			t.expect(EquipModel.dSavedSkin(plain, "InkShotgun")).toBeNil()
		end)

		t.it("refuses locked, unowned, wrong-category and single-choice Random picks, and nothing changes", function()
			local s = fresh()
			local before = deepCopy(s)
			for _, case in { { 1, "InkSniper" }, { 3, "InkRPG" }, { 1, "InkGrenade" }, { 1, "SwellRoller" }, { 2, "Random" }, { 3, "Random" }, { 0, "InkAK" }, { 5, "InkAK" } } do
				local r = EquipModel.dPick(s, case[1] :: number, case[2] :: string)
				t.expect(r.Ok).toBe(false)
				t.expect(r.Saved).toBe(false)
			end
			t.expect(s).toEqual(before)
			EquipModel.dLock(s)
			t.expect(EquipModel.dPick(s, 1, "InkShotgun").Ok).toBe(false)
			t.expect(s.Slots.Primary).toBe("InkAK")
		end)

		t.it("sets only the flag on Random and keeps the last real item as the fallback", function()
			local s = fresh()
			local r = EquipModel.dPick(s, 1, "Random")
			t.expect(r.Ok).toBe(true)
			t.expect(r.Saved).toBe(true)
			t.expect(s.Random.Primary).toBe(true)
			t.expect(s.Slots.Primary).toBe("InkAK")
			t.expect(s.Slots.Skins.Primary).toBe("InkAK_Koi")
			t.expect(EquipModel.dCurrent(s, 1)).toBe("Random")
			EquipModel.dPick(s, 1, "InkBurstRifle")
			t.expect(s.Random.Primary).toBeNil()
			t.expect(EquipModel.dCurrent(s, 1)).toBe("InkBurstRifle")
		end)

		t.it("keeps the card's skin only when the slot gets the card's own item back", function()
			local s = fresh()
			EquipModel.dPick(s, 1, "InkBurstRifle")
			t.expect(s.Slots.Skins.Primary).toBeNil()
			EquipModel.dPick(s, 1, "InkAK")
			t.expect(s.Slots.Skins.Primary).toBe("InkAK_Koi")
			t.expect(s.Edited).toBe(false)
			s.Slots.Skins.Special = "Glow"
			EquipModel.dPick(s, 4, "InkTempest")
			t.expect(s.Slots.Skins.Special).toBe("Glow") -- abilities have no skin rule
			-- nil and "Default" are the same skin
			local four = fresh(4)
			t.expect(four.Edited).toBe(false)
			four.Slots.Skins.Utility = nil
			t.expect(EquipModel.dEdited(four)).toBe(false)
			four.Slots.Skins.Primary = "Default"
			t.expect(EquipModel.dEdited(four)).toBe(false)
			four.Slots.Skins.Primary = "Gold"
			t.expect(EquipModel.dEdited(four)).toBe(true)
		end)

		t.it("compares items, true Random flags and skins in dEdited", function()
			local s = fresh(2)
			t.expect(EquipModel.dEdited(s)).toBe(false)
			s.Random.Primary = nil
			t.expect(EquipModel.dEdited(s)).toBe(true)
			s.Random.Primary = true
			s.Slots.Utility = "InkRPG"
			t.expect(EquipModel.dEdited(s)).toBe(true)
			s.Slots.Utility = "InkGrenade"
			s.Random.Special = true
			t.expect(EquipModel.dEdited(s)).toBe(true)
		end)

		t.it("loads a card into the slots, drops the draft and goes Ready", function()
			local s = fresh()
			EquipModel.dPick(s, 1, "Random")
			EquipModel.dPick(s, 4, "InkTempest")
			t.expect(s.Edited).toBe(true)
			local revision = s.Revision
			t.expect(EquipModel.dQuick(s, 2)).toBe(true)
			t.expect(s.Selected).toBe(2)
			t.expect(s.Phase).toBe("Ready")
			t.expect(s.Step).toBe(0)
			t.expect(s.Edited).toBe(false)
			t.expect(EquipModel.dEdited(s)).toBe(false)
			t.expect(s.Revision).toBe(revision + 1)
			t.expect(s.Slots.Primary).toBe("InkBurstRifle")
			t.expect(s.Random).toEqual({ Primary = true }) -- the card's Random, 2+ owned only
			t.expect(s.Loadouts[1].Primary).toBe("InkAK") -- the dropped draft never reached card 1
			EquipModel.dQuick(s, 1)
			t.expect((next(s.Random))).toBeNil()
			t.expect(s.Slots.Skins.Primary).toBe("InkAK_Koi")
			-- a card holding an item that is not owned any more loads as it is (the server repairs it)
			t.expect(EquipModel.dQuick(s, 3)).toBe(true)
			t.expect(s.Slots.Primary).toBe("InkSniper")
			t.expect(s.Random.Utility).toBeNil()
			t.expect(s.Edited).toBe(false)
			for _, bad in { 0, 5, 1.5, -1 } do
				t.expect(EquipModel.dQuick(s, bad)).toBe(false)
			end
			t.expect(s.Selected).toBe(3)
			EquipModel.dLock(s)
			t.expect(EquipModel.dQuick(s, 1)).toBe(false)
			t.expect(s.Selected).toBe(3)
		end)

		t.it("saves the slots into the highlighted card, Random included, and returns a copy", function()
			local s = fresh(4)
			EquipModel.dPick(s, 1, "Random")
			EquipModel.dPick(s, 4, "InkTempest")
			local saved: any = EquipModel.dSave(s)
			t.expect(s.Edited).toBe(false)
			t.expect(EquipModel.dEdited(s)).toBe(false)
			local card: any = s.Loadouts[4]
			t.expect(card.Primary).toBe("InkShotgun")
			t.expect(card.Special).toBe("InkTempest")
			t.expect(card.Random).toEqual({ Primary = true })
			t.expect(saved).toEqual(card)
			saved.Primary = "Changed"
			saved.Random.Utility = true
			t.expect(card.Primary).toBe("InkShotgun")
			t.expect(card.Random.Utility).toBeNil()
			t.expect(card == s.Slots).toBe(false)
			t.expect(card.Random == s.Random).toBe(false)
			t.expect(s.Loadouts[1].Primary).toBe("InkAK") -- other cards untouched
			-- no flags: Random is nil, not an empty table
			EquipModel.dPick(s, 1, "InkAK")
			local plain: any = EquipModel.dSave(s)
			t.expect(plain.Random).toBeNil()
			t.expect((s.Loadouts[4] :: any).Random).toBeNil()
			-- then a pick makes it EDITED again
			EquipModel.dPick(s, 1, "InkBurstRifle")
			t.expect(s.Edited).toBe(true)
		end)

		t.it("builds the save and equip payloads (non-default gun skins, true flags, nil when none)", function()
			local s = fresh(1)
			local p: any = EquipModel.dSavePayload(s)
			t.expect(p).toEqual({
				Index = 1,
				Primary = "InkAK",
				Secondary = "InkPistol",
				Utility = "InkGrenade",
				Special = "TidalSlam",
				Skins = { Primary = "InkAK_Koi" },
			})
			local e: any = EquipModel.dEquipPayload(s)
			t.expect(e.Index).toBeNil()
			t.expect(e.Skins).toEqual({ Primary = "InkAK_Koi" })
			t.expect(e.Random).toBeNil()
			EquipModel.dPick(s, 4, "Random")
			s.Slots.Skins.Special = "Glow"
			s.Slots.Skins.Secondary = "Default"
			local r: any = EquipModel.dEquipPayload(s)
			t.expect(r.Random).toEqual({ Special = true })
			t.expect(r.Skins).toEqual({ Primary = "InkAK_Koi" }) -- no Special, no Default
			t.expect(r.Special).toBe("TidalSlam") -- the fallback item still goes
			t.expect(r.Random == s.Random).toBe(false)
			local four: any = EquipModel.dSavePayload(fresh(4))
			t.expect(four.Index).toBe(4)
			t.expect(four.Skins).toBeNil()
			t.expect(four.Random).toBeNil()
		end)

		t.it("locks without rolling (the server rolls Random)", function()
			local s = fresh(2)
			local revision = s.Revision
			EquipModel.dLock(s)
			t.expect(s.Phase).toBe("Locked")
			t.expect(s.Step).toBe(0)
			t.expect(s.Revision).toBe(revision + 1)
			t.expect(s.Random.Primary).toBe(true)
			t.expect(s.Slots.Primary).toBe("InkBurstRifle")
			t.expect(EquipModel.dEquipPayload(s).Random).toEqual({ Primary = true })
		end)

		t.it("takes the server's cards back: unedited slots follow the card, an edit stays", function()
			local s = fresh(1)
			local server = loadouts()
			server[1].Primary = "InkBurstRifle"
			server[1].Random = { Special = true }
			s.Changed = true
			EquipModel.dReset(s, server)
			t.expect(s.Selected).toBe(1)
			t.expect(s.Slots.Primary).toBe("InkBurstRifle")
			t.expect(s.Random).toEqual({ Special = true })
			t.expect(s.Edited).toBe(false)
			t.expect(s.Changed).toBe(false)
			EquipModel.dReset(s, loadouts(), 3)
			t.expect(s.Selected).toBe(3)
			t.expect(s.Slots.Primary).toBe("InkSniper")
			t.expect((next(s.Random))).toBeNil() -- card 3's Random is on a category with one owned
			-- an edit survives a reset
			EquipModel.dPick(s, 1, "InkShotgun")
			local revision = s.Revision
			EquipModel.dReset(s, loadouts(), 2)
			t.expect(s.Selected).toBe(2)
			t.expect(s.Slots.Primary).toBe("InkShotgun")
			t.expect(s.Slots.Utility).toBe("InkRPG")
			t.expect(s.Edited).toBe(true)
			t.expect(s.Revision).toBe(revision + 1)
			-- the edit now matches the server's card: EDITED goes away
			local matching = loadouts()
			matching[2] = deepCopy(EquipModel.dSession(s).Slots)
			EquipModel.dReset(s, matching)
			t.expect(s.Edited).toBe(false)
		end)

		t.it("hands the draft to the next life as copies", function()
			local s = fresh(2)
			EquipModel.dPick(s, 1, "InkShotgun")
			EquipModel.dPick(s, 4, "Random")
			local session = EquipModel.dSession(s)
			t.expect(session.Selected).toBe(2)
			t.expect(session.Edited).toBe(true)
			t.expect(session.Random).toEqual({ Special = true })
			t.expect(session.Slots.Primary).toBe("InkShotgun")
			t.expect(session.Slots == s.Slots).toBe(false)
			t.expect(session.Random == s.Random).toBe(false)
			local again = fresh(session.Selected, { Slots = session.Slots, SlotsRandom = session.Random })
			t.expect(again.Slots).toEqual(s.Slots)
			t.expect(again.Random).toEqual(s.Random)
			t.expect(again.Edited).toBe(true)
			t.expect(EquipModel.dSession(fresh(1)).Random).toEqual({})
		end)

		t.it("lets v1's next / go drive the steps of a draft", function()
			local s = fresh()
			t.expect(EquipModel.next(s, 1, 1)).toBe(4)
			EquipModel.dPick(s, 1, "InkAK")
			EquipModel.dPick(s, 4, "TidalSlam")
			t.expect(s.Phase).toBe("Ready")
			EquipModel.go(s, 1)
			t.expect(s.Phase).toBe("Pick")
			t.expect(s.Step).toBe(1)
		end)

		t.it("shows EDITED exactly when the slots differ from the highlighted card (random sequences)", function()
			local rng = Random.new(20261014)
			local items: { [string]: { string } } = {
				Primary = { "InkAK", "InkBurstRifle", "InkShotgun", "InkSniper", "Random", "InkGrenade" },
				Secondary = { "InkPistol", "Random" },
				Utility = { "InkGrenade", "InkRPG", "Random" },
				Special = { "TidalSlam", "InkTempest", "Random" },
			}
			local checks = 0
			for run = 1, 150 do
				local owned = choices()
				if run % 3 == 0 then
					owned.Utility = { "InkGrenade", "InkRPG" } -- sometimes two utilities, so their Random counts
				end
				local s = EquipModel.draft({ Loadouts = loadouts(), Selected = rng:NextInteger(1, 4), Choices = owned, All = all(), Prices = PRICES })
				for _ = 1, 40 do
					local action = rng:NextInteger(1, 10)
					local before = s.Edited
					if action <= 6 then
						local step = rng:NextInteger(1, 4)
						local list = items[KEYS[step]]
						local r = EquipModel.dPick(s, step, list[rng:NextInteger(1, #list)])
						t.expect(r.Saved).toBe(s.Edited ~= before)
						if not r.Ok then
							t.expect(s.Edited).toBe(before)
						end
					elseif action <= 8 then
						local ok = EquipModel.dQuick(s, rng:NextInteger(0, 5))
						if ok then
							t.expect(s.Edited).toBe(false)
						end
					elseif action == 9 then
						EquipModel.dSave(s)
						t.expect(s.Edited).toBe(false)
					else
						-- the server answers: the same cards again, or card 1 changed under the draft (items / Random, or
						-- only its skin, so a kept edit can differ by the skin alone), sometimes on another card
						local server = loadouts()
						local roll = rng:NextNumber()
						if roll < 0.35 then
							server[1].Utility = "InkRPG"
							server[1].Random = { Utility = true, Special = true }
						elseif roll < 0.7 then
							server[1].Skins = { Primary = "InkAK_Gold" }
						end
						EquipModel.dReset(s, server, if rng:NextNumber() < 0.2 then rng:NextInteger(1, 4) else nil)
					end
					t.expect(s.Edited).toBe(differs(s))
					t.expect(EquipModel.dEdited(s)).toBe(s.Edited)
					checks += 1
				end
			end
			t.expect(checks).toBe(150 * 40)
		end)
	end)

	t.describe("EquipModel LoadoutSelect (V3)", function()
		local function hasRandom(tiles: { EquipModel.DraftTile }): boolean
			for _, tile in tiles do
				if tile.Item == "Random" then
					return true
				end
			end
			return false
		end

		t.it("lists no Random tile with NoRandom and refuses a Random pick, changing nothing", function()
			local s = fresh(1, { NoRandom = true })
			t.expect(s.NoRandom).toBe(true)
			local primary = EquipModel.dChoices(s, 1)
			t.expect(#primary).toBe(4)
			t.expect(primary[1]).toEqual({ Item = "InkAK", Locked = false })
			t.expect(primary[4]).toEqual({ Item = "InkSniper", Locked = true, Price = 3000 })
			for step = 1, 4 do
				t.expect(hasRandom(EquipModel.dChoices(s, step))).toBe(false)
			end
			local before = deepCopy(s)
			for step = 1, 4 do
				local r = EquipModel.dPick(s, step, "Random")
				t.expect(r.Ok).toBe(false)
				t.expect(r.Saved).toBe(false)
			end
			t.expect(s).toEqual(before)
			-- the flag is off by default: v2 keeps its Random tile
			t.expect(fresh(1).NoRandom).toBe(false)
			t.expect(EquipModel.dChoices(fresh(1), 1)[1].Item).toBe("Random")
		end)

		t.it("opens a card's Random as its items, shows the difference and saves it away (D13)", function()
			local s = fresh(2, { NoRandom = true })
			t.expect((next(s.Random))).toBeNil()
			t.expect(EquipModel.dCurrent(s, 1)).toBe("InkBurstRifle")
			t.expect(s.Edited).toBe(true) -- the card still rolls its Primary
			t.expect((s.Loadouts[2] :: any).Random).toEqual({ Primary = true, Secondary = true }) -- kept until saved
			local save: any = EquipModel.dSavePayload(s)
			local equip: any = EquipModel.dEquipPayload(s)
			t.expect(save.Random).toBeNil()
			t.expect(equip.Random).toBeNil()
			t.expect(save.Index).toBe(2)
			t.expect(save.Primary).toBe("InkBurstRifle")
			local saved: any = EquipModel.dSave(s)
			t.expect(saved.Random).toBeNil()
			t.expect((s.Loadouts[2] :: any).Random).toBeNil()
			t.expect(s.Edited).toBe(false)
			t.expect(EquipModel.dEdited(s)).toBe(false)
			t.expect(EquipModel.dSession(s).Random).toEqual({})
			-- a card whose only flag sits on a one-owned slot opens unedited (the flag never counted)
			local three = fresh(3, { NoRandom = true })
			t.expect(three.Edited).toBe(false)
			t.expect((three.Loadouts[3] :: any).Random).toEqual({ Utility = true })
		end)

		t.it("never lets Random back in through a session, dQuick or dReset", function()
			local slots = { Primary = "InkShotgun", Secondary = "InkPistol", Utility = "InkGrenade", Special = "TidalSlam", Skins = {} }
			local s = fresh(1, { NoRandom = true, Slots = slots, SlotsRandom = { Primary = true, Special = true } })
			t.expect((next(s.Random))).toBeNil()
			t.expect(s.Edited).toBe(true) -- Shotgun is not card 1's AK
			t.expect(EquipModel.dQuick(s, 2)).toBe(true)
			t.expect((next(s.Random))).toBeNil()
			t.expect(s.Edited).toBe(true) -- card 2's Primary flag still differs
			t.expect(EquipModel.dEdited(s)).toBe(true)
			EquipModel.dQuick(s, 1)
			t.expect(s.Edited).toBe(false)
			local server = loadouts()
			server[1].Random = { Primary = true, Special = true }
			EquipModel.dReset(s, server)
			t.expect((next(s.Random))).toBeNil()
			t.expect(s.Slots.Primary).toBe("InkAK")
			t.expect(s.Edited).toBe(true)
			t.expect(EquipModel.dEquipPayload(s).Random).toBeNil()
			-- a flag set by hand is ignored by every reader
			s.Random.Primary = true
			t.expect(EquipModel.dCurrent(s, 1)).toBe("InkAK")
			t.expect(EquipModel.dSavePayload(s).Random).toBeNil()
			t.expect((EquipModel.dSave(s) :: any).Random).toBeNil()
		end)

		t.it("keeps the slots on dReset with keepSlots, edited or not", function()
			local s = fresh(1)
			t.expect(s.Edited).toBe(false)
			local server = loadouts()
			server[1].Primary = "InkShotgun"
			server[1].Random = { Special = true }
			local revision = s.Revision
			EquipModel.dReset(s, server, nil, true)
			t.expect(s.Slots.Primary).toBe("InkAK") -- not moved to the server's card
			t.expect((next(s.Random))).toBeNil()
			t.expect(s.Loadouts[1].Primary).toBe("InkShotgun") -- the card copy is the server's
			t.expect(s.Edited).toBe(true)
			t.expect(EquipModel.dEdited(s)).toBe(true)
			t.expect(s.Changed).toBe(false)
			t.expect(s.Revision).toBe(revision + 1)
			EquipModel.dReset(s, loadouts(), 3, true)
			t.expect(s.Selected).toBe(3)
			t.expect(s.Slots.Primary).toBe("InkAK")
			-- without it, unedited slots follow the card as before
			local plain = fresh(1)
			EquipModel.dReset(plain, server, nil, false)
			t.expect(plain.Slots.Primary).toBe("InkShotgun")
			t.expect(plain.Random).toEqual({ Special = true })
		end)

		t.it("splits the steps into Weapons (1-3) and Abilities (4)", function()
			t.expect(EquipModel.Categories).toEqual({ { 1, 2, 3 }, { 4 } })
			t.expect(table.isfrozen(EquipModel.Categories)).toBe(true)
			t.expect(table.isfrozen(EquipModel.Categories[1])).toBe(true)
			for step, category in { 1, 1, 1, 2 } do
				t.expect(EquipModel.categoryOf(step)).toBe(category)
			end
			t.expect(EquipModel.categoryOf(0)).toBeNil()
			t.expect(EquipModel.categoryOf(5)).toBeNil()
		end)

		t.it("finds a category's first slot with 2+ owned items", function()
			local s = fresh(1, { NoRandom = true })
			t.expect(EquipModel.firstChoiceIn(s, 1)).toBe(1)
			t.expect(EquipModel.firstChoiceIn(s, 2)).toBe(4)
			t.expect(EquipModel.firstChoiceIn(s, 0)).toBeNil()
			t.expect(EquipModel.firstChoiceIn(s, 3)).toBeNil()
			local owned = choices()
			owned.Primary = { "InkAK" }
			local starter = EquipModel.draft({ Loadouts = loadouts(), Selected = 1, Choices = owned, All = all(), NoRandom = true })
			t.expect(EquipModel.firstChoiceIn(starter, 1)).toBeNil() -- AK, Pistol, Grenade: nothing to choose
			t.expect(starter.Step).toBe(4)
			owned.Utility = { "InkGrenade", "InkRPG" }
			local rpg = EquipModel.draft({ Loadouts = loadouts(), Selected = 1, Choices = owned, NoRandom = true })
			t.expect(EquipModel.firstChoiceIn(rpg, 1)).toBe(3)
			-- v1 states too
			local v1 = EquipModel.new({ Loadouts = loadouts(), Selected = 1, Choices = choices() })
			t.expect(EquipModel.firstChoiceIn(v1, 1)).toBe(1)
			t.expect(EquipModel.firstChoiceIn(v1, 2)).toBe(4)
		end)

		t.it("leaves no slot open on idle; go and picks open one again; nothing after the lock", function()
			local s = fresh(1, { NoRandom = true })
			local revision = s.Revision
			EquipModel.idle(s)
			t.expect(s.Phase).toBe("Ready")
			t.expect(s.Step).toBe(0)
			t.expect(s.Revision).toBe(revision + 1)
			t.expect(EquipModel.categoryOf(s.Step)).toBeNil()
			EquipModel.go(s, 4)
			t.expect(s.Phase).toBe("Pick")
			t.expect(s.Step).toBe(4)
			local r = EquipModel.dPick(s, 4, "InkTempest")
			t.expect(r.Ok).toBe(true)
			t.expect(s.Phase).toBe("Ready")
			EquipModel.go(s, 1)
			EquipModel.dLock(s)
			EquipModel.idle(s)
			t.expect(s.Phase).toBe("Locked")
		end)

		t.it("keeps NoRandom states free of Random and EDITED exact (random sequences)", function()
			local rng = Random.new(20261017)
			local items: { [string]: { string } } = {
				Primary = { "InkAK", "InkBurstRifle", "InkShotgun", "InkSniper", "Random" },
				Secondary = { "InkPistol", "Random" },
				Utility = { "InkGrenade", "InkRPG", "Random" },
				Special = { "TidalSlam", "InkTempest", "Random" },
			}
			local checks = 0
			for run = 1, 100 do
				local owned = choices()
				if run % 2 == 0 then
					owned.Utility = { "InkGrenade", "InkRPG" }
				end
				local s = EquipModel.draft({ Loadouts = loadouts(), Selected = rng:NextInteger(1, 4), Choices = owned, All = all(), Prices = PRICES, NoRandom = true })
				for _ = 1, 30 do
					local action = rng:NextInteger(1, 10)
					if action <= 6 then
						local step = rng:NextInteger(1, 4)
						local list = items[KEYS[step]]
						local item = list[rng:NextInteger(1, #list)]
						local r = EquipModel.dPick(s, step, item)
						if item == "Random" then
							t.expect(r.Ok).toBe(false)
						end
					elseif action <= 7 then
						EquipModel.dQuick(s, rng:NextInteger(1, 4))
					elseif action <= 8 then
						EquipModel.dSave(s)
						t.expect(s.Edited).toBe(false)
						t.expect((s.Loadouts[s.Selected] :: any).Random).toBeNil()
					elseif action == 9 then
						EquipModel.idle(s)
						EquipModel.go(s, rng:NextInteger(1, 4))
					else
						local server = loadouts()
						server[1].Random = { Utility = true, Special = true }
						EquipModel.dReset(s, server, nil, rng:NextNumber() < 0.5)
					end
					t.expect((next(s.Random))).toBeNil()
					t.expect(EquipModel.dEquipPayload(s).Random).toBeNil()
					t.expect(EquipModel.dSavePayload(s).Random).toBeNil()
					t.expect(EquipModel.dCurrent(s, rng:NextInteger(1, 4)) ~= "Random").toBe(true)
					t.expect(s.Edited).toBe(differs(s))
					checks += 1
				end
			end
			t.expect(checks).toBe(100 * 30)
		end)
	end)

	t.describe("EquipModel blank join (2026-10-23)", function()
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

	t.describe("EquipSender equip", function()
		local function make(): (EquipSender.Sender, { { Name: string, Payload: any } })
			local sent: { { Name: string, Payload: any } } = {}
			local sender = EquipSender.new(function(name: string, payload: any): boolean
				table.insert(sent, { Name = name, Payload = payload })
				return true
			end)
			return sender, sent
		end

		local function names(sent: { { Name: string, Payload: any } }): { string }
			local out = {}
			for _, item in sent do
				table.insert(out, item.Name)
			end
			return out
		end

		t.it("mirrors the server's RequestEquipLoadout limit (burst 4, 1 per second)", function()
			t.expect(EquipSender.Limits.RequestEquipLoadout).toEqual({ Burst = 4, PerSecond = 1 })
			t.expect(EquipSender.Limits.RequestSaveLoadout).toEqual({ Burst = 4, PerSecond = 1 })
			t.expect(EquipSender.Limits.RequestSelectLoadout).toEqual({ Burst = 5, PerSecond = 2 })
		end)

		t.it("keeps only the latest equip and sends it on the next Step, counted and shown while it waits", function()
			local sender, sent = make()
			sender:Equip({ Primary = "InkAK" }, 0)
			sender:Equip({ Primary = "InkShotgun" }, 0.05)
			t.expect(#sent).toBe(0) -- nothing goes before a Step
			t.expect(sender:Pending()).toBe(1)
			t.expect(sender:Inspect().Equip).toEqual({ Primary = "InkShotgun" })
			sender:Step(0.05) -- no debounce
			t.expect(#sent).toBe(1)
			t.expect(sent[1].Name).toBe("RequestEquipLoadout")
			t.expect(sent[1].Payload.Primary).toBe("InkShotgun")
			t.expect(sender:Pending()).toBe(0)
			t.expect(sender:Inspect().Equip).toBeNil()
			t.expect(sender:Inspect().Sent).toEqual({ "RequestEquipLoadout" })
		end)

		t.it("flushes select, then equip, then saves", function()
			local sender, sent = make()
			sender:Save(2, { Index = 2 }, 10)
			sender:Equip({ Primary = "InkAK" }, 10)
			t.expect(sender:Pending()).toBe(2)
			sender:Select(2, 10) -- steps: the select, then the equip; the save still waits for its debounce
			t.expect(names(sent)).toEqual({ "RequestSelectLoadout", "RequestEquipLoadout" })
			t.expect(sender:Pending()).toBe(1)
			sender:Flush(10)
			t.expect(names(sent)).toEqual({ "RequestSelectLoadout", "RequestEquipLoadout", "RequestSaveLoadout" })
			t.expect(sender:Pending()).toBe(0)
		end)

		t.it("holds the equip behind a select that waits for its rate limit", function()
			local sender, sent = make()
			for index = 1, 5 do
				sender:Select(index, 0)
			end
			t.expect(#sent).toBe(5)
			sender:Select(3, 0) -- no select token left
			sender:Equip({ Primary = "InkAK" }, 0)
			sender:SaveNow(3, { Index = 3 }, 0)
			sender:Flush(0)
			t.expect(#sent).toBe(5)
			t.expect(sender:Pending()).toBe(3)
			sender:Step(0.5) -- one select token (2 per second)
			t.expect(names(sent)).toEqual({
				"RequestSelectLoadout",
				"RequestSelectLoadout",
				"RequestSelectLoadout",
				"RequestSelectLoadout",
				"RequestSelectLoadout",
				"RequestSelectLoadout",
				"RequestEquipLoadout",
				"RequestSaveLoadout",
			})
			t.expect(sent[6].Payload.Index).toBe(3)
		end)

		t.it("never sends more equips than the limit, and saves wait behind a held equip", function()
			local sender, sent = make()
			for i = 1, 4 do
				sender:Equip({ N = i }, 0)
				sender:Step(0)
			end
			t.expect(#sent).toBe(4)
			sender:Equip({ N = 5 }, 0.2)
			sender:SaveNow(1, { Index = 1 }, 0.2)
			sender:Flush(0.2)
			t.expect(#sent).toBe(4) -- no equip token: the save waits too (the order stays equip -> save)
			t.expect(sender:Pending()).toBe(2)
			sender:Step(1.05)
			t.expect(#sent).toBe(6)
			t.expect(sent[5].Name).toBe("RequestEquipLoadout")
			t.expect(sent[5].Payload.N).toBe(5)
			t.expect(sent[6].Name).toBe("RequestSaveLoadout")
		end)

		t.it("sends SaveNow on the next Step (no debounce), replacing a debounced save of that card", function()
			local sender, sent = make()
			sender:Save(2, { Index = 2, Primary = "InkAK" }, 0)
			sender:Step(0.1)
			t.expect(#sent).toBe(0) -- the picks' debounce
			sender:SaveNow(2, { Index = 2, Primary = "InkShotgun" }, 0.1)
			t.expect(sender:Pending()).toBe(1)
			sender:Step(0.1)
			t.expect(#sent).toBe(1)
			t.expect(sent[1].Name).toBe("RequestSaveLoadout")
			t.expect(sent[1].Payload.Primary).toBe("InkShotgun")
			sender:Step(1)
			t.expect(#sent).toBe(1) -- the debounced one is gone
		end)

		t.it("leaves the v1 save flow alone when no equip is used", function()
			local sender, sent = make()
			sender:Save(1, { Index = 1 }, 0)
			sender:Step(0.2)
			t.expect(#sent).toBe(0)
			sender:Step(0.4)
			t.expect(names(sent)).toEqual({ "RequestSaveLoadout" })
			t.expect(sender:Inspect().Equip).toBeNil()
		end)
	end)
end
