# Shared admin modules: ready (2026-10-08)

Everything lives in `ReplicatedStorage.Shared.Admin`, a new Folder. No spec restricts the children of `ReplicatedStorage.Shared`:
- Foundation/Structure only scans Utilities and Networking.
- SingleStore and BundleCatalog only scan sources for DataStore and receipt calls.

All modules are strict Luau, pure, frozen and requireable in Edit mode with no side effects. They never call a service: every lookup comes from `env`.

| Module | Checksum | Local copy |
|---|---|---|
| `AdminProtocol` | 4230015760 | `AdminProtocol.lua` |
| `ArgWalk` | 212465928 | `ArgWalk.lua` |
| `ArgTypes` | 2102014462 | `ArgTypes.lua` |
| `ArgTypes.Support` (helpers, not a type) | 2288923400 | `ArgTypes/Support.lua` |
| `ArgTypes.Player` / `Players` | 3553481713 / 4239082780 | `ArgTypes/Player.lua`, `Players.lua` |
| `ArgTypes.Number` / `Duration` / `Text` | 3347352495 / 1674827818 / 1566852227 | `ArgTypes/…` |
| `ArgTypes.Choice` / `Item` / `Weapon` | 2545047396 / 1374285413 / 1410127017 | `ArgTypes/…` |
| `ArgTypes.Map` / `Mode` / `Team` | 682141163 / 2726533188 / 2449779878 | `ArgTypes/…` |
| `ArgTypes.User` / `Confirm` | 3866136458 / 2455378151 | `ArgTypes/…` |
| Spec `Tests.Admin["ArgWalk.spec"]` | 2631026788 | `ArgWalk.spec.lua` (12 pass) |
| Spec `Tests.Admin["ArgTypes.spec"]` | 919572454 | `ArgTypes.spec.lua` (39 pass) |

## AdminProtocol (CONTRACT §2)

The table from CONTRACT §2, deep-frozen:
- `Version`, `CommandPrefix`, `CatalogCommand`;
- `Notify.{Catalog, Result, Announcement}`;
- `Attributes.{IsAdmin, Fly, Frozen}`, which equal `Keys.PlayerAttributes.IsAdmin` / `AdminFly` / `AdminFrozen` (the spec checks this);
- `MaxArgs = 8`, `MaxArgBytes = 64`, `MaxTargets = 50`.

It exports the type `Protocol`.

## ArgWalk

```lua
ArgWalk.active(args: { ArgDef }, values: { any }?) -> { ArgDef }
ArgWalk.span(raw: { any }, from: number) -> (string?, number)
ArgWalk.validate(args: any, types: { [string]: any }?) -> string?
-- types: ArgWalk.ArgDef, ArgWalk.When
```

**`active`**
- `values[i]` belongs to the i-th *active* arg. They can be wire values or parsed values.
- A `When = { Arg, Is }` arg is active only when the named *earlier active* arg's value is `==` one of `Is`.
- A parsed Item also matches its wire id: `"coins"`, `"xp"`, the skin id or the item id.
- If the referenced value is missing, that arg's `Default` is used. If it is still nil, or the name is unknown, later or inactive, the arg is inactive.
- A malformed `When` makes the arg inactive.

**`span`** joins `raw[from]`, `raw[from + 1]`, … with `""` while they are strings. It returns the text and the last slot used, or `(nil, from - 1)` when `raw[from]` is not a string.

**`validate`** returns the problem, or nil. It checks that:
- names are unique;
- each arg has a Type, which must be known when `types` is given;
- `Needs` is only `"Body"`;
- `When` names an earlier arg and has a non-empty `Is`;
- `Span` is only on a last Text arg;
- there are at most `MaxArgs` args.

## ArgTypes

```lua
ArgTypes: { [TypeName]: ArgType }   -- exactly the 13 types; Support is not in it
ArgType.Prompt: string
ArgType.Rest: boolean                -- true only for Text
ArgType.Suggest(text: string, def: ArgDef, env: Env) -> { Row }
ArgType.Encode(value: any, def: ArgDef, slots: number?) -> (wire: any?, reason: string?)
ArgType.Parse(raw: any, def: ArgDef, env: Env) -> (boolean, value | reason)
Row = { Label: string, Value: any, Dim: boolean?, Reason: string?, Aliases: { string }? }
```

**How the functions behave**
- `Suggest` returns every candidate in base order and does not filter by `text`; PanelModel ranks. Number, Duration, Text and User add a row for what was typed.
- `Row.Value` is what `Encode` takes.
- A Dim row's `Reason` is the text `Parse` would refuse with.
- `Encode` returns nil plus a reason instead of a value that doesn't fit the wire.
- Every Parse refuses wrong Luau types.

