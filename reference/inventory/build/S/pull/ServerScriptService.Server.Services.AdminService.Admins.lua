--!strict
--[[
	Admins — the pure "is this UserId an admin?" check (CONTRACT §4.1, PLAN §5.5).

	Admins.new(userIds) -> AdminList
		:Is(userId) -> boolean        a synchronous table lookup; anything but a listed UserId is false
		:IsPlayer(player) -> boolean  :Is(player.UserId); works with plain-table fake players
		:List() -> { number }         a copy, in list order

	Nothing else makes an admin: no group role, no Studio rule. An empty list means nobody. Entries
	that are not positive integers are ignored.
	Owner: server helper, admin panel 2026-10-08.
]]

export type AdminList = {
	Is: (self: AdminList, userId: any) -> boolean,
	IsPlayer: (self: AdminList, player: any) -> boolean,
	List: (self: AdminList) -> { number },
}

local Admins = {}

local function isUserId(value: any): boolean
	return type(value) == "number" and value == value and value > 0 and value < math.huge and value == math.floor(value)
end

-- The UserId of a Player or a plain-table fake; nil when there is none.
function Admins.userIdOf(player: any): number?
	if player == nil then
		return nil
	end
	local ok, userId = pcall(function(): any
		return player.UserId
	end)
	if ok and isUserId(userId) then
		return userId
	end
	return nil
end

function Admins.new(userIds: { number }?): AdminList
	local set: { [number]: boolean } = {}
	local ordered: { number } = {}
	if type(userIds) == "table" then
		for _, userId in userIds :: { any } do
			if isUserId(userId) and not set[userId] then
				set[userId] = true
				table.insert(ordered, userId)
			end
		end
	end

	local list = {} :: AdminList

	function list.Is(_self: AdminList, userId: any): boolean
		return type(userId) == "number" and set[userId] == true
	end

	function list.IsPlayer(self: AdminList, player: any): boolean
		local userId = Admins.userIdOf(player)
		return userId ~= nil and self:Is(userId)
	end

	function list.List(_self: AdminList): { number }
		return table.clone(ordered)
	end

	return table.freeze(list)
end

return Admins
