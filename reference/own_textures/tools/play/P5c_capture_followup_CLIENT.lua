-- follow-up capture: one set at one moment, frozen (SET, AGE)
local SET, AGE = "Surface", 0.1
local R = _G.OwnTexRig
R.Freeze(false)
R.Clear()
task.wait(0.05)
local played = R.Burst(SET)
local t0 = os.clock()
task.wait(AGE)
R.Freeze(true)
return string.format("%s burst %d, frozen at %.3fs\n%s", SET, played, os.clock() - t0, R.Screen(SET))
