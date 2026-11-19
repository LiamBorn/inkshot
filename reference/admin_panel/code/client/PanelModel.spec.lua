--!strict
-- Admin/PanelModel: the admin bar's pure state (client helper, admin panel 2026-10-08; CONTRACT.md §5, §7,
-- PLAN.md §3): ranking (prefix, then word start, then substring; aliases count), highlight wrap over dimmed
-- rows, take / back, give's conditional amount, defaults (fly + Enter), confirm yes / no, one-line typing,
-- Span text, history, the reopened prompt after a refusal. Fake ArgTypes keep it independent of the shared
-- suggestions; ArgWalk is the real shared module.

local StarterPlayer = game:GetService("StarterPlayer")

local PanelModel = require(StarterPlayer.StarterPlayerScripts.Client.Controllers.AdminController.PanelModel)

local function rowsOf(list: { any }): { any }
	local rows = {}
	for _, item in list do
		table.insert(rows, if type(item) == "table" then item else { Label = tostring(item), Value = item })
	end
	return rows
end

local FAKE_TYPES = {
	Players = {
		Prompt = "players",
		Suggest = function(text: string, def: any, env: any): { any }
			local rows = rowsOf({ "me", "all", "others" })
			for _, player in env.Players do
				table.insert(rows, {
					Label = player.DisplayName,
					Value = "u:" .. player.UserId,
					Dim = def.Needs == "Body" and not env.IsDeployed(player),
				})
			end
			return rows
		end,
		Encode = function(value: any): any
			return value
		end,
	},
	Item = {
		Suggest = function(): { any }
			return rowsOf({ "coins", "xp", "InkSniper", "InkRPG" })
		end,
		Encode = function(value: any): any
			return value
		end,
	},
	Number = {
		Suggest = function(text: string): { any }
			local rows = {}
			local n = tonumber(text)
			if n ~= nil then
				table.insert(rows, { Label = text, Value = n })
			end
			for _, preset in { 100, 1000, 10000 } do
				table.insert(rows, { Label = tostring(preset), Value = preset })
			end
			return rows
		end,
		Encode = function(value: any): any
			return value
		end,
	},
	Text = {
		Rest = true,
		Suggest = function(text: string): { any }
			return if text ~= "" then { { Label = text, Value = text } } else {}
		end,
		Encode = function(value: any, def: any): any
			-- the contract: a Span text comes back as chunks of at most 64 bytes
			if type(def.Options) == "table" and def.Options.Span == true then
				return PanelModel.splitUtf8(value, 64)
			end
			return value
		end,
	},
	Confirm = {
		Suggest = function(): { any }
			return { { Label = "yes", Value = true }, { Label = "no", Value = false } }
		end,
		Encode = function(value: any): any
			return value == true
		end,
	},
}

local CATALOG = {
	{ Name = "fly", Args = { { Name = "players", Type = "Players", Optional = true, Default = "me", Needs = "Body" } } },
	{ Name = "bring", Aliases = { "tphere" }, Args = { { Name = "players", Type = "Players", Needs = "Body" } } },
	{ Name = "to", Aliases = { "goto" }, Args = { { Name = "player", Type = "Players" } } },
	{ Name = "freeze", Args = { { Name = "players", Type = "Players" } } },
	{ Name = "unfreeze", Args = { { Name = "players", Type = "Players" } } },
	{ Name = "refill", Args = {} },
	{ Name = "respawn", Args = {} },
	{ Name = "startround", Args = {} },
	{
		Name = "give",
		Args = {
			{ Name = "players", Type = "Players" },
			{ Name = "what", Type = "Item" },
			{ Name = "amount", Type = "Number", When = { Arg = "what", Is = { "coins", "xp" } } },
		},
	},
	{
		Name = "kick",
		Confirm = true,
		Args = {
			{ Name = "player", Type = "Players" },
			{ Name = "reason", Type = "Text", Optional = true, Options = { Span = true } },
		},
	},
	{ Name = "announce", Args = { { Name = "text", Type = "Text", Options = { Span = true } } } },
}

local ENV = {
	Players = {
		{ Name = "LiamBorn", DisplayName = "LiamBorn", UserId = 1 },
		{ Name = "NightKiller", DisplayName = "Night", UserId = 2 },
	},
	IsDeployed = function(player: any): boolean
		return player.UserId == 1
	end,
}

