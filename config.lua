Config = {}

-- =========================================================
-- PICKAXE
-- The item name must exist in your inventory item list and be marked usable.
-- =========================================================
Config.PickaxeItem = 'pickaxe'
Config.PickaxeProp = 'p_pickaxe01x'     -- prop shown in the player's hand (verify in-game)
Config.PickaxeBone = 'SKEL_R_Hand'
Config.PickaxeOffset = {
    pos = vector3(0.0015, -0.112, -0.0335),
    rot = vector3(36.075, 90.0, 56.94)
}
-- Lantern added to the player's inventory (MULTIinventory) while the pickaxe is out, and removed
-- when it is put away. Inventory items show in the weapon wheel and on the belt.
-- Weapon: lantern weapon name. Set Enabled = false to turn it off.
Config.Lantern = {
    Enabled = true,
    Weapon = 'WEAPON_MELEE_LANTERN'
}

-- =========================================================
-- CONTROLS / ANIMATION
-- =========================================================
Config.InteractKey = 0xCEFD9220         -- E (INPUT_CONTEXT)
Config.DisabledControls = {
    0x07CE1E61                          -- attack, blocked while mining
}
Config.Anim = {
    dict = 'amb_work@world_human_pickaxe@wall@male_d@base',
    name = 'base'
}

-- =========================================================
-- GAMEPLAY amb_work@world_human_pickaxe_new@working@male_a@trans, pre_swing_trans_after_swing
-- =========================================================
Config.MiningDuration = 6000            -- ms of mining animation before skill checks
Config.DefaultSkillChecks = 3           -- stages per attempt (locations can override)
Config.Cooldown = 3000                  -- ms between mining attempts per player

-- Skill check difficulty. speed = marker travel in % per second, zone = success window in %
Config.Difficulty = {
    easy   = { speed = 60,  zone = 28 },
    medium = { speed = 90,  zone = 20 },
    hard   = { speed = 130, zone = 13 },
}

-- Pickaxe durability. Failed attempts cost more than successful ones.
Config.Durability = {
    Enabled = true,
    Max = 100,
    LossSuccess = 1,
    LossFail = 3,
}

-- =========================================================
-- REWARD TABLES
-- chance = relative weight. min/max = quantity range.
-- Items must exist in your inventory item list.
-- =========================================================
Config.RewardTables = {
    common = {
        { item = 'coal',                label = 'Coal',         chance = 25, min = 1, max = 2 },
        { item = 'resource_salt_rock',  label = 'Salt Rock',    chance = 35, min = 1, max = 3 },
        { item = 'resource_copper_ore', label = 'Copper Ore',   chance = 20, min = 1, max = 2 },
        { item = 'resource_iron',       label = 'Iron',         chance = 12, min = 1, max = 2 },
        { item = 'resource_zink_ore',   label = 'Zinc Ore',     chance = 8,  min = 1, max = 1 },
        { item = 'resource_sulfur',     label = 'Copper Ore',   chance = 8,  min = 1, max = 1 },
    },
    rare = {
        { item = 'resource_amethyst_uncut_dirty',   label = 'Amethyst Uncut Dirty', chance = 25, min = 1, max = 2 },
        { item = 'resource_diamond_uncut_dirty',    label = 'Diamond Uncut Dirty',  chance = 25, min = 1, max = 2 },
        { item = 'resource_emerald_uncut_dirty',    label = 'Emerald Uncut Dirty',  chance = 25, min = 1, max = 1 },
        { item = 'resource_opal_uncut_dirty',       label = 'Opal Uncut Dirty',     chance = 15, min = 1, max = 2 },
        { item = 'resource_ruby_uncut_dirty',       label = 'Ruby Uncut Dirty',     chance = 10, min = 1, max = 1 },
        { item = 'resource_sapphire_uncut_dirty',   label = 'Sapphire Uncut Dirty', chance = 10, min = 1, max = 1 },
    }
}

