EDITS = [
    (
        "\t\t\tt.expect(table.find(FIRST.ThirdPersonBoomKeys, \"Inspect\")).toBeNil()\n\t\tend)\n\tend)\n",
        """\t\t\tt.expect(table.find(FIRST.ThirdPersonBoomKeys, "Inspect")).toBeNil()
		end)

		-- (2026-10-11, user request: "The setting 1st Person or 3rd Person should only be visible while in Studio but Not
		-- inside the game") outside Studio the camera stays third person; the saved value is not touched
		t.it("is Studio-only: allowedView keeps live games in the third person whatever the saved view", function()
			t.expect(FIRST.StudioOnly).toBe(true)
			t.expect(FirstPerson.allowedView("First", true)).toBe("First")
			t.expect(FirstPerson.allowedView("Third", true)).toBe("Third")
			t.expect(FirstPerson.allowedView("First", false)).toBe("Third")
			t.expect(FirstPerson.allowedView("Third", false)).toBe("Third")
			t.expect(FirstPerson.wanted(FirstPerson.allowedView("First", false), "Kid", false, {})).toBe(false)
			t.expect(FirstPerson.wanted(FirstPerson.allowedView("First", true), "Kid", false, {})).toBe(true)
		end)

		t.it("CameraController reads CameraView only through allowedView (no other path to first person)", function()
			local readable, source = pcall(function(): any
				return (CameraFolder :: any).Source
			end)
			if not readable or type(source) ~= "string" then
				return -- Source is readable in Edit-mode runs only
			end
			local reads = 0
			for _ in string.gmatch(source, 'GetValue%("CameraView"%)') do
				reads += 1
			end
			t.expect(reads).toBe(1)
			t.expect(string.find(source, 'FirstPerson.allowedView(SettingsController:GetValue("CameraView"), IS_STUDIO)', 1, true)).never.toBeNil()
		end)
	end)
""",
    ),
]
