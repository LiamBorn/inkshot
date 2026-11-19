local SES = game:GetService("ScriptEditorService")
local function sum(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return h end
local function resolve(path) local segs = string.split(path, ".") local cur = game local i = 1 while i <= #segs do local found = nil for j = #segs, i, -1 do local child = cur:FindFirstChild(table.concat(segs, ".", i, j)) if child ~= nil then found = child i = j + 1 break end end if found == nil then return nil end cur = found end return cur end
local PATH = "StarterPlayer.StarterPlayerScripts.Client.Controllers.EmoteController.EmoteWheel"
local inst = resolve(PATH)
assert(inst ~= nil and inst:IsA("LuaSourceContainer"), "missing " .. PATH)
local src = inst.Source
if sum(src) ~= 2205479351 or #src ~= 11971 then return "LIVE CHANGED " .. PATH .. " " .. sum(src) .. " " .. #src end
local H = {}
table.insert(H, { "\twheel:Destroy(). Options[i] are TextButtons (their Activated / MouseEnter / MouseLeave are EmoteController's).\n", "\twheel:Destroy(). Options[i] are TextButtons (their Activated / MouseEnter / MouseLeave are EmoteController's).\n\t(audit 2026-11-14, round 7, client_ui_meta#24) the ModuleScript's attribute TouchTargets (unset = as before): on a touch\n\tscreen each option gets an invisible Options[i].Hit button over it, at least 44 px each way (EmoteWheel.hitExtra),\n\tthe same pick (EmoteController wires its Activated too). EmoteWheel.ForceTouch (specs, previews): on any screen.\n" })
table.insert(H, { "local ReplicatedStorage = game:GetService(\"ReplicatedStorage\")\n\nlocal EmoteConfig", "local ReplicatedStorage = game:GetService(\"ReplicatedStorage\")\nlocal UserInputService = game:GetService(\"UserInputService\") -- (audit 2026-11-14, round 7, client_ui_meta#24)\n\nlocal EmoteConfig" })
table.insert(H, { "\tNameStroke: UIStroke,\n}\n", "\tNameStroke: UIStroke,\n\tHit: TextButton?, -- (audit 2026-11-14, round 7, client_ui_meta#24) the 44 px touch area (TouchTargets)\n}\n" })
table.insert(H, { "\tgui:SetAttribute(\"DesignWidth\", DW)\n\tgui:SetAttribute(\"DesignHeight\", DH)\n", "\tgui:SetAttribute(\"DesignWidth\", DW)\n\tgui:SetAttribute(\"DesignHeight\", DH)\n\t-- (audit 2026-11-14, round 7, client_ui_meta#24) the touch areas: the attribute, on a touch screen (or ForceTouch)\n\tlocal touchTargets = script:GetAttribute(\"TouchTargets\") == true\n\t\tand (UserInputService.TouchEnabled or (EmoteWheel :: any).ForceTouch == true)\n" })
table.insert(H, { "\t\tlocal nameStroke = outline(W.OptionStroke, name)\n\t\toptions[index] = {\n", "\t\tlocal nameStroke = outline(W.OptionStroke, name)\n\t\tlocal hit: TextButton? = nil\n\t\tif touchTargets then -- (audit 2026-11-14, round 7, client_ui_meta#24) invisible, over the option (Resize sizes it)\n\t\t\thit = new(\"TextButton\", {\n\t\t\t\tName = \"Hit\",\n\t\t\t\tText = \"\",\n\t\t\t\tBackgroundTransparency = 1,\n\t\t\t\tAutoButtonColor = false,\n\t\t\t\tSelectable = false,\n\t\t\t\tAnchorPoint = Vector2.new(0.5, 0.5),\n\t\t\t\tPosition = UDim2.fromScale(0.5, 0.5),\n\t\t\t\tSize = UDim2.fromScale(1, 1),\n\t\t\t\tZIndex = 2,\n\t\t\t}, button)\n\t\tend\n\t\toptions[index] = {\n" })
table.insert(H, { "\t\t\tName = name,\n\t\t\tNameStroke = nameStroke,\n\t\t}\n\tend\n", "\t\t\tName = name,\n\t\t\tNameStroke = nameStroke,\n\t\t\tHit = hit,\n\t\t}\n\tend\n" })
table.insert(H, { "\t\toption.NameStroke.Thickness = math.max(W.OptionStroke * f, 0.75)\n\tend\n", "\t\toption.NameStroke.Thickness = math.max(W.OptionStroke * f, 0.75)\n\t\tlocal hit = option.Hit\n\t\tif hit ~= nil then -- (audit 2026-11-14, round 7, client_ui_meta#24) at least 44 px each way at this factor\n\t\t\tlocal extra = EmoteWheel.hitExtra(f)\n\t\t\thit.Size = UDim2.new(1, extra.X, 1, extra.Y)\n\t\tend\n\tend\n" })
table.insert(H, { "\t\tbutton.Active = alpha > 0.5\n\tend\nend\n", "\t\tbutton.Active = alpha > 0.5\n\t\tif option.Hit ~= nil then\n\t\t\t(option.Hit :: TextButton).Active = alpha > 0.5 -- (audit 2026-11-14, round 7, client_ui_meta#24)\n\t\tend\n\tend\nend\n" })
table.insert(H, { "-- Draws the wheel at pop `scale` and opacity `alpha` (0..1), option `picked` ringed white, option `focus` (hover or\n", "-- (audit 2026-11-14, round 7, client_ui_meta#24) how much an option's touch area grows (px each way) so it is\n-- at least 44 px wide and tall at `f` px per design px (0 where the option is that big already)\nfunction EmoteWheel.hitExtra(f: number): Vector2\n\treturn Vector2.new(math.max(0, 44 - W.OptionWidth * f), math.max(0, 44 - W.OptionHeight * f))\nend\n\n-- Draws the wheel at pop `scale` and opacity `alpha` (0..1), option `picked` ringed white, option `focus` (hover or\n" })
for i, h in H do
	local a, b = string.find(src, h[1], 1, true)
	assert(a ~= nil, "hunk " .. i .. " not found")
	assert(string.find(src, h[1], b + 1, true) == nil, "hunk " .. i .. " not unique")
	src = string.sub(src, 1, a - 1) .. h[2] .. string.sub(src, b + 1)
end
if sum(src) ~= 4184028985 or #src ~= 13986 then return "AFTER MISMATCH " .. sum(src) .. " " .. #src end
local fn, err = loadstring(src)
if fn == nil then return "COMPILE " .. tostring(err) end
if string.sub(src, 1, 9) ~= "--!strict" then return "NOT STRICT" end
SES:UpdateSourceAsync(inst, function() return src end)
local now = inst.Source
return string.format("%s 2205479351 -> 4184028985 live=%d bytes=%d", PATH, sum(now), #now)
