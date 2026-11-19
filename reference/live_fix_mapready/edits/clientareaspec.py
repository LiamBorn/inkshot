FILE = "ClientArea.spec.lua"
EDITS = [
(
"""	local function persistentModel(): Model
		local model = Instance.new("Model")
		model.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
		return model
	end
""",
"""	local function persistentModel(): Model
		local model = Instance.new("Model")
		model.Name = "ActiveMap" -- (2026-10-12) only a persistent Workspace.ActiveMap counts as a map (Damage/MapReady)
		model.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
		return model
	end
""",
),
]
