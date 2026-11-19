--!strict
-- Equip/EquipControllerV4 (LoadoutSelect v2 build, ls2-flow, 2026-10-27; reference/loadout_select_v2/build/CONTRACT.md,
-- build/flow/CHANGES.md): EquipController's two LoadoutSelect v2 rules, pure. With the V4 view (one row of slots, no
-- categories) Q / E and pad LB / RB step to the previous / next slot with a choice (EquipController.slotStep: from the
-- slot being picked, else from before the first / after the last one; nothing at either end; a slot with one owned item
-- is passed), and the join's auto-deploy waits the module attribute AutoDeployDelay when it is set, else the view's own
-- AutoDeployDelay (EquipViewV4: 0, its :Picked already returns the time the screen is gone), else
-- EquipController.AutoDeployDelay (0.6 s: V3 and older views have none). The key handler and the deploy timer need a
-- bound screen: build/flow/smoke_v4.lua drives them in Edit mode with the real EquipViewV4.

local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local Equip = StarterPlayer.StarterPlayerScripts.Client.Controllers.EquipController
local EquipController = require(Equip) :: any
local EquipModel = require(Equip.EquipModel)

-- Secondary has one owned item (passed); the others have a choice
local OWNED = {
	Primary = { "InkAK", "InkBurstRifle" },
	Secondary = { "InkPistol" },
	Utility = { "InkGrenade", "InkRPG" },
	Special = { "TidalSlam", "InkTempest" },
}

local function loadouts(): { any }
	local list = {}
	for i = 1, 4 do
		list[i] = { Primary = "InkAK", Secondary = "InkPistol", Utility = "InkGrenade", Special = "TidalSlam", Skins = {} }
	end
	return list
end

-- a LoadoutSelect draft as EquipController makes it for V3 / V4 (NoRandom), with `owned` items per slot
local function draft(owned: { [string]: { string } }?): any
	local choices = owned or OWNED
	return EquipModel.draft({ Loadouts = loadouts(), Selected = 1, Choices = choices, All = choices, Prices = {}, NoRandom = true })
end

-- the state with slot `step` open (EquipModel.go), or with none open (step 0: Ready, as after the last pick)
local function at(state: any, step: number): any
	if step == 0 then
		EquipModel.idle(state)
	else
		EquipModel.go(state, step)
	end
	return state
end

return function(t: TestKit.Context)
	t.describe("Q / E with V4: the one row of slots (slotStep)", function()
		t.it("steps to the next / previous slot with a choice, passing a slot with one owned item", function()
			local state = draft()
			t.expect(EquipController.slotStep(at(state, 1), 1)).toBe(3)
			t.expect(EquipController.slotStep(at(state, 3), 1)).toBe(4)
			t.expect(EquipController.slotStep(at(state, 4), -1)).toBe(3)
			t.expect(EquipController.slotStep(at(state, 3), -1)).toBe(1)
		end)

		t.it("does nothing at either end", function()
			local state = draft()
			t.expect(EquipController.slotStep(at(state, 1), -1)).toBeNil()
			t.expect(EquipController.slotStep(at(state, 4), 1)).toBeNil()
		end)

		t.it("with no slot open (Ready) E opens the first slot with a choice and Q the last one", function()
			local state = at(draft(), 0)
			t.expect(state.Phase).toBe("Ready")
			t.expect(EquipController.slotStep(state, 1)).toBe(1)
			t.expect(EquipController.slotStep(state, -1)).toBe(4)
		end)

		t.it("opens a slot from the one being picked even when it is a one-item slot", function()
			local state = at(draft(), 2) -- a click on Secondary (one owned) opened it
			t.expect(EquipController.slotStep(state, 1)).toBe(3)
			t.expect(EquipController.slotStep(state, -1)).toBe(1)
		end)

		t.it("visits Secondary when it has a choice, and opens nothing when no slot has one", function()
			local rich = table.clone(OWNED)
			rich.Secondary = { "InkPistol", "InkShotgun" }
			local state = draft(rich)
			t.expect(EquipController.slotStep(at(state, 1), 1)).toBe(2)
			t.expect(EquipController.slotStep(at(state, 3), -1)).toBe(2)
			local single = { Primary = { "InkAK" }, Secondary = { "InkPistol" }, Utility = { "InkGrenade" }, Special = { "TidalSlam" } }
			local none = at(draft(single), 0)
			t.expect(EquipController.slotStep(none, 1)).toBeNil()
			t.expect(EquipController.slotStep(none, -1)).toBeNil()
		end)

		t.it("reads a v1 state the same way (EquipModel.new)", function()
			local state = EquipModel.new({ Loadouts = loadouts(), Selected = 1, Choices = OWNED })
			t.expect(state.Step).toBe(1)
			t.expect(EquipController.slotStep(state, 1)).toBe(3)
			t.expect(EquipController.slotStep(state, -1)).toBeNil()
		end)
	end)

	t.describe("the join's auto-deploy delay (deployDelay)", function()
		t.it("takes the module attribute AutoDeployDelay first", function()
			t.expect(EquipController.deployDelay(0.25, { AutoDeployDelay = 0 })).toBe(0.25)
			t.expect(EquipController.deployDelay(0, nil)).toBe(0)
			t.expect(EquipController.deployDelay(1.5, { Design = "V3" })).toBe(1.5)
		end)

		t.it("else the view's own: EquipViewV4 says 0 (the screen is gone when its :Picked says)", function()
			local EquipViewV4 = require(Equip.EquipViewV4) :: any
			t.expect(EquipViewV4.Design).toBe("V4")
			t.expect(EquipViewV4.AutoDeployDelay).toBe(0)
			t.expect(EquipController.deployDelay(nil, setmetatable({}, EquipViewV4))).toBe(0)
			t.expect(EquipController.deployDelay(nil, { AutoDeployDelay = 0.4 })).toBe(0.4)
		end)

		t.it("else EquipController.AutoDeployDelay (0.6 s): V3 views have none", function()
			local EquipViewV3 = require(Equip.EquipViewV3) :: any
			t.expect(EquipController.AutoDeployDelay).toBe(0.6)
			t.expect(EquipViewV3.AutoDeployDelay).toBeNil()
			t.expect(EquipController.deployDelay(nil, setmetatable({}, EquipViewV3))).toBe(0.6)
			t.expect(EquipController.deployDelay(nil, nil)).toBe(0.6)
		end)

		t.it("ignores values that are not a delay", function()
			t.expect(EquipController.deployDelay(-1, { AutoDeployDelay = 0 })).toBe(0)
			t.expect(EquipController.deployDelay("0.2", nil)).toBe(0.6)
			t.expect(EquipController.deployDelay(nil, { AutoDeployDelay = -0.5 })).toBe(0.6)
			t.expect(EquipController.deployDelay(nil, { AutoDeployDelay = "0" })).toBe(0.6)
		end)
	end)
end
