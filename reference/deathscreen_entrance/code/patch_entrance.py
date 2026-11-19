#!/usr/bin/env python3
"""Exact-text edits: received/SplattedScreen.lua -> new/SplattedScreen.lua (the Deathscreen card's entrance)."""
import sys

src_path, dst_path = sys.argv[1], sys.argv[2]
s = open(src_path).read()


def sub(old, new):
    global s
    n = s.count(old)
    if n != 1:
        sys.exit(f"expected 1 match, found {n}: {old[:90]!r}")
    s = s.replace(old, new)


# 1. header
sub("""	drops keep their shape (gooDripLength).
]]
""", """	drops keep their shape (gooDripLength).
	(2026-10-08, user request: "when a user gets killed tween/animate the spectating UI") The Deathscreen layout's card
	comes in part by part as the goo opens, instead of springing in as one block (cardMotion, ENTRANCE): the jelly
	splat lands with a wobble, the killer's name slams down onto it, the droplet flicks out of it, "SPLATTED BY"
	drops in swinging, the avatar well rolls in from the left and the countdown from the right, "Respawn" rises
	under the countdown, then the Super Jump hint slides up. Once in, the card idles: the splat breathes, the name
	and the tag sway, the wells bob. Reduced motion: the same stagger as plain fades. Group 310 is unchanged.
]]
""")

# 2. constants
sub("""local GOO_FEATHER = 0.015 -- the flood panels' soft edge at full size (thinner than the frame's band)
""", """local GOO_FEATHER = 0.015 -- the flood panels' soft edge at full size (thinner than the frame's band)
-- (2026-10-08) The Deathscreen card's entrance, part by part (seconds after the splat; the goo opens 0.08-0.43 s):
-- At = start, Time = length. Roles: Splat (the jelly splat, its outline and glosses, moved as one group), Name,
-- Droplet, Tag ("SPLATTED BY"), Avatar, Countdown, Label ("Respawn"), Hint (the Super Jump hint), Card (other parts).
local ENTRANCE: { [string]: { At: number, Time: number } } = {
	Splat = { At = 0.18, Time = 0.6 }, -- lands: 0 -> 1 with a jelly wobble, turning -14 -> 0 deg
	Name = { At = 0.3, Time = 0.42 }, -- slams down from 1.9x
	Tag = { At = 0.4, Time = 0.5 }, -- drops in from above, swinging
	Droplet = { At = 0.42, Time = 0.45 }, -- flicks out of the splat to its spot
	Avatar = { At = 0.5, Time = 0.55 }, -- rolls in from the left
	Countdown = { At = 0.6, Time = 0.55 }, -- rolls in from the right
	Label = { At = 0.78, Time = 0.4 }, -- rises under the countdown
	Hint = { At = 1.0, Time = 0.5 }, -- slides up
	Card = { At = 0.18, Time = 0.45 }, -- any other card part: fades in with the splat
}
local IDLE_RAMP = 0.6 -- s after its entrance over which a part's idle motion fades in (no jump)
local SPLAT_PARTS = { Splat = true, SplatOutline = true, LeftGloss = true, BottomGloss = true, TopGloss = true }
local CARD_ROLES = { KillerName = "Name", Droplet = "Droplet", SplattedBy = "Tag", AvatarWell = "Avatar", Countdown = "Countdown" }
""")

# 3. types
sub("""	RespawnLabel: GuiObject?, -- "Respawn" / "Respawn Now" / "Respawning..."
	RespawnLabelScale: UIScale?,
}
""", """	RespawnLabel: GuiObject?, -- "Respawn" / "Respawn Now" / "Respawning..."
	RespawnLabelScale: UIScale?,
	-- (2026-10-08) the Deathscreen card's entrance: each part's role and authored place
	Entrance: { EntrancePart },
	SplatCentre: Vector2, -- the splat's authored centre (card scale units): the splat group turns and scales about it
	CardAspect: number, -- the card's width / height (turning the splat group keeps its shape)
	HintHome: UDim2,
}

-- (2026-10-08) One part of the Deathscreen card's entrance.
export type EntrancePart = {
	Part: GuiObject,
	Role: string,
	Home: UDim2,
	HomeRotation: number,
	Scale: UIScale?, -- nil: the part keeps its own scale (RespawnLabel's ready pop)
}

-- (2026-10-08) A card part's motion `t` s after the splat (cardMotion): Scale (UIScale), X / Y (offset in its
-- parent's scale units), Rotation (degrees added to its authored rotation), Alpha (0 hidden .. 1 shown) and Travel
-- (the droplet: 0 = at the splat's centre, 1 = its spot).
export type Motion = { Scale: number, X: number, Y: number, Rotation: number, Alpha: number, Travel: number }
""")

