# PowerEffects "settle after spawn" hunks (exact multi_edit strings) -> after copies + checksums + hunks.json for the push.
import json
def cs(b):
    h = 0
    for x in b: h = (h * 31 + x) % 4294967296
    return h
def apply(src, hunks):
    for old, new in hunks:
        n = src.count(old)
        assert n == 1, (n, old[:80])
        src = src.replace(old, new)
    return src

pe = [
("\t  * Any player leaving: every admin spectating them stops (Powers Spectate cleared).\n",
 "\t  * Any player leaving: every admin spectating them stops (Powers Spectate cleared).\n"
 "\t(live check 2026-10-14; reference/admin_dashboard/build/live/match/RESULTS.md §9) After a spawn the Weapon gun is checked\n"
 "\tagain once that spawn's handlers are done (SettleWeapon through Options.Defer, default task.defer): WeaponService's own\n"
 "\tspawn equip (the Equip frame's slots for the match, or the selected loadout) runs after Respawned and replaced it (a\n"
 "\tsplat or a lobby deploy left the player holding the Equip frame's gun). A one-life weapon ends in that later step.\n"),
("\t\t    GetPlayers: default Players:GetPlayers. ReadAttribute: the match attributes (default ReplicatedStorage).\n",
 "\t\t    GetPlayers: default Players:GetPlayers. ReadAttribute: the match attributes (default ReplicatedStorage).\n"
 "\t\t    Defer (live check 2026-10-14): runs a spawn's Weapon re-check later (default task.defer; specs run it at once).\n"),
("\t\tinstance:Respawned(combatant), :ModifierChanged(combatant, name, active), :Removing(combatant)\n",
 "\t\tinstance:Respawned(combatant), :ModifierChanged(combatant, name, active), :Removing(combatant)\n"
 "\t\tinstance:SettleWeapon(combatant, weapon)   (live check 2026-10-14) the Weapon re-check after a spawn's handlers\n"),
("\tReadAttribute: ((name: string) -> any)?, -- (review fix 2026-10-14) the match attributes; default ReplicatedStorage\n}\n",
 "\tReadAttribute: ((name: string) -> any)?, -- (review fix 2026-10-14) the match attributes; default ReplicatedStorage\n"
 "\tDefer: ((fn: () -> ()) -> ())?, -- (live check 2026-10-14) a spawn's Weapon re-check; default task.defer\n}\n"),
("\tlocal readAttribute = options.ReadAttribute\n",
 "\tlocal readAttribute = options.ReadAttribute\n"
 "\tlocal defer = options.Defer or function(fn: () -> ())\n"
 "\t\ttask.defer(fn)\n"
 "\tend\n"),
("""		local weapon = powerOf(combatant, "Weapon")
		if type(weapon) == "string" then
			-- (review fix 2026-10-14, #11) a mode that picks the weapons keeps them
			if PowerEffects.ownLoadoutsAllowed(services, readAttribute) then
				PowerEffects.equipWeapon(services, id, weapon, true)
			end
			-- (review fix 2026-10-14, #4) a one-life weapon (a lobby player's "until spawn") ends with this life
			local player = combatant.Player
			if player ~= nil and oneLife[player.UserId] ~= nil then
				local ok, deployed = pcall(function(): any
					return player:GetAttribute(DEPLOYED)
				end)
				if not (ok and deployed == false) then -- a spawn that lands in the lobby is not their life yet
					oneLife[player.UserId] = nil
					if store.ForPlayer(player).Weapon == weapon then
						store.SetForPlayer(player, "Weapon", nil)
					end
				end
			end
		end
	end
""",
"""		local weapon = powerOf(combatant, "Weapon")
		if type(weapon) == "string" then
			-- (review fix 2026-10-14, #11) a mode that picks the weapons keeps them
			if PowerEffects.ownLoadoutsAllowed(services, readAttribute) then
				PowerEffects.equipWeapon(services, id, weapon, true)
			end
			-- (live check 2026-10-14) WeaponService's own spawn equip (its CharacterSpawned handler) can come after this
			-- signal and replace the gun: measured live, Respawned with the old Sniper still held (skipped), then the
			-- Equip frame's Burst Rifle. So the gun is checked again once this spawn's handlers are done.
			defer(function()
				safely("SettleWeapon", instance.SettleWeapon, instance, combatant, weapon)
			end)
		end
	end

	-- (live check 2026-10-14) A spawn's Weapon re-check, after its handlers: the power's gun is the primary again where
	-- own loadouts are allowed (skipped when it already is), then a one-life weapon (a lobby player's "until spawn")
	-- ends with this life. Nothing happens when the power changed meanwhile or the combatant is gone or splatted.
	function instance.SettleWeapon(_self: any, combatant: any, weapon: string)
		local id = combatant.Id
		if powerOf(combatant, "Weapon") ~= weapon or not exists(id) or not alive(id) then
			return
		end
		-- (review fix 2026-10-14, #11) a mode that picks the weapons keeps them
		if PowerEffects.ownLoadoutsAllowed(services, readAttribute) then
			PowerEffects.equipWeapon(services, id, weapon, true)
		end
		-- (review fix 2026-10-14, #4) a one-life weapon (a lobby player's "until spawn") ends with this life
		local player = combatant.Player
		if player ~= nil and oneLife[player.UserId] ~= nil then
			local ok, deployed = pcall(function(): any
				return player:GetAttribute(DEPLOYED)
			end)
			if not (ok and deployed == false) then -- a spawn that lands in the lobby is not their life yet
				oneLife[player.UserId] = nil
				if store.ForPlayer(player).Weapon == weapon then
					store.SetForPlayer(player, "Weapon", nil)
				end
			end
		end
	end
"""),
]

