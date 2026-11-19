"""Data specs for profile v12 (InkShot Settings: key rebinding) + the golden v12 fixture. Run from build/rebind."""
import re
def load(p): return open(p, encoding="utf-8").read()

# ---------------- Migrations.spec ----------------
src = load("specs/before/Migrations.spec.lua")
def one(old, new):
    global src
    n = src.count(old); assert n == 1, (n, old[:90]); src = src.replace(old, new)

one('''-- repair and validation). v1 -> v2 (Chat 27B): Data/RecentMatches.spec.''',
'''-- repair and validation); v11 -> v12: InkShot Settings build (key rebinding), session settings-rebind, 2026-10-15: KeyBinds,
-- golden v12 profile, KeyBinds repair and validation. v1 -> v2 (Chat 27B): Data/RecentMatches.spec.''')
# protect the v10 -> v11 golden test (rewritten below) and the step(10) test
old_golden11 = '''		t.it("loads the golden v11 profile untouched: loadout 2 rolls its Primary", function()
			local golden = ProfileV11()
			local result = Migrations.run(golden, { Now = NOW })
			t.expect(result.FromVersion).toBe(11)
			t.expect(result.ToVersion).toBe(11)
			t.expect(result.Data).toEqual(ProfileV11())
			local loaded = ProfileSchema.load(golden, NOW)
			t.expect(loaded.Error).toBeNil()
			t.expect(loaded.Migrated).toBe(false)
			t.expect(loaded.Repairs).toEqual({})'''
new_golden11 = '''		t.it("loads the golden v11 profile with its v11 fields untouched: loadout 2 rolls its Primary", function()
			local golden = ProfileV11()
			local result = Migrations.run(golden, { Now = NOW })
			t.expect(result.FromVersion).toBe(11)
			t.expect(result.ToVersion).toBe(12) -- (key rebinding) v11 -> v12 adds KeyBinds
			local expected = ProfileV11()
			expected.SchemaVersion = 12
			expected.KeyBinds = {}
			t.expect(result.Data).toEqual(expected)
			local loaded = ProfileSchema.load(golden, NOW)
			t.expect(loaded.Error).toBeNil()
			t.expect(loaded.Migrated).toBe(true)
			t.expect(loaded.Repairs).toEqual({})'''
one(old_golden11, "@@GOLDEN11@@")
old_step10 = '''			local data = step(10, ProfileV10())
			t.expect(data.SchemaVersion).toBe(11)'''
one(old_step10, "@@STEP10@@")
# every other use of the current golden profile moves to ProfileV12
src = src.replace("ProfileV11()", "ProfileV12()")
src = src.replace("@@GOLDEN11@@", new_golden11).replace("@@STEP10@@", old_step10)
one('''local ProfileV11 = require(script.Parent.Fixtures.ProfileV11) -- (2026-10-14, Equip frame v2) the current golden profile''',
'''local ProfileV11 = require(script.Parent.Fixtures.ProfileV11) -- (2026-10-14, Equip frame v2) the golden v11 profile
local ProfileV12 = require(script.Parent.Fixtures.ProfileV12) -- (2026-10-15, key rebinding) the current golden profile''')
one('''v10: the Inventory; v11: Equip frame v2)", function()
			t.expect(Migrations.CurrentVersion).toBe(11)''', '''v10: the Inventory; v11: Equip frame v2; v12: key rebinding)", function()
			t.expect(Migrations.CurrentVersion).toBe(12)''')
one('''			t.expect(data.SchemaVersion).toBe(11)
			t.expect(data.WeaponKills).toEqual({}) -- (v5) counting starts at v5''', '''			t.expect(data.SchemaVersion).toBe(12)
			t.expect(data.WeaponKills).toEqual({}) -- (v5) counting starts at v5''')
one('''			t.expect(data.Boosts).toEqual({})
			t.expect(data.Settings.TouchSensitivity).toBe(1)''', '''			t.expect(data.Boosts).toEqual({})
			t.expect(data.KeyBinds).toEqual({}) -- (v12) nothing rebound
			t.expect(data.Settings.TouchSensitivity).toBe(1)''')
one('''			-- -> v10 (the Inventory) -> v11 (Equip frame v2)
			t.expect(result.ToVersion).toBe(11)
			local data = result.Data
			t.expect(data.SchemaVersion).toBe(11)''', '''			-- -> v10 (the Inventory) -> v11 (Equip frame v2) -> v12 (key rebinding)
			t.expect(result.ToVersion).toBe(12)
			local data = result.Data
			t.expect(data.SchemaVersion).toBe(12)''')
