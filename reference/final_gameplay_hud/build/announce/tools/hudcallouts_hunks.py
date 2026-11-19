# The HudCallouts edits for the Final template (multi_edit hunks): each old string must match exactly once.
# Usage: python3 hudcallouts_hunks.py <before.lua> <after.lua> [hunks.json]
import json, sys

HUNKS = []
def hunk(old, new):
    HUNKS.append({"old_string": old, "new_string": new})

# E1: the header
hunk('''	  HudCallouts.inkName(teamId, palette?) -> string   the palette's ink name ("Magenta"); TeamConfig has no helper.
	  The match HUD's Store:TeamName(teamId) already reads the team folder's DisplayName (the same name).
]]''', '''	  HudCallouts.inkName(teamId, palette?) -> string   the palette's ink name ("Magenta"); TeamConfig has no helper.
	  The match HUD's Store:TeamName(teamId) already reads the team folder's DisplayName (the same name).
	(2026-10-21, FinalGameplayHUD: reference/final_gameplay_hud/build/announce/CHANGES.md; PLAN §7, D10 / D14 / D23) On a
	Design = "Final" template (read when it binds) the announcement plate (GameplayHUDNew.Final.Announce, lane A) shares
	this spot: the plate, the call-out, the kill banner and the countdown ring show one at a time, through attributes on
	the Screen frame: this module writes SpotCallout / SpotBanner / SpotCountdown, Announce writes SpotPlate /
	SpotPlateFlag. Without Design = "Final" nothing below applies.
	  - no SpecialPrompt pill: the special's prompt is Announce's lane B; the other notifications (GO!, OVERTIME!, Toast /
	    Banner texts) show in the call-out like the time call-outs (Rest alone, centred)
	  - :TeamCallout shows nothing (the plate shows the CTF flag lines); :Banner skips "Splat Streak xN" (D10)
	  - a kill-banner line never starts while a plate is up or the countdown runs, and gives way when a flag plate
	    comes in or the countdown starts (one that only just popped in shows again after the plate); the wait behind a
	    plate doesn't count toward going stale
	  - a call-out waits while a flag plate is up (any other plate gives way to it); a quest call-out waits for any plate
	  - the countdown ring waits while a plate, a call-out or a kill-banner line is up, and lands again after
]]''')

# E2: fields
hunk('''	_captured: { GuiObject }, -- parts this module captured for Fade (forgotten on Destroy)
}''', '''	_captured: { GuiObject }, -- parts this module captured for Fade (forgotten on Destroy)
	-- (2026-10-21, FinalGameplayHUD)
	_final: boolean, -- the screen's Design is "Final" (read when it bound): the plate shares the spot, no pill
	_calloutPending: Showing?, -- a call-out waiting for a flag plate to go
	_countdownHeld: boolean, -- the ring waited for the spot (it lands again when it comes back)
	_plateFreeAt: number, -- the last frame a plate was up (the banner's wait behind it doesn't go stale)
}''')

# E3: helpers before new()
hunk('''function HudCallouts.new(screenRoot: Instance): HudCallouts?
	local banner = Ui.gui(screenRoot, "KillBanner")''', '''-- (2026-10-21, FinalGameplayHUD) The shared spot's attributes on the Screen frame (Announce writes SpotPlate*).
local function plateUp(self: HudCallouts): boolean
	return self._final and self._root:GetAttribute("SpotPlate") == true
end

local function plateFlag(self: HudCallouts): boolean
	return self._final and self._root:GetAttribute("SpotPlateFlag") == true
end

local function setSpot(self: HudCallouts, name: string, value: boolean)
	if self._root:GetAttribute(name) ~= value then
		self._root:SetAttribute(name, value)
	end
end

-- What this module holds of the spot: a call-out (showing, or waiting for a flag plate), a kill-banner line, the
-- last-10-s countdown.
local function writeSpot(self: HudCallouts)
	if not self._final then
		return
	end
	setSpot(self, "SpotCallout", self._calloutShowing ~= nil or self._calloutPending ~= nil)
	setSpot(self, "SpotBanner", self._bannerShowing ~= nil)
	setSpot(self, "SpotCountdown", self._countdownValue ~= nil)
end

function HudCallouts.new(screenRoot: Instance): HudCallouts?
	local banner = Ui.gui(screenRoot, "KillBanner")''')

