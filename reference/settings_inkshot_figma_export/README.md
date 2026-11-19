# InkShot Settings import (Figma "InkShotSettings Build" 939:146 → Studio, 2026-10-15)

**Request:** "Now Build this with your recommendations · Make sure to import this into studio · After its imported then
start to work on it · Make sure the anchor point is set to 0.5 & 0.5 · Replace the current [settings] with this one
under WIP place" (plan `../settings_inkshot/PLAN.md`).

**Node:** group 939:300 "InkShotSettings Build" → frame 939:146 "Settings Build", 1920×1080 at (6220, 1500) on the
InkShot page (863:146), under the user's InkShotSettings1. It was built for the import from the user's four groups
(885:379, 885:630, 886:371, 886:539, untouched): the shared shell + one prototype per row kind, with the plan's C1-C5,
C7 and C8 fixes (one layout, Underline, 50 px CloseBtn, linear pill / key-box gradients, ChoiceRow, mouse icons as
hidden states, Studio-safe names such as PlayerName).

**Built:** `StarterGui.UI.Drafts.SettingsScreen_InkShot` (gen_build `--board`), then made live as
`StarterGui.UI.SettingsScreen` by `../settings_inkshot/build/code/new/swap.lua`
(the old 577:146 panel → `Drafts.SettingsScreen_Pre_InkShot`). Frame=76, ImageButton=15, ImageLabel=13, TextLabel=51.

```
SettingsScreen (Design = "InkShot")
  Backdrop                       the dim (0.62), copied from the old screen
  Screen.Board (16:9)
    Tabs: GeneralTabBtn, CrosshairTabBtn, ControlsTabBtn, CreditsTabBtn (Gloss, Icon.Art, Label), Underline
    CloseBtn (Gloss, Label "X")
    List: HeaderRow, SliderRow (Lip, Gloss, Label, Min, Max, Slider.Track/Fill/Knob.Value), ToggleRow (OnBtn, OffBtn),
          ChoiceRow (Opt1-4Btn), BindRow (MainBtn: Keycap.Key, MouseLeft, MouseRight; SpareBtn), CreditRow
          (PlayerName, Role), Scrollbar        <- prototypes: the binder clones them at bind and removes these
    InfoPanel: Backing, Preview.Art, InfoHeader.Label, Description, ResetBtn
    ResetAllBtn, Version
```

**Pictures → assets:** R1 `rbxassetid://77839964627976` (gear), R2 `122695607634323` (crosshair icon), R3
`136461880107348` (keyboard), R4 `124599848984216` (person), R5 `125744059652481` (mouse body, also R9), R6
`99383328660640` (left button), R7 `86517952721424` (mouse lines, also R11), R8 `84180600406621` (wheel, also R12),
R10 `90165339672945` (right button), R13 `97808415143167` (preview scene).

**Checks:** plan hash MATCH (12837 chars, 844934743); probe at 11 sizes (iPhone SE … 4K): no section off screen, no
new overlaps, max section error 0.00 px, texts squeezed: none; inner: 155 boxes, worst 0.00 px, nothing missing, every
ImageLabel has its image; **anchors not 0.5,0.5: 0** (and 0 after the binder adds its runtime parts). Captures:
`studio_preview.jpg` (raw import), `../settings_inkshot/build/captures/edit_*.jpg` (bound, per tab).

**After the import:** Description capped at 20 design px (BaseMaxTextSize, top aligned, LineHeight 1.2), Design /
Note attributes, ScreenInsets CoreUISafeInsets + IgnoreGuiInset false (as the old live screen), Backdrop. The TEMP
Figma page was deleted; the Build group's bounds were unchanged.
