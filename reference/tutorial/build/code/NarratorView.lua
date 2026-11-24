--!strict
--[[
	TutorialController/NarratorView — the narrator's talking box, built in code from the user's Figma frame TextPrompt
	(Splatoon UI › NewInkShot 2606:49, "ZIP Dialog" 2606:184) and the Narrator Prompt plan's picks (reference/
	narrator_prompt/PLAN.md on the Mac, artifact "InkShot Narrator Prompt", 2026-11-24, all 26 ★ picks).
	(2026-11-24, first-time tutorial + narrator; reference/tutorial/PLAN.md, build/CHANGES.md)

	The box (board px at 1080p, bottom-left: 70 px in, 76 px up): a 190 px portrait (white ring, pink #E8248C ring, the
	speaker's picture), a white card 594 x 177 tilted 1.5 degrees behind it, the NAME (Luckiest Guy 30) and the line
	(Luckiest Guy 19, a 410 px box, no hard breaks), a ▶ cue when a line waits, and up to three reply pills above the
	card's right end (green / red / grey, a tail at the bottom right).
	Motion (the plan's table; every tween <= 0.3 s):
	  M1 open: card x -48 -> 0 + fade 0.22 Cubic Out; portrait 0.5 -> 1 0.18 Back Out +0.04; name y +10 -> 0 + fade
	     0.14 +0.10; the first letter +0.20.
	  M2 typing: 30 letters a second (spaces count), holds 0.12 s after , ; : and 0.25 s after . ! ?; each new letter
	     grows 35 % -> 100 % from its baseline in 0.10 s (RichText sizes; the untyped rest is laid out, invisible, so no
	     word jumps lines while it types).
	  M3 a press while typing: the rest at once.  M4 line done (waits): ▶ fades in, nudges 4 px at 1.6 Hz.
	  M5 next line while open: the old text goes, the card bumps 1 -> 0.98 -> 1, the next types.
	  M6 replies: +0.25 s after the line, each grows 0 -> 1 from its tail, 0.20 Back Out, 60 ms apart (top first).
	  M7 hover x1.06 · M8 press x0.94 · M9 choose: the others -> 0 (0.14 Back In), the chosen holds 0.30 s, -> 0.
	  M10 close: card x -> -36 + fade 0.16 Cubic In, portrait -> 0.6 + fade, replies -> 0.
	  M11 hand-over: a line that leads to a button closes itself 0.8 s after it is typed.
	  M13 the portrait bumps 1 -> 1.04 four times a second while typing; open, it breathes +-3 px every 1.6 s.
	  M15 / M16 a line with Auto (hints, match lines) stays its reading time (0.05 s a letter, >= 2 s), then M10.
	D18 SKIP TUTORIAL: a grey reply; its first press turns it red "SURE?" (3 s), the second chooses it.
	Devices (the plan's table): PC x(height / 1080); TV x1.15 inside the 5 % safe area; tablet x1.5 of the screen's
	scale; phone 0.76 (text ~14.5 pt); Compact (matches) x0.68, raised over the kill feed.
	The portrait shows the module attribute PortraitImage (an rbxassetid of the user's picture, set after it is uploaded);
	without one, a dark disc with the speaker's initial.

	API
	  NarratorView.new(parent, options?) -> View    options { DisplayOrder?, PortraitImage? }
	  view:Say(line, onDone?)     line { Speaker, Text, Replies = { { Id, Text, Color = "Green"|"Red"|"Grey", Confirm? } }?,
	                              Wait?, HandOver?, Auto?, Compact? }; onDone(replyId?) once it has closed (or the next
	                              Say took over: onDone(nil))
	  view:Press() -> boolean     finish typing, or go on from a waiting line (no replies needed)
	  view:Choose(id) -> boolean  a reply, as a click would (Confirm replies ask SURE? first)
	  view:Close()   view:IsOpen()   view:IsTyping()   view:Step(dt)   view:Inspect()   view:Destroy()
	  view.Hit                    the card's TextButton (click / tap = Press)
]]

local GuiService = game:GetService("GuiService")
local UserInputService = game:GetService("UserInputService")

export type Reply = { Id: string, Text: string, Color: string?, Confirm: boolean? }
export type Line = {
	Speaker: string,
	Text: string,
	Replies: { Reply }?,
	Wait: boolean?, -- waits for a press (the ▶ cue)
	HandOver: boolean?, -- closes itself 0.8 s after it is typed
	Auto: boolean?, -- closes itself after its reading time
	Compact: boolean?, -- the match card
}

local NarratorView = {}
NarratorView.__index = NarratorView

local C = table.freeze({
	Ink = Color3.fromRGB(21, 21, 21),
	Card = Color3.fromRGB(255, 255, 255),
	Pink = Color3.fromRGB(232, 36, 140),
	PortraitFill = Color3.fromRGB(22, 46, 36),
	Green = Color3.fromRGB(95, 216, 48),
	Red = Color3.fromRGB(255, 57, 56),
	Grey = Color3.fromRGB(142, 142, 154),
	PillText = Color3.fromRGB(255, 255, 255),
})

local T = table.freeze({
	Rate = 30, -- letters a second
	CommaHold = 0.12,
	StopHold = 0.25,
	LetterPop = 0.10,
	LetterFrom = 0.35,
	FirstLetter = 0.20,
	OpenCard = 0.22,
	OpenPortrait = 0.18,
	OpenName = 0.14,
	Close = 0.16,
	RepliesAfter = 0.25,
	ReplyPop = 0.20,
	ReplyGap = 0.06,
	ChooseHold = 0.30,
	HandOver = 0.8,
	ReadPerLetter = 0.05,
	ReadMin = 2,
	Bump = 0.15,
	ConfirmFor = 3,
	MessageSize = 19,
	NameSize = 30,
	PillSize = 26,
	Display = 60, -- the plan's Narrator layer (D21): over the tutorial overlay (59) and the menus, under the wipes (70)
})
NarratorView.Look = T

local LUCKIEST = Font.fromEnum(Enum.Font.LuckiestGuy)
local TAU = math.pi * 2

local function clamp01(x: number): number
	return math.clamp(x, 0, 1)
end
local function outBack(u: number): number
	local c1 = 1.70158
	local c3 = c1 + 1
	return 1 + c3 * (u - 1) ^ 3 + c1 * (u - 1) ^ 2
end
local function inBack(u: number): number
	local c1 = 1.70158
	local c3 = c1 + 1
	return c3 * u * u * u - c1 * u * u
end
local function outCubic(u: number): number
	return 1 - (1 - u) ^ 3
end
local function inCubic(u: number): number
	return u * u * u
end
local function outQuad(u: number): number
	return 1 - (1 - u) * (1 - u)
end

local function make(className: string, props: { [string]: any }, children: { Instance }?): any
	local inst = Instance.new(className)
	for key, value in props do
		if key ~= "Parent" then
			(inst :: any)[key] = value
		end
	end
	for _, child in children or {} do
		child.Parent = inst
	end
	if props.Parent ~= nil then
		inst.Parent = props.Parent
	end
	return inst
end

local function deco(gui: GuiObject)
	gui.Active = false
	pcall(function()
		(gui :: any).Interactable = false
	end)
end

local function circle(): UICorner
	return make("UICorner", { CornerRadius = UDim.new(0.5, 0) })
end

-- RichText-safe text
local function escape(s: string): string
	return (string.gsub(s, "[&<>\"']", {
		["&"] = "&amp;",
		["<"] = "&lt;",
		[">"] = "&gt;",
		['"'] = "&quot;",
		["'"] = "&apos;",
	}))
end
NarratorView.escape = escape

-- The typing schedule: the time each letter (by index) appears, from the first letter. Spaces count; a , ; : holds the
-- next letter CommaHold, a . ! ? StopHold.
function NarratorView.schedule(text: string): { number }
	local times = {}
	local t = 0
	local n = utf8.len(text) or #text
	local chars = {}
	for _, code in utf8.codes(text) do
		table.insert(chars, utf8.char(code))
	end
	for i = 1, n do
		times[i] = t
		local ch = chars[i]
		t += 1 / T.Rate
		if ch == "," or ch == ";" or ch == ":" then
			t += T.CommaHold
		elseif ch == "." or ch == "!" or ch == "?" then
			t += T.StopHold
		end
	end
	return times
end

-- The line as RichText at `elapsed` s into its typing: typed letters, the newest ones growing from LetterFrom, the rest
-- laid out but invisible. Returns the text and whether every letter is in at full size.
function NarratorView.richAt(text: string, times: { number }, elapsed: number, size: number): (string, boolean)
	local chars = {}
	for _, code in utf8.codes(text) do
		table.insert(chars, utf8.char(code))
	end
	local parts = {}
	local plain = {}
	local typedAll = true
	local rest = {}
	for i, ch in chars do
		local at = times[i] or 0
		if elapsed < at then
			typedAll = false
			table.insert(rest, escape(ch))
		else
			local u = clamp01((elapsed - at) / T.LetterPop)
			if u >= 1 then
				table.insert(plain, escape(ch))
			else
				typedAll = false
				if #plain > 0 then
					table.insert(parts, table.concat(plain))
					table.clear(plain)
				end
				local px = math.max(1, math.floor(size * (T.LetterFrom + (1 - T.LetterFrom) * outQuad(u)) + 0.5))
				table.insert(parts, string.format('<font size="%d">%s</font>', px, escape(ch)))
			end
		end
	end
	if #plain > 0 then
		table.insert(parts, table.concat(plain))
	end
	if #rest > 0 then
		table.insert(parts, '<font transparency="1">' .. table.concat(rest) .. "</font>")
	end
	return table.concat(parts), typedAll
end

function NarratorView.readTime(text: string): number
	return math.max(T.ReadMin, (utf8.len(text) or #text) * T.ReadPerLetter)
end

local PILL = { Green = C.Green, Red = C.Red, Grey = C.Grey }

------------------------------------------------------------------------------------------------
-- Build
------------------------------------------------------------------------------------------------

function NarratorView.new(parent: Instance?, options: { [string]: any }?)
	local opts = options or {}
	local self: any = setmetatable({}, NarratorView)
	self.Clock = 0
	self.Options = opts
	self.Destroyed = false

	local gui = make("ScreenGui", {
		Name = "NarratorScreen",
		ResetOnSpawn = false,
		IgnoreGuiInset = true,
		DisplayOrder = opts.DisplayOrder or T.Display,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		Enabled = true,
	})
	pcall(function()
		(gui :: any).ScreenInsets = Enum.ScreenInsets.None
	end)
	gui:SetAttribute("Tutorial", true)
	self.Gui = gui
	local root = make("Frame", { Name = "Root", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Parent = gui })
	deco(root)
	self.Root = root

	-- the dialog: 688 x 358 board px, anchored at its bottom-left
	local dialog = make("Frame", {
		Name = "Dialog",
		AnchorPoint = Vector2.new(0, 1),
		Size = UDim2.fromOffset(688, 358),
		BackgroundTransparency = 1,
		Visible = false,
		Parent = root,
	})
	deco(dialog)
	self.Dialog = dialog
	self.Scale = make("UIScale", { Name = "Scale", Parent = dialog })

	-- the card group fades as one (M1 / M10)
	local group = make("CanvasGroup", {
		Name = "Group",
		Size = UDim2.fromOffset(688, 358),
		BackgroundTransparency = 1,
		GroupTransparency = 1,
		ZIndex = 1,
		Parent = dialog,
	})
	deco(group)
	self.Group = group

	local card = make("Frame", {
		Name = "Card",
		Position = UDim2.fromOffset(94, 175),
		Size = UDim2.fromOffset(594, 177),
		Rotation = -1.5,
		BackgroundColor3 = C.Card,
		BorderSizePixel = 0,
		ZIndex = 1,
		Parent = group,
	})
	deco(card)
	self.Card = card
	self.CardBump = make("UIScale", { Name = "Bump", Parent = card })

	local name = make("TextLabel", {
		Name = "Name",
		Position = UDim2.fromOffset(219, 199),
		Size = UDim2.fromOffset(300, 32),
		BackgroundTransparency = 1,
		FontFace = LUCKIEST,
		TextSize = T.NameSize,
		TextColor3 = C.Ink,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Bottom,
		Text = "",
		ZIndex = 3,
		Parent = group,
	})
	deco(name)
	self.Name = name

	local message = make("TextLabel", {
		Name = "Message",
		Position = UDim2.fromOffset(219, 237),
		Size = UDim2.fromOffset(410, 96),
		BackgroundTransparency = 1,
		FontFace = LUCKIEST,
		TextSize = T.MessageSize,
		TextColor3 = C.Ink,
		TextWrapped = true,
		RichText = true,
		LineHeight = 1.05,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top,
		Text = "",
		ZIndex = 3,
		Parent = group,
	})
	deco(message)
	self.Message = message

	-- the ▶ cue: the right half of a square turned 45 degrees (no glyph needed)
	local cue = make("Frame", {
		Name = "Cue",
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.fromOffset(638, 327),
		Size = UDim2.fromOffset(14, 24),
		BackgroundTransparency = 1,
		ClipsDescendants = true,
		ZIndex = 4,
		Parent = group,
	})
	deco(cue)
	local cueShape = make("Frame", {
		Name = "Shape",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0, 0.5),
		Size = UDim2.fromOffset(17, 17),
		Rotation = 45,
		BackgroundColor3 = C.Ink,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ZIndex = 4,
		Parent = cue,
	})
	deco(cueShape)
	self.Cue = cue
	self.CueShape = cueShape

	-- portrait: white ring 190, pink ring 175.4, the picture 160.8 (centred), scaled from its bottom
	local portrait = make("Frame", {
		Name = "Portrait",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.fromOffset(95, 358),
		Size = UDim2.fromOffset(190, 190),
		BackgroundColor3 = C.Card,
		BorderSizePixel = 0,
		ZIndex = 5,
		Parent = group,
	}, { circle() })
	deco(portrait)
	self.Portrait = portrait
	self.PortraitScale = make("UIScale", { Name = "Pop", Parent = portrait })
	local ring = make("Frame", {
		Name = "Ring",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(175.4, 175.4),
		BackgroundColor3 = C.Pink,
		BorderSizePixel = 0,
		ZIndex = 5,
		Parent = portrait,
	}, { circle() })
	deco(ring)
	local art = make("ImageLabel", {
		Name = "Art",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(160.8, 160.8),
		BackgroundColor3 = C.PortraitFill,
		BorderSizePixel = 0,
		Image = opts.PortraitImage or "",
		ScaleType = Enum.ScaleType.Crop,
		ZIndex = 6,
		Parent = portrait,
	}, { circle() })
	deco(art)
	self.Art = art
	local initial = make("TextLabel", {
		Name = "Initial",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		FontFace = LUCKIEST,
		TextSize = 84,
		TextColor3 = C.Card,
		Text = "",
		ZIndex = 7,
		Parent = art,
	})
	deco(initial)
	self.Initial = initial

	-- a click / tap on the card = Press (outside the CanvasGroup so it always takes input)
	local hit = make("TextButton", {
		Name = "Hit",
		Position = UDim2.fromOffset(0, 168),
		Size = UDim2.fromOffset(688, 190),
		BackgroundTransparency = 1,
		Text = "",
		AutoButtonColor = false,
		Selectable = false,
		ZIndex = 8,
		Parent = dialog,
	})
	self.Hit = hit
	self.HitConn = hit.Activated:Connect(function()
		self:Press()
	end)

	-- replies: up to three pills above the card's right end
	self.Pills = {}
	for i = 1, 3 do
		local holder = make("Frame", {
			Name = "Reply" .. i,
			AnchorPoint = Vector2.new(1, 1), -- grows from its tail (bottom right)
			Size = UDim2.fromOffset(200, 57),
			BackgroundTransparency = 1,
			Visible = false,
			ZIndex = 10,
			Parent = dialog,
		})
		deco(holder)
		local pop = make("UIScale", { Name = "Pop", Scale = 0, Parent = holder })
		local button = make("TextButton", {
			Name = "Pill",
			Size = UDim2.new(1, -13, 1, 0),
			BackgroundColor3 = C.Green,
			BorderSizePixel = 0,
			AutoButtonColor = false,
			FontFace = LUCKIEST,
			TextSize = T.PillSize,
			TextColor3 = C.PillText,
			Text = "",
			ZIndex = 11,
			Parent = holder,
		}, { make("UICorner", { CornerRadius = UDim.new(0.5, 0) }) })
		local tail = make("Frame", {
			Name = "Tail",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(1, -14, 1, -12),
			Size = UDim2.fromOffset(24, 24),
			Rotation = 40,
			BackgroundColor3 = C.Green,
			BorderSizePixel = 0,
			ZIndex = 10,
			Parent = holder,
		})
		deco(tail)
		local pill = { Holder = holder, Pop = pop, Button = button, Tail = tail, Reply = nil, Hover = false, Down = false,
			ArmedAt = -math.huge, Index = i }
		button.MouseEnter:Connect(function()
			pill.Hover = true
		end)
		button.MouseLeave:Connect(function()
			pill.Hover = false
			pill.Down = false
		end)
		button.MouseButton1Down:Connect(function()
			pill.Down = true
		end)
		button.MouseButton1Up:Connect(function()
			pill.Down = false
		end)
		button.Activated:Connect(function()
			if pill.Reply ~= nil then
				self:Choose(pill.Reply.Id)
			end
		end)
		self.Pills[i] = pill
	end

	-- state
	self.Line = nil :: Line?
	self.OnDone = nil :: ((string?) -> ())?
	self.Phase = "Hidden" -- Hidden | Opening | Typing | Done | Choosing | Closing
	self.OpenAt = -math.huge
	self.TypeAt = math.huge -- when the first letter of the current line shows
	self.Times = {} :: { number }
	self.TypedAt = nil :: number? -- every letter in
	self.CloseAt = nil :: number?
	self.ChosenAt = nil :: number?
	self.Chosen = nil :: string?
	self.BumpAt = -math.huge
	self.Rendered = ""

	if parent ~= nil then
		gui.Parent = parent
	end
	return self
end

------------------------------------------------------------------------------------------------
-- Lines
------------------------------------------------------------------------------------------------

function NarratorView._finishCallback(self: any, reply: string?)
	local cb = self.OnDone
	self.OnDone = nil
	if cb ~= nil then
		task.spawn(cb, reply)
	end
end

function NarratorView.Say(self: any, line: Line, onDone: ((string?) -> ())?)
	local wasOpen = self.Phase ~= "Hidden" and self.Phase ~= "Closing"
	if self.OnDone ~= nil then
		self:_finishCallback(nil) -- the next Say took over
	end
	self.Line = line
	self.OnDone = onDone
	self.Times = NarratorView.schedule(line.Text)
	self.TypedAt = nil
	self.CloseAt = nil
	self.ChosenAt = nil
	self.Chosen = nil
	self.Name.Text = string.upper(line.Speaker)
	self.Initial.Text = if self.Art.Image == "" then string.sub(string.upper(line.Speaker), 1, 1) else ""
	for _, pill in self.Pills do
		pill.Reply = nil
		pill.Holder.Visible = false
		pill.Pop.Scale = 0
		pill.ArmedAt = -math.huge
	end
	if wasOpen then
		-- M5: the next line in the open box
		self.BumpAt = self.Clock
		self.TypeAt = self.Clock + 0.10
		self.Phase = "Typing"
	else
		self.OpenAt = self.Clock
		self.TypeAt = self.Clock + T.FirstLetter
		self.Phase = "Opening"
	end
	self.Dialog.Visible = true
	self.Message.Text = ""
	self.Rendered = ""
end

function NarratorView.IsOpen(self: any): boolean
	return self.Phase ~= "Hidden"
end

function NarratorView.IsTyping(self: any): boolean
	return self.Phase == "Opening" or self.Phase == "Typing"
end

function NarratorView._showReplies(self: any)
	local line = self.Line
	local replies = if line ~= nil then line.Replies else nil
	if replies == nil then
		return
	end
	local n = math.min(#replies, #self.Pills)
	for i = 1, n do
		local reply = replies[i]
		local pill = self.Pills[i]
		pill.Reply = reply
		self:_paintPill(pill, false)
		local width = math.max(150, (utf8.len(reply.Text) or #reply.Text) * 15.5 + 60)
		pill.Holder.Size = UDim2.fromOffset(width + 13, 57)
		-- stacked so the last one's bottom sits at y 127 (board px in the dialog), right edges at x 688
		local y = 127 - (n - i) * 70
		pill.Holder.Position = UDim2.fromOffset(688, y)
		pill.Holder.Visible = true
		pill.ShowAt = self.Clock + T.RepliesAfter + (i - 1) * T.ReplyGap
	end
end

function NarratorView._paintPill(self: any, pill: any, armed: boolean)
	local reply = pill.Reply
	if reply == nil then
		return
	end
	local color = if armed then C.Red else (PILL[reply.Color or "Green"] or C.Green)
	pill.Button.BackgroundColor3 = color
	pill.Tail.BackgroundColor3 = color
	pill.Button.Text = if armed then "SURE?" else string.upper(reply.Text)
end

function NarratorView.Press(self: any): boolean
	if self.Phase == "Opening" or self.Phase == "Typing" then
		-- M3: the rest at once
		self.TypeAt = self.Clock - 10
		return true
	end
	if self.Phase == "Done" then
		local line = self.Line
		if line ~= nil and line.Wait and (line.Replies == nil or #line.Replies == 0 or self:_onlyConfirmReplies()) then
			self:Close()
			return true
		end
		if line ~= nil and not line.Wait then
			self:Close()
			return true
		end
	end
	return false
end

-- a waiting line whose only replies are confirm-type (SKIP TUTORIAL): a press on the card goes on
function NarratorView._onlyConfirmReplies(self: any): boolean
	local line = self.Line
	if line == nil or line.Replies == nil then
		return true
	end
	for _, reply in line.Replies do
		if not reply.Confirm then
			return false
		end
	end
	return true
end

function NarratorView.Choose(self: any, id: string): boolean
	if self.Phase ~= "Done" then
		return false
	end
	for _, pill in self.Pills do
		local reply = pill.Reply
		if reply ~= nil and reply.Id == id and pill.Holder.Visible then
			if reply.Confirm and self.Clock - pill.ArmedAt > T.ConfirmFor then
				pill.ArmedAt = self.Clock -- D18: the first press asks SURE?
				self:_paintPill(pill, true)
				return true
			end
			self.Chosen = id
			self.ChosenAt = self.Clock
			self.Phase = "Choosing"
			return true
		end
	end
	return false
end

function NarratorView.Close(self: any)
	if self.Phase == "Hidden" or self.Phase == "Closing" then
		return
	end
	self.Phase = "Closing"
	self.CloseAt = self.Clock
end

------------------------------------------------------------------------------------------------
-- Layout per device
------------------------------------------------------------------------------------------------

function NarratorView.layoutFor(viewport: Vector2, device: string, compact: boolean): (number, number, number)
	local h = if viewport.Y > 0 then viewport.Y else 1080
	local w = if viewport.X > 0 then viewport.X else 1920
	local s, left, bottom
	if device == "Phone" then
		s = 0.76
	elseif device == "Tablet" then
		s = math.clamp(h / 1080 * 1.5, 0.9, 1.4)
	else
		s = math.clamp(h / 1080, 0.6, 1.4)
	end
	if device == "Console" then
		s *= 1.15
	end
	left, bottom = 70 * s, 76 * s
	if device == "Console" then
		left += w * 0.05
		bottom += h * 0.05
	elseif device == "Phone" then
		bottom = math.max(bottom, 30)
	end
	if compact then
		s *= 0.68
		left = 70 * s
		bottom = h * 0.30 -- over the kill feed / HP bar (FinalV5 keeps the bottom-left clear)
	end
	return s, left, bottom
end

local function device(): string
	local ok, result = pcall(function(): string
		if GuiService:IsTenFootInterface() then
			return "Console"
		end
		if UserInputService.TouchEnabled and not UserInputService.MouseEnabled then
			local cam = workspace.CurrentCamera
			local h = if cam ~= nil then cam.ViewportSize.Y else 1080
			return if h <= 600 then "Phone" else "Tablet"
		end
		return "PC"
	end)
	return if ok then result else "PC"
end

------------------------------------------------------------------------------------------------
-- Frame
------------------------------------------------------------------------------------------------

function NarratorView.Step(self: any, dt: number)
	if self.Destroyed then
		return
	end
	self.Clock += math.max(0, dt)
	local now = self.Clock
	local line = self.Line
	if self.Phase == "Hidden" or line == nil then
		self.Dialog.Visible = false
		return
	end

	-- place and scale
	local s, left, bottom = NarratorView.layoutFor(self.Root.AbsoluteSize, device(), line.Compact == true)
	self.Scale.Scale = s
	local openU = clamp01((now - self.OpenAt) / T.OpenCard)
	local slide = -48 * (1 - outCubic(openU))
	local alpha = clamp01((now - self.OpenAt) / 0.12)
	local portraitU = clamp01((now - self.OpenAt - 0.04) / T.OpenPortrait)
	local portraitScale = if portraitU <= 0 then 0.5 else 0.5 + 0.5 * outBack(portraitU)
	local nameU = clamp01((now - self.OpenAt - 0.10) / T.OpenName)

	-- typing
	if self.Phase == "Opening" and now >= self.TypeAt then
		self.Phase = "Typing"
	end
	if self.Phase == "Typing" or self.Phase == "Opening" then
		local text, all = NarratorView.richAt(line.Text, self.Times, now - self.TypeAt, T.MessageSize)
		if text ~= self.Rendered then
			self.Message.Text = text
			self.Rendered = text
		end
		if all then
			self.Phase = "Done"
			self.TypedAt = now
			self:_showReplies()
		end
	end

	-- after the line
	if self.Phase == "Done" and self.TypedAt ~= nil then
		local since = now - self.TypedAt
		if line.HandOver and since >= T.HandOver then
			self:Close()
		elseif line.Auto and since >= NarratorView.readTime(line.Text) then
			self:Close()
		end
	end
	if self.Phase == "Choosing" and self.ChosenAt ~= nil and now - self.ChosenAt >= T.ChooseHold + 0.16 then
		self:Close()
	end

	-- closing
	local closeU = 0
	if self.Phase == "Closing" and self.CloseAt ~= nil then
		closeU = clamp01((now - self.CloseAt) / T.Close)
		if closeU >= 1 then
			self.Phase = "Hidden"
			self.Dialog.Visible = false
			self.Line = nil
			self:_finishCallback(self.Chosen)
			return
		end
	end

	-- card group
	local x = left + (slide - 36 * inCubic(closeU)) * s
	self.Dialog.Position = UDim2.new(0, x, 1, -bottom)
	self.Group.GroupTransparency = 1 - alpha * (1 - inCubic(closeU))
	-- M5 bump
	local bu = clamp01((now - self.BumpAt) / T.Bump)
	self.CardBump.Scale = if bu < 0.4 then 1 - 0.02 * (bu / 0.4) else 0.98 + 0.02 * outBack((bu - 0.4) / 0.6)
	-- name
	self.Name.Position = UDim2.fromOffset(219, 199 + 10 * (1 - outQuad(nameU)))
	self.Name.TextTransparency = 1 - nameU
	-- portrait: pop, the talk bump while typing (M13), the open breathe
	local talking = self.Phase == "Typing"
	local bump = if talking then 0.04 * (0.5 + 0.5 * math.sin(TAU * 4 * now)) else 0
	local closeScale = 1 - 0.4 * closeU
	self.PortraitScale.Scale = portraitScale * (1 + bump) * closeScale
	local breathe = if talking then 0 else 3 * math.sin(TAU * now / 1.6)
	self.Portrait.Position = UDim2.fromOffset(95, 358 + breathe)
	-- the cue (M4)
	local cueOn = self.Phase == "Done" and line.Wait == true
	if cueOn and self.TypedAt ~= nil then
		local cu = clamp01((now - self.TypedAt - 0.15) / 0.12)
		self.CueShape.BackgroundTransparency = 1 - cu
		self.Cue.Position = UDim2.fromOffset(638 + 4 * math.sin(TAU * 1.6 * now), 327)
	else
		self.CueShape.BackgroundTransparency = 1
	end
	-- replies
	for _, pill in self.Pills do
		if pill.Holder.Visible and pill.Reply ~= nil then
			local target = 1
			local shown = clamp01((now - (pill.ShowAt or now)) / T.ReplyPop)
			local scale = if now < (pill.ShowAt or now) then 0 else outBack(shown)
			if self.Phase == "Choosing" and self.ChosenAt ~= nil then
				local cu = clamp01((now - self.ChosenAt) / 0.14)
				if pill.Reply.Id ~= self.Chosen then
					target = 1 - inBack(cu)
				else
					local hu = clamp01((now - self.ChosenAt - T.ChooseHold) / 0.16)
					target = 1 - inBack(hu)
				end
			elseif self.Phase == "Closing" then
				target = 1 - closeU
			end
			local hover = if pill.Down then 0.94 elseif pill.Hover then 1.06 else 1
			pill.Pop.Scale = math.max(0, scale * target * hover)
			if pill.ArmedAt > -math.huge and now - pill.ArmedAt > T.ConfirmFor then
				pill.ArmedAt = -math.huge
				self:_paintPill(pill, false)
			end
		end
	end
end

function NarratorView.Inspect(self: any): { [string]: any }
	local replies = {}
	for _, pill in self.Pills do
		if pill.Holder.Visible and pill.Reply ~= nil then
			table.insert(replies, { Id = pill.Reply.Id, Text = pill.Button.Text, Scale = pill.Pop.Scale })
		end
	end
	local line = self.Line
	return {
		Phase = self.Phase,
		Speaker = self.Name.Text,
		Text = if line ~= nil then line.Text else nil,
		Rendered = self.Rendered,
		Replies = replies,
		Chosen = self.Chosen,
		Compact = line ~= nil and line.Compact == true,
		Scale = self.Scale.Scale,
		Group = self.Group.GroupTransparency,
		Cue = self.CueShape.BackgroundTransparency < 0.5,
		DisplayOrder = self.Gui.DisplayOrder,
	}
end

function NarratorView.Destroy(self: any)
	if self.Destroyed then
		return
	end
	self.Destroyed = true
	if self.HitConn ~= nil then
		self.HitConn:Disconnect()
	end
	self.Gui:Destroy()
end

return NarratorView