# E4: field defaults
hunk('''		_line = nil,
		_captured = {},
	}
	local self = setmetatable(fields, HudCallouts)''', '''		_line = nil,
		_captured = {},
		_final = false,
		_calloutPending = nil,
		_countdownHeld = false,
		_plateFreeAt = -math.huge,
	}
	local self = setmetatable(fields, HudCallouts)''')

# E5: detect Final when it binds
hunk('''	-- (2026-10-16, GameplayHUDNew) the new countdown and call-out, each detected on its own part
	setUpNew(self, gui)''', '''	-- (2026-10-16, GameplayHUDNew) the new countdown and call-out, each detected on its own part
	setUpNew(self, gui)
	-- (2026-10-21, FinalGameplayHUD) the Final template: the announcement plate shares the spot, no pill (lane B)
	self._final = gui ~= nil and gui:GetAttribute("Design") == "Final"''')

# E6: HasPrompt on Final (notifications go to the call-out)
hunk('''function HudCallouts.HasPrompt(self: HudCallouts): boolean
	return self._prompt ~= nil
end''', '''function HudCallouts.HasPrompt(self: HudCallouts): boolean
	-- (2026-10-21, FinalGameplayHUD) on Final the call-out shows the notifications
	return self._prompt ~= nil or (self._final and self._callout ~= nil)
end''')

# E7: Banner skips the streak line on Final
hunk('''	local lineKind = kind or "Feat"
	local showing = self._bannerShowing''', '''	local lineKind = kind or "Feat"
	if self._final and lineKind == "Streak" then
		return -- (2026-10-21, FinalGameplayHUD D10) the announcement plate shows every streak, the viewer's too
	end
	local showing = self._bannerShowing''')

# E8: stepBanner: the plate and the countdown hold the spot
hunk('''	local showing = self._bannerShowing
	if showing ~= nil and now >= showing.Ends + bannerOut(self, showing) then
		self._bannerShowing = nil
		self._bannerFreeAt = now + BANNER_GAP
		showing = nil
	end
	-- (2026-10-06) the time call-out holds the slot: nothing starts until it has gone, and the wait behind it
	-- doesn't count toward a line going stale
	if showing == nil and now >= self._bannerFreeAt and now >= self._calloutFreeAt then
		while #self._bannerQueue > 0 do
			local item = table.remove(self._bannerQueue, 1) :: Item
			if now - math.max(item.At, self._calloutFreeAt) <= bannerStale(self) then
				showing = { Text = item.Text, Kind = item.Kind, Started = now, Ends = now + bannerIn(self) + item.Hold, Priority = 0 }
				self._bannerShowing = showing
				Ui.setText(self._bannerTitle, item.Text)
				break
			end
		end
	end''', '''	local showing = self._bannerShowing
	-- (2026-10-21, FinalGameplayHUD D23) the announcement plate and the countdown hold the spot: a line showing gives
	-- way (a flag plate cut in: one that only just popped in shows again after it), none starts meanwhile, and the wait
	-- behind a plate doesn't count toward going stale
	local plate = plateUp(self)
	if plate then
		self._plateFreeAt = now
	end
	local held = plate or (self._final and (self._countdownValue ~= nil or self._calloutPending ~= nil))
	if showing ~= nil and held and now < showing.Ends then
		if plate and now - showing.Started < bannerIn(self) + BANNER_REPLAY then
			table.insert(self._bannerQueue, 1, { Text = showing.Text, Kind = showing.Kind, Hold = HudCallouts.BannerHold, Priority = 0, At = now })
			if #self._bannerQueue > BANNER_QUEUE then
				table.remove(self._bannerQueue)
			end
		end
		showing.Ends = now
		showing.Cut = true
	end
	if showing ~= nil and now >= showing.Ends + bannerOut(self, showing) then
		self._bannerShowing = nil
		self._bannerFreeAt = now + BANNER_GAP
		showing = nil
	end
	-- (2026-10-06) the time call-out holds the slot: nothing starts until it has gone, and the wait behind it
	-- doesn't count toward a line going stale
	if showing == nil and not held and now >= self._bannerFreeAt and now >= self._calloutFreeAt then
		while #self._bannerQueue > 0 do
			local item = table.remove(self._bannerQueue, 1) :: Item
			if now - math.max(item.At, self._calloutFreeAt, self._plateFreeAt) <= bannerStale(self) then
				showing = { Text = item.Text, Kind = item.Kind, Started = now, Ends = now + bannerIn(self) + item.Hold, Priority = 0 }
				self._bannerShowing = showing
				Ui.setText(self._bannerTitle, item.Text)
				writeSpot(self) -- (2026-10-21) at once: the plate looks before its next line
				break
			end
		end
	end''')

