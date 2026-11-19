-- Slide rollback (Edit mode or a live server, execute_luau): no slide starts on any client (TrySlide returns false,
-- refusal "Disabled") and the server grants none. The code stays in place; set it back to true to re-enable.
game.ReplicatedStorage.Shared.Config.SlideConfig:SetAttribute("Enabled", false)
return "SlideConfig.Enabled = false"
