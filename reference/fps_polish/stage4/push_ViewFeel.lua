-- fps_polish stage 4 (2026-11-12, the carry's grace): ViewFeel, 5 hunk(s). Paste into execute_luau (Edit).
local SES = game:GetService("ScriptEditorService")
local m = game.StarterPlayer.StarterPlayerScripts.Client.Controllers.CharacterVisualController.ViewFeel
local function sum(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return h end
local src = m.Source
if #src == 19617 and sum(src) == 604165972 then return "ViewFeel: already at 19617 / 604165972" end
if #src ~= 19054 or sum(src) ~= 2313370734 then return "STOP ViewFeel: not what this build left: " .. #src .. " / " .. sum(src) end
local H = {
	{ "\tRunning: boolean,\n\tTrigger: boolean, -- the trigger was down on the last step\n", "\tRunning: boolean,\n\tSlow: number, -- s under the Leave speed while the run still counts (Carry.Grace)\n\tTrigger: boolean, -- the trigger was down on the last step\n" },
	{ "\t\tRunning = false,\n\t\tTrigger = false,\n", "\t\tRunning = false,\n\t\tSlow = 0,\n\t\tTrigger = false,\n" },
	{ "\tstate.Run, state.RunV, state.RunTime, state.Running = 0, 0, 0, false\n\tstate.Trigger = false\n", "\tstate.Run, state.RunV, state.RunTime, state.Running = 0, 0, 0, false\n\tstate.Slow = 0\n\tstate.Trigger = false\n" },
	{ "\tlocal held = trigger or state.FireHold > 0 or input.Aiming > 0.05 or zoom > 0.02 or input.Reloading or input.Calm\n\tstate.Running = speed01 >= (if state.Running then CARRY.Leave else CARRY.From)\n\tif state.Running and not held and ViewFeel.part(\"Carry\") then\n", "\tlocal held = trigger or state.FireHold > 0 or input.Aiming > 0.05 or zoom > 0.02 or input.Reloading or input.Calm\n\t-- (2026-11-12, live pass) the body's own velocity (the root's AssemblyLinearVelocity) dips for a frame or two on\n\t-- seams and steps while the run goes on: only a slow-down that lasts Grace ends the run (each dip used to drop the\n\t-- gun out of the carry for half a second)\n\tif speed01 >= (if state.Running then CARRY.Leave else CARRY.From) then\n\t\tstate.Running, state.Slow = true, 0\n\telseif state.Running then\n\t\tstate.Slow += dt\n\t\tif state.Slow >= (CARRY.Grace or 0) then\n\t\t\tstate.Running = false\n\t\tend\n\tend\n\tif state.Running and not held and ViewFeel.part(\"Carry\") then\n" },
	{ "\t\tRunning = state.Running,\n\t\tFireHold = state.FireHold,\n", "\t\tRunning = state.Running,\n\t\tSlow = state.Slow,\n\t\tFireHold = state.FireHold,\n" },
}
for i, h in H do
	local a, b = string.find(src, h[1], 1, true)
	if a == nil or string.find(src, h[1], b + 1, true) ~= nil then return "STOP ViewFeel: hunk " .. i .. " is not there exactly once" end
	src = string.sub(src, 1, a - 1) .. h[2] .. string.sub(src, b + 1)
end
if #src ~= 19617 or sum(src) ~= 604165972 then return "STOP ViewFeel: result would be " .. #src .. " / " .. sum(src) end
local f, err = loadstring(src)
if f == nil then return "STOP ViewFeel: compile " .. tostring(err) end
SES:UpdateSourceAsync(m, function() return src end)
local now = m.Source
return "ViewFeel " .. #now .. " / " .. sum(now)
