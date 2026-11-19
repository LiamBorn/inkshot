--!strict
--[[
	Inventory/CrateHandoff (Lobby Minimal, lm-crates 2026-10-29; reference/lobby_minimal/screens/crates/NOTES.md C3 / C4 /
	C9 / C10 / C16, build record reference/lobby_minimal/build/crates/CHANGES.md): InventoryController.CrateHandoff on a
	stand-in environment, binder and crate frame (CrateController stand-in through env.Crates). "Wipe" keeps the
	10-13 / 10-14 hand-off (throw, wipe, return); "Auto" with a frame sends the results to it and ends the opening at
	once; "Open ×N" from the frame requests again (a refusal shows in the frame); Done brings the Inventory back with
	the count punch (not when the lobby moved on); Esc / B go to the frame first; no frame = the old path.
]]

local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local Controllers = StarterPlayer.StarterPlayerScripts.Client.Controllers
local InventoryController = require(Controllers.InventoryController) :: any
local Flow = require(Controllers.InventoryController.Flow) :: any

local ME = 4242
local CRATE = "KoiCrate"

local function fakeBinder(): any
	local b: any = { Calls = {} :: { { any } } }
	local function record(name: string)
		return function(self: any, ...: any)
			table.insert(self.Calls, { name, ... })
		end
	end
	b.SetState = function(_self: any, _s: any) end
	b.Throw = function(self: any, id: string): number
		table.insert(self.Calls, { "Throw", id })
		return 0.42
	end
	b.Feedback = record("Feedback")
	b.PlayEntrance = record("PlayEntrance")
	b.PunchCount = record("PunchCount")
	b.Reset = record("Reset")
	b.Step = function(_self: any, _dt: number) end
	b.GetDefault = function(_self: any): any
		return nil
	end
	b.IsCardOpen = function(_self: any): boolean
		return false
	end
	b.Inspect = function(_self: any): any
		return {}
	end
	function b.count(self: any, name: string): number
		local n = 0
		for _, entry in self.Calls do
			if entry[1] == name then
				n += 1
			end
		end
		return n
	end
	function b.last(self: any, name: string): { any }?
		for i = #self.Calls, 1, -1 do
			if self.Calls[i][1] == name then
				return self.Calls[i]
			end
		end
		return nil
	end
	return b
end

local function fakeCrates(): any
	local c: any = { Available = true, Shown = false, Opens = {} :: { any }, Denies = {} :: { string }, Backs = 0 }
	function c.FrameAvailable(self: any): boolean
		return self.Available
	end
	function c.IsFrameShown(self: any): boolean
		return self.Shown
	end
	function c.OpenFrame(self: any, request: any): boolean
		table.insert(self.Opens, request)
		self.Shown = true
		return true
	end
	function c.FrameBack(self: any): boolean
		self.Backs += 1
		return true
	end
	function c.FrameDeny(self: any, text: string)
		table.insert(self.Denies, text)
	end
	return c
end

local function world(crates: any): (any, any)
	local w = {
		Now = 1000,
		InLobby = true,
		Shown = false,
		LobbyScreen = "InventoryScreen" :: string?,
		Fired = {} :: { { any } },
		Shows = {} :: { any },
		Hides = {} :: { any },
		Wipes = 0,
	}
	local env = {
		UserId = function(): number
			return ME
		end,
		Clock = function(): number
			return w.Now
		end,
		Unix = function(): number
			return 1700000000
		end,
		InLobby = function(): boolean
			return w.InLobby
		end,
		Fire = function(name: string, payload: any): (boolean, string?)
			table.insert(w.Fired, { name, payload })
			return true, nil
		end,
		Show = function(options: any): boolean
			table.insert(w.Shows, options)
			w.Shown = true
			InventoryController:SetShown(true)
			return true
		end,
		Hide = function(options: any): boolean
			table.insert(w.Hides, options or {})
			w.Shown = false
			InventoryController:SetShown(false)
			return true
		end,
		IsShown = function(): boolean
			return w.Shown
		end,
		Revealed = function(): boolean
			return true
		end,
		Wipe = function(_onCovered: () -> (), _onReveal: (() -> ())?): boolean
			w.Wipes += 1
			return true
		end,
		CoverTime = function(): number
			return 1.2
		end,
		LobbyScreen = function(): string?
			return w.LobbyScreen
		end,
		Lobby = function(): any
			return nil
		end,
		Overlaid = function(): boolean
			return false
		end,
		LobbyHud = function(_visible: boolean): boolean
			return false
		end,
		Crates = function(): any
			return crates
		end,
	}
	return w, env
end

local function view(count: number, coins: number?): any
	return {
		Currency = coins or 133711,
		Inventory = { Coins = coins or 133711, Items = {} },
		Crates = { [CRATE] = count },
		Consumables = {},
		Boosts = {},
	}
end

local function ok(sessionId: string, count: number): any
	return { Ok = true, CrateId = CRATE, Count = count, SessionId = sessionId, StartAt = 1001.6, End = 1012 }
end

