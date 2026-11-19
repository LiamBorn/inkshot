local SPEC = {
{ [==[            mannequin:Destroy()]==],
[==[        end)

        -- (2026-11-12, round 3; the user: "When the player wants to fire make it so that they can see the weapon of the gun")
        t.it("the stance raises the gun in the hand by GunLift, and not while the gun is carried", function()
            if SHOOT == nil or type(SHOOT.GunLift) ~= "number" or SHOOT.GunLift == 0 then
                return
            end
            local template = buildR6()
            local puppet, character = aimingPuppet(template, 1)
            puppet:SetWeaponModel("InkAK", nil)
            local gunPart = puppet._gunParts[1]
            if gunPart ~= nil then
                local ctx = { CameraPosition = Vector3.new(0, 103, 10), QualityScale = 1, Parts = {}, CFrames = {}, Count = 0 }
                -- studs the placed gun sits above its grip on the hand, along the grip's up
                local function lifted(aim: boolean, frames: number): number
                    for frame = 1, frames do
                        if aim then
                            puppet.Animator:PlayAction("AimStart")
                        elseif frame == 1 then
                            puppet.Animator:PlayAction("AimEnd") -- once: every AimEnd restarts the aim's short hold
                        end
                        ctx.Count = 0
                        table.clear(ctx.Parts)
                        table.clear(ctx.CFrames)
                        puppet:Step(DT, ctx)
                    end
                    local placed = CFrame.identity
                    for index, part in ctx.Parts do
                        if part == gunPart then
                            placed = ctx.CFrames[index] * puppet._gunOffsets[1]:Inverse()
                            break
                        end
                    end
                    local avatar = puppet.Avatar
                    local base = avatar.GripOverride or avatar.World[avatar.RightHand] * avatar.GripOffset
                    return base:PointToObjectSpace(placed.Position).Y
                end
                t.expect(lifted(true, 150)).toBeCloseTo(SHOOT.GunLift, 0.02)
                t.expect(lifted(false, 300)).toBeCloseTo(0, 0.02)
            end
            puppet:Destroy()
            character:Destroy()
            template:Destroy()]==] },
}
