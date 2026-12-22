-- WaterAC by AmirALiZzZ (github.com/AmirALiZzZ) | based on FIREAC (c) Amirreza Jaberi | AGPL-3.0
local COLORS = 4
local SPAWNED = {}
local SPAMLIST = {}
local TEMP_WHITELIST = {}
local PLAYER_STATE = {}
local PERMISSION_CACHE = {}
local TRUSTED_ADMINS = {}
local invalidatePermissionCache

local function cfg(name, fallback)
    if WATERAC.Detection and WATERAC.Detection[name] ~= nil then
        return WATERAC.Detection[name]
    end
    return fallback
end

local function connectionCfg(name, fallback)
    if WATERAC.Connection and WATERAC.Connection[name] ~= nil then
        return WATERAC.Connection[name]
    end
    return fallback
end

local function runtimeCfg(name, fallback)
    if WATERAC.ServerRuntime and WATERAC.ServerRuntime[name] ~= nil then
        return WATERAC.ServerRuntime[name]
    end
    return fallback
end

local function monotonicMs()
    return GetGameTimer()
end

local function playerState(src)
    src = tonumber(src)
    if not src then return nil end
    PLAYER_STATE[src] = PLAYER_STATE[src] or {
        connectedAt = monotonicMs(),
        readyAt = 0,
        graceUntil = 0,
        reportWindowAt = 0,
        reportCount = 0,
        lastReasonAt = {}
    }
    return PLAYER_STATE[src]
end

AddEventHandler('playerConnecting', function()
    playerState(source)
end)

AddEventHandler('playerDropped', function()
    local src = tonumber(source)
    PLAYER_STATE[src] = nil
    TEMP_WHITELIST[src] = nil
    PERMISSION_CACHE[src] = nil
    TRUSTED_ADMINS[src] = nil
    SPAMLIST[src] = nil
end)

local function wateracNormalizeName(name)
    return tostring(name or ""):lower():gsub("[%s,%-%_]", "")
end

local DB_COLUMN_READY = {}
local function wateracDbName(value)
    local name = tostring(value or "Unknown")
    name = name:gsub("[%c]", " "):gsub("%s+", " "):sub(1, 96)
    if name == "" then name = "Unknown" end
    return name
end

local function wateracEnsureColumn(tableName, columnName, definition)
    tableName, columnName = tostring(tableName or ""), tostring(columnName or "")
    if tableName == "" or columnName == "" then return false end
    local key = tableName .. "." .. columnName
    if DB_COLUMN_READY[key] ~= nil then return DB_COLUMN_READY[key] end

    local p = promise.new()
    MySQL.Async.fetchAll(("SHOW COLUMNS FROM `%s` LIKE @column"):format(tableName), {
        ["@column"] = columnName
    }, function(rows)
        if rows and rows[1] then
            DB_COLUMN_READY[key] = true
            p:resolve(true)
            return
        end
        MySQL.Async.execute(("ALTER TABLE `%s` ADD COLUMN `%s` %s"):format(tableName, columnName, definition), {}, function(rowsChanged)
            DB_COLUMN_READY[key] = true
            p:resolve(true)
        end)
    end)
    return Citizen.Await(p)
end

local function wateracGrantActionGrace(target, durationMs, reason)
    target = tonumber(target)
    if not target or not GetPlayerName(target) then return false end
    durationMs = math.max(5000, math.min(tonumber(durationMs) or 30000, 600000))
    WATERAC_CHANGE_TEMP_WHHITELIST(target, true, durationMs)
    TriggerClientEvent("WATERAC:clientGrace", target, durationMs)
    local st = playerState(target)
    if st then st.graceUntil = math.max(st.graceUntil or 0, monotonicMs() + durationMs) end
    return true
end

local function WATERAC_PostConnectValidation(src, playerName)
    src = tonumber(src)
    if not src or not GetPlayerName(src) then return end

    local okBan, banData = pcall(WATERAC_INBANLIST, src)
    if okBan and banData and banData[1] then
        local reason = tostring(banData[1].REASON or "Unknown")
        local banId = tostring(banData[1].BANID or "N/A")
        print(("^%sWATERAC^0: ^1Blocked banned player ^3%s^0 | Ban ID: %s"):format(COLORS, playerName or GetPlayerName(src) or src, banId))
        DropPlayer(src, ("\n[WATERAC]\nYou are banned from this server.\nReason: %s\nBan ID: #%s"):format(reason, banId))
        return
    elseif not okBan then
        print("^1[WATERAC]^0 Ban-list lookup failed during post-connect validation; player was allowed fail-open.")
    end

    if WATERAC.Connection and WATERAC.Connection.AntiBlackListName and type(Names) == "table" then
        local normalizedName = wateracNormalizeName(playerName or GetPlayerName(src))
        for _, blocked in ipairs(Names) do
            local needle = wateracNormalizeName(blocked)
            if needle ~= "" and normalizedName:find(needle, 1, true) then
                DropPlayer(src, ("\n[WATERAC]\nYour player name contains a blocked term: %s"):format(tostring(blocked)))
                return
            end
        end
    end
end

AddEventHandler('playerJoining', function()
    local src = tonumber(source)
    if not src then return end
    SetTimeout(2500, function()
        WATERAC_PostConnectValidation(src, GetPlayerName(src))
    end)
end)

CreateThread(function()
    Wait(0)
    StartAntiCheat()
end)

local ALLOWED_REPORT_REASONS = {
    ["Anti Health Hack"] = function() return WATERAC.HealthPunishment end,
    ["Anti Armor Hack"] = function() return WATERAC.ArmorPunishment end,
    ["Anti Spectate"] = function() return WATERAC.SpectatePunishment or WATERAC.SpactatePunishment end,
    ["Anti Godmode"] = function() return WATERAC.GodPunishment end,
    ["Anti Invisible"] = function() return WATERAC.InvisiblePunishment end,
    ["Anti Tiny Ped"] = function() return WATERAC.PedFlagPunishment end,
    ["Anti Ped Changer"] = function() return WATERAC.PedChangePunishment end,
    ["Anti Free Cam"] = function() return WATERAC.CamPunishment end,
    ["Anti Teleport"] = function() return WATERAC.TeleportPunishment end,
    ["Anti Noclip"] = function() return WATERAC.NoclipPunishment end,
    ["Anti Black List Weapon"] = function() return WATERAC.WeaponPunishment end,
    ["Anti Weapon Damage Changer"] = function() return WATERAC.DamagePunishment or WATERAC.WeaponPunishment end,
    ["Anti Infinite Stamina"] = function() return WATERAC.InfinitePunishment end,
    ["Anti Night Vision"] = function() return WATERAC.VisionPunishment end,
    ["Anti Thermal Vision"] = function() return WATERAC.VisionPunishment end,
    ["Anti Black List Tasks"] = function() return WATERAC.TasksPunishment end,
    ["Anti Black List Animation"] = function() return WATERAC.AnimsPunishment end,
    ["Anti Plate Changer"] = function() return WATERAC.PlatePunishment end,
    ["Anti Black List Plate"] = function() return WATERAC.PlatePunishment end,
    ["Anti Rainbow"] = function() return WATERAC.RainbowPunishment end,
    ["Anti Speed Changer"] = function() return WATERAC.SpeedPunishment end,
    ["Anti Collected Pickup"] = function() return WATERAC.PickupPunishment end,
    ["Anti Suicide"] = function() return WATERAC.SuicidePunishment end,
    ["Anti Damage Modifier"] = function() return WATERAC.Shield.DamageModifierPunishment end,
    ["Anti Vehicle Godmode"] = function() return WATERAC.Shield.VehicleGodPunishment end,
    ["Anti Vehicle Power"] = function() return WATERAC.Shield.VehiclePowerPunishment end,
    ["Anti Menu Texture"] = function() return WATERAC.Shield.MenuTexturePunishment end,
    ["Anti Super Run"] = function() return WATERAC.Shield.SuperRunPunishment end,
    ["Anti Vehicle Speed"] = function() return WATERAC.Shield.VehicleSpeedPunishment end,
    ["Anti Executor"] = function() return WATERAC.Shield.ExecutorPunishment end,
}

local function acceptClientReport(src, requestedAction, reason, details)
    src = tonumber(src)
    if not src or src <= 0 or not GetPlayerName(src) then return end
    if WATERAC_IS_TRUSTED and WATERAC_IS_TRUSTED(src) then return end
    if type(reason) ~= "string" or type(details) ~= "string" then return end
    if #reason > 80 or #details > 1200 then return end

    local resolver = ALLOWED_REPORT_REASONS[reason]
    if not resolver then return end

    local st = playerState(src)
    local t = monotonicMs()
    if not st or st.readyAt == 0 or t < st.graceUntil then return end

    local window = cfg("ServerReportWindowMs", 10000)
    if t - st.reportWindowAt > window then
        st.reportWindowAt = t
        st.reportCount = 0
    end
    st.reportCount = st.reportCount + 1
    if st.reportCount > cfg("ServerReportLimit", 6) then
        return
    end

    local last = st.lastReasonAt[reason] or 0
    if t - last < window then return end
    st.lastReasonAt[reason] = t

    local action = tostring(resolver() or requestedAction or "WARN"):upper()
    if action ~= "WARN" and action ~= "KICK" and action ~= "BAN" then action = "WARN" end

    if reason == "Anti Teleport" and WATERAC_ISNEARADMIN(src) then return end
    WATERAC_ACTION(src, action, reason, details)
end

RegisterNetEvent("WATERAC:clientReady", function(spawnSerial, reason)
    local src = tonumber(source)
    local st = playerState(src)
    if not st then return end

    reason = tostring(reason or "unknown"):sub(1, 48)
    local connectedFor = monotonicMs() - (st.connectedAt or monotonicMs())
    local minimumMs = tonumber(cfg("MinimumClientReadyMs", 12000)) or 12000
    if connectedFor < minimumMs then
        return
    end

    st.readyAt = monotonicMs()
    SPAWNED[src] = true
    st.graceUntil = st.readyAt + cfg("PostReadyGraceMs", cfg("SpawnGraceMs", 20000))
    st.spawnSerial = tonumber(spawnSerial) or 0
    st.readyReason = reason
end)

RegisterNetEvent("WATERAC:reportDetection", function(action, reason, details)
    acceptClientReport(source, action, reason, details)
end)

RegisterNetEvent("WATERAC:BanFromClient", function(action, reason, details)
    acceptClientReport(source, action, reason, tostring(details or "legacy report"))
end)

local function verifyInjectionReport(src, resource, info)
    src = tonumber(src)
    if not src or not WATERAC.AntiInject or type(resource) ~= "string" or type(info) ~= "string" then return end
    if WATERAC_IS_TRUSTED(src) then return end
    resource = resource:sub(1, 100)
    info = info:sub(1, 300)
    if resource ~= "" and GetResourceState(resource) == "missing" then
        WATERAC_ACTION(src, WATERAC.InjectPunishment, "Anti Inject",
            ("Unknown client resource `%s`: %s"):format(resource, info))
    end
end

RegisterNetEvent("WATERAC:BanForInject", function(_, details, resource)
    verifyInjectionReport(source, resource, tostring(details or "legacy report"))
end)

RegisterNetEvent("WATERAC:AntiInject", function(resource, info)
    verifyInjectionReport(source, resource, info)
end)

RegisterNetEvent("WATERAC:checkIsAdmin")
AddEventHandler("WATERAC:checkIsAdmin", function()
    local src = tonumber(source)
    if not src then return end
    local allowed = WATERAC.AdminMenu.Enable == true and WATERAC_GETADMINS(src)
    TriggerClientEvent("WATERAC:allowToOpen", src, allowed == true)
end)

RegisterNetEvent("WATERAC:CheckIsAdmin")
AddEventHandler("WATERAC:CheckIsAdmin", function()
    local src = tonumber(source)
    if not src then return end
    local allowed = WATERAC.AdminMenu.Enable == true and WATERAC_GETADMINS(src)
    TriggerClientEvent("WATERAC:allowToOpen", src, allowed == true)
end)

local function wateracCountPlayers()
    local count = 0
    for _, _ in ipairs(GetPlayers()) do
        count = count + 1
    end
    return count
end

local function wateracSafeListCount(fn, filter)
    if type(fn) ~= "function" then return 0 end

    local ok, list = pcall(fn)
    if not ok or type(list) ~= "table" then return 0 end
    if type(filter) ~= "function" then return #list end

    local count = 0
    for _, entity in ipairs(list) do
        local okFilter, result = pcall(filter, entity)
        if okFilter and result then count = count + 1 end
    end
    return count
end

