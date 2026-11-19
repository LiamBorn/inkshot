--!strict
--[[
	PartyController.PartyInviteScreen — the binder of the new party screen (2026-11-17; Figma Splatoon UI › NewInkShot
	2292:3354; plan reference/party_invite_plan/PLAN.md, every ★ D1-D22; record reference/party_invite_plan/build/CHANGES.md).
	The template StarterGui.UI.PartyScreen with Version "PartyInvite" (built by build/code/template_party_invite.lua from the
	Figma import). PartyController.PartyScreen (the dispatcher) sends that gui here; any other gui to PartyScreenV1 (PartyUI).
	It keeps PartyScreenV1's contract, so the controller is unchanged:

	  PartyInviteScreen.bind(gui, actions) -> Binder
	      actions = { Invite(userId), GameInvite(userId), Kick(userId), Promote(userId), Leave(), Back(), Device() -> "PC" |
	                  "Touch" | "Pad", Now() -> number, Name(userId) -> string?, SentFor(userId) -> Sent?, Changed(),
	                  ReportDevice(platform)? (specs; live: RequestPartyAction { Action = "Device", Device }) }
	  binder:SetView(state, entries)   binder:SetTab(name) / :GetTab()   binder:GetQuery()   binder:CycleTab(dir)
	  binder:FocusSearch()   binder:HandleBack() -> boolean   binder:PlayIntro()   binder:Rest()   binder:Step(now)
	  binder:SetShown(shown)   binder:Inspect() -> table (Design = "PartyInvite")   binder:Destroy()

	The ★ picks it builds: D2 no ink (InkFx false); D4 the Server Status row (GameplayHUDNew's ServerStatus module) on PC and
	console, hidden on touch; D5 "Version <place version>"; D6 FRIENDS opens first; D7 your country; D8 the crown on the leader
	once the party has 2+; D9 device icons for everyone: PC / Console / Mobile (your own from this client; the others from their
	Player attribute "Device", which the server sets from each client's RequestPartyAction "Device" report); D10 you on top;
	D11 empty slots shown (hover "+", click = FRIENDS + SEARCH); D12 IN A MATCH / ON ROBLOX lines; D13 INVITE / SENT / JOINED! /
	DECLINED / NO ANSWER; D14 MAKE LEADER / REMOVE beside the slot, LEAVE PARTY beside your card; D15 no count pill; D16 no scroll
	bar; D18 touch = party column + two columns of cards; D19 pad glyphs + the hover look (no ring), first focus the first card;
	D21 square headshots; D22 the X everywhere (it is BACK).
	Motion (PLAN §5, every control <= 0.3 s): M1 the entrance after the open wipe, M2 card hover (grow + white outline), M3
	INVITE grows on hover / focus, M4 SENT / answers (colour 0.14 s, a squash, DECLINED shakes), M5 tabs (plate + label colours
	0.18 s, the new list rises in), M6 search (outline, placeholder, misses fade, the rest glide 0.22 s), M8 the X (grow, the rim
	brightens), M9 slots (grow, "+"), M11 options / LEAVE PARTY (slide out 0.2 s), M12 the A glyph on the focused card. The
	close is UiScreens' fade (ScreenPolicy Transition "Fade"). Not built: E6 (the joined face's flight into the slot) and the
	E3 sheen; the slot simply fills with a pop.
]]

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local UI = script.Parent.Parent.Parent.UI
local UiFx = require(UI.UiFx) :: any
local PartyModel = require(script.Parent.PartyModel) :: any
local PartyLayout = require(script.Parent.PartyLayout) :: any

local PartyInviteScreen = {}

PartyInviteScreen.Design = "PartyInvite"
PartyInviteScreen.Headshot = "rbxthumb://type=AvatarHeadShot&id=%d&w=150&h=150"
PartyInviteScreen.DW, PartyInviteScreen.DH = 1920, 1080
-- the card grid in the list mask's design px (Figma: cards 275.4 x 152.5, 290.9 / 166.55 apart, the mask 910 wide)
PartyInviteScreen.Grid = table.freeze({ W = 910, PadX = 21.3, PadY = 20.15, PitchX = 290.9, PitchY = 166.55, CardW = 275.4,
	CardH = 152.5, Cols = 3, Bottom = 40 })
PartyInviteScreen.Party = table.freeze({ W = 336.5, H = 630.4 }) -- YOUR PARTY in design px
PartyInviteScreen.TopRow = table.freeze({ W = 851.1, H = 86.7 })
PartyInviteScreen.ReportEvery = 5 -- s between two device checks (a report only when it changed)
-- D13 the INVITE button's looks (Figma Invite States 2320:40): rim, face, the label's outline, the word
local function rgb(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end
PartyInviteScreen.Looks = table.freeze({
	Invite = table.freeze({ Rim = rgb(62, 199, 253), Face = rgb(43, 157, 215), Stroke = rgb(11, 58, 102), Text = "INVITE" }),
	Sent = table.freeze({ Rim = rgb(169, 255, 182), Face = rgb(55, 201, 85), Stroke = rgb(13, 74, 29), Text = "SENT" }),
	Joined = table.freeze({ Rim = rgb(169, 255, 182), Face = rgb(55, 201, 85), Stroke = rgb(13, 74, 29), Text = "JOINED!" }),
	Declined = table.freeze({ Rim = rgb(255, 154, 171), Face = rgb(255, 61, 94), Stroke = rgb(107, 10, 30), Text = "DECLINED" }),
	NoAnswer = table.freeze({ Rim = rgb(195, 199, 207), Face = rgb(124, 130, 145), Stroke = rgb(44, 47, 56), Text = "NO ANSWER" }),
})
-- M5 the tabs: the selected one white (its PlateOn picture) with navy words, the other dark at 42 % (Plate) with white
-- words + their shadow; the two pictures cross-fade
PartyInviteScreen.Tabs = table.freeze({
	Selected = table.freeze({ On = true, Text = rgb(8, 11, 74), Shadow = false }),
	Idle = table.freeze({ On = false, Text = rgb(255, 255, 255), Shadow = true }),
})
PartyInviteScreen.CloseRim = table.freeze({ Rest = rgb(242, 27, 82), Hot = rgb(255, 79, 122) }) -- M8
-- D9 the three platforms and their icons
PartyInviteScreen.Platforms = table.freeze({ PC = "DevicePC", Console = "DeviceConsole", Mobile = "DevicePhone" })

-- this client's platform (D9): a console (ten-foot), a phone / tablet (touch, no keyboard), else a PC
function PartyInviteScreen.platform(tenFoot: boolean, touch: boolean, keyboard: boolean): string
	if tenFoot then
		return "Console"
	end
	if touch and not keyboard then
		return "Mobile"
	end
	return "PC"
end
local function myPlatform(): string
	return PartyInviteScreen.platform(GuiService:IsTenFootInterface(), UserInputService.TouchEnabled, UserInputService.KeyboardEnabled)
end

-- the button's look for a card (PartyModel.tag + where the player is): "Invite" | "Sent" | "Joined" | "Declined" | "NoAnswer"
-- | "InMatch" (D12: no button, the orange line) | "Hidden" (hide until usable: party full, you can't invite)
function PartyInviteScreen.stateOf(entry: any, tag: any): string
	if entry.Where == "InGame" or entry.Where == "Match" then
		return "InMatch"
	end
	if not tag.Visible then
		return "Hidden"
	end
	local copy = PartyModel.Copy
	if tag.Text == copy.Sent then
		return "Sent"
	elseif tag.Text == copy.Joined then
		return "Joined"
	elseif tag.Text == copy.Declined then
		return "Declined"
	elseif tag.Text == copy.NoAnswer then
		return "NoAnswer"
	end
	return "Invite"
end

-- the members in the four slots: you first (D10), then the others in the server's order; the crown only from 2 players (D8)
function PartyInviteScreen.slots(state: any, me: number, myName: string): { any }
	local mine, others = nil, {}
	for _, m in state.Members do
		if m.Me or m.UserId == me then
			mine = m
		else
			table.insert(others, m)
		end
	end
	local count = #state.Members
	local out = {}
	local you = mine or { UserId = me, Name = myName, Leader = true, Me = true }
	out[1] = { UserId = you.UserId, Name = you.Name, Leader = you.Leader == true, Me = true, Crown = count >= 2 and you.Leader == true }
	for i = 2, 4 do
		local m = others[i - 1]
		out[i] = if m ~= nil then { UserId = m.UserId, Name = m.Name, Leader = m.Leader == true, Me = false, Crown = count >= 2 and m.Leader == true } else false
	end
	return out
end

-- touch (D18): the sections' boxes in design px of a screen 1080 tall and `w` wide (w = 1080 x the screen's aspect)
function PartyInviteScreen.touch(kind: string, viewX: number, viewY: number): any
	local f = 1080 / math.max(viewY, 1)
	local W = 1080 * viewX / math.max(viewY, 1)
	local phone = kind == "Phone"
	local m = (if phone then 10 else 24) * f
	local topSafe = (if phone then 50 else 64) * f
	local P = PartyInviteScreen.Party
	local sP = math.min((1080 - topSafe - m) / P.H, if phone then 1.45 else 1.15)
	local party = { cx = m + P.W * sP / 2, cy = topSafe + P.H * sP / 2, w = P.W * sP, h = P.H * sP }
	local xL = m + P.W * sP + m
	local T = PartyInviteScreen.TopRow
	-- the top row runs from the grid's left edge to the screen's right margin: SEARCH and the tabs from the left, the X at
	-- the right edge (PLAN §6); SEARCH narrows first when the row is short
	local sT = if phone then 1.3 else 1.15
	local avail = W - m - xL
	local wl = avail / sT
	local sw = math.clamp(wl - (71 + 288 + 24 + 95.1), 200, 382.6)
	local top = { cx = xL + avail / 2, cy = m + T.H * sT / 2, w = avail, h = T.H * sT, LocalW = wl, Kids = {
		SearchBox = { cx = sw / 2, cy = 62.9, w = sw, h = 45.2 },
		Tabs = { cx = sw + 71 + 144, cy = 62.2, w = 288, h = 44.6 },
		CloseBtn = { cx = wl - 95.1 / 2, cy = 43.3, w = 95.1, h = 86.7 },
	} }
	local gy = m + T.H * sT + 6 * f
	local gw = W - m - xL
	local G = PartyInviteScreen.Grid
	local cols = 2
	local sC = gw / (2 * 10.65 + cols * G.PitchX - (G.PitchX - G.CardW))
	local grid = { cx = xL + gw / 2, cy = (gy + 1080) / 2, w = gw, h = 1080 - gy }
	local geo = { W = gw, PadX = 10.65 * sC, PadY = 14 * sC, PitchX = G.PitchX * sC, PitchY = G.PitchY * sC, CardW = G.CardW * sC,
		CardH = G.CardH * sC, Cols = cols, Bottom = 30 }
	return { W = W, Party = party, Top = top, Grid = grid, Geo = geo, Empty = { cx = grid.cx, cy = gy + 120 * f, w = math.min(gw * 0.9, 700 * 1.3), h = 30 * 1.3 } }
end

local OUT, IN = Enum.EasingDirection.Out, Enum.EasingDirection.In
local CUBIC, QUAD, BACK, LINEAR = Enum.EasingStyle.Cubic, Enum.EasingStyle.Quad, Enum.EasingStyle.Back, Enum.EasingStyle.Linear
local function tween(obj: Instance, seconds: number, style: Enum.EasingStyle, dir: Enum.EasingDirection, goal: { [string]: any }, delay: number?): Tween
	local t = TweenService:Create(obj, TweenInfo.new(seconds, style, dir, 0, false, delay or 0), goal)
	t:Play()
	return t
end

-- fadeTree: each descendant's own transparency x a group alpha (no CanvasGroups, so text stays crisp; PartyScreenV1's)
local FADE_PROPS = { "BackgroundTransparency", "ImageTransparency", "TextTransparency" }
local function fader(root: Instance): any
	local items = {}
	local function add(inst: Instance)
		if inst:IsA("GuiObject") then
			for _, prop in FADE_PROPS do
				local ok, v = pcall(function() return (inst :: any)[prop] end)
				if ok and type(v) == "number" then
					table.insert(items, { Inst = inst, Prop = prop, Rest = v })
				end
			end
		elseif inst:IsA("UIStroke") then
			table.insert(items, { Inst = inst, Prop = "Transparency", Rest = (inst :: UIStroke).Transparency })
		end
	end
	add(root)
	for _, d in root:GetDescendants() do
		add(d)
	end
	local value = Instance.new("NumberValue")
	value.Value = 1
	local fade = { Items = items, Value = value }
	value.Changed:Connect(function(a: number)
		for _, it in fade.Items do
			(it.Inst :: any)[it.Prop] = 1 - (1 - it.Rest) * a
		end
	end)
	return fade
end
local function refreshRest(f: any)
	for _, it in f.Items do
		if f.Value.Value >= 1 then
			it.Rest = (it.Inst :: any)[it.Prop]
		end
	end
end
local function setFade(f: any, a: number)
	f.Value.Value = a
end
local function pose(obj: GuiObject): UIScale
	local s = obj:FindFirstChild("Pose")
	if s == nil or not s:IsA("UIScale") then
		local made = Instance.new("UIScale")
		made.Name = "Pose"
		made.Parent = obj
		s = made
	end
	return s :: UIScale
end
local function pop(obj: GuiObject, from: number, seconds: number, delay: number?)
	local s = pose(obj)
	s.Scale = from
	tween(s, seconds, BACK, OUT, { Scale = 1 }, delay)
end

function PartyInviteScreen.bind(gui: ScreenGui, actions: any): any
	local self: any = { Gui = gui, Design = PartyInviteScreen.Design, Tab = "Friends", Query = "", Shown = false, Cards = {}, Order = {},
		Connections = {}, Created = {} }
	local function find(path: string): any
		local node: Instance? = gui
		for part in string.gmatch(path, "[^%.]+") do
			node = if node ~= nil then node:FindFirstChild(part) else nil
		end
		return node
	end
	local function need(path: string): any
		local node = find(path)
		assert(node ~= nil, "PartyInviteScreen: the template is missing " .. path)
		return node
	end
	local board = need("Screen.Board")
	local squares = find("Screen.Board.Squares")
	local statusRoot = find("Screen.Board.ServerStatus")
	local party = need("Screen.Board.YourParty")
	local header = find("Screen.Board.YourParty.Header")
	local divider = find("Screen.Board.YourParty.Header.Divider")
	local members = {}
	for i = 1, 4 do
		members[i] = need("Screen.Board.YourParty.Member" .. i)
	end
	local options = need("Screen.Board.YourParty.Options")
	local makeLeaderBtn, removeBtn = need("Screen.Board.YourParty.Options.MakeLeaderBtn"), need("Screen.Board.YourParty.Options.RemoveBtn")
	local leaveBtn = need("Screen.Board.YourParty.LeaveBtn")
	local topRow = need("Screen.Board.TopRow")
	local searchBox = need("Screen.Board.TopRow.SearchBox")
	local box: TextBox = need("Screen.Board.TopRow.SearchBox.Box")
	local placeholder = find("Screen.Board.TopRow.SearchBox.Placeholder")
	local searchFocus = find("Screen.Board.TopRow.SearchBox.SearchFocus")
	local clearBtn = find("Screen.Board.TopRow.SearchBox.ClearBtn")
	local tabs = { All = need("Screen.Board.TopRow.Tabs.AllTab"), Friends = need("Screen.Board.TopRow.Tabs.FriendsTab") }
	local closeBtn = need("Screen.Board.TopRow.CloseBtn")
	local tabsFrame = need("Screen.Board.TopRow.Tabs")
	local padGlyphs = find("Screen.Board.TopRow.PadGlyphs")
	local grid: ScrollingFrame = need("Screen.Board.Grid")
	local template = need("Screen.Board.Templates.Card")
	local empty = find("Screen.Board.EmptyList")
	local templates = find("Screen.Board.Templates")
	if templates ~= nil then
		templates.Visible = false
	end
	self.Template = template

	local function connect(sig: RBXScriptSignal, fn: (...any) -> ())
		table.insert(self.Connections, sig:Connect(fn))
	end
	-- D19: the hover look shows the focus, so the pad's ring is an invisible frame
	local noRing = Instance.new("Frame")
	noRing.Name = "NoRing"
	noRing.BackgroundTransparency = 1
	noRing.Size = UDim2.fromScale(1, 1)
	table.insert(self.Created, noRing)
	local function button(b: GuiButton, opts: any, fn: () -> (), into: { any }?): any
		local list = into or self.Connections
		local handle = UiFx.Button(b, opts)
		b.SelectionImageObject = noRing
		if handle ~= nil and handle.Activated ~= nil then
			table.insert(list, handle.Activated:Connect(fn))
		else
			table.insert(list, b.Activated:Connect(fn))
		end
		return handle
	end
	local function currentDevice(): string
		local forced = gui:GetAttribute("ForceDevice")
		return if type(forced) == "string" then forced else actions.Device()
	end
	local function headshot(userId: number): string
		return if userId > 0 then string.format(PartyInviteScreen.Headshot, userId) else ""
	end
	local function boardK(): number
		local y = board.AbsoluteSize.Y
		return if y > 1 then y / 1080 else 0
	end

	-- ------------------------------------------------------------------ the status row (D4, D5, D7)
	local introAt = -1e9
	local status: any = nil
	local country: string? = nil
	if statusRoot ~= nil then
		local okReq, ServerStatus = pcall(function()
			local controllers = script.Parent.Parent
			return require(controllers.UIController.MatchHud.Screens.GameplayHUDNew.ServerStatus) :: any
		end)
		if okReq and ServerStatus ~= nil then
			local okNew, made = pcall(ServerStatus.new, {
				Root = statusRoot,
				Motion = { Since = function(_m: any, _beat: string, now: number): number return now - introAt end },
				Country = function(): string? return country end,
				Live = actions.StatusLive ~= false,
			})
			if okNew then
				status = made
			end
		end
	end
	if RunService:IsClient() and RunService:IsRunning() and Players.LocalPlayer ~= nil then
		task.spawn(function()
			local ok, code = pcall(function()
				return game:GetService("LocalizationService"):GetCountryRegionForPlayerAsync(Players.LocalPlayer)
			end)
			if ok and type(code) == "string" then
				country = code
			end
		end)
	end

	-- ------------------------------------------------------------------ the device report (D9)
	local reported: string? = nil
	local reportedAt = -1e9
	local function report(now: number)
		local p = myPlatform()
		if p == reported then
			return
		end
		reported, reportedAt = p, now
		if type(actions.ReportDevice) == "function" then
			actions.ReportDevice(p)
		elseif RunService:IsClient() and RunService:IsRunning() then
			pcall(function()
				local Net = require(ReplicatedStorage.Shared.Networking.Net) :: any
				Net.Client.Fire("RequestPartyAction", { Action = "Device", Device = p })
			end)
		end
	end
	report(actions.Now())
	local function deviceOf(userId: number, me: boolean): string?
		if me then
			return myPlatform()
		end
		local p = Players:GetPlayerByUserId(userId)
		local d = if p ~= nil then p:GetAttribute("Device") else nil
		return if d == "PC" or d == "Console" or d == "Mobile" then d else nil
	end

	-- ------------------------------------------------------------------ tabs (M5)
	local tabLook: { [string]: any } = {}
	for name, tab in tabs do
		local label = tab:FindFirstChild("Label")
		tabLook[name] = { Plate = tab:FindFirstChild("Plate"), PlateOn = tab:FindFirstChild("PlateOn"),
			Text = if label then label:FindFirstChild("Text") else nil,
			Shadow = if label then label:FindFirstChild("Shadow") else nil }
	end
	local function paintTabs(seconds: number)
		for name, parts in tabLook do
			local look = if name == self.Tab then PartyInviteScreen.Tabs.Selected else PartyInviteScreen.Tabs.Idle
			for _, pair in { { parts.PlateOn, if look.On then 0 else 1 }, { parts.Plate, if look.On then 1 else 0 } } do
				local plate, goal = pair[1], pair[2]
				if plate ~= nil then
					if seconds > 0 then
						tween(plate, seconds, CUBIC, OUT, { ImageTransparency = goal })
					else
						plate.ImageTransparency = goal
					end
				end
			end
			if parts.Text ~= nil then
				if seconds > 0 then
					tween(parts.Text, seconds, LINEAR, OUT, { TextColor3 = look.Text })
				else
					parts.Text.TextColor3 = look.Text
				end
			end
			if parts.Shadow ~= nil then
				parts.Shadow.Visible = look.Shadow
			end
		end
	end
	paintTabs(0)

	-- ------------------------------------------------------------------ cards
	local function paintLook(card: any, stateName: string, animate: boolean)
		local look = PartyInviteScreen.Looks[stateName]
		if look == nil then
			return
		end
		local rim, face, label = card.Rim, card.Face, card.Label
		if animate then
			if rim then tween(rim, 0.14, QUAD, OUT, { ImageColor3 = look.Rim }) end
			if face then tween(face, 0.14, QUAD, OUT, { ImageColor3 = look.Face }) end
		else
			if rim then rim.ImageColor3 = look.Rim end
			if face then face.ImageColor3 = look.Face end
		end
		if label ~= nil then
			label.Text = look.Text
			local stroke = label:FindFirstChildOfClass("UIStroke")
			if stroke ~= nil then
				stroke.Color = look.Stroke
			end
		end
	end
	local function newCard(entry: any): any
		local inst = template:Clone()
		inst.Name = "Card_" .. tostring(entry.UserId)
		inst.Visible = true
		local invite = inst:FindFirstChild("InviteBtn")
		local card = { Inst = inst, UserId = entry.UserId, Entry = entry, Slot = -1, Fade = nil :: any, Connections = {},
			Invite = invite, Rim = if invite then invite:FindFirstChild("Rim") else nil,
			Face = if invite then invite:FindFirstChild("Face") else nil,
			Label = if invite then invite:FindFirstChild("Label") else nil,
			Timer = if invite then invite:FindFirstChild("Timer") else nil,
			Where = inst:FindFirstChild("WhereLines"), PadA = inst:FindFirstChild("PadA"),
			State = nil :: string?, Painted = nil :: any, Hot = false }
		if card.Timer ~= nil then
			card.TimerHome = { Position = card.Timer.Position, Size = card.Timer.Size }
		end
		if invite ~= nil then
			card.InviteHome = invite.Position
		end
		local name, user, avatar = inst:FindFirstChild("PlayerName"), inst:FindFirstChild("Username"), inst:FindFirstChild("Avatar")
		if name then name.Text = entry.DisplayName end
		if user then user.Text = "@" .. entry.Name end
		if avatar then avatar.Image = headshot(entry.UserId) end
		inst.Parent = grid
		local handle = button(inst, { HoverScale = 1.03, PressScale = 0.97, SelectionRing = false }, function()
			local action = card.Action
			if action == "Invite" then
				if card.Invite then
					local s = pose(card.Invite)
					s.Scale = 0.92
					tween(s, 0.1, QUAD, OUT, { Scale = 1.06 })
					tween(s, 0.1, QUAD, OUT, { Scale = 1 }, 0.1)
				end
				actions.Invite(card.UserId)
			elseif action == "GameInvite" then
				pop(inst, 0.97, 0.2)
				actions.GameInvite(card.UserId)
			end
		end, card.Connections)
		if handle ~= nil and handle.StateChanged ~= nil then
			table.insert(card.Connections, handle.StateChanged:Connect(function(visual: string)
				card.Hot = visual == "Hot" or visual == "Pressed"
				local active = card.State == "Invite"
				if card.Invite ~= nil and visual ~= "Pressed" then
					tween(pose(card.Invite), 0.1, QUAD, OUT, { Scale = if card.Hot and active then 1.06 else 1 }) -- M3
				end
				if card.PadA ~= nil then
					local want = card.Hot and active and currentDevice() == "Pad" -- M12
					if want and not card.PadA.Visible then
						card.PadA.Visible = true
						pop(card.PadA, 0.4, 0.18)
					elseif not want then
						card.PadA.Visible = false
					end
				end
			end))
		end
		card.Fade = fader(inst)
		return card
	end
	local function releaseCard(card: any)
		for _, c in card.Connections do
			c:Disconnect()
		end
		table.clear(card.Connections)
		if card.Fade ~= nil then
			card.Fade.Value:Destroy()
		end
		card.Inst:Destroy()
	end
	local function shake(card: any) -- E5
		local inv = card.Invite
		local home = card.InviteHome
		if inv == nil or home == nil then return end
		local k = boardK()
		for i, dx in { 5, -5, 4, -4, 2, 0 } do
			task.delay((i - 1) * 0.04, function()
				if inv.Parent ~= nil then
					tween(inv, 0.04, QUAD, OUT, { Position = home + UDim2.fromOffset(dx * k, 0) })
				end
			end)
		end
	end
	-- the button and the where line from PartyModel.tag; written only when something changed
	local function paintCard(card: any, now: number, device: string?)
		local sent = actions.SentFor(card.UserId)
		local dev = device or currentDevice()
		local full = self.State ~= nil and self.State.Full
		local canInvite = self.State == nil or self.State.CanInvite ~= false
		local entry = card.Entry
		local painted = card.Painted
		if sent == nil and painted ~= nil and painted.Where == entry.Where and painted.Full == full and painted.CanInvite == canInvite then
			return
		end
		local t = PartyModel.tag(entry, sent, now, dev, full, canInvite)
		card.Painted = if sent == nil then { Where = entry.Where, Full = full, CanInvite = canInvite } else nil
		card.Action = t.Action
		local stateName = PartyInviteScreen.stateOf(entry, t)
		local was = card.State
		if was ~= stateName then
			card.State = stateName
			local shown = PartyInviteScreen.Looks[stateName] ~= nil
			if card.Invite ~= nil then
				if shown and not card.Invite.Visible then
					card.Invite.Visible = true
					if was ~= nil and self.Shown then pop(card.Invite, 0.6, 0.24) end -- E7 a free slot brings it back
				elseif not shown then
					card.Invite.Visible = false
				end
			end
			if shown then
				paintLook(card, stateName, was ~= nil and self.Shown)
				if was ~= nil and self.Shown and card.Invite ~= nil then
					local s = pose(card.Invite)
					s.Scale = 0.92
					tween(s, 0.14, BACK, OUT, { Scale = if card.Hot and stateName == "Invite" then 1.06 else 1 }) -- M4
				end
				if stateName == "Declined" and self.Shown then shake(card) end
			end
			if card.Where ~= nil then
				local inMatch = stateName == "InMatch"
				local elsewhere = entry.Where == "Elsewhere"
				card.Where.Visible = inMatch or elsewhere
				local im, onr = card.Where:FindFirstChild("InMatch"), card.Where:FindFirstChild("OnRoblox")
				if im then im.Visible = inMatch end
				if onr then onr.Visible = elsewhere and not inMatch end
			end
			if card.PadA ~= nil and stateName ~= "Invite" then
				card.PadA.Visible = false
			end
		end
		local timer = card.Timer
		if timer ~= nil and card.TimerHome ~= nil then
			local timed = stateName == "Sent" and t.Timer ~= nil
			if timer.Visible ~= timed then
				timer.Visible = timed
			end
			if timed then
				local h = card.TimerHome
				local w = h.Size.X.Scale * t.Timer
				local left = h.Position.X.Scale - h.Size.X.Scale / 2
				timer.Size = UDim2.fromScale(w, h.Size.Y.Scale)
				timer.Position = UDim2.fromScale(left + w / 2, h.Position.Y.Scale)
			end
		end
	end

	-- the grid: the list mask's own pixels (a ScrollingFrame's Scale children follow its canvas, so cards are placed in px)
	local geo: any = table.clone(PartyInviteScreen.Grid)
	local layoutKind = "Board"
	local function unit(): number
		local w = grid.AbsoluteSize.X
		return if w > 1 then w / geo.W else 0
	end
	local function slotPos(i: number, k: number): UDim2
		local G = geo
		local col, row = (i - 1) % G.Cols, math.floor((i - 1) / G.Cols)
		return UDim2.fromOffset((G.PadX + col * G.PitchX + G.CardW / 2) * k, (G.PadY + row * G.PitchY + G.CardH / 2) * k)
	end
	local function layout(animate: boolean)
		local k = unit()
		if k <= 0 then return end
		local G = geo
		for i, card in self.Order do
			local inst = card.Inst
			inst.Size = UDim2.fromOffset(G.CardW * k, G.CardH * k)
			local goal = slotPos(i, k)
			if animate and card.Slot > 0 and card.Slot ~= i then
				tween(inst, 0.22, CUBIC, OUT, { Position = goal }, math.min(i - 1, 8) * 0.025) -- M6: glide to the new place
			else
				inst.Position = goal
			end
			card.Slot = i
		end
		local rows = math.ceil(#self.Order / G.Cols)
		local height = if rows > 0 then (G.PadY + rows * G.PitchY - (G.PitchY - G.CardH) + G.Bottom) * k else 0
		grid.CanvasSize = UDim2.fromOffset(0, height)
		self.CanvasH = height
		self.LaidK = k
	end

	-- ------------------------------------------------------------------ YOUR PARTY (D8-D11, D14, M9, M11)
	local slotParts = {}
	for i, m in members do
		local devices = {}
		for p, n in PartyInviteScreen.Platforms do
			devices[p] = m:FindFirstChild(n)
		end
		local name = m:FindFirstChild("PlayerName")
		slotParts[i] = { Btn = m, Empty = m:FindFirstChild("Empty"), Plate = m:FindFirstChild("Plate"), Avatar = m:FindFirstChild("Avatar"),
			Name = name, User = m:FindFirstChild("Username"), Crown = m:FindFirstChild("Crown"), Plus = m:FindFirstChild("Plus"),
			Devices = devices, Member = nil :: any, Hot = false, DeviceKey = "",
			NameLeft = if name then name.Position.X.Scale - name.Size.X.Scale / 2 else 0,
			NameW = if name then name.Size.X.Scale else 0 }
	end
	local optionsOpen: number? = nil
	local optionsHome = options.Position
	local function showOptions(index: number?)
		if index ~= nil and index ~= optionsOpen then
			local m = members[index]
			options.Position = UDim2.new(optionsHome.X.Scale, optionsHome.X.Offset, m.Position.Y.Scale, 0)
			options.Visible = true
			local k = boardK()
			for n, b in { makeLeaderBtn, removeBtn } do -- M11: they slide out beside the slot
				local rest = b.Position
				b.Position = rest + UDim2.fromOffset(-24 * k, 0)
				tween(b, 0.2, CUBIC, OUT, { Position = rest }, (n - 1) * 0.04)
				pop(b, 0.9, 0.2, (n - 1) * 0.04)
			end
		elseif index == nil then
			options.Visible = false
		end
		optionsOpen = index
	end
	local function showLeave(want: boolean)
		if want and not leaveBtn.Visible then
			leaveBtn.Visible = true
			pop(leaveBtn, 0.6, 0.2)
		elseif not want then
			leaveBtn.Visible = false
		end
	end
	local function fillSlot(i: number, mem: any)
		local s = slotParts[i]
		local was = s.Member
		s.Member = mem or nil
		local filled = mem ~= nil and mem ~= false
		if s.Empty then s.Empty.Visible = not filled end
		for _, part in { s.Plate, s.Avatar, s.Name, s.User } do
			part.Visible = filled
		end
		if s.Plus then s.Plus.Visible = not filled and s.Hot end
		if not filled then
			if s.Crown then s.Crown.Visible = false end
			for _, d in s.Devices do d.Visible = false end
			s.DeviceKey = ""
			return
		end
		if s.Name then s.Name.Text = mem.Name end
		if s.User then s.User.Text = "@" .. (actions.Name(mem.UserId) or mem.Name) end
		if s.Avatar then s.Avatar.Image = headshot(mem.UserId) end
		if s.Crown then
			local had = s.Crown.Visible
			s.Crown.Visible = mem.Crown
			if mem.Crown and not had and self.Shown then pop(s.Crown, 0, 0.25) end
		end
		if (was == nil or was == false or was.UserId ~= mem.UserId) and self.Shown and i > 1 then
			pop(s.Btn, 0.9, 0.25) -- the slot fills (E6, without the flight)
		end
	end
	-- the device icon right after the name (its words decide where), one icon per platform (D9)
	local function placeDevice(i: number)
		local s = slotParts[i]
		local mem = s.Member
		local platform = if mem then deviceOf(mem.UserId, mem.Me) else nil
		-- (the name's measured width too: Luckiest Guy loads after the first layout, live 2026-11-17)
		local key = tostring(platform) .. "|" .. (if s.Name then s.Name.Text .. "|" .. tostring(s.Name.TextBounds) else "") .. "|"
			.. tostring(s.Btn.AbsoluteSize)
		if key == s.DeviceKey then
			return
		end
		local slotW = s.Btn.AbsoluteSize.X
		for p, d in s.Devices do
			d.Visible = p == platform
		end
		local icon = if platform then s.Devices[platform] else nil
		if icon == nil or s.Name == nil or slotW <= 1 then
			s.DeviceKey = if slotW > 1 then key else ""
			return
		end
		s.DeviceKey = key
		local textW = math.min(s.Name.TextBounds.X, s.Name.AbsoluteSize.X) / slotW
		local x = s.NameLeft + textW + 6 / 335.6 + icon.Size.X.Scale / 2
		icon.Position = UDim2.fromScale(math.min(x, 1 - icon.Size.X.Scale / 2), icon.Position.Y.Scale)
	end
	for i, s in slotParts do
		local handle = button(s.Btn, { HoverScale = 1.03, PressScale = 0.97, SelectionRing = false }, function()
			local st = self.State
			local mem = s.Member
			if i == 1 then -- your card: LEAVE PARTY in a party of 2+ (D14)
				showOptions(nil)
				showLeave(st ~= nil and st.InParty == true and not leaveBtn.Visible)
				return
			end
			showLeave(false)
			if not mem then -- an empty slot: FRIENDS with SEARCH focused (D11)
				showOptions(nil)
				self:SetTab("Friends")
				self:FocusSearch()
				return
			end
			if st == nil or not st.IsLeader or st.Searching then
				showOptions(nil)
				return
			end
			showOptions(if optionsOpen == i then nil else i)
		end)
		if handle ~= nil and handle.StateChanged ~= nil then
			connect(handle.StateChanged, function(visual: string)
				s.Hot = visual == "Hot" or visual == "Pressed"
				local wantPlus = s.Hot and not s.Member and s.Plus ~= nil
				if s.Plus ~= nil then
					if wantPlus and not s.Plus.Visible then
						s.Plus.Visible = true
						pop(s.Plus, 0.7, 0.2) -- M9
					elseif not wantPlus then
						s.Plus.Visible = false
					end
				end
			end)
		end
	end
	button(makeLeaderBtn, { SelectionRing = false }, function()
		local i = optionsOpen
		local mem = if i then slotParts[i].Member else nil
		showOptions(nil)
		if mem then actions.Promote(mem.UserId) end
	end)
	button(removeBtn, { SelectionRing = false }, function()
		local i = optionsOpen
		local mem = if i then slotParts[i].Member else nil
		showOptions(nil)
		if mem then actions.Kick(mem.UserId) end
	end)
	button(leaveBtn, { SelectionRing = false }, function()
		showLeave(false)
		actions.Leave()
	end)
	local closeHandle = button(closeBtn, { HoverScale = 1.08, PressScale = 0.92, SelectionRing = false }, function()
		actions.Back()
	end)
	local closeRim = closeBtn:FindFirstChild("Rim")
	if closeHandle ~= nil and closeHandle.StateChanged ~= nil and closeRim ~= nil then
		connect(closeHandle.StateChanged, function(visual: string)
			local hot = visual == "Hot" or visual == "Pressed"
			tween(closeRim, 0.1, QUAD, OUT, { ImageColor3 = if hot then PartyInviteScreen.CloseRim.Hot else PartyInviteScreen.CloseRim.Rest })
		end)
	end
	for name, tab in tabs do
		button(tab, { HoverScale = 1.05, PressScale = 0.94, SelectionRing = false }, function()
			self:SetTab(name)
		end)
	end

	-- ------------------------------------------------------------------ search (M6)
	local phText = if placeholder then placeholder:FindFirstChild("Text") else nil
	local phShadow = if placeholder then placeholder:FindFirstChild("Shadow") else nil
	local function paintSearch()
		local focused = box:IsFocused()
		local typed = box.Text ~= ""
		if searchFocus ~= nil then searchFocus.Visible = focused end
		if placeholder ~= nil then placeholder.Visible = not typed end
		if phText ~= nil then phText.TextTransparency = if focused then 0.6 else 0 end
		if phShadow ~= nil then phShadow.Visible = not focused end
		if clearBtn ~= nil then
			if typed and not clearBtn.Visible then
				clearBtn.Visible = true
				pop(clearBtn, 0, 0.2)
			elseif not typed then
				clearBtn.Visible = false
			end
		end
	end
	connect(box:GetPropertyChangedSignal("Text"), function()
		self.Query = box.Text
		paintSearch()
		if actions.Changed then actions.Changed() end
	end)
	connect(box.Focused, paintSearch)
	connect(box.FocusLost, paintSearch)
	if clearBtn ~= nil and clearBtn:IsA("GuiButton") then
		button(clearBtn, { SelectionRing = false }, function()
			box.Text = ""
		end)
	end
	paintSearch()

	-- ------------------------------------------------------------------ devices and layouts (PLAN §6)
	local groups = {} -- M1's parts (filled below)
	local ar = board:FindFirstChildOfClass("UIAspectRatioConstraint")
	local home: { [Instance]: { Position: UDim2, Size: UDim2 } } = {}
	for _, inst in { party, topRow, grid, empty, squares, statusRoot, searchBox, tabsFrame, closeBtn } do
		if inst ~= nil then
			home[inst] = { Position = inst.Position, Size = inst.Size }
		end
	end
	local laidView, laidDevice, laidTen = Vector2.zero, "", false
	local function viewSize(): Vector2
		local p = gui:GetAttribute("PreviewSize")
		return if typeof(p) == "Vector2" then p else gui.AbsoluteSize
	end
	local function tenFoot(): boolean
		local forced = gui:GetAttribute("ForceTenFoot")
		if type(forced) == "boolean" then return forced end
		return GuiService:IsTenFootInterface()
	end
	local function rectOn(inst: any, r: any, W: number)
		if inst == nil or r == nil then return end
		inst.Position = UDim2.fromScale(r.cx / W, r.cy / 1080)
		inst.Size = UDim2.fromScale(r.w / W, r.h / 1080)
	end
	local function applyLayout()
		local view = viewSize()
		local device, ten = currentDevice(), tenFoot()
		if view.X < 2 or view.Y < 2 then return end
		laidView, laidDevice, laidTen = view, device, ten
		local kind = PartyLayout.kind(device, view.Y, ten)
		local preview = typeof(gui:GetAttribute("PreviewSize")) == "Vector2"
		layoutKind = kind
		if kind == "Phone" or kind == "Tablet" then
			if ar then ar.Parent = nil end
			board.Size = if preview then UDim2.fromOffset(view.X, view.Y) else UDim2.fromScale(1, 1)
			local g = PartyInviteScreen.touch(kind, view.X, view.Y)
			rectOn(party, g.Party, g.W)
			rectOn(topRow, g.Top, g.W)
			rectOn(grid, g.Grid, g.W)
			rectOn(empty, g.Empty, g.W)
			for kid, r in g.Top.Kids do
				local inst = topRow:FindFirstChild(kid)
				if inst ~= nil then
					inst.Position = UDim2.fromScale(r.cx / g.Top.LocalW, r.cy / PartyInviteScreen.TopRow.H)
					inst.Size = UDim2.fromScale(r.w / g.Top.LocalW, r.h / PartyInviteScreen.TopRow.H)
				end
			end
			if squares ~= nil then
				local L = tonumber(squares:GetAttribute("DesignL")) or 4400
				local cx = (tonumber(squares:GetAttribute("DesignCX")) or 960) + (g.W - 1920) / 2
				local cy = tonumber(squares:GetAttribute("DesignCY")) or 540
				squares.Position = UDim2.fromScale(cx / g.W, cy / 1080)
				squares.Size = UDim2.fromScale(L / g.W, L / 1080)
			end
			geo = g.Geo
		else
			if ar then ar.Parent = board end
			board.Size = if kind == "TV" then UDim2.fromScale(PartyLayout.TvScale, PartyLayout.TvScale) else UDim2.fromScale(1, 1)
			for inst, h in home do
				inst.Position, inst.Size = h.Position, h.Size
			end
			geo = table.clone(PartyInviteScreen.Grid)
		end
		if statusRoot ~= nil then
			statusRoot.Visible = kind ~= "Phone" and kind ~= "Tablet" -- D4
		end
		if padGlyphs ~= nil then
			padGlyphs.Visible = device == "Pad" and kind ~= "Phone" and kind ~= "Tablet"
		end
		for i in slotParts do
			slotParts[i].DeviceKey = ""
		end
		for _, g in groups do -- the entrance slides to the parts' places in this layout
			if g.Inst == searchBox or g.Inst == closeBtn then
				g.Home = g.Inst.Position
			end
		end
		self.LaidK = 0 -- the cards re-place at the next layout
		layout(false)
	end

	-- pad (D19): the grid's rows for the D-pad; the first card takes the focus
	local function linkPad()
		if currentDevice() ~= "Pad" then return end
		local rows: { { GuiObject } } = {}
		for i, card in self.Order do
			local r = math.floor((i - 1) / geo.Cols) + 1
			rows[r] = rows[r] or {}
			table.insert(rows[r], card.Inst)
		end
		if #rows > 0 then UiFx.LinkGrid(rows) end
	end
	local function ensureFocus()
		if not self.Shown or currentDevice() ~= "Pad" then return end
		if self.WantFocus or GuiService.SelectedObject == nil then
			local first = self.Order[1]
			UiFx.Select(if first ~= nil then first.Inst else closeBtn)
			if first ~= nil and GuiService.SelectedObject == first.Inst then self.WantFocus = false end
		end
	end

	-- ------------------------------------------------------------------ the view
	function self:SetView(state: any, entries: { any })
		self.State = state
		local now = actions.Now()
		local me = if Players.LocalPlayer then Players.LocalPlayer.UserId else 0
		local myName = if Players.LocalPlayer then Players.LocalPlayer.DisplayName else "You"
		local slots = PartyInviteScreen.slots(state, me, myName)
		for i = 1, 4 do
			fillSlot(i, slots[i])
		end
		if optionsOpen ~= nil and (not slotParts[optionsOpen].Member or not state.IsLeader or state.Searching) then
			showOptions(nil)
		end
		if leaveBtn.Visible and not state.InParty then
			showLeave(false)
		end
		-- cards: reuse by user id; leavers fade, newcomers fade in, the rest glide (M6)
		local keep: { [number]: boolean } = {}
		local order = {}
		for _, e in entries do
			keep[e.UserId] = true
			local card = self.Cards[e.UserId]
			if card == nil then
				card = newCard(e)
				self.Cards[e.UserId] = card
				if self.Shown and not self.Cascade then
					setFade(card.Fade, 0)
					tween(card.Fade.Value, 0.14, LINEAR, OUT, { Value = 1 }, 0.06)
				end
			end
			if card.Entry.Where ~= e.Where then card.Painted = nil end
			card.Entry = e
			table.insert(order, card)
		end
		for uid, card in self.Cards do
			if not keep[uid] then
				self.Cards[uid] = nil
				tween(pose(card.Inst), 0.12, QUAD, IN, { Scale = 0.9 })
				tween(card.Fade.Value, 0.12, QUAD, IN, { Value = 0 })
				task.delay(0.14, releaseCard, card)
			end
		end
		self.Order = order
		layout(self.Shown)
		local device = currentDevice()
		for _, card in order do
			paintCard(card, now, device)
		end
		linkPad()
		ensureFocus()
		if empty ~= nil then
			local none = #order == 0
			empty.Visible = none
			if none then
				local text = if self.Query ~= "" then string.format(PartyModel.Copy.NoMatch, self.Query)
					elseif self.Tab == "Friends" then PartyModel.Copy.EmptyFriends else PartyModel.Copy.EmptyAll
				empty.Text = string.upper(text)
			end
		end
	end

	function self:SetTab(name: string)
		if name ~= "Friends" and name ~= "All" then return end
		if self.Tab == name then return end
		self.Tab = name
		paintTabs(0.18)
		pop(tabs[name], 0.94, 0.16)
		-- M5: the old list fades at once (the controller's next SetView brings the new one, rising in)
		for uid, card in self.Cards do
			self.Cards[uid] = nil
			tween(card.Fade.Value, 0.1, QUAD, IN, { Value = 0 })
			task.delay(0.11, releaseCard, card)
		end
		self.Order = {}
		grid.CanvasPosition = Vector2.zero
		self.Cascade = true
		self.WantFocus = true
		if actions.Changed then actions.Changed() end
	end
	function self:GetTab(): string return self.Tab end
	function self:GetQuery(): string return self.Query end
	function self:CycleTab(_dir: number)
		self:SetTab(if self.Tab == "Friends" then "All" else "Friends")
	end
	function self:FocusSearch()
		box:CaptureFocus()
	end
	function self:HandleBack(): boolean
		if optionsOpen ~= nil then
			showOptions(nil)
			return true
		end
		if leaveBtn.Visible then
			showLeave(false)
			return true
		end
		if box:IsFocused() then
			box:ReleaseFocus()
			return true
		end
		return false
	end

	-- M1: the entrance once the screen is in view (times after the wipe's reveal)
	local function group(inst: GuiObject?, dx: number, dy: number, delay: number, seconds: number, popFrom: number?)
		if inst == nil then return end
		table.insert(groups, { Inst = inst, Fade = fader(inst), Home = inst.Position, Dx = dx, Dy = dy, Delay = delay, Seconds = seconds, Pop = popFrom })
	end
	group(header, 0, -14, 0.05, 0.15)
	group(members[1], -40, 0, 0.08, 0.24)
	for i = 2, 4 do group(members[i], 0, 16, 0.15 + 0.05 * (i - 2), 0.22) end
	group(searchBox, 0, -16, 0.06, 0.2)
	group(tabs.All, 0, 0, 0.1, 0.2, 0.8)
	group(tabs.Friends, 0, 0, 0.14, 0.2, 0.8)
	group(closeBtn, 0, 0, 0.12, 0.18, 0.6)
	local dividerReveal: UIGradient? = nil
	if divider ~= nil then
		local g = Instance.new("UIGradient")
		g.Name = "Reveal"
		g.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.5, 0),
			NumberSequenceKeypoint.new(0.501, 1), NumberSequenceKeypoint.new(1, 1) })
		g.Offset = Vector2.new(0.5, 0)
		g.Parent = divider
		table.insert(self.Created, g)
		dividerReveal = g
	end

	function self:Rest()
		for _, g in groups do
			if g.Home ~= nil then g.Inst.Position = g.Home end
			setFade(g.Fade, 1)
			pose(g.Inst).Scale = 1
		end
		for _, card in self.Order do setFade(card.Fade, 1) end
		if dividerReveal then dividerReveal.Offset = Vector2.new(0.5, 0) end
		if squares then squares.ImageTransparency = 0 end
	end
	function self:PlayIntro()
		introAt = actions.Now()
		local k = boardK()
		for _, g in groups do
			refreshRest(g.Fade)
			g.Inst.Position = g.Home + UDim2.fromOffset(g.Dx * k, g.Dy * k)
			setFade(g.Fade, 0)
			tween(g.Fade.Value, math.min(g.Seconds, 0.16), LINEAR, OUT, { Value = 1 }, g.Delay)
			tween(g.Inst, g.Seconds, CUBIC, OUT, { Position = g.Home }, g.Delay)
			if g.Pop ~= nil then
				pop(g.Inst, g.Pop, g.Seconds, g.Delay)
			end
		end
		local av = slotParts[1].Avatar
		if av ~= nil then pop(av, 0.85, 0.22, 0.18) end
		if dividerReveal then
			dividerReveal.Offset = Vector2.new(-0.5, 0)
			tween(dividerReveal, 0.25, QUAD, OUT, { Offset = Vector2.new(0.5, 0) }, 0.09)
		end
		if squares then -- E2
			squares.ImageTransparency = 1
			tween(squares, 0.36, CUBIC, OUT, { ImageTransparency = 0 }, 0.05)
		end
		local ck = unit()
		for i, card in self.Order do
			local G = geo
			local row, col = math.floor((i - 1) / G.Cols), (i - 1) % G.Cols
			local d = 0.14 + math.min(row, 5) * 0.045 + col * 0.03
			local rest = slotPos(i, ck)
			card.Inst.Position = rest + UDim2.fromOffset(0, 30 * ck)
			setFade(card.Fade, 0)
			tween(card.Fade.Value, 0.14, LINEAR, OUT, { Value = 1 }, d)
			tween(card.Inst, 0.24, CUBIC, OUT, { Position = rest }, d)
			local av2 = card.Inst:FindFirstChild("Avatar")
			if av2 then pop(av2, 0.85, 0.2, d + 0.08) end
			if card.Invite ~= nil and card.InviteHome ~= nil then
				card.Invite.Position = card.InviteHome + UDim2.fromOffset(18 * ck, 0)
				tween(card.Invite, 0.2, CUBIC, OUT, { Position = card.InviteHome }, d + 0.1)
			end
		end
	end

	-- every frame while shown: layouts, the device icons, the buttons' timers, the status row
	local lastNow: number? = nil
	function self:Step(now: number)
		local dt = if lastNow ~= nil then math.clamp(now - lastNow, 0, 0.25) else 0
		lastNow = now
		if now - reportedAt >= PartyInviteScreen.ReportEvery then
			reportedAt = now
			report(now)
		end
		if not self.Shown then return end
		local device = currentDevice()
		if viewSize() ~= laidView or device ~= laidDevice or tenFoot() ~= laidTen then
			applyLayout()
		end
		local k = unit()
		if k > 0 and math.abs(k - (self.LaidK or 0)) > 1e-4 then
			layout(false)
		end
		for _, card in self.Order do
			paintCard(card, now, device)
		end
		for i in slotParts do
			placeDevice(i)
		end
		if self.WantFocus then ensureFocus() end
		if self.Cascade then -- M5: the new list rises in
			self.Cascade = false
			local ck = unit()
			for i, card in self.Order do
				local d = 0.11 + math.min(i - 1, 8) * 0.025
				setFade(card.Fade, 0)
				tween(card.Fade.Value, 0.12, LINEAR, OUT, { Value = 1 }, d)
				local rest = slotPos(i, ck)
				card.Inst.Position = rest + UDim2.fromOffset(0, 18 * ck)
				tween(card.Inst, 0.18, CUBIC, OUT, { Position = rest }, d)
				local av = card.Inst:FindFirstChild("Avatar")
				if av then pop(av, 0.9, 0.18, d) end
			end
		end
		if status ~= nil and statusRoot ~= nil and statusRoot.Visible then
			status:Step({ Now = now, Dt = dt, Device = device })
		end
	end
	function self:SetShown(shown: boolean)
		self.Shown = shown
		if shown then
			applyLayout()
			self.WantFocus = true
		else
			showOptions(nil)
			showLeave(false)
			if box:IsFocused() then box:ReleaseFocus() end
		end
	end
	function self:Inspect(): { [string]: any }
		local tags = {}
		for _, card in self.Order do
			local inv = card.Invite
			local label = card.Label
			local where = nil
			if card.Where ~= nil and card.Where.Visible then
				local im = card.Where:FindFirstChild("InMatch")
				where = if im and im.Visible then "InMatch" else "OnRoblox"
			end
			table.insert(tags, { UserId = card.UserId, Tag = if inv and inv.Visible and label then label.Text else nil, Action = card.Action,
				State = card.State, Where = where, Timer = card.Timer ~= nil and card.Timer.Visible })
		end
		local slots, users = {}, {}
		for i, s in slotParts do
			local mem = s.Member
			users[i] = if mem then mem.UserId else nil
			local dev = nil
			for p, d in s.Devices do
				if d.Visible then dev = p end
			end
			slots[i] = { UserId = if mem then mem.UserId else nil, Name = if mem and s.Name then s.Name.Text else nil, Device = dev,
				Crown = s.Crown ~= nil and s.Crown.Visible, Empty = not mem }
		end
		return { Design = PartyInviteScreen.Design, Tab = self.Tab, Query = self.Query, Shown = self.Shown, Cards = #self.Order, Tags = tags,
			Members = users, Slots = slots, Leave = leaveBtn.Visible, Options = optionsOpen, Layout = layoutKind, Cols = geo.Cols,
			Status = statusRoot ~= nil and statusRoot.Visible, StatusBound = status ~= nil, Platform = myPlatform(), Reported = reported,
			PadGlyphs = padGlyphs ~= nil and padGlyphs.Visible, Empty = if empty and empty.Visible then empty.Text else nil }
	end
	function self:Destroy()
		for _, c in self.Connections do c:Disconnect() end
		for _, card in self.Cards do releaseCard(card) end
		for _, inst in self.Created do inst:Destroy() end
		for _, g in groups do g.Fade.Value:Destroy() end
		self.Connections, self.Created, self.Cards, self.Order = {}, {}, {}, {}
	end
	applyLayout()
	return self
end

return PartyInviteScreen