-- =========================================================
-- MINING LOCATIONS
-- coords below are the example coordinates from the jp-mining reference.
-- Each location has its own settings:
--   name, coords        : label and position (replace the example coordinates)
--   showBlip            : map blip on/off
--   blipSprite          : map icon (name string or hash)
--   blipColor           : map color (BLIP_MODIFIER_MP_COLOR_1 to _32)
--   actionDistance      : how close the player must be to get the mining prompt
--   onlyJob             : true = only players with job 'job' can mine here
--   job                 : job name used when onlyJob is true
--   difficulty          : key from Config.Difficulty
--   skillChecks         : number of skill-check stages
--   rewardTable         : key from Config.RewardTables
--   spotProp            : prop model placed at each mining spot
--   respawnTime         : seconds before a mined-out spot comes back
--   spots               : mining spot world positions (vector3, absolute coords)
-- =========================================================
Config.Locations = {
                --========== [Outcrop Mining Locations] ==========--
    {
        name = 'Dewberry Mining Outcrop',
        coords = vector3(742.68, -473.48, 77.08),
        showBlip = true,
        blipSprite = 'blip_gold',   -- https://redlookup.com/blips
        blipColor = 'BLIP_MODIFIER_MP_COLOR_23',   -- https://natives.borderlinerp.com/blips/modifiers
        onlyJob = false,
        job = 'miner',
        actionDistance = 2.0,
        difficulty = 'easy',
        skillChecks = 3,
        rewardTable = 'common',
        spotProp = 'old_hen_rock_02', -- https://redlookup.com/objects 
        respawnTime = 120,        -- time in seconds before "spotProp = 'old_hen_rock_02' respawns and can be mined again.
        spots = {
            vector3(742.94, -460.16, 77.29),
            vector3(751.46, -464.95, 78.82),
            vector3(756.35, -479.98, 80.01),
            vector3(744.71, -486.08, 75.74),
            vector3(743.02, -475.84, 75.80),
            vector3(728.80, -482.03, 75.5),
            vector3(722.52, -491.08, 74.11),
            vector3(730.56, -504.41, 74.62),
            vector3(718.11, -502.04, 72.92),
            vector3(715.36, -514.50, 71.86),
            vector3(703.78, -516.02, 71.95),
            vector3(739.85, -497.64, 72.59),
            vector3(749.11, -492.45, 77.19),
            vector3(736.87, -468.48, 76.20),
            vector3(749.84, -472.54, 78.61),
            vector3(736.54, -485.06, 74.98),
            vector3(728.11, -498.77, 73.61),
            vector3(704.56, -524.93, 70.34),
            vector3(712.60, -520.05, 71.10),
            vector3(715.07, -505.72, 72.66),
        },
    },
                --========== [Cave Mining Locations] ==========--
    {
        name = 'No. 1 Mine - Private Property',
        coords = vector3(2798.21, 1378.22, 71.36),
        showBlip = true,
        blipSprite = 'blip_gold',   -- https://redlookup.com/blips
        blipColor = 'BLIP_MODIFIER_MP_COLOR_23',   -- https://natives.borderlinerp.com/blips/modifiers
        onlyJob = false,
        job = 'miner',
        actionDistance = 2.0,
        difficulty = 'medium',
        skillChecks = 3,
        rewardTable = 'common',
        spotProp = 'old_hen_rock_02', -- https://redlookup.com/objects
        respawnTime = 120,        -- time in seconds before "spotProp = 'old_hen_rock_02' respawns and can be mined again.
        spots = {
            vector3(2772.14, 1381.71, 66.79),
            vector3(2765.62, 1382.04, 66.77),
            vector3(2767.33, 1371.94, 66.83),
            vector3(2768.60, 1376.82, 66.77),
            vector3(2761.68, 1364.69, 66.93),
            vector3(2754.09, 1367.78, 66.84),
        },
    },
    {
        name = 'Gaptooth Mineshaft',
        coords = vector3(-5963.89, -3203.82, -21.57),
        showBlip = true,
        blipSprite = 'blip_gold',   -- https://redlookup.com/blips
        blipColor = 'BLIP_MODIFIER_MP_COLOR_23',   -- https://natives.borderlinerp.com/blips/modifiers
        onlyJob = false,
        job = 'miner',
        actionDistance = 2.0,
        difficulty = 'hard',
        skillChecks = 4,
        rewardTable = 'rare',
        spotProp = 'old_hen_rock_02', -- https://redlookup.com/objects
        respawnTime = 120,        -- time in seconds before "spotProp = 'old_hen_rock_02' respawns and can be mined again.
        spots = {
            vector3(-5958.88, -3189.06, -19.68),
            vector3(-5962.29, -3187.88, -19.13),
            vector3(-5955.13, -3180.45, -20.37),
            vector3(-5962.02, -3173.68, -21.13),
            vector3(-5970.54, -3166.97, -23.30),
            vector3(-5975.99, -3167.23, -23.54),
            vector3(-5985.01, -3166.02, -24.58),
            vector3(-5981.27, -3161.87, -24.44),
        },
    },
}

-- =========================================================
-- DISCORD LOGGING (optional)
-- =========================================================
Config.Discord = {
    Enabled = false,
    Webhook = '',                       -- paste your webhook URL here
    Color = 5763719
}

-- =========================================================
-- MESSAGES
-- =========================================================
Config.Text = {
    noPickaxe   = 'You need a pickaxe.',
    broke       = 'Your pickaxe broke.',
    wrongJob    = 'You are not a miner.',
    tooFar      = 'You are too far from the mining spot.',
    cooldown    = 'Give it a moment before mining again.',
    noDurability= 'Your pickaxe is worn out. Repair it first.',
    noRoom      = 'You cannot carry that much.',
    failed      = 'Your strike was off. The pickaxe took extra wear.',
    interrupted = 'Mining was interrupted.',
    spotDepleted = 'This spot has already been mined out.',
}
