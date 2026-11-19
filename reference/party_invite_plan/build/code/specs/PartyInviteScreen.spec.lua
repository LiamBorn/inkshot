--!strict
--[[
	Social/PartyInviteScreen (2026-11-17, Party Invite go-live; record reference/party_invite_plan/build/CHANGES.md): the new
	party screen's binder (PartyController.PartyInviteScreen, Figma NewInkShot 2292:3354, plan reference/party_invite_plan
	PLAN.md ★ D1-D22) on a copy of its template, the dispatcher (Version "PartyInvite" -> PartyInviteScreen, anything else ->
	PartyScreenV1) and the device report's schema (D9). The template is StarterGui.UI.PartyScreen while its Version is
	"PartyInvite", else Drafts.PartyScreen_PartyInvite (before the swap / after a rollback); the cases skip without either.
]]

local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")
local StarterGui = game:GetService("StarterGui")
local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local Client = StarterPlayer.StarterPlayerScripts.Client
local PC = Client.Controllers.PartyController
local UiFx = require(Client.UI.UiFx) :: any
local Dispatcher = require(PC.PartyScreen) :: any
local Binder = require(PC.PartyInviteScreen) :: any
local PartyModel = require(PC.PartyModel) :: any
local SocialSchemas = require(ServerScriptService.Server.Services.PartyService.SocialKit.SocialSchemas) :: any

local FOLDER = "PartyInviteScreenSpec"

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

local function ui(): Instance?
	return StarterGui:FindFirstChild("UI")
end
local function template(): Instance?
	local root = ui()
	if root == nil then
		return nil
	end
	local live = root:FindFirstChild("PartyScreen")
	if live ~= nil and live:GetAttribute("Version") == "PartyInvite" then
		return live
	end
	local drafts = root:FindFirstChild("Drafts")
	return if drafts ~= nil then drafts:FindFirstChild("PartyScreen_PartyInvite") else nil
end
-- the PartyUI design (the rollback): live before the swap, parked in Drafts after it
local function partyUI(): Instance?
	local root = ui()
	if root == nil then
		return nil
	end
	local live = root:FindFirstChild("PartyScreen")
	if live ~= nil and live:GetAttribute("Version") == "PartyUI" then
		return live
	end
	local drafts = root:FindFirstChild("Drafts")
	return if drafts ~= nil then (drafts:FindFirstChild("PartyScreen_PartyUI") or drafts:FindFirstChild("PartyScreen_Import")) else nil
end

local function world(): any
	local src = template()
	if src == nil then
		return nil
	end
	local gui = (src :: ScreenGui):Clone()
	gui.Archivable = false
	gui.Parent = holder()
	local w: any = { Gui = gui, Now = 100, Sent = {}, Device = "PC",
		Log = { Invite = {}, GameInvite = {}, Kick = {}, Promote = {}, Leave = 0, Back = 0, Changed = 0, Reports = {} } }
	w.Binder = Dispatcher.bind(gui, {
		Invite = function(u: number) table.insert(w.Log.Invite, u) end,
		GameInvite = function(u: number) table.insert(w.Log.GameInvite, u) end,
		Kick = function(u: number) table.insert(w.Log.Kick, u) end,
		Promote = function(u: number) table.insert(w.Log.Promote, u) end,
		Leave = function() w.Log.Leave += 1 end,
		Back = function() w.Log.Back += 1 end,
		Device = function(): string return w.Device end,
		Now = function(): number return w.Now end,
		Name = function(_u: number): string? return nil end,
		SentFor = function(u: number): any return w.Sent[u] end,
		Changed = function() w.Log.Changed += 1 end,
		ReportDevice = function(p: string) table.insert(w.Log.Reports, p) end,
		StatusLive = false,
	})
	w.Party = gui:FindFirstChild("Screen"):FindFirstChild("Board"):FindFirstChild("YourParty")
	return w
end

-- negative ids: no headshot is fetched
local function person(id: number, name: string, where: string?, friend: boolean?): any
	return { UserId = id, DisplayName = name, Name = string.lower(name), Friend = friend ~= false, Where = where or "Here" }
