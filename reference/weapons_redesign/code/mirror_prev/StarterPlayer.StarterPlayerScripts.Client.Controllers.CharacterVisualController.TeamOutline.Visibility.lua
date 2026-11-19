--!strict
--[[
	TeamOutline/Visibility — is a teammate hidden from the camera? A small state machine fed with
	samples ("how many of the body points can the camera see"), with hysteresis so the outline never
	flickers (Chat 36, pure).

	  * Visible -> Hidden: every point blocked for HideSamples samples in a row.
	  * Hidden -> Visible: at least ClearPoints points (or all of them, when fewer) visible for
	    ShowSamples samples in a row ("clearly visible").
	  * Anything in between (part of the body peeking out) keeps the current state.
	A new track starts Visible: a teammate is never outlined before it was seen hidden.
]]

export type Rules = { HideSamples: number, ShowSamples: number, ClearPoints: number }

export type Track = {
	Hidden: boolean,
	HiddenRun: number, -- consecutive fully hidden samples while Visible
	ClearRun: number, -- consecutive clearly visible samples while Hidden
	Visible: number, -- points visible at the last sample
	Points: number, -- points tested at the last sample
}

local Visibility = {}

function Visibility.newTrack(): Track
	return { Hidden = false, HiddenRun = 0, ClearRun = 0, Visible = 0, Points = 0 }
end

function Visibility.reset(track: Track)
	track.Hidden = false
	track.HiddenRun = 0
	track.ClearRun = 0
	track.Visible = 0
	track.Points = 0
end

-- Feeds one sample (`visible` of `points` body points in view); returns whether the teammate counts
-- as hidden now.
function Visibility.sample(track: Track, visible: number, points: number, rules: Rules): boolean
	track.Visible = visible
	track.Points = points
	if points <= 0 then
		return track.Hidden
	end
	if track.Hidden then
		local clear = visible >= math.min(rules.ClearPoints, points)
		track.ClearRun = if clear then track.ClearRun + 1 else 0
		if track.ClearRun >= rules.ShowSamples then
			track.Hidden = false
			track.ClearRun = 0
			track.HiddenRun = 0
		end
	else
		track.HiddenRun = if visible == 0 then track.HiddenRun + 1 else 0
		if track.HiddenRun >= rules.HideSamples then
			track.Hidden = true
			track.HiddenRun = 0
			track.ClearRun = 0
		end
	end
	return track.Hidden
end

return table.freeze(Visibility)
