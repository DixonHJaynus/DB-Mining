-- DB-Mining: client side
-- Handles prompts, mining spots and their props, blips, the pickaxe prop, animation and the skill check UI.

local equipped = false
local pickaxeObj = nil
local currentDurability = Config.Durability.Max
local busy = false
local waitingStart = false
local pendingLi = nil
local pendingSi = nil
local pendingToken = 0
local skillResult = nil
local prompt = nil
local promptVisible = false
local lastPromptText = ''
local blips = {}
local depletedSpots = {}   -- [li][si] = GetGameTimer() value when the spot comes back
local spotProps = {}       -- [li][si] = prop entity, false if the model failed, nil if none

local function Notify(msg)
    if msg and msg ~= '' then
        TriggerEvent('vorp:TipRight', msg, 4000)
    end
end

RegisterNetEvent('DB-Mining:client:notify', Notify)

-- =========================================================
-- Helpers
-- =========================================================
local function loadDict(dict)
    RequestAnimDict(dict)
    local t = GetGameTimer()
    while not HasAnimDictLoaded(dict) do
        if GetGameTimer() - t > 5000 then return false end
        Wait(10)
    end
    return true
end

local function loadModel(model)
    RequestModel(model)
    local t = GetGameTimer()
    while not HasModelLoaded(model) do
        if GetGameTimer() - t > 5000 then return false end
        Wait(10)
    end
    return true
end

local function disableControls()
    for _, c in ipairs(Config.DisabledControls) do
        DisableControlAction(0, c, true)
    end
end

local function promptText()
    if Config.Durability.Enabled then
        return ('Mine (Durability %d/%d)'):format(currentDurability, Config.Durability.Max)
    end
    return 'Mine'
end

local function refreshPromptText()
    if not prompt then return end
    local text = promptText()
    if text ~= lastPromptText then
        PromptSetText(prompt, CreateVarString(10, 'LITERAL_STRING', text))
        lastPromptText = text
    end
end

local function setPromptVisible(v)
    if not prompt or promptVisible == v then return end
    PromptSetEnabled(prompt, v)
    PromptSetVisible(prompt, v)
    promptVisible = v
end

-- =========================================================
-- Mining spots: depletion state and props
-- =========================================================
local function isSpotDepleted(li, si)
    local spots = depletedSpots[li]
    local expiry = spots and spots[si]
    if not expiry then return false end
    if GetGameTimer() >= expiry then
        spots[si] = nil
        return false
    end
    return true
end

local function setSpotDepleted(li, si, remaining)
    depletedSpots[li] = depletedSpots[li] or {}
    depletedSpots[li][si] = GetGameTimer() + remaining
end

RegisterNetEvent('DB-Mining:client:spotDepleted', function(li, si, remaining)
    setSpotDepleted(li, si, remaining)
end)

RegisterNetEvent('DB-Mining:client:syncSpots', function(list)
    for _, e in ipairs(list or {}) do
        setSpotDepleted(e.li, e.si, e.remaining)
    end
end)

local function spawnSpotProp(loc, offset)
    local model = GetHashKey(loc.spotProp)
    if not loadModel(model) then return false end
    local obj = CreateObject(model, offset.x, offset.y, offset.z, false, false, false)
    PlaceObjectOnGroundProperly(obj)
    FreezeEntityPosition(obj, true)
    SetModelAsNoLongerNeeded(model)
    return obj
end

-- Keeps one prop per available spot and removes props for depleted spots.
CreateThread(function()
    while true do
        for li, loc in ipairs(Config.Locations) do
            spotProps[li] = spotProps[li] or {}
            for si, offset in ipairs(loc.spots) do
                local existing = spotProps[li][si]
                if isSpotDepleted(li, si) then
                    if existing and DoesEntityExist(existing) then
                        DeleteEntity(existing)
                    end
                    spotProps[li][si] = nil
                elseif existing == nil then
                    spotProps[li][si] = spawnSpotProp(loc, offset)
                end
            end
        end
        Wait(1000)
    end
end)

CreateThread(function()
    Wait(2000)
    TriggerServerEvent('DB-Mining:server:requestSpots')
end)

-- =========================================================
-- Pickaxe prop
-- =========================================================
local function equipPickaxe()
    local ped = PlayerPedId()
    TriggerServerEvent('DB-Mining:server:lantern', true)
    local model = GetHashKey(Config.PickaxeProp)
    if not loadModel(model) then
        Notify('Pickaxe model failed to load.')
        return
    end
    pickaxeObj = CreateObject(model, 0.0, 0.0, 0.0, true, true, false)
    local bone = GetEntityBoneIndexByName(ped, Config.PickaxeBone)
    local p, r = Config.PickaxeOffset.pos, Config.PickaxeOffset.rot
    AttachEntityToEntity(pickaxeObj, ped, bone,
        p.x, p.y, p.z, r.x, r.y, r.z,
        false, false, false, false, 2, true)
    SetModelAsNoLongerNeeded(model)
    equipped = true
end

local function unequipPickaxe()
    if pickaxeObj and DoesEntityExist(pickaxeObj) then
        DeleteEntity(pickaxeObj)
    end
    pickaxeObj = nil
    equipped = false
    TriggerServerEvent('DB-Mining:server:lantern', false)
end

RegisterNetEvent('DB-Mining:client:toggle', function(durability)
    if durability then
        currentDurability = durability
        refreshPromptText()
    end
    if busy then return end
    if equipped then
        unequipPickaxe()
        Notify('You put your pickaxe away.')
    else
        equipPickaxe()
        Notify('You equipped your pickaxe.')
    end
end)

