-- Ghastly Experience on Abigail: she learns from the fight. The damage the
-- sisters deal makes her grow, level by level: bigger, stronger and reaching
-- farther. Fully grown, she howls in the middle of the fight every few seconds.
-- As in vanilla, it also brings the bond to its last level.
local G = GLOBAL
local GetTime = G.GetTime
local SpawnPrefab = G.SpawnPrefab
local FRAMES = G.FRAMES

local HOWL_DELAY = 15 * FRAMES -- when she opens her mouth

local function CanAct(abigail)
    return abigail:IsValid() and not abigail.inlimbo and not abigail.components.health:IsDead()
end

local function SetSize(abigail, size)
    abigail.Transform:SetScale(size, size, size)
    abigail.components.aura.radius = abigail.wr_aura_radius * size
end

local function SetLevel(buff, abigail, level)
    buff.wr_level = level
    SetSize(abigail, 1 + level * WR.EXPERIENCE_SIZE)
    abigail.components.combat.externaldamagemultipliers:SetModifier(buff, 1 + level * WR.EXPERIENCE_DAMAGE, "wr_experience")
end

local function LevelUpFx(abigail)
    local fx = SpawnPrefab("abigaillevelupfx")
    fx.entity:SetParent(abigail.entity)
    local skin = abigail:GetSkinBuild()
    if skin ~= nil then
        fx.AnimState:OverrideItemSkinSymbol("flower", skin, "flower", abigail.GUID, "abigail_attack_fx")
    end
    abigail.SoundEmitter:PlaySound("dontstarve/characters/wendy/abigail/level_change/2")
end

local function HasFoe(wendy, abigail)
    local found = false
    WR_ForEachFoe(wendy, abigail:GetPosition(), WR.EXPERIENCE_HOWL_RADIUS, nil, function() found = true end)
    return found
end

local function Howl(buff, wendy, abigail)
    WR_AbigailGesture(abigail, "wr_mourning")
    buff:DoTaskInTime(HOWL_DELAY, function()
        if not CanAct(abigail) or not wendy:IsValid() then
            return
        end
        WR_ForEachFoe(wendy, abigail:GetPosition(), WR.EXPERIENCE_HOWL_RADIUS, nil, function(foe)
            local hauntable = foe.components.hauntable
            if hauntable ~= nil and hauntable.panicable and not foe:HasTag("epic") then
                hauntable:Panic(WR.EXPERIENCE_HOWL_PANIC)
            end
            SpawnPrefab("ghostflower_spirit1_fx").Transform:SetPosition(foe.Transform:GetWorldPosition())
            foe.components.combat:GetAttacked(abigail, WR.EXPERIENCE_HOWL_DAMAGE)
        end)
    end)
end

WR_OnAbigailBuff("ghostlyelixir_revive_buff", function(buff, abigail)
    local wendy = abigail._playerlink
    if wendy == nil then
        return
    end
    local dealt, next_howl = 0, 0
    SetLevel(buff, abigail, buff.wr_level or 0)
    buff:ListenForEvent("onremove", function()
        if abigail:IsValid() then
            SetSize(abigail, 1)
        end
    end)

    local function OnHit(attacker, data)
        local target = data ~= nil and data.target or nil
        if buff.wr_level >= WR.EXPERIENCE_LEVELS or not CanAct(abigail)
            or target == nil or target.components.health == nil or attacker.wr_shadow_blow -- see superdrinks.lua
            or target:HasTag("wall") or target:HasTag("structure") then
            return
        end
        dealt = dealt + math.max(0, data.damageresolved or data.damage or 0)
        if dealt >= WR.EXPERIENCE_COST then -- one level at most, however strong the blow
            dealt = math.min(dealt - WR.EXPERIENCE_COST, WR.EXPERIENCE_COST - 1)
            SpawnPrefab("ghostflower_spirit2_fx").Transform:SetPosition(target.Transform:GetWorldPosition())
            SetLevel(buff, abigail, buff.wr_level + 1)
            LevelUpFx(abigail)
        end
    end
    buff:ListenForEvent("onhitother", OnHit, abigail)
    buff:ListenForEvent("onhitother", OnHit, wendy)

    buff:DoPeriodicTask(.5, function()
        if buff.wr_level >= WR.EXPERIENCE_LEVELS and GetTime() >= next_howl
            and CanAct(abigail) and wendy:IsValid() and HasFoe(wendy, abigail) then
            next_howl = GetTime() + WR.EXPERIENCE_HOWL_PERIOD
            Howl(buff, wendy, abigail)
        end
    end)
end)

AddPrefabPostInit("abigail", function(inst)
    if G.TheWorld.ismastersim then
        inst.wr_aura_radius = inst.components.aura.radius
    end
end)

AddPrefabPostInit("ghostlyelixir_revive_buff", function(inst)
    if inst.components.debuff == nil then -- client copy, about to remove itself
        return
    end
    -- The table is shared by every buff of this type: copy it.
    local tunings = {}
    for k, v in pairs(inst.potion_tunings) do
        tunings[k] = v
    end
    tunings.DURATION = WR.EXPERIENCE_TIME
    inst.potion_tunings = tunings

    local _OnSave, _OnLoad = inst.OnSave, inst.OnLoad
    inst.OnSave = function(inst, data, ...)
        data.wr_level = inst.wr_level
        return _OnSave ~= nil and _OnSave(inst, data, ...) or nil
    end
    inst.OnLoad = function(inst, data, ...)
        if _OnLoad ~= nil then
            _OnLoad(inst, data, ...)
        end
        -- This runs before it is attached to her, which then sets her size.
        if data ~= nil and data.wr_level ~= nil then
            inst.wr_level = math.min(data.wr_level, WR.EXPERIENCE_LEVELS)
        end
    end
end)
