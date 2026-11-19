--!strict
--[[
	(2026-11-11, Update List build, ul-data; reference/update_list/build/CONTRACT.md section 3, PLAN.md section 4b)
	Shared.UpdateLogModel: newest Update first and the written order inside one Update (D3); pages of 4 (PC / TV) and 3
	(touch) cards (D9 / D10); an empty log is one page with latest 0, so the top bar keeps "Soon!" (D23); isNew against
	the LastSeenUpdate setting (D14 / D16); every validation rule skips a bad block with one problem line, never a
	broken screen; DateText ("10 Nov 2026"); and every block of the shipped Shared.Config.UpdateLog is valid (PLAN 4b:
	"Rules the module's spec checks").
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)
local UpdateLogModel = require(ReplicatedStorage.Shared.UpdateLogModel)

type Entry = UpdateLogModel.Entry

local function card(update: any, name: any): { [string]: any }
	return {
		Update = update,
		Name = name,
		Description = "A new thing to try.",
		Image = "rbxassetid://123456",
		Date = "2026-11-10",
	}
end

-- A valid card (Update 5, "CARD X") with one field changed; nil removes the field.
local function with(field: string, value: any): { [string]: any }
	local block = card(5, "CARD X")
	block[field] = value
	return block
end

-- n valid cards written oldest first: Update 1 .. n, named "CARD 1" .. "CARD n".
local function log(n: number): { any }
	local list = {}
	for index = 1, n do
		table.insert(list, card(index, "CARD " .. index))
	end
	return list
end

local function names(list: { Entry }): { string }
	local result: { string } = {}
	for _, entry in list do
		table.insert(result, entry.Name)
	end
	return result
end

local function sizes(pages: { { Entry } }): { number }
	local result: { number } = {}
	for _, page in pages do
		table.insert(result, #page)
	end
	return result
end

local function dateTexts(): { string }
	local result: { string } = {}
	for _, entry in UpdateLogModel.entries() do
		table.insert(result, entry.DateText)
	end
	return result
end

return function(t: TestKit.Context)
	t.afterEach(function()
		UpdateLogModel.reset()
	end)

	t.describe("order (D3)", function()
		t.it("shows the newest Update first and the blocks of one Update in the order written", function()
			UpdateLogModel.setSource({ card(3, "A"), card(5, "B"), card(4, "C"), card(5, "D"), card(3, "E"), card(5, "F") })
			local entries = UpdateLogModel.entries()
			t.expect(names(entries)).toEqual({ "B", "D", "F", "C", "A", "E" })
			local indexes: { number } = {}
			for _, entry in entries do
				table.insert(indexes, entry.Index)
			end
			t.expect(indexes).toEqual({ 2, 4, 6, 3, 1, 5 }) -- Index = the block's place in UpdateLog as written
			t.expect(UpdateLogModel.problems()).toEqual({})
		end)

		t.it("keeps every field of a block and adds DateText and Index", function()
			UpdateLogModel.setSource({ card(5, "WEAPON INSPECT") })
			t.expect(UpdateLogModel.entries()[1]).toEqual({
				Update = 5,
				Name = "WEAPON INSPECT",
				Description = "A new thing to try.",
				Image = "rbxassetid://123456",
				Date = "2026-11-10",
				DateText = "10 Nov 2026",
				Index = 1,
			})
		end)

		t.it("returns fresh tables on every call", function()
			UpdateLogModel.setSource({ card(4, "A"), card(5, "B") })
			local first = UpdateLogModel.entries()
			first[1].Name = "CHANGED"
			table.remove(first, 2)
			t.expect(names(UpdateLogModel.entries())).toEqual({ "B", "A" })
			local page = UpdateLogModel.pages(4)[1]
			page[1].Update = 99
			table.clear(page)
			t.expect(UpdateLogModel.latest()).toBe(5)
			t.expect(sizes(UpdateLogModel.pages(4))).toEqual({ 2 })
			local problems = UpdateLogModel.problems()
			table.insert(problems, "changed")
			t.expect(UpdateLogModel.problems()).toEqual({})
		end)
	end)

	t.describe("pages (D9, D10)", function()
		t.it("cuts 10 cards into 4 + 4 + 2 on PC / TV and 3 + 3 + 3 + 1 on touch, in entries() order", function()
			UpdateLogModel.setSource(log(10))
			t.expect(UpdateLogModel.pageCount(4)).toBe(3)
			t.expect(sizes(UpdateLogModel.pages(4))).toEqual({ 4, 4, 2 })
			t.expect(UpdateLogModel.pageCount(3)).toBe(4)
			t.expect(sizes(UpdateLogModel.pages(3))).toEqual({ 3, 3, 3, 1 })
			t.expect(names(UpdateLogModel.pages(4)[1])).toEqual({ "CARD 10", "CARD 9", "CARD 8", "CARD 7" })
			t.expect(names(UpdateLogModel.pages(4)[3])).toEqual({ "CARD 2", "CARD 1" })
			local flat: { Entry } = {}
			for _, page in UpdateLogModel.pages(3) do
				for _, entry in page do
					table.insert(flat, entry)
				end
			end
			t.expect(names(flat)).toEqual(names(UpdateLogModel.entries()))
		end)

		t.it("fills whole pages exactly and keeps a single card on one page", function()
			UpdateLogModel.setSource(log(8))
			t.expect(sizes(UpdateLogModel.pages(4))).toEqual({ 4, 4 })
			t.expect(UpdateLogModel.pageCount(4)).toBe(2)
			t.expect(sizes(UpdateLogModel.pages(3))).toEqual({ 3, 3, 2 })
			t.expect(UpdateLogModel.pageCount(3)).toBe(3)
			UpdateLogModel.setSource(log(1))
			t.expect(sizes(UpdateLogModel.pages(4))).toEqual({ 1 })
			t.expect(UpdateLogModel.pageCount(4)).toBe(1)
			t.expect(UpdateLogModel.pageCount(3)).toBe(1)
		end)

		t.it("an empty log is one empty page (pageCount 1) with latest 0 and no problems (D23)", function()
			UpdateLogModel.setSource({})
			t.expect(UpdateLogModel.entries()).toEqual({})
			t.expect(UpdateLogModel.pageCount(4)).toBe(1)
			t.expect(UpdateLogModel.pageCount(3)).toBe(1)
			t.expect(UpdateLogModel.pages(4)).toEqual({ {} })
			t.expect(UpdateLogModel.pages(3)).toEqual({ {} })
			t.expect(UpdateLogModel.latest()).toBe(0)
			t.expect(UpdateLogModel.problems()).toEqual({})
		end)

		t.it("reads perPage below 1 or not a number as 1 and rounds a fraction down", function()
			UpdateLogModel.setSource(log(5))
			t.expect(UpdateLogModel.pageCount(0)).toBe(5)
			t.expect(UpdateLogModel.pageCount(-2)).toBe(5)
			t.expect(UpdateLogModel.pageCount(0 / 0)).toBe(5)
			t.expect(UpdateLogModel.pageCount(nil :: any)).toBe(5)
			t.expect(UpdateLogModel.pageCount(2.9)).toBe(3)
			t.expect(sizes(UpdateLogModel.pages(2.9))).toEqual({ 2, 2, 1 })
			t.expect(UpdateLogModel.pageCount(math.huge)).toBe(1)
			t.expect(sizes(UpdateLogModel.pages(math.huge))).toEqual({ 5 })
		end)
	end)

	t.describe("latest and isNew (D14, D16)", function()
		t.it("latest is the highest valid Update wherever it is written, and 0 with no valid block", function()
			UpdateLogModel.setSource({ card(3, "A"), card(7, "B"), card(4, "C") })
			t.expect(UpdateLogModel.latest()).toBe(7)
			UpdateLogModel.setSource({ card(3, "A"), with("Image", "nope") }) -- the skipped Update 5 never counts
			t.expect(UpdateLogModel.latest()).toBe(3)
			UpdateLogModel.setSource({ with("Date", nil) })
			t.expect(UpdateLogModel.latest()).toBe(0)
		end)

		t.it("isNew: the entry's Update is above the player's LastSeenUpdate", function()
			UpdateLogModel.setSource({ card(5, "A"), card(4, "B") })
			local entries = UpdateLogModel.entries()
			local a, b = entries[1], entries[2]
			t.expect(UpdateLogModel.isNew(a, 0)).toBe(true) -- a new player (the setting's default)
			t.expect(UpdateLogModel.isNew(a, 4)).toBe(true)
			t.expect(UpdateLogModel.isNew(b, 4)).toBe(false)
			t.expect(UpdateLogModel.isNew(a, 5)).toBe(false) -- seen
			t.expect(UpdateLogModel.isNew(a, 9)).toBe(false)
			t.expect(UpdateLogModel.isNew(a, nil :: any)).toBe(true) -- no mark yet counts as 0
			t.expect(UpdateLogModel.isNew(a, 0 / 0)).toBe(true)
			t.expect(UpdateLogModel.isNew(nil :: any, 0)).toBe(false)
		end)
	end)

	t.describe("validation (PLAN 4b): a bad block is skipped with one problem line", function()
		-- { what, the bad block (written 2nd of 3), the text its problem line names }
		local UPDATE = "Update must be a whole number"
		local cases: { { any } } = {
			{ "a block that is not a table", "WEAPON INSPECT", "not a { ... } block" },
			{ "no Update", with("Update", nil), UPDATE },
			{ "Update 0", with("Update", 0), UPDATE },
			{ "a negative Update", with("Update", -1), UPDATE },
			{ "a fractional Update", with("Update", 2.5), UPDATE },
			{ "an Update in quotes", with("Update", "5"), UPDATE },
			{ "an Update of NaN", with("Update", 0 / 0), UPDATE },
			{ "an infinite Update", with("Update", math.huge), UPDATE },
			{ "an Update above the LastSeenUpdate setting's Max", with("Update", 1000001), UPDATE },
			{ "no Name", with("Name", nil), "Name must be text" },
			{ "an empty Name", with("Name", ""), "Name is empty" },
			{ "a Name of spaces", with("Name", "   "), "Name is empty" },
			{ "a Name of 41 characters", with("Name", string.rep("A", 41)), "Name has 41 characters" },
			{ "a Name of 41 accented characters", with("Name", string.rep("\u{C9}", 41)), "Name has 41 characters" },
			{ "a Name that is a number", with("Name", 5), "Name must be text" },
			{ "a Name that is not UTF-8", with("Name", "CARD \255"), "Name is not valid text" },
			{ "no Description", with("Description", nil), "Description must be text" },
			{ "an empty Description", with("Description", ""), "Description is empty" },
			{ "a Description of 301 characters", with("Description", string.rep("a", 301)), "Description has 301 characters" },
			{ "no Image", with("Image", nil), "Image must be" },
			{ "an Image without rbxassetid://", with("Image", "123456"), "Image must be" },
			{ "an Image without a number", with("Image", "rbxassetid://"), "Image must be" },
			{ "an Image with letters", with("Image", "rbxassetid://12ab"), "Image must be" },
			{ "an Image with a trailing space", with("Image", "rbxassetid://123 "), "Image must be" },
			{ "an Image web link", with("Image", "http://www.roblox.com/asset/?id=123"), "Image must be" },
			{ "the Image id 0", with("Image", "rbxassetid://0"), "Image must be" },
			{ "the plan's Image placeholder", with("Image", "rbxassetid://(your upload)"), "Image must be" },
			{ "no Date", with("Date", nil), "Date must be" },
			{ "a Date in words", with("Date", "10 Nov 2026"), "Date must be" },
			{ "a Date without leading zeros", with("Date", "2026-1-5"), "Date must be" },
			{ "a Date with a 2-digit year", with("Date", "26-11-10"), "Date must be" },
			{ "month 13", with("Date", "2026-13-01"), "Date must be" },
			{ "month 0", with("Date", "2026-00-10"), "Date must be" },
			{ "day 0", with("Date", "2026-11-00"), "Date must be" },
			{ "31 November", with("Date", "2026-11-31"), "Date must be" },
			{ "29 February in a common year", with("Date", "2026-02-29"), "Date must be" },
			{ "29 February 2100 (not a leap year)", with("Date", "2100-02-29"), "Date must be" },
			{ "a Date before 2000", with("Date", "1999-12-31"), "Date must be" },
			{ "a Date that is a number", with("Date", 20261110), "Date must be" },
		}
		for _, case in cases do
			t.it("skips " .. case[1], function()
				UpdateLogModel.setSource({ card(4, "GOOD 1"), case[2], card(3, "GOOD 2") })
				t.expect(names(UpdateLogModel.entries())).toEqual({ "GOOD 1", "GOOD 2" })
				t.expect(UpdateLogModel.latest()).toBe(4)
				local problems = UpdateLogModel.problems()
				t.expect(#problems).toBe(1)
				t.expect(problems[1]).toContain("UpdateLog block 2")
				t.expect(problems[1]).toContain("skipped")
				t.expect(problems[1]).toContain(case[3])
			end)
		end

		t.it("keeps blocks right at the limits", function()
			UpdateLogModel.setSource({
				with("Name", string.rep("A", 40)),
				with("Name", string.rep("\u{C9}", 40)), -- 40 characters (80 bytes)
				with("Description", string.rep("a", 300)),
				with("Update", 1),
				with("Update", 1000000),
				with("Image", "rbxassetid://80668492854686"),
				with("Date", "2028-02-29"), -- a leap year
				with("Date", "2000-02-29"), -- 2000 is a leap year too
				with("Date", "2026-12-31"),
			})
			t.expect(UpdateLogModel.problems()).toEqual({})
			t.expect(#UpdateLogModel.entries()).toBe(9)
			t.expect(UpdateLogModel.latest()).toBe(1000000)
		end)

		t.it("lists every problem of one block on its one line, named by its Name", function()
			local block = with("Image", "nope")
			block.Date = "soon"
			UpdateLogModel.setSource({ block })
			local problems = UpdateLogModel.problems()
			t.expect(#problems).toBe(1)
			t.expect(problems[1]).toContain('UpdateLog block 1 "CARD X" skipped')
			t.expect(problems[1]).toContain("Image must be")
			t.expect(problems[1]).toContain("Date must be")
			t.expect(UpdateLogModel.entries()).toEqual({})
		end)

		t.it("reports every bad block in written order and keeps the good ones", function()
			UpdateLogModel.setSource({ with("Update", 0), card(2, "OK"), "junk", with("Date", "") })
			t.expect(names(UpdateLogModel.entries())).toEqual({ "OK" })
			local problems = UpdateLogModel.problems()
			t.expect(#problems).toBe(3)
			t.expect(problems[1]).toContain("block 1")
			t.expect(problems[2]).toContain("block 3")
			t.expect(problems[3]).toContain("block 4")
		end)

		t.it("an UpdateLog that is not a list is an empty log with one problem", function()
			UpdateLogModel.setSource("oops")
			t.expect(UpdateLogModel.entries()).toEqual({})
			t.expect(UpdateLogModel.latest()).toBe(0)
			t.expect(UpdateLogModel.pageCount(4)).toBe(1)
			local problems = UpdateLogModel.problems()
			t.expect(#problems).toBe(1)
			t.expect(problems[1]).toContain("must return a list")
			UpdateLogModel.setSource(nil)
			t.expect(UpdateLogModel.latest()).toBe(0)
			t.expect(#UpdateLogModel.problems()).toBe(1)
		end)

		t.it("names a field written outside any block", function()
			local list: any = { card(4, "OK") }
			list.Update = 6 -- a block's field without its { ... }
			UpdateLogModel.setSource(list)
			t.expect(names(UpdateLogModel.entries())).toEqual({ "OK" })
			local problems = UpdateLogModel.problems()
			t.expect(#problems).toBe(1)
			t.expect(problems[1]).toContain('"Update" is outside a block')
		end)
	end)

	t.describe("DateText", function()
		t.it("writes day, short month and year, with no leading zero", function()
			UpdateLogModel.setSource({ with("Date", "2026-11-10"), with("Date", "2026-11-04"), with("Date", "2028-02-29") })
			t.expect(dateTexts()).toEqual({ "10 Nov 2026", "4 Nov 2026", "29 Feb 2028" })
		end)

		t.it("names every month", function()
			local list = {}
			for month = 1, 12 do
				table.insert(list, with("Date", string.format("2026-%02d-01", month)))
			end
			UpdateLogModel.setSource(list)
			t.expect(dateTexts()).toEqual({
				"1 Jan 2026",
				"1 Feb 2026",
				"1 Mar 2026",
				"1 Apr 2026",
				"1 May 2026",
				"1 Jun 2026",
				"1 Jul 2026",
				"1 Aug 2026",
				"1 Sep 2026",
				"1 Oct 2026",
				"1 Nov 2026",
				"1 Dec 2026",
			})
		end)
	end)

	t.describe("the shipped Shared.Config.UpdateLog", function()
		t.it("has no bad block (a mistake there would skip a card)", function()
			UpdateLogModel.reset()
			t.expect(UpdateLogModel.problems()).toEqual({})
			local raw = require(ReplicatedStorage.Shared.Config.UpdateLog) :: any
			t.expect(#UpdateLogModel.entries()).toBe(#raw)
			local highest = 0
			for _, block in raw do
				highest = math.max(highest, block.Update)
			end
			t.expect(UpdateLogModel.latest()).toBe(highest)
		end)

		t.it("reset() goes back to it after setSource", function()
			UpdateLogModel.reset()
			local shipped = #UpdateLogModel.entries()
			UpdateLogModel.setSource({})
			t.expect(#UpdateLogModel.entries()).toBe(0)
			UpdateLogModel.reset()
			t.expect(#UpdateLogModel.entries()).toBe(shipped)
		end)
	end)
end