one('''			t.expect(data.SchemaVersion).toBe(11)
			t.expect(data.Currency).toBe(50)''', '''			t.expect(data.SchemaVersion).toBe(12)
			t.expect(data.Currency).toBe(50)''')
src, k = re.subn(r"t\.expect\(result\.ToVersion\)\.toBe\(11\)( -- [^\n]*)\n", lambda m: "t.expect(result.ToVersion).toBe(12)%s; (key rebinding) v11 -> v12\n" % m.group(1), src)
assert k == 6, k
src, k = re.subn(r"\n(\t+)expected\.SchemaVersion = 11\n", lambda m: "\n%sexpected.SchemaVersion = 12\n%sexpected.KeyBinds = {} -- (key rebinding) v11 -> v12\n" % (m.group(1), m.group(1)), src)
assert k == 6, k
one('''			t.expect(record.Profile.SchemaVersion).toBe(11)''', '''			t.expect(record.Profile.SchemaVersion).toBe(12)''')
# the v11 -> v12 block, before "other versions"
one('''	t.describe("other versions", function()''', '''	t.describe("v11 -> v12 (InkShot Settings: key rebinding)", function()
		t.it("adds an empty KeyBinds (nothing rebound) and keeps everything else", function()
			local data = step(11, ProfileV11())
			t.expect(data.SchemaVersion).toBe(12)
			t.expect(data.KeyBinds).toEqual({})
			for key, value in ProfileV11() do
				if key ~= "SchemaVersion" then
					t.expect(data[key]).toEqual(value)
				end
			end
		end)

		t.it("only adds what is missing (additive like v9 -> v10): a stored table is kept, anything else becomes empty", function()
			local v11 = ProfileV11()
			v11.KeyBinds = { Reload = { "T" } }
			t.expect(step(11, v11).KeyBinds).toEqual({ Reload = { "T" } })
			local odd = ProfileV11()
			odd.KeyBinds = "R" :: any
			t.expect(step(11, odd).KeyBinds).toEqual({})
		end)

		t.it("migrates a stored v11 profile on load into a valid v12 profile, without repairs", function()
			local loaded = ProfileSchema.load(ProfileV11(), NOW)
			t.expect(loaded.Error).toBeNil()
			t.expect(loaded.Migrated).toBe(true)
			t.expect(loaded.FromVersion).toBe(11)
			t.expect(loaded.Repairs).toEqual({})
			local data = loaded.Data :: any
			local ok, why = ProfileSchema.validate(data)
			t.expect(why).toBeNil()
			t.expect(ok).toBe(true)
			t.expect(data.KeyBinds).toEqual({})
			t.expect(data.Loadouts[2].Random).toEqual({ Primary = true })
		end)

		t.it("loads the golden v12 profile untouched: Reload on T, Squid without its spare, Score-Board on Caps Lock, no Lobby key", function()
			local golden = ProfileV12()
			local result = Migrations.run(golden, { Now = NOW })
			t.expect(result.FromVersion).toBe(12)
			t.expect(result.ToVersion).toBe(12)
			t.expect(result.Data).toEqual(ProfileV12())
			local loaded = ProfileSchema.load(golden, NOW)
			t.expect(loaded.Error).toBeNil()
			t.expect(loaded.Migrated).toBe(false)
			t.expect(loaded.Repairs).toEqual({})
			local data = loaded.Data :: any
			local binds = { Reload = { "T" }, Squid = { "LeftShift" }, Leaderboard = { "CapsLock" }, Lobby = {} }
			t.expect(data.KeyBinds).toEqual(binds)
			t.expect((ProfileSchema.validate(data))).toBe(true)
			local view = ProfileSchema.toView(data) :: any
			t.expect(view.KeyBinds).toEqual(binds)
			view.KeyBinds.Reload[1] = "Y"
			t.expect(data.KeyBinds.Reload[1]).toBe("T") -- a copy
			t.expect(golden).toEqual(ProfileV12()) -- never modified
		end)

		t.it("reconcile keeps the usable rows: repeats, reserved and unknown keys and rows dropped, rows equal to the defaults left out", function()
			local broken = ProfileV12()
			broken.KeyBinds = {
				Reload = { "T", "T", "Escape" },
				Mystery = { "Q" },
				Jump = "Space",
				Melee = { "F" },
				Map = { "T" },
				Lobby = {},
				[1] = { "X" },
			} :: any
			local data, repairs = ProfileSchema.reconcile(broken, NOW)
			-- Map's only key is Reload's: nothing usable, so Map keeps its default (M); Melee's F is its default
			t.expect(data.KeyBinds).toEqual({ Reload = { "T" }, Lobby = {} })
			t.expect(repairs).toEqual({ "KeyBinds" })
			t.expect((ProfileSchema.validate(data))).toBe(true)
			local garbage = ProfileV12()
			garbage.KeyBinds = 42 :: any
			local fixed = ProfileSchema.reconcile(garbage, NOW)
			t.expect(fixed.KeyBinds).toEqual({})
			t.expect(fixed.Currency).toBe(ProfileV12().Currency)
		end)

		t.it("validates KeyBinds strictly", function()
			local function accepts(binds: any): boolean
				local profile: any = ProfileSchema.new(NOW)
				profile.KeyBinds = binds
				return (ProfileSchema.validate(profile))
			end
			t.expect(accepts({})).toBe(true)
			t.expect(accepts({ Reload = { "T" }, Lobby = {}, Fire = { "MouseButton3", "F" }, Melee = { "MouseButton1" } })).toBe(true)
			for index, bad in {
				"R",
				{ Reload = "T" },
				{ Mystery = { "T" } },
				{ Reload = { "Escape" } },
				{ Reload = { "K" } },
				{ Reload = { "W" } },
				{ Reload = { "T" }, Melee = { "T" } },
				{ Reload = { "T", "Y", "U" } },
				{ Reload = { "NoSuchKey" } },
				{ Reload = { "ButtonA" } },
				{ Reload = { 5 } },
				{ [1] = { "T" } },
				{ Reload = { [2] = "T" } },
			} :: { any } do
				if accepts(bad) then
					t.fail("bad KeyBinds case " .. index .. " was accepted")
				end
			end
			t.expect(accepts(nil)).toBe(false)
		end)
	end)

	t.describe("other versions", function()''')
