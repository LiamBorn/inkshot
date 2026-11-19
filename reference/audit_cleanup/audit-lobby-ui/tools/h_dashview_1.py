# AdminDashboardController.DashView: client_ui_meta#19 a slider stepped by the D-pad or dragged keeps its new value
# until the server has it (optimistic, as toggles); client_ui_meta#3 / D3 no "Rig Next Crate" row outside Studio.
PATH = "StarterPlayer.StarterPlayerScripts.Client.Controllers.AdminDashboardController.DashView"
HUNKS = [
    (
        """    for _, row in page.Rows do
        if row.Store and row.StoreDefault ~= nil then""",
        """    for _, row in page.Rows do
        -- (2026-11-12, audit client_ui_meta#3, decision D3) the crate rig is a Studio test tool: no row for it in a live
        -- game (the server refuses craterig outside Studio as well)
        if type(row.Send) == "table" and row.Send[1] == "craterig" and not game:GetService("RunService"):IsStudio() then
            continue
        end
        if row.Store and row.StoreDefault ~= nil then""",
    ),
    (
        """    self.Drag = nil
    if math.abs(d.Rv.Value - d.From) > 1e-6 then
        rv_send(self, d.Rv, "Value", d.Rv.Value)
    end""",
        """    self.Drag = nil
    if math.abs(d.Rv.Value - d.From) > 1e-6 then
        d.Rv.Optimistic = self.T -- (2026-11-12, audit client_ui_meta#19) kept until the server has it (as toggles)
        rv_send(self, d.Rv, "Value", d.Rv.Value)
    end""",
    ),
    (
        """            if math.abs(v - rv.Value) > 1e-6 then
                rv.Value = v
                rv.StepAt = self.T
                rv.StepToken = (rv.StepToken or 0) + 1""",
        """            if math.abs(v - rv.Value) > 1e-6 then
                rv.Value = v
                rv.StepAt = self.T
                -- (2026-11-12, audit client_ui_meta#19) the per-frame sync wrote the old value back before the send
                rv.Optimistic = self.T
                rv.StepToken = (rv.StepToken or 0) + 1""",
    ),
    (
        """    elseif kind == "Slider" then
        if rv.SendAfter and t >= rv.SendAfter.At then
            local s2 = rv.SendAfter
            rv.SendAfter = nil
            if s2.Token == rv.StepToken then
                rv_send(self, rv, "Value", rv.Value)
            end""",
        """    elseif kind == "Slider" then
        if rv.SendAfter and t >= rv.SendAfter.At then
            local s2 = rv.SendAfter
            rv.SendAfter = nil
            if s2.Token == rv.StepToken then
                rv.Optimistic = self.T -- (audit client_ui_meta#19) from the send on, until the server answers
                rv_send(self, rv, "Value", rv.Value)
            end""",
    ),
]