local function wateracSendDashboardStats(src, databaseStats, recentAdmins, recentBans)
    if not src or not GetPlayerName(src) then return end
    local stats = {
        players = wateracCountPlayers(),
        vehicles = wateracSafeListCount(GetAllVehicles),
        props = wateracSafeListCount(GetAllObjects),
        peds = wateracSafeListCount(GetAllPeds, function(ped)
            return DoesEntityExist(ped) and not IsPedAPlayer(ped)
        end),
        bans = 0,
        admins = 0,
        whitelist = 0,
        unban = 0,
        recentAdmins = type(recentAdmins) == "table" and recentAdmins or {},
        recentBans = type(recentBans) == "table" and recentBans or {},
    }

    if type(databaseStats) == "table" then
        stats.bans = tonumber(databaseStats.bans) or 0
        stats.admins = tonumber(databaseStats.admins) or 0
        stats.whitelist = tonumber(databaseStats.whitelist) or 0
        stats.unban = tonumber(databaseStats.unban) or 0
    end

    TriggerClientEvent("WATERAC:updateDashboardStats", src, stats)
end

RegisterNetEvent("WATERAC:getDashboardStats")
AddEventHandler("WATERAC:getDashboardStats", function()
    local src = tonumber(source)
    if not src then return end

    if not WATERAC_GETADMINS(src) then
        WATERAC_ACTION(src, WATERAC.AdminMenu.MenuPunishment, "Anti Open Admin Menu",
            "Attempt to get WATERAC dashboard stats.")
        return
    end

    MySQL.Async.fetchAll([[
        SELECT
            (SELECT COUNT(*) FROM waterac_banlist) AS bans,
            (SELECT COUNT(*) FROM waterac_admin) AS admins,
            (SELECT COUNT(*) FROM waterac_whitelist) AS whitelist,
            (SELECT COUNT(*) FROM waterac_unban) AS unban
    ]], {}, function(rows)
        local row = rows and rows[1] or {}
        MySQL.Async.fetchAll('SELECT * FROM waterac_admin ORDER BY id DESC LIMIT 5', {}, function(adminRows)
            MySQL.Async.fetchAll('SELECT * FROM waterac_banlist ORDER BY id DESC LIMIT 5', {}, function(banRows)
                wateracSendDashboardStats(src, row, adminRows or {}, banRows or {})
            end)
        end)
    end)
end)

RegisterNetEvent("WATERAC:getAllPlayerData")
AddEventHandler("WATERAC:getAllPlayerData", function()
    local source = source

    if not WATERAC_GETADMINS(source) then
        WATERAC_ACTION(source, WATERAC.AdminMenu.MenuPunishment, "Anti Open Admin Menu",
            "Try For Open Admin Menu (Not Admin)")
    else
        local PlayerList = {}
        for _, value in pairs(GetPlayers()) do
            local pid = tonumber(value)
            table.insert(PlayerList, {
                name = GetPlayerName(value),
                id   = value,
                identifier = wateracPlayerLicense(pid) or "no license yet",
                isAdmin = WATERAC_GETADMINS(pid) == true,
                isWhitelist = WATERAC_WHITELIST(pid) == true,
            })
        end
        TriggerClientEvent("WATERAC:sendAllPlayerData", source, PlayerList)
    end
end)

RegisterNetEvent("WATERAC:getPlayerData")
AddEventHandler("WATERAC:getPlayerData", function(playerId)
    local source = source
    playerId = tonumber(playerId)

    if not WATERAC_GETADMINS(source) then
        WATERAC_ACTION(source, WATERAC.AdminMenu.MenuPunishment, "Anti Open Admin Menu",
            "Try for get a player data")
    else
        if GetPlayerName(playerId) then
            local data = {
                id     = playerId,
                name   = GetPlayerName(playerId),
                health = GetEntityHealth(GetPlayerPed(playerId)),
                armour = GetPedArmour(GetPlayerPed(playerId)),
                identifier = wateracPlayerLicense(playerId) or "no license yet",
                isAdmin = WATERAC_GETADMINS(playerId) == true,
                isWhitelist = WATERAC_WHITELIST(playerId) == true,
            }
            TriggerClientEvent("WATERAC:openPlayerData", source, data)
        end
    end
end)

RegisterNetEvent("WATERAC:addPlayerAsAdmin")
AddEventHandler("WATERAC:addPlayerAsAdmin", function(playerId)
    local source = source
    playerId = tonumber(playerId)

    if not WATERAC_GETADMINS(source) then
        WATERAC_ACTION(source, WATERAC.AdminMenu.MenuPunishment, "Anti Open Admin Menu",
            "Try to set player as admin")
    else
        if GetPlayerName(playerId) then
            if not WATERAC_GETADMINS(playerId) then
                local added = WATERAC:ADDADMIN(playerId)
                if added then
                    TRUSTED_ADMINS[playerId] = true
                    invalidatePermissionCache(playerId)
                    WATERAC_CHANGE_TEMP_WHHITELIST(playerId, true, 120000)
                    TriggerClientEvent("WATERAC:clientGrace", playerId, 120000)
                    TriggerClientEvent("WATERAC:allowToOpen", playerId, true)
                end
            end
        end
    end
end)

RegisterNetEvent("WATERAC:addPlayerAsWhiteList")
AddEventHandler("WATERAC:addPlayerAsWhiteList", function(playerId)
    local source = source
    playerId = tonumber(playerId)

    if not WATERAC_GETADMINS(source) then
        WATERAC_ACTION(source, WATERAC.AdminMenu.MenuPunishment, "Anti Open Admin Menu",
            "Try to set player as admin")
    else
        if GetPlayerName(playerId) then
            if not WATERAC_WHITELIST(playerId) then
                local added = WATERAC:ADDWHITELIST(playerId)
                if added then
                    invalidatePermissionCache(playerId)
                    WATERAC_CHANGE_TEMP_WHHITELIST(playerId, true, 120000)
                    TriggerClientEvent("WATERAC:clientGrace", playerId, 120000)
                end
            end
        end
    end
end)

RegisterNetEvent("WATERAC:addPlayerUnbanAccess")
AddEventHandler("WATERAC:addPlayerUnbanAccess", function(playerId)
    local source = source
    playerId = tonumber(playerId)

    if not WATERAC_GETADMINS(source) then
        WATERAC_ACTION(source, WATERAC.AdminMenu.MenuPunishment, "Anti Open Admin Menu",
            "Try to add player unban access")
    else
        if GetPlayerName(playerId) then
            if not WATERAC_UNBANACCESS(playerId) then
                WATERAC:ADDUNBAN(playerId)
                invalidatePermissionCache(playerId)
            end
        end
    end
end)

function wateracPlayerLicense(src)
    src = tonumber(src)
    if not src then return nil end
    for _, identifier in ipairs(GetPlayerIdentifiers(src)) do
        if type(identifier) == "string" and identifier:sub(1, 8) == "license:" then
            return identifier
        end
    end
    return nil
end

RegisterNetEvent("WATERAC:getAccessOnlinePlayers")
AddEventHandler("WATERAC:getAccessOnlinePlayers", function(scope)
    local src = tonumber(source)
    scope = tostring(scope or "")
    if not src or not WATERAC_GETADMINS(src) then
        if src then
            WATERAC_ACTION(src, WATERAC.AdminMenu.MenuPunishment, "Anti Open Admin Menu",
                "Attempt to get online access picker data")
        end
        return
    end

    if scope ~= "admins" and scope ~= "whitelist" then return end

    local players = {}
    for _, value in ipairs(GetPlayers()) do
        local playerId = tonumber(value)
        if playerId and GetPlayerName(playerId) then
            table.insert(players, {
                id = playerId,
                name = GetPlayerName(playerId),
                identifier = wateracPlayerLicense(playerId) or "no license yet",
                isAdmin = WATERAC_GETADMINS(playerId) == true,
                isWhitelist = WATERAC_WHITELIST(playerId) == true
            })
        end
    end

    TriggerClientEvent("WATERAC:updateAccessOnlinePlayers", src, scope, players)
end)

local function spawnAdminVehicle(requester, data)
    local src = tonumber(requester)
    if not src or not WATERAC_GETADMINS(src) then
        if src then
            WATERAC_ACTION(src, WATERAC.AdminMenu.MenuPunishment, "Anti Spawn Vehicle",
                "Unauthorized admin vehicle spawn event")
        end
        return false
    end

    if type(data) ~= "table" or type(data.vehicleName) ~= "string" then return false end
    local vehicleName = data.vehicleName:lower():match("^[%w_%-]+$")
    if not vehicleName or #vehicleName > 64 then return false end

    local target = tonumber(data.targetId) or src
    if not target or not GetPlayerName(target) then return false end
    local ped = GetPlayerPed(target)
    if not ped or ped == 0 or not DoesEntityExist(ped) then return false end

    wateracGrantActionGrace(src, 45000, "adminVehicleSpawn")
    wateracGrantActionGrace(target, 45000, "adminVehicleSpawn")

    local model = GetHashKey(vehicleName)
    if model == 0 then return false end
    local pos = GetEntityCoords(ped)
    local vehicle = CreateVehicle(model, pos.x, pos.y, pos.z, GetEntityHeading(ped), true, false)
    if not vehicle or vehicle == 0 then return false end

    local timeout = GetGameTimer() + 5000
    while not DoesEntityExist(vehicle) and GetGameTimer() < timeout do Wait(0) end
    if not DoesEntityExist(vehicle) then return false end

    SetPedIntoVehicle(ped, vehicle, -1)
    return true
end

RegisterNetEvent("WATERAC:spawnVehicle")
AddEventHandler("WATERAC:spawnVehicle", function(data)
    spawnAdminVehicle(source, data)
end)

local WATERAC_LIST_TABLES = {
    admins = {
        tableName = "waterac_admin",
        orderBy = "id",
        columns = "`id`, `identifier`, `player_name`",
        searchable = {"identifier", "player_name", "id"},
    },
    unban = {
        tableName = "waterac_unban",
        orderBy = "id",
        columns = "`id`, `identifier`, `player_name`",
        searchable = {"identifier", "player_name", "id"},
    },
    whitelist = {
        tableName = "waterac_whitelist",
        orderBy = "id",
        columns = "`id`, `identifier`, `player_name`",
        searchable = {"identifier", "player_name", "id"},
    },
    bans = {
        tableName = "waterac_banlist",
        orderBy = "id",
        columns = "*",
        searchable = {"PLAYER_NAME", "LICENSE", "DISCORD", "STEAM", "BANID", "REASON", "IP"},
    }
}

local function wateracListRequest(data)
    data = type(data) == "table" and data or {}
    local page = math.max(1, tonumber(data.page) or 1)
    local pageSize = math.max(5, math.min(100, tonumber(data.pageSize) or 25))
    local search = tostring(data.search or ""):gsub("[%c]", " "):sub(1, 96)
    return page, pageSize, search
end