# E9: the ring waits for the spot (new countdown)
hunk('''local function stepCountdownNew(self: HudCallouts, countdown: GuiObject, value: number?, now: number)
	local burstAt = self._burstAt''', '''local function stepCountdownNew(self: HudCallouts, countdown: GuiObject, value: number?, now: number)
	-- (2026-10-21, FinalGameplayHUD D23) the ring waits while the plate, a call-out or a kill-banner line is up (no
	-- burst meanwhile), and lands again when it comes back
	if self._final and (plateUp(self) or self._calloutShowing ~= nil or self._bannerShowing ~= nil) then
		self._countdownHeld = value ~= nil
		setVisible(countdown, false)
		self._fades[countdown] = nil
		setVisible(self._burstRing, false)
		return
	end
	if self._countdownHeld then
		self._countdownHeld = false
		self._countdownEntered = now
	end
	local burstAt = self._burstAt''')

# E10: startCallout: a flag plate keeps the spot
hunk('''local function startCallout(self: HudCallouts, showing: Showing, now: number)
	-- (weekly quests) a quest call-out showing gives way and shows again after this one''', '''local function startCallout(self: HudCallouts, showing: Showing, now: number)
	-- (2026-10-21, FinalGameplayHUD) a flag line on the announcement plate keeps the spot: the call-out waits for it (the
	-- latest waiting wins); any other plate gives way to it (Announce cuts its line when SpotCallout turns on)
	if plateFlag(self) then
		self._calloutPending = showing
		writeSpot(self)
		return
	end
	self._calloutPending = nil
	-- (weekly quests) a quest call-out showing gives way and shows again after this one''')

hunk('''		line.Ends = now
		line.Cut = true -- (2026-10-09) out of the call-out's way quickly
	end
end''', '''		line.Ends = now
		line.Cut = true -- (2026-10-09) out of the call-out's way quickly
	end
	writeSpot(self) -- (2026-10-21) at once: the plate gives way before its next frame
end''')

# E11: TeamCallout does nothing on Final
hunk('''function HudCallouts.TeamCallout(self: HudCallouts, word: string, ink: Color3?, rest: string, now: number)
	local cleanWord = if type(word) == "string" then word else ""''', '''function HudCallouts.TeamCallout(self: HudCallouts, word: string, ink: Color3?, rest: string, now: number)
	if self._final then
		return -- (2026-10-21, FinalGameplayHUD N9) the announcement plate shows the CTF flag lines
	end
	local cleanWord = if type(word) == "string" then word else ""''')

# E12: a quest call-out waits for any plate
hunk('''	if showing == nil and now >= self._calloutFreeAt then
		while #self._questQueue > 0 do''', '''	if showing == nil and now >= self._calloutFreeAt and not plateUp(self) then -- (2026-10-21) not over a plate
		while #self._questQueue > 0 do''')

# E13: stepCallout starts the call-out that waited for a flag plate
hunk('''	local callout = self._callout
	if callout == nil then
		return
	end
	stepQuest(self, now) -- (weekly quests) frees an ended call-out, holds a quest call-out while its coins land''', '''	local callout = self._callout
	if callout == nil then
		return
	end
	local pending = self._calloutPending
	if pending ~= nil and not plateFlag(self) then
		-- (2026-10-21, FinalGameplayHUD) the flag plate has gone: the call-out that waited for it starts now
		local hold = pending.Ends - pending.Started
		pending.Started = now
		pending.Ends = now + hold
		startCallout(self, pending, now)
	end
	stepQuest(self, now) -- (weekly quests) frees an ended call-out, holds a quest call-out while its coins land''')

# E14: Notify on Final: no pill; notes become call-outs
hunk('''-- Queues a small notification (`priority` 0; the special's is 2 and cuts in).
function HudCallouts.Notify(self: HudCallouts, text: string, now: number, hold: number?, priority: number?)
	if self._prompt == nil or text == "" then
		return
	end''', '''-- (2026-10-21, FinalGameplayHUD) A notification as a call-out (Rest alone, centred; the latest wins); the same words
-- again while they show are shown longer.
local function noteCallout(self: HudCallouts, text: string, now: number, hold: number?)
	if self._callout == nil then
		return
	end
	local seconds = hold or HudCallouts.CalloutHold
	local showing = self._calloutShowing
	if showing ~= nil and showing.Kind == "Note" and showing.Text == text and now < showing.Ends then
		showing.Ends = math.max(showing.Ends, now + seconds)
		return
	end
	startCallout(self, { Text = text, Kind = "Note", Started = now, Ends = now + calloutIn(self) + seconds, Priority = 0 }, now)
end

-- Queues a small notification (`priority` 0; the special's is 2 and cuts in).
function HudCallouts.Notify(self: HudCallouts, text: string, now: number, hold: number?, priority: number?)
	if self._final then
		-- (2026-10-21, FinalGameplayHUD D14) no pill: the special's prompt is the announcements' lane B; the other
		-- notifications show in the call-out
		if (priority or 0) < 2 and text ~= "" then
			noteCallout(self, text, now, hold)
		end
		return
	end
	if self._prompt == nil or text == "" then
		return
	end''')

