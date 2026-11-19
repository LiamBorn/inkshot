FILE = "PaintController.lua"
EDITS = [
(
"""	SnapshotApplied(). PaintRenderer (Chat 05) draws the records it receives from RecordApplied and
	redraws everything on PaintReset / SnapshotApplied.
	Owner: Chat 04.
""",
"""	SnapshotApplied(). PaintRenderer (Chat 05) draws the records it receives from RecordApplied and
	redraws everything on PaintReset / SnapshotApplied.
	(2026-10-12, live fix: slow devices; reference/live_fix_mapready) Every ActiveMap it binds also goes to ./MapAck,
	which sends MapReady { MapId } once the map settled: the server's spawn hold and Loading wait for it (capped).
	Owner: Chat 04.
""",
),
(
"""local Replica = require(script.Replica)
""",
"""local Replica = require(script.Replica)
local MapAck = require(script.MapAck) -- (2026-10-12) MapReady per new ActiveMap
""",
),
(
"""local lastMismatchWarning = -math.huge
local started = false
""",
"""local lastMismatchWarning = -math.huge
local started = false
local mapAck = MapAck.new() -- (2026-10-12, live fix: slow devices) confirms each bound ActiveMap to the server
""",
),
(
"""		if command == "Resync" then
			replica:Resync() -- behave like a late joiner: drop everything, request a snapshot
			return true
		end
""",
"""		if command == "Resync" then
			replica:Resync() -- behave like a late joiner: drop everything, request a snapshot
			return true
		end
		if command == "MapAck" then
			return mapAck:Inspect() -- (2026-10-12) the MapReady messages this client sent
		end
""",
),
(
"""	Workspace.ChildAdded:Connect(function(child)
		if child.Name == Keys.Instances.ActiveMap then
			bindMap(child, true)
		end
	end)
""",
"""	Workspace.ChildAdded:Connect(function(child)
		if child.Name == Keys.Instances.ActiveMap then
			bindMap(child, true)
			mapAck:Track(child) -- (2026-10-12) MapReady once it settled
		end
	end)
""",
),
(
"""	-- replica:Start() registers the current map itself; only listen for later changes here
	bindMap(Workspace:FindFirstChild(Keys.Instances.ActiveMap), false)
""",
"""	-- replica:Start() registers the current map itself; only listen for later changes here
	bindMap(Workspace:FindFirstChild(Keys.Instances.ActiveMap), false)
	mapAck:Track(boundMap) -- (2026-10-12) the map already here (a join) is confirmed too
	mapAck:Start()
""",
),
]
