-- C_prep: deploy() as apply_lobby_hook.lua (FIX_LOADOUT_INDEX = true) writes it into LobbyController 440498839
-- (patched checksum 2702746166). Reference copy only; the patch script is the source of truth.

local function deploy()
	if LobbyController.LoadingUp() then
		return -- (loading screen) no deploying blind under the join's loading screen
	end
	-- (2026-10-13, Equip frame; reference/equip_frame/PLAN.md §3.2) SPAWN / F / gamepad X open the Equip frame first:
	-- its SPAWN (or F again) deploys with its picks. The state is a field (this top level is at Luau's 200-local
	-- limit). Without the frame (EquipController missing, Enabled / Join = false, not bound yet) SPAWN deploys at once.
	local equipLink: any = LobbyController
	if equipLink.EquipPassed ~= true then
		local okHook, handled = pcall(function(): boolean
			if script.Parent:FindFirstChild("EquipController") == nil then
				return false
			end
			local equip: any = require(script.Parent.EquipController) :: any
			if equip:IsOpen() then
				equip:Confirm() -- F / the lobby's SPAWN while the frame is open: deploy with its picks
				return true
			end
			if flow.Deploy ~= "Idle" or not LobbyFlow.canSpawn(flow) then
				return false
			end
			return equip:OpenJoin({
				Spawn = function()
					-- the frame's loadout (a QUICK LOADOUT changes it; data.Selected follows the server a round trip later)
					local okState, state = pcall(function(): any
						return equip:Inspect()
					end)
					local model = if okState and type(state) == "table" then state.Model else nil
					equipLink.EquipIndex = if type(model) == "table" and type(model.Selected) == "number" then model.Selected else nil
					equipLink.EquipPassed = true
					local okDeploy, problem = pcall(deploy)
					equipLink.EquipPassed = false
					equipLink.EquipIndex = nil
					if not okDeploy then
						log:Warn("deploy after the Equip frame failed: %s", tostring(problem))
					end
				end,
			}) == true
		end)
		if not okHook then
			log:Warn("Equip frame hook: %s", tostring(handled))
		elseif handled then
			return
		end
	end
	if not LobbyFlow.handle(flow, { Kind = "DeployPressed" }) then
		return
	end
	local deployIndex = if type(equipLink.EquipIndex) == "number" then equipLink.EquipIndex else data.Selected -- (2026-10-13, Equip frame)
	if not fire("RequestDeploy", { LoadoutIndex = deployIndex }) then
		LobbyFlow.handle(flow, { Kind = "DeployRefused", Reason = "SendFailed" })
	end
	apply(false)
end
