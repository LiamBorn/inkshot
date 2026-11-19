-- inks of this match (ReplicatedStorage.PaintOwners: team 1 / team 2)
do
	local po = game:GetService("ReplicatedStorage"):FindFirstChild("PaintOwners")
	local a = po and po:FindFirstChild("1")
	local b = po and po:FindFirstChild("2")
	_G.OwnTexInkA = if a and a:IsA("Color3Value") then a.Value else nil
	_G.OwnTexInkB = if b and b:IsA("Color3Value") then b.Value else nil
end
-- Own-textures capture rig (round 8, audit shared#41). CLIENT datamodel, in a playtest.
-- Draws ShotVfx sets side by side from the player's camera: the images the game draws today (Old) next to the
-- game's own replacements (New), in both team inks. Columns: Old ink A | New ink A | Old ink B | New ink B.
-- Rows (top to bottom): "Big" (swirl ring facing the camera + specks + sparks), "Glint" (specks alone),
-- "Drops" (teardrops), "JumpRipple" (the swirl ring lying flat, on the floor below).
-- Client-only and visual: two private ShotVfx copies in a non-Archivable Workspace folder; New swaps only its own
-- emitters' three texture ids. Nothing of the game's state changes. State in _G.OwnTexRig; R.Stop() cleans up.
-- Fill NEW_IDS before use. Calls after setup: R.Burst(), R.Freeze(true/false), R.Clear(), R.Stop().
local NEW_IDS = {
	["rbxassetid://92734552606620"] = "rbxassetid://95095001933723", -- splat flipbook -> ink_splat
	["rbxassetid://125371106485273"] = "rbxassetid://95788227612519", -- Meh32 -> ink_swirl
	["rbxassetid://13332328212"] = "rbxassetid://137879478941844", -- 3d coin -> ink_glint
	["rbxassetid://8271975883"] = "rbxassetid://105343743930105", -- ShardDrop -> ink_drop
	["rbxassetid://118023948914656"] = "rbxassetid://108642319283615", -- glowspark -> ink_spark
}
local INK_A: Color3 = _G.OwnTexInkA or Color3.fromHex("#ff3f9e")
local INK_B: Color3 = _G.OwnTexInkB or Color3.fromHex("#18d48c")
local DIST, SPACING, SCALE = 22, 7, 1.1

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local lp = Players.LocalPlayer
local ShotVfx = require(lp.PlayerScripts.Client.Rendering.ProjectileRenderer.ShotVfx) :: any

if _G.OwnTexRig then
	pcall(_G.OwnTexRig.Stop)
end

local root = Instance.new("Folder")
root.Name = "OwnTexturesRig"
root.Archivable = false
root.Parent = Workspace
local conns = {}

local function makeRig(name: string, swap: boolean)
	local folder = Instance.new("Folder")
	folder.Name = name
	folder.Archivable = false
	folder.Parent = root
	if swap then
		local function fix(d: Instance)
			if d:IsA("ParticleEmitter") then
				local mapped = NEW_IDS[d.Texture]
				if mapped then
					d.Texture = mapped
				end
				table.insert(conns, d:GetPropertyChangedSignal("Texture"):Connect(function()
					local again = NEW_IDS[d.Texture]
					if again then
						d.Texture = again
					end
				end))
			end
		end
		table.insert(conns, folder.DescendantAdded:Connect(fix))
	end
	return ShotVfx.new({ Parent = folder, Camera = Workspace.CurrentCamera, Preload = false, Tier = "High" })
end

local oldVfx = makeRig("Old", false)
local newVfx = makeRig("New", true)

-- layout from the camera as it is now
local cam = Workspace.CurrentCamera.CFrame
local look = Vector3.new(cam.LookVector.X, 0, cam.LookVector.Z).Unit
local right = Vector3.new(cam.RightVector.X, 0, cam.RightVector.Z).Unit
local centre = cam.Position + look * DIST - right * 2
local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude
params.FilterDescendantsInstances = { root, lp.Character :: any }
local floorHit = Workspace:Raycast(centre + Vector3.new(0, 4, 0), Vector3.new(0, -60, 0), params)
local floorY = if floorHit then floorHit.Position.Y + 0.06 else cam.Position.Y - 6

local columns = {
	{ vfx = oldVfx, ink = INK_A, x = -1.5 },
	{ vfx = newVfx, ink = INK_A, x = -0.5 },
	{ vfx = oldVfx, ink = INK_B, x = 0.5 },
	{ vfx = newVfx, ink = INK_B, x = 1.5 },
}
-- (follow-up) one set per capture, at the clear middle of the view: a surface hit (the splat lying on a wall that
-- faces the camera + the standing splat + teardrops) and a body hit (swirl, burst splat, glow sparks, specks)
local rows = {
	{ set = "Surface", y = cam.Position.Y - 0.5, dir = -look },
	{ set = "Body", y = cam.Position.Y - 0.5, dir = -look },
}

local R = {}
R.Info = { FloorY = floorY, Centre = centre, Camera = cam }

local function each(fn)
	for _, row in rows do
		for _, column in columns do
			local p = centre + right * (column.x * SPACING)
			fn(row, column, Vector3.new(p.X, row.y, p.Z))
		end
	end
end

function R.Burst(only: string?)
	local played = 0
	each(function(row, column, at)
		if only == nil or only == row.set then
			if column.vfx:PlaySet(at, row.dir, column.ink, row.set, SCALE, 400) then
				played += 1
			end
		end
	end)
	return played
end

function R.Freeze(on: boolean)
	oldVfx:SetTimeScale(if on then 0 else 1)
	newVfx:SetTimeScale(if on then 0 else 1)
end

function R.Clear()
	oldVfx:Clear()
	newVfx:Clear()
	for _, e in root:GetDescendants() do
		if e:IsA("ParticleEmitter") then
			e:Clear()
		end
	end
end

function R.Textures()
	local seen = {}
	for _, e in root:GetDescendants() do
		if e:IsA("ParticleEmitter") then
			local key = e.Parent and e.Parent.Parent and e.Parent.Parent.Parent and (e:FindFirstAncestor("Old") and "Old" or "New") or "?"
			seen[key .. " " .. e.Name .. " " .. e.Texture] = true
		end
	end
	local out = {}
	for k in seen do
		table.insert(out, k)
	end
	table.sort(out)
	return out
end

function R.Screen(only: string?)
	-- where each cell sits on screen (viewport pixels from the window's top-left) and the viewport size
	local cam2 = Workspace.CurrentCamera
	local out = { Viewport = { cam2.ViewportSize.X, cam2.ViewportSize.Y }, Cells = {} }
	for ri, row in rows do
		if only ~= nil and only ~= row.set then
			continue
		end
		for ci, column in columns do
			local p = centre + right * (column.x * SPACING)
			local v, on = cam2:WorldToViewportPoint(Vector3.new(p.X, row.y, p.Z))
			table.insert(out.Cells, { Row = ri, Set = row.set, Col = ci, X = math.floor(v.X + 0.5), Y = math.floor(v.Y + 0.5), On = on })
		end
	end
	return game:GetService("HttpService"):JSONEncode(out)
end

function R.Stop()
	for _, c in conns do
		c:Disconnect()
	end
	table.clear(conns)
	pcall(function()
		oldVfx:Destroy()
	end)
	pcall(function()
		newVfx:Destroy()
	end)
	root:Destroy()
	_G.OwnTexRig = nil
end

-- the renderer steps ShotVfx every frame (frame counter for slots, bits); do the same for both copies
local parts, cframes = {}, {}
table.insert(conns, RunService.RenderStepped:Connect(function(dt)
	table.clear(parts)
	table.clear(cframes)
	oldVfx:Step(dt, parts, cframes)
	newVfx:Step(dt, parts, cframes)
	if #parts > 0 then
		Workspace:BulkMoveTo(parts, cframes, Enum.BulkMoveMode.FireCFrameChanged)
	end
end))

_G.OwnTexRig = R
-- prewarm: build every bank (New swaps on creation), let them load, clear
R.Burst()
task.wait(1.0)
R.Clear()
local tex = R.Textures()
return string.format("rig ready: inks %s / %s\n%s", INK_A:ToHex(), INK_B:ToHex(), table.concat(tex, "\n"))
