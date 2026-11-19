# Specs that may point at things that no longer exist (2026-11-13)

The plan's 'Make it tested': 20 specs (26 broken paths) point at things that no longer exist and should be fixed or
removed so a failure means something. The lead's naive scan (every FindFirstChild / WaitForChild name in a spec that
exists nowhere in the place and that the spec does not create itself) gives the candidates below, MOSTLY false positives:
names the code under test builds at runtime (effects, UI parts, characters, ActiveMap, Play-only objects). For each line
in your area decide: runtime-made (fine, no change) or a removed / renamed thing (usually a parked draft's import name
like X_Final / X_V2 after the swap). For the second kind, repoint the case to what exists now, or delete the dead case
if what it checked is gone for good. Never weaken a check that still finds its target. Record each spec's outcome.

## audit-hud-ui (41)
- UI.JudgeScreen.spec :: InkJudge
- Menus.RankedPanel.spec :: Queue
- Menus.SettingsInkShot.spec :: InkShotBridge
- Menus.FinalRows.spec :: SettingsScreen_Final
- Menus.SettingsFinal.spec :: SettingsScreen_Final, FinalBridge
- Menus.SettingsLobby.spec :: FinalBridge
- UIKit.Contracts.spec :: RequestStubService
- UIKit.InkSplatter.spec :: UiFxSplatScale, UiFxBackdrop
- UIKit.UiFx.spec :: UiFxShine
- UIKit.UiScreens.spec :: UiScreensPop
- UIKit.GooWipe.spec :: GooPanelTop
- UIKit.SplatWipe.spec :: WipeScale
- UIKit.Integration.UiTemplatesLive.spec :: UITemplateDrafts, RequestStubService
- Hud.HudData.spec :: Events
- Hud.HudScreens.spec :: Number1, Number3, FeedSlam, FeedWipe, Segment1
- Hud.SplattedScreen.spec :: EnterScale
- Hud.HudPolish.spec :: HitInkBorder, InkDrops, EnemyHealthbars
- Hud.Leaderboard.spec :: Team2, Player11, Player12
- Hud.CrosshairNew.spec :: Sweep, ArcTrack, Rifle1
- Hud.HudRedesignAim.spec :: HudFlash, Ammo, ReloadBar, Loadout, HealthBar, Controls
- Hud.HudRedesignCallouts.spec :: PolishScale, CountdownBurst
- Hud.HudMotion.spec :: HudShine
- Hud.HudCues.spec :: Events
- Hud.CrosshairRig.spec :: Crop, ArcFill, GaugeFill
- Hud.FinalXPFeed.spec :: Line_
- Hud.CrosshairSettings.spec :: NewRingBoost, NewLine, NewRing, NewDot, NewLineTR
- Hud.SplattedScreenV2.spec :: TileR
- Hud.StripFeed.spec :: WeaponView, Events
- Hud.MinimapRound.spec :: Round
- Hud.GameplayHUDCards.spec :: CardPose, Numbers
- Hud.FinalAnnounce.spec :: GameplayHUDScreen_Final
- Hud.FinalCoins.spec :: CoinFeedFinal
- Hud.FinalRoster.spec :: GameplayHUDScreen_Final, YouMark, Card_3, Card_2, Card_1, RosterFx, Card_4, Card_11
- Hud.DeathLeave.spec :: SplattedScreen_Final, Events
- Hud.MapVotingScreenV2.spec :: MapVotingScreen_V2, Voter_101, MapVoteBlur
- Hud.InspectPill.spec :: TrythisPose
- MatchEnd.Top3Screen.spec :: Top5PlayersScreen_Top3
- MatchEnd.Top3Spots.spec :: Open
- Loading.LoadingArrival.spec :: TeleportMeta
- Audit.Hud.KitFixes.spec :: UiFxShine
- Audit.Hud.SplattedParts.spec :: FloodScale