local function newModel(): any
	local model = PanelModel.new({
		ArgTypes = FAKE_TYPES,
		GetEnv = function(): any
			return ENV
		end,
		HistorySize = 20,
	})
	model:SetCatalog(CATALOG)
	return model
end

local function labels(model: any): { string }
	local out = {}
	for _, row in model:GetState().Rows do
		table.insert(out, row.Label)
	end
	return out
end

return function(t: any)
	t.describe("Admin PanelModel", function()
		t.it("ranks exact, prefix, word start, then substring", function()
			t.expect(PanelModel.matchTier("give", "give")).toBe(0)
			t.expect(PanelModel.matchTier("give", "GI")).toBe(1)
			t.expect(PanelModel.matchTier("InkSniper", "sni")).toBe(2)
			t.expect(PanelModel.matchTier("set level", "lev")).toBe(2)
			t.expect(PanelModel.matchTier("clearink", "ink")).toBe(3)
			t.expect(PanelModel.matchTier("fly", "zz")).toBeNil()
			local ranked = PanelModel.rank(rowsOf({ "startround", "refill", "freeze", "respawn", "fly" }), "r")
			local names = {}
			for _, row in ranked do
				table.insert(names, row.Label)
			end
			-- prefix matches first (in the given order), then the substring ones; "fly" has no r
			t.expect(names).toEqual({ "refill", "respawn", "startround", "freeze" })
		end)

		t.it("opens on the full catalog and filters it as you type (aliases count)", function()
			local model = newModel()
			t.expect(#labels(model)).toBe(#CATALOG)
			t.expect(labels(model)[1]).toBe("fly")
			-- the empty bubble previews the highlighted command in grey (the reference's "fly")
			t.expect(model:GetState().Preview).toBe("fly")
			model:Move(1)
			t.expect(model:GetState().Preview).toBe("bring")
			model:SetText("goto")
			t.expect(labels(model)[1]).toBe("to")
			model:SetText("tph")
			t.expect(labels(model)).toEqual({ "bring" })
			model:SetText("free")
			-- "freeze" by prefix before "unfreeze" by substring
			t.expect(labels(model)).toEqual({ "freeze", "unfreeze" })
			t.expect(model:GetState().Highlight).toBe(1)
		end)

		t.it("wraps the highlight and skips dimmed rows", function()
			local model = newModel()
			t.expect(model:GetState().Highlight).toBe(1)
			model:Move(-1)
			t.expect(model:GetState().Highlight).toBe(#CATALOG)
			model:Move(1)
			t.expect(model:GetState().Highlight).toBe(1)
			-- fly's players need a body: Night is in the lobby (dimmed)
			model:SetText("fly ")
			t.expect(labels(model)).toEqual({ "me", "all", "others", "LiamBorn", "Night" })
			t.expect(model:GetState().Rows[5].Dim).toBe(true)
			model:Move(-1) -- from "me" up: wraps past Night to LiamBorn
			t.expect(model:GetState().Highlight).toBe(4)
		end)

		t.it("takes a row into the next prompt and steps back with its value", function()
			local model = newModel()
			model:SetText("giv")
			t.expect(model:Accept()).toBe("Accepted")
			local state = model:GetState()
			t.expect(state.Prefix).toBe("give")
			t.expect(state.Hint).toBe("‹players›")
			t.expect(state.Prompt).toBe("players")
			t.expect(model:Back()).toBe(true)
			state = model:GetState()
			t.expect(state.Prefix).toBe("")
			t.expect(state.Input).toBe("give")
			t.expect(labels(model)[1]).toBe("give")
			-- Space in the empty box takes the previewed command
			model:Reset()
			model:SetText(" ")
			t.expect(model:GetState().Prefix).toBe("fly")
			t.expect(model:GetState().Input).toBe("")
		end)

		t.it("asks give's amount only for coins and xp", function()
			local model = newModel()
			model:SetText("give liam InkSniper")
			local action = model:Enter()
			t.expect(action.Kind).toBe("Run")
			t.expect(action.Request).toEqual({ Command = "Admin.give", Args = { "u:1", "InkSniper" } })
			model:Reset()
			model:SetText("give liam coins ")
			t.expect(model:GetState().Prompt).toBe("amount")
			t.expect(model:GetState().Ready).toBe(false)
			-- Enter takes the highlighted preset; nothing is left, so it runs
			local coins = model:Enter()
			t.expect(coins.Kind).toBe("Run")
			t.expect(coins.Request).toEqual({ Command = "Admin.give", Args = { "u:1", "coins", 100 } })
		end)

		t.it("runs one-line typing: give liam coins 500 + Enter", function()
			local model = newModel()
			local result = model:SetText("give liam coins 500")
			t.expect(result.Accepted).toBe(3)
			t.expect(model:GetState().Input).toBe("500")
			local action = model:Enter()
			t.expect(action.Kind).toBe("Run")
			t.expect(action.Request).toEqual({ Command = "Admin.give", Args = { "u:1", "coins", 500 } })
			t.expect(action.Line).toBe("give LiamBorn coins 500")
		end)

		t.it("keeps optional defaults: fly + Enter sends no args, a moved highlight is taken", function()
			local model = newModel()
			model:SetText("fly")
			local action = model:Enter()
			t.expect(action.Kind).toBe("Run")
			t.expect(action.Request).toEqual({ Command = "Admin.fly", Args = {} })
			model:Reset()
			model:SetText("fly")
			t.expect(model:Tab()).toBe("Accepted")
			t.expect(model:GetState().Ready).toBe(true)
			t.expect(model:Enter().Request).toEqual({ Command = "Admin.fly", Args = {} })
			model:Reset()
			model:SetText("fly ")
			model:Move(1) -- "all"
			t.expect(model:Enter().Request).toEqual({ Command = "Admin.fly", Args = { "all" } })
		end)

		t.it("adds a yes / no last prompt to confirm commands; no cancels", function()
			local model = newModel()
			model:SetText("kick night ")
			t.expect(model:GetState().Prompt).toBe("reason")
			t.expect(model:Enter().Kind).toBe("Next") -- the empty optional reason keeps its default
			t.expect(model:GetState().Prompt).toBe("confirm")
			t.expect(labels(model)).toEqual({ "yes", "no" })
			local action = model:Enter()
			t.expect(action.Kind).toBe("Run")
			-- a skipped Span text sends no strings: the confirm `true` ends it
			t.expect((action.Request :: any).Args).toEqual({ "u:2", true })
			model:Reset()
			model:SetText("kick night ")
			model:Enter()
			model:Move(1)
			t.expect(model:Enter().Kind).toBe("Cancelled")
			t.expect(model:GetState().Prefix).toBe("")
		end)

		t.it("keeps spaces in Span text and splits long text over the slots", function()
			local model = newModel()
			model:SetText("announce hello  there world")
			t.expect(model:GetState().Input).toBe("hello  there world")
			t.expect(model:Enter().Request).toEqual({ Command = "Admin.announce", Args = { "hello  there world" } })
			model:Reset()
			local long = string.rep("é", 50) -- 100 bytes
			model:SetText("announce " .. long)
			local args = (model:Enter().Request :: any).Args
			t.expect(#args).toBe(2)
			t.expect(#args[1] <= 64).toBe(true)
			t.expect(args[1] .. args[2]).toBe(long)
			t.expect(utf8.len(args[1])).never.toBeNil()
		end)

		t.it("walks the history with Ctrl+Up / Ctrl+Down", function()
			local model = newModel()
			model:SetText("give liam coins 500")
			model:Enter()
			model:Remember()
			model:Reset()
			model:SetText("fly")
			model:Enter()
			model:Remember()
			model:Reset()
			model:SetText("re")
			t.expect(model:HistoryPrev()).toBe(true)
			t.expect(model:GetState().Prefix).toBe("fly")
			t.expect(model:HistoryPrev()).toBe(true)
			t.expect(model:GetState().Prefix).toBe("give LiamBorn coins 500")
			t.expect(model:GetState().Ready).toBe(true)
			t.expect(model:HistoryPrev()).toBe(false)
			t.expect(model:HistoryNext()).toBe(true)
			t.expect(model:GetState().Prefix).toBe("fly")
			t.expect(model:HistoryNext()).toBe(true)
			t.expect(model:GetState().Input).toBe("re") -- the draft comes back
			t.expect(model:GetHistory()).toEqual({ "give LiamBorn coins 500", "fly" })
		end)

		t.it("reopens the failed prompt with its value", function()
			local model = newModel()
			model:SetText("give liam coins 500")
			model:Enter()
			model:ReopenFailed(nil)
			t.expect(model:GetState().Prompt).toBe("amount")
			t.expect(model:GetState().Input).toBe("500")
			model:SetText("500 ")
			model:ReopenFailed(1)
			t.expect(model:GetState().Prompt).toBe("players")
			t.expect(model:GetState().Input).toBe("LiamBorn")
			t.expect(model:GetState().Prefix).toBe("give")
		end)

		t.it("works with the shared ArgTypes (plain-table players)", function()
			local shared = game:GetService("ReplicatedStorage").Shared:FindFirstChild("Admin")
			local module = if shared ~= nil then shared:FindFirstChild("ArgTypes") else nil
			if module == nil then
				t.fail("ReplicatedStorage.Shared.Admin.ArgTypes is missing")
				return
			end
			local model = PanelModel.new({
				ArgTypes = require(module) :: any,
				GetEnv = function(): any
					return {
						LocalPlayer = ENV.Players[1],
						Players = ENV.Players,
						Teams = {},
						Bots = {},
						IsDeployed = ENV.IsDeployed,
					}
				end,
			})
			local catalog = table.clone(CATALOG)
			-- the real types: Item, Number with a range, Confirm
			catalog[9] = {
				Name = "give",
				Args = {
					{ Name = "players", Type = "Players" },
					{ Name = "what", Type = "Item" },
					{ Name = "amount", Type = "Number", When = { Arg = "what", Is = { "coins", "xp" } }, Options = { Min = 1, Max = 1000000, Integer = true } },
				},
			}
			model:SetCatalog(catalog)
			model:SetText("give night coins 1500")
			local action = model:Enter()
			t.expect(action.Kind).toBe("Run")
			t.expect(action.Request).toEqual({ Command = "Admin.give", Args = { "u:2", "coins", 1500 } })
			model:Reset()
			model:SetText("give liam xp 5000000")
			local refused = model:Enter()
			t.expect(refused.Kind).toBe("None")
			t.expect(refused.Reason).toBe("Pick a number from 1 to 1,000,000")
			model:Reset()
			model:SetText("kick night ")
			model:Enter()
			local kick = model:Enter()
			t.expect(kick.Request).toEqual({ Command = "Admin.kick", Args = { "u:2", true } })
			model:Reset()
			local long = string.rep("ab ", 40) -- 120 bytes: two slots
			model:SetText("announce " .. long)
			local announce = model:Enter()
			t.expect(announce.Kind).toBe("Run")
			local args = (announce.Request :: any).Args
			t.expect(#args).toBe(2)
			t.expect(args[1] .. args[2]).toBe(string.sub(long, 1, -2))
		end)

		t.it("drops a stray backslash and reports a word that matches nothing", function()
			local model = newModel()
			model:SetText("\\fly")
			t.expect(model:GetState().Input).toBe("fly")
			local result = model:SetText("zzz ")
			t.expect(result.NoMatch).toBe(true)
			t.expect(model:GetState().Input).toBe("zzz")
			t.expect(model:Enter().Kind).toBe("None")
			model:Reset()
			t.expect(model:Enter().Kind).toBe("Close")
		end)

		t.it("never turns an unmatched player into the first row: a typo or a gone player refuses on Enter", function()
			local model = newModel()
			model:SetText("freeze zzz")
			local state = model:GetState()
			t.expect(state.Prompt).toBe("players")
			t.expect(#state.Rows > 0).toBe(true) -- the list stays on show to browse
			t.expect(state.Highlight).toBe(0) -- but nothing is picked
			t.expect(model:Enter().Kind).toBe("None")
			-- one-line typing with a name that matches nobody is a no-match, never "me"
			model:Reset()
			local result = model:SetText("freeze b:1 ")
			t.expect(result.NoMatch).toBe(true)
			t.expect(model:Enter().Kind).toBe("None")
			-- the arrows still pick a row on purpose
			model:Reset()
			model:SetText("freeze zzz")
			t.expect(model:Move(1)).toBe(true)
			t.expect(model:GetState().Highlight).toBe(1)
		end)
	end)
end
