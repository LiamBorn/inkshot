-- HUD cleanup stage2 (re-run alone, 02:3x): UIKit/ + Lobby/ after the overlapping double run; the real filters after the push (no seeding), with a drawing probe first.
local Http = game:GetService("HttpService")
local DevTools = game:GetService("ServerStorage").DevTools
local function post(dir, name, body)
	for i = 1, #body, 900000 do
		local part = if #body > 900000 then (".part" .. (i // 900000 + 1)) else ""
		local piece = string.sub(body, i, i + 899999)
		local reply = Http:PostAsync("http://127.0.0.1:8897/save?dir=" .. dir .. "&name=" .. Http:UrlEncode(name .. part), piece, Enum.HttpContentType.TextPlain)
		assert(reply == "ok " .. #piece, name .. ": " .. tostring(reply))
	end
end

local FILTERS = { "UIKit/", "Lobby/" }
local v = Instance.new("NumberValue")
local tw = game:GetService("TweenService"):Create(v, TweenInfo.new(0.05, Enum.EasingStyle.Linear), { Value = 1 })
tw:Play()
local t0 = os.clock()
while os.clock() - t0 < 0.4 and v.Value < 1 do task.wait() end
local probe = string.format("drawing probe: tween %.2f after %.2f s; viewport %s", v.Value, os.clock() - t0, tostring(workspace.CurrentCamera.ViewportSize))
v:Destroy()
task.spawn(function()
	local lines = { probe }
	for i, filter in FILTERS do
		local ok, summary = pcall(function()
			local FreshRequire = loadstring(DevTools.FreshRequire.Source)()
			return FreshRequire.new():Require(DevTools.TestRunner).RunDetailed({ Filter = filter, Verbose = true })
		end)
		local report = if ok then summary.Report else ("RUN ERROR " .. tostring(summary))
		post("strip/stage2/rerun", i .. ".txt", report)
		table.insert(lines, string.split(report, "\n")[1])
		task.wait()
	end
	post("strip/stage2/rerun", "done.txt", table.concat(lines, "\n"))
end)
return probe
