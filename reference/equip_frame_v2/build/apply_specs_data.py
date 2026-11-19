"""Migrations.spec for profile v11 (Equip frame v2) + the new golden v11 fixture."""
import re
src = open("pull/Migrations.spec.lua", encoding="utf-8").read()
def one(old, new):
    global src
    n = src.count(old); assert n == 1, (n, old[:90]); src = src.replace(old, new)

# 1. the golden v10 test becomes "v10 migrates to v11" (kept on ProfileV10)
old_golden = '''		t.it("loads the golden v10 profile untouched: three consumables held, a used-up reroll, a running and an ended boost", function()
			local golden = ProfileV10()
			local result = Migrations.run(golden, { Now = NOW })
			t.expect(result.FromVersion).toBe(10)
			t.expect(result.ToVersion).toBe(10)
			t.expect(result.Data).toEqual(ProfileV10())
			local loaded = ProfileSchema.load(golden, NOW)
			t.expect(loaded.Error).toBeNil()
			t.expect(loaded.Migrated).toBe(false)'''
new_golden = '''		t.it("loads the golden v10 profile with its v10 fields untouched: three consumables held, a used-up reroll, a running and an ended boost", function()
			local golden = ProfileV10()
			local result = Migrations.run(golden, { Now = NOW })
			t.expect(result.FromVersion).toBe(10)
			t.expect(result.ToVersion).toBe(11) -- (Equip frame v2) v10 -> v11 only moves the version
			local expected = ProfileV10()
			expected.SchemaVersion = 11
			t.expect(result.Data).toEqual(expected)
			local loaded = ProfileSchema.load(golden, NOW)
			t.expect(loaded.Error).toBeNil()
			t.expect(loaded.Migrated).toBe(true)'''
one(old_golden, "@@GOLDEN10@@")
# 2. every other "current golden profile" use moves to ProfileV11 (the v11 golden)
src = src.replace("ProfileV10()", "ProfileV11()")
src = src.replace("@@GOLDEN10@@", new_golden)
# the golden v10 test's last line compares the input with ProfileV10 (never modified)
one('''			t.expect(golden).toEqual(ProfileV11()) -- never modified''', '''			t.expect(golden).toEqual(ProfileV10()) -- never modified''')
one('''local ProfileV10 = require(script.Parent.Fixtures.ProfileV10)''',
    '''local ProfileV10 = require(script.Parent.Fixtures.ProfileV10)
local ProfileV11 = require(script.Parent.Fixtures.ProfileV11) -- (2026-10-14, Equip frame v2) the current golden profile''')
# 3. version literals of a full migration / load
one('''			t.expect(Migrations.CurrentVersion).toBe(10)''', '''			t.expect(Migrations.CurrentVersion).toBe(11)''')
one('''v9: weapons screen; v10: the Inventory)", function()''', '''v9: weapons screen; v10: the Inventory; v11: Equip frame v2)", function()''')
for old in ['''			t.expect(data.SchemaVersion).toBe(10)
			t.expect(data.WeaponKills).toEqual({}) -- (v5) counting starts at v5''',
            '''			t.expect(data.SchemaVersion).toBe(10)
			t.expect(data.Currency).toBe(50)''']:
    one(old, old.replace("toBe(10)", "toBe(11)", 1))
one('''			-- -> v10 (the Inventory)
			t.expect(result.ToVersion).toBe(10)
			local data = result.Data
			t.expect(data.SchemaVersion).toBe(10)''', '''			-- -> v10 (the Inventory) -> v11 (Equip frame v2)
			t.expect(result.ToVersion).toBe(11)
			local data = result.Data
			t.expect(data.SchemaVersion).toBe(11)''')
n = 0
for m in list(re.finditer(r"t\.expect\(result\.ToVersion\)\.toBe\(10\)([^\n]*)\n(\s*)local expected = ProfileV(\d+)\(\)\n(\s*)expected\.SchemaVersion = 10", src)):
    n += 1
src, k = re.subn(r"t\.expect\(result\.ToVersion\)\.toBe\(10\)([^\n]*)\n(\s*)local expected = ProfileV(\d+)\(\)\n(\s*)expected\.SchemaVersion = 10",
                 lambda m: "t.expect(result.ToVersion).toBe(11)%s; (Equip frame v2) v10 -> v11\n%slocal expected = ProfileV%s()\n%sexpected.SchemaVersion = 11" % (m.group(1) if m.group(1).strip() else " --", m.group(2), m.group(3), m.group(4)), src)
