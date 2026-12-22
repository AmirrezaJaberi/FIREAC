-- WaterAC by AmirALiZzZ (github.com/AmirALiZzZ) | based on FIREAC (c) Amirreza Jaberi | AGPL-3.0
WATERAC              = {}

WATERAC.Version      = "7.2.18"

WATERAC.ServerConfig = {
    Name  = "YOUR SERVER NAME",

    Port  = "30120",

    Linux = false
}

WATERAC.ACE = {
    Enable = false,
    Admin = "WATERAC.Admin",
    Whitelist = "WATERAC.Whitelist",
    Unban = "WATERAC.Unban"
}

WATERAC.ChatSettings             = {
    Enable      = true,
    PrivateWarn = true
}

WATERAC.ScreenShot               = {
    Enable  = true,
    Format  = "PNG",
    Quality = 1
}

WATERAC.Connection               = {
    AntiBlackListName = true,
    AntiVPN           = false,
    HideIP            = true,

    UseDeferrals      = true,
    DeferralMode      = "card",
    DeferralDelayMs   = 1200,
    DeferralStepMs    = 120,
    AdaptiveCard      = true,

    ShowConnectUI     = true,
    ShowProblemCard   = true,
    ProblemOnlyMode   = false,

    PresentCardOnce   = false,
    PresentCardHoldMs = 900,
    CardTitle         = "WATERAC SECURITY",
    VisualStepMs      = 320,
    ConnectHoldMs     = 1200
}

WATERAC.ServerRuntime            = {
    EntityCreatedMonitor = false,
    EntityCreatedDelayMs = 750
}

WATERAC.Detection = {
    RequirePlayerSpawned = true,
    RequireFrameworkLoaded = true,
    ReadyMaxWaitMs = 120000,
    MinimumClientReadyMs = 12000,
    ResourceRestartAssumeSpawnedMs = 8000,

    SpawnGraceMs = 20000,
    PostSpawnSettleMs = 18000,
    PostReadyGraceMs = 20000,
    FrameworkLoadGraceMs = 12000,
    RespawnGraceMs = 15000,
    PedChangeGraceMs = 12000,
    CameraGraceMs = 3500,
    GodmodeAfterReadyMs = 12000,

    EvidenceThreshold = 3,
    EvidenceWindowMs = 15000,
    GodmodeSamples = 6,
    ClientReportCooldownMs = 10000,
    ServerReportWindowMs = 10000,
    ServerReportLimit = 6
}

WATERAC.Message                  = {
    Kick = "⚡️ You've been kicked from the server protection by WATERAC®. Avoid cheating on this server.",
    Ban  = "⛔️ You've been banned from the server. Please create a support ticket for assistance.",
}

WATERAC.AdminMenu                = {
    Enable         = true,
    Key            = "F9",
    MenuPunishment = "BAN"
}

WATERAC.AntiHealthHack           = true
WATERAC.MaxHealth                = 200
WATERAC.HealthPunishment         = "BAN"

WATERAC.AntiArmorHack            = true
WATERAC.MaxArmor                 = 100
WATERAC.ArmorPunishment          = "BAN"

WATERAC.AntiBlacklistTasks       = false
WATERAC.TasksPunishment          = "BAN"

WATERAC.AntiBlacklistAnims       = true
WATERAC.AnimsPunishment          = "BAN"

WATERAC.AntiInfinityAmmo         = true

WATERAC.AntiSpectate             = true
WATERAC.SpactatePunishment       = "BAN"
WATERAC.SpectatePunishment       = WATERAC.SpactatePunishment

WATERAC.AntiBlackListWeapon      = true
WATERAC.AntiAddWeapon            = false
WATERAC.AntiRemoveWeapon         = false
WATERAC.WeaponPunishment         = "BAN"

WATERAC.AntiGodMode              = true
WATERAC.GodPunishment            = "BAN"

WATERAC.AntiInvisible            = true
WATERAC.InvisiblePunishment      = "KICK"

WATERAC.AntiChangeSpeed          = true
WATERAC.SpeedPunishment          = "KICK"

WATERAC.AntiFreeCam              = false
WATERAC.CamPunishment            = "BAN"

WATERAC.AntiRainbowVehicle       = true
WATERAC.RainbowPunishment        = "BAN"

WATERAC.AntiPlateChanger         = true
WATERAC.AntiBlackListPlate       = true
WATERAC.PlatePunishment          = "BAN"

WATERAC.AntiNightVision          = true
WATERAC.AntiThermalVision        = true
WATERAC.VisionPunishment         = "BAN"

WATERAC.AntiSuperJump            = true
WATERAC.JumpPunishment           = "BAN"

WATERAC.AntiTeleport             = true
WATERAC.MaxFootDistance          = 200
WATERAC.MaxVehicleDistance       = 600
WATERAC.TeleportPunishment       = "BAN"

WATERAC.AntiNoclip               = false
WATERAC.NoclipPunishment         = "KICK"

WATERAC.AntiPedChanger           = true
WATERAC.PedChangePunishment      = "BAN"

WATERAC.AntiInfiniteStamina      = false
WATERAC.InfinitePunishment       = "WARN"

WATERAC.AntiTinyPed              = true
WATERAC.PedFlagPunishment        = "BAN"

WATERAC.AntiSuicide              = false
WATERAC.SuicidePunishment        = "WARN"

WATERAC.AntiPickupCollect        = false
WATERAC.PickupPunishment         = "BAN"

WATERAC.AntiSpamChat             = true
WATERAC.MaxMessage               = 10
WATERAC.CoolDownSec              = 3
WATERAC.ChatPunishment           = "BAN"

WATERAC.AntiBlackListCommands    = true
WATERAC.CMDPunishment            = "BAN"

WATERAC.AntiWeaponDamageChanger  = true
WATERAC.DamagePunishment         = "BAN"

WATERAC.AntiBlackListWord        = true
WATERAC.WordPunishment           = "KICK"

WATERAC.AntiBringAll             = false
WATERAC.BringAllPunishment       = "BAN"

WATERAC.AntiBlackListTrigger     = false
WATERAC.AntiSpamTrigger          = true
WATERAC.TriggerPunishment        = "BAN"

WATERAC.AntiClearPedTasks        = false
WATERAC.MaxClearPedTasks         = 5
WATERAC.CPTPunishment            = "BAN"

WATERAC.AntiTazePlayers          = true
WATERAC.MaxTazeSpam              = 3
WATERAC.TazePunishment           = "KICK"

WATERAC.AntiInject               = false
WATERAC.InjectPunishment         = "BAN"

WATERAC.AntiExplosionSpam        = true
WATERAC.MaxExplosion             = 10
WATERAC.ExplosionSpamPunishment  = "BAN"

WATERAC.AntiBlackListObject      = true
WATERAC.AntiBlackListPed         = true
WATERAC.AntiBlackListBuilding    = true
WATERAC.AntiBlackListVehicle     = true
WATERAC.EntityPunishment         = "BAN"

WATERAC.AntiSpamVehicle          = true
WATERAC.MaxVehicle               = 10

WATERAC.AntiSpamPed              = true
WATERAC.MaxPed                   = 4

WATERAC.AntiSpamObject           = true
WATERAC.MaxObject                = 15

WATERAC.SpamPunishment           = "KICK"

WATERAC.AntiChangePerm           = false
WATERAC.PermPunishment           = "BAN"

WATERAC.AntiPlaySound            = true
WATERAC.SoundPunishment          = "KICK"
