-- Map Voting capture clean-up: removes the non-Archivable Workspace.MVCapture (setup.lua).
local root = workspace:FindFirstChild("MVCapture")
if root then
	root:Destroy()
	return "MVCapture removed"
end
return "MVCapture was not there"
