--!strict
--[[
	Paint/CanonicalFrames (Chat 28, QA-03 regression). Roblox replicates off-axis part rotations
	lossily (TidewaterPlaza's ramps reached clients up to 5.3e-5 off per rotation entry), so the client
	replica's paint grid claimed different cells than the server's near cell edges ("paint hash
	mismatch" + snapshot resync). The server now stamps every map part's exact CFrame as text
	(Keys.PaintAttributes.CanonicalFrame, MapService before the map replicates) and SurfaceMapping
	builds every grid from it. Scratch instances only; nothing is parented into the place.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local SurfaceMapping = require(ReplicatedStorage.Shared.Paint.SurfaceMapping)
local TurfGrid = require(ReplicatedStorage.Shared.Paint.TurfGrid)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)
local PaintFixtures = require(script.Parent.PaintFixtures)

local STAMP = Keys.PaintAttributes.CanonicalFrame

-- A small map with off-axis ramps (like TidewaterPlaza's) next to a flat floor.
local function rampMap(): Model
	local m = Instance.new("Model")
	PaintFixtures.part(m, { Name = "Floor", Size = Vector3.new(40, 2, 40), CFrame = CFrame.new(0, -1, 0), PaintFaces = "Top" })
	PaintFixtures.part(m, {
		Name = "RampA",
		Size = Vector3.new(8, 1, 14),
		CFrame = CFrame.new(6, 2.3, -4) * CFrame.Angles(math.rad(13.3), math.rad(21.7), 0),
		PaintFaces = "Top",
	})
	PaintFixtures.part(m, {
		Name = "RampB",
		Class = "WedgePart",
		Size = Vector3.new(6, 4, 10),
		CFrame = CFrame.new(-9, 2, 7) * CFrame.Angles(0, math.rad(-37.1), 0),
		PaintFaces = "Top",
	})
	PaintFixtures.part(m, {
		Name = "Wall",
		Size = Vector3.new(12, 6, 1),
		CFrame = CFrame.new(-2, 3, -15) * CFrame.Angles(0, math.rad(28.4), 0),
		PaintFaces = "Front",
	})
	return m
end

-- What lossy replication does: every part's rotation nudged by a few 1e-5 rad (QA-03 measured 5.3e-5).
local function replicateLossily(root: Instance, seed: number)
	local rng = Random.new(seed)
	for _, descendant in root:GetDescendants() do
		if descendant:IsA("BasePart") then
			local angle = function(): number
				return rng:NextNumber(-4e-5, 4e-5)
			end
			descendant.CFrame = descendant.CFrame * CFrame.Angles(angle(), angle(), angle())
		end
	end
end

local function clearStamps(root: Instance)
	for _, descendant in root:GetDescendants() do
		if descendant:IsA("BasePart") then
			descendant:SetAttribute(STAMP, nil)
		end
	end
end

return function(t: TestKit.Context)
	t.it("encodes a CFrame so the canonical frame reads back every double exactly", function()
		local m = rampMap()
		local ramp = m:FindFirstChild("RampA") :: BasePart
		SurfaceMapping.StampCanonicalFrames(m)
		local cf = ramp.CFrame
		local frame = SurfaceMapping.PartFrame(ramp)
		t.expect(frame.PX).toBe(cf.Position.X)
		t.expect(frame.PY).toBe(cf.Position.Y)
		t.expect(frame.PZ).toBe(cf.Position.Z)
		t.expect(frame.XX).toBe(cf.XVector.X)
		t.expect(frame.YY).toBe(cf.YVector.Y)
		t.expect(frame.ZX).toBe(cf.ZVector.X)
		t.expect(frame.ZZ).toBe(cf.ZVector.Z)
		t.expect(type(ramp:GetAttribute(STAMP))).toBe("string")
		m:Destroy()
	end)

	t.it("builds the server's grid on a lossily replicated copy that carries the stamps (and not without)", function()
		local server = rampMap()
		SurfaceMapping.StampCanonicalFrames(server)
		local client = server:Clone()
		replicateLossily(client, 7)
		local unstamped = server:Clone()
		clearStamps(unstamped)
		replicateLossily(unstamped, 7)

		local serverGrid = TurfGrid.new()
		serverGrid:RegisterMap(server)
		local clientGrid = TurfGrid.new()
		clientGrid:RegisterMap(client)
		local oldGrid = TurfGrid.new()
		oldGrid:RegisterMap(unstamped)
		t.expect(clientGrid:GetLayoutHash()).toBe(serverGrid:GetLayoutHash())
		t.expect(clientGrid:GetGeometryHash()).toBe(serverGrid:GetGeometryHash())
		-- the perturbation is real: without the stamps the frames differ (the QA-03 divergence)
		t.expect(oldGrid:GetGeometryHash() ~= serverGrid:GetGeometryHash()).toBe(true)

		-- the same quantised splats claim the same cells on both sides
		local rng = Random.new(28)
		for sequence = 1, 3000 do
			local record = PaintFixtures.randomRecord(rng, serverGrid, 3, sequence)
			serverGrid:ApplyRecord(record)
			clientGrid:ApplyRecord(record)
		end
		t.expect(clientGrid:GetHash()).toBe(serverGrid:GetHash())
		server:Destroy()
		client:Destroy()
		unstamped:Destroy()
	end)

	t.it("ignores a stale stamp (the part moved after it was written) and malformed stamps", function()
		local m = rampMap()
		local ramp = m:FindFirstChild("RampA") :: BasePart
		SurfaceMapping.StampCanonicalFrames(m)
		ramp.CFrame = ramp.CFrame + Vector3.new(0, 2, 0)
		t.expect(SurfaceMapping.PartFrame(ramp).PY).toBe(ramp.CFrame.Position.Y)
		ramp:SetAttribute(STAMP, "1,2,3")
		t.expect(SurfaceMapping.PartFrame(ramp).PX).toBe(ramp.CFrame.Position.X)
		ramp:SetAttribute(STAMP, "nan,0,0,1,0,0,0,1,0,0,0,1")
		t.expect(SurfaceMapping.PartFrame(ramp).PX).toBe(ramp.CFrame.Position.X)
		m:Destroy()
	end)
end
