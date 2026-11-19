--!strict
--[[
	Audit/Lobby/PartyCards (2026-11-12, audit fix client_ui_lobby#1; reference/audit_cleanup/audit-lobby-ui/CHANGES.md):
	the party screen's invite cards let go of their click connection and fade value together with the card. Showing and
	removing 20 cards (a new list, a tab switch, Destroy) leaves the binder's connection and instance counts as they were;
	before the fix every card stayed in binder.Created and its click in binder.Connections until a re-bind.
	A real PartyScreen binder on a copy of StarterGui.UI.PartyScreen (skips when the template is missing).
]]

local ServerStorage = game:GetService("ServerStorage")
local StarterGui = game:GetService("StarterGui")
local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)

local Client = StarterPlayer.StarterPlayerScripts.Client
local UiFx = require(Client.UI.UiFx) :: any
local PartyScreen = require(Client.Controllers.PartyController.PartyScreen) :: any
local PartyModel = require(Client.Controllers.PartyController.PartyModel) :: any

local FOLDER = "AuditPartyCardsSpec"

local function holder(): Folder
	local folder = ServerStorage:FindFirstChild(FOLDER)
	if folder == nil then
		local made = Instance.new("Folder")
		made.Name = FOLDER
		made.Archivable = false
		made.Parent = ServerStorage
		folder = made
	end
	return folder :: Folder
end

local function find(root: Instance, path: string): any
	local node: Instance? = root
	for part in string.gmatch(path, "[^%.]+") do
		node = if node ~= nil then node:FindFirstChild(part) else nil
	end
	return node
end

local function world(): any
	local ui = StarterGui:FindFirstChild("UI")
	local live = if ui ~= nil then ui:FindFirstChild("PartyScreen") else nil
	if live == nil or not live:IsA("ScreenGui") then
		return nil
	end
	local gui = (live :: ScreenGui):Clone()
	gui.Archivable = false
	gui.Parent = holder()
	local w: any = { Gui = gui, Now = 100, Invites = {} }
	w.Binder = PartyScreen.bind(gui, {
		Invite = function(userId: number)
			table.insert(w.Invites, userId)
		end,
		GameInvite = function(_userId: number) end,
		Kick = function(_userId: number) end,
		Promote = function(_userId: number) end,
		Leave = function() end,
		Back = function() end,
		Device = function(): string
			return "PC"
		end,
		Now = function(): number
			return w.Now
		end,
		Name = function(_userId: number): string?
			return nil
		end,
		SentFor = function(_userId: number): any
			return nil
		end,
		Changed = function() end,
	})
	w.Grid = find(gui, "Board.InviteColumn.Grid")
	w.State = PartyModel.state(nil, 1)
	return w
end

-- friends in this lobby: negative ids, so no headshot is fetched
local function people(n: number, base: number): { any }
	local list = {}
	for i = 1, n do
		table.insert(list, { UserId = -(base + i), DisplayName = "Friend" .. i, Name = "friend" .. i, Friend = true, Where = "Here" })
	end
	return list
end

local function cardsOf(w: any): { any }
	local list = {}
	for _, card in w.Binder.Cards do
		table.insert(list, card)
	end
	return list
end

local function destroyed(inst: Instance): boolean
	return inst.Parent == nil and not pcall(function()
		inst.Parent = holder()
	end)
end

return function(t: TestKit.Context)
	t.beforeEach(function()
		UiFx.ResetConfiguration()
		UiFx.Configure({ PlaySound = function(_cue: string) end, ReducedMotion = false })
	end)
	t.afterEach(function()
		UiFx.ResetConfiguration()
		local left = ServerStorage:FindFirstChild(FOLDER)
		while left ~= nil do
			left:Destroy()
			left = ServerStorage:FindFirstChild(FOLDER)
		end
	end)

	t.describe("client_ui_lobby#1: invite cards go with their connections", function()
		t.it("a new list: 20 cards shown and removed leave the connection and instance counts as they were", function()
			local w = world()
			if w == nil then
				return
			end
			local b = w.Binder
			local conns, created, kids = #b.Connections, #b.Created, #w.Grid:GetChildren()
			b:SetView(w.State, people(20, 1000))
			t.expect(b:Inspect().Cards).toBe(20)
			local old = cardsOf(w)
			t.expect(#old).toBe(20)
			for _, card in old do
				t.expect(#card.Connections).toBe(1)
			end
			t.expect(#b.Connections).toBe(conns)
			t.expect(#b.Created).toBe(created)
			b:SetView(w.State, {})
			task.wait(0.3)
			t.expect(#b.Connections).toBe(conns)
			t.expect(#b.Created).toBe(created)
			t.expect(#w.Grid:GetChildren()).toBe(kids)
			for _, card in old do
				t.expect(#card.Connections).toBe(0)
				t.expect(destroyed(card.Inst)).toBe(true)
				t.expect(destroyed(card.Fade.Value)).toBe(true)
			end
			b:Destroy()
		end)

		t.it("a tab switch, twice: the counts stay where they were", function()
			local w = world()
			if w == nil then
				return
			end
			local b = w.Binder
			local conns, created, kids = #b.Connections, #b.Created, #w.Grid:GetChildren()
			for round = 1, 2 do
				b:SetView(w.State, people(20, round * 1000))
				t.expect(b:Inspect().Cards).toBe(20)
				local old = cardsOf(w)
				b:SetTab(if b:GetTab() == "Friends" then "All" else "Friends")
				task.wait(0.3)
				for _, card in old do
					t.expect(#card.Connections).toBe(0)
					t.expect(destroyed(card.Inst)).toBe(true)
				end
			end
			t.expect(#b.Connections).toBe(conns)
			t.expect(#b.Created).toBe(created)
			t.expect(#w.Grid:GetChildren()).toBe(kids)
			b:Destroy()
		end)

		t.it("Destroy lets go of the cards on screen too", function()
			local w = world()
			if w == nil then
				return
			end
			local b = w.Binder
			b:SetView(w.State, people(20, 3000))
			local old = cardsOf(w)
			t.expect(#old).toBe(20)
			b:Destroy()
			for _, card in old do
				t.expect(#card.Connections).toBe(0)
				t.expect(destroyed(card.Inst)).toBe(true)
			end
		end)

		t.it("a card's click still reaches the controller (INVITE)", function()
			local w = world()
			if w == nil then
				return
			end
			local b = w.Binder
			b:SetView(w.State, people(3, 4000))
			local card = b.Cards[-4001]
			t.expect(card).never.toBeNil()
			t.expect(card.Action).toBe("Invite")
			local handle = UiFx.Button(card.Inst)
			handle.Activated:Fire()
			t.expect(w.Invites).toEqual({ -4001 })
			b:Destroy()
		end)
	end)
end
