--!strict
-- Data/KeyBindsStorage — where rebound keys are kept (2026-10-15, InkShot Settings build: key rebinding, session
-- settings-rebind; reference/settings_inkshot/build/rebind/CHANGES.md): the RequestSaveKeyBinds remote (DataService, burst
-- 3 at 1/s like RequestSaveSettings, no result words, on the Ignore allow-list), its Net validator
-- (Shared/Input/KeyBinds.validateRequest: bad payloads are dropped as "Schema" before the handler), and the profile's
-- KeyBinds field (schema v12): new profiles start with {}, the ProfileManager's strict check refuses bad rows, a valid save
-- reaches the owner's view as a copy. The migration itself: Data/Migrations ("v11 -> v12").

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local KeyBinds = require(ReplicatedStorage.Shared.Input.KeyBinds)
local Net = require(ReplicatedStorage.Shared.Networking.Net)
local Remotes = require(ReplicatedStorage.Shared.Networking.Remotes)
local SecurityConfig = require(game:GetService("ServerScriptService").Server.Services.SecurityService.SecurityConfig) -- (audit 2026-11-12, D4) server only
local ProfileSchema = require(ServerScriptService.Server.Services.DataService.ProfileSchema)
local Support = require(script.Parent.Support)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local NAME = "RequestSaveKeyBinds"
local NOW = 1700000000

return function(t: TestKit.Context)
	t.describe("the remote", function()
		t.it("is a client request owned by DataService, limited like RequestSaveSettings, with a harmless name", function()
			local definition = (Remotes :: any)[NAME]
			t.expect(definition).never.toBeNil()
			t.expect(definition.Direction).toBe("ClientToServer")
			t.expect(definition.Reliability).toBe("Reliable")
			t.expect(definition.Owner).toBe("DataService")
			t.expect(definition.Payload).toBe("SaveKeyBindsRequest")
			t.expect(definition.RateLimit).toEqual({ Burst = 3, PerSecond = 1 })
			for _, word in { "Damage", "Health", "Kill", "Eliminat", "Respawn", "Heal" } do
				t.expect((string.find(NAME .. definition.Payload, word, 1, true))).toBeNil()
			end
			-- an ignored player can still save keys, like settings
			t.expect(table.find(SecurityConfig.Actions.Ignore.Allowed, NAME)).never.toBeNil()
		end)

		t.it("drops bad payloads as Schema violations before the handler and passes valid ones", function()
			local folder = Instance.new("Folder")
			local server = Net._createServer({
				Parent = folder :: Instance,
				Transport = {
					FireClient = function(_remote: Instance, _player: Player, _payload: any) end,
					FireAllClients = function(_remote: Instance, _payload: any) end,
					FireServer = function(_remote: Instance, _payload: any) end,
				},
			})
			server.Init()
			local violations: { string } = {}
			server.SetViolationHandler(function(_player: Player, name: string, reason: string)
				table.insert(violations, name .. ":" .. reason)
			end)
			server.SetValidator(NAME, KeyBinds.validateRequest)
			local received: { any } = {}
			server.On(NAME, function(_player: Player, payload: any)
				table.insert(received, payload)
			end)
			local function send(userId: number, payload: any)
				local player: any = { Name = "KeyBinder" .. userId, UserId = userId }
				server._Dispatch(player, NAME, payload)
			end
			send(1, { Version = KeyBinds.Version, Binds = { Reload = { "T" }, Lobby = {} } })
			send(2, { Version = KeyBinds.Version, Binds = { Reload = { "Escape" } } }) -- reserved
			send(3, { Version = KeyBinds.Version, Binds = { Reload = { "T" }, Melee = { "T" } } }) -- a key twice
			send(4, { Version = 99, Binds = {} })
			send(5, { Version = KeyBinds.Version, Binds = {}, Admin = true })
			send(6, { Version = KeyBinds.Version, Binds = { Reload = { "QaNoSuchKey" } } })
			task.wait() -- handlers may run deferred
			t.expect(#received).toBe(1)
			t.expect(received[1].Binds.Reload).toEqual({ "T" })
			t.expect(violations).toEqual({
				NAME .. ":Schema",
				NAME .. ":Schema",
				NAME .. ":Schema",
				NAME .. ":Schema",
				NAME .. ":Schema",
			})
			folder:Destroy()
		end)
	end)

	t.describe("the profile field", function()
		t.it("starts empty on a new profile and in its view", function()
			local profile = ProfileSchema.new(NOW)
			t.expect(profile.KeyBinds).toEqual({})
			t.expect((ProfileSchema.validate(profile))).toBe(true)
			t.expect((ProfileSchema.toView(profile) :: any).KeyBinds).toEqual({})
		end)

		t.it("stores a valid save through Update and refuses rows the strict check refuses", function()
			local server = Support.harness()
			local player, profile = Support.load(server, 41)
			local binds = KeyBinds.sanitize({ Reload = { "T" }, Squid = { "LeftShift" }, Lobby = {} })
			local ok, why = server.Manager:Update(player, function(data)
				data.KeyBinds = binds
			end)
			t.expect(why).toBeNil()
			t.expect(ok).toBe(true)
			t.expect(profile.Data.KeyBinds).toEqual({ Reload = { "T" }, Squid = { "LeftShift" }, Lobby = {} })
			local view = server.Manager:GetView(player) :: any
			t.expect(view.KeyBinds).toEqual({ Reload = { "T" }, Squid = { "LeftShift" }, Lobby = {} })
			view.KeyBinds.Reload[1] = "Y"
			t.expect(profile.Data.KeyBinds.Reload[1]).toBe("T") -- the view is a copy
			for index, bad in {
				{ Reload = { "Escape" } },
				{ Reload = { "T" }, Melee = { "T" } },
				{ Mystery = { "T" } },
				"T",
			} :: { any } do
				local refused = server.Manager:Update(player, function(data)
					data.KeyBinds = bad
				end)
				if refused then
					t.fail("bad KeyBinds case " .. index .. " was stored")
				end
			end
			t.expect(profile.Data.KeyBinds).toEqual({ Reload = { "T" }, Squid = { "LeftShift" }, Lobby = {} })
		end)

		t.it("keeps what the client sends in the stored form: only the rows that differ from the defaults", function()
			-- what DataService's handler stores for a payload's Binds
			t.expect(KeyBinds.sanitize({ Reload = { "R" }, Melee = { "T" } })).toEqual({ Melee = { "T" } })
			t.expect(KeyBinds.sanitize(KeyBinds.Defaults())).toEqual({})
		end)
	end)
end
