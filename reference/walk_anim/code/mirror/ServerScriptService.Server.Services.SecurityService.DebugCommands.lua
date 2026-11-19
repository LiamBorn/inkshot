--!strict
--[[
	DebugCommands — the DebugCommand remote (Remotes: owner SecurityService): schema, authorisation
	and a registry that other server code fills. Nothing is registered by default, so on a live server
	the remote does nothing for anyone; a request from a player who is not authorised is rejected and
	reported as "Security.DebugCommand" (High, Integrity: the shipped client never sends it).

	Authorised: in Studio (SecurityConfig.DebugCommands.AllowInStudio), a UserId listed in
	SecurityConfig.DebugCommands.AdminUserIds, or a player the optional IsAdmin option accepts.
	Registered handlers run protected and never yield the Net dispatch (they are spawned).
	Owner: Chat 24. The optional IsAdmin option: server helper, admin panel 2026-10-08
	(reference/admin_panel/CONTRACT.md §3). It must be synchronous; an error or a non-true answer
	denies.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Schema = require(ReplicatedStorage.Shared.Networking.Schema)

export type Handler = (player: Player, args: { any }) -> ()

export type Options = {
	IsStudio: () -> boolean,
	AllowInStudio: boolean,
	AdminUserIds: { number },
	-- (admin panel 2026-10-08) optional authoriser asked after the Studio rule and the list.
	IsAdmin: ((player: Player) -> boolean)?,
}

export type Registry = {
	Register: (self: Registry, name: string, handler: Handler) -> () -> (),
	IsAuthorized: (self: Registry, player: Player) -> boolean,
	-- Returns (accepted, reason). Reasons: "NotAuthorized", "UnknownCommand".
	Handle: (self: Registry, player: Player, payload: any) -> (boolean, string?),
	Has: (self: Registry, name: string) -> boolean,
}

local MAX_ARGS = 8
local MAX_STRING = 64

local DebugCommands = {}

local validateArgString = Schema.string({ maxLength = MAX_STRING })

-- One argument: a short string, a finite number or a boolean.
local function validateArg(value: any): (boolean, string?)
	local kind = type(value)
	if kind == "string" then
		return validateArgString(value)
	elseif kind == "number" then
		if value ~= value or value == math.huge or value == -math.huge then
			return false, "expected a finite number"
		end
		return true
	elseif kind == "boolean" then
		return true
	end
	return false, "expected a string, number or boolean, got " .. typeof(value)
end

DebugCommands.validateRequest = Schema.table({
	Command = Schema.string({ minLength = 1, maxLength = MAX_STRING }),
	Args = Schema.optional(Schema.array(validateArg, { maxLength = MAX_ARGS })),
})

function DebugCommands.new(options: Options): Registry
	local handlers: { [string]: Handler } = {}
	local admins: { [number]: boolean } = {}
	for _, userId in options.AdminUserIds do
		admins[userId] = true
	end

	local registry = {} :: Registry

	function registry.Register(_self: Registry, name: string, handler: Handler): () -> ()
		if type(name) ~= "string" or name == "" or #name > MAX_STRING then
			error("SecurityService:RegisterDebugCommand: name must be a non-empty string of at most 64 bytes", 3)
		end
		if type(handler) ~= "function" then
			error("SecurityService:RegisterDebugCommand: handler must be a function", 3)
		end
		if handlers[name] ~= nil then
			error(string.format("SecurityService:RegisterDebugCommand: %q is already registered", name), 3)
		end
		handlers[name] = handler
		return function()
			if handlers[name] == handler then
				handlers[name] = nil
			end
		end
	end

	function registry.IsAuthorized(_self: Registry, player: Player): boolean
		if options.AllowInStudio and options.IsStudio() then
			return true
		end
		local userId = (player :: any).UserId
		if type(userId) == "number" and admins[userId] == true then
			return true
		end
		local isAdmin = options.IsAdmin
		if isAdmin == nil then
			return false
		end
		local ok, answer = pcall(isAdmin, player)
		return ok and answer == true
	end

	function registry.Handle(self: Registry, player: Player, payload: any): (boolean, string?)
		if not self:IsAuthorized(player) then
			return false, "NotAuthorized"
		end
		local handler = handlers[payload.Command]
		if handler == nil then
			return false, "UnknownCommand"
		end
		local args: { any } = if type(payload.Args) == "table" then table.clone(payload.Args) else {}
		task.spawn(function()
			local ok, problem = pcall(function(): any
				handler(player, args)
				return nil
			end)
			if not ok then
				warn(string.format("[Security] debug command %s failed: %s", tostring(payload.Command), tostring(problem)))
			end
		end)
		return true
	end

	function registry.Has(_self: Registry, name: string): boolean
		return handlers[name] ~= nil
	end

	return registry
end

return DebugCommands
