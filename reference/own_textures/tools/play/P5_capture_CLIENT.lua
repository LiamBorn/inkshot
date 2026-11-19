-- own-textures playtest: Client. One moment of the side by side: clear, burst every cell (old and new in the same
-- frame), wait AGE seconds, freeze both rigs (ParticleEmitter TimeScale 0), and report where the cells are on screen.
-- Then screen_capture, then P5b (unfreeze). Edit AGE per capture.
local AGE = 0.06
local R = _G.OwnTexRig
assert(R, "rig not set up")
R.Freeze(false)
R.Clear()
task.wait(0.05)
local played = R.Burst()
local t0 = os.clock()
task.wait(AGE)
R.Freeze(true)
return string.format("burst %d sets, frozen at %.3fs\n%s", played, os.clock() - t0, R.Screen())
