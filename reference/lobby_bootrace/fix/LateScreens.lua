--!strict
--[[
	LateScreens — (2026-10-08) the lobby's designer screens bind even when UiScreens binds them late.

	A starved client once took ~55 s to bind the 14 designer screens (UiScreens binds one per frame), so a 30 s
	UiScreens:WaitFor ran out and the controller went without that screen for the whole session (MatchHud had the
	same bug with SplattedScreen: reference/splatted_bootrace). LobbyController waits through a tracker instead:
	  :Wait(name) -> ScreenGui?   the first pass: UiScreens:WaitFor(name, timeout). nil puts the screen on the late
	                              list (its wait ran out, or UiScreens is ready without it)
	  :Watch()                    after the first pass: binds the late screens UiScreens has now and, while any is
	                              late, again on UiScreens.Bound (one screen bound) and UiScreens.Ready (all bound)
	  :Flush()                    binds the late screens UiScreens has now (Watch's handler)
	  :GetLate() -> { string }    :IsLate(name) -> boolean    :GetHistory() -> { string }    :Destroy()
	Handlers: Bind(name, gui) for a late screen once UiScreens has it; Missing(name) once UiScreens is ready
	without it (that part of the lobby stays off, as before). Each late screen gets exactly one of the two. A Bind
	that errors is logged and the other screens still bind. The signals are dropped once nothing is late.
	`ui` is the UiScreens module or anything with WaitFor / Get / IsReady and optional Bound / Ready signals (the
	Lobby/LateScreens spec passes a fake whose WaitFor returns nil at first).
	LateScreens.catchUp(name, context) -> { Show, Exit }  (pure) what LobbyController's catchUp does for a late
	screen: Show = the flow shows it already (UiScreens refused it while unbound), so it shows again, filled and
	with its entrance; Exit = that is the lobby screen under the deploy splatter, which leaves again.
	Owner: LobbyController (2026-10-08, reference/lobby_bootrace).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local Log = require(ReplicatedStorage.Shared.Utilities.Log)

local log = Log.new("LobbyController")

export type Ui = {
	WaitFor: (self: any, name: string, timeout: number?) -> ScreenGui?,
	Get: (self: any, name: string) -> ScreenGui?,
	IsReady: (self: any) -> boolean,
	Bound: any?,
	Ready: any?,
}

export type Handlers = {
	Bind: (name: string, gui: ScreenGui) -> (),
	Missing: (name: string) -> (),
}

export type Tracker = {
	Wait: (self: Tracker, name: string) -> ScreenGui?,
	Watch: (self: Tracker) -> (),
	Flush: (self: Tracker) -> (),
	GetLate: (self: Tracker) -> { string },
	IsLate: (self: Tracker, name: string) -> boolean,
	GetHistory: (self: Tracker) -> { string },
	Destroy: (self: Tracker) -> (),
}

export type CatchUpContext = {
	Started: boolean, -- the lobby has presented (its first apply ran: before that, it shows the screen itself)
	Shown: string?, -- the screen the flow shows (LobbyController's shownScreen)
	RoomOpen: boolean, -- the showroom covers the lobby's screens (closing it shows the screen again)
	Exiting: boolean, -- the deploy splatter runs (the lobby screen is leaving)
}

export type CatchUp = { Show: boolean, Exit: boolean }

local LateScreens = {}

LateScreens.HistoryLimit = 40
LateScreens.Signals = table.freeze({ "Bound", "Ready" }) -- the UiScreens signals a late screen binds on

local function asScreen(value: any): ScreenGui?
	return if typeof(value) == "Instance" and value:IsA("ScreenGui") then value else nil
end

function LateScreens.catchUp(name: string, context: CatchUpContext): CatchUp
	local show = context.Started and context.Shown == name and not context.RoomOpen
	return {
		Show = show,
		Exit = show and context.Exiting and name == Keys.UiScreens.LobbyScreen,
	}
end

function LateScreens.new(ui: Ui, handlers: Handlers, timeout: number?): Tracker
	local late: { string } = {}
	local history: { string } = {}
	local connections: { any } = {}
	local destroyed = false
	local flushing = false
	local again = false

	local function remember(entry: string)
		table.insert(history, entry)
		if #history > LateScreens.HistoryLimit then
			table.remove(history, 1)
		end
	end

	local function find(name: string): ScreenGui?
		local ok, gui = pcall(function(): any
			return ui:Get(name)
		end)
		return if ok then asScreen(gui) else nil
	end

	local function isReady(): boolean
		local ok, ready = pcall(function(): any
			return ui:IsReady()
		end)
		return ok and ready == true
	end

	local function disconnect()
		for _, connection in connections do
			pcall(function()
				connection:Disconnect()
			end)
		end
		table.clear(connections)
	end

	local self = {} :: Tracker

	function self.Wait(_self: Tracker, name: string): ScreenGui?
		local ok, result = pcall(function(): any
			return ui:WaitFor(name, timeout)
		end)
		local gui = if ok then asScreen(result) else nil
		if gui ~= nil then
			remember("wait:" .. name)
			return gui
		end
		if not ok then
			log:Warn("waiting for %s failed: %s", name, tostring(result))
		end
		if not destroyed and table.find(late, name) == nil then
			table.insert(late, name)
			remember("late:" .. name)
		end
		return nil
	end

	function self.Flush(_self: Tracker)
		if destroyed then
			return
		end
		if flushing then
			again = true -- a Bind that yielded or fired the signals again: one more pass once this one ends
			return
		end
		flushing = true
		repeat
			again = false
			local ready = isReady()
			local index = 1
			while index <= #late and not destroyed do
				local name = late[index]
				local gui = find(name)
				if gui ~= nil then
					table.remove(late, index)
					remember("bind:" .. name)
					local ok, problem = pcall(handlers.Bind, name, gui)
					if not ok then
						remember("error:" .. name)
						log:Warn("binding the late %s failed: %s", name, tostring(problem))
					end
				elseif ready then
					table.remove(late, index)
					remember("missing:" .. name)
					pcall(handlers.Missing, name)
				else
					index += 1
				end
			end
		until not again or destroyed
		flushing = false
		if #late == 0 or destroyed then
			disconnect()
		end
	end

	function self.Watch(_self: Tracker)
		if destroyed or #late == 0 then
			return
		end
		if #connections == 0 then
			for _, key in LateScreens.Signals do
				local signal = (ui :: any)[key]
				if type(signal) == "table" and type(signal.Connect) == "function" then
					local ok, connection = pcall(function(): any
						return signal:Connect(function()
							self:Flush()
						end)
					end)
					if ok and connection ~= nil then
						table.insert(connections, connection)
					end
				end
			end
		end
		self:Flush()
	end

	function self.GetLate(_self: Tracker): { string }
		return table.clone(late)
	end

	function self.IsLate(_self: Tracker, name: string): boolean
		return table.find(late, name) ~= nil
	end

	function self.GetHistory(_self: Tracker): { string }
		return table.clone(history)
	end

	function self.Destroy(_self: Tracker)
		destroyed = true
		table.clear(late)
		disconnect()
	end

	return self
end

return LateScreens