end
local function solo(): any
	local s = PartyModel.state(nil, 0)
	s.CanInvite = true
	return s
end
-- you (UserId 0) and n - 1 others (-22, -23, ...), led by `leader`
local function party(n: number, leader: number?): any
	local members = { { UserId = 0, DisplayName = "You", Ready = false } }
	for i = 2, n do
		table.insert(members, { UserId = -20 - i, DisplayName = "M" .. i, Ready = false })
	end
	local s = PartyModel.state({ PartyId = "p", LeaderUserId = leader or 0, Members = members, SentInvites = {}, PendingInvites = {} }, 0)
	s.CanInvite = true
	return s
end
local function tagOf(b: any, uid: number): any
	for _, tag in b:Inspect().Tags do
		if tag.UserId == uid then
			return tag
		end
	end
	return nil
end
local function press(inst: Instance)
	UiFx.Button(inst :: any).Activated:Fire()
end
local function myPlatform(): string
	local UserInputService = game:GetService("UserInputService")
	return Binder.platform(game:GetService("GuiService"):IsTenFootInterface(), UserInputService.TouchEnabled, UserInputService.KeyboardEnabled)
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

	t.describe("pure rules", function()
		t.it("platform: a console (ten-foot), a phone / tablet (touch without a keyboard), else a PC", function()
			t.expect(Binder.platform(true, false, false)).toBe("Console")
			t.expect(Binder.platform(true, true, false)).toBe("Console")
			t.expect(Binder.platform(false, true, false)).toBe("Mobile")
			t.expect(Binder.platform(false, true, true)).toBe("PC")
			t.expect(Binder.platform(false, false, true)).toBe("PC")
		end)
		t.it("stateOf: D12 / D13 words from PartyModel.tag", function()
			local C = PartyModel.Copy
			t.expect(Binder.stateOf({ Where = "InGame" }, { Visible = false })).toBe("InMatch")
			t.expect(Binder.stateOf({ Where = "Match" }, { Visible = true, Text = C.InMatch })).toBe("InMatch")
			t.expect(Binder.stateOf({ Where = "Here" }, { Visible = false, Text = "" })).toBe("Hidden")
			t.expect(Binder.stateOf({ Where = "Here" }, { Visible = true, Text = C.Sent })).toBe("Sent")
			t.expect(Binder.stateOf({ Where = "Here" }, { Visible = true, Text = C.Joined })).toBe("Joined")
			t.expect(Binder.stateOf({ Where = "Here" }, { Visible = true, Text = C.Declined })).toBe("Declined")
			t.expect(Binder.stateOf({ Where = "Here" }, { Visible = true, Text = C.NoAnswer })).toBe("NoAnswer")
			t.expect(Binder.stateOf({ Where = "Elsewhere" }, { Visible = true, Text = C.ElsewherePC })).toBe("Invite")
		end)
		t.it("slots: you on top (D10), the others in order, the crown only from 2 players (D8)", function()
			local alone = Binder.slots(solo(), 0, "You")
			t.expect(alone[1].UserId).toBe(0)
			t.expect(alone[1].Crown).toBe(false)
			t.expect(alone[2]).toBe(false)
			local led = Binder.slots(party(3, -22), 0, "You")
			t.expect(led[1].UserId).toBe(0)
			t.expect(led[1].Crown).toBe(false)
			t.expect(led[2].UserId).toBe(-22)
			t.expect(led[2].Crown).toBe(true)
			t.expect(led[3].UserId).toBe(-23)
			t.expect(led[4]).toBe(false)
		end)
		t.it("touch (D18): a party column, two columns of cards inside the screen, the X at the right edge", function()
			for _, case in { { "Phone", 844, 390 }, { "Phone", 667, 375 }, { "Tablet", 1024, 768 }, { "Tablet", 1180, 820 } } do
				local g = Binder.touch(case[1], case[2], case[3])
				t.expect(g.Geo.Cols).toBe(2)
				t.expect(g.Party.cx - g.Party.w / 2 >= 0).toBe(true)
				t.expect(g.Party.cy + g.Party.h / 2 <= 1080.01).toBe(true)
				t.expect(g.Grid.cx + g.Grid.w / 2 <= g.W + 0.01).toBe(true)
				t.expect(g.Grid.cx - g.Grid.w / 2 >= g.Party.cx + g.Party.w / 2).toBe(true)
				local width = g.Geo.PadX * 2 + g.Geo.Cols * g.Geo.PitchX - (g.Geo.PitchX - g.Geo.CardW)
				t.expect(width <= g.Grid.w + 0.01).toBe(true)
				local x = g.Top.Kids.CloseBtn
				t.expect(math.abs(x.cx + x.w / 2 - g.Top.LocalW) < 0.01).toBe(true)
			end
		end)
	end)

	t.describe("the dispatcher", function()
		t.it("Version PartyInvite binds PartyInviteScreen; PartyUI binds PartyScreenV1; old fields read through", function()
			local src = template()
			if src ~= nil then
				t.expect(Dispatcher.binderFor(src)).toBe(Binder)
			end
			local old = partyUI()
			if old ~= nil then
				t.expect(Dispatcher.binderFor(old)).toBe(require(PC.PartyScreenV1))
			end
			t.expect(Dispatcher.Grid).toBe((require(PC.PartyScreenV1) :: any).Grid)
		end)
	end)

	t.describe("the screen", function()
		t.it("binds: FRIENDS first (D6), this client's platform reported once (D9), the status row bound (D4)", function()
			local w = world()
			if w == nil then return end
			local i = w.Binder:Inspect()
			t.expect(i.Design).toBe("PartyInvite")
			t.expect(i.Tab).toBe("Friends")
			t.expect(i.StatusBound).toBe(true)
			t.expect(w.Log.Reports).toEqual({ myPlatform() })
			w.Binder:Step(w.Now + 10)
			t.expect(#w.Log.Reports).toBe(1)
			w.Binder:Destroy()
		end)

		t.it("cards: INVITE here, IN A MATCH (no button) in InkShot elsewhere, ON ROBLOX + a Roblox invite off InkShot (D12, D13)", function()
			local w = world()
			if w == nil then return end
			local b = w.Binder
			local people = { person(-11, "Dar"), person(-12, "Amr", "InGame"), person(-13, "Hazu", "Elsewhere") }
			b:SetView(solo(), PartyModel.entries("Friends", people, solo(), ""))
			local here, inGame, elsewhere = tagOf(b, -11), tagOf(b, -12), tagOf(b, -13)
			t.expect(here.Tag).toBe("INVITE")
			t.expect(here.Action).toBe("Invite")
			t.expect(here.Where).toBeNil()
			t.expect(inGame.Tag).toBeNil()
			t.expect(inGame.Where).toBe("InMatch")
			t.expect(elsewhere.Tag).toBe("INVITE")
			t.expect(elsewhere.Action).toBe("GameInvite")
			t.expect(elsewhere.Where).toBe("OnRoblox")
			press(b.Cards[-11].Inst)
			press(b.Cards[-13].Inst)
			press(b.Cards[-12].Inst)
			t.expect(w.Log.Invite).toEqual({ -11 })
			t.expect(w.Log.GameInvite).toEqual({ -13 })
			b:Destroy()
		end)

		t.it("an invite: SENT with the 60 s line, DECLINED for 1.4 s then INVITE; NO ANSWER after it runs out (M4)", function()
			local w = world()
			if w == nil then return end
			local b = w.Binder
			b:SetView(solo(), { person(-11, "Dar"), person(-14, "Toff") })
			b:SetShown(true)
			w.Sent[-11] = { At = w.Now, ExpiresAt = w.Now + 60 }
			w.Now += 15
			b:Step(w.Now)
			local sent = tagOf(b, -11)
			t.expect(sent.Tag).toBe("SENT")
			t.expect(sent.Timer).toBe(true)
			t.expect(sent.Action).toBeNil()
			w.Sent[-11].Answer, w.Sent[-11].AnswerAt = "Declined", w.Now
			b:Step(w.Now + 0.1)
			t.expect(tagOf(b, -11).Tag).toBe("DECLINED")
			b:Step(w.Now + 1.5)
			t.expect(tagOf(b, -11).Tag).toBe("INVITE")
			w.Sent[-14] = { At = w.Now, ExpiresAt = w.Now + 60 }
			b:Step(w.Now + 60.2)
			t.expect(tagOf(b, -14).Tag).toBe("NO ANSWER")
			b:Step(w.Now + 62)
			t.expect(tagOf(b, -14).Tag).toBe("INVITE")
			b:Destroy()
		end)

		t.it("a full party or a search hides INVITE (hide until usable)", function()
			local w = world()
			if w == nil then return end
			local b = w.Binder
			b:SetView(party(4), { person(-11, "Dar") })
			t.expect(tagOf(b, -11).Tag).toBeNil()
			t.expect(tagOf(b, -11).State).toBe("Hidden")
			local searching = solo()
			searching.CanInvite = false
			b:SetView(searching, { person(-11, "Dar") })
			t.expect(tagOf(b, -11).Tag).toBeNil()
			b:SetView(solo(), { person(-11, "Dar") })
			t.expect(tagOf(b, -11).Tag).toBe("INVITE")
			b:Destroy()
		end)

		t.it("YOUR PARTY: you on top, empty slots shown, the crown only from 2 players, your platform's icon (D8-D11)", function()
			local w = world()
			if w == nil then return end
			local b = w.Binder
			b:SetView(solo(), {})
			b:SetShown(true)
			b:Step(w.Now)
			local s = b:Inspect().Slots
			t.expect(s[1].Empty).toBe(false)
			t.expect(s[1].Crown).toBe(false)
			t.expect(s[1].Device).toBe(myPlatform())
			for i = 2, 4 do
				t.expect(s[i].Empty).toBe(true)
				t.expect(s[i].Device).toBeNil()
			end
			b:SetView(party(3, -22), {})
			b:Step(w.Now)
			s = b:Inspect().Slots
			t.expect(s[1].UserId).toBe(0)
			t.expect(s[1].Crown).toBe(false)
			t.expect(s[2].UserId).toBe(-22)
			t.expect(s[2].Crown).toBe(true)
			t.expect(s[3].UserId).toBe(-23)
			t.expect(s[4].Empty).toBe(true)
			b:Destroy()
		end)

		t.it("member options: MAKE LEADER / REMOVE beside the slot for the leader only (D14)", function()
			local w = world()
			if w == nil then return end
			local b = w.Binder
			b:SetView(party(3, 0), {})
			press(w.Party.Member2)
			t.expect(b:Inspect().Options).toBe(2)
			press(w.Party.Options.MakeLeaderBtn)
			t.expect(w.Log.Promote).toEqual({ -22 })
			t.expect(b:Inspect().Options).toBeNil()
			press(w.Party.Member3)
			press(w.Party.Options.RemoveBtn)
			t.expect(w.Log.Kick).toEqual({ -23 })
			b:SetView(party(3, -22), {})
			press(w.Party.Member2)
			t.expect(b:Inspect().Options).toBeNil()
			b:Destroy()
		end)

		t.it("your card: LEAVE PARTY in a party (B closes it first), never alone (D14)", function()
			local w = world()
			if w == nil then return end
			local b = w.Binder
			b:SetView(solo(), {})
			press(w.Party.Member1)
			t.expect(b:Inspect().Leave).toBe(false)
			b:SetView(party(2, -22), {})
			press(w.Party.Member1)
			t.expect(b:Inspect().Leave).toBe(true)
			t.expect(b:HandleBack()).toBe(true)
			t.expect(b:Inspect().Leave).toBe(false)
			t.expect(b:HandleBack()).toBe(false)
			press(w.Party.Member1)
			press(w.Party.LeaveBtn)
			t.expect(w.Log.Leave).toBe(1)
			b:SetView(solo(), {})
			t.expect(b:Inspect().Leave).toBe(false)
			b:Destroy()
		end)

		t.it("an empty slot opens FRIENDS (D11); the tabs switch and refresh; the X is BACK (D22)", function()
			local w = world()
			if w == nil then return end
			local b = w.Binder
			local top = w.Gui.Screen.Board.TopRow
			press(top.Tabs.AllTab)
			t.expect(b:GetTab()).toBe("All")
			t.expect(w.Log.Changed).toBe(1)
			press(w.Party.Member4)
			t.expect(b:GetTab()).toBe("Friends")
			b:CycleTab(1)
			t.expect(b:GetTab()).toBe("All")
			press(top.CloseBtn)
			t.expect(w.Log.Back).toBe(1)
			b:Destroy()
		end)

		t.it("an empty list says why", function()
			local w = world()
			if w == nil then return end
			local b = w.Binder
			b:SetView(solo(), {})
			t.expect(b:Inspect().Empty).toBe(string.upper(PartyModel.Copy.EmptyFriends))
			b:SetTab("All")
			b:SetView(solo(), {})
			t.expect(b:Inspect().Empty).toBe(string.upper(PartyModel.Copy.EmptyAll))
			b:SetView(solo(), { person(-11, "Dar") })
			t.expect(b:Inspect().Empty).toBeNil()
			b:Destroy()
		end)

		t.it("devices: a phone gets the touch layout (2 columns, no status row), a pad the glyphs, a TV x0.92 (D4, D18, D19)", function()
			local w = world()
			if w == nil then return end
			local b = w.Binder
			w.Gui:SetAttribute("ForceDevice", "Touch")
			w.Gui:SetAttribute("PreviewSize", Vector2.new(844, 390))
			b:SetShown(true)
			local i = b:Inspect()
			t.expect(i.Layout).toBe("Phone")
			t.expect(i.Cols).toBe(2)
			t.expect(i.Status).toBe(false)
			t.expect(i.PadGlyphs).toBe(false)
			w.Gui:SetAttribute("ForceDevice", "Pad")
			w.Gui:SetAttribute("ForceTenFoot", true)
			w.Gui:SetAttribute("PreviewSize", Vector2.new(1920, 1080))
			b:Step(w.Now)
			i = b:Inspect()
			t.expect(i.Layout).toBe("TV")
			t.expect(i.Cols).toBe(3)
			t.expect(i.Status).toBe(true)
			t.expect(i.PadGlyphs).toBe(true)
			t.expect(w.Gui.Screen.Board.Size.X.Scale).toBeCloseTo((require(PC.PartyLayout) :: any).TvScale, 0.001)
			b:Destroy()
		end)

		t.it("Destroy lets go of every card and every piece it made", function()
			local w = world()
			if w == nil then return end
			local b = w.Binder
			local grid = w.Gui.Screen.Board.Grid
			local kids = #grid:GetChildren()
			b:SetView(solo(), { person(-11, "Dar"), person(-12, "Amr"), person(-13, "Hazu") })
			t.expect(#grid:GetChildren()).toBe(kids + 3)
			b:Destroy()
			t.expect(#grid:GetChildren()).toBe(kids)
			t.expect(#b.Connections).toBe(0)
			t.expect(w.Gui.Screen.Board.YourParty.Header.Divider:FindFirstChild("Reveal")).toBeNil()
		end)
	end)

	t.describe("the device report (D9)", function()
		t.it("RequestPartyAction takes Device with PC / Console / Mobile only", function()
			local schema = SocialSchemas.PartyAction
			for _, good in { { Action = "Device", Device = "PC" }, { Action = "Device", Device = "Console" }, { Action = "Device", Device = "Mobile" } } :: { any } do
				t.expect((schema(good))).toBe(true)
			end
			for _, bad in { { Action = "Device", Device = "Toaster" }, { Action = "Device", Device = 5 }, { Action = "Invite", Device = "pc" } } :: { any } do
				t.expect((schema(bad))).toBe(false)
			end
		end)
	end)
end
