--!strict
--[[
	PartyController.PartyRow — your party in the lobby's row next to PLAY (2026-11-08, reference/party_ui/PLAN.md M14,
	D15; your 11-02 rule: the row is the party only). LobbyScreen.Screen.Party holds Me (your headshot) and InviteBtn
	(the "+"). This adds a square per other member (a clone of Me, the member's headshot), moves the "+" after the last
	head (HudPolished only resizes it, never moves it) and hides it at 4/4 (hide until usable). The leader's square wears
	the crown once the party has 2+. A tap on any head opens the party (the "+" does too, through HudPolished).
	Motion: a new head pops UIScale 0 -> 1 (0.28 s Back Out), the "+" glides 0.2 s Cubic Out, a leaving head shrinks
	0.16 s Cubic In, the crown pops 0.25 s Back Out.

	  PartyRow.new(env) -> Row      env = { Lobby: () -> ScreenGui?, Open: () -> () }
	  row:Set(members)              members = PartyModel.State.Members (leader first; you first in the row)
	  row:Inspect()   row:Destroy()
]]

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")

local PartyRow = {}

PartyRow.Headshot = "rbxthumb://type=AvatarHeadShot&id=%d&w=150&h=150"
PartyRow.Crown = "rbxassetid://132326869194996"
PartyRow.CrownColor = Color3.fromRGB(255, 210, 31)
PartyRow.MaxHeads = 4

local function tween(obj: Instance, seconds: number, style: Enum.EasingStyle, dir: Enum.EasingDirection, goal: { [string]: any }, delay: number?)
	local t = TweenService:Create(obj, TweenInfo.new(seconds, style, dir, 0, false, delay or 0), goal)
	t:Play()
	return t
end

