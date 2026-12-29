-- Starting values from the design plan, meant to be tuned in playtests.
WR = {
    -- Abigail
    DAY_DAMAGE = 20,                -- vanilla 15
    SUMMON_TIME = 1,                -- seconds Wendy is busy casting

    -- Nightshade Nostrum
    NOSTRUM_DAMAGE = 50,            -- at any hour

    -- Her shield. Vanilla only raises it after a blow has already hurt.
    SHIELD_REST = 5,                -- seconds from one blow met by the shield to the next
    SHIELD_REST_UNYIELDING = 2.5,   -- with Unyielding Draught

    -- Distilled Vengeance
    VENGEANCE_MAX_DAMAGE = 150,
    VENGEANCE_RADIUS = 4,

    -- Unyielding Draught
    TAUNT_PERIOD = 5,
    TAUNT_RADIUS = 8,

    -- Vigor Mortis
    TRAIL_TICK = 0.25,
    TRAIL_LIFETIME = 2,             -- how long each piece of the trail lasts
    TRAIL_RADIUS = 1.5,
    TRAIL_SPEED_MULT = 0.7,
    TRAIL_SLOW_TIME = 2,

    -- Revenant Restorative, on either sister
    HARVEST_DAMAGE = 120,           -- for each soul torn out
    HARVEST_PERIOD = 1,             -- seconds between two souls
    HARVEST_MAX_WAITING = 5,
    HARVEST_HEAL = 20,              -- each soul, on Abigail
    HEALING_SISTER_RADIUS = 20,     -- how far the other sister can be, for both healing elixirs

    -- Spectral Cure-All, on either sister
    FLOWERS_TIME = 240,             -- vanilla 30 on Abigail, 20 on Wendy
    FLOWERS_MAX = 3,                -- the prefab draws 3 at most
    FLOWERS_HEALTH = 0.5,           -- below this, one opens
    FLOWERS_HEAL = 0.3,             -- of her max health
    FLOWERS_HEAL_SISTER = 0.15,     -- of the other sister's
    FLOWERS_PERIOD = 5,             -- seconds between two
    FLOWERS_REVIVE = 0.25,          -- health for each one left when she would die

    -- Ghastly Experience
    EXPERIENCE_TIME = 240,          -- vanilla: over at once
    EXPERIENCE_COST = 150,          -- damage the sisters deal for each level
    EXPERIENCE_LEVELS = 5,
    EXPERIENCE_DAMAGE = 0.08,       -- more for each level
    EXPERIENCE_SIZE = 0.06,         -- the same, for her size and her reach
    EXPERIENCE_HOWL_PERIOD = 12,    -- fully grown, in combat
    EXPERIENCE_HOWL_DAMAGE = 60,
    EXPERIENCE_HOWL_RADIUS = 7,
    EXPERIENCE_HOWL_PANIC = 2,      -- seconds, not on bosses

    -- Elixirs Wendy drinks herself
    DRINK_NOSTRUM_DAMAGE_MULT = 1.25,   -- she normally deals 0.75
    DRINK_NOSTRUM_WINDOW_MULT = 2,      -- on BOND_WINDOW
    DRINK_SPEED_MULT = 1.15,
    DRINK_SPEED_WORK_MULT = 2,          -- chopping, mining and hammering
    DRINK_UNYIELDING_TIME = 240,        -- vanilla 120, a one-hit shield
    DRINK_DEBT_SHARE = 0.75,            -- of each blow, paid later
    DRINK_DEBT_TIME = 10,               -- seconds to pay, from the last blow
    DRINK_DEBT_FULL_COLOUR = 60,
    DRINK_SPIRITS_TIME = 240,           -- vanilla 120, a one-hit shield
    DRINK_SPIRITS_MAX = 3,              -- the prefab draws 3 at most
    DRINK_SPIRIT_DAMAGE = 60,
    DRINK_SPIRIT_RETURN = 15,
    DRINK_SPIRIT_RADIUS = 6,            -- enemies this close to Wendy are hunted
    DRINK_HARVEST_TIME = 240,           -- vanilla: 20 health over 20 seconds
    DRINK_HARVEST_HEAL = 5,             -- each soul
    DRINK_FLOWERS_INVINCIBLE_TIME = 1,  -- after cheating death
    DRINK_EXPERIENCE_BOND = 50,

    MAX_ELIXIRS = 3,                    -- at once, on each sister
    DRINK_SPEED_HEAVY_MULT = 0.75,      -- carrying something heavy; 0.15 without it, 0.4 in vanilla

    SUPER_COMBAT_TIME = 6,              -- since the last blow, for both super elixirs

    -- Super elixirs: darkness, on Wendy and then on Abigail
    DRINK_TWIN_TIME = 480,
    DRINK_TWIN_COST = 400,              -- damage Wendy deals for each one
    DRINK_TWIN_MAX = 3,
    DRINK_TWIN_HEALTH = 0.5,            -- of Abigail's max health
    DRINK_TWIN_PERIOD = 2,              -- seconds between dives, each as strong as Abigail's blow
    DRINK_TWIN_DELAY = 0.4,             -- from the start of a dive to the blow
    DRINK_TWIN_REST_TIME = 20,          -- seconds out of combat until they leave
    DRINK_TWIN_RADIUS = 12,             -- where they lure and dive
    DRINK_TWIN_CURSE_TIME = 4,
    CURSE_SPREAD_RADIUS = 6,
    CURSE_SPREAD_DAMAGE = 20,           -- planar
    CURSE_SPREAD_TIME = 8,
    CURSE_SPREAD_DELAY = 0.25,

    -- Super elixirs: light, on Wendy and then on Abigail
    DRINK_MOON_TIME = 240,
    DRINK_MOON_TIME_TO_FALL = 15,       -- at most, between two falls in a fight
    DRINK_MOON_RADIUS = 12,             -- around Wendy
    DRINK_MOON_DAMAGE = 100,            -- planar
    DRINK_MOON_LINGER = 1,              -- the light on the ground, only for show
    BURST_BLOWS = 5,
    BURST_BLOWS_GESTALT = 3,            -- she attacks less often in that form
    BURST_RADIUS = 4,
    BURST_DAMAGE = 40,                  -- planar

    -- Decorated gravestones
    GRAVE_FLOWER_TIME = 300,        -- seconds for each Mourning Glory
    GRAVE_FLOWER_RADIUS = 2,        -- one lying this close grows instead
    FRIEND_MAX = 3,                 -- ghosts following each Wendy

    -- Passage of the Dead (distances in world units, 4 per turf)
    PASSAGE_MAX_GRAVES = 6,
    PASSAGE_SANITY_MIN = 3.75,      -- at PASSAGE_NEAR or closer
    PASSAGE_SANITY_MAX = 10,        -- at PASSAGE_FAR or farther
    PASSAGE_NEAR = 100,
    PASSAGE_FAR = 800,
    PASSAGE_SANITY_MULT = 1,        -- on both
    PASSAGE_NIGHT_MULT = 0.5,       -- free on a full moon
    PASSAGE_GHOST_CHANCE = 0.25,    -- full moon only
    PASSAGE_COOLDOWN = 15,
    PASSAGE_COMBAT_LOCK = 5,
    PASSAGE_USE_RANGE = 6,
    PASSAGE_INVITE_RANGE = 8,
    PASSAGE_INVITE_TIME = 6,
    PASSAGE_VANGUARD_BOND = 50,     -- Abigail scares enemies on arrival, for free

    -- Bond
    BOND_MAX = 100,
    BOND_GAIN = 4,
    BOND_NOSTRUM_MULT = 1.5,
    BOND_WINDOW = 2,                -- seconds since Wendy hit the same target
    BOND_MIN_INTERVAL = 0.4,        -- merges the hits of a single swing
    BOND_IDLE_TIME = 10,
    BOND_DECAY = 2,                 -- per second

    -- The sisters' fusion, for a full bar
    FUSION_TIME = 15,               -- seconds for a full bar to drain
    FUSION_SPEED_MULT = 1.3,
    FUSION_ECHO_RADIUS = 3,         -- around whoever Wendy hits, with Abigail's damage
    FUSION_ECHO_INTERVAL = 0.2,     -- merges the hits of a single swing
    FUSION_BURST_DAMAGE = 150,      -- when Abigail comes out
    FUSION_BURST_RADIUS = 7,
    FUSION_BURST_PANIC = 3,         -- seconds, not on bosses
    FUSION_SAFE_TIME = 0.5,         -- nothing hurts Wendy, fusing and parting
    FUSION_KEY_INTERVAL = 0.5,
}

-- What the world's configuration screen changes, see modinfo.lua.
for _, name in ipairs({
    "BOND_GAIN", "FUSION_TIME", "FUSION_BURST_DAMAGE",
    "DAY_DAMAGE",
    "MAX_ELIXIRS", "DRINK_TWIN_COST", "DRINK_TWIN_MAX", "DRINK_MOON_DAMAGE", "DRINK_MOON_TIME_TO_FALL",
    "PASSAGE_MAX_GRAVES", "PASSAGE_COOLDOWN", "PASSAGE_SANITY_MULT",
    "FRIEND_MAX",
}) do
    local value = GetModConfigData(name)
    if value ~= nil then
        WR[name] = value
    end
end
