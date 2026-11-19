--!strict
--[[
	FeedLook — (2026-10-16, user request; GameplayHUDNew, reference/gameplay_hud_new/PLAN.md §7 "Kill feed", D25) the kill
	feed's gold / red looks. A child of Screens/GameplayScreen; GameplayScreen.StripFeed calls kindOf and pop:
	  Normal   every row that isn't about the viewer, teammates' splats included
	  Mine     the viewer's splat: gold (#ffe36b -> #ffb31a), dark names and gun (#1d1230)
	  Died     the viewer splatted (by anyone, or by themself): red (#ff5d67 -> #d41f35), white names
	Mine and Died pop x1.08 as they arrive (PopDelay s in, as the slide settles; real time).
	(2026-10-29, old HUD cleanup stage 8a: reference/final_gameplay_hud/build/cleanup/strip/stage8a/NOTES.md) The pills
	this drew went with GameplayScreen's pill feed (every kill feed is the strip feed): their capture / apply / hold on the
	row clone's own parts (its gradient, Outline's edge, its UIShadow glow, the names' outlines), nameColor, edgeOf, the
	KillFeed FeedColors switch (enabled; kindOf still returns "Off" when its `enabled` is false) and the glow's sizes
	(GlowBlur / GlowSpread). iconColor and Looks stay (the gold / red colours; no game caller after this stage).

	FeedLook.kindOf(item, localId?, enabled?) -> Kind          pure
	FeedLook.pop(age, kind, reduced?) -> number                pure: the arrival pop's scale
	FeedLook.iconColor(kind) -> (Color3, number)               the gun sketch / pictogram colour and transparency
	FeedLook.Looks                                             the gold and red looks
]]

export type Kind = "Normal" | "Mine" | "Died" | "Off"

export type Look = {
	Top: Color3,
	Bottom: Color3,
	Edge: Color3,
	Glow: Color3,
	GlowTransparency: number,
	Names: Color3,
	NameOutline: boolean,
	Icon: Color3,
	IconTransparency: number,
}

local FeedLook = {}

local WHITE = Color3.new(1, 1, 1)
local INK = Color3.fromRGB(29, 18, 48) -- #1d1230: the gold pill's names and gun

FeedLook.Looks = table.freeze({
	Mine = table.freeze({
		Top = Color3.fromRGB(255, 227, 107), -- #ffe36b
		Bottom = Color3.fromRGB(255, 179, 26), -- #ffb31a
		Edge = Color3.fromRGB(255, 246, 196), -- #fff6c4
		Glow = Color3.fromRGB(255, 196, 40),
		GlowTransparency = 0.35,
		Names = INK,
		NameOutline = false,
		Icon = INK,
		IconTransparency = 0.15,
	} :: Look),
	Died = table.freeze({
		Top = Color3.fromRGB(255, 93, 103), -- #ff5d67
		Bottom = Color3.fromRGB(212, 31, 53), -- #d41f35
		Edge = Color3.fromRGB(255, 210, 214), -- #ffd2d6
		Glow = Color3.fromRGB(255, 50, 70),
		GlowTransparency = 0.4,
		Names = WHITE,
		NameOutline = true,
		Icon = WHITE,
		IconTransparency = 0,
	} :: Look),
})
FeedLook.Pop = 1.08
FeedLook.PopDelay = 0.2 -- s after the row arrived
FeedLook.PopUp, FeedLook.PopDown = 0.06, 0.16 -- s (full speed: feedback, not decoration)

local function lookOf(kind: Kind): Look?
	return if kind == "Mine" or kind == "Died" then (FeedLook.Looks :: any)[kind] else nil
end

-- A feed item's look: the viewer splatted (or splatted themself) = Died, the viewer's splat = Mine, else Normal; Off when
-- `enabled` is false (the pills' FeedColors switch passed it; StripFeed passes true). `item` is a FeedModel line
-- (VictimId, KillerId, HasKiller).
function FeedLook.kindOf(item: { [string]: any }, localId: number?, enabled: boolean?): Kind
	if enabled == false then
		return "Off"
	end
	if localId == nil then
		return "Normal"
	end
	if item.VictimId == localId then
		return "Died"
	end
	if item.HasKiller == true and item.KillerId == localId then
		return "Mine"
	end
	return "Normal"
end

local function outQuart(u: number): number
	return 1 - (1 - u) ^ 4
end

local function outCubic(u: number): number
	return 1 - (1 - u) ^ 3
end

-- The arrival pop `age` s after the row arrived: 1 -> Pop -> 1 (Mine / Died only; none with reduced motion).
function FeedLook.pop(age: number, kind: Kind, reduced: boolean?): number
	if reduced or (kind ~= "Mine" and kind ~= "Died") then
		return 1
	end
	local t = age - FeedLook.PopDelay
	if t ~= t or t <= 0 or t >= FeedLook.PopUp + FeedLook.PopDown then
		return 1
	end
	if t < FeedLook.PopUp then
		return 1 + (FeedLook.Pop - 1) * outQuart(t / FeedLook.PopUp)
	end
	return FeedLook.Pop + (1 - FeedLook.Pop) * outCubic((t - FeedLook.PopUp) / FeedLook.PopDown)
end

-- The gun sketch's / pictogram's colour and transparency.
function FeedLook.iconColor(kind: Kind): (Color3, number)
	local look = lookOf(kind)
	if look ~= nil then
		return look.Icon, look.IconTransparency
	end
	return WHITE, 0
end

return FeedLook
