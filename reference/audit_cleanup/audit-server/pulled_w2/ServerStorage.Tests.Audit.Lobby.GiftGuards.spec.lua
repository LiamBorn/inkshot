--!strict
--[[
	Audit/Lobby/GiftGuards (2026-11-12, audit fixes client_ui_lobby#16 #17 #18; reference/audit_cleanup/audit-lobby-ui/
	CHANGES.md): LobbyController.GiftPicker (who gets a paid bundle as a gift).
	  #16: a slow username lookup answered after a newer search is dropped (a slow "alice" used to select alice after a
	       search for "bob").
	  #17: closing the panel does not end a send in flight, and reopening keeps it (one gift at a time) until its answer.
	  (#18, the rows' connections let go at each refill, is internal: not observable from here.)
	A real picker on a detached host with fake players, lookup and send (its injectable options).
]]

local ServerStorage = game:GetService("ServerStorage")
local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)

local UiFx = require(StarterPlayer.StarterPlayerScripts.Client.UI.UiFx) :: any
local GiftPicker = require(StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController.GiftPicker) :: any

local FOLDER = "AuditGiftGuardsSpec"

local function world(): any
	local gui = Instance.new("ScreenGui")
	gui.Enabled = false -- detached: no gamepad selection is ever made (as Lobby/StoreButtons.spec's gift picker)
	local folder = gui
	local host = Instance.new("Frame")
	host.Size = UDim2.fromOffset(1280, 720)
	host.Parent = gui
	local w: any = { Folder = folder, Host = host, Sent = {} }
	w.Picker = GiftPicker.new({
		Send = function(userId: number, _name: string): boolean
			table.insert(w.Sent, userId)
			return true
		end,
		Notice = function() end,
		ListPlayers = function(): { any }
			return { { UserId = 11, Name = "amy", DisplayName = "Amy", Tag = "HERE" } }
		end,
		LookUp = function(name: string): (number?, string?)
			if name == "alice" then
				task.wait(0.3) -- a slow answer
				return 101, "alice"
			elseif name == "bob" then
				return 202, "bob"
			end
			return nil, nil
		end,
		LocalUserId = 1,
	})
	w.Picker:Open(host, { Id = "B", DisplayName = "Bundle" })
	return w
end

local function done(w: any)
	w.Picker:Destroy()
	w.Folder:Destroy()
end

return function(t: TestKit.Context)
	t.beforeEach(function()
		UiFx.ResetConfiguration()
		UiFx.Configure({ PlaySound = function(_cue: string) end, ReducedMotion = true })
	end)
	t.afterEach(function()
		UiFx.ResetConfiguration()
		local left = ServerStorage:FindFirstChild(FOLDER)
		while left ~= nil do
			left:Destroy()
			left = ServerStorage:FindFirstChild(FOLDER)
		end
	end)

	t.describe("client_ui_lobby#16: the newest search wins", function()
		t.it("a slow answer for alice after a search for bob is dropped: bob stays selected", function()
			local w = world()
			task.spawn(function()
				w.Picker:Search("alice")
			end)
			t.expect(w.Picker:Search("bob")).toBe(true)
			t.expect(w.Picker:Inspect().Selected).toBe(202)
			task.wait(0.45) -- alice's answer arrives
			t.expect(w.Picker:Inspect().Selected).toBe(202)
			t.expect(table.find(w.Picker:Inspect().Rows, "alice")).toBeNil()
			done(w)
		end)
	end)

	t.describe("client_ui_lobby#17: one gift at a time", function()
		t.it("a send in flight survives a close and a reopen; its answer ends it", function()
			local w = world()
			w.Picker:Select(11)
			local send = w.Host:FindFirstChild("SendBtn", true)
			t.expect(send).never.toBeNil()
			UiFx.Button(send).Activated:Fire()
			t.expect(w.Sent).toEqual({ 11 })
			t.expect(w.Picker:IsSending()).toBe(true)
			w.Picker:Close()
			t.expect(w.Picker:IsSending()).toBe(true)
			w.Picker:Open(w.Host, { Id = "B", DisplayName = "Bundle" })
			t.expect(w.Picker:IsSending()).toBe(true)
			UiFx.Button(send).Activated:Fire() -- a second SEND while the first is out: nothing
			t.expect(w.Sent).toEqual({ 11 })
			w.Picker:Result(false, "Cancelled")
			t.expect(w.Picker:IsSending()).toBe(false)
			done(w)
		end)
	end)
end
