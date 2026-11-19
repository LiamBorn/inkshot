--!strict
-- Silent loudness measurement of candidate samples (Edit mode): AudioPlayer -> AudioAnalyzer (no output device),
-- RMS / peak sampled every frame while it plays. AudioConfig normalises one-shots to a 0.25 RMS peak.
local RunService = game:GetService("RunService")
local CANDIDATES = {
	{ Id = "rbxassetid://127645268874265", Name = "CoinTransfer_01 (Roblox)" },
	{ Id = "rbxassetid://130378474223829", Name = "Coin Pickup - Daily Sounds" },
	{ Id = "rbxassetid://9117374232", Name = "current: Coin (PSE ping pong ball)" },
}
local folder = Instance.new("Folder")
folder.Name = "CoinSoundProbe"
folder.Archivable = false
folder.Parent = workspace
local out = {}
for _, c in CANDIDATES do
	local player = Instance.new("AudioPlayer")
	player.Asset = c.Id
	player.Parent = folder
	local analyzer = Instance.new("AudioAnalyzer")
	analyzer.Parent = folder
	local wire = Instance.new("Wire")
	wire.SourceInstance = player
	wire.TargetInstance = analyzer
	wire.Parent = folder
	local t0 = os.clock()
	while not player.IsReady and os.clock() - t0 < 8 do
		task.wait()
	end
	local length = player.TimeLength
	local maxRms, maxPeak, frames = 0, 0, 0
	local onsetAt: number? = nil
	if player.IsReady then
		player:Play()
		local start = os.clock()
		while os.clock() - start < math.min(length + 0.3, 4) do
			RunService.Heartbeat:Wait()
			frames += 1
			maxRms = math.max(maxRms, analyzer.RmsLevel)
			maxPeak = math.max(maxPeak, analyzer.PeakLevel)
			if onsetAt == nil and analyzer.PeakLevel > 0.05 then
				onsetAt = os.clock() - start
			end
		end
		player:Stop()
	end
	table.insert(out, string.format("%s: ready=%s length=%.2fs maxRms=%.3f maxPeak=%.3f onset=%s frames=%d volumeFor0.25=%.2f",
		c.Name, tostring(player.IsReady), length, maxRms, maxPeak, onsetAt and string.format("%.3f", onsetAt) or "-", frames,
		if maxRms > 0 then 0.25 / maxRms else 0))
end
folder:Destroy()
return table.concat(out, "\n")
