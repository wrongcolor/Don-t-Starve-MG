-- Looks and sounds. Everything reuses art and sounds Wendy and Abigail already
-- have in the game, so it matches the rest of it.
local SpawnPrefab = GLOBAL.SpawnPrefab

local function At(prefab, inst)
    local fx = SpawnPrefab(prefab)
    if fx ~= nil then
        fx.Transform:SetPosition(inst.Transform:GetWorldPosition())
    end
    return fx
end

local function On(prefab, inst)
    local fx = SpawnPrefab(prefab)
    if fx ~= nil then
        inst:AddChild(fx)
    end
    return fx
end

local function Sound(inst, sound, volume)
    if inst.SoundEmitter ~= nil then
        inst.SoundEmitter:PlaySound(sound, nil, volume)
    end
end

WR_FX = {}

function WR_FX.WakeGrave(grave)
    At("attune_ghost_in_fx", grave)
    At("ghostflower_spirit1_fx", grave)
    Sound(grave, "meta5/wendy/perennial_altar_on")
end

function WR_FX.SleepGrave(grave)
    At("attune_out_fx", grave)
end

-- Where a traveler was standing, seen by those who stay.
function WR_FX.Leave(inst)
    At("attune_out_fx", inst)
    At("ghostflower_spirit1_fx", inst)
end

-- Both halves of Abigail's scene come from one vanilla animation: she grieves
-- until frame 66, is gone by 77, and starts coming back at 79.
WR_FX.DEATH_FRAMES = 47
WR_FX.REBIRTH_FRAMES = 35

function WR_FX.AbigailDeath(ghost)
    ghost.AnimState:PlayAnimation("wendy_resurrect")
    ghost.AnimState:SetFrame(30)
    Sound(ghost, "dontstarve/ghost/ghost_girl_howl")
end

function WR_FX.AbigailRebirth(ghost)
    ghost.AnimState:PlayAnimation("wendy_resurrect")
    ghost.AnimState:SetFrame(79)
    Sound(ghost, "dontstarve/characters/wendy/abigail/howl")
end

function WR_FX.Twin(wendy, abigail)
    On("abigail_rising_twinkles_fx", wendy)
    Sound(abigail, "dontstarve/ghost/ghost_girl_howl")
end

function WR_FX.TwinHit(target)
    if target.components.combat ~= nil and target.components.combat.hiteffectsymbol ~= nil then
        At("abigail_gestalt_hit_fx", target)
    end
    Sound(target, "meta5/abigail/gestalt_abigail_dashattack_hit")
end

function WR_FX.Swap(wendy, abigail)
    for _, inst in ipairs({ wendy, abigail }) do
        At("ghostflower_spirit1_fx", inst)
        On("abigail_rising_twinkles_fx", inst)
    end
    At("attune_out_fx", wendy)
end

local MOURNING_PERIOD = .8

function WR_FX.StartMourning(wendy, abigail)
    On("abigail_shadow_buff_fx", abigail)
    Sound(wendy, "meta5/abigail/abigail_nightmare_buff_stinger")
    WR_FX.StopMourning(wendy, true)
    wendy.wr_mourning_fx = wendy:DoPeriodicTask(MOURNING_PERIOD, function()
        At("ghostlyelixir_player_retaliation_dripfx", wendy)
        local abigail = WR_GetAbigail(wendy)
        if abigail ~= nil then
            On("abigail_rising_twinkles_fx", abigail)
        end
    end, 0)
end

function WR_FX.StopMourning(wendy, silent)
    if wendy.wr_mourning_fx ~= nil then
        wendy.wr_mourning_fx:Cancel()
        wendy.wr_mourning_fx = nil
        if not silent then
            At("attune_out_fx", wendy)
        end
    end
end
