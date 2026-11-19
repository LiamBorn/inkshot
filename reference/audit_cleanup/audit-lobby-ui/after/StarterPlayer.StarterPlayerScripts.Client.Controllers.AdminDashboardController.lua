--!strict
--[[
	AdminDashboardController: the admin dashboard (the user's Figma "AdminPanel", group 822:2425 -> "AdminPanel v2"
	852:146). Admin dashboard build, 2026-10-14. Plan: reference/admin_dashboard/PLAN.md; record:
	reference/admin_dashboard/build/CHANGES.md.

	* Who: only players the server marks IsAdmin (AdminConfig UserIds). The server gives the ScreenGui
	  "AdminDashboardScreen" to admins only (AdminDashboardService, from ServerStorage.AdminUi); nobody else has it.
	* Opening: the "]" key (UserInputService, KeyCode.RightBracket; not an InputConfig action, the same reason as
	  AdminController's "\"), the lobby's gold Admin badge and the match HUD's "Admin ]" row (HudEntry). Esc / ] /
	  the Close plate / gamepad B close it. While it is open the mouse is free (InputController:SetCursorFree).
	  Gamepad (review fix 2026-10-14): the first control is selected on open, the D-pad steps a selected slider, B
	  closes an open list first. There is no gamepad button that opens it (admins play on keyboard).
	* Sending: every row goes through AdminController:Run (the "\" bar's request path: one in flight, server
	  re-checks the admin list, re-parses every argument, guards, audit). Dropdown options and argument encoding come
	  from the commands' own ArgTypes. Rows only ever show what the server wrote (Player / ReplicatedStorage
	  attributes); a toggle flips at once and goes back if the server refuses.
	* Rollback: set this module's attribute Enabled = false (the bar and every command keep working).
	* Children: DashModel (pure), DashView (binder + motion), HudEntry (lobby badge, match row).
	  Studio DevBridge (BindableFunction "DevBridge"): Open, Close, Toggle, Page <id>, Press { Page, Title, What,
	  Index? }, Pick { Page, Title, Label }, Value { Page, Title, Value }, State.
	Public: :Open() :Close() :Toggle() :IsOpen() :GetState()
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local PerfProbe = require(game:GetService("ReplicatedStorage").Shared.Diagnostics.PerfProbe) -- (2026-11-13, round 4 perf pass) step label for perf captures
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage.Shared.Config.AdminDashboardConfig)
local ArgTypes = require(ReplicatedStorage.Shared.Admin.ArgTypes)
local Log = require(ReplicatedStorage.Shared.Utilities.Log)

local DashModel = require(script.DashModel)
local DashView = require(script.DashView)
local HudEntry = require(script.HudEntry)

local log = Log.new("AdminDashboard")

local AdminDashboardController = {
	Name = "AdminDashboardController",
	Dependencies = { "AdminController", "InputController" } :: { string },
}

local AdminController: any = nil
local InputController: any = nil
local view: any = nil
local hud: any = nil
local started = false
local connections: { RBXScriptConnection } = {}
local queue: { any } = {}
local inflight: any = nil
local optionCache: { [any]: { any } } = {}
local weaponStyles: { [string]: string }? = nil

local function localPlayer(): Player
	return Players.LocalPlayer
end

local function isAdmin(): boolean
	local p = localPlayer()
	return p ~= nil and p:GetAttribute("IsAdmin") == true
end

local function isLobby(): boolean
	local p = localPlayer()
	return p == nil or p:GetAttribute("Deployed") ~= true
end

local function weaponClass(id: any): string?
	if weaponStyles == nil then
		weaponStyles = {}
		local ok, cfg = pcall(function()
			return require(ReplicatedStorage.Shared.Config.CrosshairConfig) :: any
		end)
		if ok and type(cfg) == "table" then
			local map = cfg.Weapons or cfg.ByWeapon or {}
			for wid, style in map do
				local s = if type(style) == "table" then (style.Style or style.Kind) else style
				if type(s) == "string" then
					(weaponStyles :: any)[wid] = s
				end
			end
		end
	end
	local style = (weaponStyles :: any)[tostring(id)]
	return style and Config.WeaponClass.ByStyle[style] or nil
end

-- the DebugCommand limits (AdminProtocol): how many args, how many bytes each
local limits: any = nil
local function protocolLimits(): any
	if limits == nil then
		local ok, p = pcall(function()
			return require((ReplicatedStorage.Shared.Admin :: any).AdminProtocol) :: any
		end)
		limits = {
			MaxArgs = if ok and type(p) == "table" and type(p.MaxArgs) == "number" then p.MaxArgs else 8,
			MaxBytes = if ok and type(p) == "table" and type(p.MaxArgBytes) == "number" then p.MaxArgBytes else 64,
		}
	end
	return limits
end

local itemCatalog: any = nil
local function itemInfo(id: any): any
	if itemCatalog == nil then
		local ok, cat = pcall(function()
			return require(ReplicatedStorage.Shared.Config.ItemCatalog) :: any
		end)
		itemCatalog = if ok and type(cat) == "table" then cat else false
	end
	local items = itemCatalog and itemCatalog.Items
	return if type(items) == "table" then items[tostring(id)] else nil
end

local function context(pv: any): any
	return {
		Catalog = if AdminController and AdminController.GetCatalog then AdminController:GetCatalog() else {},
		Env = if AdminController and AdminController.BuildEnv then AdminController:BuildEnv() else {},
		ArgTypes = ArgTypes,
		Target = pv and pv.Target,
		Stored = pv and pv.Stored or {},
		Lobby = isLobby(),
		LocalUserId = localPlayer() and localPlayer().UserId,
		WeaponClass = weaponClass,
		WeaponClassOrder = Config.WeaponClass.Order,
		ItemInfo = itemInfo,
		MaxArgs = protocolLimits().MaxArgs,
		MaxBytes = protocolLimits().MaxBytes,
	}
end

local function options(rv: any): { any }
	local opts = DashModel.options(context(rv.Page), rv.Row)
	optionCache[rv] = opts
	return opts
end

------------------------------------------------------------------------------------------------ sending
local function enqueue(rv: any, requests: { any })
	-- a newer press of the same row replaces its waiting (unsent) requests
	for i = #queue, 1, -1 do
		if queue[i].Rv == rv then
			table.remove(queue, i)
		end
	end
	local lobby = isLobby() -- (live check 2026-10-14) the toast's "starts when you deploy" is about when it was SENT
	for i, r in requests do
		table.insert(queue, { Rv = rv, Request = r, Last = i == #requests, Lobby = lobby })
	end
	if view and rv then
		view:Pending(rv, true)
	end
end

local function answer(entry: any, ok: boolean, text: string, data: any)
	local lines: { string }? = nil
	if type(data) == "table" and type(data.Lines) == "table" then
		lines = {}
		for _, l in data.Lines do
			if type(l) == "string" then
				table.insert(lines :: any, l)
			end
		end
	end
	if view and (entry.Last or not ok) then
		local row = entry.Rv and entry.Rv.Row
		local ctx = context(entry.Rv and entry.Rv.Page)
		if entry.Lobby ~= nil then
			ctx.Lobby = entry.Lobby
		end
		local reply = DashModel.reply(row, ok, text, ctx)
		-- (review fix 2026-10-14) an answer that lands while the panel is closed shows on the "\" bar's toast,
		-- which is always on screen (a refused Kick / Ban / Shutdown is never lost)
		local closed = not view:IsOpen() and AdminController ~= nil and AdminController.ShowResult ~= nil
		view:Answer(entry.Rv, ok, reply, lines, closed)
		if closed then
			AdminController:ShowResult(ok, reply, lines)
		end
	end
	if not ok then
		-- the rest of this row's requests are dropped
		for i = #queue, 1, -1 do
			if queue[i].Rv == entry.Rv then
				table.remove(queue, i)
			end
		end
	end
end

local function pump()
	if inflight ~= nil or #queue == 0 or AdminController == nil or AdminController.Run == nil then
		return
	end
	local entry = queue[1]
	local sent, why = AdminController:Run(entry.Request.Command, entry.Request.Args, function(ok: boolean, text: string, data: any)
		if inflight == entry then
			inflight = nil
		end
		answer(entry, ok, text, data)
	end)
	if sent then
		table.remove(queue, 1)
		inflight = entry
	elseif why ~= "Busy" then
		table.remove(queue, 1)
		answer(entry, false, if why == "NotAdmin" then "You're not an admin" else "Couldn't send that", nil)
	end -- Busy: the "\" bar has a request out; try again next frame
end

local function act(rv: any, what: string, payload: any)
	if rv == nil then
		if what == "Close" then
			AdminDashboardController:Close()
		end
		return
	end
	local row = rv.Row
	local ctx = context(rv.Page)
	local send, values = row.Send, {} :: { [string]: any }
	if what == "Toggle" then
		values.state = payload
		if payload == false and row.SendOff then
			send = row.SendOff
		end
	elseif what == "Value" then
		values.value = payload
	elseif what == "Pick" then
		if type(payload) == "table" and payload.Send then
			send = payload.Send
		else
			values.value = payload and payload.Wire
		end
	elseif what == "Button" then
		if payload.Local == "CommandBar" then
			if AdminController and AdminController.Open then
				AdminController:Open()
			end
			return
		end
		send = payload.Send
	elseif what == "Text" then
		values.text = payload
	end
	if send == nil then
		return
	end
	local requests, why = DashModel.resolve(ctx, send, values)
	if requests == nil then
		view:Answer(rv, false, why or "Can't send that")
		return
	end
	enqueue(rv, requests)
end

------------------------------------------------------------------------------------------------ state from attributes
local function targetPlayer(pv: any): Player?
	local t = pv.Target
	if t == nil then
		return nil
	end
	if t.Kind == "Me" then
		return localPlayer()
	elseif t.Kind == "Player" and t.UserId then
		return Players:GetPlayerByUserId(t.UserId)
	end
	return nil
end

local function labelFor(rv: any, value: any): string?
	local opts = optionCache[rv] or options(rv)
	for _, o in opts do
		if not o.Header and (o.Value == value or o.Wire == value or tostring(o.Wire) == tostring(value)) then
			return o.Label
		end
	end
	return nil
end

local function syncPage(pv: any)
	local who = targetPlayer(pv)
	for _, rv in pv.Rows do
		local row = rv.Row
		local st = row.State
		if st == nil then
			continue
		end
		if st.Replicated then
			local v = ReplicatedStorage:GetAttribute(st.Replicated) == true
			if st.Invert then
				v = not v
			end
			view:SyncState(rv, v)
		elseif st.NameTags then
			local me = localPlayer()
			local value = if ReplicatedStorage:GetAttribute("NameTagsForAll") == true then "everyone"
				elseif me and me:GetAttribute("AdminNameTags") == true then "me"
				else "off"
			view:SyncState(rv, { Value = value, Label = if value == "everyone" then "Everyone" elseif value == "me" then "Just me" else "Off" })
		elseif st.Attr and who then
			local v = who:GetAttribute(st.Attr)
			if row.Kind == "Dropdown" then
				if v == nil or v == "" then
					view:SyncState(rv, { Value = "", Label = (row.First and row.First.Label) or row.Placeholder or "Pick" })
				elseif st.Player then
					local p = Players:GetPlayerByUserId(tonumber(v) or 0)
					view:SyncState(rv, { Value = v, Label = p and p.DisplayName or tostring(v) })
				else
					view:SyncState(rv, { Value = v, Label = labelFor(rv, v) or tostring(v) })
				end
			else
				view:SyncState(rv, v)
			end
		end
	end
end

-- (2026-11-13, round 4 perf, audit client_ui_meta#13 / #28) the count depends only on the player's attributes: it is kept
-- until one changes (AttributeChanged) instead of ~15 GetAttribute calls every Heartbeat
local powersPlayer: Player? = nil
local powersCount: number? = nil
local function powersOn(): number
	local p = localPlayer()
	if p == nil then
		return 0
	end
	if p ~= powersPlayer then
		powersPlayer = p
		powersCount = nil
		p.AttributeChanged:Connect(function()
			powersCount = nil
		end)
	end
	if powersCount ~= nil then
		return powersCount
	end
	local n = 0
	for _, row in Config.Pages[1].Rows do
		local st = row.State
		if st and st.Attr and row.Kind ~= "Dropdown" then
			local v = p:GetAttribute(st.Attr)
			if v == true or (type(v) == "number" and math.abs(v - 1) > 1e-6) then
				n += 1
			end
		end
	end
	if p:GetAttribute("AdminWeapon") ~= nil then
		n += 1
	end
	powersCount = n
	return n
end

------------------------------------------------------------------------------------------------ lifecycle
local function step(dt: number)
	if view == nil then
		return
	end
	pump()
	local pv = view.Pages[view.Page]
	if pv and view:IsOpen() then
		syncPage(pv)
	end
	view:Step(dt)
	if hud then
		hud:Step(dt, view:IsOpen(), powersOn())
	end
end

local function onInput(input: InputObject, gameProcessed: boolean)
	if view == nil then
		return
	end
	local key = input.KeyCode
	local focused = UserInputService:GetFocusedTextBox()
	if key == Config.Key then
		if focused ~= nil then
			return -- typing in chat or a text row
		end
		if hud then
			hud:KeyPressed()
		end
		AdminDashboardController:Toggle()
	elseif view:IsOpen() and focused == nil and (key == Enum.KeyCode.Escape or key == Enum.KeyCode.ButtonB) then
		if key == Enum.KeyCode.ButtonB and view:Back() then
			return -- (review fix 2026-10-14) B closes an open list first
		end
		AdminDashboardController:Close()
	elseif view:IsOpen() and (key == Enum.KeyCode.DPadLeft or key == Enum.KeyCode.DPadRight) then
		view:PadStep(if key == Enum.KeyCode.DPadLeft then -1 else 1)
	end
end

local function makeBridge()
	if not RunService:IsStudio() then
		return
	end
	local bf = Instance.new("BindableFunction")
	bf.Name = "DevBridge"
	bf.OnInvoke = function(command: any, arg: any): any
		if view == nil then
			return { Ready = false, IsAdmin = isAdmin() }
		end
		if command == "Open" then
			AdminDashboardController:Open()
		elseif command == "Close" then
			AdminDashboardController:Close()
		elseif command == "Toggle" then
			AdminDashboardController:Toggle()
		elseif command == "Page" then
			view:SetPage(tostring(arg))
		elseif command == "Press" or command == "Pick" or command == "Value" then
			local rv = view:Find(arg.Page, arg.Title)
			assert(rv, "no row " .. tostring(arg.Page) .. " / " .. tostring(arg.Title))
			if command == "Press" then
				view:Press(rv, arg.What, arg.Index)
			elseif command == "Value" then
				view:Press(rv, "Value", arg.Value)
			else
				view:Press(rv, "Open")
				local list = view.List
				local want = string.lower(tostring(arg.Label))
				local found = nil
				for i, o in (list and list.Options) or {} do
					if not o.Header and string.lower(o.Label) == want then
						found = i
						break
					end
				end
				for i, o in (if found then {} else (list and list.Options) or {}) do
					if not o.Header and string.find(string.lower(o.Label), want, 1, true) then
						found = i
						break
					end
				end
				if found then
					view:Press(rv, "Pick", found)
				end
			end
		end
		return AdminDashboardController:GetState()
	end
	bf.Parent = script
end

local function boot()
	local player = localPlayer()
	if player == nil then
		return
	end
	while not isAdmin() do
		player:GetAttributeChangedSignal("IsAdmin"):Wait()
	end
	local gui = player:WaitForChild("PlayerGui"):WaitForChild(Config.ScreenName, 60) :: any
	if gui == nil then
		log:Warn("no %s in PlayerGui (the server gives it to admins)", Config.ScreenName)
		return
	end
	if gui:GetAttribute("Version") ~= Config.Version then
		log:Warn("%s is not %s; dashboard off", Config.ScreenName, Config.Version)
		return
	end
	gui.DisplayOrder = Config.DisplayOrder
	gui.ResetOnSpawn = false
	view = DashView.new(gui, {
		Act = act,
		Options = options,
		Lobby = isLobby,
	})
	hud = HudEntry.new(view, function()
		AdminDashboardController:Toggle()
	end)
	table.insert(connections, UserInputService.InputBegan:Connect(onInput))
	table.insert(connections, UserInputService.InputChanged:Connect(function(input)
		if view then
			view:InputChanged(input)
		end
	end))
	table.insert(connections, UserInputService.InputEnded:Connect(function(input)
		if view then
			view:InputEnded(input)
		end
	end))
	-- Heartbeat, not RenderStepped: requests and state keep moving while the window isn't drawing
	table.insert(connections, RunService.Heartbeat:Connect(PerfProbe.Wrap("AdminDashboardController", step)))
	makeBridge()
	log:Info("ready")
end

function AdminDashboardController:Init()
	AdminController = require(script.Parent.AdminController) :: any
	InputController = require(script.Parent.InputController) :: any
end

function AdminDashboardController:Start()
	if started or script:GetAttribute("Enabled") == false then
		return
	end
	started = true
	task.spawn(boot)
end

function AdminDashboardController:Open()
	if view == nil or view:IsOpen() then
		return
	end
	view:Open()
	if InputController and InputController.SetCursorFree then
		InputController:SetCursorFree("AdminDashboard", true)
	end
end

function AdminDashboardController:Close()
	if view == nil or not view:IsOpen() then
		return
	end
	view:Close()
	if InputController and InputController.SetCursorFree then
		InputController:SetCursorFree("AdminDashboard", false)
	end
end

function AdminDashboardController:Toggle()
	if view and view:IsOpen() then
		AdminDashboardController:Close()
	else
		AdminDashboardController:Open()
	end
end

function AdminDashboardController:IsOpen(): boolean
	return view ~= nil and view:IsOpen()
end

function AdminDashboardController:GetState(): { [string]: any }
	return {
		Ready = view ~= nil,
		IsAdmin = isAdmin(),
		Lobby = isLobby(),
		Queue = #queue,
		Inflight = inflight and inflight.Request.Command or nil,
		PowersOn = powersOn(),
		View = view and view:Inspect() or nil,
		Hud = hud and hud:Inspect() or nil,
	}
end

function AdminDashboardController:Stop()
	for _, c in connections do
		c:Disconnect()
	end
	connections = {}
	if view then
		view:Destroy()
	end
	if hud then
		hud:Destroy()
	end
	view, hud = nil, nil
	started = false
end

return AdminDashboardController