sub("""	Avatar: string?, -- (2026-10-06) the headshot shown on the AvatarWell ("" = the person icon)
}
""", """	Avatar: string?, -- (2026-10-06) the headshot shown on the AvatarWell ("" = the person icon)
	Entered: boolean?, -- (2026-10-08) the Deathscreen card's entrance has finished (nil: Group 310 / no screen)
}
""")

# 4. pure motion (after gooScale)
sub("""-- (2026-10-07) A Deathscreen drip's length factor (1 = as drawn)""", """-- (2026-10-08) A damped jelly spring 0 -> 1 over p in [0, 1]: overshoots to ~1.18, dips, settles (exactly 1 at 1).
local function jelly(p: number): number
	if p >= 1 then
		return 1
	end
	return 1 - math.exp(-6 * p) * math.cos(11 * p)
end

-- (2026-10-08) The Deathscreen card part `role`'s motion `t` seconds after the splat: its entrance (ENTRANCE), then
-- a small idle motion ramped in over IDLE_RAMP. `reduced` (reduced motion): no movement, only the staggered fades.
function DeathScreenModule.cardMotion(role: string, t: number, reduced: boolean?): Motion
	local timing = ENTRANCE[role] or ENTRANCE.Card
	local p = Easing.progress(t, timing.At, timing.Time)
	local motion: Motion = { Scale = 1, X = 0, Y = 0, Rotation = 0, Alpha = math.clamp(p * 3, 0, 1), Travel = 1 }
	if role == "Splat" or role == "Droplet" then
		motion.Alpha = math.clamp(p * 4, 0, 1)
	elseif role == "Label" then
		motion.Alpha = math.clamp(p * 2.5, 0, 1)
	elseif role == "Hint" then
		motion.Alpha = math.clamp(p * 2, 0, 1)
	end
	if reduced then
		return motion
	end
	local rest = 1 - Easing.outCubic(p)
	if role == "Splat" then
		motion.Scale = jelly(p)
		motion.Rotation = -14 * rest
	elseif role == "Name" then
		motion.Scale = Easing.lerp(1.9, 1, Easing.outBack(p, 1.7)) -- dips a little under 1: the slam squashes
		motion.Rotation = 6 * rest
	elseif role == "Droplet" then
		local fly = Easing.outBack(p, 2)
		motion.Travel = fly
		motion.Scale = Easing.lerp(0.2, 1, fly)
	elseif role == "Tag" then
		motion.Y = -0.18 * (1 - Easing.outBack(p, 2.2))
		motion.Rotation = -16 * (1 - Easing.outBack(p, 2.6))
	elseif role == "Avatar" or role == "Countdown" then
		local side = if role == "Avatar" then -1 else 1
		motion.X = side * 0.14 * (1 - Easing.outBack(p, 1.6))
		motion.Rotation = side * 150 * rest -- rolls in
		motion.Scale = Easing.lerp(0.55, 1, Easing.outBack(p, 2))
	elseif role == "Label" then
		motion.Y = 0.08 * rest
	elseif role == "Hint" then
		local rise = Easing.outBack(p, 1.6)
		motion.Y = 0.05 * (1 - rise)
		motion.Scale = Easing.lerp(0.9, 1, rise)
	end
	-- idle (the label bobs with the countdown it sits under)
	local idleTiming = if role == "Label" then ENTRANCE.Countdown else timing
	local ramp = math.clamp((t - idleTiming.At - idleTiming.Time) / IDLE_RAMP, 0, 1)
	if ramp > 0 then
		local turn = 2 * math.pi * t
		if role == "Splat" then
			motion.Scale *= 1 + 0.02 * ramp * math.sin(turn * 0.9)
		elseif role == "Name" then
			motion.Rotation += 1.2 * ramp * math.sin(turn * 0.45)
		elseif role == "Tag" then
			motion.Rotation += 1.5 * ramp * math.sin(turn * 0.6 + 1)
		elseif role == "Droplet" then
			motion.Y += 0.016 * ramp * math.sin(turn * 0.9 + 0.5)
		elseif role == "Avatar" then
			motion.Y += 0.016 * ramp * math.sin(turn * 0.7)
		elseif role == "Countdown" or role == "Label" then
			motion.Y += 0.016 * ramp * math.sin(turn * 0.7 + math.pi)
		end
	end
	return motion
end

-- (2026-10-08) Seconds after the splat when the whole Deathscreen entrance has finished (the hint is last).
function DeathScreenModule.entranceEnd(): number
	local last = 0
	for _, timing in ENTRANCE do
		last = math.max(last, timing.At + timing.Time)
	end
	return last
end

-- (2026-10-07) A Deathscreen drip's length factor (1 = as drawn)""")

