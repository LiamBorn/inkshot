--!strict
-- Admin/ArgWalk (shared helper, admin panel 2026-10-08; CONTRACT.md §4.3 step 3, §5): active args with
-- conditional `When` prompts, Default fallback, the Text Span join rule, and Args validation. Pure, Edit mode.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ArgWalk = require(ReplicatedStorage.Shared.Admin.ArgWalk)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local function names(list: { any }): { string }
	local out: { string } = {}
	for _, def in list do
		table.insert(out, def.Name)
	end
	return out
end

local GIVE = table.freeze({
	table.freeze({ Name = "players", Type = "Players" }),
	table.freeze({ Name = "item", Type = "Item" }),
	table.freeze({ Name = "amount", Type = "Number", When = table.freeze({ Arg = "item", Is = table.freeze({ "coins", "xp" }) }) }),
})

return function(t: TestKit.Context)
	t.describe("active", function()
		t.it("keeps every arg without a When, whatever the values", function()
			local args = { { Name = "a", Type = "Text" }, { Name = "b", Type = "Number", Optional = true } }
			t.expect(names(ArgWalk.active(args :: any, {}))).toEqual({ "a", "b" })
			t.expect(names(ArgWalk.active(args :: any, nil))).toEqual({ "a", "b" })
			t.expect(names(ArgWalk.active(args :: any, { "x", 1, 2, 3 }))).toEqual({ "a", "b" })
		end)

		t.it("adds give's amount only for coins and xp (wire values)", function()
			t.expect(names(ArgWalk.active(GIVE :: any, { "me", "coins" }))).toEqual({ "players", "item", "amount" })
			t.expect(names(ArgWalk.active(GIVE :: any, { "me", "xp", 10 }))).toEqual({ "players", "item", "amount" })
			t.expect(names(ArgWalk.active(GIVE :: any, { "me", "InkSniper" }))).toEqual({ "players", "item" })
			t.expect(names(ArgWalk.active(GIVE :: any, { "me", "COINS" }))).toEqual({ "players", "item" })
		end)

		t.it("leaves a conditional arg out while the value it depends on is missing", function()
			t.expect(names(ArgWalk.active(GIVE :: any, { "me" }))).toEqual({ "players", "item" })
			t.expect(names(ArgWalk.active(GIVE :: any, {}))).toEqual({ "players", "item" })
		end)

		t.it("matches parsed Item values by their wire form", function()
			t.expect(names(ArgWalk.active(GIVE :: any, { {}, { Kind = "Coins" } }))).toEqual({ "players", "item", "amount" })
			t.expect(names(ArgWalk.active(GIVE :: any, { {}, { Kind = "Xp" } }))).toEqual({ "players", "item", "amount" })
			t.expect(names(ArgWalk.active(GIVE :: any, { {}, { Kind = "Item", Id = "InkAK" } }))).toEqual({ "players", "item" })
			local skinArgs = {
				{ Name = "item", Type = "Item" },
				{ Name = "note", Type = "Text", When = { Arg = "item", Is = { "InkAK_Koi" } } },
			}
			local skin = { Kind = "Item", Id = "InkAK", SkinId = "InkAK_Koi" }
			t.expect(names(ArgWalk.active(skinArgs :: any, { skin }))).toEqual({ "item", "note" })
		end)

		t.it("falls back to the referenced arg's Default", function()
			local args = {
				{ Name = "mode", Type = "Choice", Optional = true, Default = "fast" },
				{ Name = "speed", Type = "Number", When = { Arg = "mode", Is = { "fast" } } },
			}
			t.expect(names(ArgWalk.active(args :: any, {}))).toEqual({ "mode", "speed" })
			t.expect(names(ArgWalk.active(args :: any, { "slow" }))).toEqual({ "mode" })
		end)

		t.it("aligns values with the ACTIVE args, not with every arg", function()
			local args = {
				{ Name = "what", Type = "Choice" },
				{ Name = "x", Type = "Number", When = { Arg = "what", Is = { "x" } } },
				{ Name = "y", Type = "Number", When = { Arg = "what", Is = { "y" } } },
				{ Name = "more", Type = "Choice", When = { Arg = "y", Is = { 5 } } },
			}
			-- "y" is active[2], so values[2] = 5 belongs to it and switches on "more".
			t.expect(names(ArgWalk.active(args :: any, { "y", 5 }))).toEqual({ "what", "y", "more" })
			t.expect(names(ArgWalk.active(args :: any, { "y", 4 }))).toEqual({ "what", "y" })
			t.expect(names(ArgWalk.active(args :: any, { "x", 5 }))).toEqual({ "what", "x" })
		end)

		t.it("treats a When on an inactive, later, unknown or malformed reference as inactive", function()
			local args = {
				{ Name = "a", Type = "Choice" },
				{ Name = "b", Type = "Choice", When = { Arg = "a", Is = { "on" } } },
				{ Name = "c", Type = "Choice", When = { Arg = "b", Is = { "on" } } }, -- b inactive -> c inactive
				{ Name = "d", Type = "Choice", When = { Arg = "e", Is = { "on" } } }, -- later arg
				{ Name = "e", Type = "Choice" },
				{ Name = "f", Type = "Choice", When = { Arg = "nope", Is = { "on" } } },
				{ Name = "g", Type = "Choice", When = { Arg = "a" } }, -- malformed
				{ Name = "h", Type = "Choice", When = { Arg = "a", Is = {} } }, -- malformed
			}
			t.expect(names(ArgWalk.active(args :: any, { "off", "on", "on" }))).toEqual({ "a", "e" })
			t.expect(names(ArgWalk.active(args :: any, { "on", "on" }))).toEqual({ "a", "b", "c", "e" })
		end)

		t.it("returns a new list and never changes the (frozen) definitions", function()
			local first = ArgWalk.active(GIVE :: any, { "me", "coins" })
			local second = ArgWalk.active(GIVE :: any, { "me", "coins" })
			t.expect(first == second).toBe(false)
			t.expect(first[1]).toBe(GIVE[1])
			t.expect(table.isfrozen(ArgWalk)).toBe(true)
		end)
	end)

	t.describe("span", function()
		t.it("joins the remaining raw strings with no separator and stops at a non-string", function()
			local raw = { "u:1", "hello ", "wor", "ld", true }
			local text, last = ArgWalk.span(raw, 2)
			t.expect(text).toBe("hello world")
			t.expect(last).toBe(4)
			local one, lastOne = ArgWalk.span({ "only" }, 1)
			t.expect(one).toBe("only")
			t.expect(lastOne).toBe(1)
		end)

		t.it("returns nil and from - 1 when the slot is not a string", function()
			local text, last = ArgWalk.span({ "u:1", true }, 2)
			t.expect(text).toBeNil()
			t.expect(last).toBe(1)
			local none, lastNone = ArgWalk.span({ "u:1" }, 2)
			t.expect(none).toBeNil()
			t.expect(lastNone).toBe(1)
			local numeric, lastNumeric = ArgWalk.span({ 5, "x" }, 1)
			t.expect(numeric).toBeNil()
			t.expect(lastNumeric).toBe(0)
		end)
	end)

	t.describe("validate", function()
		local TYPES = { Players = true, Item = true, Number = true, Text = true, Player = true }

		t.it("accepts good Args lists", function()
			t.expect(ArgWalk.validate(GIVE, TYPES)).toBeNil()
			t.expect(ArgWalk.validate({}, TYPES)).toBeNil()
			t.expect(ArgWalk.validate({
				{ Name = "player", Type = "Player", Needs = "Body" },
				{ Name = "reason", Type = "Text", Optional = true, Options = { Span = true } },
			}, TYPES)).toBeNil()
		end)

		t.it("reports each kind of problem", function()
			local cases: { { any } } = {
				{ "x" },
				{ { Name = "a", Type = "Text" }, { Name = "a", Type = "Text" } },
				{ { Type = "Text" } },
				{ { Name = "a" } },
				{ { Name = "a", Type = "Nope" } },
				{ { Name = "a", Type = "Text", Needs = "Soul" } },
				{ { Name = "a", Type = "Text", Options = 5 } },
				{ { Name = "a", Type = "Number", When = { Arg = "b", Is = { 1 } } }, { Name = "b", Type = "Number" } },
				{ { Name = "a", Type = "Number", When = { Arg = "a" } } },
				{ { Name = "a", Type = "Text", Options = { Span = true } }, { Name = "b", Type = "Text" } },
				{ { Name = "a", Type = "Number", Options = { Span = true } } },
			}
			for index, args in cases do
				local problem = ArgWalk.validate(args, TYPES)
				if type(problem) ~= "string" then
					t.fail(string.format("case %d was accepted", index))
				end
			end
			local nine = {}
			for index = 1, 9 do
				table.insert(nine, { Name = "a" .. index, Type = "Number" })
			end
			t.expect(type(ArgWalk.validate(nine, TYPES))).toBe("string")
			t.expect(type(ArgWalk.validate(5 :: any))).toBe("string")
		end)
	end)
end
