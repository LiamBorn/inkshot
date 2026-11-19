-- shared#15: the MapGeometry spec pinned the old parseFaceList (one unknown name dropped the whole list); the fix reads
-- PaintFaces like the runtime (Paint.SurfaceMapping): the known faces stay, the unknown name is reported
return "ServerStorage.Tests.Maps.MapGeometry.spec", 3921155361, {
{ [==[            local bad, token = MapPaint.parseFaceList("Top,Roof")
            t.expect(bad).toBeNil()
            t.expect(token).toBe("Roof")]==], [==[            -- (audit 2026-11-12, shared#15) an unknown name is skipped and reported; the known faces stay, as the
            -- runtime (Paint.SurfaceMapping) reads PaintFaces
            local kept, token = MapPaint.parseFaceList("Top,Roof")
            t.expect(kept).toEqual({ Top = true })
            t.expect(token).toBe("Roof")]==] },
}
