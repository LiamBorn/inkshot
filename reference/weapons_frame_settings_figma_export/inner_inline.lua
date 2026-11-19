-- Weapons Frame & Settings (1785:38) inner check (Studio Edit mode): lays a copy of the draft's Screen out at 1920x1080 and
-- compares every planned part (plan.lua, served next to this file) with its Figma box, plus the
-- Shadow / Text pair inside each text frame.
local HttpService = game:GetService("HttpService")
local PLAN = {
{i=1,p=0,k="F",n="KeyBar",cx=1766,cy=1035.5,w=256,h=41},
{i=2,p=1,k="B",n="SettingsBtn",cx=60,cy=20.5,w=120,h=41},
{i=3,p=2,k="F",n="Pill",cx=60,cy=23,w=120,h=26,bg={5,5,7,0},stroke={43,46,53,0,1,"I"},corner=13},
{i=4,p=2,k="T",n="Key",cx=12.1,cy=20.7,w=24.1,h=39.6,ts=39.6,ax="L",t="S",tstroke={5,5,7,0,2.5}},
{i=5,p=2,k="T",n="Label",cx=55.2,cy=24,w=62.3,h=17.3,ts=17.3,ax="L",t="Settings"},
{i=6,p=1,k="B",n="LobbyBtn",cx=196,cy=20.5,w=120,h=41},
{i=7,p=6,k="F",n="Pill",cx=60,cy=23,w=120,h=26,bg={5,5,7,0},stroke={43,46,53,0,1,"I"},corner=13},
{i=8,p=6,k="T",n="Key",cx=12.6,cy=20.7,w=25.2,h=39.6,ts=39.6,ax="L",t="L",tstroke={5,5,7,0,2.5}},
{i=9,p=6,k="T",n="Label",cx=49.8,cy=24,w=49.6,h=17.3,ts=17.3,ax="L",t="Lobby"},
{i=10,p=0,k="F",n="GunSlots",cx=1611.5,cy=953.5,w=559,h=123},
{i=11,p=10,k="F",n="WeaponName",cx=86,cy=102.5,w=172,h=29},
{i=12,p=11,k="F",n="Legendary",cx=86,cy=14.5,w=172,h=29},
{i=13,p=12,k="L",n="Bar",img="R1",cx=86,cy=18.5,w=204,h=39},
{i=14,p=12,k="T",n="Text",cx=86,cy=14.3,w=186.3,h=27.4,ts=27.4,grad={rot=0,keys={{0,245,143,1,0},{0.5,197,140,60,0},{1,245,143,1,0}}},t="Assassin's Talon",tstroke={0,0,0,0.72,1.1},tshadow={0,2,0,0,0,0.58}},
{i=15,p=11,k="F",n="Epic",v=0,cx=86,cy=14.5,w=172,h=29},
{i=16,p=15,k="L",n="Bar",img="R2",cx=86,cy=18.5,w=204,h=39},
{i=17,p=15,k="T",n="Text",cx=86,cy=14.3,w=186.3,h=27.4,ts=27.4,grad={rot=0,keys={{0,188,1,245,0},{0.5,120,68,190,0},{1,188,1,245,0}}},t="Assassin's Talon",tstroke={0,0,0,0.72,1.1},tshadow={0,2,0,0,0,0.58}},
{i=18,p=11,k="F",n="Rare",v=0,cx=86,cy=14.5,w=172,h=29},
{i=19,p=18,k="L",n="Bar",img="R3",cx=86,cy=18.5,w=204,h=39},
{i=20,p=18,k="T",n="Text",cx=86,cy=14.3,w=186.3,h=27.4,ts=27.4,grad={rot=0,keys={{0,1,146,245,0},{0.5,68,103,190,0},{1,1,146,245,0}}},t="Assassin's Talon",tstroke={0,0,0,0.72,1.1},tshadow={0,2,0,0,0,0.58}},
{i=21,p=11,k="F",n="Uncommon",v=0,cx=86,cy=14.5,w=172,h=29},
{i=22,p=21,k="L",n="Bar",img="R4",cx=86,cy=18.5,w=204,h=39},
{i=23,p=21,k="T",n="Text",cx=86,cy=14.3,w=186.3,h=27.4,ts=27.4,grad={rot=0,keys={{0,1,245,17,0},{0.5,68,190,90,0},{1,1,245,17,0}}},t="Assassin's Talon",tstroke={0,0,0,0.72,1.1},tshadow={0,2,0,0,0,0.58}},
{i=24,p=11,k="F",n="Common",v=0,cx=86,cy=14.5,w=172,h=29},
{i=25,p=24,k="L",n="Bar",img="R5",cx=86,cy=18.5,w=204,h=39},
{i=26,p=24,k="T",n="Text",cx=86,cy=14.3,w=186.3,h=27.4,ts=27.4,grad={rot=0,keys={{0,233,233,233,0},{0.5,77,77,77,0},{1,233,233,233,0}}},t="Assassin's Talon",tstroke={0,0,0,0.72,1.1},tshadow={0,2,0,0,0,0.58}},
{i=27,p=10,k="B",n="Slot1",cx=242,cy=68,w=110,h=110},
{i=28,p=27,k="L",n="Back",tint={77,77,77},img="R6",cx=55,cy=55,w=112,h=112},
{i=29,p=27,k="L",n="Main",img="R7",cx=55,cy=57,w=118,h=118},
{i=30,p=27,k="L",n="Shade",img="R8",cx=55,cy=55,w=106,h=106},
{i=31,p=27,k="L",n="Texture",img="R9",cx=55,cy=55,w=106,h=106},
{i=32,p=27,k="F",n="Badge",cx=97.5,cy=12.7,w=19,h=19.4},
{i=33,p=32,k="L",n="Plate",tint={5,5,7},img="R10",cx=9.5,cy=10,w=21,h=22},
{i=34,p=32,k="T",n="Key",cx=9.5,cy=9.7,w=24.1,h=19.6,ts=19.6,t="1"},
{i=35,p=10,k="B",n="Slot2",cx=368,cy=68,w=110,h=110},
{i=36,p=35,k="L",n="Back",tint={68,103,190},img="R11",cx=55,cy=55,w=112,h=112},
{i=37,p=35,k="L",n="Main",img="R12",cx=55,cy=57,w=118,h=118},
{i=38,p=35,k="L",n="Shade",img="R13",cx=55,cy=55,w=106,h=106},
{i=39,p=35,k="L",n="Texture",img="R14",cx=55,cy=55,w=106,h=106},
{i=40,p=35,k="F",n="Badge",cx=97.5,cy=12.7,w=19,h=19.4},
{i=41,p=40,k="L",n="Plate",tint={5,5,7},img="R15",cx=9.5,cy=10,w=21,h=22},
{i=42,p=40,k="T",n="Key",cx=9.5,cy=9.7,w=24.1,h=19.6,ts=19.6,t="2"},
{i=43,p=10,k="B",n="Slot3",cx=499,cy=60,w=120,h=120},
{i=44,p=43,k="L",n="Back",img="R16",cx=60.3,cy=60.4,w=129,h=129},
{i=45,p=43,k="L",n="Main",img="R17",cx=60.1,cy=62.2,w=128,h=128},
{i=46,p=43,k="L",n="Shade",img="R18",cx=60.1,cy=60.2,w=116,h=116},
{i=47,p=43,k="L",n="Texture",img="R19",cx=60.1,cy=60.2,w=116,h=116},
{i=48,p=43,k="F",n="Badge",cx=106.4,cy=14.4,w=21.4,h=22.5},
{i=49,p=48,k="L",n="Plate",tint={5,5,7},img="R20",cx=11,cy=11.5,w=24,h=25},
{i=50,p=48,k="T",n="Key",cx=10.6,cy=11.2,w=26.4,h=19.6,ts=19.6,t="3"}
}
local src = game.StarterGui.UI.Drafts.WeaponsFrameSettingsScreen_Import
local probeGui = Instance.new("ScreenGui")
probeGui.Name = "ProbeWeaponsFrameSettingsScreen_ImportInner"
probeGui.Archivable = false
probeGui.IgnoreGuiInset = true
probeGui.Parent = game.StarterGui
local out
local ok, err = pcall(function()
	local box = Instance.new("Frame")
	box.Size = UDim2.fromOffset(1920, 1080)
	box.Position = UDim2.fromOffset(6000, 0)
	box.BackgroundTransparency = 1
	box.Parent = probeGui
	local screen = src.Screen:Clone()
	screen.Parent = box
	task.wait()
	task.wait()
	local origin = box.AbsolutePosition
	local made = { [0] = { inst = screen:FindFirstChild("Board") or screen, x = 0, y = 0, names = {} } }
	local worst, bad, missing, checked = 0, {}, {}, 0
	local function check(inst, x, y, w, h, label)
		local p, z = inst.AbsolutePosition - origin, inst.AbsoluteSize
		local d = math.max(math.abs(p.X - x), math.abs(p.Y - y), math.abs(z.X - w), math.abs(z.Y - h))
		checked += 1
		worst = math.max(worst, d)
		if d > 0.5 then
			table.insert(bad, string.format("%s %.1f px", label, d))
		end
	end
	for _, e in PLAN do
		local parent = made[e.p]
		local n = (parent.names[e.n] or 0) + 1 -- the builder's uniqueName
		parent.names[e.n] = n
		local name = if n == 1 then e.n else e.n .. n
		local inst = parent.inst:FindFirstChild(name)
		if not inst then
			table.insert(missing, e.i .. ":" .. name)
			made[e.i] = { inst = parent.inst, x = 0, y = 0, names = {} }
			continue
		end
		local x, y = parent.x + e.cx - e.w / 2, parent.y + e.cy - e.h / 2
		if e.k ~= "D" then
			check(inst, x, y, e.w, e.h, inst:GetFullName():gsub("^.-Screen%.", ""))
		end
		if e.k == "T" and e.tshadow then
			check(inst.Text, x, y, e.w, e.h, name .. ".Text")
			check(inst.Shadow, x + e.tshadow[1], y + e.tshadow[2], e.w, e.h, name .. ".Shadow")
		end
		made[e.i] = { inst = inst, x = x, y = y, names = {} }
	end
	-- every picture has its image
	local blank = {}
	for _, d in screen:GetDescendants() do
		if d:IsA("ImageLabel") and d.Image == "" then
			table.insert(blank, (d:GetFullName():gsub("^.-Screen%.", "")))
		end
	end
	out = string.format("plan %d parts, %d boxes checked, worst %.2f px, over 0.5 px: %s | not found: %s | ImageLabels without image: %s",
		#PLAN, checked, worst, #bad > 0 and table.concat(bad, "; ", 1, math.min(#bad, 8)) or "none",
		#missing > 0 and table.concat(missing, ", ") or "none", #blank > 0 and table.concat(blank, ", ") or "none")
end)
probeGui:Destroy()
return if ok then out else "inner check failed: " .. tostring(err)
