# client_ui_meta#20, TitleController.OverheadTitles: a title the renderer declines is remembered on its entry and tried
# again only when the title, name or ink changes (a BillboardGui + frame + UIScale were made and destroyed 10 times a
# second per character).
PATH = "StarterPlayer.StarterPlayerScripts.Client.Controllers.TitleController.OverheadTitles"
HUNKS = [
    (
        """    Lod: Lod,
    Reason: string,
}

local OverheadTitles = {}""",
        """    Lod: Lod,
    Reason: string,
    Declined: boolean?, -- (2026-11-12, audit client_ui_meta#20) the renderer declined this look: not built again until it changes
}

local OverheadTitles = {}""",
    ),
    (
        """        entry.TitleId = titleId
        entry.Name = name
        entry.Ink = ink
        entry.Pending = true
    end
    if entry == nil then
        local made: Entry = {
            Id = id,""",
        """        entry.TitleId = titleId
        entry.Name = name
        entry.Ink = ink
        entry.Pending = true
        entry.Declined = nil -- (audit client_ui_meta#20) a new look is tried again
    end
    if entry == nil then
        local made: Entry = {
            Id = id,""",
    ),
    (
        """    if found.Handle == nil then
        local getRender = self._options.Render
        local Render = if getRender ~= nil then getRender() else nil
        if Render ~= nil then""",
        """    if found.Handle == nil and found.Declined ~= true then
        local getRender = self._options.Render
        local Render = if getRender ~= nil then getRender() else nil
        if Render ~= nil then""",
    ),
    (
        """                made.Root.Name = "Title" .. id
                found.Handle = made
                found.Pending = true
            elseif shell ~= nil and shell.Parent ~= nil then
                table.insert(self._shells, shell)
            end""",
        """                made.Root.Name = "Title" .. id
                found.Handle = made
                found.Pending = true
            else
                found.Declined = true -- (audit client_ui_meta#20)
                if shell ~= nil and shell.Parent ~= nil then
                    table.insert(self._shells, shell)
                end
            end""",
    ),
]
