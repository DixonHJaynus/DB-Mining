-- DB-Mining: server side
-- All game-state decisions happen here: pickaxe check, job, distance, cooldown,
-- spot depletion, durability, rewards and logging. The client only drives the animation and skill check.

local VorpCore = {}
TriggerEvent('getCore', function(core) VorpCore = core end)

local sessions = {}     -- [source] = { li, si, startedAt, minTime }
local lastStart = {}    -- [source] = GetGameTimer() of last accepted start
local depleted = {}     -- [li][si] = GetGameTimer() value when the spot comes back

-- =========================================================
-- Adapter: every VORP inventory call lives here.
-- If your vorp_inventory version differs, change these functions only.
-- =========================================================
local Adapter = {}

function Adapter.GetPickaxe(src)
    local item = exports.vorp_inventory:getItemByName(src, Config.PickaxeItem)
    if not item or item == false then return nil end
    return item
end

-- Supports both the callback and the boolean-return forms of canCarryItem.
function Adapter.CanCarry(src, item, amount, cb)
    local result = exports.vorp_inventory:canCarryItem(src, item, amount, function(can)
        cb(can == true)
    end)
    if type(result) == 'boolean' then
        cb(result)
    end
end

function Adapter.AddItem(src, item, amount, metadata)
    exports.vorp_inventory:addItem(src, item, amount, metadata or {})
end

function Adapter.RemoveItemById(src, id)
    exports.vorp_inventory:subItemById(src, id)
end

-- Durability lives in item metadata. Replace the pickaxe stack with one carrying the new value.
function Adapter.SetDurability(src, item, newDurability)
    Adapter.RemoveItemById(src, item.id)
    Adapter.AddItem(src, Config.PickaxeItem, 1, { durability = newDurability })
end

function Adapter.ClosePlayerInventory(src)
    exports.vorp_inventory:closeInventory(src)
end

-- =========================================================
-- Helpers
-- =========================================================
local function notify(src, msg)
    TriggerClientEvent('DB-Mining:client:notify', src, msg)
end

local function getCharacter(src)
    local user = VorpCore.getUser and VorpCore.getUser(src)
    return user and user.getUsedCharacter or nil
end

local function getDurability(item)
    if not Config.Durability.Enabled then return Config.Durability.Max end
    local meta = item.metadata
    if meta and meta.durability then return meta.durability end
    return Config.Durability.Max
end

local function spotCoords(loc, si)
    return loc.spots[si]
end

local function isSpotDepleted(li, si)
    local spots = depleted[li]
    local expiry = spots and spots[si]
    return expiry ~= nil and GetGameTimer() < expiry
end

local function markDepleted(li, si, loc)
    depleted[li] = depleted[li] or {}
    local ms = (loc.respawnTime or 120) * 1000
    depleted[li][si] = GetGameTimer() + ms
    -- every client removes the spot prop and blocks prompts for it
    TriggerClientEvent('DB-Mining:client:spotDepleted', -1, li, si, ms)
end

