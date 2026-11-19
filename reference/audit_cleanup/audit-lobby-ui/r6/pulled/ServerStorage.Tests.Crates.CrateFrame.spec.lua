--!strict
--[[
	Crates/CrateFrame (Lobby Minimal, lm-crates 2026-10-29; reference/lobby_minimal/screens/crates/NOTES.md C1 / C2 /
	C9 / C16, build record reference/lobby_minimal/build/crates/CHANGES.md): CrateController's side of the opener's crate
	frame on a stand-in CrateShow, environment and frame binder (:UseShow / :UseEnv / :UseFrame). OpenerUi "Overlay" =
	no frame; the frame takes its session's CrateShow (before or after it opens), the opener's own 3D show is not drawn
	while it is up (C2) and starts again from now - StartAt when it closes, guests' shows never stop (C1), Back / Deny
	reach it, leaving the lobby closes it. Edit mode, no Workspace writes.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local Controllers = StarterPlayer.StarterPlayerScripts.Client.Controllers
local CrateController = require(Controllers.CrateController) :: any
local CrateConfig = require(ReplicatedStorage.Shared.Config.CrateConfig) :: any

local ME = 4242
local GUEST = 777

local function fakeShow(): any
	local show = { Plays = {} :: { any } }
	function show.play(data: any, opts: any): any
		local handle = { Data = data, Opts = opts, Stopped = false }
		function handle.Step(_self: any, _now: number) end
		function handle.Stop(self: any)
			self.Stopped = true
		end
		function handle.IsDone(_self: any): boolean
			return false
		end
		table.insert(show.Plays, handle)
		return handle
	end
	return show
end

local function fakeFrame(): any
	local f: any = { Calls = {} :: { { any } } }
	for _, name in { "Begin", "Wait", "Next", "All", "Deny", "Step", "Reset", "Close", "SetInput", "Destroy" } do
		f[name] = function(self: any, ...: any)
			table.insert(self.Calls, { name, ... })
		end
	end
	function f.Back(self: any): boolean
		table.insert(self.Calls, { "Back" })
		return true
	end
	function f.IsBusy(_self: any): boolean
		return false
	end
	function f.Inspect(_self: any): any
		return { StandIn = true }
	end
	function f.last(self: any, name: string): { any }?
		for i = #self.Calls, 1, -1 do
			if self.Calls[i][1] == name then
				return self.Calls[i]
			end
		end
		return nil
	end
	function f.count(self: any, name: string): number
		local n = 0
		for _, c in self.Calls do
			if c[1] == name then
				n += 1
			end
		end
		return n
	end
	return f
end

local function world(): (any, any, Folder)
	local state = { Now = 1000, InLobby = true }
	local holder = Instance.new("Folder")
	holder.Name = "CrateFrameSpecGui"
	local env = {
		UserId = function(): number
			return ME
		end,
		DisplayName = function(): string
			return "Me"
		end,
		InLobby = function(): boolean
			return state.InLobby
		end,
		Clock = function(): number
			return state.Now
		end,
		Camera = function(): Vector3?
			return Vector3.new(0, 10, 20)
		end,
		Pedestal = function(): CFrame?
			return CFrame.new(0, 5, 0)
		end,
		Walker = function(_userId: number): BasePart?
			return nil
		end,
		Gui = function(): Instance
			return holder
		end,
		Hud = function(_text: string, _seconds: number) end,
		Reduced = function(): boolean
			return false
		end,
		CameraObject = function(): Camera?
			return nil
		end,
	}
	return state, env, holder
end

local function payload(id: string, count: number, userId: number?): any
	local items = {}
	for k = 1, count do
		local skin = CrateConfig.skinsOf("StreetPaint", "Common")[1 + (k % 4)]
		items[k] = { Slot = k, SkinId = skin.SkinId, ItemId = skin.ItemId, Rarity = "Common", Pos = Vector3.new(k * 3, 0, -20), Seed = k, Dupe = false, Refund = 0 }
	end
	return {
		SessionId = id,
		UserId = userId or ME,
		DisplayName = "Opener",
		CrateId = "StreetPaint",
		StartAt = 1001.6,
		Place = "Plate",
		Origin = Vector3.new(0, 0, -20),
		Yaw = 0,
		Best = 1,
		Refund = 0,
		Items = items,
	}
end

local function request(sessionId: string?, count: number): any
	return { SessionId = sessionId, CrateId = "StreetPaint", Count = count, Left = 2, Coins = 500, Gems = 0, Actions = {} }
end

return function(t: TestKit.Context)
	t.describe("CrateController crate frame (Lobby Minimal)", function()
		local state: any, env: any, holder: Folder
		local show: any, frame: any

		t.beforeEach(function()
			state, env, holder = world()
			show = fakeShow()
			frame = fakeFrame()
			CrateController:UseEnv(env)
			CrateController:UseShow(show)
			CrateController:UseFrame(frame)
		end)

		t.afterEach(function()
			CrateController.OpenerUi = "Auto"
			CrateController:Stop()
			holder:Destroy()
		end)

		t.it("has the switch and the frame API; Overlay = no frame (the rollback)", function()
			t.expect(CrateController.OpenerUi).toBe("Auto")
			for _, fn in { "FrameAvailable", "OpenFrame", "CloseFrame", "FrameBack", "FrameDeny", "IsFrameShown", "StepFrame", "UseFrame", "InspectFrame" } do
				t.expect(type(CrateController[fn])).toBe("function")
			end
			t.expect(CrateController:FrameAvailable()).toBe(true)
			CrateController.OpenerUi = "Overlay"
			t.expect(CrateController:FrameAvailable()).toBe(false)
			t.expect(CrateController:OpenFrame(request("A", 1))).toBe(false)
			t.expect(CrateController:IsFrameShown()).toBe(false)
		end)

		t.it("takes the opener's CrateShow: the 3D show stops, the overlay's opening clears, Begin gets its Data", function()
			t.expect((CrateController:HandleShow(payload("A", 3)))).toBe(true)
			t.expect(#show.Plays).toBe(1)
			t.expect(CrateController:GetOverlay():Inspect().Opening).never.toBeNil()
			t.expect(CrateController:OpenFrame(request("A", 3))).toBe(true)
			t.expect(show.Plays[1].Stopped).toBe(true)
			t.expect(CrateController:GetOverlay():Inspect().Opening).toBeNil()
			local begin = frame:last("Begin")
			t.expect(begin).never.toBeNil()
			local info = (begin :: any)[2]
			t.expect(info.Data.SessionId).toBe("A")
			t.expect(info.Left).toBe(2)
			t.expect(info.Coins).toBe(500)
			local inspect = CrateController:InspectFrame()
			t.expect(inspect.Shown).toBe(true)
			t.expect(inspect.SessionId).toBe("A")
			t.expect(inspect.Suspended).toBe(1)
			CrateController:Step(1001)
			t.expect(#show.Plays).toBe(1) -- not drawn while the frame is up
		end)

		t.it("never stops a guest's show (the room still sees the crates)", function()
			CrateController:HandleShow(payload("G", 2, GUEST))
			CrateController:HandleShow(payload("A", 1))
			CrateController:OpenFrame(request("A", 1))
			t.expect(show.Plays[1].Data.UserId).toBe(GUEST)
			t.expect(show.Plays[1].Stopped).toBe(false)
			t.expect(show.Plays[2].Stopped).toBe(true)
		end)

		t.it("waits for a CrateShow that comes after the frame, then begins on it (nothing drawn)", function()
			t.expect(CrateController:OpenFrame(request("B", 2))).toBe(true)
			t.expect(frame:count("Wait")).toBe(1)
			t.expect(frame:count("Begin")).toBe(0)
			CrateController:HandleShow(payload("B", 2))
			t.expect(frame:count("Begin")).toBe(1)
			t.expect(#show.Plays).toBe(0)
			t.expect(CrateController:InspectFrame().Suspended).toBe(1)
			-- another opening of mine that isn't this one is not taken
			CrateController:HandleShow(payload("C", 2))
			t.expect(frame:count("Begin")).toBe(1)
		end)

		t.it("matches by crate and count when the result had no session id", function()
			CrateController:HandleShow(payload("D", 4))
			t.expect(CrateController:OpenFrame(request(nil, 4))).toBe(true)
			t.expect(CrateController:InspectFrame().SessionId).toBe("D")
			t.expect(show.Plays[1].Stopped).toBe(true)
		end)

		t.it("starts the show again from now - StartAt when the frame closes", function()
			CrateController:HandleShow(payload("A", 2))
			CrateController:OpenFrame(request("A", 2))
			CrateController:CloseFrame(false)
			t.expect(CrateController:IsFrameShown()).toBe(false)
			t.expect(#show.Plays).toBe(2)
			t.expect(show.Plays[2].Data.SessionId).toBe("A")
			t.expect(show.Plays[2].Opts.IsOpener).toBe(true)
			t.expect(CrateController:InspectFrame().Suspended).toBe(0)
		end)

		t.it("Back / Deny reach the frame only while it is up", function()
			t.expect(CrateController:FrameBack()).toBe(false)
			CrateController:FrameDeny("nope")
			t.expect(frame:count("Deny")).toBe(0)
			CrateController:OpenFrame(request("A", 1))
			t.expect(CrateController:FrameBack()).toBe(true)
			t.expect(frame:count("Back")).toBe(1)
			CrateController:FrameDeny("Your crates are still opening")
			t.expect((frame:last("Deny") :: any)[2]).toBe("Your crates are still opening")
			CrateController:StepFrame(0.1)
			t.expect((frame:last("Step") :: any)[2]).toBe(0.1)
		end)

		t.it("closes the frame when the player leaves the lobby", function()
			CrateController:HandleShow(payload("A", 1))
			CrateController:OpenFrame(request("A", 1))
			state.InLobby = false
			CrateController:Step(1002)
			t.expect(CrateController:IsFrameShown()).toBe(false)
			t.expect(frame:count("Reset")).toBe(1)
		end)

		t.it("a second OpenFrame while up restarts it on the new session (Open again)", function()
			CrateController:HandleShow(payload("A", 2))
			CrateController:OpenFrame(request("A", 2))
			CrateController:HandleShow(payload("E", 2))
			t.expect(CrateController:OpenFrame(request("E", 2))).toBe(true)
			t.expect(frame:count("Begin")).toBe(2)
			t.expect(CrateController:InspectFrame().SessionId).toBe("E")
			t.expect(CrateController:InspectFrame().Suspended).toBe(2)
		end)
	end)
end
