-- The two healing elixirs. Both work the same way on Wendy and on Abigail, and
-- each looks after the other sister too.
local G = GLOBAL
local GetTime = G.GetTime
local SpawnPrefab = G.SpawnPrefab

local FRAMES = G.FRAMES

local function CanHeal(inst)
    return inst ~= nil and inst:IsValid() and not inst.inlimbo and not inst.components.health:IsDead()
end

local function IsHurt(inst)
    return inst.components.health:GetPercentWithPenalty() < 1
end

local function GetWendy(inst)
    return inst:HasTag("abigail") and inst._playerlink or inst
end

-- The other one, if she is close enough to be healed.
local function GetSister(inst)
    local sister = nil
    if inst:HasTag("abigail") then
        sister = inst._playerlink
    else
        sister = WR_GetAbigail(inst)
    end
    return CanHeal(sister) and sister:IsNear(inst, WR.HEALING_SISTER_RADIUS) and sister or nil
end

--------------------------------------------------------------------------
-- Revenant Restorative: a harvest of souls. The blows of whoever carries it
-- tear souls out of the enemies, and every enemy the sisters kill leaves one.
-- They fly to her, or to her sister if she isn't hurt.

local function SendSoul(buff, bearer, pos)
    local target = IsHurt(bearer) and bearer or GetSister(bearer)
    if target == nil or not IsHurt(target) then
        return false
    end
    local heal = target:HasTag("abigail") and WR.HARVEST_HEAL or WR.DRINK_HARVEST_HEAL
    if buff.slowed then -- the blossom sisturn skill: twice as long, half the healing
        heal = heal * .5
    end
    local cause = buff.prefab
    local soul = SpawnPrefab("wr_spirit")
    soul.Transform:SetPosition(pos:Get())
    soul.Transform:SetScale(.6, .6, .6)
    soul.AnimState:SetMultColour(.55, 1, .7, .85)
    SpawnPrefab("ghostflower_spirit1_fx").Transform:SetPosition(pos:Get())
    soul:Chase(target, function(target)
        target.components.health:DoDelta(heal, nil, cause)
        SpawnPrefab("ghostflower_spirit2_fx").Transform:SetPosition(target.Transform:GetWorldPosition())
    end)
    return true
end

local function StartHarvest(buff, bearer)
    local souls = {} -- where each one waiting to leave is
    local dealt, last = 0, nil

    local function Release()
        while #souls > 0 and (last == nil or GetTime() - last >= WR.HARVEST_PERIOD - FRAMES) do
            local pos = table.remove(souls, 1)
            if CanHeal(bearer) and SendSoul(buff, bearer, pos) then
                last = GetTime()
            end
        end
    end
    local function AddSoul(victim)
        if #souls < WR.HARVEST_MAX_WAITING then
            table.insert(souls, victim:GetPosition())
        end
        Release()
    end
    buff:DoPeriodicTask(.25, Release)

    buff:ListenForEvent("onhitother", function(_, data)
        local target = data ~= nil and data.target or nil
        if target == nil or target.components.health == nil or bearer.wr_shadow_blow -- see superdrinks.lua
            or target:HasTag("wall") or target:HasTag("structure") then
            return
        end
        dealt = dealt + math.max(0, data.damageresolved or data.damage or 0)
        if dealt >= WR.HARVEST_DAMAGE then -- one soul at most, however strong the blow
            dealt = math.min(dealt - WR.HARVEST_DAMAGE, WR.HARVEST_DAMAGE - 1)
            AddSoul(target)
        end
    end, bearer)
    WR_OnSistersKill(buff, GetWendy(bearer), function(victim)
        if victim:IsNear(bearer, WR.HEALING_SISTER_RADIUS) then
            AddSoul(victim)
        end
    end)
end

local function NoTick() end

-- The tables are shared by every buff of this type: copy them.
local function CopyTunings(inst)
    local tunings = {}
    for k, v in pairs(inst.potion_tunings) do
        tunings[k] = v
    end
    inst.potion_tunings = tunings
    return tunings
end

AddPrefabPostInit("ghostlyelixir_slowregen_buff", function(inst)
    if inst.potion_tunings ~= nil then
        local tunings = CopyTunings(inst)
        tunings.TICK_FN = NoTick
        tunings.ONAPPLY = nil -- the "regenerating" arrow on the health badge
    end
end)
WR_OnAbigailBuff("ghostlyelixir_slowregen_buff", StartHarvest)

WR_OnWendyDrink("slowregen", function(tunings)
    tunings.DURATION_PLAYER = WR.DRINK_HARVEST_TIME
    tunings.TICK_FN_PLAYER = NoTick
    tunings.ONAPPLY_PLAYER = StartHarvest
end)

--------------------------------------------------------------------------
-- Spectral Cure-All: three flowers circle her. One opens whenever she is badly
-- hurt and heals both sisters. A blow that would kill her takes all that are
-- left instead, and the more there were, the healthier she comes back.

