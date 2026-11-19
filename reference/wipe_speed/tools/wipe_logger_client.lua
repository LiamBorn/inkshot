-- (2026-11-06, reference/wipe_speed) Play-mode CLIENT logger: times every splat wipe on the InkSplatterScreen from the
-- outside (no require: execute_luau can't require modules in Play). Results go to the LocalPlayer attribute WipeLog:
-- one line per wipe: covered (backdrop sealed), hole (hole first drawn), done (screen off), all in real s from start.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local player = Players.LocalPlayer
local pg = player:WaitForChild("PlayerGui")
player:SetAttribute("WipeLog", "")
local old = _G.WipeLoggerConn
if old ~= nil then
	old:Disconnect()
end
local log = {}
local function push(s: string)
	table.insert(log, s)
	player:SetAttribute("WipeLog", table.concat(log, "\n"))
end
local state: any = { On = false }
_G.WipeLoggerConn = RunService.RenderStepped:Connect(function()
	local gui = pg:FindFirstChild("InkSplatterScreen")
	if gui == nil then
		return
	end
	local root = gui:FindFirstChild("Screen")
	local wipe = if root ~= nil then root:FindFirstChild("SplatWipe") else nil
	if wipe == nil then
		return
	end
	local now = os.clock()
	local on = gui.Enabled and wipe.Visible
	if on and not state.On then
		local cover = wipe:FindFirstChild("Cover1")
		state = { On = true, T0 = now, Ink = if cover ~= nil then cover.ImageColor3 else nil }
		player:SetAttribute("WipeStartedAt", now)
	elseif on then
		local backdrop = wipe:FindFirstChild("Backdrop")
		if state.Covered == nil and backdrop ~= nil and backdrop.Visible and backdrop.BackgroundTransparency == 0 then
			state.Covered = now - state.T0
		end
		if state.Hole == nil and wipe.Hole.Visible then
			state.Hole = now - state.T0
		end
	elseif state.On then
		local ink = state.Ink
		push(string.format("covered %.2f  hole %.2f  done %.2f  ink %s", state.Covered or -1, state.Hole or -1, now - state.T0,
			if ink ~= nil then string.format("%d,%d,%d", ink.R * 255 + 0.5, ink.G * 255 + 0.5, ink.B * 255 + 0.5) else "?"))
		state = { On = false }
	end
end)
return "logger on"
