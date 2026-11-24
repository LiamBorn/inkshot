--!strict
--[[
	Lobby/TutorialModel (2026-11-23, first-time tutorial; reference/tutorial/build/CHANGES.md): the tutorial's rules,
	pure. Who gets it, the step a match server resumes, the TUTORIAL PROGRESS node states, and what each snapshot of
	the live screens points at (LOADOUT -> PRIMARY / ASSAULT RIFLE -> SECONDARY / PISTOL -> UTILITY / GRENADE ->
	PLAY -> a mode card -> the match's Loadout Select cards). Plus the contracts it leans on: the hidden TutorialStep
	setting, SELECT A MODE's card names, the Loadout's slots and the item ids.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local Controllers = StarterPlayer.StarterPlayerScripts.Client.Controllers
local Model = require(Controllers.TutorialController.TutorialModel) :: any

local function snap(over: { [string]: any }?): any
	local s: { [string]: any } = {
		Done = 0,
		IsMatch = false,
		Clicked = {},
		Picked = {},
		EquipPicked = {},
	}
	for k, v in over or {} do
		s[k] = v
	end
	return s
end

-- the Loadout binder's Inspect(): rows AK (1), Burst (2), Shotgun (3) on Primary
local function loadout(over: { [string]: any }?): any
	local l: { [string]: any } = {
		Open = true,
		View = "Guns",
		Slot = "Primary",
		Rows = {
			{ Id = "InkAK", Index = 1, Selected = true, Equipped = true },
			{ Id = "InkBurstRifle", Index = 2, Selected = false, Equipped = false, Locked = true },
			{ Id = "InkShotgun", Index = 3, Selected = false, Equipped = false, Locked = true },
		},
		Action = { State = "Equipped", Visible = true, Inert = true },
	}
	for k, v in over or {} do
		l[k] = v
	end
	return l
end

return function(t: TestKit.Context)
	t.describe("TutorialModel: who gets it", function()
		t.it("a new player in the lobby: yes; a veteran who never started it: no", function()
			t.expect(Model.shouldRun(0, 0, false)).toBe(true)
			t.expect(Model.shouldRun(0, nil, false)).toBe(true)
			t.expect(Model.shouldRun(0, 4, false)).toBe(false)
		end)

		t.it("a player who started it finishes it, matches or not; 3 = done", function()
			t.expect(Model.shouldRun(1, 0, false)).toBe(true)
			t.expect(Model.shouldRun(2, 1, false)).toBe(true)
			t.expect(Model.shouldRun(3, 0, false)).toBe(false)
			t.expect(Model.shouldRun(99, 0, false)).toBe(false)
		end)

		t.it("a match server never starts it; it finishes step 3 there", function()
			t.expect(Model.shouldRun(0, 0, true)).toBe(false)
			t.expect(Model.shouldRun(1, 0, true)).toBe(true)
			t.expect(Model.shouldRun(2, 0, true)).toBe(true)
		end)

		t.it("garbage saves count as 0", function()
			t.expect(Model.shouldRun("2", 0, false)).toBe(true)
			t.expect(Model.effectiveStep(0 / 0, false)).toBe(0)
			t.expect(Model.effectiveStep(math.huge, false)).toBe(0)
			t.expect(Model.effectiveStep(-4, false)).toBe(0)
			t.expect(Model.effectiveStep(2.7, false)).toBe(2)
		end)

		t.it("on a match server PICK A MODE is behind the player even if its save hadn't landed", function()
			t.expect(Model.effectiveStep(1, true)).toBe(2)
			t.expect(Model.effectiveStep(1, false)).toBe(1)
			t.expect(Model.effectiveStep(2, true)).toBe(2)
			t.expect(Model.effectiveStep(0, true)).toBe(0)
		end)

		t.it("nodes: done, then current, then locked", function()
			t.expect(Model.nodeStates(0)).toEqual({ "Current", "Locked", "Locked" })
			t.expect(Model.nodeStates(1)).toEqual({ "Done", "Current", "Locked" })
			t.expect(Model.nodeStates(3)).toEqual({ "Done", "Done", "Done" })
			t.expect(Model.nodeStates(2, 4)).toEqual({ "Done", "Done", "Current", "Locked" })
		end)
	end)

	t.describe("TutorialModel: step 1, GEAR UP", function()
		t.it("the lobby: LOADOUT, isolated, with its tooltip", function()
			local d = Model.decide(snap({ Screen = "LobbyScreen" }))
			t.expect(d.Focus.Key).toBe("Lobby.Loadout")
			t.expect(d.Focus.Screen).toBe("LobbyScreen")
			t.expect(d.Focus.Paths).toEqual({ "Screen.Hotbar.Categories.LoadoutBtn" })
			t.expect(d.Focus.Isolate).toBe(true)
			t.expect(d.Focus.Tooltip).toBe("OPEN YOUR LOADOUT")
		end)

		t.it("another screen (the Shop): nothing to point at", function()
			t.expect(Model.decide(snap({ Screen = "WeaponShopScreen" })).Focus).toBeNil()
			t.expect(Model.decide(snap({ Screen = nil })).Focus).toBeNil()
		end)

		t.it("the Loadout on another slot: that slot's tab first", function()
			local d = Model.decide(snap({ Screen = "WeaponsScreen", Loadout = loadout({ Slot = "Utility" }) }))
			t.expect(d.Focus.Key).toBe("Loadout.Slot.Primary")
			t.expect(d.Focus.Paths).toEqual({ "Screen.Board.Slots.Slot1" })
			t.expect(d.Focus.Tooltip).toBe("OPEN PRIMARY")
			t.expect(d.Focus.Isolate).toBe(false)
		end)

		t.it("the row: even when it is selected already the player clicks it", function()
			local d = Model.decide(snap({ Screen = "WeaponsScreen", Loadout = loadout() }))
			t.expect(d.Focus.Key).toBe("Loadout.Row.InkAK")
			t.expect(d.Focus.Paths).toEqual({ "Screen.Board.List.Rows.Row1" })
			t.expect(d.Focus.Click).toBe("InkAK")
			t.expect(d.Focus.Tooltip).toBe("SELECT THE ASSAULT RIFLE")
		end)

		t.it("clicked + EQUIPPED (the starters): the gun is done, no BUY / EQUIP", function()
			local d = Model.decide(snap({ Screen = "WeaponsScreen", Loadout = loadout(), Clicked = { InkAK = true } }))
			t.expect(d.Picked).toBe("InkAK")
			t.expect(d.Focus).toBeNil()
		end)

		t.it("clicked but not selected yet (the click is on its way): stays on the row", function()
			local l = loadout()
			l.Rows[1].Selected = false
			local d = Model.decide(snap({ Screen = "WeaponsScreen", Loadout = l, Clicked = { InkAK = true } }))
			t.expect(d.Focus.Key).toBe("Loadout.Row.InkAK")
		end)

		t.it("a gun that needs it: EQUIP IT! / BUY IT! on the action button", function()
			local l = loadout({ Action = { State = "Equip", Visible = true, Inert = false } })
			l.Rows[1].Equipped = false
			local d = Model.decide(snap({ Screen = "WeaponsScreen", Loadout = l, Clicked = { InkAK = true } }))
			t.expect(d.Focus.Key).toBe("Loadout.Action.InkAK")
			t.expect(d.Focus.Paths).toEqual({ "Screen.Board.Info.ActionBtn" })
			t.expect(d.Focus.Tooltip).toBe("EQUIP IT!")
			l.Action = { State = "Buy", Visible = true, Inert = false }
			d = Model.decide(snap({ Screen = "WeaponsScreen", Loadout = l, Clicked = { InkAK = true } }))
			t.expect(d.Focus.Tooltip).toBe("BUY IT!")
		end)

		t.it("in order: AK, then the Pistol on SECONDARY, then the Grenade on UTILITY", function()
			local d = Model.decide(snap({ Screen = "WeaponsScreen", Loadout = loadout(), Picked = { InkAK = true } }))
			t.expect(d.Focus.Key).toBe("Loadout.Slot.Secondary")
			t.expect(d.Focus.Paths).toEqual({ "Screen.Board.Slots.Slot2" })
			local pistol = loadout({
				Slot = "Secondary",
				Rows = { { Id = "InkPistol", Index = 1, Selected = true, Equipped = true } },
			})
			d = Model.decide(snap({ Screen = "WeaponsScreen", Loadout = pistol, Picked = { InkAK = true } }))
			t.expect(d.Focus.Key).toBe("Loadout.Row.InkPistol")
			t.expect(d.Focus.Tooltip).toBe("SELECT THE PISTOL")
			d = Model.decide(snap({ Screen = "WeaponsScreen", Loadout = pistol, Picked = { InkAK = true, InkPistol = true } }))
			t.expect(d.Focus.Key).toBe("Loadout.Slot.Utility")
			t.expect(d.Focus.Paths).toEqual({ "Screen.Board.Slots.Slot3" })
			local utility = loadout({
				Slot = "Utility",
				Rows = {
					{ Id = "InkGrenade", Index = 1, Selected = true, Equipped = true },
					{ Id = "InkRPG", Index = 2, Selected = false, Equipped = false, Locked = true },
				},
			})
			d = Model.decide(snap({ Screen = "WeaponsScreen", Loadout = utility, Picked = { InkAK = true, InkPistol = true } }))
			t.expect(d.Focus.Key).toBe("Loadout.Row.InkGrenade")
			t.expect(d.Focus.Tooltip).toBe("SELECT THE GRENADE")
		end)

		t.it("all three picked: step 1 is done (wherever the player is)", function()
			local all = { InkAK = true, InkPistol = true, InkGrenade = true }
			t.expect(Model.decide(snap({ Screen = "WeaponsScreen", Loadout = loadout(), Picked = all })).Complete).toBe(1)
			t.expect(Model.decide(snap({ Screen = "LobbyScreen", Picked = all })).Complete).toBe(1)
		end)

		t.it("the skins view or rows still building: wait", function()
			t.expect(Model.decide(snap({ Screen = "WeaponsScreen", Loadout = loadout({ View = "Skins" }) })).Focus).toBeNil()
			t.expect(Model.decide(snap({ Screen = "WeaponsScreen", Loadout = loadout({ Rows = {} }) })).Focus).toBeNil()
			t.expect(Model.decide(snap({ Screen = "WeaponsScreen", Loadout = loadout({ Open = false }) })).Focus).toBeNil()
		end)
	end)

	t.describe("TutorialModel: step 2, PICK A MODE", function()
		t.it("still on the Loadout: BACK TO THE LOBBY on its X", function()
			local d = Model.decide(snap({ Done = 1, Screen = "WeaponsScreen", Loadout = loadout() }))
			t.expect(d.Focus.Key).toBe("Loadout.Close")
			t.expect(d.Focus.Paths).toEqual({ "Screen.Board.CloseBtn" })
		end)

		t.it("the lobby: PLAY, isolated", function()
			local d = Model.decide(snap({ Done = 1, Screen = "LobbyScreen", Match = "Idle" }))
			t.expect(d.Focus.Key).toBe("Lobby.Play")
			t.expect(d.Focus.Paths).toEqual({ "Screen.SpawnBtn" })
			t.expect(d.Focus.Isolate).toBe(true)
			t.expect(d.Focus.Tooltip).toBe("PRESS PLAY")
		end)

		t.it("SELECT A MODE: the three cards in one spotlight", function()
			local d = Model.decide(snap({ Done = 1, Screen = "GamemodesScreen", Match = "Idle" }))
			t.expect(d.Focus.Key).toBe("Modes.Cards")
			t.expect(d.Focus.Paths).toEqual({
				"Screen.Board.Content.Cards.CaptureTheFlagCard",
				"Screen.Board.Content.Cards.TeamDeathmatchCard",
				"Screen.Board.Content.Cards.FreeForAllCard",
			})
			t.expect(d.Focus.Tooltip).toBe("PICK A MODE")
		end)

		t.it("searching: the searching card, passive; in the lobby the Matching Bar carries it", function()
			local d = Model.decide(snap({ Done = 1, Screen = "GamemodesScreen", Match = "Searching", SearchCard = "FreeForAllCard" }))
			t.expect(d.Focus.Key).toBe("Modes.Searching")
			t.expect(d.Focus.Paths).toEqual({ "Screen.Board.Content.Cards.FreeForAllCard" })
			t.expect(d.Focus.Passive).toBe(true)
			t.expect(Model.decide(snap({ Done = 1, Screen = "LobbyScreen", Match = "Searching" })).Focus).toBeNil()
		end)

		t.it("a cancelled search: the cards again", function()
			local d = Model.decide(snap({ Done = 1, Screen = "GamemodesScreen", Match = "Cancelled" }))
			t.expect(d.Focus.Key).toBe("Modes.Cards")
		end)

		t.it("a match found: step 2 is done", function()
			for _, s in { "Found", "Starting", "Teleporting" } do
				t.expect(Model.decide(snap({ Done = 1, Screen = "GamemodesScreen", Match = s })).Complete).toBe(2)
			end
		end)

		t.it("back in a lobby before step 3 (a trip that failed): PLAY again, never completes twice", function()
			local d = Model.decide(snap({ Done = 2, Screen = "LobbyScreen", Match = "Idle" }))
			t.expect(d.Focus.Key).toBe("Lobby.Play")
			t.expect(Model.decide(snap({ Done = 2, Screen = "LobbyScreen", Match = "Found" })).Complete).toBeNil()
		end)
	end)

	t.describe("TutorialModel: step 3, the match's Loadout Select", function()
		local function equip(over: { [string]: any }?): any
			local e: { [string]: any } = { Open = true, Opened = true, ListStep = 1, Cards = { "InkAK" } }
			for k, v in over or {} do
				e[k] = v
			end
			return e
		end

		t.it("waits for the frame to pop up", function()
			local d = Model.decide(snap({ Done = 2, IsMatch = true, Equip = { Open = false, Opened = false } }))
			t.expect(d.Focus).toBeNil()
			t.expect(d.Complete).toBeNil()
		end)

		t.it("the AK's card first, then SECONDARY's tab, the Pistol, UTILITY, the Grenade", function()
			local d = Model.decide(snap({ Done = 2, IsMatch = true, Equip = equip() }))
			t.expect(d.Focus.Key).toBe("Equip.Card.InkAK")
			t.expect(d.Focus.Screen).toBe("EquipScreen")
			t.expect(d.Focus.Paths).toEqual({ "Screen.Board.Content.List.Card_InkAK" })
			t.expect(d.Focus.Click).toBe("InkAK")
			t.expect(d.Focus.Tooltip).toBe("PICK THE ASSAULT RIFLE")
			d = Model.decide(snap({ Done = 2, IsMatch = true, Equip = equip(), Clicked = { InkAK = true } }))
			t.expect(d.EquipPicked).toBe("InkAK")
			d = Model.decide(snap({ Done = 2, IsMatch = true, Equip = equip(), EquipPicked = { InkAK = true } }))
			t.expect(d.Focus.Key).toBe("Equip.Slot.Secondary")
			t.expect(d.Focus.Paths).toEqual({ "Screen.Board.Content.Slots.Slot2" })
			d = Model.decide(snap({
				Done = 2,
				IsMatch = true,
				Equip = equip({ ListStep = 2, Cards = { "InkPistol" } }),
				EquipPicked = { InkAK = true },
			}))
			t.expect(d.Focus.Key).toBe("Equip.Card.InkPistol")
			d = Model.decide(snap({
				Done = 2,
				IsMatch = true,
				Equip = equip({ ListStep = 2, Cards = { "InkPistol" } }),
				EquipPicked = { InkAK = true, InkPistol = true },
			}))
			t.expect(d.Focus.Key).toBe("Equip.Slot.Utility")
			d = Model.decide(snap({
				Done = 2,
				IsMatch = true,
				Equip = equip({ ListStep = 3, Cards = { "InkGrenade", "InkRPG" } }),
				EquipPicked = { InkAK = true, InkPistol = true },
			}))
			t.expect(d.Focus.Key).toBe("Equip.Card.InkGrenade")
			t.expect(d.Focus.Tooltip).toBe("PICK THE GRENADE")
		end)

		t.it("all three picked, or the frame locked first: step 3 (the tutorial) is done", function()
			local all = { InkAK = true, InkPistol = true, InkGrenade = true }
			t.expect(Model.decide(snap({ Done = 2, IsMatch = true, Equip = equip(), EquipPicked = all })).Complete).toBe(3)
			t.expect(Model.decide(snap({ Done = 2, IsMatch = true, Equip = equip({ Open = false }) })).Complete).toBe(3)
		end)

		t.it("a gun this player doesn't have in the list is skipped", function()
			local d = Model.decide(snap({ Done = 2, IsMatch = true, Equip = equip({ Cards = { "InkBurstRifle" } }) }))
			t.expect(d.EquipPicked).toBe("InkAK")
		end)

		t.it("a lobby server where the frame opened with step 2 done (Studio's one-server trip): step 3 runs there", function()
			local d = Model.decide(snap({ Done = 2, Screen = "LobbyScreen", Match = "Teleporting", Equip = equip() }))
			t.expect(d.Focus.Key).toBe("Equip.Card.InkAK")
			d = Model.decide(snap({ Done = 2, Screen = "LobbyScreen", Match = "Idle", Equip = { Open = false, Opened = false } }))
			t.expect(d.Focus.Key).toBe("Lobby.Play")
		end)

		t.it("a match server with steps still to do in the lobby (0, 1): nothing there", function()
			t.expect(Model.decide(snap({ Done = 0, IsMatch = true, Equip = equip() })).Focus).toBeNil()
			t.expect(Model.decide(snap({ Done = 1, IsMatch = true, Equip = equip() })).Focus).toBeNil()
		end)

		t.it("done: nothing at all", function()
			t.expect(Model.decide(snap({ Done = 3, Screen = "LobbyScreen" }))).toEqual({})
			t.expect(Model.decide(snap({ Done = 3, IsMatch = true, Equip = equip() }))).toEqual({})
		end)
	end)

	t.describe("TutorialModel: COACH's lines (the narrator)", function()
		t.it("step 1 opens with the welcome, then LOADOUT's own line, each once", function()
			local said: { [string]: boolean } = {}
			local key, line = Model.lineFor("Lobby.Loadout", 0, said)
			t.expect(key).toBe("Intro")
			t.expect(line.Wait).toBe(true)
			t.expect(line.Skip).toBeNil() -- no SKIP on the very first line (D18: from the next waiting line on)
			said.Intro = true
			key, line = Model.lineFor("Lobby.Loadout", 0, said)
			t.expect(key).toBe("Lobby.Loadout")
			t.expect(line.HandOver).toBe(true)
			said[key :: string] = true
			t.expect((Model.lineFor("Lobby.Loadout", 0, said))).toBeNil()
		end)

		t.it("the welcome is step 1's only: a later LOADOUT focus has no welcome", function()
			local key = Model.lineFor("Lobby.Loadout", 1, {})
			t.expect(key).toBe("Lobby.Loadout")
		end)

		t.it("every gun's BUY / EQUIP shares one line (Loadout.Action), said once", function()
			local said: { [string]: boolean } = {}
			local key = Model.lineFor("Loadout.Action.InkAK", 0, said)
			t.expect(key).toBe("Loadout.Action")
			said[key :: string] = true
			t.expect((Model.lineFor("Loadout.Action.InkPistol", 0, said))).toBeNil()
		end)

		t.it("sub-steps without a line say nothing (the spotlight goes straight on)", function()
			t.expect((Model.lineFor("Equip.Slot.Secondary", 2, {}))).toBeNil()
			t.expect((Model.lineFor("Modes.Searching", 1, {}))).toBeNil()
			t.expect((Model.lineFor(nil, 0, {}))).toBeNil()
		end)

		t.it("waiting lines after the welcome carry SKIP; the match's lines are compact; every line fits the box", function()
			t.expect(Model.Lines["Loadout.Row.InkAK"].Skip).toBe(true)
			t.expect(Model.Lines["Loadout.Close"].Skip).toBe(true)
			t.expect(Model.Lines["Equip.Card.InkAK"].Compact).toBe(true)
			t.expect(Model.Lines.Complete.Auto).toBe(true)
			t.expect(Model.Speaker).toBe("COACH")
			for name, line in Model.Lines do
				-- D7: at most 140 letters; one way to go on (Wait, HandOver or Auto)
				t.expect(#line.Text <= 140).toBe(true)
				local ways = (if line.Wait then 1 else 0) + (if line.HandOver then 1 else 0) + (if line.Auto then 1 else 0)
				if ways ~= 1 then
					t.fail(name .. " needs exactly one of Wait / HandOver / Auto")
				end
			end
		end)

		t.it("every line belongs to a sub-step the model can point at (no orphan keys)", function()
			local known = {
				Intro = true, Complete = true, ["Lobby.Loadout"] = true, ["Loadout.Row.InkAK"] = true,
				["Loadout.Slot.Secondary"] = true, ["Loadout.Row.InkPistol"] = true, ["Loadout.Slot.Utility"] = true,
				["Loadout.Row.InkGrenade"] = true, ["Loadout.Action"] = true, ["Loadout.Close"] = true,
				["Lobby.Play"] = true, ["Modes.Cards"] = true, ["Equip.Card.InkAK"] = true,
			}
			for name in Model.Lines do
				t.expect(known[name]).toBe(true)
			end
		end)
	end)

	t.describe("TutorialModel: the contracts it leans on", function()
		t.it("TutorialStep is a hidden number 0..3 that starts at 0", function()
			local SettingsConfig = require(ReplicatedStorage.Shared.Config.SettingsConfig) :: any
			local field = SettingsConfig.Fields[Model.SettingKey]
			t.expect(field).never.toBeNil()
			t.expect(field.Kind).toBe("number")
			t.expect(field.Default).toBe(0)
			t.expect(field.Min).toBe(0)
			t.expect(field.Max).toBe(Model.Total)
			t.expect(field.Hidden).toBe(true)
		end)

		t.it("SELECT A MODE's cards are the ones it points at", function()
			local layout = Controllers.GamemodesController:FindFirstChild("SelectModeLayout")
			t.expect(layout).never.toBeNil()
			t.expect((require(layout :: ModuleScript) :: any).CARD_ORDER).toEqual(Model.ModeCards)
		end)

		t.it("the Loadout's slots are Primary, Secondary, Utility in that order", function()
			local wlm = Controllers.LobbyController:FindFirstChild("WeaponLoadoutModel")
			t.expect(wlm).never.toBeNil()
			local slots = (require(wlm :: ModuleScript) :: any).Slots
			for _, item in Model.Items do
				t.expect(slots[item.SlotIndex]).toBe(item.Slot)
			end
		end)

		t.it("the three guns exist in the catalog", function()
			local ItemCatalog = require(ReplicatedStorage.Shared.Config.ItemCatalog) :: any
			for _, item in Model.Items do
				t.expect(ItemCatalog.Items[item.Id]).never.toBeNil()
			end
		end)

		t.it("every path is a plain dotted path", function()
			for _, path in Model.Paths do
				t.expect(string.find(string.format(path, 1), "^Screen%.[%w%.%_]+$") ~= nil).toBe(true)
			end
		end)
	end)
end
