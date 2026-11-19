#!/usr/bin/env python3
"""The "Ooze" drip style for UIKit's UiFx (lobby plate drips, 2026-10-05).

Reads the live sources pulled from Studio (../received/) and writes code/DripMath.lua and code/UiFx.lua
(plus *.before.lua copies). Every edit is an exact anchor that must match once, so a changed source
fails loudly instead of being patched in the wrong place.
"""
import os
import shutil

HERE = os.path.dirname(os.path.abspath(__file__))
RECEIVED = os.path.join(HERE, "..", "received")
SOURCES = {
    "DripMath": "StarterPlayer.StarterPlayerScripts.Client.UI.UiFx.DripMath.lua",
    "UiFx": "StarterPlayer.StarterPlayerScripts.Client.UI.UiFx.lua",
}


def patch(name, edits):
    path = os.path.join(RECEIVED, SOURCES[name])
    text = open(path, encoding="utf-8").read()
    shutil.copyfile(path, os.path.join(HERE, name + ".before.lua"))
    for old, new in edits:
        count = text.count(old)
        assert count == 1, "%s: anchor matched %d times:\n%s" % (name, count, old)
        text = text.replace(old, new)
    open(os.path.join(HERE, name + ".lua"), "w", encoding="utf-8").write(text)
    print(name, "patched:", len(edits), "edits,", len(text.encode("utf-8")), "bytes")


DRIPMATH = [
    (
        """	Buttons rest HIDDEN (wave H user requirement 2026-10-04, Chat 33): hover / gamepad selection grow the
	drips out into the authored shape (with a small overshoot), leaving retracts them, a click pulls them
	up and drips them down fast past the authored length, a touch press drips them down fast. Panels rest
	on the authored shape (Intro oozes them in from short).
	Owner: Chat 30 (rest-hidden buttons: Chat 33).
]]""",
        """	Buttons rest HIDDEN (wave H user requirement 2026-10-04, Chat 33): hover / gamepad selection grow the
	drips out into the authored shape (with a small overshoot), leaving retracts them, a click pulls them
	up and drips them down fast past the authored length, a touch press drips them down fast. Panels rest
	on the authored shape (Intro oozes them in from short).
	Style "Ooze" (a button's DripStyle attribute / option; the lobby plates' droplets, 2026-10-05): the drips
	rest on the authored shape and, while hovered / selected, drip like a hanging drop (DripMath.Ooze).
	Owner: Chat 30 (rest-hidden buttons: Chat 33; Ooze: the lobby plate drips).
]]""",
    ),
    (
        """export type Kind = "Overshoot" | "Drop" | "Pull" | "Intro"
""",
        """export type Kind = "Overshoot" | "Drop" | "Pull" | "Intro"

export type Style = "Run" | "Ooze" -- Run: the kit default (see above); Ooze: see DripMath.Ooze
""",
    ),
    (
        """return DripMath
""",
        """-- "Ooze" for that exact value, else "Run" (the kit default): attribute values are untrusted.
function DripMath.styleOf(value: any): Style
	return if value == "Ooze" then "Ooze" else "Run"
end

--[[
	Ooze: while its button is hovered / selected a drip hangs like a drop of ink (the user's reference
	video, 2026-10-05): it runs slowly down past the authored length (Run, Sine Out: quick start, slowing
	at the bottom), hangs there (Hang), is pulled back up a little shorter than authored (Pull, Sine In:
	slow start, snapping up), rests (Rest), and runs down again: one cycle every ~3.9 s. Its first run
	starts at once from wherever the drip is (normally the authored shape). Each drip has its own lengths
	and a small Delay, so the drips of one button never move as one.
]]
DripMath.Ooze = table.freeze({
	Run = 1.3, -- seconds
	Hang = 0.4,
	Pull = 0.8,
	Rest = 1.4,
	Long = table.freeze({ 1.5, 1.62, 1.56, 1.66 }), -- stretch at the bottom of a run, per drip index
	Short = table.freeze({ 0.72, 0.68, 0.7, 0.66 }), -- stretch when pulled back up
	Delay = table.freeze({ 0, 0.35, 0.2, 0.5 }), -- seconds before a drip's first run
})

-- Seconds of one ooze cycle (run, hang, pull, rest).
function DripMath.oozePeriod(): number
	local ooze = DripMath.Ooze
	return ooze.Run + ooze.Hang + ooze.Pull + ooze.Rest
end

-- The stretch of drip `index`, `t` seconds after its button started oozing; its first run starts from
-- `from` (default: the authored shape).
function DripMath.oozeStretch(t: number, index: number, from: number?): number
	local ooze = DripMath.Ooze
	local i = ((math.max(1, math.floor(index)) - 1) % #ooze.Long) + 1
	local long, short = ooze.Long[i], ooze.Short[i]
	local start = if from ~= nil and from == from then from else DripMath.Shown
	local elapsed = t - ooze.Delay[i]
	if not (elapsed > 0) then
		return start
	end
	local period = DripMath.oozePeriod()
	local cycle = math.floor(elapsed / period)
	local phase = elapsed - cycle * period
	local top = if cycle == 0 then start else short
	if phase < ooze.Run then
		return top + (long - top) * math.sin(phase / ooze.Run * math.pi / 2)
	end
	phase -= ooze.Run
	if phase < ooze.Hang then
		return long
	end
	phase -= ooze.Hang
	if phase < ooze.Pull then
		return long + (short - long) * (1 - math.cos(phase / ooze.Pull * math.pi / 2))
	end
	return short
end

return DripMath
""",
    ),
]