# E15: stepPrompt: no special prompt on Final
hunk('''	if was ~= nil and ready and not was then
		self:Notify(HudCallouts.specialText(state.SpecialKey), now, HudCallouts.SpecialHold, 2)''', '''	if was ~= nil and ready and not was and not self._final then -- (2026-10-21) Final: lane B instead
		self:Notify(HudCallouts.specialText(state.SpecialKey), now, HudCallouts.SpecialHold, 2)''')

# E16: Step writes the spot
hunk('''	stepCountdown(self, now, state)
	stepCallout(self, now, state)
	stepPrompt(self, now, state)
end''', '''	stepCountdown(self, now, state)
	stepCallout(self, now, state)
	stepPrompt(self, now, state)
	writeSpot(self) -- (2026-10-21, FinalGameplayHUD) what this module holds of the shared spot
end''')

# E17: Reset
hunk('''	table.clear(self._questQueue)
	table.clear(self._questInbox)
	self._questShowing = nil
	setVisible(self._questText, false)
	setVisible(self._questReward, false)
end

export type Inspection = {''', '''	table.clear(self._questQueue)
	table.clear(self._questInbox)
	self._questShowing = nil
	setVisible(self._questText, false)
	setVisible(self._questReward, false)
	-- (2026-10-21, FinalGameplayHUD) nothing waiting for the spot
	self._calloutPending = nil
	self._countdownHeld = false
	self._plateFreeAt = -math.huge
	writeSpot(self)
end

export type Inspection = {''')

# E18: Inspection type + Inspect
hunk('''	CalloutInk: string?,
}''', '''	CalloutInk: string?,
	-- (2026-10-21, FinalGameplayHUD; nil without it) a Final template; the call-out waiting for a flag plate; the ring
	-- waiting for the spot
	Final: boolean?,
	CalloutPending: string?,
	CountdownHeld: boolean?,
}''')

hunk('''		CalloutInk = if calloutShowing ~= nil and calloutShowing.Ink ~= nil then (calloutShowing.Ink :: Color3):ToHex() else nil,
	}
end''', '''		CalloutInk = if calloutShowing ~= nil and calloutShowing.Ink ~= nil then (calloutShowing.Ink :: Color3):ToHex() else nil,
		Final = if self._final then true else nil,
		CalloutPending = if self._calloutPending ~= nil then (self._calloutPending :: Showing).Text else nil,
		CountdownHeld = if self._final then self._countdownHeld else nil,
	}
end''')

# E19: Destroy clears the spot attributes
hunk('''	self._questText = nil
	self._questReward = nil
end

return HudCallouts''', '''	self._questText = nil
	self._questReward = nil
	-- (2026-10-21, FinalGameplayHUD) this module's side of the shared spot
	if self._final then
		for _, name in { "SpotCallout", "SpotBanner", "SpotCountdown" } do
			self._root:SetAttribute(name, nil)
		end
	end
	self._calloutPending = nil
end

return HudCallouts''')

if __name__ == "__main__":
    src = open(sys.argv[1], encoding="utf-8").read()
    out = src
    for h in HUNKS:
        n = out.count(h["old_string"])
        if n != 1:
            raise SystemExit("hunk matches %d times: %r" % (n, h["old_string"][:80]))
        out = out.replace(h["old_string"], h["new_string"])
    open(sys.argv[2], "w", encoding="utf-8").write(out)
    if len(sys.argv) > 3:
        json.dump(HUNKS, open(sys.argv[3], "w", encoding="utf-8"), indent=1)
    h = 0
    for b in out.encode("utf-8"):
        h = (h * 31 + b) % 4294967296
    print(len(HUNKS), "hunks;", len(out.encode("utf-8")), h)