local function SetFlowers(buff, count)
    buff.wr_flowers = count
    if buff.wr_flowers_fx ~= nil and buff.wr_flowers_fx:IsValid() then
        buff.wr_flowers_fx.count:set(count)
    end
    if count <= 0 then
        buff:DoTaskInTime(0, function() buff.components.debuff:Stop() end)
    end
end

local function Bloom(inst)
    local fx = SpawnPrefab(inst:HasTag("abigail") and "ghostlyelixir_fastregen_fx" or "ghostlyelixir_player_fastregen_fx")
    fx.entity:SetParent(inst.entity)
    inst.SoundEmitter:PlaySound("dontstarve/characters/wendy/abigail/level_change/1")
end

local function StartFlowers(buff, bearer)
    local fx = SpawnPrefab("wr_flowers")
    fx.entity:SetParent(bearer.entity)
    buff.wr_flowers_fx = fx
    SetFlowers(buff, buff.wr_flowers or WR.FLOWERS_MAX)
    buff:ListenForEvent("onremove", function()
        if fx:IsValid() then
            fx:Remove()
        end
    end)

    local ready = 0
    buff:DoPeriodicTask(.25, function()
        local health = bearer.components.health
        if buff.wr_flowers <= 0 or GetTime() < ready or not CanHeal(bearer)
            or health:GetPercentWithPenalty() >= WR.FLOWERS_HEALTH then
            return
        end
        ready = GetTime() + WR.FLOWERS_PERIOD
        Bloom(bearer)
        health:DoDelta(health:GetMaxWithPenalty() * WR.FLOWERS_HEAL, nil, buff.prefab)
        local sister = GetSister(bearer)
        if sister ~= nil and IsHurt(sister) then
            Bloom(sister)
            health = sister.components.health
            health:DoDelta(health:GetMaxWithPenalty() * WR.FLOWERS_HEAL_SISTER, nil, buff.prefab)
        end
        SetFlowers(buff, buff.wr_flowers - 1)
    end)
end

AddPrefabPostInit("ghostlyelixir_fastregen_buff", function(inst)
    local debuff = inst.components.debuff
    if debuff == nil then -- client copy, about to remove itself
        return
    end
    local tunings = CopyTunings(inst)
    tunings.DURATION = WR.FLOWERS_TIME
    tunings.TICK_FN = NoTick
    tunings.ONAPPLY = nil

    local _OnSave, _OnLoad = inst.OnSave, inst.OnLoad
    inst.OnSave = function(inst, data, ...)
        data.wr_flowers = inst.wr_flowers
        return _OnSave ~= nil and _OnSave(inst, data, ...) or nil
    end
    inst.OnLoad = function(inst, data, ...)
        if _OnLoad ~= nil then
            _OnLoad(inst, data, ...)
        end
        if data ~= nil and data.wr_flowers ~= nil then
            SetFlowers(inst, data.wr_flowers)
        end
    end
    local _onextendedfn = debuff.onextendedfn
    debuff.onextendedfn = function(buff, ...)
        if buff.wr_flowers ~= nil then
            SetFlowers(buff, WR.FLOWERS_MAX)
        end
        _onextendedfn(buff, ...)
    end
end)
WR_OnAbigailBuff("ghostlyelixir_fastregen_buff", StartFlowers)

WR_OnWendyDrink("fastregen", function(tunings)
    tunings.DURATION_PLAYER = WR.FLOWERS_TIME
    tunings.TICK_FN_PLAYER = NoTick
    tunings.ONAPPLY_PLAYER = StartFlowers
end)

for _, prefab in ipairs({ "wendy", "abigail" }) do
    AddPrefabPostInit(prefab, function(inst)
        if not G.TheWorld.ismastersim then
            return
        end
        local health = inst.components.health
        local _SetVal = health.SetVal
        health.SetVal = function(self, val, ...)
            -- Health:Kill() sets _ignore_maxdamagetakenperhit and must still kill.
            if val <= 0 and self.currenthealth > 0 and not self._ignore_maxdamagetakenperhit then
                local buff = WR_GetElixir(inst, "ghostlyelixir_fastregen_buff")
                if buff ~= nil and (buff.wr_flowers or 0) > 0 then
                    val = self:GetMaxWithPenalty() * math.min(1, buff.wr_flowers * WR.FLOWERS_REVIVE)
                    SetFlowers(buff, 0)
                    Bloom(inst)
                    if prefab == "wendy" then
                        -- Same timer as the fusion, so the rest of a swarm can't undo it.
                        inst.wr_safe_until = math.max(inst.wr_safe_until or 0, GetTime() + WR.DRINK_FLOWERS_INVINCIBLE_TIME)
                    end
                end
            end
            return _SetVal(self, val, ...)
        end
    end)
end