## audit-lobby-ui (41)
- Social.PartyClientR2.spec :: LeaderBubble
- Social.Integration.SocialFlow.spec :: DevBridge
- Lobby.LobbyPlate.spec :: Ramp, Ledge
- Lobby.LobbyHud.spec :: LobbyMotion
- Lobby.WeaponsScreen.spec :: LobbyNotice
- Lobby.LoadoutStage.spec :: Shard1, StagePop, LobbyIcon, StagePicture
- Lobby.WeaponsScreenV2.spec :: WeaponsScreen_V2
- Lobby.LobbyCamera.spec :: StickZone, Jump
- Lobby.PassScreen.spec :: PassScreen_V2, QuestDone, QuestPulse
- Lobby.LobbyHudNew.spec :: LobbyMotion, GainFloat
- Lobby.GamemodesScreen.spec :: GamemodesScreen_V2
- Lobby.GamemodesMinimal.spec :: GamemodesScreen_V2
- Lobby.LobbyHudCorner.spec :: LobbyScreen_Polished, Row_7, FpsShadow
- Lobby.LobbyHudPolished.spec :: LobbyScreen_Polished, LobbyScreen_PolishedPlay, LobbyMotion, GainFloat
- Lobby.MatchingBar.spec :: MatchmakingScreen_V2, SettingsUiScale, BarInkFx
- Lobby.WeaponsFinalLayout.spec :: Stat
- Lobby.WeaponsScreenFinal.spec :: ShineRest, ShineSel, WFTabSplat1, WFTabSplatR1
- Lobby.MissionsInk.spec :: InkLand
- Lobby.LobbyHudMissions.spec :: LobbyScreen_PolishedMissions
- Admin.PanelView.spec :: AdminPanel, BubbleScale
- Admin.AdminController.spec :: AdminPanel
- Quests.QuestPanel.spec :: QuestDone
- Quests.QuestBurst.spec :: QuestText, QuestReward
- Quests.QuestToast.spec :: QuestCover, QuestPop
- Titles.Controller.spec :: TitleRow
- Titles.Overhead.spec :: Title2
- Titles.Rows.spec :: TitleRow
- Crates.CrateController.spec :: Results
- Crates.CrateShow.spec :: Crate1
- Crates.CrateShowKoi.spec :: Crate1
- Equip.EquipView.spec :: EquipInk
- Equip.EquipViewV3.spec :: EquipSplat
- Equip.EquipViewV4.spec :: Card_
- Equip.EquipViewV5.spec :: EquipScreen_V5, Card_
- Inventory.InventoryScreen.spec :: Tile_, CrateIcon, ItemIcon, Tier_Legendary, Skin_InkAK_RicePaper, Skin_InkAK_KoiPond
- Inventory.InventoryScreenV2.spec :: InventoryScreen_V2, Slot_KoiCrate, Slot_StreetPaint, Slot_NeonArcade
- Inventory.InventoryFx.spec :: Old
- Shop.ShopPageLayout.spec :: WeaponShopScreen_Page, RowBar
- Shop.ShopPage.spec :: Card_
- UpdateList.UpdateListScreen.spec :: Card_, OpenedCard
- Audit.Lobby.GiftGuards.spec :: SendBtn

## audit-gameplay (23)
- Maps.BaseFields.spec :: BaseFieldColliders
- Maps.SpecFixture.spec :: TestArena
- Characters.Puppet.spec :: LeftFoot, SwimGhost
- InputCamera.FpsViewModel.spec :: FpsViewModel_, FpsViewModel_Blaster, FpsViewModel_AutoBlaster, Cuff, Glove
- InputCamera.ViewFeel.spec :: FpsViewModel_AutoBlaster
- Paint.Replication.spec :: Ramp
- Paint.TurfGrid.spec :: Wall, Ramp
- PaintVisual.RendererCore.spec :: InkPaintFallback
- AudioFX.FxUnits.spec :: Bank_230_40_90#1, Bank_230_40_90#2, Bank_230_40_90#3, Bank_230_40_90#, Mist, InkFxScreen, InkFxGrade
- AudioFX.SpeedLines.spec :: InkFxSpeedLines
- AudioFX.CoinDrop.spec :: CoinBonusBurst, Flare
- AudioFX.ShotVfx.spec :: InkTrail, FieldPoint0, RiseDrops, FieldPoint1, SlamShockwave, RainStreaks, InkStreak, ShotVfxAnchor
- AudioFX.AudioBuses.spec :: Master, Glue
- SuperJump.Map.MapHint.spec :: Loadout
- SuperJump.Map.MapDiorama.spec :: Overlay, HomeRing, MarkerYou, Pin1
- SuperJump.Map.JumpMarkers.spec :: InkSuperJumpMarkers, Column
- SuperJump.Map.MarkerMotion.spec :: Overlay, Marker1Splat, MarkerBaseSplat, Marker3Ring, Marker1Ring, ArcInk, ArcDots, LandRing, GroundRing, InkCursor, Dash1, Cursor, MapToast, Marker2Splat
- QA.Probe.ThreeHitSplat.spec :: ActiveMap, HumanoidRootPart
- QA.Regression.DodgeRollReequip.spec :: ActiveMap
- QA.Regression.WeaponSwitchRate.spec :: ActiveMap
- QA.Scenario.QuitEdges.spec :: ActiveMap
- SettingsSystems.BackgroundMute.spec :: Master, SFX
- Audit.Gameplay.MapQueryCache.spec :: PadA, PadB

## audit-server (11)
- Match.MapManager.spec :: Piece1, TemplateStash
- Match.Integration.MapsAndTeams.spec :: Baseplate, TemplateStash
- Match.Integration.MatchFollowupsLive.spec :: ActiveMap
- Damage.Integration.SpawnFlow.spec :: TemplateStash
- Modes.CaptureTheFlag.Integration.CaptureTheFlagLive.spec :: ActiveMap, ObjectiveRuntime
- Avatars.TemplateBuilder.spec :: UpperTorso, HumanoidRootPart
- Avatars.AvatarRigR6.spec :: Left Arm
- Weapons.Integration.WeaponDiagnostics.spec :: HumanoidRootPart
- Weapons.Integration.WeaponLive.spec :: HumanoidRootPart
- Weapons.Archetypes.Integration.ArchetypesLive.spec :: HumanoidRootPart
- Admin.NameTags.spec :: DisplayName, UserName