# 5. build(): collect the entrance parts
sub("""	local avatarClip = guiChild(guiChild(banner, "AvatarWell"), "AvatarClip")

	local view: View = {""", """	local avatarClip = guiChild(guiChild(banner, "AvatarWell"), "AvatarClip")
	-- (2026-10-08) Deathscreen: the card's parts and their authored places for the entrance
	local entrance: { EntrancePart } = {}
	local splatCentre = Vector2.new(0.5, 0.5)
	local cardAspect = 1
	if deathscreen and banner ~= nil then
		local splat = imageChild(banner, "Splat")
		if splat ~= nil then
			splatCentre = Vector2.new(splat.Position.X.Scale, splat.Position.Y.Scale)
		end
		local aspect = banner:FindFirstChildOfClass("UIAspectRatioConstraint")
		if aspect ~= nil and aspect.AspectRatio > 0 then
			cardAspect = aspect.AspectRatio
		elseif banner.AbsoluteSize.X > 0 and banner.AbsoluteSize.Y > 0 then
			cardAspect = banner.AbsoluteSize.X / banner.AbsoluteSize.Y
		end
		for _, piece in banner:GetChildren() do
			if piece:IsA("GuiObject") and piece ~= prompt then
				local role = if piece == respawnLabel then "Label" elseif SPLAT_PARTS[piece.Name] then "Splat" else CARD_ROLES[piece.Name] or "Card"
				table.insert(entrance, {
					Part = piece,
					Role = role,
					Home = piece.Position,
					HomeRotation = piece.Rotation,
					Scale = if role == "Label" then nil else uiScale(piece, "EnterScale"),
				})
			end
		end
	end

	local view: View = {""")

sub("""		RespawnLabelScale = if respawnLabel ~= nil then uiScale(respawnLabel, "PromptScale") else nil,
	}
""", """		RespawnLabelScale = if respawnLabel ~= nil then uiScale(respawnLabel, "PromptScale") else nil,
		Entrance = entrance,
		SplatCentre = splatCentre,
		CardAspect = cardAspect,
		HintHome = hint.Position,
	}
""")

