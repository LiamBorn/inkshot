--!strict
--[[
	Fixture: a version-0 profile — the unversioned INKWAVE prototype layout (localStorage
	"inkwave.profile" = { name, level, xp, wins, matches, totalTurf, weapon } plus a merged settings
	object with INKWAVE DEFAULT_SETTINGS keys). Returned as a function so every spec gets a fresh copy.
	Owner: Chat 20.
]]

return function(): { [string]: any }
	return {
		name = "Inkling",
		level = 4,
		xp = 321,
		wins = 7,
		matches = 12,
		totalTurf = 9876.4,
		weapon = "roller",
		settings = {
			sensitivity = 1.4,
			padSensitivity = 0.9,
			invertY = true,
			fov = 90,
			quality = "medium",
			shadows = true,
			bloom = false,
			cameraShake = 0.5,
			showFps = true,
			master = 0.7,
			music = 0.3,
			sfx = 1,
			aimAssist = 0,
			aimAssistMouse = false,
		},
	}
end
