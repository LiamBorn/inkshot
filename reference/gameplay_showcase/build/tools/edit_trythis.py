"""2026-11-09 GameplayShowcase: the key-hint pills' hover and press effects. pull/Trythis.lua -> code/Trythis.lua"""
import sys; sys.path.insert(0, __file__.rsplit("/", 1)[0])
from hunks_lib import apply
HUNKS = [
("""	each pill's width following the device flip. Every motion above (H1-H6) is unchanged; G's light (H4) is a white copy
	of the letter rising over a grey one. No HintLook: the 2026-10-19 caps, as before (the rollback template).
""", """	each pill's width following the device flip. Every motion above (H1-H6) is unchanged; G's light (H4) is a white copy
	of the letter rising over a grey one. No HintLook: the 2026-10-19 caps, as before (the rollback template).
	(2026-11-09, user: "Look "GameplayShowcase" and reimport & implement ... 2. Key Hints", "Tween, Animate, and add effects"; record
	reference/gameplay_showcase/build/CHANGES.md) On a pill row: H7 hover (mouse): its rim lights up, on top of UiFx's own x1.04;
	H8 a press (click, tap, or the key itself): the pill dips and springs (x1.08 at its peak) and an ink splat lands behind its
	left end in the pill's own colour (land 0.16 s, hold 0.35 s, dry 0.25 s; Btn.Splat, the template's; the user's
	"left end, on click, the button's colour" rule).
"""),
("""	PadBox: PillBox?,
	Shown: PillBox?,
}
""", """	PadBox: PillBox?,
	Shown: PillBox?,
	-- (2026-11-09, H7 / H8) hover and press
	Hover: boolean,
	HoverK: number,
	PressAt: number,
	Splat: ImageLabel?,
	SplatPose: UIScale?,
	SplatRest: UDim2?,
	Rim: UIStroke?,
	RimRest: Color3?,
}
"""),
("""			Pill = gui(button, "Pill"),
			LayKb = nil,
			LayPad = nil,
			KbBox = nil,
			PadBox = nil,
			Shown = nil,
		}
""", """			Pill = gui(button, "Pill"),
			LayKb = nil,
			LayPad = nil,
			KbBox = nil,
			PadBox = nil,
			Shown = nil,
			Hover = false,
			HoverK = 0,
			PressAt = -math.huge,
			Splat = nil,
			SplatPose = nil,
			SplatRest = nil,
			Rim = nil,
			RimRest = nil,
		}
		-- (2026-11-09, H7 / H8) the pill's rim, its press splat and the mouse over it (the connections die with the button)
		if self._pills then
			local rim = if hint.Pill ~= nil then (hint.Pill :: GuiObject):FindFirstChildOfClass("UIStroke") else nil
			hint.Rim = rim
			hint.RimRest = if rim ~= nil then rim.Color else nil
			local splat = button:FindFirstChild("Splat")
			if splat ~= nil and splat:IsA("ImageLabel") then
				hint.Splat = splat
				hint.SplatPose = scaleOf(splat, "TrythisPop")
				hint.SplatRest = splat.Size
				splat.Visible = false
			end
			button.MouseEnter:Connect(function()
				hint.Hover = true
			end)
			button.MouseLeave:Connect(function()
				hint.Hover = false
			end)
		end
"""),
("""		if down and hint.DownAt == -math.huge then
			hint.DownAt = now
""", """		if down and hint.DownAt == -math.huge then
			hint.DownAt = now
			hint.PressAt = now -- (2026-11-09, H8) the key itself counts as a press
"""),
("""		setScale(hint.Pose, lerp(1, 0.6, folded))
""", """		local poseScale = lerp(1, 0.6, folded)
		if self._pills then
			-- (2026-11-09, H7) hover: a lit rim; (H8) a press: a quick dip, then a spring to x1.08
			local dt = math.clamp(frame.Dt, 0, 0.1)
			hint.HoverK += ((if hint.Hover and device ~= "Touch" then 1 else 0) - hint.HoverK) * (1 - math.exp(-dt * 18))
			local pressAge = now - hint.PressAt
			local press = if pressAge >= 0 and pressAge < 0.05 then lerp(1, 0.94, pressAge / 0.05) elseif pressAge >= 0.05 then Trythis.bump(pressAge - 0.05, 0.28, 1.08) else 1
			poseScale *= press -- (UiFx already grows a hovered button x1.04)
			if hint.Rim ~= nil and hint.RimRest ~= nil then
				local rim = (hint.RimRest :: Color3):Lerp(WHITE, 0.55 * hint.HoverK)
				if (hint.Rim :: UIStroke).Color ~= rim then
					(hint.Rim :: UIStroke).Color = rim
				end
			end
			local splat = hint.Splat
			if splat ~= nil then
				local on = pressAge >= 0 and pressAge < 0.76
				setVisible(splat, on and alpha * (1 - folded) > 0.5)
				if on then
					local scale = Trythis.pop(pressAge, 0.16, 0.2, 1.15)
					local dry = clamp((pressAge - 0.51) / 0.25, 0, 1)
					setScale(hint.SplatPose, scale * (1 - 0.2 * dry))
					if math.abs(splat.ImageTransparency - dry) > 1e-3 then
						splat.ImageTransparency = dry
					end
				end
			end
		end
		setScale(hint.Pose, poseScale)
"""),
("""local SKIP_FADE = { Flash = true, Hit = true, Shine = true, Reveal = true, Burst = true, Glyph = true, Avatar = true, X = true }
""", """local SKIP_FADE = { Flash = true, Hit = true, Shine = true, Reveal = true, Burst = true, Glyph = true, Avatar = true, X = true, Splat = true }
"""),
("""function Trythis._press(self: Trythis, hint: Hint)
	local now = self._now
""", """function Trythis._press(self: Trythis, hint: Hint)
	local now = self._now
	hint.PressAt = now -- (2026-11-09, H8)
"""),
]
apply("Trythis.lua", HUNKS)
