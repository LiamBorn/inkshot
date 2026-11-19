--!strict
--[[
	PassController.Missions — the Missions screen binder (ms-screen, "Missions build: screen binder + motion";
	reference/missions/build/CONTRACT.md §5). STUB: the real binder replaces this file. PassController does not
	require it yet. Its children: MissionsMotion (pushed), MissionsLayout and MissionsInk (ms-ink) as they land.
]]

local Missions = {}

Missions.Stub = true

function Missions.bind(_gui: ScreenGui, _actions: any): any
	error("PassController.Missions: the binder is not pushed yet (stub)", 0)
end

return Missions