local function rollReward(tableName)
    local pool = Config.RewardTables[tableName] or Config.RewardTables.common
    local total = 0
    for _, r in ipairs(pool) do total = total + r.chance end
    local roll = math.random(1, total)
    local acc = 0
    for _, r in ipairs(pool) do
        acc = acc + r.chance
        if roll <= acc then return r end
    end
    return pool[#pool]
end

local function discordLog(title, fields)
    if not Config.Discord.Enabled or Config.Discord.Webhook == '' then return end
    local payload = {
        username = 'Mining',
        embeds = {{
            title = title,
            color = Config.Discord.Color,
            fields = fields,
            timestamp = os.date('!%Y-%m-%dT%H:%M:%SZ'),
        }}
    }
    PerformHttpRequest(Config.Discord.Webhook, function() end, 'POST',
        json.encode(payload), { ['Content-Type'] = 'application/json' })
end

local function applyDurability(src, item, newDurability)
    if not Config.Durability.Enabled then return end
    if newDurability <= 0 then
        Adapter.RemoveItemById(src, item.id)
        notify(src, Config.Text.broke)
        TriggerClientEvent('DB-Mining:client:unequip', src)
        return
    end
    Adapter.SetDurability(src, item, newDurability)
    TriggerClientEvent('DB-Mining:client:durability', src, newDurability)
end

-- =========================================================
-- Lantern: an inventory item (MULTIinventory), so it shows in the weapon wheel and on the belt.
-- Added when the pickaxe comes out, removed when it goes away. A lantern the player
-- already had is never removed.
-- =========================================================
local lanternGranted = {}

local function setLantern(src, wantOn)
    if not Config.Lantern or not Config.Lantern.Enabled then return end
    local name = Config.Lantern.Weapon
    local inv = exports.MULTIinventory:PlayerInv(src)
    if not inv then return end

    if wantOn then
        if not Adapter.GetPickaxe(src) then return end   -- only for a player holding the pickaxe
        if lanternGranted[src] then return end
        if exports.MULTIinventory:Count(inv, name) > 0 then return end
        local ok = exports.MULTIinventory:AddItem(inv, name, 1, exports.MULTIinventory:WeaponNew(name))
        if ok then
            lanternGranted[src] = true
            -- equip it from its satchel slot, the same as using it by hand (not drawn into the hand)
            local stacks = exports.MULTIinventory:FindItems(inv, name)
            local stack = stacks and stacks[1]
            if stack then
                local used, err = exports.MULTIinventory:Use(src, stack.slot)
                print('[DB-Mining TEMP] lantern slot', stack.slot, 'use', used, err)
            else
                print('[DB-Mining TEMP] lantern not found after add')
            end
        end
    else
        if not lanternGranted[src] then return end
        lanternGranted[src] = nil
        exports.MULTIinventory:RemoveItem(inv, name, 1)
    end
end

RegisterNetEvent('DB-Mining:server:lantern', function(wantOn)
    setLantern(source, wantOn == true)
end)

-- =========================================================
-- Pickaxe usable item: toggles equip on the client
-- =========================================================
exports.vorp_inventory:registerUsableItem(Config.PickaxeItem, function(data)
    local src = data.source
    Adapter.ClosePlayerInventory(src)

    local item = Adapter.GetPickaxe(src)
    if not item then return end

    local dur = getDurability(item)
    if dur <= 0 then
        notify(src, Config.Text.noDurability)
        return
    end
    TriggerClientEvent('DB-Mining:client:toggle', src, dur)
end)

-- =========================================================
-- Start: validate everything before the client plays the animation
-- =========================================================
RegisterNetEvent('DB-Mining:server:start', function(li, si)
    local src = source
    local loc = Config.Locations[li]
    if not loc or not loc.spots[si] then return end
    if sessions[src] then return end

    local now = GetGameTimer()
    if lastStart[src] and now - lastStart[src] < Config.Cooldown then
        TriggerClientEvent('DB-Mining:client:startResult', src, false, Config.Text.cooldown)
        return
    end

    local char = getCharacter(src)
    if not char then
        TriggerClientEvent('DB-Mining:client:startResult', src, false, Config.Text.noPickaxe)
        return
    end

    if loc.onlyJob and char.job ~= loc.job then
        TriggerClientEvent('DB-Mining:client:startResult', src, false, Config.Text.wrongJob)
        return
    end

    if isSpotDepleted(li, si) then
        TriggerClientEvent('DB-Mining:client:startResult', src, false, Config.Text.spotDepleted)
        return
    end

    local pc = GetEntityCoords(GetPlayerPed(src))
    if #(pc - spotCoords(loc, si)) > (loc.actionDistance or 2.0) + 3.0 then
        TriggerClientEvent('DB-Mining:client:startResult', src, false, Config.Text.tooFar)
        return
    end

    local item = Adapter.GetPickaxe(src)
    if not item then
        TriggerClientEvent('DB-Mining:client:startResult', src, false, Config.Text.noPickaxe)
        return
    end

    local dur = getDurability(item)
    if dur <= 0 then
        TriggerClientEvent('DB-Mining:client:startResult', src, false, Config.Text.noDurability)
        return
    end

    lastStart[src] = now
    sessions[src] = {
        li = li,
        si = si,
        startedAt = now,
        minTime = Config.MiningDuration * 0.8,   -- rejects finish events sent too early
    }
    TriggerClientEvent('DB-Mining:client:startResult', src, true, nil, dur, Config.MiningDuration)
end)

-- =========================================================
-- Finish: roll the reward, check carry capacity, apply durability, deplete the spot
-- =========================================================
RegisterNetEvent('DB-Mining:server:finish', function(passed)
    local src = source
    local s = sessions[src]
    if not s then return end
    sessions[src] = nil

    local loc = Config.Locations[s.li]
    if not loc then return end

    if GetGameTimer() - s.startedAt < s.minTime then
        notify(src, Config.Text.interrupted)
        return
    end

    -- another player may have finished this spot while this player was mining
    if isSpotDepleted(s.li, s.si) then
        notify(src, Config.Text.spotDepleted)
        return
    end

    local item = Adapter.GetPickaxe(src)
    if not item then
        notify(src, Config.Text.noPickaxe)
        return
    end

    local dur = getDurability(item)

    if passed ~= true then
        applyDurability(src, item, dur - Config.Durability.LossFail)
        notify(src, Config.Text.failed)
        return
    end

    local reward = rollReward(loc.rewardTable)
    local amount = math.random(reward.min, reward.max)

    Adapter.CanCarry(src, reward.item, amount, function(can)
        if not can then
            notify(src, Config.Text.noRoom)
            return
        end

        Adapter.AddItem(src, reward.item, amount)
        markDepleted(s.li, s.si, loc)

        local char = getCharacter(src)
        if char then
            discordLog('Mining reward', {
                { name = 'Player', value = ('%s %s'):format(char.firstname or '?', char.lastname or ''), inline = true },
                { name = 'Identifier', value = tostring(char.identifier or '?'), inline = true },
                { name = 'Character', value = tostring(char.charIdentifier or '?'), inline = true },
                { name = 'Item', value = reward.item, inline = true },
                { name = 'Quantity', value = tostring(amount), inline = true },
                { name = 'Location', value = loc.name, inline = true },
            })
        end

        notify(src, ('You mined %dx %s.'):format(amount, reward.label))
        applyDurability(src, item, dur - Config.Durability.LossSuccess)
    end)
end)

-- A client asks for the current depletion state when it starts up
RegisterNetEvent('DB-Mining:server:requestSpots', function()
    local src = source
    local list = {}
    local now = GetGameTimer()
    for li, spots in pairs(depleted) do
        for si, expiry in pairs(spots) do
            if expiry > now then
                list[#list + 1] = { li = li, si = si, remaining = expiry - now }
            end
        end
    end
    TriggerClientEvent('DB-Mining:client:syncSpots', src, list)
end)

RegisterNetEvent('DB-Mining:server:cancel', function()
    sessions[source] = nil
end)

AddEventHandler('playerDropped', function()
    sessions[source] = nil
    lastStart[source] = nil
    if lanternGranted[source] then setLantern(source, false) end
end)
