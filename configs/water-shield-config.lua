-- WaterAC by AmirALiZzZ (github.com/AmirALiZzZ) | based on FIREAC (c) Amirreza Jaberi | AGPL-3.0
WATERAC.AntiSpamVehicleShield = true
WATERAC.AntiSpamPedShield = true
WATERAC.AntiSpamObjectShield = true
WATERAC.AntiBlacklistEntityShield = true
WATERAC.AntiTriggerFlood = true
WATERAC.AntiExecutor = true
WATERAC.AntiParticleSpam = true
WATERAC.AntiProjectileSpam = true
WATERAC.AntiFireSpam = true
WATERAC.AntiDamageValue = true
WATERAC.AntiHeartbeatStop = true
WATERAC.AntiDamageModifier = true
WATERAC.AntiVehicleGodmode = false
WATERAC.AntiVehiclePower = true
WATERAC.AntiMenuTextures = true
WATERAC.AntiFastReconnect = true
WATERAC.AntiLongName = true
WATERAC.AntiNoSteam = false
WATERAC.AntiNoDiscord = false

WATERAC.AntiResourceStop = true
WATERAC.AntiModifiedExplosion = true
WATERAC.AntiChatLink = true
WATERAC.AntiLongMessage = true
WATERAC.AntiSuperRun = true
WATERAC.AntiVehicleSpeed = false

WATERAC.Shield = {
    MenuTexturePunishment = "WARN",
    ResourceStopPunishment = "WARN",
    ExplosionPunishment = "KICK",
    MaxExplosionScale = 1.0,
    ChatPunishment = "WARN",
    MaxMessageLength = 200,
    LinkPatterns = { "discord%.gg/", "https?://", "www%." },
    MaxRunSpeed = 12.0,
    SuperRunPunishment = "WARN",
    MaxVehicleSpeedKmh = 450.0,
    VehicleSpeedPunishment = "WARN",
    Vehicle = { Max = 5, Window = 10, Punishment = "KICK" },
    Ped = { Max = 6, Window = 10, Punishment = "KICK" },
    Object = { Max = 20, Window = 10, Punishment = "KICK" },
    Particle = { Max = 25, Window = 10, Punishment = "KICK" },
    Projectile = { Max = 20, Window = 10, Punishment = "KICK" },
    Fire = { Max = 15, Window = 10, Punishment = "KICK" },

    DefaultTrigger = { Max = 20, Window = 10, Punishment = "KICK" },
    Triggers = {
        ["esx_billing:sendBill"] = { Max = 4 },
        ["esx:giveInventoryItem"] = { Max = 8 },
    },

    HoneypotEvents = {
        "waterac:giveMoney",
        "anticheat:disable",
        "admin:giveAllMoney",
    },
    ExecutorPunishment = "BAN",

    MaxDamage = 500,
    DamagePunishment = "BAN",

    HeartbeatSeconds = 15,
    HeartbeatMisses = 6,
    HeartbeatPunishment = "KICK",

    MaxDamageModifier = 1.5,
    DamageModifierPunishment = "BAN",
    VehicleGodPunishment = "WARN",
    MaxVehiclePower = 60.0,
    VehiclePowerPunishment = "KICK",

    MenuTextures = { "HydroMenu", "rampage_tr_main", "MenyooExtras" },

    ReconnectSeconds = 10,
    MaxNameLength = 32,
}
