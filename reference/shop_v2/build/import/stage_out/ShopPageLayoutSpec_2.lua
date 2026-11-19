local f = game.ServerStorage:FindFirstChild("ShopV2ImportStage")
if not f then f = Instance.new("Folder"); f.Name = "ShopV2ImportStage"; f.Archivable = false; f.Parent = game.ServerStorage end
local v = f:FindFirstChild("ShopPageLayoutSpec")
if not v then v = Instance.new("StringValue"); v.Name = "ShopPageLayoutSpec"; v.Archivable = false; v.Parent = f end
v.Value = v.Value .. [====[				t.expect(L:ScrollTo("Start")).toBe(0)
				settle(L)
				t.expect(L:InView(find(r.Board, "Row.GemPacks.Cards.Slot5"))).toBe(false)
				L:Follow(find(r.Board, "Row.GemPacks.Cards.Slot5"))
				settle(L)
				t.expect(L:InView(find(r.Board, "Row.GemPacks.Cards.Slot5"))).toBe(true)
			end)
			done(r)
			assert(ok, err)
		end)
	end)

	t.describe("every size (the importer's 11)", function()
		t.it("no part missing, the window / canvas on the screen, BACK / counters on the screen, touch >= 44 pt / 14 pt", function()
			local errs = {}
			for _, s in SIZES do
				local view = Vector2.new(s[2], s[3])
				local r = rig(view, s[4], s[4] == "Console")
				local L = r.Layout
				local ok, err = pcall(function()
					local info = L:Inspect()
					if info.Mode ~= s[5] then
						table.insert(errs, string.format("%s: %s, want %s", s[1], info.Mode, s[5]))
					end
					if #info.Missing > 0 then
						table.insert(errs, s[1] .. " missing " .. table.concat(info.Missing, ","))
					end
					local bb = info.BoardBox
					if bb.x < -0.5 or bb.y < -0.5 or bb.x + bb.w > view.X + 0.5 or bb.y + bb.h > view.Y + 0.5 then
						table.insert(errs, s[1] .. ": the window / canvas off the screen")
					end
					local W, H = info.Canvas.W, info.Canvas.H
					for _, name in { "Left.BackBtn", "Right.Coins.Holder", "Right.Gems.Holder" } do
						local b = L:Box(find(r.Board, name))
						if b == nil then
							table.insert(errs, s[1] .. " " .. name .. ": no box")
						elseif info.Mode == "Wide" then
							-- pinned to the screen's edges: measured in window px, the side margin added
							local margin = (view.X / L:Px() - 1920) / 2
							if b.x < -margin - 0.5 or b.x + b.w > 1920 + margin + 0.5 then
								table.insert(errs, s[1] .. " " .. name .. " off the screen")
							end
						elseif b.x < -0.5 or b.y < -2.5 or b.x + b.w > W + 0.5 or b.y + b.h > H + 0.5 then
							table.insert(errs, string.format("%s %s off {%.1f,%.1f,%.1f,%.1f} in %.0fx%.0f", s[1], name, b.x, b.y, b.w, b.h, W, H))
						end
					end
					if info.Mode == "Phone" or info.Mode == "Tablet" then
						for _, b in info.Buttons do
							if math.min(b.W, b.H) < 44 - 1e-6 then
								table.insert(errs, string.format("%s %s %.1f x %.1f pt", s[1], b.Path, b.W, b.H))
							end
						end
						for _, tx in info.Texts do
							if tx.Pt < 14 - 1e-6 then
								table.insert(errs, string.format("%s %s %.2f pt", s[1], tx.Path, tx.Pt))
							end
						end
					else
						near(errs, s[1] .. " canvas", r.Page.CanvasSize.Y.Offset, 2160 * L:Px(), 1e-3)
					end
				end)
				done(r)
				if not ok then
					table.insert(errs, s[1] .. ": " .. tostring(err))
				end
			end
			report(t, errs)
		end)
	end)

	t.describe("the round trip", function()
		t.it("phone -> PC -> 21:9 -> tablet -> PC: every authored part back; Destroy restores the template", function()
			local r = rig(Vector2.new(844, 390), "Touch")
			local L = r.Layout
			local ok, err = pcall(function()
				L:SetViewport(Vector2.new(2560, 1080))
				L:SetDevice("MouseKeyboard")
				L:SetViewport(Vector2.new(1024, 768))
				L:SetDevice("Touch")
				L:SetViewport(Vector2.new(1920, 1080))
				L:SetDevice("MouseKeyboard")
				t.expect(L:Mode()).toBe("Board")
				local errs = {}
				for d, was in r.Before do
					if d.Parent ~= nil and d:GetAttribute("ShopLayoutPart") ~= true and d.Name ~= "Thumb" then
						if d.Parent ~= was.Parent or d.Position ~= was.Position or d.Size ~= was.Size or d.Visible ~= was.Visible then
							table.insert(errs, (d:GetFullName():gsub("^.-Screen%.", "")))
						end
					end
				end
				report(t, errs)
			end)
			L:Destroy()
			local ok2, err2 = pcall(function()
				t.expect(r.Board:FindFirstChild("Row")).toBeNil()
				t.expect(r.Board:FindFirstChild("RowBar")).toBeNil()
				t.expect(r.Page.ScrollingEnabled).toBe(true)
				local errs = {}
				for d, was in r.Before do
					if d.Parent ~= nil and d.Name ~= "Thumb" and (d.Parent ~= was.Parent or d.Position ~= was.Position or d.Size ~= was.Size or d.Visible ~= was.Visible) then
						table.insert(errs, (d:GetFullName():gsub("^.-Screen%.", "")))
					end
				end
				report(t, errs)
			end)
			r.Folder:Destroy()
			assert(ok, err)
			assert(ok2, err2)
		end)
	end)
end
]====]
return "ShopPageLayoutSpec part 2/2: " .. #v.Value