# 6. the entrance step (before Step)
sub("""function DeathScreenModule.Step(self: DeathScreen, frame: FrameInfo)""", """-- (2026-10-08) The Deathscreen card part by part (cardMotion): places, turns, scales and fades each part from its
-- authored place; the splat group turns and scales about the splat's centre, the droplet flies out of it.
local function stepEntrance(view: View, t: number, reduced: boolean)
	local centre = view.SplatCentre
	local aspect = view.CardAspect
	for _, item in view.Entrance do
		local motion = DeathScreenModule.cardMotion(item.Role, t, reduced)
		local part = item.Part
		local home = item.Home
		local x, y = home.X.Scale, home.Y.Scale
		local rotation = item.HomeRotation + motion.Rotation
		if item.Role == "Splat" then
			-- the group's offset from the splat's centre, scaled and turned in pixel space (the card's aspect)
			local ox, oy = (x - centre.X) * motion.Scale * aspect, (y - centre.Y) * motion.Scale
			local angle = math.rad(motion.Rotation)
			local cos, sin = math.cos(angle), math.sin(angle)
			x = centre.X + (ox * cos - oy * sin) / aspect
			y = centre.Y + ox * sin + oy * cos
		elseif item.Role == "Droplet" then
			x = centre.X + (x - centre.X) * motion.Travel
			y = centre.Y + (y - centre.Y) * motion.Travel
		end
		local position = UDim2.new(x + motion.X, home.X.Offset, y + motion.Y, home.Y.Offset)
		if part.Position ~= position then
			part.Position = position
		end
		if part.Rotation ~= rotation then
			part.Rotation = rotation
		end
		local scale = item.Scale
		if scale ~= nil then
			scale.Scale = math.max(0.001, motion.Scale)
		end
		if item.Role ~= "Label" then -- (stepPrompt fades the label with its waiting dim)
			fade(view, part, 1 - motion.Alpha)
		end
	end
end

function DeathScreenModule.Step(self: DeathScreen, frame: FrameInfo)""")

# 7. Step: the card and the hint
sub("""	-- Card: spring in.
	local cardIn = Easing.progress(t, CARD_IN, CARD_TIME)
	local banner = view.Banner
	if banner ~= nil then
		banner.Visible = cardIn > 0""", """	-- Card: spring in (2026-10-08: the Deathscreen card comes in part by part)
	local cardIn = Easing.progress(t, CARD_IN, CARD_TIME)
	local banner = view.Banner
	local reduced = UiFx.IsReducedMotion()
	if banner ~= nil and #view.Entrance > 0 then
		banner.Visible = t > ENTRANCE.Splat.At
		if view.BannerScale ~= nil then
			view.BannerScale.Scale = 1
		end
		banner.Rotation = 0
		stepEntrance(view, t, reduced)
	elseif banner ~= nil then
		banner.Visible = cardIn > 0""")

sub("""	-- Super Jump hint
	local hintIn = Easing.progress(t, HINT_IN, HINT_TIME)
	local hint = view.Hint
	hint.Visible = hintIn > 0
	if hint.Visible then""", """	-- Super Jump hint (2026-10-08: on the Deathscreen it slides up after the card)
	local hintIn = Easing.progress(t, HINT_IN, HINT_TIME)
	local hint = view.Hint
	if view.Layout == "Deathscreen" then
		local motion = DeathScreenModule.cardMotion("Hint", t, reduced)
		hint.Visible = motion.Alpha > 0
		if hint.Visible then
			local home = view.HintHome
			hint.Position = UDim2.new(home.X.Scale + motion.X, home.X.Offset, home.Y.Scale + motion.Y, home.Y.Offset)
			view.HintScale.Scale = math.max(0.001, motion.Scale)
			fade(view, hint, 1 - motion.Alpha)
		end
	else
		hint.Visible = hintIn > 0
	end
	if hint.Visible and view.Layout ~= "Deathscreen" then""")

# 8. stepPrompt: the label fades with its own entrance
sub("""		local cardAmount = 1 - math.clamp(Easing.progress(t, CARD_IN, CARD_TIME) * 2.5, 0, 1)
		local dim = if state == "Waiting" and not respawning then WAITING_DIM else 0
		fade(view, label, 1 - (1 - cardAmount) * (1 - dim))""", """		-- (2026-10-08) it rises in with the card's entrance (stepEntrance places it)
		local cardAmount = 1 - DeathScreenModule.cardMotion("Label", t, UiFx.IsReducedMotion()).Alpha
		local dim = if state == "Waiting" and not respawning then WAITING_DIM else 0
		fade(view, label, 1 - (1 - cardAmount) * (1 - dim))""")

# 9. Inspect
sub("""		Avatar = if view ~= nil and view.Photo ~= nil then (view.Photo :: ImageLabel).Image else nil,
	}
end
""", """		Avatar = if view ~= nil and view.Photo ~= nil then (view.Photo :: ImageLabel).Image else nil,
		Entered = if view ~= nil and #view.Entrance > 0
			then self._lastNow - self._shownAt >= DeathScreenModule.entranceEnd()
			else nil,
	}
end
""")

open(dst_path, "w").write(s)
print("ok")
