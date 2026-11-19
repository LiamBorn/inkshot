--[[
	Edit-mode preview of MatchEndShow (match end build, helper C, 2026-10-09). Loaded with
	loadstring(HttpService:GetAsync("http://127.0.0.1:8823/preview/preview.lua"))() inside execute_luau.
	Everything it makes is non-Archivable and removed by _G.MatchEndC.cleanup():
	  Workspace.MatchEndPreview_Map (a clone of ServerStorage.Maps.<id>), Workspace.MatchEndPreview_Puppets (real
	  CharacterVisualController puppets wearing the code-built Mannequin and the InkAK), CoreGui.MatchEndPreview_Top5
	  (a clone of StarterGui.UI.Drafts.Top5PlayersScreen, for the card overlay). The editor camera's CFrame / FOV and the
	  Lighting are restored on cleanup (the show's own Leave puts its depth of field away).
	  M.mvp(mapId, t)          the MVP shot at part time t
	  M.lineup(mapId, t, n)    the line-up of n players at part time t (cards from the cloned Top5 screen)
	  M.cleanup()
]]

local CoreGui = game:GetService("CoreGui")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local StarterGui = game:GetService("StarterGui")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")

local F = loadstring(ServerStorage.DevTools.FreshRequire.Source)()
local fresh = F.new()
local Controllers = StarterPlayer.StarterPlayerScripts.Client.Controllers
local Puppet = fresh:Require(Controllers.CharacterVisualController.Puppet)
local Mannequin = fresh:Require(ReplicatedStorage.Shared.Characters.Mannequin)
local CharacterState = fresh:Require(ReplicatedStorage.Shared.Types.CharacterState)
local MatchEndConfig = fresh:Require(ReplicatedStorage.Shared.Config.MatchEndConfig)
local MatchEndShow = fresh:Require(Controllers.UIController.MatchHud.MatchEndShow)

local M = _G.MatchEndC or {}
_G.MatchEndC = M
M.puppets = M.puppets or {}

local ORANGE = Color3.fromRGB(255, 128, 20)
local BLUE = Color3.fromRGB(47, 91, 255)

function M.cleanup(): string
	local notes = {}
	if M.show ~= nil then
		pcall(function()
			M.show:Leave()
		end)
		M.show = nil
	end
	for _, puppet in M.puppets do
		pcall(function()
			puppet:Destroy()
		end)
	end
	M.puppets = {}
	for _, name in { "MatchEndPreview_Map", "MatchEndPreview_Puppets" } do
		local found = Workspace:FindFirstChild(name)
		if found then
			found:Destroy()
			table.insert(notes, "removed " .. name)
		end
	end
	local gui = CoreGui:FindFirstChild("MatchEndPreview_Top5")
	if gui then
		gui:Destroy()
	end
	if M.template ~= nil then
		M.template:Destroy()
		M.template = nil
	end
	local camera = Workspace.CurrentCamera
	if M.savedCamera ~= nil then
		camera.CFrame = M.savedCamera.CFrame
		camera.FieldOfView = M.savedCamera.Fov
		M.savedCamera = nil
	end
	for _, child in Lighting:GetChildren() do
		if child.Name == MatchEndShow.EffectName or child.Name == "MatchEndColorCorrection" then
			child:Destroy()
			table.insert(notes, "removed stray " .. child.Name)
		end
	end
	return table.concat(notes, ", ")
end

local function visuals(folder: Instance)
	local v = {}
	function v.CreateDisplayPuppet(_self: any, options: any)
		local puppet = Puppet.new()
		puppet:Assign(-(#M.puppets + 1), CharacterState.Id.KidGround)
		puppet:SetTemplate(M.template)
		puppet.Anchor = options.CFrame
		puppet.StateId = CharacterState.Id.KidGround
		puppet:SetInkColor(options.Color or Color3.new(1, 1, 1))
		pcall(function()
			puppet:SetRelation("Muted")
		end)
		puppet:SetWeaponModel(options.WeaponId or "InkAK", options.Skin)
		puppet.Model.Parent = folder
		puppet.Animator:SetEmote(options.Emote or "None")
		table.insert(M.puppets, puppet)
		local handle = { Model = puppet.Model }
		function handle.SetCFrame(_h: any, cframe: CFrame)
			puppet.Anchor = cframe
		end
		function handle.SetEmote(_h: any, emote: string)
			puppet.Animator:SetEmote(emote)
		end
		function handle.Destroy(_h: any)
			local index = table.find(M.puppets, puppet)
			if index then
				table.remove(M.puppets, index)
				puppet:Destroy()
			end
		end
		return handle
	end
	function v.SetLiveHidden(_self: any, hidden: boolean)
		M.liveHidden = hidden
	end
	return v
end

function M.pose(frames: number)
	local camera = Workspace.CurrentCamera
	for _ = 1, frames do
		local ctx = { CameraPosition = camera.CFrame.Position, QualityScale = 1, Parts = {}, CFrames = {}, Count = 0 }
		for _, puppet in M.puppets do
			puppet:Step(1 / 60, ctx :: any)
		end
		if ctx.Count > 0 then
			Workspace:BulkMoveTo(ctx.Parts, ctx.CFrames, Enum.BulkMoveMode.FireCFrameChanged)
		end
	end
end

local function begin(mapId: string, origin: Vector2?): (any, Model)
	M.cleanup()
	local camera = Workspace.CurrentCamera
	M.savedCamera = { CFrame = camera.CFrame, Fov = camera.FieldOfView }
	local source = ServerStorage.Maps:FindFirstChild(mapId)
	assert(source ~= nil, "no map " .. mapId)
	local map = source:Clone()
	map.Name = "MatchEndPreview_Map"
	map.Archivable = false
	map.Parent = Workspace
	local folder = Instance.new("Folder")
	folder.Name = "MatchEndPreview_Puppets"
	folder.Archivable = false
	folder.Parent = Workspace
	M.template = Mannequin.build()
	M.puppets = {}
	local controller = { Mode = "Follow", Calls = {} }
	function controller.GetMode(self: any)
		return self.Mode
	end
	function controller.SetMode(self: any, mode: string, instant: boolean?)
		self.Mode = mode
		table.insert(self.Calls, mode)
	end
	function controller.GetCamera(_self: any)
		return camera
	end
	local show = MatchEndShow.new({
		Visuals = visuals(folder),
		Camera = controller,
		Lighting = Lighting,
		Workspace = Workspace,
		RenderStep = false,
		GuiOrigin = function()
			return origin or Vector2.zero
		end,
	})
	M.show = show
	M.controller = controller
	show:SetMap(map)
	return show, map
end

function M.mvp(mapId: string, t: number, teamId: number?): { [string]: any }
	local show = begin(mapId)
	local camera = Workspace.CurrentCamera
	show:PrepareMvp({ CombatantId = 1, TeamId = teamId or 1, WeaponId = "InkAK" }, if (teamId or 1) == 1 then ORANGE else BLUE)
	show:Enter("Mvp", { Viewport = camera.ViewportSize })
	show:Step("Mvp", t, 1 / 60, false)
	M.pose(90)
	show:Step("Mvp", t, 1 / 60, false)
	return show:Inspect()
end

-- The cloned Top5 screen's card points: the top centre of each PlaceN's PlayerName block, FeetGap design px above it.
local function cardPoints(gui: ScreenGui, n: number): { Vector2 }
	local screen = gui:FindFirstChild("Screen")
	local points = {}
	local scale = Workspace.CurrentCamera.ViewportSize.Y / 1080
	for rank = 1, n do
		local place = screen and screen:FindFirstChild("Place" .. rank)
		local name = place and place:FindFirstChild("PlayerName")
		if name and name:IsA("GuiObject") then
			points[rank] = Vector2.new(name.AbsolutePosition.X + name.AbsoluteSize.X / 2, name.AbsolutePosition.Y - MatchEndConfig.Top5.FeetGap * scale)
		end
	end
	return points
end

function M.lineup(mapId: string, t: number, n: number, teamId: number?): { [string]: any }
	local show = begin(mapId)
	local camera = Workspace.CurrentCamera
	local template = StarterGui.UI.Drafts:FindFirstChild("Top5PlayersScreen")
	local gui: ScreenGui? = nil
	if template ~= nil then
		gui = template:Clone()
		gui.Name = "MatchEndPreview_Top5"
		gui.Archivable = false
		gui.Enabled = true
		gui.Parent = CoreGui
		local screen = gui:FindFirstChild("Screen")
		for rank = n + 1, 5 do
			local place = screen and screen:FindFirstChild("Place" .. rank)
			if place then
				place.Visible = false
			end
		end
		task.wait(0.1) -- layout
	end
	local entries = {}
	for rank = 1, n do
		entries[rank] = { CombatantId = rank, TeamId = if rank == 1 then (teamId or 1) else (rank % 2) + 1, WeaponId = "InkAK" }
	end
	show:PrepareLineup(entries, { [1] = ORANGE, [2] = BLUE })
	local points = if gui ~= nil then cardPoints(gui, n) else nil
	show:Enter("Lineup", { CardPoints = points, Viewport = camera.ViewportSize })
	show:Step("Lineup", t, 1 / 60, false)
	M.pose(90)
	show:Step("Lineup", t, 1 / 60, false)
	local inspect = show:Inspect()
	inspect.PreviewCards = points
	return inspect
end

return M
