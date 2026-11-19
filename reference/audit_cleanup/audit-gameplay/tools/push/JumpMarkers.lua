local E = loadstring(game.ServerStorage.DevTools.AgEdit.Value)()
local path, before, hunks = (function()
-- client_gameplay#20: a Super Jump "Charge" mark ended only on Launch / Cancel
return "StarterPlayer.StarterPlayerScripts.Client.Controllers.MapController.JumpMarkers", 2467937157, {
{ [==[      * Land / Cancel: the marker goes; the map mark lingers MarkerLinger.
]==], [==[      * Land / Cancel: the marker goes; the map mark lingers MarkerLinger.
      * (audit 2026-11-12) A Charge whose Launch / Cancel was lost goes CHARGE_LOST s after its charge time.
]==] },
{ [==[local FIELD_KEY = "jumpmarker:"
]==], [==[local FIELD_KEY = "jumpmarker:"
local CHARGE_LOST = 5 -- (audit 2026-11-12, client_gameplay#20) s past the charge time: the Launch / Cancel was lost
]==] },
{ [==[                elseif mark.Phase == "Launch" and landTime ~= nil and now > landTime + 1 then
                    -- the Land event was lost: expire the marker
                    mark.Phase = "Done"
                    mark.EndsAt = now
                end]==], [==[                elseif mark.Phase == "Launch" and landTime ~= nil and now > landTime + 1 then
                    -- the Land event was lost: expire the marker
                    mark.Phase = "Done"
                    mark.EndsAt = now
                elseif mark.Phase == "Charge" and now > mark.StartTime + CONFIG.ChargeTime + CHARGE_LOST then
                    -- (audit 2026-11-12, client_gameplay#20) the Launch / Cancel was lost: expire the charge's ring
                    mark.Phase = "Done"
                    mark.EndsAt = now
                    hideMarker(id)
                    lastPulse[id] = nil
                end]==] },
}

end)()
return E(path, before, hunks, { Expect = 2407894176 })
