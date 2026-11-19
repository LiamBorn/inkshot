--!strict
--[[
	Tests.Titles.Support.PlacementFakes (titles build, helper B2, 2026-10-12): stand-ins for the placement specs
	(Titles/Controller, Titles/Overhead, Titles/Rows).
	  PlacementFakes.render() -> Stub   a stand-in for B1's TitleRender (CONTRACT §3): Stub.new / Stub.Bounds, every
	      render logs its Steps, LastLod, LastT, Cam, World, Opts; Stub.Created / Stub.Destroyed / Stub.Renders.
	  PlacementFakes.records(list) -> Folder   fake ReplicatedStorage.Combatants records (attributes by Keys)
	  PlacementFakes.puppets() -> puppets   fake puppet attachments on parts outside the Workspace:
	      puppets:Add(id, position) / :Remove(id) / .Attachment(id, name)
	  PlacementFakes.camera(eye, target) -> a fake camera (CFrame, ViewportSize 1920x1080, WorldToViewportPoint)
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Keys = require(ReplicatedStorage.Shared.Types.Keys)

local ATTR = Keys.CombatantAttributes

local PlacementFakes = {}

PlacementFakes.TitleAttribute = ((ATTR :: any).TitleId or "TitleId") :: string

function PlacementFakes.render(): any
	local Stub: any = { Created = 0, Destroyed = 0, Renders = {} }
	function Stub.Bounds(titleId: string): (number, number)
		if titleId == "NebulaDrift" or titleId == "ShadowAura" then
			return 440 / 32, 220 / 32
		end
		return 10, 4.375
	end
	function Stub.new(parent: GuiObject, titleId: string, name: string, opts: { [string]: any }): any
		assert(typeof(parent) == "Instance" and parent:IsA("GuiObject"), "Render parent must be a GuiObject")
		Stub.Created += 1
		local frame = Instance.new("Frame")
		frame.Name = "StubTitle"
		frame.BackgroundTransparency = 1
		frame.AnchorPoint = Vector2.new(0.5, 0.5)
		frame.Position = UDim2.fromScale(0.5, 0.5)
		frame.Size = UDim2.fromOffset(#name * 12, opts.Size)
		frame.Parent = parent
		local render: any = {
			TitleId = titleId,
			Name = name,
			Opts = opts,
			Frame = frame,
			Ready = true,
			Width = #name * 12,
			Height = opts.Size,
			Steps = 0,
			LastT = nil,
			LastLod = nil,
			Cam = nil,
			CamCalls = 0,
			World = nil,
			WorldCalls = 0,
			Gone = false,
		}
		function render.Step(self: any, t: number, _dt: number, lod: string)
			self.Steps += 1
			self.LastT = t
			self.LastLod = lod
		end
		function render.SetCam(self: any, cam: number)
			self.Cam = cam
			self.CamCalls += 1
		end
		function render.SetWorld(self: any, world: any)
			self.World = world
			self.WorldCalls += 1
		end
		function render.Destroy(self: any)
			if self.Gone then
				return
			end
			self.Gone = true
			Stub.Destroyed += 1
			self.Frame:Destroy()
		end
		table.insert(Stub.Renders, render)
		return render
	end
	-- the newest render for a title (and name)
	function Stub.latest(titleId: string, name: string?): any
		for index = #Stub.Renders, 1, -1 do
			local render = Stub.Renders[index]
			if render.TitleId == titleId and (name == nil or render.Name == name) then
				return render
			end
		end
		return nil
	end
	return Stub
end

export type RecordSpec = {
	Id: number,
	Name: string?,
	TitleId: string?,
	Alive: boolean?,
	State: number?,
	TeamId: number?,
	PaintOwnerId: number?,
}

function PlacementFakes.record(folder: Instance, spec: RecordSpec): Instance
	local record = Instance.new("Configuration")
	record.Name = tostring(spec.Id)
	record:SetAttribute(ATTR.Id, spec.Id)
	record:SetAttribute(ATTR.DisplayName, spec.Name or ("P" .. spec.Id))
	record:SetAttribute(ATTR.Alive, if spec.Alive == nil then true else spec.Alive)
	record:SetAttribute(ATTR.State, spec.State or 1)
	record:SetAttribute(ATTR.TeamId, spec.TeamId or 1)
	if spec.PaintOwnerId ~= nil then
		record:SetAttribute(ATTR.PaintOwnerId, spec.PaintOwnerId)
	end
	if spec.TitleId ~= nil then
		record:SetAttribute(PlacementFakes.TitleAttribute, spec.TitleId)
	end
	record.Parent = folder
	return record
end

function PlacementFakes.records(list: { RecordSpec }): Folder
	local folder = Instance.new("Folder")
	folder.Name = "FakeCombatants"
	for _, spec in list do
		PlacementFakes.record(folder, spec)
	end
	return folder
end

function PlacementFakes.puppets(): any
	local puppets: any = { Parts = {} }
	function puppets.Add(_self: any, id: number, position: Vector3)
		local part = Instance.new("Part")
		part.Name = "Puppet" .. id
		part.Anchored = true
		part.CFrame = CFrame.new(position)
		for name, lift in { HeadTop = 2.5, SquidTop = 0.8 } do
			local attachment = Instance.new("Attachment")
			attachment.Name = name
			attachment.Position = Vector3.new(0, lift, 0)
			attachment.Parent = part
		end
		puppets.Parts[id] = part
	end
	function puppets.Remove(_self: any, id: number)
		local part = puppets.Parts[id]
		if part ~= nil then
			part:Destroy()
			puppets.Parts[id] = nil
		end
	end
	function puppets.Attachment(id: number, name: string): Attachment?
		local part = puppets.Parts[id]
		local found = if part ~= nil then part:FindFirstChild(name) else nil
		return if found ~= nil and found:IsA("Attachment") then found else nil
	end
	function puppets.Destroy(_self: any)
		for id in puppets.Parts do
			puppets:Remove(id)
		end
	end
	return puppets
end

function PlacementFakes.camera(eye: Vector3, target: Vector3): any
	local size = Vector2.new(1920, 1080)
	local focal = (size.Y / 2) / math.tan(math.rad(35))
	local camera: any = { CFrame = CFrame.lookAt(eye, target), ViewportSize = size }
	function camera.WorldToViewportPoint(self: any, point: Vector3): (Vector3, boolean)
		local relative = self.CFrame:PointToObjectSpace(point)
		local depth = -relative.Z
		if depth <= 0 then
			return Vector3.new(0, 0, depth), false
		end
		local x = size.X / 2 + relative.X * focal / depth
		local y = size.Y / 2 - relative.Y * focal / depth
		return Vector3.new(x, y, depth), x >= 0 and x <= size.X and y >= 0 and y <= size.Y
	end
	return camera
end

return PlacementFakes
