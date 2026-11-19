--!strict
--[[
	KeepStreamed — (2026-10-12, live fix "streaming pop"; reference/live_fix_streaming/CHANGES.md) combatant character
	models never stream out.

	The place runs with Workspace.StreamingEnabled. Bot rigs (Workspace.BotCharacters.Bot<id>) and players' characters
	kept the default ModelStreamingMode, so past a client's streaming radius (or on a phone under memory pressure) an
	enemy's root streamed out there: its puppet, aim targets, enemy bars, the death cam and map pins lost it, and it
	"spawned" again with a pop when it streamed back in. Character models are now Persistent: never streamed out, sent
	whole (at most ~20 small models per round).
	  * Bots: `apply` on the fully built rig BEFORE it is parented (CharacterService:SpawnCharacter).
	  * Players: `applyInWorld`, one deferred step after the character is in the Workspace, and only while it is still
	    the player's character. A player's character is a direct child of the Workspace, and RespawnService.ClientArea's
	    Workspace.ChildAdded listener takes a Persistent model added there for a new round's map (it would hold every
	    spawn for Respawn.ClientArea.MapSettle): one deferred step later that listener has run and saw the default mode.
	Owner: Chat 03 (CharacterService).
]]

local KeepStreamed = {}

KeepStreamed.Mode = Enum.ModelStreamingMode.Persistent

-- Makes `model` Persistent now (idempotent).
function KeepStreamed.apply(model: Model)
	if model.ModelStreamingMode ~= KeepStreamed.Mode then
		model.ModelStreamingMode = KeepStreamed.Mode
	end
end

--[[
	(defers) Makes `model` Persistent one deferred step after it is a descendant of `world` (default the Workspace),
	while isCurrent() holds (a player's character: player.Character == model). Returns a function that cancels it.
]]
function KeepStreamed.applyInWorld(model: Model, isCurrent: () -> boolean, world: Instance?): () -> ()
	local container: Instance = world or game:GetService("Workspace")
	local done = false
	local connection: RBXScriptConnection? = nil
	local function stop()
		done = true
		local current = connection
		connection = nil
		if current ~= nil then
			current:Disconnect()
		end
	end
	local function settle()
		if done then
			return
		end
		if not isCurrent() then
			stop()
		elseif model:IsDescendantOf(container) then
			stop()
			KeepStreamed.apply(model)
		elseif connection == nil then
			-- not in the world yet: once it is, again one deferred step later (after the ChildAdded listeners)
			connection = model.AncestryChanged:Connect(function()
				if model:IsDescendantOf(container) or not isCurrent() then
					task.defer(settle)
				end
			end)
		end
	end
	task.defer(settle)
	return stop
end

return KeepStreamed
