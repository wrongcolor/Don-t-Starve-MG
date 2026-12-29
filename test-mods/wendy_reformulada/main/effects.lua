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

-- Her soul crosses to Wendy, then her shape rises at Wendy's back.
function WR_FX.StartFusion(wendy, abigail)
    At("attune_out_fx", abigail)
    if not abigail:IsNear(wendy, 1.5) then
        At("wr_spirit", abigail):Chase(wendy, function() end)
    end
    local shape = On("wr_fusion", wendy)
    shape:CopyLook(abigail)
    wendy.wr_fusion_fx = shape
    On("abigail_rising_twinkles_fx", wendy)
    Sound(wendy, "meta5/abigail/abigail_nightmare_buff_stinger")
    wendy.components.colouradder:PushColour("wr_fusion", .16, .04, .1, 0)
    wendy.components.bloomer:PushBloom("wr_fusion", "shaders/anim.ksh", 1)
    shape:DoPeriodicTask(.4, function() -- petals where she runs
        if wendy.sg:HasStateTag("moving") and wendy.entity:IsVisible() then
            At("ghostflower_spirit1_fx", wendy)
        end
    end)
end

function WR_FX.StopFusion(wendy)
    if wendy.wr_fusion_fx ~= nil then
        wendy.wr_fusion_fx:Remove()
        wendy.wr_fusion_fx = nil
    end
    wendy.components.colouradder:PopColour("wr_fusion")
    wendy.components.bloomer:PopBloom("wr_fusion")
end

function WR_FX.FusionSwing(wendy, target)
    if wendy.wr_fusion_fx ~= nil then
        wendy.wr_fusion_fx:Swing()
    end
    At("abigail_gestalt_hit_fx", target)
    Sound(target, "meta5/abigail/gestalt_abigail_dashattack_hit")
end

function WR_FX.FusionBurst(abigail, pos, radius)
    local ring = At("wr_burst", abigail)
    ring.radius:set(radius)
    ring.pink:set(true)
    for i = 1, 6 do
        local angle = i * GLOBAL.TWOPI / 6
        SpawnPrefab("ghostflower_spirit2_fx").Transform:SetPosition(
            pos.x + math.cos(angle) * radius * .5, 0, pos.z + math.sin(angle) * radius * .5)
    end
    Sound(abigail, "dontstarve/characters/wendy/abigail/howl")
end