UIFX = [
    (
        """	      (SelectionImageObject); on touch devices a transparent hit area brings small buttons up to
	      MinTouchSize px.
""",
        """	      (SelectionImageObject); on touch devices a transparent hit area brings small buttons up to
	      MinTouchSize px. A button whose DripStyle (option, else its "DripStyle" attribute) is "Ooze" keeps
	      its drips on the authored shape and oozes them while hovered / selected (DripMath.Ooze: down past
	      the authored length, hang, back up, rest, again); leaving / Reset bring them back to the shape.
""",
    ),
    (
        """	  UiFx.Drips(container, { RestHidden? }) -> DripSet?   buttons bind theirs RestHidden (the kit default for
	      every button); panels rest on the authored shape   :Extend() :Rest(delay?) :Splash(settleExtended?)
	      :Press() :Intro() :Snap(stretch?) :IsExtended() :IsHidden() :GetState()
""",
        """	  UiFx.Drips(container, { RestHidden?, Style? }) -> DripSet?   buttons bind theirs RestHidden (the kit
	      default for every button); panels rest on the authored shape; Style "Ooze" rests on the authored
	      shape and Extend oozes until Rest / Snap   :Extend() :Rest(delay?) :Splash(settleExtended?)
	      :Press() :Intro() :Snap(stretch?) :IsExtended() :IsHidden() :IsOozing() :GetState()
""",
    ),
    (
        """local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
""",
        """local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
""",
    ),
    (
        """	Drips: boolean?, -- default true (when Drip* children exist)
""",
        """	Drips: boolean?, -- default true (when Drip* children exist)
	DripStyle: DripMath.Style?, -- default: the button's "DripStyle" attribute, else "Run" (rest hidden)
""",
    ),
    (
        """	DripIntro = 0.45,
""",
        """	DripIntro = 0.45,
	OozeResume = 0.45, -- Ooze: a click's pull + drop + settle, then the ooze resumes (still hovered)
""",
    ),
    (
        """type DripFields = {
	Container: GuiObject,
	RestHidden: boolean,
	_items: { DripItem },
	_extended: boolean,
	_destroyed: boolean,
}

export type DripOptions = {
	RestHidden: boolean?, -- rest = hidden behind the art (buttons); default false = the authored shape (panels)
}
""",
        """type DripFields = {
	Container: GuiObject,
	RestHidden: boolean,
	Style: DripMath.Style,
	_items: { DripItem },
	_extended: boolean,
	_destroyed: boolean,
	_ooze: RBXScriptConnection?, -- the per-frame ooze while extended (Style "Ooze")
	_oozeToken: number,
}

export type DripOptions = {
	RestHidden: boolean?, -- rest = hidden behind the art (buttons); default false = the authored shape (panels)
	Style: DripMath.Style?, -- "Ooze": rests on the authored shape (RestHidden ignored), Extend oozes
}
""",
    ),
    (
        """-- The drips of `container` (children named Drip / Drip<n>), or nil when it has none. Cached: the first
-- call decides RestHidden (UiFx.Button binds a button's drips RestHidden before anything else).
""",
        """-- The drip's live stretch (its height over the authored one), e.g. halfway through a tween.
local function currentStretch(item: DripItem): number
	local rest, now = item.Rest.Size.Y, item.Image.Size.Y
	if rest.Scale ~= 0 then
		return now.Scale / rest.Scale
	elseif rest.Offset ~= 0 then
		return now.Offset / rest.Offset
	end
	return item.Stretch
end

local function stopOoze(set: DripSet)
	set._oozeToken += 1
	local connection = set._ooze
	if connection ~= nil then
		connection:Disconnect()
		set._ooze = nil
	end
end

-- Style "Ooze" while extended: every frame each drip takes its stretch from DripMath.oozeStretch, its
-- first run starting where it is. Reduced motion: the authored shape, nothing moves.
local function startOoze(set: DripSet)
	stopOoze(set)
	local starts: { number } = {}
	for index, item in set._items do
		starts[index] = currentStretch(item)
		cancelItem(item)
		item.Image.Visible = item.Visible
	end
	if UiFx.IsReducedMotion() then
		for _, item in set._items do
			snapItem(item, DripMath.Shown)
			item.Image.Visible = item.Visible
		end
		return
	end
	local began = os.clock()
	local function step()
		local elapsed = os.clock() - began
		for index, item in set._items do
			local stretch = DripMath.oozeStretch(elapsed, item.Index, starts[index])
			item.Stretch = stretch
			setPose(item.Image, DripMath.stretched(item.Rest, stretch))
		end
	end
	step()
	set._ooze = RunService.Heartbeat:Connect(step)
end

-- The drips of `container` (children named Drip / Drip<n>), or nil when it has none. Cached: the first
-- call decides RestHidden and Style (UiFx.Button binds a button's drips RestHidden, or with its
-- DripStyle, before anything else).
""",
    ),
    (
        """	local restHidden = options ~= nil and options.RestHidden == true
	local items: { DripItem } = {}
""",
        """	local style = DripMath.styleOf(if options ~= nil then options.Style else nil)
	local restHidden = style ~= "Ooze" and options ~= nil and options.RestHidden == true
	local items: { DripItem } = {}
""",
    ),
    (
        """	local set = setmetatable({
		Container = container,
		RestHidden = restHidden,
		_items = items,
		_extended = false,
		_destroyed = false,
	}, DripSet)
	dripSets[container] = set
	container.Destroying:Once(function()
		if dripSets[container] == set then
""",
        """	local set = setmetatable({
		Container = container,
		RestHidden = restHidden,
		Style = style,
		_items = items,
		_extended = false,
		_destroyed = false,
		_ooze = nil,
		_oozeToken = 0,
	}, DripSet)
	dripSets[container] = set
	container.Destroying:Once(function()
		stopOoze(set)
		if dripSets[container] == set then
""",
    ),
    (
        """function DripSet.Extend(self: DripSet)
	if self._destroyed or self._extended then
		return
	end
	self._extended = true
	for _, item in self._items do
""",
        """function DripSet.Extend(self: DripSet)
	if self._destroyed or self._extended then
		return
	end
	self._extended = true
	if self.Style == "Ooze" then
		startOoze(self) -- already on the authored shape: hover drips it
		return
	end
	for _, item in self._items do
""",
    ),
    (
        """function DripSet.Rest(self: DripSet, delay: number?)
	if self._destroyed then
		return
	end
	self._extended = false
""",
        """function DripSet.Rest(self: DripSet, delay: number?)
	if self._destroyed then
		return
	end
	stopOoze(self)
	self._extended = false
""",
    ),
    (
        """function DripSet.Splash(self: DripSet, settleExtended: boolean?)
	if self._destroyed then
		return
	end
	local extended = settleExtended == true
	self._extended = extended
""",
        """function DripSet.Splash(self: DripSet, settleExtended: boolean?)
	if self._destroyed then
		return
	end
	stopOoze(self)
	local extended = settleExtended == true
	self._extended = extended
	if self.Style == "Ooze" and extended and not UiFx.IsReducedMotion() then
		-- still hovered / selected after the click: the ooze resumes once the splash has settled
		local token = self._oozeToken
		task.delay(TIMING.OozeResume, function()
			if not self._destroyed and self._extended and self._oozeToken == token then
				startOoze(self)
			end
		end)
	end
""",
    ),
    (
        """function DripSet.Press(self: DripSet)
	if self._destroyed then
		return
	end
	self._extended = true
""",
        """function DripSet.Press(self: DripSet)
	if self._destroyed then
		return
	end
	stopOoze(self)
	self._extended = true
""",
    ),
    (
        """	if self._destroyed or self.RestHidden or UiFx.IsReducedMotion() then
		return
	end
	self._extended = false
	for _, item in self._items do
		snapItem(item, DripMath.stretchFor("Intro", item.Index))
""",
        """	if self._destroyed or self.RestHidden or UiFx.IsReducedMotion() then
		return
	end
	stopOoze(self)
	self._extended = false
	for _, item in self._items do
		snapItem(item, DripMath.stretchFor("Intro", item.Index))
""",
    ),
    (
        """function DripSet.Snap(self: DripSet, stretch: number?)
	if self._destroyed then
		return
	end
""",
        """function DripSet.Snap(self: DripSet, stretch: number?)
	if self._destroyed then
		return
	end
	stopOoze(self)
""",
    ),
    (
        """function DripSet.IsExtended(self: DripSet): boolean
	return self._extended
end

-- Each drip's current target stretch and visibility (specs, DevBridges).
function DripSet.GetState(self: DripSet): { Extended: boolean, RestHidden: boolean, Targets: { number }, Visible: { boolean } }
	local targets: { number } = {}
	local visible: { boolean } = {}
	for _, item in self._items do
		table.insert(targets, item.Stretch)
		table.insert(visible, item.Image.Visible)
	end
	return { Extended = self._extended, RestHidden = self.RestHidden, Targets = targets, Visible = visible }
end
""",
        """function DripSet.IsExtended(self: DripSet): boolean
	return self._extended
end

-- True while a Style "Ooze" set is oozing (hovered / selected).
function DripSet.IsOozing(self: DripSet): boolean
	return self._ooze ~= nil
end

-- Each drip's current target stretch (oozing: its live stretch) and visibility (specs, DevBridges).
function DripSet.GetState(
	self: DripSet
): { Extended: boolean, RestHidden: boolean, Style: DripMath.Style, Oozing: boolean, Targets: { number }, Visible: { boolean } }
	local targets: { number } = {}
	local visible: { boolean } = {}
	for _, item in self._items do
		table.insert(targets, item.Stretch)
		table.insert(visible, item.Image.Visible)
	end
	return {
		Extended = self._extended,
		RestHidden = self.RestHidden,
		Style = self.Style,
		Oozing = self._ooze ~= nil,
		Targets = targets,
		Visible = visible,
	}
end
""",
    ),
    (
        """	self._destroyed = true
	for _, item in self._items do
		cancelItem(item)
		setPose(item.Image, item.Rest)
""",
        """	self._destroyed = true
	stopOoze(self)
	for _, item in self._items do
		cancelItem(item)
		setPose(item.Image, item.Rest)
""",
    ),
    (
        """function UiFx.Button(button: GuiButton, options: ButtonOptions?): ButtonHandle
""",
        """-- A button's drip style: the DripStyle option, else the designer's "DripStyle" attribute.
local function dripStyleOf(button: GuiButton, options: ButtonOptions): DripMath.Style
	if options.DripStyle ~= nil then
		return DripMath.styleOf(options.DripStyle)
	end
	return DripMath.styleOf(button:GetAttribute("DripStyle"))
end

function UiFx.Button(button: GuiButton, options: ButtonOptions?): ButtonHandle
""",
    ),
    (
        """		_drips = if opts.Drips == false then nil else UiFx.Drips(button, { RestHidden = true }),
""",
        """		_drips = if opts.Drips == false
			then nil
			else UiFx.Drips(button, { RestHidden = true, Style = dripStyleOf(button, opts) }),
""",
    ),
    (
        """		drips:Snap() -- the rest: hidden behind the art
""",
        """		drips:Snap() -- the rest: hidden behind the art (Ooze: the authored shape)
""",
    ),
]

if __name__ == "__main__":
    patch("DripMath", DRIPMATH)
    patch("UiFx", UIFX)
