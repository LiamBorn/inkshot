-- Round 4, meta#21 gate (execute_luau, Edit, under .studio_lock): a look-identity snapshot of player titles. Loads
-- UI.Titles.TitleRender FRESH (DevTools.FreshRequire: the live sources, not Edit's require cache), renders Inferno, Glitch
-- and TidalWave for two names on a detached Frame, steps each t = 0..6 s at 1/30 (Full, then Lite), and every 10th step
-- writes every GuiObject's / UIStroke's / UIGradient's drawn properties into a string; the result per render is the
-- (h*31 + byte) checksum of that string. Same code => same hashes (math.random is seeded per render). Runs in task.spawn;
-- results on ServerStorage.DevTools attribute "R4Snap_<TAG>" ("done ..." when finished).
local TAG = "before2"
local dev = game:GetService("ServerStorage").DevTools
dev:SetAttribute("R4Snap_" .. TAG, "running")
task.spawn(function()
	local ok, res = pcall(function()
		local F = loadstring(dev.FreshRequire.Source)()
		local loader = F.new()
		local Titles = game:GetService("StarterPlayer").StarterPlayerScripts.Client.UI.Titles
		local TitleRender = loader:Require(Titles.TitleRender) :: any
		local function sum(s: string): number
			local h = 0
			for i = 1, #s do
				h = (h * 31 + string.byte(s, i)) % 4294967296
			end
			return h
		end
		local function seq(cs: ColorSequence): string
			local t = {}
			for _, k in cs.Keypoints do
				table.insert(t, string.format("%.4f:%s", k.Time, k.Value:ToHex()))
			end
			return table.concat(t, ",")
		end
		local function nseq(ns: NumberSequence): string
			local t = {}
			for _, k in ns.Keypoints do
				table.insert(t, string.format("%.4f:%.4f", k.Time, k.Value))
			end
			return table.concat(t, ",")
		end
		local function shot(holder: Instance): string
			local parts = {}
			for _, d in holder:GetDescendants() do
				if d:IsA("GuiObject") then
					local line = string.format("%s|%s|%s|%s|%s|%.3f|%d", d.ClassName, d.Name, tostring(d.Visible),
						tostring(d.Position), tostring(d.Size), d.Rotation, d.ZIndex)
					if d:IsA("TextLabel") then
						line ..= string.format("|%s|%.4f|%s|%.4f", d.Text, d.TextTransparency, d.TextColor3:ToHex(), d.BackgroundTransparency)
					elseif d:IsA("ImageLabel") then
						line ..= string.format("|%.4f|%s", d.ImageTransparency, d.ImageColor3:ToHex())
					end
					table.insert(parts, line)
				elseif d:IsA("UIStroke") then
					table.insert(parts, string.format("S|%s|%.3f|%.4f|%s|%s", d.Parent and d.Parent.Name or "?", d.Thickness, d.Transparency,
						d.Color:ToHex(), tostring(d.Enabled)))
				elseif d:IsA("UIGradient") then
					table.insert(parts, string.format("G|%s|%s|%s|%s|%.3f|%s", d.Parent and d.Parent.Name or "?", seq(d.Color),
						nseq(d.Transparency), tostring(d.Offset), d.Rotation, tostring(d.Enabled)))
				end
			end
			return table.concat(parts, "\n")
		end
		local out = {}
		for _, id in { "Inferno", "Glitch", "TidalWave" } do
			for _, name in { "Liam", "SplatMaster2000" } do
				for _, lod in { "Full", "Lite" } do
					math.randomseed(12345)
					local holder = Instance.new("Frame")
					local r = TitleRender.new(holder, id, name, { Size = 32, Surface = "Preview" })
					local deadline = os.clock() + 6
					while not r.Ready and os.clock() < deadline do
						task.wait(0.03)
					end
					local all = {}
					for i = 0, 180 do
						r:Step(i / 30, 1 / 30, lod)
						if i % 10 == 0 then
							table.insert(all, shot(holder))
						end
					end
					local text = table.concat(all, "\n#\n")
					table.insert(out, string.format("%s/%s/%s=%d:%d", id, name, lod, sum(text), #text))
					pcall(function()
						r:Destroy()
					end)
					holder:Destroy()
					task.wait()
				end
			end
		end
		return table.concat(out, ";")
	end)
	dev:SetAttribute("R4Snap_" .. TAG, (if ok then "done " else "ERROR ") .. tostring(res))
end)
return "R4Snap_" .. TAG