**Env**
- **Client:** `{ LocalPlayer, Players, Teams = { {Id, Name} }, Bots = { {Id, Name, TeamId} }, IsDeployed, TeamOf?, Catalog, ItemCatalog?, ModeCatalog?, MapInfo? }`.
- **Server:** `{ Caller, Players, Teams, Bots, IsDeployed, TeamOf, IsAdmin, ItemCatalog, MapInfo, ModeCatalog }`.
- `TeamOf(player) -> number?` comes from the player's `Combatants` record `TeamId`. Team keywords need it.
- `MapInfo` is a list, or an id-keyed table, of `MapService:GetMapInfo` records.
- `ModeCatalog` is the module (read with `GetAll(true)`) or a list of its entries.
- A missing `IsDeployed` means nobody is deployed (fails closed).
- Players are read only through `.UserId`, `.Name` and `.DisplayName`, so plain-table fakes work.

**The types**

| Type | Suggest | Wire (Encode) | Parse → value |
|---|---|---|---|
| `Player` | me, players (deployed first; Dim in the lobby for `Needs = "Body"`), bots (`Options.Bots`) | `"me"`, `"u:<id>"`, `"b:<id>"` | one Target; refuses lists, keywords, unknown ids, bots without `Options.Bots`, and for `Body` anyone not deployed |
| `Players` | me, all, others, each team (`Label` = team name), bots (`Options.Bots`), players (deployed first), each bot. Keyword rows are Dim when they would refuse. | keywords, `"team:<id>"`, or `u:`/`b:` ids joined by commas (≤ 64 bytes; a longer list → nil) | `{ Target }` (1–50). `all` means players only. For `Body`, keywords skip lobby players and named ones refuse. Refuses an empty result. |
| `Number` | typed number (`1,500`, `2k`, `1.5m`), then `Options.Presets` (default 100 / 1,000 / 10,000) within range | number | finite number; `Integer` floors; refuses outside `Min`..`Max` |
| `Duration` | typed (`2h`, `3 days`), then 10m 1h 1d 7d 30d forever | seconds, −1 = forever | whole seconds in `Min` (60)..`Max` (365 d), or −1 unless `Forever = false` |
| `Text` | the typed text (none while blank) | a string ≤ 64 bytes; with `Span`, a list of chunks | trimmed text: valid UTF-8, no control characters, not blank, ≤ `MaxLength` characters (64, or 400 with `Span`) |
| `Choice` | `Options.Choices` | the exact choice (matched case-insensitively) | exact choice only |
| `Item` | coins, xp, arsenal (shop order), other weapons, skins, cosmetics. `Label` = id, `Aliases` = display name. | `"coins"`, `"xp"`, id | `{ Kind = "Coins" \| "Xp" \| "Item", Id?, SkinId?, Name }`. For a skin, `Id` is the base item and `SkinId` is the skin. Refuses specials, non-arsenal subs and unknown ids. |
| `Weapon` | `Kind = "Weapon"` items, Hidden last | id | id |
| `Map` / `Mode` | maps (test maps last) / modes (Hidden last) | id | id (must exist) |
| `Team` | teams by id (`Label` = name) | numeric TeamId | numeric TeamId in `env.Teams` |
| `User` | the typed text | trimmed string | a UserId (1–15 digits) or a valid username (3–20 characters, at most one `_`, not at either end) |
| `Confirm` | yes (`true`), no (`false`) | boolean | only `true` (false → "Cancelled") |

Without a catalog in the env (possible on the client), Item, Weapon, Map and Mode suggest the typed text. On the server, Parse then refuses with "… isn't available".

## Text Span rule (also in CONTRACT §5)

1. `Span` is allowed only on a command's last arg, and only on a Text arg.
2. `Text.Encode(value, def, slots?)` returns a list of strings: the trimmed text cut into chunks of at most 64 bytes, never inside a UTF-8 character, so every chunk is valid UTF-8. `table.concat(chunks)` gives back the text exactly. More chunks than `slots` → nil.
3. The client appends the chunks to `Args` in order.
4. The dispatcher calls `ArgWalk.span(raw, i)` from the Span arg's slot. It joins the strings with no separator; the Confirm `true` ends the span. Then it calls `Parse` once on the joined text.

PanelModel's own `splitUtf8` and the Dispatcher both follow this rule.

## Notes for the other owners

- **Defaults:** keep `Default` a wire value. The Dispatcher parses it like a sent arg.
- **Optional Text left empty:** leave it out, or send `""` for an optional arg (the Dispatcher maps that to `Default`). `Text.Parse` refuses blank text.
- **`give`:** call `InventoryService:GrantItem(player, value.Id, source, value.SkinId)`.