open("specs/after/Migrations.spec.lua", "w", encoding="utf-8").write(src)

# ---------------- ProfileSchema.spec ----------------
src = load("specs/before/ProfileSchema.spec.lua")
one('''			-- v10: the Inventory (no consumables, no boost used); v11: Equip frame v2 (no Random loadout slot)
			t.expect(profile.SchemaVersion).toBe(11)''', '''			-- v10: the Inventory (no consumables, no boost used); v11: Equip frame v2 (no Random loadout slot);
			-- v12: key rebinding (nothing rebound)
			t.expect(profile.SchemaVersion).toBe(12)
			t.expect(profile.KeyBinds).toEqual({})''')
open("specs/after/ProfileSchema.spec.lua", "w", encoding="utf-8").write(src)

# ---------------- RecentMatches.spec ----------------
src = load("specs/before/RecentMatches.spec.lua")
one('''			-- -> v11 (Equip frame v2, 2026-10-14)
			t.expect(result.ToVersion).toBe(11)
			local data = result.Data
			t.expect(data.SchemaVersion).toBe(11)''', '''			-- -> v11 (Equip frame v2, 2026-10-14) -> v12 (key rebinding, 2026-10-15)
			t.expect(result.ToVersion).toBe(12)
			local data = result.Data
			t.expect(data.SchemaVersion).toBe(12)''')
one('''			t.expect(record.Profile.SchemaVersion).toBe(11) -- (Equip frame v2) the chain ends at v11''', '''			t.expect(record.Profile.SchemaVersion).toBe(12) -- (key rebinding) the chain ends at v12''')
open("specs/after/RecentMatches.spec.lua", "w", encoding="utf-8").write(src)

# ---------------- RemoteFuzz.spec ----------------
src = load("specs/before/RemoteFuzz.spec.lua")
one('''	RequestJoinQueue = { Fields = { field("QueueId", "string", "QaNoSuchQueue") } },''', '''	-- (2026-10-15, InkShot Settings build: key rebinding) DataService. Persisted (the profile's KeyBinds): two independent
	-- invalid fields, Version "not-a-number" and an unknown key name (both refused by KeyBinds.validateRequest, reported),
	-- so no single mutation can store keys.
	RequestSaveKeyBinds = {
		Fields = {
			field("Version", "int", "not-a-number"),
			field("Binds", "table", { Reload = { "QaNoSuchKey" } }),
		},
	},
	RequestJoinQueue = { Fields = { field("QueueId", "string", "QaNoSuchQueue") } },''')
open("specs/after/RemoteFuzz.spec.lua", "w", encoding="utf-8").write(src)
print("ok")
