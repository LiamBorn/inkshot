--!strict
--[[
	QA-03 probe (Chat 26), Edit mode, opt-in: does a rotation difference far below float32 display
	precision (what CFrame replication may introduce on off-axis parts) change which cells a splat
	claims? It builds two TurfGrids from TidewaterPlaza's template — the original parts and a copy
	whose off-axis parts went through a float32 quaternion round trip — applies the same quantised
	seeded splats to both and reports the first record after which the grid hashes differ, plus
	whether the layout and geometry hashes of the two grids agree.
	Does nothing unless its ModuleScript carries the attribute `Run` = true (it is a diagnostic, not a
	gate; the result is printed as "[QA-03 probe]" and stored in the `Result` attribute):
		local spec = game.ServerStorage.Tests.QA.Probe["PaintFrameSensitivity.spec"]
		spec:SetAttribute("Run", true)
		-- then the Edit-mode runner with Filter = "QA/Probe"
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local PaintCodec = require(ReplicatedStorage.Shared.Paint.PaintCodec)
local TurfGrid = require(ReplicatedStorage.Shared.Paint.TurfGrid)
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)

local RECORDS = 3000

local function offAxis(cframe: CFrame): boolean
	local function near(x: number): boolean
		return math.abs(x) < 1e-4 or math.abs(math.abs(x) - 1) < 1e-4
	end
	for _, v in { cframe.XVector, cframe.YVector, cframe.ZVector } do
		if not (near(v.X) and near(v.Y) and near(v.Z)) then
			return true
		end
	end
	return false
end

-- A float32 quaternion round trip of the rotation (position untouched).
local function roundTrip(cframe: CFrame): CFrame
	local axis, angle = cframe:ToAxisAngle()
	local half = angle / 2
	local s = math.sin(half)
	local function f32(x: number): number
		return string.unpack("<f", string.pack("<f", x))
	end
	local qx, qy, qz, qw = f32(axis.X * s), f32(axis.Y * s), f32(axis.Z * s), f32(math.cos(half))
	return CFrame.new(cframe.Position.X, cframe.Position.Y, cframe.Position.Z, qx, qy, qz, qw)
end

return function(t: TestKit.Context)
	if script:GetAttribute("Run") ~= true then
		return
	end
	t.it("measures grid divergence from sub-precision rotation differences on TidewaterPlaza", function()
		local template = ServerStorage:WaitForChild("Maps"):WaitForChild("TidewaterPlaza")
		local original = template:Clone()
		local perturbed = template:Clone()
		local changed = 0
		for _, part in perturbed:GetDescendants() do
			if part:IsA("BasePart") and offAxis(part.CFrame) then
				local moved = roundTrip(part.CFrame)
				if moved ~= part.CFrame then
					changed += 1
				end
				part.CFrame = moved
			end
		end
		local a, b = TurfGrid.new(), TurfGrid.new()
		a:RegisterMap(original)
		b:RegisterMap(perturbed)
		local rng = Random.new(3)
		local floors = {}
		for _, surface: any in a:GetSurfaces() do
			if surface.Scoreable then
				table.insert(floors, surface)
			end
		end
		local diverged = 0
		local firstAt: number? = nil
		for sequence = 1, RECORDS do
			local surface = floors[rng:NextInteger(1, #floors)]
			local point = surface.Frame:PointToWorldSpace(
				Vector3.new(rng:NextNumber(0, surface.SizeU), rng:NextNumber(0, surface.SizeV), 0)
			)
			local record = PaintCodec.QuantizeSpec({
				Position = point,
				Radius = rng:NextNumber(1, 9),
				Normal = surface.Normal,
				Shape = if rng:NextNumber() < 0.3 then "Stripe" else "Round",
				Direction = Vector3.new(rng:NextNumber(-1, 1), 0, rng:NextNumber(-1, 1)).Unit,
				Length = rng:NextNumber(0, 6),
				Stretch = rng:NextNumber(0, 1),
			} :: any, rng:NextInteger(1, 2), rng:NextInteger(0, 65535), sequence, 0)
			a:ApplyRecord(record)
			b:ApplyRecord(record)
			if a:GetHash() ~= b:GetHash() then
				-- Count the first divergence only: once the grids differ, later hashes differ too.
				diverged += 1
				firstAt = sequence
				break
			end
		end
		original:Destroy()
		perturbed:Destroy()
		local line = string.format(
			"[QA-03 probe] off-axis parts changed by the round trip: %d; records %d; diverged %d (first at %s); layout %08x vs %08x; geometry %08x vs %08x",
			changed,
			RECORDS,
			diverged,
			tostring(firstAt),
			a:GetLayoutHash(),
			b:GetLayoutHash(),
			a:GetGeometryHash(),
			b:GetGeometryHash()
		)
		print(line)
		script:SetAttribute("Result", line)
		script:SetAttribute("Run", nil)
	end)
end
