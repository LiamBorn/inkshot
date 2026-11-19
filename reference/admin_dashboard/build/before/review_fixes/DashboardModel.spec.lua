--!strict
--[[
	DashboardModel (admin dashboard, 2026-10-14): AdminDashboardController.DashModel turns a row press into the exact
	admin requests: target tokens, one-player refusals, on / off, stored values, the trailing confirm flag, options
	from a command's own argument suggestions, slider snapping and the lobby toast. Pure: fake catalog and env.
]]

local StarterPlayer = game:GetService("StarterPlayer")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DashModel = require(StarterPlayer.StarterPlayerScripts.Client.Controllers.AdminDashboardController.DashModel) :: any
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local CATALOG = {
	{ Name = "infink", Args = { { Name = "players", Type = "Players" }, { Name = "state", Type = "Choice" } } },
	{ Name = "kick", Args = { { Name = "player", Type = "Player" } }, Confirm = true },
	{ Name = "ban", Args = { { Name = "player", Type = "Player" }, { Name = "duration", Type = "Duration" }, { Name = "reason", Type = "Text" } }, Confirm = true },
	{ Name = "give", Args = { { Name = "players", Type = "Players" }, { Name = "item", Type = "Item" }, { Name = "amount", Type = "Number" } } },
	{ Name = "map", Args = { { Name = "map", Type = "Map" } } },
	{ Name = "nametags", Args = {} },
}
local FAKE_TYPES = {
	Map = {
		Suggest = function()
			return { { Label = "Tidewater", Value = "Tidewater" }, { Label = "Test Arena", Value = "TestArena" }, { Label = "Locked", Value = "X", Dim = true } }
		end,
		Encode = function(v)
			return "map:" .. tostring(v)
		end,
	},
}

local function ctx(target: any, stored: any?, lobby: boolean?): any
	return { Catalog = CATALOG, Env = {}, ArgTypes = FAKE_TYPES, Target = target, Stored = stored or {}, Lobby = lobby == true, LocalUserId = 42 }
end
local ME = { Wire = "me", Label = "you", Kind = "Me", UserId = 42 }
local ALL = { Wire = "all", Label = "Everyone", Kind = "Group" }
local BOB = { Wire = "u:7", Label = "Bob", Kind = "Player", UserId = 7 }