local function wateracFetchPagedList(scope, request, cb)
    local cfgList = WATERAC_LIST_TABLES[scope]
    if not cfgList then cb({}, { page = 1, pageSize = 25, total = 0, search = "" }) return end

    if scope == "admins" or scope == "unban" or scope == "whitelist" then
        wateracEnsureColumn(cfgList.tableName, "player_name", "varchar(128) NULL DEFAULT NULL AFTER `identifier`")
    elseif scope == "bans" then
        wateracEnsureColumn(cfgList.tableName, "PLAYER_NAME", "varchar(128) NULL DEFAULT NULL AFTER `id`")
    end

    local page, pageSize, search = wateracListRequest(request)
    local offset = (page - 1) * pageSize
    local params = { ["@limit"] = pageSize, ["@offset"] = offset }
    local where = ""

    if search ~= "" then
        local pieces = {}
        for index, column in ipairs(cfgList.searchable or {}) do
            local key = "@q" .. tostring(index)
            params[key] = "%" .. search .. "%"
            pieces[#pieces + 1] = ("CAST(`%s` AS CHAR) LIKE %s"):format(column, key)
        end
        if #pieces > 0 then
            where = " WHERE " .. table.concat(pieces, " OR ")
        end
    end

    local countSql = ("SELECT COUNT(*) AS total FROM `%s`%s"):format(cfgList.tableName, where)
    MySQL.Async.fetchAll(countSql, params, function(countRows)
        local total = tonumber(countRows and countRows[1] and countRows[1].total) or 0
        local maxPage = math.max(1, math.ceil(total / pageSize))
        if page > maxPage then
            page = maxPage
            offset = (page - 1) * pageSize
            params["@offset"] = offset
        end

        local sql = ("SELECT %s FROM `%s`%s ORDER BY `%s` DESC LIMIT %d OFFSET %d"):format(
            cfgList.columns, cfgList.tableName, where, cfgList.orderBy, pageSize, offset
        )

        MySQL.Async.fetchAll(sql, params, function(rows)
            cb(rows or {}, {
                page = page,
                pageSize = pageSize,
                total = total,
                search = search
            })
        end)
    end)
end

RegisterNetEvent('WATERAC:getAdminListData')
AddEventHandler('WATERAC:getAdminListData', function(request)
    local source = source
    if not WATERAC_GETADMINS(source) then
        WATERAC_ACTION(source, WATERAC.AdminMenu.MenuPunishment, "Anti Open Admin Menu",
            "Attempt to get admins data by admin menu event.")
        return
    end

    wateracFetchPagedList("admins", request, function(rows, meta)
        TriggerClientEvent("WATERAC:updateAdminData", source, rows, meta)
    end)
end)

RegisterNetEvent('WATERAC:removeSelectedAdmin')
AddEventHandler('WATERAC:removeSelectedAdmin', function(id)
    local source = source

    if not WATERAC_GETADMINS(source) then
        WATERAC_ACTION(source, WATERAC.AdminMenu.MenuPunishment, "Anti Open Admin Menu",
            "Attempt to remove admins data by admin menu event.")
    else
        MySQL.Async.execute('DELETE FROM waterac_admin WHERE id=@id', {
            ['@id'] = tonumber(id) or -1
        }, function()
            TRUSTED_ADMINS = {}
            invalidatePermissionCache()
        end)
    end
end)

RegisterNetEvent('WATERAC:getUnbanAccessData')
AddEventHandler('WATERAC:getUnbanAccessData', function(request)
    local source = source
    if not WATERAC_GETADMINS(source) then
        WATERAC_ACTION(source, WATERAC.AdminMenu.MenuPunishment, "Anti Open Admin Menu",
            "Attempt to get unban data by admin menu event.")
        return
    end

    wateracFetchPagedList("unban", request, function(rows, meta)
        TriggerClientEvent("WATERAC:updateUnbanAccess", source, rows, meta)
    end)
end)

RegisterNetEvent('WATERAC:removeUnbanAccess')
AddEventHandler('WATERAC:removeUnbanAccess', function(id)
    local source = source

    if not WATERAC_GETADMINS(source) then
        WATERAC_ACTION(source, WATERAC.AdminMenu.MenuPunishment, "Anti Open Admin Menu",
            "Attempt to remove player from unban access list.")
    else
        MySQL.Async.execute('DELETE FROM waterac_unban WHERE id=@id', {
            ['@id'] = tonumber(id) or -1
        }, function() invalidatePermissionCache() end)
    end
end)

RegisterNetEvent('WATERAC:removeWhitelistUser')
AddEventHandler('WATERAC:removeWhitelistUser', function(id)
    local source = source

    if not WATERAC_GETADMINS(source) then
        WATERAC_ACTION(source, WATERAC.AdminMenu.MenuPunishment, "Anti Open Admin Menu",
            "Attempt to remove user from whitelist by admin menu event.")
    else
        MySQL.Async.execute('DELETE FROM waterac_whitelist WHERE id=@id', {
            ['@id'] = tonumber(id) or -1
        }, function() invalidatePermissionCache() end)
    end
end)

RegisterNetEvent('WATERAC:getWhitelistData')
AddEventHandler('WATERAC:getWhitelistData', function(request)
    local source = source
    if not WATERAC_GETADMINS(source) then
        WATERAC_ACTION(source, WATERAC.AdminMenu.MenuPunishment, "Anti Open Admin Menu",
            "Attempt to get whitelist data by admin menu event.")
        return
    end

    wateracFetchPagedList("whitelist", request, function(rows, meta)
        TriggerClientEvent("WATERAC:updateWhiteList", source, rows, meta)
    end)
end)

RegisterNetEvent('WATERAC:getBanListData')
AddEventHandler('WATERAC:getBanListData', function(request)
    local source = source
    if not WATERAC_GETADMINS(source) then
        WATERAC_ACTION(source, WATERAC.AdminMenu.MenuPunishment, "Anti Open Admin Menu",
            "Attempt to get banlist data by admin menu event.")
        return
    end

    wateracFetchPagedList("bans", request, function(rows, meta)
        TriggerClientEvent("WATERAC:updateBanListData", source, rows, meta)
    end)
end)

RegisterNetEvent('WATERAC:unbanSelectedPlayer')
AddEventHandler('WATERAC:unbanSelectedPlayer', function(banID)
    local source = source

    if not WATERAC_GETADMINS(source) then
        WATERAC_ACTION(source, WATERAC.AdminMenu.MenuPunishment, "Anti Open Admin Menu",
            "Attempt to remove player from banlist by admin menu event.")
    else
        MySQL.Async.execute('DELETE FROM waterac_banlist WHERE BANID=@banid', {
            ['@banid'] = tonumber(banID) or -1
        })
    end
end)

RegisterNetEvent("WATERAC:deleteEntitys")
AddEventHandler("WATERAC:deleteEntitys", function(entityType)
    local source = source

    if entityType ~= nil then
        if WATERAC_GETADMINS(source) then
            if entityType == "vehicles" then
                for index, vehicles in ipairs(GetAllVehicles()) do
                    if DoesEntityExist(vehicles) then
                        DeleteEntity(vehicles)
                    end
                end
            elseif entityType == "peds" then
                for _, ped in ipairs(GetAllPeds()) do
                    if DoesEntityExist(ped) and not IsPedAPlayer(ped) then
                        DeleteEntity(ped)
                    end
                end
            elseif entityType == "props" then
                for index, objects in ipairs(GetAllObjects()) do
                    if DoesEntityExist(objects) then
                        DeleteEntity(objects)
                    end
                end
            end
        else
            WATERAC_ACTION(source, WATERAC.AdminMenu.MenuPunishment, "Anti Delete Entity", "Try For Delete Entitys")
        end
    end
end)

RegisterNetEvent("WATERAC:TeleportToPlayer", function(targetId)
    local src = tonumber(source)
    local target = tonumber(targetId)
    if not src or not target or not GetPlayerName(target) then return end
    if not WATERAC_GETADMINS(src) then
        WATERAC_ACTION(src, WATERAC.AdminMenu.MenuPunishment, "Anti Teleport", "Unauthorized admin teleport event")
        return
    end
    local sourcePed, targetPed = GetPlayerPed(src), GetPlayerPed(target)
    if sourcePed == 0 or targetPed == 0 then return end
    wateracGrantActionGrace(src, 90000, "adminGoto")
    wateracGrantActionGrace(target, 90000, "adminGotoTargetNear")
    local coords = GetEntityCoords(targetPed)
    SetEntityCoords(sourcePed, coords.x, coords.y, coords.z, false, false, false, false)
end)

RegisterNetEvent("WATERAC:BringPlayerToAdmin", function(targetId)
    local src = tonumber(source)
    local target = tonumber(targetId)
    if not src or not target or not GetPlayerName(target) or target == src then return end
    if not WATERAC_GETADMINS(src) then
        WATERAC_ACTION(src, WATERAC.AdminMenu.MenuPunishment, "Anti Teleport", "Unauthorized admin bring event")
        return
    end
    local sourcePed, targetPed = GetPlayerPed(src), GetPlayerPed(target)
    if sourcePed == 0 or targetPed == 0 then return end
    wateracGrantActionGrace(src, 90000, "adminBring")
    wateracGrantActionGrace(target, 120000, "adminBringTarget")
    local coords = GetEntityCoords(sourcePed)
    SetEntityCoords(targetPed, coords.x + 1.0, coords.y + 1.0, coords.z, false, false, false, false)
end)

RegisterNetEvent("WATERAC:KickPlayerByAdmin", function(targetId, reason)
    local src = tonumber(source)
    local target = tonumber(targetId)
    if not src or not target or not GetPlayerName(target) or target == src then return end
    if not WATERAC_GETADMINS(src) then
        WATERAC_ACTION(src, WATERAC.AdminMenu.MenuPunishment, "Anti Kick Players", "Unauthorized admin kick event")
        return
    end
    reason = tostring(reason or "Kicked by admin menu"):gsub("[%c]", " "):sub(1, 160)
    DropPlayer(target, ("\n[WATERAC]\nYou have been kicked by an administrator.\nReason: %s"):format(reason))
end)

RegisterNetEvent("WATERAC:GiveVehicleToPlayer", function(vehicleName, targetId)
    spawnAdminVehicle(source, { vehicleName = vehicleName, targetId = tonumber(targetId) })
end)

RegisterNetEvent("WATERAC:GetScreenShot", function(playerId)
    local src, target = tonumber(source), tonumber(playerId)
    if not src or not target or not GetPlayerName(target) then return end
    if not WATERAC_GETADMINS(src) then
        WATERAC_ACTION(src, WATERAC.AdminMenu.MenuPunishment, "Anti Get ScreenShot", "Unauthorized screenshot request")
        return
    end
    if GetResourceState("discord-screenshot") ~= "started" then return end
    local webhook = WATERAC.Webhooks and WATERAC.Webhooks.ScreenShot or ""
    if type(webhook) ~= "string" or not webhook:match("^https?://") then return end
    WATERAC_SCREENSHOT(target, "By Admin Menu", "Requested by " .. (GetPlayerName(src) or tostring(src)), "WARN")
end)

RegisterNetEvent("WATERAC:banPlayerByAdmin", function(targetId, reason)
    local src, target = tonumber(source), tonumber(targetId)
    if not src or not target or not GetPlayerName(target) then return end
    if not WATERAC_GETADMINS(src) then
        WATERAC_ACTION(src, WATERAC.AdminMenu.MenuPunishment, "Anti Ban Players", "Unauthorized admin ban event")
        return
    end
    if target == src then return end

    local adminName = GetPlayerName(src) or ("ID " .. tostring(src))
    WATERAC_BAN_PLAYER(target, reason or "Banned by WATERAC admin menu", "Admin " .. adminName .. " (" .. tostring(src) .. ")")
end)

RegisterNetEvent("WATERAC:requestSpectate", function(targetId)
    local src, target = tonumber(source), tonumber(targetId)
    if not src or not target or not GetPlayerName(target) or target == src then return end
    if not WATERAC_GETADMINS(src) then
        WATERAC_ACTION(src, WATERAC.AdminMenu.MenuPunishment, "Anti Spectate Players", "Unauthorized spectate event")
        return
    end
    local targetPed = GetPlayerPed(target)
    if not targetPed or targetPed == 0 or not DoesEntityExist(targetPed) then return end
    wateracGrantActionGrace(src, 90000, "adminSpectate")
    TriggerClientEvent("WATERAC:spectatePlayer", src, target, GetEntityCoords(targetPed))
end)

RegisterNetEvent("WATERAC:CheckJumping", function()
    local src = tonumber(source)
    if not src or not GetPlayerName(src) then return end
    local st = playerState(src)
    if not st or st.readyAt == 0 or monotonicMs() < st.graceUntil then return end
    if WATERAC_IS_TRUSTED(src) then return end
    if IsPlayerUsingSuperJump(src) then
        WATERAC_ACTION(src, WATERAC.JumpPunishment, "Anti Superjump", "Server native confirmed super jump")
    end
end)

RegisterNetEvent("WATERAC:ScreenShotFromClient", function()
    return
end)

AddEventHandler("playerDropped", function(reason)
    local src = tonumber(source)
    local name = GetPlayerName(src) or ("ID " .. tostring(src))
    reason = tostring(reason or "Unknown")
    print(("^%s[WATERAC]^0 ^1Player ^3%s ^1disconnected | ^0%s"):format(COLORS, name, reason))
    if GetPlayerName(src) then
        WATERAC_SENDLOG(src, WATERAC.Webhooks and WATERAC.Webhooks.Disconnect or "", "DISCONNECT", reason)
    end
end)

AddEventHandler("giveWeaponEvent", function(SRC, DATA)
    if WATERAC.AntiAddWeapon then
        if tonumber(SRC) ~= nil and GetPlayerName(SRC) ~= nil then
            if not WATERAC_IS_TRUSTED(SRC) then
                CancelEvent()
                WATERAC_ACTION(SRC, WATERAC.WeaponPunishment, "Anti Add Weapon", "Try for add weapon for player")
            end
        else
            WATERAC_ERROR(WATERAC.ServerConfig.Name, "giveWeaponEvent : SRC (Not Found)")
        end
    end
end)

AddEventHandler("removeWeaponEvent", function(SRC, DATA)
    if WATERAC.AntiRemoveWeapon then
        if tonumber(SRC) ~= nil and GetPlayerName(SRC) ~= nil then
            if not WATERAC_IS_TRUSTED(SRC) then
                CancelEvent()
                WATERAC_ACTION(SRC, WATERAC.WeaponPunishment, "Anti Remove Weapon", "Try for remove weapon for player")
            end
        else
            WATERAC_ERROR(WATERAC.ServerConfig.Name, "giveWeaponEvent : SRC (Not Found)")
        end
    end
end)

AddEventHandler("removeAllWeaponsEvent", function(SRC, DATA)
    if WATERAC.AntiRemoveWeapon then
        if tonumber(SRC) ~= nil and GetPlayerName(SRC) ~= nil then
            if not WATERAC_IS_TRUSTED(SRC) then
                CancelEvent()
                WATERAC_ACTION(SRC, WATERAC.WeaponPunishment, "Anti Remove All Weapon",
                    "Try for remove all weapon for player")
            end
        else
            WATERAC_ERROR(WATERAC.ServerConfig.Name, "giveWeaponEvent : SRC (Not Found)")
        end
    end
end)

RegisterNetEvent("WATERAC:AddToSpawnList", function()
    local src = tonumber(source)
    local st = playerState(src)
    if not st or st.readyAt == 0 then return end
    SPAWNED[src] = true
    st.graceUntil = math.max(st.graceUntil, monotonicMs() + cfg("RespawnGraceMs", 10000))
end)

local EVENTS = {}
do
    for i = 1, #SpamCheck do
        local eventName = SpamCheck[i].EVENT
        local maxCount = tonumber(SpamCheck[i].MAX_TIME) or 10
        RegisterNetEvent(eventName)
        AddEventHandler(eventName, function()
            local src = tonumber(source)
            if not WATERAC.AntiSpamTrigger or not src or src <= 0 then return end
            local now = os.time()
            EVENTS[src] = EVENTS[src] or {}
            local state = EVENTS[src][eventName]
            if not state or now - state.startedAt >= 10 then
                state = { count = 0, startedAt = now }
                EVENTS[src][eventName] = state
            end
            state.count = state.count + 1
            if state.count > maxCount then
                WATERAC_ACTION(src, WATERAC.TriggerPunishment, "Anti Spam Trigger",
                    ("Event `%s` fired %s times within 10 seconds"):format(eventName, state.count))
                CancelEvent()
            end
        end)
    end
end

local SERVER_CMDS = {}
if type(Commands) == "table" then
    for _, blockedCommand in ipairs(Commands) do
        local commandName = tostring(blockedCommand)
        if commandName ~= "" then
            RegisterCommand(commandName, function(src)
                src = tonumber(src)
                if WATERAC.AntiBlackListCommands and src and src > 0 then
                    WATERAC_ACTION(src, WATERAC.CMDPunishment, "Anti Black List Commands",
                        "Attempted blocked command: " .. commandName)
                end
            end, false)
        end
    end
end

local MESSAGE = {}
AddEventHandler("chatMessage", function(src, _, word)
    src = tonumber(src)
    if not src or src <= 0 or not GetPlayerName(src) then return end
    if WATERAC_IS_TRUSTED(src) then return end

    local text = tostring(word or "")
    local lower = text:lower()
    if WATERAC.AntiBlackListWord and type(Words) == "table" then
        for _, blocked in ipairs(Words) do
            local needle = tostring(blocked):lower()
            if needle ~= "" and lower:find(needle, 1, true) then
                WATERAC_ACTION(src, WATERAC.WordPunishment, "Anti Bad Word", "Blocked chat term detected")
                CancelEvent()
                return
            end
        end
    end

    if not WATERAC.AntiSpamChat then return end
    local now = os.time()
    local state = MESSAGE[src]
    if not state or now - state.startedAt >= (tonumber(WATERAC.CoolDownSec) or 3) then
        state = { count = 0, startedAt = now, acted = false }
        MESSAGE[src] = state
    end
    state.count = state.count + 1
    local maximum = tonumber(WATERAC.MaxMessage) or 10
    if state.count >= maximum and not state.acted then
        state.acted = true
        CancelEvent()
        WATERAC_ACTION(src, WATERAC.ChatPunishment, "Anti Spam Chat",
            ("Sent %s messages in %s seconds"):format(state.count, tonumber(WATERAC.CoolDownSec) or 3))
    end
end)

if type(Events) == "table" then
    for _, blockedEvent in ipairs(Events) do
        local eventName = tostring(blockedEvent)
        RegisterNetEvent(eventName)
        AddEventHandler(eventName, function()
            local src = tonumber(source)
            if not WATERAC.AntiBlackListTrigger or not src or WATERAC_IS_TRUSTED(src) then return end
            CancelEvent()
            WATERAC_ACTION(src, WATERAC.TriggerPunishment, "Anti Black List Trigger",
                "Attempted blocked event: " .. eventName)
        end)
    end
end

AddEventHandler("db:updateUser", function(data)
    local src = tonumber(source)
    if not WATERAC.AntiChangePerm or not src or WATERAC_IS_TRUSTED(src) then return end
    if type(data) ~= "table" or not data.playerName or not data.dateofbirth then
        CancelEvent()
        WATERAC_ACTION(src, WATERAC.PermPunishment, "Anti Change Perm", "Malformed db:updateUser payload")
    end
end)

local EXPLOSION = {}
AddEventHandler("explosionEvent", function(src, data)
    src = tonumber(src)
    if not src or src <= 0 or type(data) ~= "table" then
        CancelEvent()
        return
    end
    if WATERAC_IS_TRUSTED(src) then return end

    local definition = type(Explosion) == "table" and Explosion[tonumber(data.explosionType)] or nil
    if definition then
        local name = tostring(definition.NAME or data.explosionType or "Unknown")
        if definition.Log then
            WATERAC_SENDLOG(src, WATERAC.Webhooks and WATERAC.Webhooks.Explosion or "", "EXPLOSION", name)
        end
        local punishment = type(definition.Punishment) == "string" and definition.Punishment:upper() or nil
        if punishment == "WARN" or punishment == "KICK" or punishment == "BAN" then
            CancelEvent()
            WATERAC_ACTION(src, punishment, "Anti Explosion", "Blocked explosion type: " .. name)
            return
        end
    end

    if not WATERAC.AntiExplosionSpam then return end
    local key = GetPlayerToken(src, 0) or tostring(src)
    local now = os.time()
    local state = EXPLOSION[key]
    if not state or now - state.startedAt >= 10 then
        state = { count = 0, startedAt = now, acted = false }
        EXPLOSION[key] = state
    end
    state.count = state.count + 1
    if state.count >= (tonumber(WATERAC.MaxExplosion) or 10) and not state.acted then
        state.acted = true
        CancelEvent()
        WATERAC_ACTION(src, WATERAC.ExplosionSpamPunishment, "Anti Spam Explosion",
            ("Created %s explosions within 10 seconds"):format(state.count))
    end
end)

if GetResourceState("interact-sound") == "started" then
    local blockedSounds = {
        ["10000:handcuff"] = true, ["1000:Cuff"] = true, ["103232:lock"] = true,
        ["10:szajbusek"] = true, ["5:alarm"] = true, ["13232:pasysound"] = true,
        ["5000:demo"] = true,
    }
    AddEventHandler("InteractSound_SV:PlayWithinDistance", function(maxDistance, soundFile)
        local src = tonumber(source)
        if not WATERAC.AntiPlaySound or not src or WATERAC_IS_TRUSTED(src) then return end
        local key = tostring(tonumber(maxDistance) or maxDistance) .. ":" .. tostring(soundFile)
        if blockedSounds[key] then
            CancelEvent()
            WATERAC_ACTION(src, WATERAC.SoundPunishment, "Anti Play Sound", "Blocked sound payload: " .. key)
        end
    end)
end

local TAZE, FREEZE = {}, {}
AddEventHandler("weaponDamageEvent", function(src, data)
    src = tonumber(src)
    if not WATERAC.AntiTazePlayers or not src or type(data) ~= "table" or data.weaponType ~= 911657153 then return end
    if WATERAC_IS_TRUSTED(src) then return end
    local key = GetPlayerToken(src, 0) or tostring(src)
    local now = os.time()
    local state = TAZE[key]
    if not state or now - state.startedAt >= 10 then
        state = { count = 0, startedAt = now, acted = false }
        TAZE[key] = state
    end
    state.count = state.count + 1
    if state.count >= (tonumber(WATERAC.MaxTazeSpam) or 8) and not state.acted then
        state.acted = true
        CancelEvent()
        WATERAC_ACTION(src, WATERAC.TazePunishment, "Anti Spam Tazer",
            ("Tazer damage repeated %s times within 10 seconds"):format(state.count))
    end
end)

AddEventHandler("clearPedTasksEvent", function(src)
    src = tonumber(src)
    if not WATERAC.AntiClearPedTasks or not src then return end
    if WATERAC_IS_TRUSTED(src) then return end
    local key = GetPlayerToken(src, 0) or tostring(src)
    local now = os.time()
    local state = FREEZE[key]
    if not state or now - state.startedAt >= 10 then
        state = { count = 0, startedAt = now, acted = false }
        FREEZE[key] = state
    end
    state.count = state.count + 1
    if state.count >= (tonumber(WATERAC.MaxClearPedTasks) or 8) and not state.acted then
        state.acted = true
        CancelEvent()
        WATERAC_ACTION(src, WATERAC.CPTPunishment, "Anti Clear Ped Tasks",
            ("clearPedTasksEvent repeated %s times within 10 seconds"):format(state.count))
    end
end)

RegisterNetEvent("esx_ambulancejob:syncDeadBody")
AddEventHandler("esx_ambulancejob:syncDeadBody", function(ped, target)
    local src = tonumber(source)
    if not WATERAC.AntiBringAll or not src or WATERAC_IS_TRUSTED(src) then return end
    local targetId = tonumber(target)
    if targetId == -1 or (targetId and targetId ~= src and not GetPlayerName(targetId)) then
        CancelEvent()
        WATERAC_ACTION(src, WATERAC.BringAllPunishment, "Anti Bring All Players", "Invalid ambulance sync target")
    end
end)

AddEventHandler("onResourceStarting", function(RES)
    WATERAC_REFRESHCMD()
end)

AddEventHandler("onResourceStop", function(RES)
    WATERAC_REFRESHCMD()
end)

local function wateracConnectionConfig(name, fallback)
    if WATERAC and WATERAC.Connection and WATERAC.Connection[name] ~= nil then
        return WATERAC.Connection[name]
    end
    return fallback
end

local function wateracDeferralMode()
    local mode = tostring(wateracConnectionConfig("DeferralMode", "legacy") or "legacy"):lower()
    if mode == "legacy" then mode = "update" end
    if mode ~= "card" and mode ~= "update" and mode ~= "silent" then
        mode = "update"
    end
    if mode == "card" and not wateracConnectionConfig("AdaptiveCard", false) then
        mode = "update"
    end
    return mode
end

local function wateracConnectionUiEnabled()
    return wateracConnectionConfig("ShowConnectUI", true) ~= false
end

local function wateracProblemOnlyMode()
    return wateracConnectionConfig("ProblemOnlyMode", false) == true
end

local function wateracShouldShowConnectionStep(isProblem)
    if wateracConnectionUiEnabled() then
        return true
    end
    return isProblem == true and wateracConnectionConfig("ShowProblemCard", true) == true
end

local function wateracDeferralWait(multiplier)
    local ms = tonumber(wateracConnectionConfig("DeferralStepMs", 150)) or 150
    if ms < 0 then ms = 0 end
    if ms > 1000 then ms = 1000 end
    Wait(math.floor(ms * (tonumber(multiplier) or 1)))
end

local function wateracText(value, fallback, maxLen)
    local out = tostring(value or fallback or "")
    out = out:gsub("[%c]", "")
    maxLen = tonumber(maxLen) or 180
    if #out > maxLen then
        out = out:sub(1, maxLen - 3) .. "..."
    end
    return out
end

local function wateracDeferralUpdate(deferrals, message)
    if wateracDeferralMode() == "silent" then
        wateracDeferralWait()
        return true
    end
    if not deferrals or not deferrals.update then return false end
    local ok = pcall(function()
        deferrals.update(wateracText(message, "WATERAC security validation is running...", 240))
    end)
    wateracDeferralWait()
    return ok
end

local function wateracVisualDelay(multiplier)
    local ms = tonumber(wateracConnectionConfig("VisualStepMs", 420)) or 420
    if ms < 0 then ms = 0 end
    if ms > 1500 then ms = 1500 end
    Wait(math.floor(ms * (tonumber(multiplier) or 1)))
end

local function wateracProgress(step, total)
    step = tonumber(step) or 1
    total = tonumber(total) or 4
    if step < 1 then step = 1 end
    if step > total then step = total end
    local slots = 10
    local filled = math.floor((step / total) * slots + 0.5)
    if filled < 1 then filled = 1 end
    if filled > slots then filled = slots end
    return "[" .. string.rep("#", filled) .. string.rep("-", slots - filled) .. "]"
end

local function wateracConnectBrand()
    return wateracText(wateracConnectionConfig("CardTitle", "WATERAC SECURITY"), "WATERAC SECURITY", 32):upper()
end

local function wateracStatus(deferrals, step, total, title, detail, delayMultiplier)
    if not deferrals or not deferrals.update then return false end
    local brand = wateracConnectBrand()
    local msg = string.format("[%s] %s %s", brand, wateracProgress(step, total), wateracText(title, "Checking connection", 80))
    if detail and tostring(detail) ~= "" then
        msg = msg .. " | " .. wateracText(detail, "", 80)
    end
    local ok = pcall(function()
        deferrals.update(wateracText(msg, "[WATERAC] Checking connection...", 220))
    end)
    wateracVisualDelay(delayMultiplier or 1)
    return ok
end

local function wateracAdaptivePercent(step, total)
    step = tonumber(step) or 1
    total = tonumber(total) or 4
    if step < 1 then step = 1 end
    if step > total then step = total end
    local value = math.floor((step / total) * 100 + 0.5)
    if value < 0 then value = 0 end
    if value > 100 then value = 100 end
    return value
end

local WATERAC_CONNECT_STEP_LABELS = {
    [1] = "Gateway initialization",
    [2] = "Identity verification",
    [3] = "Security validation",
    [4] = "Connection result"
}

local function wateracBuildConnectCard(step, total, title, detail, accent)
    local brand = wateracConnectBrand()
    local percent = wateracAdaptivePercent(step, total)
    local safeTitle = wateracText(title, "Checking connection", 70)
    local safeDetail = wateracText(detail, "Please wait", 120)
    local color = wateracText(accent, "Accent", 16)

    local body = {
        {
            type = "Container",
            style = "emphasis",
            items = {
                {
                    type = "TextBlock",
                    text = brand,
                    weight = "Bolder",
                    size = "Large",
                    color = "Attention",
                    horizontalAlignment = "Center",
                    wrap = true
                },
                {
                    type = "TextBlock",
                    text = "Protected connection screening",
                    isSubtle = true,
                    spacing = "None",
                    horizontalAlignment = "Center",
                    wrap = true
                }
            }
        },
        {
            type = "TextBlock",
            text = safeTitle,
            weight = "Bolder",
            size = "Medium",
            color = color,
            horizontalAlignment = "Center",
            wrap = true,
            spacing = "Medium"
        },
        {
            type = "TextBlock",
            text = safeDetail,
            isSubtle = true,
            horizontalAlignment = "Center",
            wrap = true,
            spacing = "Small"
        },
        {
            type = "TextBlock",
            text = "Progress " .. tostring(percent) .. "%  " .. wateracProgress(step, total),
            weight = "Bolder",
            horizontalAlignment = "Center",
            wrap = true,
            spacing = "Medium"
        },
        {
            type = "TextBlock",
            text = "Security pipeline",
            weight = "Bolder",
            color = "Accent",
            spacing = "Medium",
            wrap = true
        }
    }

    for index = 1, total do
        local prefix = index < step and "DONE" or (index == step and "LIVE" or "WAIT")
        local rowColor = index < step and "Good" or (index == step and color or "Default")
        body[#body + 1] = {
            type = "TextBlock",
            text = string.format("[%s] %s", prefix, wateracText(WATERAC_CONNECT_STEP_LABELS[index] or ("Step " .. tostring(index)), "Step", 48)),
            color = rowColor,
            wrap = true,
            spacing = index == 1 and "Small" or "None"
        }
    end

    body[#body + 1] = {
        type = "TextBlock",
        text = "Please keep this screen open while the connection is being validated.",
        isSubtle = true,
        wrap = true,
        spacing = "Medium"
    }

    return {
        ["$schema"] = "http://adaptivecards.io/schemas/adaptive-card.json",
        type = "AdaptiveCard",
        version = "1.0",
        body = body
    }
end

local function wateracPresentCard(deferrals, step, total, title, detail, accent)
    if wateracDeferralMode() ~= "card" then
        return wateracStatus(deferrals, step, total, title, detail, 1)
    end
    if not deferrals or not deferrals.presentCard then
        return wateracStatus(deferrals, step, total, title, detail, 1)
    end

    wateracDeferralWait()

    local card = wateracBuildConnectCard(step, total, title, detail, accent)
    local encoded = nil
    local okJson = pcall(function()
        encoded = json.encode(card)
    end)
    if not okJson or not encoded or encoded == "" then
        return wateracStatus(deferrals, step, total, title, detail, 1)
    end

    local ok = pcall(function()
        deferrals.presentCard(encoded)
    end)

    wateracDeferralWait()
    if not ok then
        print("^3[WATERAC]^0 presentCard failed at Lua level; falling back to deferrals.update.")
        return wateracStatus(deferrals, step, total, title, detail, 1)
    end

    local hold = tonumber(wateracConnectionConfig("PresentCardHoldMs", 1600)) or 1600
    if hold < 0 then hold = 0 end
    if hold > 5000 then hold = 5000 end
    if hold > 0 then Wait(math.floor(hold)) end
    return true
end

AddEventHandler("playerConnecting", function(playerName, setKickReason, deferrals)
    local src = tonumber(source)
    if not src then return end
    playerState(src)

    if connectionCfg("UseDeferrals", true) ~= true then
        return
    end

    local name = wateracText(playerName or GetPlayerName(src) or ("ID " .. tostring(src)), "Player", 64)
    print(("^%sWATERAC^0: ^2Player ^3%s ^2Connecting ...^0"):format(COLORS, name))

    local hasDeferral = deferrals and deferrals.defer and deferrals.update and deferrals.done
    if not hasDeferral then
        return
    end

    deferrals.defer()
    Wait(0)

    local function showStatus(step, total, title, detail, delayMultiplier, accent, isProblem)
        if not wateracShouldShowConnectionStep(isProblem == true) then
            wateracDeferralWait(delayMultiplier or 1)
            return true
        end

        if wateracDeferralMode() == "card" then
            return wateracPresentCard(deferrals, step, total, title, detail, accent or "Attention")
        end

        return wateracStatus(deferrals, step, total, title, detail, delayMultiplier or 1)
    end

    local startDelay = tonumber(wateracConnectionConfig("DeferralDelayMs", 0)) or 0
    if startDelay < 0 then startDelay = 0 end
    if startDelay > 10000 then startDelay = 10000 end
    if startDelay > 0 then Wait(math.floor(startDelay)) end

    showStatus(1, 4, "Initializing secure gateway", "Protected by WATERAC", 1, "Attention")
    showStatus(2, 4, "Verifying player identity", name, 1, "Accent")

    local function finish(message)
        if message and message ~= "" then
            pcall(function() deferrals.done(message) end)
        else
            pcall(function() deferrals.done() end)
        end
    end

    showStatus(3, 4, "Checking ban database", "Please wait", 0.8, "Accent")
    local okBan, banData = pcall(WATERAC_INBANLIST, src)
    if okBan and banData and banData[1] then
        local reason = wateracText(banData[1].REASON, "Unknown", 160)
        local banId = wateracText(banData[1].BANID, "N/A", 48)
        print(("^%sWATERAC^0: ^1Blocked banned player ^3%s^0 | Ban ID: %s"):format(COLORS, name, banId))
        pcall(WATERAC_SENDLOG, src, WATERAC.Webhooks and WATERAC.Webhooks.Connect or "", "TFJ", banId, reason)
        showStatus(4, 4, "Connection blocked", "Ban ID #" .. banId, 1, "Attention", true)
        Wait(600)
        finish(("\n[WATERAC]\nYou are banned from this server.\nReason: %s\nBan ID: #%s"):format(reason, banId))
        return
    elseif not okBan then
        print("^3[WATERAC]^0 Ban-list lookup failed during connection; allowing player fail-open.")
    end

    if WATERAC.Connection and WATERAC.Connection.AntiBlackListName and type(Names) == "table" then
        local normalizedName = wateracNormalizeName(playerName or name)
        for _, blocked in ipairs(Names) do
            local needle = wateracNormalizeName(blocked)
            if needle ~= "" and normalizedName:find(needle, 1, true) then
                print(("^%sWATERAC^0: ^1Player ^3%s ^3Try For Join ^0| ^3Black List Word in name: ^3%s^0"):format(COLORS, name, tostring(blocked)))
                pcall(WATERAC_SENDLOG, src, WATERAC.Webhooks and WATERAC.Webhooks.Connect or "", "BLN", "Black List Name", "Found " .. tostring(blocked) .. " in player name")
                showStatus(4, 4, "Connection blocked", "Invalid player name", 1, "Attention", true)
                Wait(600)
                finish(("\n[WATERAC]\nYour player name contains a blocked term: %s"):format(tostring(blocked)))
                return
            end
        end
    end

    local endpoint = tostring(GetPlayerEndpoint(src) or "")
    local localEndpoint = endpoint == "" or endpoint == "127.0.0.1" or endpoint:find("192.168.", 1, true) == 1 or endpoint:find("10.", 1, true) == 1 or endpoint:find("172.16.", 1, true) == 1
    local function allow(statusDetail)
        if not wateracProblemOnlyMode() then
            showStatus(4, 4, "Connection accepted", statusDetail or "Welcome to the server", 1, "Good")
        else
            wateracDeferralWait(0.5)
        end
        pcall(WATERAC_SENDLOG, src, WATERAC.Webhooks and WATERAC.Webhooks.Connect or "", "CONNECT")
        local hold = tonumber(wateracConnectionConfig("ConnectHoldMs", 1800)) or 1800
        if hold < 0 then hold = 0 end
        if hold > 5000 then hold = 5000 end
        if hold > 0 then Wait(math.floor(hold)) end
        finish()
    end

    if WATERAC.Connection and WATERAC.Connection.AntiVPN and not localEndpoint then
        showStatus(3, 4, "Checking network reputation", "VPN/proxy scan", 1, "Accent")
        local finished = false
        PerformHttpRequest("http://ip-api.com/json/" .. endpoint .. "?fields=status,message,proxy,hosting,isp,country,city", function(statusCode, body)
            if finished then return end
            finished = true
            if statusCode ~= 200 or not body or body == "" then
                print("^3[WATERAC]^0 VPN lookup unavailable; allowing player fail-open.")
                allow("VPN lookup unavailable")
                return
            end
            local ok, data = pcall(json.decode, body)
            if not ok or type(data) ~= "table" or data.status == "fail" then
                print("^3[WATERAC]^0 Invalid VPN lookup response; allowing player fail-open.")
                allow("VPN lookup invalid")
                return
            end
            if data.proxy == true or data.hosting == true then
                local isp = wateracText(data.isp, "Unknown", 80)
                local country = wateracText(data.country, "Unknown", 60)
                local city = wateracText(data.city, "Unknown", 60)
                print(("^%sWATERAC^0: ^1Player ^3%s ^3Try For Join ^0| ^3VPN/Hosting ^3 ISP: %s / Country: %s / City: %s^0"):format(COLORS, name, isp, country, city))
                pcall(WATERAC_SENDLOG, src, WATERAC.Webhooks and WATERAC.Webhooks.Connect or "", "VPN")
                showStatus(4, 4, "Connection blocked", "VPN/proxy is not allowed", 1, "Attention", true)
                Wait(600)
                finish(("\n[WATERAC]\nVPN/hosting connections are not allowed.\nISP: %s\nCountry: %s\nCity: %s"):format(isp, country, city))
                return
            end
            allow("Network reputation passed")
        end, "GET")

        CreateThread(function()
            Wait(8000)
            if not finished then
                finished = true
                print("^3[WATERAC]^0 VPN lookup timed out; allowing player fail-open.")
                allow("VPN lookup timed out")
            end
        end)
        return
    end

    allow("Security checks passed")
end)

local SV_VEHICLES, SV_PEDS, SV_OBJECT = {}, {}, {}
local ENTITY_LISTS = { [1] = Peds, [2] = Vehicle, [3] = Objects }
local ENTITY_NAMES = { [1] = "Ped", [2] = "Vehicle", [3] = "Object" }
local ENTITY_BLACKLIST_FLAGS = {
    [1] = function() return WATERAC.AntiBlackListPed end,
    [2] = function() return WATERAC.AntiBlackListVehicle end,
    [3] = function() return WATERAC.AntiBlackListObject or WATERAC.AntiBlackListBuilding end,
}
local ENTITY_SPAM_FLAGS = {
    [1] = function() return WATERAC.AntiSpamPed end,
    [2] = function() return WATERAC.AntiSpamVehicle end,
    [3] = function() return WATERAC.AntiSpamObject end,
}
local ENTITY_SPAM_TABLES = { [1] = SV_PEDS, [2] = SV_VEHICLES, [3] = SV_OBJECT }

local function modelInList(model, list)
    if type(list) ~= "table" then return false end
    for _, value in ipairs(list) do
        if model == GetHashKey(value) then return true end
    end
    return false
end

local function getEntitiesByType(entityType)
    if entityType == 1 then return GetAllPeds() end
    if entityType == 2 then return GetAllVehicles() end
    if entityType == 3 then return GetAllObjects() end
    return {}
end

local function WATERAC_InspectCreatedEntity(entity)
    if not runtimeCfg("EntityCreatedMonitor", false) then return end
    if not entity or entity == 0 then return end

    local delay = tonumber(runtimeCfg("EntityCreatedDelayMs", 750)) or 750
    if delay < 0 then delay = 0 end
    if delay > 5000 then delay = 5000 end

    SetTimeout(delay, function()
        if not runtimeCfg("EntityCreatedMonitor", false) then return end
        if not DoesEntityExist(entity) then return end

        local owner = tonumber(NetworkGetFirstEntityOwner(entity))
        if not owner or owner <= 0 or not GetPlayerName(owner) then return end

        local entityType = GetEntityType(entity)
        if not ENTITY_NAMES[entityType] then return end

        local population = GetEntityPopulationType(entity)
        if population ~= 0 and population ~= 7 then return end
        if WATERAC_IS_TRUSTED(owner) then return end

        local model = GetEntityModel(entity)
        local kind = ENTITY_NAMES[entityType]
        if ENTITY_BLACKLIST_FLAGS[entityType]() and modelInList(model, ENTITY_LISTS[entityType]) then
            if DoesEntityExist(entity) then DeleteEntity(entity) end
            WATERAC_ACTION(owner, WATERAC.EntityPunishment, "Anti Spawn " .. kind,
                ("Blocked %s model: %s"):format(kind:lower(), tostring(model)))
            return
        end

        if not ENTITY_SPAM_FLAGS[entityType]() then return end
        local key = GetPlayerToken(owner, 0) or tostring(owner)
        local bucket = ENTITY_SPAM_TABLES[entityType]
        local now = os.time()
        local state = bucket[key]
        if not state or now - state.startedAt >= 10 then
            state = { count = 0, startedAt = now, acted = false }
            bucket[key] = state
        end
        state.count = state.count + 1

        local maximum = tonumber(WATERAC["Max" .. kind]) or 10
        if state.count < maximum or state.acted then return end
        state.acted = true

        if DoesEntityExist(entity) then DeleteEntity(entity) end
        WATERAC_ACTION(owner, WATERAC.SpamPunishment, "Anti Spam " .. kind,
            ("Created %s entities within 10 seconds"):format(state.count))
    end)
end

AddEventHandler("entityCreated", function(entity)
    WATERAC_InspectCreatedEntity(entity)
end)

function StartAntiCheat()
    print("^5[WaterAC]^0 Discord: https://discord.gg/qjXy8Sdh3A")
    local resources = {
        "configs/water-config.lua", "tables/water-event.lua", "tables/water-explosions.lua",
        "tables/water-name.lua", "tables/water-object.lua", "tables/water-peds.lua",
        "tables/water-plate.lua", "tables/water-vehicle.lua", "tables/water-weapon.lua",
        "tables/water-words.lua", "tables/water-task.lua", "tables/water-anim.lua",
        "tables/water-emoji.lua"
    }

    local missing = {}
    for _, resource in ipairs(resources) do
        if LoadResourceFile(GetCurrentResourceName(), resource) then
            print("^" .. COLORS .. "[WATERAC]^0: ^2" .. resource .. " LOADED !^0")
        else
            missing[#missing + 1] = resource
        end
    end

    if #missing > 0 then
        print("^" .. COLORS .. "[WATERAC]^0: ^1 Some Files Of WATERAC Not Found! Please Replace or Repair Them^0")
        print("^1[WATERAC]^0 Missing required files: " .. table.concat(missing, ", "))
        return false
    end

    print("^" .. COLORS .. "")
    print([[
    8888888888 8888888 8888888b.  8888888888        d8888  .d8888b.
    888          888   888   Y88b 888              d88888 d88P  Y88b
    888          888   888    888 888             d88P888 888    888
    8888888      888   888   d88P 8888888        d88P 888 888
    888          888   8888888P"  888           d88P  888 888
    888          888   888 T88b   888          d88P   888 888    888
    888          888   888  T88b  888         d8888888888 Y88b  d88P
    888        8888888 888   T88b 8888888888 d88P     888  "Y8888P"
                    ]])

    local configuredPort = tostring(WATERAC.ServerConfig.Port or "auto")
    local actualPort = GetConvar("netPort", configuredPort)
    local artifact = GetConvar("version", "unknown build")

    print("^3═════════════════════════════════════════════════════════════════════════════════")
    print("^3═════════════════════════════════════════════════════════════════════════════════")
    print("^" .. COLORS .. "[WATERAC]^0: ^3Server Build : " .. tostring(artifact))
    print("^" .. COLORS .. "[WATERAC]^0: ^2Version " .. tostring(WATERAC.Version) .. " started successfully on port " .. tostring(actualPort) .. ".^0")

    local webhook = WATERAC.Webhooks and WATERAC.Webhooks.Ban or ""
    if type(webhook) == "string" and webhook:match("^https?://") then
        PerformHttpRequest(webhook, function() end, "POST", json.encode({
            username = "WATERAC",
            embeds = {{
                title = "WATERAC started",
                description = ("Version: %s\nServer: %s\nPort: %s\nBuild: %s"):format(
                    tostring(WATERAC.Version), tostring(WATERAC.ServerConfig.Name), tostring(actualPort), tostring(artifact)),
                color = 16733440
            }}
        }), { ["Content-Type"] = "application/json" })
    end

    return true
end

function WATERAC_ISNEARADMIN(SRC)
    local src = tonumber(SRC)
    if not src then return false end
    local myPed = GetPlayerPed(src)
    if not myPed or myPed == 0 or not DoesEntityExist(myPed) then return false end
    local myPos = GetEntityCoords(myPed)
    for _, value in ipairs(GetPlayers()) do
        local other = tonumber(value)
        if other and other ~= src and WATERAC_GETADMINS(other) then
            local adminPed = GetPlayerPed(other)
            if adminPed and adminPed ~= 0 and DoesEntityExist(adminPed) then
                local adminPos = GetEntityCoords(adminPed)
                if #(myPos - adminPos) < 30.0 then return true end
            end
        end
    end
    return false
end

local PERMISSION_TABLES = {
    whitelist = "waterac_whitelist",
    admin = "waterac_admin",
    unban = "waterac_unban"
}

local function permissionIdentifiers(src)
    local result, seen = {}, {}
    for _, identifier in ipairs(GetPlayerIdentifiers(src)) do
        if identifier and identifier ~= "" and not seen[identifier] then
            seen[identifier] = true
            result[#result + 1] = identifier
        end
        if identifier and identifier:sub(1, 8) == "discord:" then
            local legacy = identifier:sub(9)
            if legacy ~= "" and not seen[legacy] then
                seen[legacy] = true
                result[#result + 1] = legacy
            end
        end
    end
    return result
end

local function databasePermission(src, kind)
    src = tonumber(src)
    local tableName = PERMISSION_TABLES[kind]
    if not src or not tableName or not GetPlayerName(src) then return false end

    PERMISSION_CACHE[src] = PERMISSION_CACHE[src] or {}
    local cached = PERMISSION_CACHE[src][kind]
    local t = monotonicMs()
    if cached and cached.expiresAt > t then return cached.value end

    local identifiers = permissionIdentifiers(src)
    if #identifiers == 0 then return false end

    local placeholders, params = {}, {}
    for index, identifier in ipairs(identifiers) do
        local key = "@id" .. index
        placeholders[#placeholders + 1] = key
        params[key] = identifier
    end

    local p = promise.new()
    MySQL.Async.fetchAll(("SELECT id FROM %s WHERE identifier IN (%s) LIMIT 1"):format(tableName, table.concat(placeholders, ",")), params,
        function(rows)
            local value = rows ~= nil and rows[1] ~= nil
            PERMISSION_CACHE[src][kind] = { value = value, expiresAt = monotonicMs() + 15000 }
            p:resolve(value)
        end)
    return Citizen.Await(p)
end

local function acePermission(src, permission)
    if not permission or permission == "" then return false end
    return IsPlayerAceAllowed(tostring(src), permission) == true
end

function WATERAC_WHITELIST(SRC)
    local src = tonumber(SRC)
    if not src then return false end
    if WATERAC.ACE and WATERAC.ACE.Enable == true then
        return acePermission(src, WATERAC.ACE.Whitelist)
    end
    return databasePermission(src, "whitelist")
end

function WATERAC_GETADMINS(SRC)
    local src = tonumber(SRC)
    if not src then return false end
    if WATERAC.ACE and WATERAC.ACE.Enable == true then
        return acePermission(src, WATERAC.ACE.Admin)
    end
    return databasePermission(src, "admin")
end

function WATERAC_UNBANACCESS(SRC)
    local src = tonumber(SRC)
    if not src then return false end
    if WATERAC.ACE and WATERAC.ACE.Enable == true then
        return acePermission(src, WATERAC.ACE.Unban)
    end
    return databasePermission(src, "unban")
end

function WATERAC_IS_TRUSTED(SRC)
    local src = tonumber(SRC)
    if not src then return false end
    if TRUSTED_ADMINS[src] == true then return true end
    if WATERAC_CHECK_TEMP_WHITELIST(src) then return true end
    if WATERAC_WHITELIST(src) then return true end
    if WATERAC_GETADMINS(src) then return true end
    return false
end

invalidatePermissionCache = function(src)
    if src then
        PERMISSION_CACHE[tonumber(src)] = nil
    else
        PERMISSION_CACHE = {}
    end
end

function WATERAC_ERROR(SERVER_NAME, ERROR_MESSAGE)
    local message = tostring(ERROR_MESSAGE or "Unknown WATERAC error")
    print(("^1[WATERAC ERROR]^0 %s"):format(message))

    local webhook = WATERAC.Webhooks and WATERAC.Webhooks.Error or ""
    if type(webhook) ~= "string" or not webhook:match("^https?://") then return end

    PerformHttpRequest(webhook, function() end, "POST", json.encode({
        username = "WATERAC",
        embeds = {{
            title = "WATERAC warning",
            description = ("Server: %s\nError: `%s`"):format(tostring(SERVER_NAME or "Unknown"), message:sub(1, 1500)),
            color = 16753920
        }}
    }), { ["Content-Type"] = "application/json" })
end

function WATERAC_BAN(SRC, REASON)
    local src = tonumber(SRC)
    local reason = type(REASON) == "string" and REASON:sub(1, 1000) or nil
    if not src or not reason or not GetPlayerName(src) then
        WATERAC_ERROR(WATERAC.ServerConfig.Name, "WATERAC_BAN received an invalid source or reason")
        return false
    end

    local identifiers = {
        steam = "__NONE__", discord = "__NONE__", license = "__NONE__",
        live = "__NONE__", xbl = "__NONE__"
    }
    for _, value in ipairs(GetPlayerIdentifiers(src)) do
        local kind, identifier = value:match("^([^:]+):(.+)$")
        if kind == "discord" then identifiers.discord = identifier
        elseif kind and identifiers[kind] then identifiers[kind] = value end
    end

    local tokens = {}
    local tokenCount = tonumber(GetNumPlayerTokens(src)) or 0
    for index = 0, tokenCount - 1 do
        local token = GetPlayerToken(src, index)
        if type(token) == "string" and token ~= "" then tokens[#tokens + 1] = token end
    end

    local banId = os.time() * 1000 + math.random(0, 999)
    local playerName = wateracDbName(GetPlayerName(src))
    local hasNameColumn = wateracEnsureColumn("waterac_banlist", "PLAYER_NAME", "varchar(128) NULL DEFAULT NULL AFTER `id`")
    local p = promise.new()

    local params = {
        ["@steam"] = identifiers.steam, ["@discord"] = identifiers.discord,
        ["@license"] = identifiers.license, ["@live"] = identifiers.live,
        ["@xbl"] = identifiers.xbl, ["@ip"] = GetPlayerEndpoint(src) or "__NONE__",
        ["@tokens"] = json.encode(tokens), ["@banid"] = banId, ["@reason"] = reason,
        ["@player_name"] = playerName
    }

    if hasNameColumn then
        MySQL.Async.execute([[INSERT INTO waterac_banlist
            (PLAYER_NAME, STEAM, DISCORD, LICENSE, LIVE, XBL, IP, TOKENS, BANID, REASON)
            VALUES (@player_name, @steam, @discord, @license, @live, @xbl, @ip, @tokens, @banid, @reason)]], params, function(rowsChanged)
            p:resolve((tonumber(rowsChanged) or 0) > 0)
        end)
    else
        MySQL.Async.execute([[INSERT INTO waterac_banlist
            (STEAM, DISCORD, LICENSE, LIVE, XBL, IP, TOKENS, BANID, REASON)
            VALUES (@steam, @discord, @license, @live, @xbl, @ip, @tokens, @banid, @reason)]], params, function(rowsChanged)
            p:resolve((tonumber(rowsChanged) or 0) > 0)
        end)
    end

    local inserted = Citizen.Await(p)
    return inserted and banId or false
end

local function wateracCleanBanReason(value, fallback)
    local text = tostring(value or fallback or "Banned by WATERAC")
    text = text:gsub("[%c]", " "):gsub("%s+", " "):sub(1, 240)
    if text == "" then text = fallback or "Banned by WATERAC" end
    return text
end

function WATERAC_BAN_PLAYER(targetId, reason, issuer)
    local target = tonumber(targetId)
    if not target or target <= 0 or not GetPlayerName(target) then
        return false, "invalid_player"
    end

    local finalReason = wateracCleanBanReason(reason, "Banned by WATERAC")
    local finalIssuer = wateracCleanBanReason(issuer or GetInvokingResource() or "server", "server")
    local playerName = GetPlayerName(target) or ("ID " .. tostring(target))
    local details = "Issued by " .. finalIssuer

    if WATERAC.ScreenShot and WATERAC.ScreenShot.Enable
        and GetResourceState("discord-screenshot") == "started"
        and WATERAC.Webhooks and type(WATERAC.Webhooks.ScreenShot) == "string"
        and WATERAC.Webhooks.ScreenShot:match("^https?://") then
        WATERAC_SCREENSHOT(target, finalReason, details, "BAN")
    end

    WATERAC_SENDLOG(target, WATERAC.Webhooks and WATERAC.Webhooks.Ban or "", "BAN", finalReason, details)
    WATERAC_MESSAGE(target, "BAN", playerName, finalReason)

    local banId = WATERAC_BAN(target, finalReason)
    local fireEmoji = Emoji and Emoji.Fire or "💧"

    if banId then
        print(("^1[WATERAC]^0 Banned ^3%s^0 | %s | By: %s | Ban ID: %s"):format(playerName, finalReason, finalIssuer, tostring(banId)))
        DropPlayer(target, ("\n[%s WATERAC %s]\n%s\nReason: %s\nBan ID: #%s"):format(fireEmoji, fireEmoji,
            WATERAC.Message and WATERAC.Message.Ban or "You have been banned.", finalReason, tostring(banId)))
        return true, banId
    end

    WATERAC_ERROR(WATERAC.ServerConfig.Name, "External/admin ban could not be persisted; player was kicked instead")
    DropPlayer(target, ("\n[%s WATERAC %s]\n%s\nReason: %s"):format(fireEmoji, fireEmoji,
        WATERAC.Message and WATERAC.Message.Kick or "You have been kicked.", finalReason))
    return false, "db_failed"
end

function BanPlayer(targetId, reason, issuer)
    return WATERAC_BAN_PLAYER(targetId, reason, issuer)
end

RegisterCommand("wateracban", function(src, args)
    args = args or {}
    local executor = tonumber(src) or 0
    if executor > 0 and not WATERAC_GETADMINS(executor) then
        WATERAC_ACTION(executor, WATERAC.AdminMenu.MenuPunishment, "Anti Ban Players", "Unauthorized wateracban command")
        return
    end

    local target = tonumber(args and args[1])
    if not target or not GetPlayerName(target) then
        print("^1[WATERAC]^0 Usage: wateracban [server_id] [reason]")
        return
    end

    table.remove(args, 1)
    local reason = table.concat(args or {}, " ")
    if reason == "" then reason = "Banned by WATERAC command" end

    local issuer = executor > 0 and ("Admin " .. (GetPlayerName(executor) or tostring(executor)) .. " (" .. tostring(executor) .. ")") or "server console"
    WATERAC_BAN_PLAYER(target, reason, issuer)
end, false)

RegisterCommand("wateracunban", function(src, args)
    args = args or {}
    local executor = tonumber(src) or 0
    if executor > 0 and not WATERAC_GETADMINS(executor) then
        WATERAC_ACTION(executor, WATERAC.AdminMenu.MenuPunishment, "Anti Unban", "Unauthorized wateracunban command")
        return
    end

    local banId = tonumber(args and args[1])
    if not banId then
        print("^1[WATERAC]^0 Usage: wateracunban [ban_id]")
        return
    end

    local issuer = executor > 0 and ("Admin " .. (GetPlayerName(executor) or tostring(executor)) .. " (" .. tostring(executor) .. ")") or "server console"
    local ok, result = WATERAC_UNBAN_PLAYER(banId, issuer)
    if not ok then
        print(("^1[WATERAC]^0 Unban failed for Ban ID %s | %s"):format(tostring(banId), tostring(result)))
    end
end, false)

function WATERAC:UNBAN(BanID)
    local p = promise.new()
    if tonumber(BanID) then
        MySQL.Async.execute('DELETE FROM waterac_banlist WHERE BANID=@BANID', {
            ['@BANID'] = tonumber(BanID)
        }, function(rowsChanged)
            if rowsChanged > 0 then
                p:resolve(true)
            else
                p:resolve(false)
            end
        end)
    else
        p:resolve(false)
    end
    return Citizen.Await(p)
end

function WATERAC_UNBAN_PLAYER(banId, issuer)
    local id = tonumber(banId)
    if not id then
        return false, "invalid_ban_id"
    end

    local ok = WATERAC:UNBAN(id)
    if ok then
        local who = tostring(issuer or GetInvokingResource() or "server"):gsub("[%c]", " "):sub(1, 120)
        print(("^2[WATERAC]^0 Unbanned Ban ID ^3%s^0 | By: %s"):format(tostring(id), who))
        return true, id
    end

    return false, "not_found"
end

function UnbanPlayer(banId, issuer)
    return WATERAC_UNBAN_PLAYER(banId, issuer)
end

local ACCESS_TABLE_ALLOWLIST = {
    waterac_admin = true,
    waterac_whitelist = true,
    waterac_unban = true
}

local function addAccessIdentifier(playerId, tableName)
    local p = promise.new()
    playerId = tonumber(playerId)
    if not playerId or not ACCESS_TABLE_ALLOWLIST[tableName] or not GetPlayerName(playerId) then
        p:resolve(false)
        return Citizen.Await(p)
    end

    local license
    for _, identifier in ipairs(GetPlayerIdentifiers(playerId)) do
        if identifier:sub(1, 8) == "license:" then
            license = identifier
            break
        end
    end
    if not license then
        p:resolve(false)
        return Citizen.Await(p)
    end

    local playerName = wateracDbName(GetPlayerName(playerId))
    local hasNameColumn = wateracEnsureColumn(tableName, "player_name", "varchar(128) NULL DEFAULT NULL AFTER `identifier`")

    MySQL.Async.fetchScalar(("SELECT id FROM `%s` WHERE identifier=@identifier LIMIT 1"):format(tableName), {
        ["@identifier"] = license
    }, function(existing)
        if existing then
            if hasNameColumn then
                MySQL.Async.execute(("UPDATE `%s` SET player_name=@player_name WHERE identifier=@identifier"):format(tableName), {
                    ["@identifier"] = license,
                    ["@player_name"] = playerName
                }, function()
                    invalidatePermissionCache(playerId)
                    p:resolve(true)
                end)
            else
                invalidatePermissionCache(playerId)
                p:resolve(true)
            end
            return
        end

        if hasNameColumn then
            MySQL.Async.execute(("INSERT INTO `%s` (`identifier`, `player_name`) VALUES (@identifier, @player_name)"):format(tableName), {
                ["@identifier"] = license,
                ["@player_name"] = playerName
            }, function(rowsChanged)
                invalidatePermissionCache(playerId)
                p:resolve((tonumber(rowsChanged) or 0) > 0)
            end)
        else
            MySQL.Async.execute(("INSERT INTO `%s` (`identifier`) VALUES (@identifier)"):format(tableName), {
                ["@identifier"] = license
            }, function(rowsChanged)
                invalidatePermissionCache(playerId)
                p:resolve((tonumber(rowsChanged) or 0) > 0)
            end)
        end
    end)
    return Citizen.Await(p)
end

function WATERAC:ADDADMIN(Player_ID)
    return addAccessIdentifier(Player_ID, "waterac_admin")
end

function WATERAC:ADDWHITELIST(Player_ID)
    return addAccessIdentifier(Player_ID, "waterac_whitelist")
end

function WATERAC:ADDUNBAN(Player_ID)
    return addAccessIdentifier(Player_ID, "waterac_unban")
end

function WATERAC_INBANLIST(SRC)
    local p = promise.new()
    local src = tonumber(SRC)
    if not src then
        p:resolve(false)
        return Citizen.Await(p)
    end

    local identifiers = {
        steam = "__NO_STEAM__", discord = "__NO_DISCORD__", license = "__NO_LICENSE__",
        live = "__NO_LIVE__", xbl = "__NO_XBL__"
    }
    for _, value in ipairs(GetPlayerIdentifiers(src)) do
        local kind, identifier = value:match("^([^:]+):(.+)$")
        if kind == "discord" then
            identifiers.discord = identifier
        elseif kind and identifiers[kind] then
            identifiers[kind] = value
        end
    end

    local token = GetPlayerToken(src, 0)
    local tokenPattern = type(token) == "string" and token ~= "" and ("%%" .. token .. "%%") or "%__NO_TOKEN__%"
    MySQL.Async.fetchAll([[SELECT * FROM waterac_banlist
        WHERE STEAM = @steam OR DISCORD = @discord OR LICENSE = @license
           OR LIVE = @live OR XBL = @xbl OR IP = @ip OR TOKENS LIKE @token
        ORDER BY id DESC LIMIT 1]], {
        ["@steam"] = identifiers.steam,
        ["@discord"] = identifiers.discord,
        ["@license"] = identifiers.license,
        ["@live"] = identifiers.live,
        ["@xbl"] = identifiers.xbl,
        ["@ip"] = GetPlayerEndpoint(src) or "__NO_IP__",
        ["@token"] = tokenPattern,
    }, function(result)
        p:resolve(result and #result > 0 and result or false)
    end)

    return Citizen.Await(p)
end

function WATERAC_ACTION(SRC, ACTION, REASON, DETAILS)
    local src = tonumber(SRC)
    local action = tostring(ACTION or "WARN"):upper()
    local reason = tostring(REASON or "Unknown detection")
    local details = tostring(DETAILS or "No details")

    if not src or src <= 0 or not GetPlayerName(src) then return false end
    if action ~= "WARN" and action ~= "KICK" and action ~= "BAN" then action = "WARN" end
    if WATERAC_IS_TRUSTED(src) then return false end
    if WATERAC_IS_SPAMLIST(src, action, reason, details) then return false end
    WATERAC_ADD_SPAMLIST(src, action, reason, details)

    if WATERAC.ScreenShot and WATERAC.ScreenShot.Enable
        and GetResourceState("discord-screenshot") == "started"
        and WATERAC.Webhooks and type(WATERAC.Webhooks.ScreenShot) == "string"
        and WATERAC.Webhooks.ScreenShot:match("^https?://") then
        WATERAC_SCREENSHOT(src, reason, details, action)
    end

    local playerName = GetPlayerName(src) or ("ID " .. src)
    WATERAC_SENDLOG(src, WATERAC.Webhooks and WATERAC.Webhooks.Ban or "", action, reason, details)
    WATERAC_MESSAGE(src, action, playerName, reason)

    if action == "WARN" then
        print(("^3[WATERAC]^0 Warning for ^3%s^0 | %s"):format(playerName, reason))
        return true
    end

    local fireEmoji = Emoji and Emoji.Fire or "💧"
    if action == "BAN" then
        local banId = WATERAC_BAN(src, reason)
        if banId then
            print(("^1[WATERAC]^0 Banned ^3%s^0 | %s | Ban ID: %s"):format(playerName, reason, banId))
            DropPlayer(src, ("\n[%s WATERAC %s]\n%s\nReason: %s\nBan ID: #%s"):format(fireEmoji, fireEmoji,
                WATERAC.Message and WATERAC.Message.Ban or "You have been banned.", reason, banId))
        else
            WATERAC_ERROR(WATERAC.ServerConfig.Name, "Ban record could not be persisted; player was kicked instead")
            DropPlayer(src, ("\n[%s WATERAC %s]\n%s\nReason: %s"):format(fireEmoji, fireEmoji,
                WATERAC.Message and WATERAC.Message.Kick or "You have been kicked.", reason))
        end
        return true
    end

    print(("^1[WATERAC]^0 Kicked ^3%s^0 | %s"):format(playerName, reason))
    DropPlayer(src, ("\n[%s WATERAC %s]\n%s\nReason: %s"):format(fireEmoji, fireEmoji,
        WATERAC.Message and WATERAC.Message.Kick or "You have been kicked.", reason))
    return true
end

function WATERAC_MESSAGE(SRC, TYPE, NAME, REASON)
    local settings = WATERAC.ChatSettings or {}
    if not settings.Enable then return end
    local src = tonumber(SRC)
    local kind = tostring(TYPE or "WARN"):upper()
    local name = tostring(NAME or "Unknown"):gsub("[%c]", ""):sub(1, 80)
    local reason = tostring(REASON or "Unknown"):gsub("[%c]", " "):sub(1, 240)
    local icon = kind == "BAN" and (Emoji and Emoji.Ban or "⛔")
        or kind == "KICK" and (Emoji and Emoji.Kick or "👢")
        or (Emoji and Emoji.Warn or "⚠️")
    local payload = {
        color = kind == "WARN" and {255, 170, 0} or {255, 70, 70},
        multiline = true,
        args = { "WATERAC", ("%s %s | %s (%s): %s"):format(icon, kind, name, tostring(src or "?"), reason) }
    }

    if kind == "WARN" and settings.PrivateWarn then
        for _, playerId in ipairs(GetPlayers()) do
            if WATERAC_GETADMINS(playerId) then TriggerClientEvent("chat:addMessage", playerId, payload) end
        end
    else
        TriggerClientEvent("chat:addMessage", -1, payload)
    end
end

local function validWebhook(url)
    return type(url) == "string" and url:match("^https?://") ~= nil and not url:find("YOUR_WEBHOOK", 1, true)
end

local function limited(value, length)
    value = tostring(value or "Not Found")
    if #value > length then return value:sub(1, length - 3) .. "..." end
    return value
end

local function getIdentitySummary(src)
    local ids = { steam = "Not Found", discord = "Not Found", license = "Not Found", live = "Not Found", xbl = "Not Found" }
    for _, identifier in ipairs(GetPlayerIdentifiers(src)) do
        local kind = identifier:match("^([^:]+):")
        if kind == "steam" then ids.steam = identifier
        elseif kind == "discord" then ids.discord = "<@" .. identifier:sub(9) .. ">"
        elseif kind == "license" then ids.license = identifier
        elseif kind == "live" then ids.live = identifier
        elseif kind == "xbl" then ids.xbl = identifier end
    end
    return ids
end

function WATERAC_SENDLOG(SRC, URL, TYPE, REASON, DETAILS)
    local src = tonumber(SRC)
    if not src or not GetPlayerName(src) or not validWebhook(URL) then return false end

    local kind = tostring(TYPE or "INFO"):upper()
    local colors = { BAN = 16711680, KICK = 16744192, WARN = 16763904, CONNECT = 5763719, DISCONNECT = 9807270, EXPLOSION = 16724787 }
    local ids = getIdentitySummary(src)
    local ped = GetPlayerPed(src)
    local coordsText = "Unavailable"
    if ped and ped ~= 0 and DoesEntityExist(ped) then
        local c = GetEntityCoords(ped)
        coordsText = ("%.2f, %.2f, %.2f"):format(c.x, c.y, c.z)
    end
    local endpoint = GetPlayerEndpoint(src) or "Not Found"
    if WATERAC.Connection and WATERAC.Connection.HideIP then endpoint = "Hidden by owner" end

    local description = table.concat({
        ("**Player:** %s (`%s`)"):format(limited(GetPlayerName(src), 120), src),
        ("**Type:** %s"):format(limited(kind, 40)),
        ("**Reason:** %s"):format(limited(REASON, 700)),
        ("**Details:** %s"):format(limited(DETAILS, 1200)),
        ("**License:** `%s`"):format(limited(ids.license, 150)),
        ("**Discord:** %s"):format(limited(ids.discord, 150)),
        ("**Steam:** `%s`"):format(limited(ids.steam, 150)),
        ("**Endpoint:** `%s`"):format(limited(endpoint, 100)),
        ("**Coords:** `%s`"):format(coordsText),
        ("**Ping:** `%sms`"):format(GetPlayerPing(src) or 0),
    }, "\n")

    PerformHttpRequest(URL, function(status)
        if status and status >= 400 then
            print(("^3[WATERAC]^0 Discord webhook returned HTTP %s"):format(status))
        end
    end, "POST", json.encode({
        username = "WATERAC Security",
        embeds = {{
            title = "WATERAC • " .. limited(kind, 60),
            description = description,
            color = colors[kind] or 16744448,
            footer = { text = ("WATERAC %s • %s"):format(tostring(WATERAC.Version), os.date("!%Y-%m-%d %H:%M:%S UTC")) }
        }}
    }), { ["Content-Type"] = "application/json" })
    return true
end

function WATERAC_REFRESHCMD()
    SERVER_CMDS = {}
    for _, command in ipairs(GetRegisteredCommands() or {}) do
        if type(command) == "table" and type(command.name) == "string" then
            SERVER_CMDS[command.name] = true
        end
    end
    return SERVER_CMDS
end

function WATERAC_ISPLAYERLOAD(source)
    local SRC = tonumber(source)
    local PED = GetPlayerPed(SRC)
    local STATUS = false
    if SRC ~= nil then
        if DoesEntityExist(PED) then
            if SPAWNED[SRC] ~= nil then
                STATUS = true
            else
                STATUS = false
            end
        else
            STATUS = false
        end
    else
        STATUS = false
    end
    return STATUS
end

Citizen.CreateThread(function()
    while true do
        Citizen.Wait(60000)
        for index in pairs(SPAMLIST) do
            SPAMLIST[index] = nil
        end
        Citizen.Wait(0)
    end
end)

function WATERAC_ADD_SPAMLIST(SRC, ACTION, REASON, DETAILS)
    local src = tonumber(SRC)
    if not src then return end
    SPAMLIST[src] = SPAMLIST[src] or {}
    local key = table.concat({ tostring(ACTION), tostring(REASON), tostring(DETAILS) }, "|")
    SPAMLIST[src][key] = monotonicMs() + 10000
end

function WATERAC_IS_SPAMLIST(SRC, ACTION, REASON, DETAILS)
    local src = tonumber(SRC)
    if not src or not SPAMLIST[src] then return false end
    local key = table.concat({ tostring(ACTION), tostring(REASON), tostring(DETAILS) }, "|")
    local expires = SPAMLIST[src][key]
    if not expires then return false end
    if monotonicMs() >= expires then
        SPAMLIST[src][key] = nil
        return false
    end
    return true
end

function WATERAC_SCREENSHOT(SRC, REASON, DETAILS, ACTION)
    local src = tonumber(SRC)
    local webhook = WATERAC.Webhooks and WATERAC.Webhooks.ScreenShot or ""
    if not src or not GetPlayerName(src) or not validWebhook(webhook) then return false end
    if GetResourceState("discord-screenshot") ~= "started" then return false end

    local colors = { WARN = 16763904, KICK = 16744192, BAN = 16711680 }
    local ids = getIdentitySummary(src)
    local options = {
        encoding = (WATERAC.ScreenShot and WATERAC.ScreenShot.Format) or "jpg",
        quality = math.max(0.1, math.min(tonumber(WATERAC.ScreenShot and WATERAC.ScreenShot.Quality) or 0.75, 1.0))
    }
    local payload = {
        username = "WATERAC Security",
        embeds = {{
            title = "WATERAC • Screenshot",
            color = colors[tostring(ACTION or "WARN"):upper()] or colors.WARN,
            description = table.concat({
                ("**Player:** %s (`%s`)"):format(limited(GetPlayerName(src), 120), src),
                ("**Reason:** %s"):format(limited(REASON, 700)),
                ("**Details:** %s"):format(limited(DETAILS, 1200)),
                ("**License:** `%s`"):format(limited(ids.license, 150)),
                ("**Discord:** %s"):format(limited(ids.discord, 150))
            }, "\n"),
            footer = { text = ("WATERAC %s • %s"):format(tostring(WATERAC.Version), os.date("!%Y-%m-%d %H:%M:%S UTC")) }
        }}
    }

    local ok, err = pcall(function()
        exports["discord-screenshot"]:requestCustomClientScreenshotUploadToDiscord(src, webhook, options, payload)
    end)
    if not ok then
        print(("^3[WATERAC]^0 Screenshot request failed: %s"):format(tostring(err)))
        return false
    end
    return true
end

function WATERAC_CHANGE_TEMP_WHHITELIST(SRC, STATUS, DURATION_MS)
    local src = tonumber(SRC)
    if not src then return false end
    if STATUS == true then
        local duration = math.max(1000, math.min(tonumber(DURATION_MS) or 15000, 600000))
        TEMP_WHITELIST[src] = monotonicMs() + duration
        return true
    end
    TEMP_WHITELIST[src] = nil
    return true
end

function WATERAC_CHANGE_TEMP_WHITELIST(SRC, STATUS, DURATION_MS)
    return WATERAC_CHANGE_TEMP_WHHITELIST(SRC, STATUS, DURATION_MS)
end

function WATERAC_CHECK_TEMP_WHITELIST(SRC)
    local src = tonumber(SRC)
    if not src then return false end
    local expires = TEMP_WHITELIST[src]
    if not expires then return false end
    if monotonicMs() >= expires then
        TEMP_WHITELIST[src] = nil
        return false
    end
    return true
end

RegisterNetEvent("WATERAC:adminState", function(enabled, durationMs)
    local src = tonumber(source)
    if not src then return end
    if not WATERAC_GETADMINS(src) then
        WATERAC_ACTION(src, WATERAC.AdminMenu.MenuPunishment, "Anti Open Admin Menu",
            "Unauthorized admin exemption request")
        return
    end
    if enabled == true then
        wateracGrantActionGrace(src, durationMs, "adminMode")
    else
        WATERAC_CHANGE_TEMP_WHHITELIST(src, false, 0)
    end
end)

RegisterCommand('funban', function(source, args)
    local BAN_ID = args[1]

    if source == 0 then
        local unbaned = WATERAC:UNBAN(BAN_ID)

        if unbaned then
            print("^" .. COLORS .. "[WATERAC]^0: You unbanned ^2" .. tostring(BAN_ID) .. "^0 !")
        else
            print("^" .. COLORS .. "[WATERAC]^0: ^1 unban failed !^0")
        end
    else
        if WATERAC_UNBANACCESS(source) then
            local unbaned = WATERAC:UNBAN(BAN_ID)

            if unbaned then
                TriggerClientEvent("chatMessage", source, "[WATERAC]", { 255, 0, 0 }, "You unbanned ^2" .. tostring(BAN_ID) ..
                    "^0 !")
            else
                TriggerClientEvent("chatMessage", source, "[WATERAC]", { 255, 0, 0 }, "Your unbanned failed !")
            end
        else
            TriggerClientEvent("chatMessage", source, "[WATERAC]", { 255, 0, 0 },
                "You don't have access for unban players !")
        end
    end
end)

RegisterCommand('unban', function(source, args)
    local BAN_ID = args[1]
    if source == 0 then
        local unbaned = WATERAC:UNBAN(BAN_ID)
        if unbaned then
            print("^" .. COLORS .. "[WATERAC]^0: You unbanned ^2" .. tostring(BAN_ID) .. "^0 !")
        else
            print("^" .. COLORS .. "[WATERAC]^0: ^1 unban failed !^0")
        end
    elseif WATERAC_UNBANACCESS(source) then
        local unbaned = WATERAC:UNBAN(BAN_ID)
        if unbaned then
            TriggerClientEvent("chatMessage", source, "[WATERAC]", { 255, 0, 0 }, "You unbanned ^2" .. tostring(BAN_ID) .. "^0 !")
        else
            TriggerClientEvent("chatMessage", source, "[WATERAC]", { 255, 0, 0 }, "Your unban failed !")
        end
    else
        TriggerClientEvent("chatMessage", source, "[WATERAC]", { 255, 0, 0 }, "You don't have access for unban players !")
    end
end)

RegisterCommand('addadmin', function(source, args)
    local PLAYER_ID = tonumber(args[1])

    if source == 0 then
        if PLAYER_ID and GetPlayerName(PLAYER_ID) then
            local addedAdmin = WATERAC:ADDADMIN(PLAYER_ID)

            if addedAdmin then
                TRUSTED_ADMINS[PLAYER_ID] = true
                invalidatePermissionCache(PLAYER_ID)
                WATERAC_CHANGE_TEMP_WHHITELIST(PLAYER_ID, true, 120000)
                print("^" ..
                    COLORS ..
                    "[WATERAC]^0: You added ^2" .. GetPlayerName(PLAYER_ID) .. "(" .. PLAYER_ID .. ")^0 to admin list^0 !")
                TriggerClientEvent("WATERAC:clientGrace", PLAYER_ID, 120000)
                TriggerClientEvent("WATERAC:allowToOpen", PLAYER_ID, true)
            else
                print("^" .. COLORS .. "[WATERAC]^0: ^1 add admin failed !^0")
            end
        else
            print("^" .. COLORS .. "[WATERAC]^0: ^1 This player isn't online !^0")
        end
    end
end)

RegisterCommand('addwhitelist', function(source, args)
    local PLAYER_ID = tonumber(args[1])

    if source == 0 then
        if PLAYER_ID and GetPlayerName(PLAYER_ID) then
            local addedAdmin = WATERAC:ADDWHITELIST(PLAYER_ID)

            if addedAdmin then
                invalidatePermissionCache(PLAYER_ID)
                WATERAC_CHANGE_TEMP_WHHITELIST(PLAYER_ID, true, 120000)
                TriggerClientEvent("WATERAC:clientGrace", PLAYER_ID, 120000)
                print("^" ..
                    COLORS ..
                    "[WATERAC]^0: You added ^2" .. GetPlayerName(PLAYER_ID) .. "(" .. PLAYER_ID .. ")^0 to whitelist^0 !")
            else
                print("^" .. COLORS .. "[WATERAC]^0: ^1 failed to add access !^0")
            end
        else
            print("^" .. COLORS .. "[WATERAC]^0: ^1 This player isn't online !^0")
        end
    end
end)

RegisterCommand('addunban', function(source, args)
    local PLAYER_ID = tonumber(args[1])

    if source == 0 then
        if PLAYER_ID and GetPlayerName(PLAYER_ID) then
            local addedAdmin = WATERAC:ADDUNBAN(PLAYER_ID)

            if addedAdmin then
                print("^" ..
                    COLORS ..
                    "[WATERAC]^0: You added ^2" ..
                    GetPlayerName(PLAYER_ID) .. "(" .. PLAYER_ID .. ")^0 to unban access^0 !")
            else
                print("^" .. COLORS .. "[WATERAC]^0: ^1 failed to add access !^0")
            end
        else
            print("^" .. COLORS .. "[WATERAC]^0: ^1 This player isn't online !^0")
        end
    end
end)
