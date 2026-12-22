-- WaterAC by AmirALiZzZ (github.com/AmirALiZzZ) | based on FIREAC (c) Amirreza Jaberi | AGPL-3.0
local S = WATERAC.Shield

RegisterNetEvent("WATERAC:syncProtection", function(key, value)
    WATERAC[key] = value
end)

RegisterNetEvent("WATERAC:protections", function(list)
    SendNUIMessage({ action = "protections", list = list })
end)

RegisterNUICallback("getProtections", function(_, cb)
    TriggerServerEvent("WATERAC:getProtections")
    cb("ok")
end)

RegisterNUICallback("setProtection", function(data, cb)
    TriggerServerEvent("WATERAC:setProtection", data.key, data.value)
    cb("ok")
end)

AddEventHandler("onClientResourceStop", function(resource)
    if resource ~= GetCurrentResourceName() then
        TriggerServerEvent("WATERAC:resourceStopped", resource)
    end
end)

CreateThread(function()
    while not NetworkIsSessionStarted() do Wait(500) end
    TriggerServerEvent("WATERAC:requestSync")
    while true do
        TriggerServerEvent("WATERAC:heartbeat")
        Wait(S.HeartbeatSeconds * 1000)
    end
end)

CreateThread(function()
    while true do
        Wait(5000)
        local player, ped = PlayerId(), PlayerPedId()
        if WATERAC.AntiDamageModifier then
            local modifier = math.max(GetPlayerWeaponDamageModifier(player), GetPlayerMeleeWeaponDamageModifier(player))
            if modifier > S.MaxDamageModifier then
                WATERAC_ACTION(S.DamageModifierPunishment, "Anti Damage Modifier", "Modifier " .. modifier)
            end
        end
        local vehicle = GetVehiclePedIsIn(ped, false)
        if vehicle ~= 0 and GetPedInVehicleSeat(vehicle, -1) == ped then
            if WATERAC.AntiVehicleGodmode and not GetEntityCanBeDamaged(vehicle) then
                WATERAC_ACTION(S.VehicleGodPunishment, "Anti Vehicle Godmode", "Vehicle cannot be damaged")
            end
            if WATERAC.AntiVehiclePower and GetVehicleCheatPowerIncrease(vehicle) > S.MaxVehiclePower then
                WATERAC_ACTION(S.VehiclePowerPunishment, "Anti Vehicle Power", "Power multiplier too high")
            end
        end
        if WATERAC.AntiSuperRun and vehicle == 0 and IsPedRunning(ped) and not IsPedFalling(ped)
            and not IsPedRagdoll(ped) and GetEntitySpeed(ped) > S.MaxRunSpeed then
            WATERAC_ACTION(S.SuperRunPunishment, "Anti Super Run", "Running too fast")
        end
        if WATERAC.AntiVehicleSpeed and vehicle ~= 0 and not IsPedInFlyingVehicle(ped)
            and GetEntitySpeed(vehicle) * 3.6 > S.MaxVehicleSpeedKmh then
            WATERAC_ACTION(S.VehicleSpeedPunishment, "Anti Vehicle Speed", "Vehicle too fast")
        end
        if WATERAC.AntiMenuTextures then
            for _, dictionary in ipairs(S.MenuTextures) do
                if HasStreamedTextureDictLoaded(dictionary) then
                    WATERAC_ACTION(S.MenuTexturePunishment, "Anti Menu Texture", "Menu texture " .. dictionary)
                end
            end
        end
    end
end)
