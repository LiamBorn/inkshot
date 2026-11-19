--!strict
--[[
	Admin/NameTags (nametags helper, admin panel 2026-10-08; CONTRACT.md §4.2, §4.7, §5, §7): the `nametags`
	command and the client's AdminController.NameTags.
	* The command, with a fake ctx and through the real pipeline (AdminService.new and the shared ArgTypes;
	  that part is skipped while they are missing). `me` switches the caller's AdminNameTags attribute.
	  `everyone` switches NameTagsForAll on a stand-in for ReplicatedStorage (ctx.Services.NameTagsHost), so
	  the real ReplicatedStorage is never written. Off clears the attribute, and each reply says what changed.
	* The client module, in an Edit-mode preview with fake combatant records and fake puppet attachments
	  (parts outside the Workspace). In Admin mode every other living character gets a tag through walls
	  (1000 studs). In Everyone mode walls hide the tags (150 studs) and enemies swimming hidden in their ink
	  get none. The anchor is HeadTop, or SquidTop in squid form. The tag shows the DisplayName and @Name, in
	  Builder Sans. The tags follow the server-written switches, Admin mode needs IsAdmin, the pool is reused,
	  and AdminController starts the module and shows its state.
	Roblox's own name displays (DisplayDistanceType None, the Avatars specs) are not touched.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local StarterPlayer = game:GetService("StarterPlayer")

local CharacterState = require(ReplicatedStorage.Shared.Types.CharacterState)
local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local Signal = require(ReplicatedStorage.Shared.Utilities.Signal)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local AdminFolder = ServerScriptService.Server.Services.AdminService
local COMMAND = AdminFolder.Commands:FindFirstChild("nametags") :: ModuleScript
local Context = require(AdminFolder.Context) :: any
local Registry = require(AdminFolder.Registry) :: any
local CONTROLLERS = StarterPlayer.StarterPlayerScripts.Client.Controllers
local AdminController = require(CONTROLLERS.AdminController) :: any
local NameTags = require(CONTROLLERS.AdminController.NameTags) :: any

local MINE = Keys.PlayerAttributes.AdminNameTags
local FOR_ALL = Keys.AdminAttributes.NameTagsForAll
local IS_ADMIN = Keys.PlayerAttributes.IsAdmin
local ATTR = Keys.CombatantAttributes
local ADMIN = 2353469988
local STATE = CharacterState.Id

local function sharedModule(name: string): any
	local folder = ReplicatedStorage.Shared:FindFirstChild("Admin")
	local module = if folder then folder:FindFirstChild(name) else nil
	if module == nil then
		return nil
	end
	local ok, value = pcall(require, module)
	return if ok then value else nil
end

-- A caller with its own attribute store (the real ctx gets a Player).
local function fakeCaller(): any
	local attributes: { [string]: any } = {}
	return {
		UserId = ADMIN,
		Name = "LiamBorn",
		DisplayName = "Liam",
		GetAttribute = function(_self: any, key: string): any
			return attributes[key]
		end,
		SetAttribute = function(_self: any, key: string, value: any)
			attributes[key] = value
		end,
	}
end

-- Runs the command like the dispatcher does after parsing: Run, then the result normalized.
local function run(def: any, caller: any, host: Instance, state: string, who: string): any
	local ctx = Context.new({
		Caller = caller,
		Command = def,
		Args = { state, who },
		Raw = {},
		IsStudio = false,
		DryRun = false,
		Services = { NameTagsHost = host },
		Actions = nil,
		Admins = nil,
		Audit = nil,
		Effects = {},
		Env = { Players = {}, Teams = {}, Bots = {} },
		Limits = nil,
		Catalog = function(): any
			return { Version = 1, Commands = {} }
		end,
		Logger = { Info = function(...: any) end },
	})
	return Context.normalize(def.Run(ctx, state, who))
end

type Scene = {
	Root: Folder,
	Records: Folder,
	Owners: Folder,
	Gui: Folder,
	Player: Folder,
	Host: Folder,
	Anchors: { [number]: { [string]: Attachment } },
	Users: { [number]: any },
}

local INK_ALLY = Color3.fromRGB(190, 255, 40)
local INK_ENEMY = Color3.fromRGB(150, 60, 255)

-- Fake records (ReplicatedStorage.Combatants) and puppets (a part with HeadTop and SquidTop), outside the
-- Workspace. The viewer is 1 (team 1).
local function scene(): Scene
	local root = Instance.new("Folder")
	root.Name = "NameTagsSpec"
	root.Archivable = false
	local function folder(name: string): Folder
		local made = Instance.new("Folder")
		made.Name = name
		made.Parent = root
		return made
	end
	local s: Scene = {
		Root = root,
		Records = folder("Combatants"),
		Owners = folder("PaintOwners"),
		Gui = folder("PlayerGui"),
		Player = folder("Viewer"),
		Host = folder("Host"),
		Anchors = {},
		Users = {
			[1001] = { DisplayName = "Liam", Name = "LiamBorn" },
			[1003] = { DisplayName = "Mira", Name = "mira_ink" },
			[1007] = { DisplayName = "Sam", Name = "Sam" },
		},
	}
	s.Player:SetAttribute(IS_ADMIN, true)
	s.Player:SetAttribute(Keys.PlayerAttributes.CombatantId, 1)
	for owner, color in { [1] = INK_ALLY, [2] = INK_ENEMY } do
		local value = Instance.new("Color3Value")
		value.Name = tostring(owner)
		value.Value = color
		value.Parent = s.Owners
	end
	local function add(id: number, fields: { [string]: any })
		local record = Instance.new("Folder")
		record.Name = tostring(id)
		record:SetAttribute(ATTR.Id, id)
		record:SetAttribute(ATTR.Alive, true)
		record:SetAttribute(ATTR.State, STATE.KidGround)
		for key, value in fields do
			record:SetAttribute(key, value)
		end
		record:SetAttribute(ATTR.PaintOwnerId, record:GetAttribute(ATTR.TeamId))
		record.Parent = s.Records
		local part = Instance.new("Part")
		part.Name = "Puppet" .. id
		part.Anchored = true
		part.CFrame = CFrame.new(id * 6, 3, 0)
		part.Parent = root
		local head = Instance.new("Attachment")
		head.Name = "HeadTop"
		head.Position = Vector3.new(0, 2, 0)
		head.Parent = part
		local fin = Instance.new("Attachment")
		fin.Name = "SquidTop"
		fin.Position = Vector3.new(0, 0.5, 0)
		fin.Parent = part
		s.Anchors[id] = { HeadTop = head, SquidTop = fin }
	end
	add(1, { [ATTR.Kind] = "Player", [ATTR.DisplayName] = "Liam", [ATTR.UserId] = 1001, [ATTR.TeamId] = 1 }) -- the viewer
	add(2, { [ATTR.Kind] = "Bot", [ATTR.DisplayName] = "OpalFox", [ATTR.TeamId] = 2 }) -- an enemy bot
	add(3, { [ATTR.Kind] = "Player", [ATTR.DisplayName] = "Mira", [ATTR.UserId] = 1003, [ATTR.TeamId] = 1 }) -- a teammate
	add(4, { [ATTR.Kind] = "Bot", [ATTR.DisplayName] = "Jelly_og", [ATTR.TeamId] = 2, [ATTR.State] = STATE.SquidSwimming }) -- hidden in its ink
	add(5, { [ATTR.Kind] = "Bot", [ATTR.DisplayName] = "fena53", [ATTR.TeamId] = 2, [ATTR.State] = STATE.Dead, [ATTR.Alive] = false }) -- splatted
	add(6, { [ATTR.Kind] = "Bot", [ATTR.DisplayName] = "tom8904", [ATTR.TeamId] = 2, [ATTR.State] = STATE.SquidDry }) -- a squid on dry ground
	add(7, { [ATTR.Kind] = "Player", [ATTR.DisplayName] = "Sam", [ATTR.UserId] = 1007, [ATTR.TeamId] = 2 }) -- name = display name
	return s
end

local function tagsFor(s: Scene, heartbeat: any?): any
	return NameTags.new({
		Player = s.Player,
		Host = s.Host,
		GetParent = function(): Instance?
			return s.Gui
		end,
		Attachment = function(id: number, name: string): Attachment?
			local set = s.Anchors[id]
			return if set ~= nil then set[name] else nil
		end,
		Records = s.Records,
		PaintOwners = s.Owners,
		FindPlayer = function(userId: number): any
			return s.Users[userId]
		end,
		Heartbeat = if heartbeat ~= nil then heartbeat else false,
	})
end

local function ids(inspection: any): { number }
	local list = {}
	for _, tag in inspection.Tags do
		table.insert(list, tag.Id)
	end
	return list
end

local function tagOf(inspection: any, id: number): any
	for _, tag in inspection.Tags do
		if tag.Id == id then
			return tag
		end
	end
	return nil
end

local function guiFor(s: Scene, id: number): BillboardGui?
	local folder = s.Gui:FindFirstChild(NameTags.FolderName)
	if folder == nil then
		return nil
	end
	for _, gui in folder:GetChildren() do
		if gui:IsA("BillboardGui") and gui.Enabled and gui.Adornee ~= nil and gui.Adornee.Parent == s.Anchors[id].HeadTop.Parent then
			return gui
		end
	end
	return nil
end

local function enabledGuis(s: Scene): number
	local folder = s.Gui:FindFirstChild(NameTags.FolderName)
	local count = 0
	if folder ~= nil then
		for _, gui in folder:GetChildren() do
			if gui:IsA("BillboardGui") and gui.Enabled then
				count += 1
			end
		end
	end
	return count
end

return function(t: TestKit.Context)
	t.describe("the nametags command", function()
		local def: any = nil
		local host: Folder
		local before: any = nil

		t.beforeEach(function()
			def = (require :: any)(COMMAND)
			host = Instance.new("Folder")
			host.Name = "NameTagsHost"
			before = ReplicatedStorage:GetAttribute(FOR_ALL)
		end)

		t.afterEach(function()
			host:Destroy()
			-- the real ReplicatedStorage is never written by these cases
			t.expect(ReplicatedStorage:GetAttribute(FOR_ALL)).toBe(before)
		end)

		t.it("is a Tools command with an on / off / toggle state and a me / everyone target", function()
			t.expect(def.Name).toBe("nametags")
			t.expect(def.Group).toBe("Tools")
			t.expect(#def.Args).toBe(2)
			local state, who = def.Args[1], def.Args[2]
			t.expect(state.Name).toBe("state")
			t.expect(state.Type).toBe("Choice")
			t.expect(state.Optional).toBe(true)
			t.expect(state.Default).toBe("toggle")
			t.expect(state.Options.Choices).toEqual({ "on", "off", "toggle" })
			t.expect(who.Name).toBe("who")
			t.expect(who.Type).toBe("Choice")
			t.expect(who.Default).toBe("me")
			t.expect(who.Options.Choices).toEqual({ "me", "everyone" })
			local ok, problem = Registry.validate(def, sharedModule("ArgTypes"), 8, "Admin.")
			t.expect(problem).toBeNil()
			t.expect(ok).toBe(true)
		end)

		t.it("me: switches the caller's AdminNameTags attribute and says so", function()
			local caller = fakeCaller()
			local result = run(def, caller, host, "toggle", "me")
			t.expect(result.Ok).toBe(true)
			t.expect(result.Text).toBe("Name tags on for you (through walls)")
			t.expect(caller:GetAttribute(MINE)).toBe(true)
			t.expect(host:GetAttribute(FOR_ALL)).toBeNil()
			t.expect(run(def, caller, host, "on", "me").Text).toBe("Name tags are already on for you")
			t.expect(caller:GetAttribute(MINE)).toBe(true)
			t.expect(run(def, caller, host, "toggle", "me").Text).toBe("Name tags off for you")
			t.expect(caller:GetAttribute(MINE)).toBeNil() -- off clears it
			t.expect(run(def, caller, host, "off", "me").Text).toBe("Name tags are already off for you")
			t.expect(run(def, caller, host, "on", "me").Ok).toBe(true)
			t.expect(caller:GetAttribute(MINE)).toBe(true)
		end)

		t.it("everyone: switches the server-wide NameTagsForAll and says so", function()
			local caller = fakeCaller()
			local result = run(def, caller, host, "on", "everyone")
			t.expect(result.Ok).toBe(true)
			t.expect(result.Text).toBe("Name tags on for everyone")
			t.expect(host:GetAttribute(FOR_ALL)).toBe(true)
			t.expect(caller:GetAttribute(MINE)).toBeNil()
			t.expect(run(def, caller, host, "on", "everyone").Text).toBe("Name tags are already on for everyone")
			-- the admin's own tags can go off while everyone's stay on
			run(def, caller, host, "on", "me")
			t.expect(run(def, caller, host, "off", "me").Text).toBe("Name tags off for you (everyone's tags are still on)")
			t.expect(host:GetAttribute(FOR_ALL)).toBe(true)
			t.expect(run(def, caller, host, "toggle", "everyone").Text).toBe("Name tags off for everyone")
			t.expect(host:GetAttribute(FOR_ALL)).toBeNil() -- off clears it
		end)

		local ArgTypes = sharedModule("ArgTypes")
		local ArgWalk = sharedModule("ArgWalk")
		if ArgTypes == nil or ArgWalk == nil then
			t.skip("runs through the real pipeline (needs Shared.Admin.ArgTypes and ArgWalk)", function() end)
			return
		end

		t.it("runs through the real pipeline: defaults, choices and replies", function()
			local AdminService = require(AdminFolder) :: any
			local caller = fakeCaller()
			local replies: { any } = {}
			local warnings: { string } = {}
			local runtime = AdminService.new({
				Admins = { ADMIN },
				Commands = { COMMAND },
				ArgTypes = ArgTypes,
				ArgWalk = ArgWalk,
				Services = { NameTagsHost = host },
				Actions = false,
				Logger = { Info = function(...: any) end },
				Warn = function(message: string)
					table.insert(warnings, message)
				end,
				Register = function(_name: string, _handler: any): any
					return function() end
				end,
				Effects = {
					IsStudio = function(): boolean
						return false
					end,
					Now = function(): number
						return 5000
					end,
					Fire = function(_player: any, payload: any)
						table.insert(replies, payload)
					end,
					GetEnv = function(_caller: any): any
						return { Players = {}, Teams = {}, Bots = {} }
					end,
				},
			})
			-- no args: toggle, for me
			local first = runtime:Dispatch(caller, "nametags", {})
			t.expect(first.Ok).toBe(true)
			t.expect(caller:GetAttribute(MINE)).toBe(true)
			t.expect(replies[#replies].Kind).toBe("AdminResult")
			t.expect(replies[#replies].Text).toBe("Name tags on for you (through walls)")
			t.expect(replies[#replies].Data.Command).toBe("nametags")
			-- everyone, on and off
			t.expect(runtime:Dispatch(caller, "nametags", { "on", "everyone" }).Text).toBe("Name tags on for everyone")
			t.expect(host:GetAttribute(FOR_ALL)).toBe(true)
			t.expect(runtime:Dispatch(caller, "nametags", { "off", "everyone" }).Text).toBe("Name tags off for everyone")
			t.expect(host:GetAttribute(FOR_ALL)).toBeNil()
			-- a state that isn't a choice refuses on its prompt and changes nothing
			local refused = runtime:Dispatch(caller, "nametags", { "maybe" })
			t.expect(refused.Ok).toBe(false)
			t.expect(replies[#replies].Data.Arg).toBe(1)
			t.expect(caller:GetAttribute(MINE)).toBe(true)
			local wrongWho = runtime:Dispatch(caller, "nametags", { "on", "them" })
			t.expect(wrongWho.Ok).toBe(false)
			t.expect(replies[#replies].Data.Arg).toBe(2)
			t.expect(warnings).toEqual({})
		end)
	end)

	t.describe("AdminController.NameTags", function()
		local s: Scene
		local tags: any = nil

		t.beforeEach(function()
			s = scene()
			tags = nil
		end)

		t.afterEach(function()
			if tags ~= nil then
				tags:Destroy()
			end
			s.Root:Destroy()
		end)

		t.it("Admin mode: a tag over every other living character, through walls, out to 1000 studs", function()
			tags = tagsFor(s)
			tags:SetMode("Admin")
			local seen = tags:Inspect()
			t.expect(seen.Mode).toBe("Admin")
			-- not the viewer (1), not the splatted bot (5); the swimmer (4) too: admins find everyone
			t.expect(ids(seen)).toEqual({ 2, 3, 4, 6, 7 })
			for _, tag in seen.Tags do
				t.expect(tag.AlwaysOnTop).toBe(true)
				t.expect(tag.MaxDistance).toBe(1000)
			end
			t.expect(tagOf(seen, 2).Anchor).toBe("HeadTop")
			t.expect(tagOf(seen, 4).Anchor).toBe("SquidTop") -- squid form
			t.expect(tagOf(seen, 6).Anchor).toBe("SquidTop")
			-- DisplayName, and @Name under it only when it differs; bots have no user name
			t.expect(tagOf(seen, 3).Text).toBe("Mira")
			t.expect(tagOf(seen, 3).User).toBe("@mira_ink")
			t.expect(tagOf(seen, 7).Text).toBe("Sam")
			t.expect(tagOf(seen, 7).User).toBeNil()
			t.expect(tagOf(seen, 2).Text).toBe("OpalFox")
			t.expect(tagOf(seen, 2).User).toBeNil()
		end)

		t.it("draws Builder Sans white text with a dark outline and an ink-colour line", function()
			tags = tagsFor(s)
			tags:SetMode("Admin")
			local gui = guiFor(s, 3) :: BillboardGui
			t.expect(gui).never.toBeNil()
			t.expect(gui.Adornee).toBe(s.Anchors[3].HeadTop)
			t.expect(gui.LightInfluence).toBe(0)
			local name = gui:FindFirstChild("DisplayName") :: TextLabel
			t.expect(name.Text).toBe("Mira")
			t.expect(string.find(name.FontFace.Family, "BuilderSans", 1, true) ~= nil).toBe(true)
			t.expect(name.FontFace.Weight).toBe(Enum.FontWeight.Bold)
			t.expect(name.TextColor3).toEqual(Color3.new(1, 1, 1))
			local outline = name:FindFirstChildOfClass("UIStroke") :: UIStroke
			t.expect(outline).never.toBeNil()
			t.expect(outline.Color.R < 0.2).toBe(true)
			local user = gui:FindFirstChild("UserName") :: TextLabel
			t.expect(user.Visible).toBe(true)
			t.expect(user.Text).toBe("@mira_ink")
			t.expect(user.TextSize < name.TextSize).toBe(true)
			local accent = gui:FindFirstChild("Accent") :: Frame
			t.expect(accent.Visible).toBe(true)
			t.expect(accent.BackgroundColor3).toEqual(INK_ALLY)
			local bot = guiFor(s, 2) :: BillboardGui
			t.expect((bot:FindFirstChild("UserName") :: TextLabel).Visible).toBe(false)
			t.expect((bot:FindFirstChild("Accent") :: Frame).BackgroundColor3).toEqual(INK_ENEMY)
		end)

		t.it("Everyone mode: walls hide the tags, 150 studs, never over an enemy hidden in its ink", function()
			tags = tagsFor(s)
			tags:SetMode("Everyone")
			local seen = tags:Inspect()
			t.expect(ids(seen)).toEqual({ 2, 3, 6, 7 })
			for _, tag in seen.Tags do
				t.expect(tag.AlwaysOnTop).toBe(false)
				t.expect(tag.MaxDistance).toBe(150)
			end
			-- a teammate in its ink keeps its tag (on the fin); an enemy diving in loses it
			s.Records["3"]:SetAttribute(ATTR.State, STATE.SquidSwimming)
			s.Records["2"]:SetAttribute(ATTR.State, STATE.SquidWallSwimming)
			tags:Refresh()
			seen = tags:Inspect()
			t.expect(ids(seen)).toEqual({ 3, 6, 7 })
			t.expect(tagOf(seen, 3).Anchor).toBe("SquidTop")
			-- out of the ink again: back
			s.Records["2"]:SetAttribute(ATTR.State, STATE.KidGround)
			tags:Refresh()
			t.expect(ids(tags:Inspect())).toEqual({ 2, 3, 6, 7 })
		end)

		t.it("drops a splatted character's tag and one without a puppet at the next rebuild", function()
			tags = tagsFor(s)
			tags:SetMode("Admin")
			s.Records["2"]:SetAttribute(ATTR.Alive, false)
			s.Anchors[6] = nil
			tags:Refresh()
			t.expect(ids(tags:Inspect())).toEqual({ 3, 4, 7 })
			t.expect(enabledGuis(s)).toBe(3)
		end)

		t.it("follows the server-written switches; Admin mode needs IsAdmin and wins over Everyone", function()
			tags = tagsFor(s)
			tags:Start()
			t.expect(tags:GetMode()).toBe("Off")
			t.expect(s.Gui:FindFirstChild(NameTags.FolderName)).toBeNil() -- nothing built while off
			s.Host:SetAttribute(FOR_ALL, true)
			task.wait() -- attribute signals may be deferred
			t.expect(tags:GetMode()).toBe("Everyone")
			t.expect(#tags:Inspect().Tags).toBe(4)
			s.Player:SetAttribute(MINE, true)
			task.wait()
			t.expect(tags:GetMode()).toBe("Admin")
			t.expect(#tags:Inspect().Tags).toBe(5)
			local pool = tags:Inspect().Pool
			s.Player:SetAttribute(IS_ADMIN, false)
			task.wait()
			t.expect(tags:GetMode()).toBe("Everyone")
			s.Host:SetAttribute(FOR_ALL, nil)
			task.wait()
			t.expect(tags:GetMode()).toBe("Off")
			t.expect(enabledGuis(s)).toBe(0)
			-- back on: the same BillboardGuis, no new ones
			s.Player:SetAttribute(IS_ADMIN, true)
			task.wait()
			t.expect(tags:GetMode()).toBe("Admin")
			t.expect(tags:Inspect().Pool).toBe(pool)
			tags:Stop()
			t.expect(tags:GetMode()).toBe("Off")
			t.expect(enabledGuis(s)).toBe(0)
		end)

		t.it("rebuilds on its heartbeat at a modest rate, not every frame", function()
			local heartbeat = Signal.new()
			tags = tagsFor(s, heartbeat)
			tags:SetMode("Admin")
			t.expect(#tags:Inspect().Tags).toBe(5)
			s.Records["7"]:SetAttribute(ATTR.Alive, false)
			heartbeat:Fire(1 / 60)
			t.expect(#tags:Inspect().Tags).toBe(5) -- not yet
			for _ = 1, 12 do
				heartbeat:Fire(1 / 60)
			end
			t.expect(#tags:Inspect().Tags).toBe(4) -- after 1 / Rate seconds
			tags:SetMode("Off")
			s.Records["7"]:SetAttribute(ATTR.Alive, true)
			for _ = 1, 30 do
				heartbeat:Fire(1 / 60)
			end
			t.expect(#tags:Inspect().Tags).toBe(0) -- off: no rebuilds
		end)

		t.it("builds the tags again if PlayerGui lost its folder", function()
			tags = tagsFor(s)
			tags:SetMode("Admin")
			local folder = s.Gui:FindFirstChild(NameTags.FolderName) :: Folder
			folder:Destroy()
			tags:Refresh()
			t.expect(s.Gui:FindFirstChild(NameTags.FolderName)).never.toBeNil()
			t.expect(enabledGuis(s)).toBe(5)
		end)
	end)

	t.describe("AdminController wiring", function()
		local s: Scene

		t.beforeEach(function()
			s = scene()
			AdminController:SetEffects({
				Fire = function(_name: string, _payload: any) end,
				On = function(_name: string, _handler: (any) -> ()): any
					return { Disconnect = function() end }
				end,
				GetLocalPlayer = function(): any
					return s.Player
				end,
				GetPlayerGui = function(): Instance?
					return s.Gui
				end,
				InputBegan = Signal.new(),
				DeviceChanged = Signal.new(),
				GetFocusedTextBox = function(): TextBox?
					return nil
				end,
				IsKeyDown = function(): boolean
					return false
				end,
				SetCursorFree = function(_free: boolean) end,
				GetDevice = function(): string
					return "KeyboardMouse"
				end,
				IsStudio = function(): boolean
					return false
				end,
				BuildEnv = function(): any
					return { Players = {}, Teams = {}, Bots = {} }
				end,
				Delay = function(_seconds: number, _fn: () -> ()) end,
				NameTagHost = function(): Instance?
					return s.Host
				end,
				GetAttachment = function(id: number, name: string): Attachment?
					local set = s.Anchors[id]
					return if set ~= nil then set[name] else nil
				end,
			})
			AdminController:Init()
			AdminController:Start()
		end)

		t.afterEach(function()
			AdminController:Stop()
			AdminController:SetEffects(nil)
			s.Root:Destroy()
		end)

		t.it("starts the tags with the controller and shows their state", function()
			local state = AdminController:GetState().NameTags
			t.expect(state).never.toBeNil()
			t.expect(state.Mode).toBe("Off")
			s.Player:SetAttribute(MINE, true)
			task.wait()
			t.expect(AdminController:GetState().NameTags.Mode).toBe("Admin")
			s.Player:SetAttribute(MINE, nil)
			s.Host:SetAttribute(FOR_ALL, true)
			task.wait()
			t.expect(AdminController:GetState().NameTags.Mode).toBe("Everyone")
			AdminController:Stop()
			t.expect(s.Gui:FindFirstChild(NameTags.FolderName)).toBeNil()
		end)
	end)
end
