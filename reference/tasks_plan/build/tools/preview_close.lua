-- preview_close.lua — removes the TASKS Edit-mode preview made by preview_tasks.lua (binder + StarterGui clone).
if _G.TasksPreview ~= nil then
	pcall(function()
		_G.TasksPreview.B:Destroy()
	end)
	_G.TasksPreview = nil
end
local gui = game:GetService("StarterGui"):FindFirstChild("TasksPreview")
if gui ~= nil then
	gui:Destroy()
end
return "preview removed: " .. tostring(game:GetService("StarterGui"):FindFirstChild("TasksPreview") == nil)
