# client_ui_meta#20, TitleController.LobbyTitle: the same as OverheadTitles (a declined look is not rebuilt every pass).
PATH = "StarterPlayer.StarterPlayerScripts.Client.Controllers.TitleController.LobbyTitle"
HUNKS = [
    (
        """    OnScreen: boolean,
    Lod: Lod,
    Reason: string,
}""",
        """    OnScreen: boolean,
    Lod: Lod,
    Reason: string,
    Declined: boolean?, -- (2026-11-12, audit client_ui_meta#20) the renderer declined this look: not built again until it changes
}""",
    ),
    (
        """        entry.TitleId = titleId
        entry.Name = name
        entry.Ink = ink
        entry.Pending = true
    end
    if entry == nil then
        local made: Entry = {
            Key = key,""",
        """        entry.TitleId = titleId
        entry.Name = name
        entry.Ink = ink
        entry.Pending = true
        entry.Declined = nil -- (audit client_ui_meta#20) a new look is tried again
    end
    if entry == nil then
        local made: Entry = {
            Key = key,""",
    ),
    (
        """    if found.Handle == nil then
        local options = self._options
        local Render = if options.Render ~= nil then options.Render() else nil""",
        """    if found.Handle == nil and found.Declined ~= true then
        local options = self._options
        local Render = if options.Render ~= nil then options.Render() else nil""",
    ),
    (
        """                made.Root.Name = "Lobby" .. key
                found.Handle = made
                found.Pending = true
            elseif shell ~= nil and shell.Parent ~= nil then
                table.insert(self._shells, shell)
            end""",
        """                made.Root.Name = "Lobby" .. key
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