sp = [
("""			ReadAttribute = function(name: string): any
				return world.Attributes[name]
			end,
		})
		effects:Start()
""",
"""			ReadAttribute = function(name: string): any
				return world.Attributes[name]
			end,
			-- (live check 2026-10-14) a spawn's Weapon re-check runs at once unless the test queues it (world.Queue)
			Defer = function(fn: () -> ())
				if world.Queue ~= nil then
					table.insert(world.Queue, fn)
				else
					fn()
				end
			end,
		})
		effects:Start()
"""),
("""			world.respawn(12) -- the life after: their own loadout
			t.expect(#world.calls("Equip")).toBe(equips)
			t.expect(world.Slots[12].Primary).toBe("InkAK")
		end)
""",
"""			world.respawn(12) -- the life after: their own loadout
			t.expect(#world.calls("Equip")).toBe(equips)
			t.expect(world.Slots[12].Primary).toBe("InkAK")
		end)

		-- (live check 2026-10-14, RESULTS.md §9) measured live: Respawned fires with the old gun still held, then
		-- WeaponService's own spawn equip puts the Equip frame's slots on: the deferred re-check equips the gun again
		t.it("is equipped again after the spawn's own equip when that comes after Respawned", function()
			local world, effects = setup()
			world.Queue = {}
			Powers.SetForPlayer(world.Alice, "Weapon", "InkSniper")
			effects:Apply(world.Alice, 12, "Weapon", "InkSniper")
			t.expect(world.Slots[12].Primary).toBe("InkSniper")
			world.die(12)
			world.Combatants[12].Alive = true
			world.Services.RespawnService.Respawned:Fire(world.Combatants[12]) -- the old Sniper is still held: skipped
			t.expect(#world.calls("Equip")).toBe(1)
			world.Slots[12] = { Primary = "InkBurstRifle", Secondary = "InkPistol", Utility = "InkGrenade" } -- the spawn equip
			t.expect(#world.Queue).toBe(1)
			for _, fn in world.Queue do
				fn()
			end
			t.expect(#world.calls("Equip")).toBe(2)
			t.expect(world.Slots[12].Primary).toBe("InkSniper")
		end)

		t.it("a one-life weapon outlasts the spawn's own equip and ends after the re-check", function()
			local world, _effects = setup()
			world.Queue = {}
			PowerEffects.armOneLife(world.Alice, "InkSniper")
			world.Alice:SetAttribute("Deployed", true)
			world.Slots[12] = { Primary = "InkAK", Secondary = "InkPistol", Utility = "InkGrenade" }
			world.Services.RespawnService.Respawned:Fire(world.Combatants[12]) -- the deploy: equipped at once
			t.expect(world.Slots[12].Primary).toBe("InkSniper")
			t.expect(Powers.ForPlayer(world.Alice).Weapon).toBe("InkSniper") -- not used up before the re-check
			world.Slots[12] = { Primary = "InkBurstRifle", Secondary = "InkPistol", Utility = "InkGrenade" } -- the spawn equip
			for _, fn in world.Queue do
				fn()
			end
			t.expect(world.Slots[12].Primary).toBe("InkSniper")
			t.expect(PowerEffects.oneLifeOf(world.Alice)).toBeNil()
			t.expect(Powers.ForPlayer(world.Alice).Weapon).toBeNil()
		end)
"""),
]

out = {}
for name, hunks in (("PowerEffects.lua", pe), ("PowerEffects.spec.lua", sp)):
    src = open("before/" + name, encoding="utf-8").read()
    new = apply(src, hunks)
    open("after/" + name, "w", encoding="utf-8").write(new)
    print(name, "before", cs(src.encode()), "after", cs(new.encode()))
    out[name] = [{"old_string": o, "new_string": n} for o, n in hunks]
json.dump(out, open("weapon_fix_hunks.json", "w"), indent=1)