function PartyRow.new(env: any): any
	local self: any = { Env = env, Heads = {}, Bound = nil }

	local function hit(square: GuiObject)
		if square:FindFirstChild("PartyHit") then return end
		local b = Instance.new("TextButton")
		b.Name = "PartyHit"
		b.Text = ""
		b.BackgroundTransparency = 1
		b.AnchorPoint = Vector2.new(0.5, 0.5)
		b.Position = UDim2.fromScale(0.5, 0.5)
		b.Size = UDim2.fromScale(1, 1)
		b.ZIndex = square.ZIndex + 5
		b:SetAttribute("LobbyRuntime", true)
		b.Parent = square
		b.Activated:Connect(function()
			env.Open()
		end)
	end
	local function crownOn(square: GuiObject): ImageLabel
		local c = square:FindFirstChild("PartyCrown") :: ImageLabel?
		if c == nil then
			local made = Instance.new("ImageLabel")
			made.Name = "PartyCrown"
			made.BackgroundTransparency = 1
			made.Image = PartyRow.Crown
			made.ImageColor3 = PartyRow.CrownColor
			made.AnchorPoint = Vector2.new(0.5, 0.5)
			made.Position = UDim2.fromScale(0.86, -0.02)
			made.Size = UDim2.fromScale(0.42, 0.28)
			made.Rotation = 12
			made.ZIndex = square.ZIndex + 6
			made.Visible = false
			made:SetAttribute("LobbyRuntime", true)
			local s = Instance.new("UIScale")
			s.Parent = made
			made.Parent = square
			c = made
		end
		return c :: ImageLabel
	end
	local function setCrown(square: GuiObject, on: boolean)
		local c = crownOn(square)
		if on and not c.Visible then
			c.Visible = true
			local s = c:FindFirstChildOfClass("UIScale")
			if s then
				s.Scale = 0
				tween(s, 0.25, Enum.EasingStyle.Back, Enum.EasingDirection.Out, { Scale = 1 })
			end
		elseif not on then
			c.Visible = false
		end
	end

	-- find (again) the lobby's Party section; remember the rest spots once per LobbyScreen clone
	local function bound(): any
		local lobby = env.Lobby()
		local party = if lobby then lobby:FindFirstChild("Party", true) else nil
		local me = if party then party:FindFirstChild("Me") else nil
		local plus = if party then party:FindFirstChild("InviteBtn") else nil
		if party == nil or me == nil or plus == nil then
			return nil
		end
		local b = self.Bound
		if b == nil or b.Party ~= party then
			for _, h in self.Heads do
				if h.Inst then h.Inst:Destroy() end
			end
			self.Heads = {}
			b = { Party = party, Me = me, Plus = plus, MeRest = me.Position, PlusRest = plus.Position,
				Pitch = plus.Position.X.Scale - me.Position.X.Scale }
			self.Bound = b
			hit(me)
		end
		return b
	end

	function self:Set(members: { any })
		local b = bound()
		if b == nil then return end
		local myId = Players.LocalPlayer.UserId
		-- you first, then the others in party order (leader first)
		local others = {}
		local leaderId: number? = nil
		for _, m in members do
			if m.Leader then leaderId = m.UserId end
			if m.UserId ~= myId then table.insert(others, m) end
		end
		local inParty = #members >= 2
		setCrown(b.Me, inParty and leaderId == myId)
		local keep = {}
		for i, m in others do
			if i > PartyRow.MaxHeads - 1 then break end
			keep[m.UserId] = true
			local h = self.Heads[m.UserId]
			local spot = b.MeRest + UDim2.fromScale(b.Pitch * i, 0)
			if h == nil then
				local inst = b.Me:Clone()
				inst.Name = "PartyMember" .. tostring(i + 1)
				inst:SetAttribute("LobbyRuntime", true)
				for _, d in inst:GetDescendants() do
					if d:IsA("UIScale") or d.Name == "PartyHit" or d.Name == "PartyCrown" then d:Destroy() end
				end
				local shot = inst:FindFirstChild("Headshot") :: ImageLabel?
				if shot then shot.Image = if m.UserId > 0 then string.format(PartyRow.Headshot, m.UserId) else "" end
				inst.Position = spot
				local pop = Instance.new("UIScale")
				pop.Name = "PartyPop"
				pop.Scale = 0
				pop.Parent = inst
				inst.Parent = b.Party
				hit(inst)
				tween(pop, 0.28, Enum.EasingStyle.Back, Enum.EasingDirection.Out, { Scale = 1 })
				h = { Inst = inst, UserId = m.UserId }
				self.Heads[m.UserId] = h
			else
				tween(h.Inst, 0.2, Enum.EasingStyle.Cubic, Enum.EasingDirection.Out, { Position = spot }, 0.12)
			end
			setCrown(h.Inst, inParty and m.UserId == leaderId)
		end
		for uid, h in self.Heads do
			if not keep[uid] then
				self.Heads[uid] = nil
				local inst = h.Inst
				local pop = inst:FindFirstChild("PartyPop") :: UIScale?
				if pop then tween(pop, 0.16, Enum.EasingStyle.Cubic, Enum.EasingDirection.In, { Scale = 0 }) end
				task.delay(0.18, function() inst:Destroy() end)
			end
		end
		local n = math.min(#others, PartyRow.MaxHeads - 1)
		local plusSpot = b.MeRest + UDim2.fromScale(b.Pitch * (n + 1), 0)
		if b.Plus.Position ~= plusSpot then
			tween(b.Plus, 0.2, Enum.EasingStyle.Cubic, Enum.EasingDirection.Out, { Position = plusSpot })
		end
		b.Plus.Visible = #members < PartyRow.MaxHeads
	end
	function self:Inspect(): { [string]: any }
		local heads = {}
		for uid, _ in self.Heads do table.insert(heads, uid) end
		local b = self.Bound
		return { Bound = b ~= nil, Heads = heads, Plus = if b then b.Plus.Visible else nil, PlusX = if b then b.Plus.Position.X.Scale else nil }
	end
	function self:Destroy()
		for _, h in self.Heads do
			if h.Inst then h.Inst:Destroy() end
		end
		local b = self.Bound
		if b then
			b.Plus.Position = b.PlusRest
			b.Plus.Visible = true
		end
		self.Heads = {}
	end
	return self
end

return PartyRow