assert k == 5, k
one('''			t.expect(record.Profile.SchemaVersion).toBe(10)''', '''			t.expect(record.Profile.SchemaVersion).toBe(11)''')
# 4. the v10 -> v11 block (before "other versions")
one('''	t.describe("other versions", function()''', '''	t.describe("v10 -> v11 (Equip frame v2: Random loadout slots)", function()
		t.it("only moves the version: every v10 field is kept", function()
			local data = step(10, ProfileV10())
			t.expect(data.SchemaVersion).toBe(11)
			for key, value in ProfileV10() do
				if key ~= "SchemaVersion" then
					t.expect(data[key]).toEqual(value)
				end
			end
		end)

		t.it("loads the golden v11 profile untouched: loadout 2 rolls its Primary", function()
			local golden = ProfileV11()
			local result = Migrations.run(golden, { Now = NOW })
			t.expect(result.FromVersion).toBe(11)
			t.expect(result.ToVersion).toBe(11)
			t.expect(result.Data).toEqual(ProfileV11())
			local loaded = ProfileSchema.load(golden, NOW)
			t.expect(loaded.Error).toBeNil()
			t.expect(loaded.Migrated).toBe(false)
			t.expect(loaded.Repairs).toEqual({})
			local data = loaded.Data :: any
			t.expect(data.Loadouts[2].Random).toEqual({ Primary = true })
			t.expect((ProfileSchema.validate(data))).toBe(true)
			local view = ProfileSchema.toView(data) :: any
			t.expect(view.Inventory.Loadouts[2].Random).toEqual({ Primary = true })
			t.expect(view.Inventory.Loadouts[1].Random).toBeNil()
			view.Inventory.Loadouts[2].Random.Utility = true
			t.expect(data.Loadouts[2].Random.Utility).toBeNil() -- a copy
		end)

		t.it("reconcile keeps valid Random slots and drops the rest", function()
			local broken = ProfileV11()
			broken.Loadouts[1].Random = { Primary = true, Utility = "yes", Mystery = true } :: any
			broken.Loadouts[3].Random = {} :: any
			broken.Loadouts[4].Random = 7 :: any
			local data, repairs = ProfileSchema.reconcile(broken, NOW)
			t.expect(data.Loadouts[1].Random).toEqual({ Primary = true })
			t.expect(data.Loadouts[2].Random).toEqual({ Primary = true })
			t.expect(data.Loadouts[3].Random).toBeNil()
			t.expect(data.Loadouts[4].Random).toBeNil()
			t.expect(repairs).toEqual({ "Loadouts" })
			t.expect((ProfileSchema.validate(data))).toBe(true)
		end)

		t.it("validates Random strictly", function()
			local function accepts(random: any): boolean
				local profile: any = ProfileSchema.new(NOW)
				profile.Loadouts[1].Random = random
				return (ProfileSchema.validate(profile))
			end
			t.expect(accepts(nil)).toBe(true)
			t.expect(accepts({ Primary = true, Special = true })).toBe(true)
			for index, bad in { {}, { Primary = false }, { Mystery = true }, { true }, "Primary" } :: { any } do
				if accepts(bad) then
					t.fail("bad Random case " .. index .. " was accepted")
				end
			end
		end)
	end)

	t.describe("other versions", function()''')
open("code/specs/Migrations.spec.lua", "w", encoding="utf-8").write(src)
print("Migrations.spec ok; ProfileV11 uses:", src.count("ProfileV11()"))

fixture = '''--!strict
--[[
	Golden schema v11 profile (2026-10-14, Equip frame v2; Data/Migrations v10 -> v11, reference/equip_frame_v2/PLAN.md
	D7 A): the golden v10 profile (Fixtures/ProfileV10, every v10 field in use) plus the v11 field in use: loadout 2
	rolls its Primary at every spawn (Random = { Primary = true }; its stored Primary is the fallback). Returns a fresh
	table.
	Owner: Equip frame v2 build, 2026-10-14.
]]

local ProfileV10 = require(script.Parent.ProfileV10)

return function(): { [string]: any }
	local data = ProfileV10()
	data.SchemaVersion = 11
	data.Loadouts[2].Random = { Primary = true }
	return data
end
'''
open("code/specs/ProfileV11.lua", "w", encoding="utf-8").write(fixture)
print("fixture ok")
