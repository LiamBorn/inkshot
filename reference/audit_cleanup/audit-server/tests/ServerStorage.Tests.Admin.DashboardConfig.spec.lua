--!strict
--[[
	DashboardConfig (admin dashboard, 2026-10-14; PLAN §8 "no dead buttons"): every page of
	Shared.Config.AdminDashboardConfig fills its 16 plates exactly once, every command a row can send is a real
	AdminService command, its args fit that command, and every dropdown that lists a command's argument points at an
	argument with a known type. Record: reference/admin_dashboard/build/CHANGES.md.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Config = require(ReplicatedStorage.Shared.Config.AdminDashboardConfig) :: any
local ArgTypes = require(ReplicatedStorage.Shared.Admin.ArgTypes) :: any
local AdminServiceFolder = ServerScriptService.Server.Services.AdminService
local Registry = require(AdminServiceFolder.Registry) :: any
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local function definition(name: string): any
	local module = AdminServiceFolder.Commands:FindFirstChild(name)
	if module == nil then
		return nil
	end
	local def = Registry.loadModule(module)
	return if type(def) == "table" then def else nil
end

local function sends(send: any): { any }
	if type(send) ~= "table" then
		return {}
	end
	if type(send[1]) == "string" then
		return { send }
	end
	return send
end

-- every { command, args } a row can send
local function rowSends(row: any): { any }
	local out = {}
	for _, s in sends(row.Send) do
		table.insert(out, s)
	end
	for _, s in sends(row.SendOff) do
		table.insert(out, s)
	end
	for _, b in row.Buttons or {} do
		for _, s in sends(b.Send) do
			table.insert(out, s)
		end
	end
	if row.First then
		for _, s in sends(row.First.Send) do
			table.insert(out, s)
		end
	end
	for _, o in (row.Options and row.Options.List) or {} do
		for _, s in sends(o.Send) do
			table.insert(out, s)
		end
	end
	return out
end

return function(t: TestKit.Context)
	t.it("has the five pages in rail order", function()
		local ids = {}
		for _, p in Config.Pages do
			table.insert(ids, p.Id)
		end
		t.expect(ids).toEqual({ "Powers", "Players", "Match", "Data", "Moderation" })
	end)

	t.it("fills each page's 16 plates exactly once", function()
		for _, p in Config.Pages do
			local seen = {}
			for _, row in p.Rows do
				local key = string.format("%d:%d", row.Col, row.Row)
				if seen[key] then
					t.fail(p.Id .. " has two rows at " .. key)
				end
				seen[key] = true
				t.expect(row.Col == 0 or row.Col == 1).toBe(true)
				t.expect(row.Row >= 0 and row.Row <= 7).toBe(true)
			end
			local n = 0
			for _ in seen do
				n += 1
			end
			t.expect(n).toBe(16)
		end
	end)

	t.it("keeps the six rows of the user's Figma on the Powers page", function()
		local titles = {}
		for _, row in Config.Pages[1].Rows do
			titles[row.Title or ""] = true
		end
		for _, title in { "Infinite Ink", "Explosives?", "Movement Speed", "Auto Aim", "Invincibility", "Equip Weapon" } do
			t.expect(titles[title]).toBe(true)
		end
	end)

	t.it("sends only real commands, with no more args than they take", function()
		for _, p in Config.Pages do
			for _, row in p.Rows do
				for _, s in rowSends(row) do
					local def = definition(s[1])
					if def == nil then
						t.fail(string.format("%s / %s sends %q, which isn't an AdminService command", p.Id, tostring(row.Title), s[1]))
						continue
					end
					local max = #(def.Args or {})
					if #(s[2] or {}) > max then
						t.fail(string.format("%s / %s: %q takes %d args, the row sends %d", p.Id, tostring(row.Title), s[1], max, #s[2]))
					end
				end
			end
		end
	end)

	t.it("points every argument list at an argument with a known type", function()
		for _, p in Config.Pages do
			for _, row in p.Rows do
				local arg = row.Options and row.Options.Arg
				if arg then
					local def = definition(arg[1])
					local a = def and def.Args and def.Args[arg[2]]
					if a == nil then
						t.fail(string.format("%s / %s lists %s arg %d, which doesn't exist", p.Id, tostring(row.Title), arg[1], arg[2]))
					elseif ArgTypes[a.Type] == nil then
						t.fail(string.format("%s / %s: unknown type %s", p.Id, tostring(row.Title), tostring(a.Type)))
					end
				end
			end
		end
	end)

	t.it("uses only known arg tokens", function()
		local stores = {}
		for _, p in Config.Pages do
			for _, row in p.Rows do
				if row.Store then
					stores[row.Store] = true
				end
			end
		end
		local known = { target = true, player = true, players = true, state = true, value = true, text = true }
		for _, p in Config.Pages do
			for _, row in p.Rows do
				for _, s in rowSends(row) do
					for _, a in s[2] or {} do
						if type(a) == "string" and string.sub(a, 1, 1) == "$" then
							local key = string.sub(a, 2)
							if not known[key] and not stores[key] then
								t.fail(string.format("%s / %s uses the unknown token %s", p.Id, tostring(row.Title), a))
							end
						end
					end
				end
			end
		end
	end)

	t.it("reads state only from Admin attributes or the match flags", function()
		for _, p in Config.Pages do
			for _, row in p.Rows do
				local st = row.State
				if st and st.Attr then
					t.expect(string.sub(st.Attr, 1, 5)).toBe("Admin")
				elseif st and st.Replicated then
					t.expect(({ MatchClockPaused = true, BotsFrozen = true, RotationOff = true })[st.Replicated]).toBe(true)
				end
			end
		end
	end)
end
