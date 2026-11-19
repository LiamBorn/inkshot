# client_ui_meta#16, InventoryController.InventoryScreenPages (FinalInventory pages' file, its session archived): a wheel
# notch another screen took (gameProcessed) outside the card board no longer turns the pages (Settings and the bundle card
# sit above this screen without the exclusive Menu layer). Over the cards (Active buttons) the notch still turns them, as
# the 2026-11-12 live fix wants.
PATH = "StarterPlayer.StarterPlayerScripts.Client.Controllers.InventoryController.InventoryScreenPages"
HUNKS = [
    (
        """        table.insert(self._conns, UserInputService.InputChanged:Connect(function(input: InputObject)
            if self._destroyed then
                return
            end
            if input.UserInputType == Enum.UserInputType.MouseWheel then""",
        """        table.insert(self._conns, UserInputService.InputChanged:Connect(function(input: InputObject, processed: boolean)
            if self._destroyed then
                return
            end
            if input.UserInputType == Enum.UserInputType.MouseWheel then
                -- (2026-11-12, audit client_ui_meta#16) a notch another screen took, away from the card board, is not ours
                if processed and not self:_overBoard(input.Position) then
                    return
                end""",
    ),
    (
        """function Binder._inBand(self: any, p: Vector2): boolean""",
        """-- (2026-11-12, audit client_ui_meta#16) the pointer is over the card board (the same space as _inBand's touches)
function Binder._overBoard(self: any, p: Vector3): boolean
    local board = self._p.Board
    if board == nil then
        return true
    end
    local at, size = board.AbsolutePosition, board.AbsoluteSize
    return p.X >= at.X and p.X <= at.X + size.X and p.Y >= at.Y and p.Y <= at.Y + size.Y
end

function Binder._inBand(self: any, p: Vector2): boolean""",
    ),
]