return function(t: TestKit.Context)
	t.it("sends a power to you with the switch state", function()
		local r = DashModel.resolve(ctx(ME), { "infink", { "$target", "$state" } }, { state = true })
		t.expect(r).toEqual({ { Command = "infink", Args = { "me", "on" } } })
		r = DashModel.resolve(ctx(ME), { "infink", { "$target", "$state" } }, { state = false })
		t.expect(r[1].Args).toEqual({ "me", "off" })
	end)

	t.it("turns one player into a Players token and a group into its own token", function()
		t.expect(DashModel.resolve(ctx(BOB), { "infink", { "$target", "$state" } }, { state = true })[1].Args).toEqual({ "u:7", "on" })
		t.expect(DashModel.resolve(ctx(ALL), { "infink", { "$target", "$state" } }, { state = true })[1].Args).toEqual({ "all", "on" })
	end)

	t.it("refuses a one-player row for a group, and you count as one player", function()
		local r, why = DashModel.resolve(ctx(ALL), { "kick", { "$player" } }, {})
		t.expect(r).toBeNil()
		t.expect(why).toBe("Pick one player first")
		t.expect(DashModel.resolve(ctx(ME), { "kick", { "$player" } }, {})[1].Args).toEqual({ "me", true })
		t.expect(DashModel.resolve(ctx(BOB), { "kick", { "$player" } }, {})[1].Args).toEqual({ "u:7", true })
	end)

	t.it("adds the confirm flag for Confirm commands and leaves empty stored values out", function()
		local r = DashModel.resolve(ctx(BOB, { length = "1d", reason = "" }), { "ban", { "$player", "$length", "$reason" } }, {})
		t.expect(r[1].Args).toEqual({ "u:7", "1d", true })
		r = DashModel.resolve(ctx(BOB, { length = "1d", reason = "camping" }), { "ban", { "$player", "$length", "$reason" } }, {})
		t.expect(r[1].Args).toEqual({ "u:7", "1d", "camping", true })
	end)

	t.it("sends a list of requests in order", function()
		local r = DashModel.resolve(ctx(ME), { { "nametags", { "off", "me" } }, { "nametags", { "off", "everyone" } } }, {})
		t.expect(#r).toBe(2)
		t.expect(r[2].Args).toEqual({ "off", "everyone" })
	end)

	t.it("refuses an unknown command, a missing target and a missing value", function()
		local r, why = DashModel.resolve(ctx(ME), { "nosuch", {} }, {})
		t.expect(r).toBeNil()
		t.expect(string.find(why, "nosuch", 1, true) ~= nil).toBe(true)
		t.expect((DashModel.resolve(ctx({ Kind = "None", Label = "" }), { "infink", { "$target" } }, {}))).toBeNil()
		t.expect((DashModel.resolve(ctx(ME), { "map", { "$value" } }, {}))).toBeNil()
	end)

	t.it("lists a command's argument suggestions, encoded, without dimmed rows", function()
		local opts = DashModel.options(ctx(ME), { Options = { Arg = { "map", 1 } } })
		t.expect(#opts).toBe(2)
		t.expect(opts[1].Label).toBe("Tidewater")
		t.expect(opts[2].Wire).toBe("map:TestArena")
	end)

	t.it("puts First on top and keeps fixed lists", function()
		local opts = DashModel.options(ctx(ME), { First = { Label = "Off", Value = "" }, Options = { List = { { Label = "A", Value = "a" } } } })
		t.expect(opts[1].Label).toBe("Off")
		t.expect(opts[2].Value).toBe("a")
	end)

	t.it("groups weapons under their class headers", function()
		local c = ctx(ME)
		c.ArgTypes = { Weapon = { Suggest = function()
			return { { Label = "Ink AK", Value = "InkAK" }, { Label = "Ink Sniper", Value = "InkSniper" }, { Label = "Odd", Value = "Odd" } }
		end } }
		c.Catalog = { { Name = "weapon", Args = { { Type = "Players" }, { Type = "Weapon" } } } }
		c.WeaponClass = function(id)
			return ({ InkAK = "Assault Rifles", InkSniper = "Snipers" })[id]
		end
		c.WeaponClassOrder = { "Assault Rifles", "Snipers", "Other" }
		local opts = DashModel.options(c, { Options = { Arg = { "weapon", 2 } }, Group = "WeaponClass" })
		local labels = {}
		for _, o in opts do
			table.insert(labels, (if o.Header then "#" else "") .. o.Label)
		end
		t.expect(labels).toEqual({ "#Assault Rifles", "Ink AK", "#Snipers", "Ink Sniper", "#Other", "Odd" })
	end)

	t.it("names weapons and items like the game and never offers hidden weapons", function()
		local c = ctx(ME)
		c.ArgTypes = { Weapon = { Suggest = function()
			return { { Label = "InkAK", Value = "InkAK" }, { Label = "SwellRoller", Value = "SwellRoller" } }
		end } }
		c.Catalog = { { Name = "weapon", Args = { { Type = "Players" }, { Type = "Weapon" } } } }
		c.ItemInfo = function(id)
			return ({ InkAK = { DisplayName = "Ink AK" }, SwellRoller = { DisplayName = "Swell Roller", Hidden = true } })[id]
		end
		local opts = DashModel.options(c, { Options = { Arg = { "weapon", 2 } } })
		t.expect(#opts).toBe(1)
		t.expect(opts[1].Label).toBe("Ink AK")
		t.expect(opts[1].Wire).toBe("InkAK")
	end)

	t.it("names the player keywords and teams", function()
		local c = ctx(ME)
		c.ArgTypes = { Players = { Suggest = function()
			return { { Label = "me", Value = "me" }, { Label = "all", Value = "all" }, { Label = "Tangerine", Value = "team:1" }, { Label = "Ann", Value = "u:9" } }
		end } }
		c.Catalog = { { Name = "freeze", Args = { { Type = "Players" } } } }
		local labels = {}
		for _, o in DashModel.options(c, { Options = { Arg = { "freeze", 1 } } }) do
			table.insert(labels, o.Label)
		end
		t.expect(labels).toEqual({ "You", "Everyone", "Team Tangerine", "Ann" })
	end)

	t.it("reads a target option", function()
		t.expect(DashModel.targetFrom({ Wire = "me", Label = "me" }, 42).Kind).toBe("Me")
		t.expect(DashModel.targetFrom({ Wire = "u:9", Label = "Ann" }, 42).UserId).toBe(9)
		t.expect(DashModel.targetFrom({ Wire = 9, Label = "Ann" }, 42).Kind).toBe("Player")
		t.expect(DashModel.targetFrom({ Wire = "bots", Label = "Bots" }, 42).Kind).toBe("Group")
		t.expect(DashModel.targetFrom(nil, 42).Kind).toBe("None")
	end)

	t.it("snaps sliders to 0.25 steps in range and formats values", function()
		local row = { Kind = "Slider", Min = 0.5, Max = 3, Step = 0.25 }
		t.expect(DashModel.snap(row, 1.13)).toBe(1.25)
		t.expect(DashModel.snap(row, 9)).toBe(3)
		t.expect(DashModel.formatValue(row, 2)).toBe("2.00x")
		t.expect(DashModel.formatValue({ Kind = "Stepper", Format = "Clock" }, 150)).toBe("2:30")
	end)

	t.it("adds 'starts when you deploy' to body powers in the lobby only", function()
		t.expect(DashModel.reply({ Body = true }, true, "Infinite Ink on: you", ctx(ME, nil, true))).toBe("Infinite Ink on: you · starts when you deploy")
		t.expect(DashModel.reply({ Body = true }, true, "Infinite Ink on: you", ctx(ME, nil, false))).toBe("Infinite Ink on: you")
		t.expect(DashModel.reply({ Body = true }, false, "No", ctx(ME, nil, true))).toBe("No")
	end)
end
