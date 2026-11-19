--!strict
--[[
	HitPops — the attacker's hit pops in the HUD's "+N p" style (the label SpecialOrb draws its point
	pops with: Display font, 3 px dark outline, 26 px white / 36 px big), animated from HitPopModel like
	the reference clip:

	* "+Np" damage on every hit, at the victim (crits bigger and yellow), lining up to the right while
	  hits keep landing on the same victim;
	* a yellow "Crit!" flying up out of every crit hit (a hit of HitPopModel.CritDamage = 60 or more);
	* a red "Kill!" popping straight up from the hit that splats.

	Client only: it shows what CombatFeedback (the server's hit confirmation to the attacker) says and
	sends nothing. The pops live on the HUD canvas (design px, scaled with the rest of the HUD), are
	projected from the victim's position every frame like AllyMarkers, and hide while behind the camera.
	Owner: hit pops (2026-10-03).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextService = game:GetService("TextService")

local Create = require(script.Parent.Parent.UI.Create)
local HitPopModel = require(script.Parent.Parent.ViewModels.HitPopModel)
local HudTypes = require(script.Parent.Parent.HudTypes)
local NetTypes = require(ReplicatedStorage.Shared.Types.Net)
local Theme = require(script.Parent.Parent.Theme)

type Context = HudTypes.Context
type FrameInfo = HudTypes.FrameInfo
type Pose = HitPopModel.Pose

local COLOR = Theme.Color
local DAMAGE = HitPopModel.Damage
local WORD = HitPopModel.Word
local LIFT = Vector3.new(0, DAMAGE.Lift, 0)
local UNKNOWN_LIFT = Vector2.new(0, -60) -- design px above the crosshair when a hit has no position
local EDGE = 24 -- design px a word's landing point keeps from the canvas edge before it flies to the other side
local OUTLINE = 3 -- the "+N p" pops' outline
local MAX_DAMAGE = 16
local MAX_WORDS = 6
local POOL_SIZE = 12

export type PopKind = "Damage" | "CritDamage" | "Crit" | "Kill"

-- The "+N p" look per kind: the normal pop is 26 px white, the big pop 36 px.
type Style = { Size: number, Color: Color3, Text: string?, ZIndex: number }
local STYLES: { [PopKind]: Style } = {
	Damage = { Size = 26, Color = COLOR.White, Text = nil, ZIndex = 1 },
	CritDamage = { Size = 36, Color = COLOR.Yellow, Text = nil, ZIndex = 2 },
	Crit = { Size = 36, Color = COLOR.Yellow, Text = "Crit!", ZIndex = 3 },
	Kill = { Size = 40, Color = COLOR.Danger, Text = "Kill!", ZIndex = 4 },
}

type Pop = {
	Kind: PopKind,
	Label: TextLabel,
	Scale: UIScale,
	Stroke: UIStroke,
	StartedAt: number,
	BumpAt: number,
	Amount: number,
	VictimId: number,
	SlotOffset: Vector2, -- design px of the pop's place in its victim's row
	Slot: number,
	World: Vector3?, -- nil = no hit position: drawn above the crosshair
	Anchor: Vector2?, -- words: canvas px they launch from (resolved on the first frame drawn)
	Side: number, -- words: +1 right, -1 left, 0 = not resolved yet
	PreferredSide: number,
}

export type Inspection = {
	Damage: { string }, -- damage pop texts, oldest first ("+36p")
	CritDamage: number, -- how many of them are crits
	Words: { string }, -- "Crit!" / "Kill!"
}

export type HitPops = {
	Layer: Frame,
	OnHit: (self: HitPops, payload: NetTypes.CombatFeedback, now: number) -> (),
	Clear: (self: HitPops) -> (),
	Inspect: (self: HitPops) -> Inspection,
	Step: (self: HitPops, frame: FrameInfo) -> (),
	Destroy: (self: HitPops) -> (),
	_ctx: Context,
	_pops: { Pop },
	_free: { [PopKind]: { TextLabel } },
	_rows: HitPopModel.Rows,
	_lastCritAt: number,
	_lastCritSide: number,
}

local HitPopsModule = {}

HitPopsModule.Styles = STYLES

local function isDamage(pop: Pop): boolean
	return pop.Kind == "Damage" or pop.Kind == "CritDamage"
end

-- One pop label, made exactly like SpecialOrb's "+N p" pops (centred on its anchor instead).
local function newLabel(layer: Frame, kind: PopKind): TextLabel
	local style = STYLES[kind]
	local label = Create.label({
		Name = kind,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromOffset(240, style.Size + 14),
		FontFace = Theme.Font.Display,
		TextSize = style.Size,
		TextColor3 = style.Color,
		ZIndex = style.ZIndex,
		Visible = false,
		Parent = layer,
	})
	Create.stroke(OUTLINE, COLOR.Outline, 0).Parent = label
	Create.new("UIScale", { Name = "Pop", Parent = label })
	return label
end

local function acquire(self: HitPops, kind: PopKind, now: number): Pop
	local label = table.remove(self._free[kind]) or newLabel(self.Layer, kind)
	local stroke = label:FindFirstChildOfClass("UIStroke") :: UIStroke
	label.Rotation = 0
	label.TextTransparency = 0
	stroke.Transparency = 0
	label.Text = STYLES[kind].Text or ""
	return {
		Kind = kind,
		Label = label,
		Scale = label:FindFirstChild("Pop") :: UIScale,
		Stroke = stroke,
		StartedAt = now,
		BumpAt = -math.huge,
		Amount = 0,
		VictimId = 0,
		SlotOffset = Vector2.zero,
		Slot = 0,
		World = nil,
		Anchor = nil,
		Side = 0,
		PreferredSide = 1,
	}
end

local function release(self: HitPops, pop: Pop)
	pop.Label.Visible = false
	local free = self._free[pop.Kind]
	if #free < POOL_SIZE then
		table.insert(free, pop.Label)
	else
		pop.Label:Destroy()
	end
end

-- Keeps at most `limit` pops of one family (damage or words), dropping the oldest.
local function trim(self: HitPops, damage: boolean, limit: number)
	local count = 0
	for _, pop in self._pops do
		if isDamage(pop) == damage then
			count += 1
		end
	end
	local index = 1
	while count > limit and index <= #self._pops do
		local pop = self._pops[index]
		if isDamage(pop) == damage then
			release(self, pop)
			table.remove(self._pops, index)
			count -= 1
		else
			index += 1
		end
	end
end

local function textWidth(text: string, kind: PopKind): number
	return TextService:GetTextSize(text, STYLES[kind].Size, Enum.Font.FredokaOne, Vector2.new(10000, 10000)).X
end

local function spawnDamage(self: HitPops, crit: boolean, victimId: number, world: Vector3?, amount: number, now: number): Pop
	local kind: PopKind = if crit then "CritDamage" else "Damage"
	local pop = acquire(self, kind, now)
	local text = HitPopModel.damageText(amount)
	pop.Label.Text = text
	pop.Amount = amount
	pop.VictimId = victimId
	pop.World = world
	local slot, x = self._rows:Place(victimId, now, textWidth(text, kind))
	pop.Slot = slot
	pop.SlotOffset = HitPopModel.slotOffset(slot, x)
	-- the row came round: a pop still in this slot from its last pass makes room
	for index = #self._pops, 1, -1 do
		local other = self._pops[index]
		if isDamage(other) and other.VictimId == victimId and other.Slot == slot then
			release(self, other)
			table.remove(self._pops, index)
		end
	end
	table.insert(self._pops, pop)
	trim(self, true, MAX_DAMAGE)
	return pop
end

local function spawnWord(self: HitPops, kind: PopKind, from: Pop, now: number)
	local pop = acquire(self, kind, now)
	pop.VictimId = from.VictimId
	pop.World = from.World
	pop.SlotOffset = from.SlotOffset
	if kind == "Crit" then
		pop.PreferredSide = HitPopModel.critSide(self._lastCritAt, self._lastCritSide, now)
		self._lastCritAt = now
		self._lastCritSide = pop.PreferredSide
	end
	table.insert(self._pops, pop)
	trim(self, false, MAX_WORDS)
end

-- Where a pop's row sits this frame, in canvas px: its victim's head (or above the crosshair).
local function baseOf(pop: Pop, camera: Camera?, origin: Vector2, scale: number, canvas: Vector2): Vector2?
	local base: Vector2
	if pop.World ~= nil then
		if camera == nil then
			return nil
		end
		local screen, onScreen = camera:WorldToScreenPoint(pop.World :: Vector3)
		if not onScreen or screen.Z <= 0 then
			return nil
		end
		base = Vector2.new((screen.X - origin.X) / scale, (screen.Y - origin.Y) / scale)
	else
		base = canvas / 2 + UNKNOWN_LIFT
	end
	return base + pop.SlotOffset
end

-- The side a word flies to: its preferred one unless its landing point would leave the canvas.
local function resolveSide(pop: Pop, anchor: Vector2, width: number): number
	local preferred = pop.PreferredSide
	local rest = WORD[pop.Kind :: any].Rest.X
	local target = anchor.X + rest * preferred
	if target > width - EDGE or target < EDGE then
		local other = anchor.X - rest * preferred
		if other <= width - EDGE and other >= EDGE then
			return -preferred
		end
	end
	return preferred
end

function HitPopsModule.new(ctx: Context): HitPops
	local layer = Create.frame({ Name = "HitPops", Size = UDim2.fromScale(1, 1), Parent = ctx.Layers.Hud })
	local self: HitPops = {
		Layer = layer,
		OnHit = HitPopsModule.OnHit,
		Clear = HitPopsModule.Clear,
		Inspect = HitPopsModule.Inspect,
		Step = HitPopsModule.Step,
		Destroy = function(self: HitPops)
			self.Layer:Destroy()
			table.clear(self._pops)
		end,
		_ctx = ctx,
		_pops = {},
		_free = { Damage = {}, CritDamage = {}, Crit = {}, Kill = {} },
		_rows = HitPopModel.newRows(),
		_lastCritAt = -math.huge,
		_lastCritSide = -1,
	}
	return self
end

-- A confirmed hit by the viewer (CombatFeedback): "+Np", plus Crit! / Kill!.
function HitPopsModule.OnHit(self: HitPops, payload: NetTypes.CombatFeedback, now: number)
	local amount = payload.Amount
	if payload.Blocked or type(amount) ~= "number" or not (amount > 0) then
		return -- an immune target: the crosshair's tick and sound say it
	end
	local crit = HitPopModel.isCrit(amount, payload.Blocked)
	local victimId = payload.VictimId
	local position = payload.Position
	local world: Vector3? = if typeof(position) == "Vector3" and position ~= Vector3.zero then position + LIFT else nil
	-- pellets that land together add into the victim's last pop
	local last: Pop? = nil
	for _, pop in self._pops do
		if pop.Kind == "Damage" and pop.VictimId == victimId and (last == nil or pop.StartedAt > (last :: Pop).StartedAt) then
			last = pop
		end
	end
	local source: Pop
	if not crit and last ~= nil and HitPopModel.merges(last.StartedAt, now) then
		source = last :: Pop
		source.Amount += amount
		source.BumpAt = now
		source.Label.Text = HitPopModel.damageText(source.Amount)
	else
		source = spawnDamage(self, crit, victimId, world, amount, now)
	end
	if crit then
		spawnWord(self, "Crit", source, now)
	end
	if payload.Killed then
		spawnWord(self, "Kill", source, now)
	end
end

function HitPopsModule.Clear(self: HitPops)
	for _, pop in self._pops do
		release(self, pop)
	end
	table.clear(self._pops)
	self._rows:Reset()
	self._lastCritAt = -math.huge
end

function HitPopsModule.Step(self: HitPops, frame: FrameInfo)
	local layer = self.Layer
	local origin = layer.AbsolutePosition
	local scale = if frame.Scale > 0 then frame.Scale else 1
	local canvas = frame.Canvas
	for index = #self._pops, 1, -1 do
		local pop = self._pops[index]
		local age = frame.Now - pop.StartedAt
		local damage = isDamage(pop)
		local pose: Pose = if damage
			then HitPopModel.damagePose(age, frame.Now - pop.BumpAt)
			else HitPopModel.wordPose(pop.Kind :: any, age, if pop.Side ~= 0 then pop.Side else pop.PreferredSide)
		if pose.Done then
			release(self, pop)
			table.remove(self._pops, index)
			continue
		end
		local anchor: Vector2?
		if damage then
			anchor = baseOf(pop, frame.Camera, origin, scale, canvas)
		else
			if pop.Anchor == nil then
				local base = baseOf(pop, frame.Camera, origin, scale, canvas)
				if base ~= nil then
					pop.Anchor = base
					pop.Side = resolveSide(pop, base :: Vector2, canvas.X)
					pose = HitPopModel.wordPose(pop.Kind :: any, age, pop.Side)
				end
			end
			anchor = pop.Anchor
		end
		if anchor == nil then
			pop.Label.Visible = false
			continue
		end
		local at = (anchor :: Vector2) + pose.Offset
		local label = pop.Label
		label.Position = UDim2.fromOffset(at.X, at.Y)
		label.Rotation = pose.Rotation
		pop.Scale.Scale = math.max(pose.Scale, 0.001)
		local transparency = 1 - math.clamp(pose.Alpha, 0, 1)
		label.TextTransparency = transparency
		pop.Stroke.Transparency = transparency
		label.Visible = true
	end
end

function HitPopsModule.Inspect(self: HitPops): Inspection
	local damage: { string } = {}
	local words: { string } = {}
	local crits = 0
	for _, pop in self._pops do
		if isDamage(pop) then
			table.insert(damage, pop.Label.Text)
			if pop.Kind == "CritDamage" then
				crits += 1
			end
		else
			table.insert(words, pop.Label.Text)
		end
	end
	return { Damage = damage, CritDamage = crits, Words = words }
end

return HitPopsModule
