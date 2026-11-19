--!strict
--[[
	InkWarningModel — the crosshair's ink warning (Chat 38, user request 2026-10-04). Pure: no Instances.

	One message at a time, by priority:
	  NoInk   the weapon cannot fire and cannot be reloaded: an empty magazine and a tank that cannot pay
	          for one round (Magazine.Reserve < 1); a weapon without a magazine whose tank is empty; and,
	          for RefusedHold seconds, a reload (or trigger pull) refused for ink (the client refuses R
	          locally when the tank cannot pay for a round: Refused())
	  Reload  the magazine is empty but the tank still holds rounds and no reload runs ("RELOAD" + key)
	  Low     the tank at or below LowFraction (25 %); off again above LowRelease (no flicker at the edge)
	  None    otherwise, and always while splatted
	Not spammy: the state only changes on these edges; the screen pops a message once when it appears.

		InkWarningModel.new() -> Model
		model:Refused(now)                           -- a reload / shot refused for ink
		model:Update(input) -> Kind                  -- every frame
		InkWarningModel.text(kind) -> string?        -- "NO INK" / "RELOAD" (Low: no text since 2026-10-12)
]]

export type Kind = "None" | "Low" | "NoInk" | "Reload"

export type Input = {
	Alive: boolean,
	Ink: number?, -- tank ink (predicted when known)
	MaxInk: number?,
	Ammo: number?, -- rounds in the active magazine
	MagSize: number?, -- nil / 0 = the active weapon fires straight from the tank
	Reserve: number?, -- whole rounds the tank can still reload (nil = unknown)
	Reloading: boolean,
	Now: number,
}

export type Model = {
	Kind: Kind,
	Since: number, -- when Kind last changed
	Low: boolean, -- the hysteresis state
	RefusedAt: number,
	Refused: (self: Model, now: number) -> (),
	Update: (self: Model, input: Input) -> Kind,
}

local InkWarningModel = {}

InkWarningModel.LowFraction = 0.25
InkWarningModel.LowRelease = 0.32
InkWarningModel.EmptyFraction = 0.02 -- a tank below this is empty (weapons without a magazine)
InkWarningModel.RefusedHold = 1.4 -- seconds "NO INK" stays after a refused reload

-- (2026-10-12, user request: "remove the low ink text") Low keeps its place in the priority but shows no text
local TEXT: { [Kind]: string } = {
	NoInk = "NO INK",
	Reload = "RELOAD",
}

function InkWarningModel.text(kind: Kind): string?
	return TEXT[kind]
end

local function finite(value: number?): boolean
	return value ~= nil and value == value and value ~= math.huge and value ~= -math.huge
end

-- The message for one frame (pure; `low` = the hysteresis state, `refused` = within RefusedHold).
function InkWarningModel.classify(input: Input, low: boolean, refused: boolean): (Kind, boolean)
	local none: Kind, noInk: Kind, reload: Kind, lowInk: Kind = "None", "NoInk", "Reload", "Low"
	if not input.Alive then
		return none, false
	end
	local fraction: number? = nil
	if finite(input.Ink) and finite(input.MaxInk) and (input.MaxInk :: number) > 0 then
		fraction = math.clamp((input.Ink :: number) / (input.MaxInk :: number), 0, 1)
	end
	local isLow = low
	if fraction ~= nil then
		isLow = fraction <= InkWarningModel.LowFraction or (low and fraction < InkWarningModel.LowRelease)
	end
	if refused then
		return noInk, isLow
	end
	local magazine = finite(input.MagSize) and (input.MagSize :: number) > 0
	if magazine then
		local empty = not finite(input.Ammo) or (input.Ammo :: number) < 1
		if empty and not input.Reloading then
			local reserve = input.Reserve
			if finite(reserve) and (reserve :: number) < 1 then
				return noInk, isLow
			end
			return reload, isLow
		end
	elseif fraction ~= nil and fraction <= InkWarningModel.EmptyFraction then
		return noInk, isLow
	end
	if isLow then
		return lowInk, isLow
	end
	return none, isLow
end

local function refused(self: Model, now: number)
	self.RefusedAt = now
end

local function update(self: Model, input: Input): Kind
	local recent = input.Now - self.RefusedAt <= InkWarningModel.RefusedHold
	local kind: Kind, low: boolean = InkWarningModel.classify(input, self.Low, recent)
	self.Low = low
	if kind ~= self.Kind then
		self.Kind = kind
		self.Since = input.Now
	end
	return kind
end

function InkWarningModel.new(): Model
	return {
		Kind = "None",
		Since = 0,
		Low = false,
		RefusedAt = -math.huge,
		Refused = refused,
		Update = update,
	}
end

return InkWarningModel
