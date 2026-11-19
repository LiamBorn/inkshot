		-- (2026-10-10, the user's reference video: a wide, lively FPS view) CameraController/FirstPerson
		FovExtra = 38, -- horizontal degrees added to the FieldOfView setting (82 -> 120, ~88 vertical at 16:9) ...
		FovMaxHorizontal = 125, -- ... up to this (a wider setting stays as set)
		LeanStrafe = 3, -- degrees of roll into a strafe at BobSpeed
		LeanTurn = 5, -- degrees of roll into a turn at LeanTurnRate ...
		LeanTurnRate = 5, -- ... rad/s of yaw
		LeanMax = 8, -- degrees, both together
		LeanRate = 7, -- 1/s, damp lambda of the roll
		BobSpeed = 24, -- full head bob (and strafe lean) at this horizontal speed (the kid's top speed)
		BobFrequency = 0.125, -- steps per stud walked (8-stud strides: 3 steps/s at full speed)
		BobHeight = 0.08, -- studs the eye dips at each step
		BobSide = 0.04, -- studs side to side
		BobRoll = 0.5, -- degrees of roll with the sway
		BobRate = 7, -- 1/s, the bob fades in / out
