# client_ui_meta#29, UI.Titles.TitleRender: a render cleans itself up when its root goes (the Inferno / ShadowAura rig puts
# a ParticleEmitter, Beams and Attachments on the character; only a caller's LOD Off / SetWorld / Destroy removed them).
PATH = "StarterPlayer.StarterPlayerScripts.Client.UI.Titles.TitleRender"
HUNKS = [
    (
        """    if name.Ready then
        self.Ready = true
    end
    syncSize(self)
    return self
end""",
        """    if name.Ready then
        self.Ready = true
    end
    syncSize(self)
    -- (2026-11-12, audit client_ui_meta#29) the root going takes the render (and its rig on the character) with it, also
    -- for a caller that just stops stepping it
    root.Destroying:Connect(function()
        (TitleRender :: any).Destroy(self)
    end)
    return self
end""",
    ),
]
