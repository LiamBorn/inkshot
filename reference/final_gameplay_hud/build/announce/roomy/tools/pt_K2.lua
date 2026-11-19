local K = _G.STRIP
local P = game:GetService("Players").LocalPlayer
local RS = game:GetService("ReplicatedStorage")
local t0 = os.clock()
local i
repeat
	task.wait(0.5)
	i = K.I()
until (P:GetAttribute("Deployed") == true and i and i.Visible and i.HudAllowed) or os.clock() - t0 > 24
local n, e = K.errors()
return K.J({ WaitedS = os.clock() - t0, Deployed = P:GetAttribute("Deployed"), Visible = i and i.Visible, HudAllowed = i and i.HudAllowed,
	Source = i and i.Source, ServerRole = RS:GetAttribute("ServerRole"), MatchPhase = RS:GetAttribute("MatchPhase"), Errors = n, LastErrors = e })

