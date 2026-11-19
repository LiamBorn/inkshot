--!strict
--[[
	DisplaySettingsController/Shadows — the SHADOWS setting on this client (2026-11-02, FinalSettings;
	reference/final_settings/build/systems/CHANGES.md). Off forces Lighting.GlobalShadows false; on gives back the value
	the place wants (the "authored" value: the map's lighting, or what another system such as the weapon showroom put
	there). While shadows are forced off, a change made by someone else becomes the authored value and is forced off
	again; while they are on, nothing is written (today's lighting).
	A setting that turns on while the weapon showroom is open gives back the lobby's value it saw last, not the
	showroom's (the showroom puts its own lighting back when it closes).
	  Shadows.new(lighting?) -> Keeper    (default: the Lighting service; specs pass a fake { GlobalShadows,
	                                       GetPropertyChangedSignal })
	  keeper:Set(enabled)   keeper:IsForced() -> boolean   keeper:GetAuthored() -> boolean   keeper:Destroy()
	Owner: FinalSettings systems session (2026-11-02).
]]

local Lighting = game:GetService("Lighting")

export type Keeper = {
	Set: (self: Keeper, enabled: boolean) -> (),
	IsForced: (self: Keeper) -> boolean,
	GetAuthored: (self: Keeper) -> boolean,
	Destroy: (self: Keeper) -> (),
}

local Shadows = {}

function Shadows.new(target: any?): Keeper
	local lighting: any = target or Lighting
	local authored: boolean = lighting.GlobalShadows == true
	local forced = false
	local destroyed = false

	local function write(value: boolean)
		if lighting.GlobalShadows ~= value then
			lighting.GlobalShadows = value
		end
	end

	-- Someone else's change (signals may arrive deferred, so the value is read when the handler runs)
	local connection = lighting:GetPropertyChangedSignal("GlobalShadows"):Connect(function()
		if destroyed then
			return
		end
		local value = lighting.GlobalShadows == true
		if not forced then
			authored = value
		elseif value then
			authored = true
			write(false)
		end
	end)

	local keeper = {} :: Keeper

	function keeper.Set(_self: Keeper, enabled: boolean)
		if destroyed then
			return
		end
		if enabled then
			if forced then
				forced = false
				write(authored)
			end
		elseif not forced then
			authored = lighting.GlobalShadows == true
			forced = true
			write(false)
		end
	end

	function keeper.IsForced(_self: Keeper): boolean
		return forced
	end

	function keeper.GetAuthored(_self: Keeper): boolean
		return authored
	end

	-- Gives the authored value back (a forced-off client turns its shadows on again) and stops following.
	function keeper.Destroy(_self: Keeper)
		if destroyed then
			return
		end
		if forced then
			forced = false
			write(authored)
		end
		destroyed = true
		connection:Disconnect()
	end

	return keeper
end

return table.freeze(Shadows)
