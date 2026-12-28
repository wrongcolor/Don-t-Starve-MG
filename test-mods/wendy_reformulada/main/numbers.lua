-- Starting values from the design plan, meant to be tuned in playtests.
WR = {
    -- Abigail
    DAY_DAMAGE = 20,                -- vanilla 15
    SUMMON_TIME = 1,                -- seconds Wendy is busy casting

    -- Nightshade Nostrum
    NOSTRUM_MIN_DAMAGE = 30,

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

    -- Revenant Restorative
    LEECH_HEAL = 4,
    LEECH_MIN_INTERVAL = 0.4,       -- merges the hits of a single swing

    -- Spectral Cure-All
    CUREALL_REVIVE_PERCENT = 0.25,

    -- Elixirs Wendy drinks herself
    DRINK_NOSTRUM_DAMAGE_MULT = 1.25,   -- she normally deals 0.75
    DRINK_NOSTRUM_WINDOW_MULT = 2,      -- on BOND_WINDOW
    DRINK_SPEED_MULT = 1.15,
    DRINK_SHIELD_TIME = 240,            -- vanilla 120, both shields
    DRINK_SHIELD_RECHARGE = 6,          -- vanilla 10
    DRINK_GUARD_RANGE = 15,             -- how close Abigail must be to step in
    DRINK_VENGEANCE_RECHARGE = 10,
    DRINK_VENGEANCE_MULT = 2,           -- of what the shield blocked (up to 50)
    DRINK_VENGEANCE_MIN = 40,
    DRINK_VENGEANCE_RADIUS = 5,
    DRINK_LEECH_TIME = 240,             -- vanilla: 20 health over 20 seconds
    DRINK_LEECH_HEAL = 2,
    DRINK_LEECH_INTERVAL = 1,
    DRINK_WARD_TIME = 120,              -- vanilla 20, which is still the healing part
    DRINK_WARD_PERCENT = 0.25,
    DRINK_WARD_INVINCIBLE_TIME = 1,
    DRINK_EXPERIENCE_BOND = 50,

    -- Passage of the Dead (distances in world units, 4 per turf)
    PASSAGE_MAX_GRAVES = 6,
    PASSAGE_SANITY_MIN = 15,        -- at PASSAGE_NEAR or closer
    PASSAGE_SANITY_MAX = 40,        -- at PASSAGE_FAR or farther
    PASSAGE_NEAR = 100,
    PASSAGE_FAR = 800,
    PASSAGE_NIGHT_MULT = 0.5,       -- free on a full moon
    PASSAGE_GHOST_CHANCE = 0.25,    -- full moon only
    PASSAGE_COOLDOWN = 60,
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
    STRIKE_MIN_INTERVAL = 0.5,

    -- Twin Strike
    TWIN_COST = 30,
    TWIN_DAMAGE_MULT = 2,
    TWIN_WINDOW = 3,
    TWIN_RANGE = 15,

    -- Soul Swap
    SWAP_COST = 40,
    SWAP_INVINCIBLE_TIME = 0.5,

    -- Shared Mourning
    MOURNING_COST = 100,
    MOURNING_TIME = 10,
    MOURNING_ATTACK_SPEED = 2,
    MOURNING_SHARE = 0.5,
    MOURNING_MIN_HEALTH = 0.1,      -- of Abigail's max health
}