RegisterNetEvent('DB-Mining:client:unequip', function()
    unequipPickaxe()
end)

RegisterNetEvent('DB-Mining:client:durability', function(durability)
    currentDurability = durability
    refreshPromptText()
end)

-- =========================================================
-- Skill check (NUI)
-- =========================================================
RegisterNUICallback('result', function(data, cb)
    skillResult = data.success == true
    SetNuiFocus(false, false)
    cb('ok')
end)

local function runSkillChecks(diff, count)
    skillResult = nil
    SetNuiFocus(true, false)
    SendNUIMessage({ action = 'start', stages = count, speed = diff.speed, zone = diff.zone })

    local timeout = GetGameTimer() + 60000
    while skillResult == nil and GetGameTimer() < timeout do
        Wait(50)
    end

    SetNuiFocus(false, false)
    SendNUIMessage({ action = 'hide' })
    return skillResult == true
end

-- =========================================================
-- Mining sequence
-- =========================================================
local function finishBusy()
    busy = false
    waitingStart = false
end

local function performMining(li, duration)
    CreateThread(function()
        local loc = Config.Locations[li]
        local ped = PlayerPedId()
        local anim = Config.Anim

        if loadDict(anim.dict) then
            TaskPlayAnim(ped, anim.dict, anim.name, 8.0, -8.0, -1, 1, 0, false, false, false)
        end

        local stop = GetGameTimer() + duration
        local aborted = false
        while GetGameTimer() < stop do
            if IsEntityDead(ped) then
                aborted = true
                break
            end
            disableControls()
            Wait(0)
        end

        if aborted then
            ClearPedTasks(ped)
            finishBusy()
            TriggerServerEvent('DB-Mining:server:cancel')
            return
        end

        local diff = Config.Difficulty[loc.difficulty] or Config.Difficulty.medium
        local passed = runSkillChecks(diff, loc.skillChecks or Config.DefaultSkillChecks)

        ClearPedTasks(ped)
        finishBusy()
        TriggerServerEvent('DB-Mining:server:finish', passed)
    end)
end

RegisterNetEvent('DB-Mining:client:startResult', function(ok, msg, durability, duration)
    if not waitingStart then return end
    waitingStart = false

    if durability then
        currentDurability = durability
        refreshPromptText()
    end

    if not ok then
        busy = false
        Notify(msg)
        return
    end

    performMining(pendingLi, duration)
end)

local function startMining(li, si)
    busy = true
    waitingStart = true
    pendingLi = li
    pendingSi = si
    pendingToken = pendingToken + 1
    local token = pendingToken

    TriggerServerEvent('DB-Mining:server:start', li, si)

    -- guard against a lost server response
    CreateThread(function()
        Wait(5000)
        if waitingStart and pendingToken == token then
            finishBusy()
        end
    end)
end

-- =========================================================
-- Blips
-- =========================================================
-- Style is the look-set passed to BlipAddForCoords (BLIP_STYLE_PICKUP).
-- The sprite is the icon, set afterwards with SetBlipSprite.
local BLIP_STYLE = 1664425300

local function resolveSprite(sprite)
    if type(sprite) == 'string' then
        return GetHashKey(sprite)
    end
    return sprite
end

CreateThread(function()
    for _, loc in ipairs(Config.Locations) do
        if loc.showBlip then
            local blip = BlipAddForCoords(BLIP_STYLE, loc.coords.x, loc.coords.y, loc.coords.z)
            SetBlipSprite(blip, resolveSprite(loc.blipSprite), true)
            BlipAddModifier(blip, GetHashKey(loc.blipColor))
            Citizen.InvokeNative(0x9CB1A1623062F402, blip,   -- set blip name
                CreateVarString(10, 'LITERAL_STRING', loc.name))
            blips[#blips + 1] = blip
        end
    end
end)

-- =========================================================
-- Prompt + proximity loop
-- =========================================================
CreateThread(function()
    prompt = PromptRegisterBegin()
    PromptSetControlAction(prompt, Config.InteractKey)
    PromptSetText(prompt, CreateVarString(10, 'LITERAL_STRING', promptText()))
    PromptSetEnabled(prompt, false)
    PromptSetVisible(prompt, false)
    PromptSetStandardMode(prompt, true)
    PromptRegisterEnd(prompt)
    lastPromptText = promptText()

    while true do
        local sleep = 1000
        local ped = PlayerPedId()
        local pos = GetEntityCoords(ped)
        local nearLi, nearSi, nearDist = nil, nil, 9999.0

        for li, loc in ipairs(Config.Locations) do
            for si, offset in ipairs(loc.spots) do
                if not isSpotDepleted(li, si) then
                    local d = #(pos - offset)
                    if d <= (loc.actionDistance or 2.0) and d < nearDist then
                        nearLi, nearSi, nearDist = li, si, d
                    end
                end
            end
        end

        if nearLi and equipped and not busy then
            sleep = 0
            setPromptVisible(true)
            refreshPromptText()
            if PromptHasStandardModeCompleted(prompt) then
                startMining(nearLi, nearSi)
            end
        else
            setPromptVisible(false)
        end

        Wait(sleep)
    end
end)

-- =========================================================
-- Cleanup
-- =========================================================
AddEventHandler('onResourceStop', function(res)
    if res ~= GetCurrentResourceName() then return end
    unequipPickaxe()
    for _, b in ipairs(blips) do
        RemoveBlip(b)
    end
    for _, spots in pairs(spotProps) do
        for _, e in pairs(spots) do
            if e and DoesEntityExist(e) then
                DeleteEntity(e)
            end
        end
    end
    if prompt then PromptDelete(prompt) end
end)