return function(t: TestKit.Context)
	t.describe("InventoryController CrateHandoff (Lobby Minimal)", function()
		local w: any, env: any, binder: any, crates: any

		t.beforeEach(function()
			crates = fakeCrates()
			w, env = world(crates)
			binder = fakeBinder()
			InventoryController:UseEnv(env)
			InventoryController:UseBinder(binder)
			InventoryController:HandleProfile(view(7))
			w.Shown = true
			InventoryController:SetShown(true)
		end)

		t.afterEach(function()
			InventoryController.CrateHandoff = "Auto"
			InventoryController:Stop()
		end)

		t.it("Wipe keeps the 10-13 hand-off: throw, wipe, no frame", function()
			InventoryController.CrateHandoff = "Wipe"
			t.expect((InventoryController:RequestOpen(CRATE, 5))).toBe(true)
			local handled, how = InventoryController:HandleCrateResult(ok("A", 5), "")
			t.expect(handled).toBe(true)
			t.expect(how).toBe("Away")
			t.expect(binder:count("Throw")).toBe(1)
			t.expect(#crates.Opens).toBe(0)
			t.expect(InventoryController:Inspect().Opening).never.toBeNil()
		end)

		t.it("Auto with a frame: the results go to the crate frame and the opening ends at once", function()
			t.expect((InventoryController:RequestOpen(CRATE, 5))).toBe(true)
			t.expect(w.Fired[1][2]).toEqual({ CrateId = CRATE, Count = 5 })
			local handled, how = InventoryController:HandleCrateResult(ok("A", 5), "")
			t.expect(handled).toBe(true)
			t.expect(how).toBe("Frame")
			local request = crates.Opens[1]
			t.expect(request.SessionId).toBe("A")
			t.expect(request.CrateId).toBe(CRATE)
			t.expect(request.Count).toBe(5)
			t.expect(request.Left).toBe(2)
			t.expect(request.Coins).toBe(133711)
			t.expect(binder:count("Throw")).toBe(0)
			t.expect(w.Wipes).toBe(0)
			local s = InventoryController:Inspect()
			t.expect(s.Opening).toBeNil()
			t.expect(s.FrameMode).toBe(true)
			t.expect(s.CrateHandoff).toBe("Auto")
		end)

		t.it("Open ×N from the frame requests again; a refusal shows in the frame; an Ok restarts it", function()
			InventoryController:RequestOpen(CRATE, 5)
			InventoryController:HandleCrateResult(ok("A", 5), "")
			w.Shown = false -- the frame took the Menu layer
			InventoryController:SetShown(false)
			InventoryController:HandleProfile(view(2, 136211))
			local again = crates.Opens[1].Actions.Again
			local sent = again(2)
			t.expect(sent).toBe(true)
			t.expect(#w.Fired).toBe(2)
			InventoryController:HandleCrateResult({ Ok = false, CrateId = CRATE, Reason = "Busy" }, "")
			t.expect(crates.Denies[1]).toBe(Flow.notice("Open", "Busy"))
			t.expect((again(2))).toBe(true)
			local handled, how = InventoryController:HandleCrateResult(ok("B", 2), "")
			t.expect(handled).toBe(true)
			t.expect(how).toBe("Frame")
			t.expect(crates.Opens[2].SessionId).toBe("B")
			t.expect(crates.Opens[2].Left).toBe(0)
			t.expect(crates.Opens[2].Coins).toBe(136211)
			-- a refused request before the network says why to the frame (its Again answer)
			local refused, why = again(5)
			t.expect(refused).toBe(false)
			t.expect(why).toBe(Flow.notice("Open", "NotEnough"))
		end)

		t.it("Done brings the Inventory back (no wipe) with the entrance and the count punch", function()
			InventoryController:RequestOpen(CRATE, 5)
			InventoryController:HandleCrateResult(ok("A", 5), "")
			w.Shown = false
			InventoryController:SetShown(false)
			crates.Opens[1].Actions.Done()
			t.expect(#w.Shows).toBe(1)
			t.expect(w.Shows[1].Wipe).toBe(false)
			InventoryController:Step(1 / 60, 1000.1)
			t.expect(binder:count("PlayEntrance")).toBe(1)
			t.expect((binder:last("PunchCount") :: any)[2]).toBe(CRATE)
			t.expect(InventoryController:Inspect().FrameReturns).toBe(1)
		end)

		t.it("no return when the lobby moved on meanwhile", function()
			InventoryController:RequestOpen(CRATE, 1)
			InventoryController:HandleCrateResult(ok("A", 1), "")
			w.Shown = false
			InventoryController:SetShown(false)
			w.LobbyScreen = "LobbyScreen"
			crates.Opens[1].Actions.Done()
			t.expect(#w.Shows).toBe(0)
			w.LobbyScreen = "InventoryScreen"
			w.InLobby = false
			crates.Opens[1].Actions.Done()
			t.expect(#w.Shows).toBe(0)
		end)

		t.it("Esc / B go to the frame first while it is up", function()
			crates.Shown = true
			t.expect(InventoryController:CloseCard()).toBe(true)
			t.expect(crates.Backs).toBe(1)
			crates.Shown = false
			t.expect(InventoryController:CloseCard()).toBe(false)
			t.expect(crates.Backs).toBe(1)
			InventoryController.CrateHandoff = "Wipe"
			crates.Shown = true
			t.expect(InventoryController:CloseCard()).toBe(false) -- Wipe never asks the frame
		end)

		t.it("no frame available (Auto) or not opened from the Inventory: the old hand-off", function()
			crates.Available = false
			InventoryController:RequestOpen(CRATE, 1)
			local _, how = InventoryController:HandleCrateResult(ok("A", 1), "")
			t.expect(how).toBe("Away")
			t.expect(#crates.Opens).toBe(0)
			InventoryController:Stop()
			-- hidden Inventory, no frame up: not from the Inventory (e.g. a DevBridge open)
			crates = fakeCrates()
			w, env = world(crates)
			InventoryController:UseEnv(env)
			InventoryController:UseBinder(fakeBinder())
			InventoryController:HandleProfile(view(7))
			InventoryController:RequestOpen(CRATE, 1)
			local _, how2 = InventoryController:HandleCrateResult(ok("B", 1), "")
			t.expect(how2).toBe("Away")
			t.expect(#crates.Opens).toBe(0)
		end)
	end)
end
