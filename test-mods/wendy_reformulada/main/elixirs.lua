-- What the elixirs do to Abigail. Players share the same buff prefabs, so every
-- hook below checks the target; see drinks.lua for Wendy.
local FindEntities = function(...) return GLOBAL.TheSim:FindEntities(...) end
local GetTime = GLOBAL.GetTime

local function OnAbigailBuff(prefab, fn)
    AddPrefabPostInit(prefab, function(inst)
        local debuff = inst.components.debuff
        if debuff == nil then -- client copy, about to remove itself
            return
        end
        local _onattachedfn = debuff.onattachedfn
        debuff.onattachedfn = function(buff, target, ...)
            _onattachedfn(buff, target, ...)
            if target:HasTag("abigail") then
                fn(buff, target)
            end
        end
    end)
end

local function CanAct(abigail)
    return abigail:IsValid() and not abigail.inlimbo and not abigail.components.health:IsDead()
end

--------------------------------------------------------------------------
-- Revenant Restorative: no passive regen, see "onhitother" in abigail.lua.

AddPrefabPostInit("ghostlyelixir_slowregen_buff", function(inst)
    if inst.potion_tunings == nil then
        return
    end
    -- The table is shared by every buff of this type: copy it.
    local tunings = {}
    for k, v in pairs(inst.potion_tunings) do
        tunings[k] = v
    end
    tunings.TICK_FN = function() end
    tunings.ONAPPLY = nil -- the "regenerating" arrow on the health badge
    inst.potion_tunings = tunings
end)

--------------------------------------------------------------------------
-- Spectral Cure-All: remember a spent revive across saves, and give it back
-- when a new dose is applied.

AddPrefabPostInit("ghostlyelixir_fastregen_buff", function(inst)
    local debuff = inst.components.debuff
    if debuff == nil then
        return
    end
    inst.OnSave = function(inst, data)
        data.wr_revive_used = inst.wr_revive_used
    end
    inst.OnLoad = function(inst, data)
        inst.wr_revive_used = data ~= nil and data.wr_revive_used or nil
    end
    local _onextendedfn = debuff.onextendedfn
    debuff.onextendedfn = function(buff, ...)
        buff.wr_revive_used = nil
        _onextendedfn(buff, ...)
    end
end)

--------------------------------------------------------------------------
-- Unyielding Draught: pulls enemies that are already fighting onto Abigail.
-- Idle monsters are left alone so walking past a den doesn't start a fight.

local function Taunt(buff, abigail)
    if not CanAct(abigail) or abigail:HasTag("notarget") then
        return
    end
    local x, y, z = abigail.Transform:GetWorldPosition()
    for _, v in ipairs(FindEntities(x, y, z, WR.TAUNT_RADIUS, { "_combat", "_health" }, { "INLIMBO", "epic", "player", "companion", "wall" })) do
        local combat = v.components.combat
        local target = combat ~= nil and combat.target or nil
        if target ~= nil and target ~= abigail
            and not v.components.health:IsDead()
            and not abigail.components.combat:IsAlly(v)
            and (target.isplayer or abigail.components.combat:IsAlly(target)) then
            combat:SetTarget(abigail)
        end
    end
end

OnAbigailBuff("ghostlyelixir_shield_buff", function(buff, abigail)
    buff:DoPeriodicTask(WR.TAUNT_PERIOD, Taunt, 0, abigail)
end)

--------------------------------------------------------------------------
-- Vigor Mortis: a short trail behind Abigail that slows enemies.

local function EndSlow(inst)
    inst.wr_slow_task = nil
    if inst.components.locomotor ~= nil then
        inst.components.locomotor:RemoveExternalSpeedMultiplier(inst, "wr_abigail_trail")
    end
end

local function Slow(inst)
    -- Keyed on the victim itself, so two Abigails don't stack.
    inst.components.locomotor:SetExternalSpeedMultiplier(inst, "wr_abigail_trail", WR.TRAIL_SPEED_MULT)
    if inst.wr_slow_task ~= nil then
        inst.wr_slow_task:Cancel()
    end
    inst.wr_slow_task = inst:DoTaskInTime(WR.TRAIL_SLOW_TIME, EndSlow)
end

local function UpdateTrail(buff, abigail)
    local trail = buff.wr_trail
    local now = GetTime()
    while trail[1] ~= nil and now - trail[1].time > WR.TRAIL_LIFETIME do
        table.remove(trail, 1)
    end

    if CanAct(abigail) then
        local x, y, z = abigail.Transform:GetWorldPosition()
        local last = trail[#trail]
        if last == nil or GLOBAL.distsq(x, z, last.x, last.z) >= 1 then
            table.insert(trail, { x = x, z = z, time = now })
            GLOBAL.SpawnPrefab("ghostlyelixir_speed_dripfx").Transform:SetPosition(x, 0, z)
        end
    end

    local aura = abigail.components.aura
    for _, point in ipairs(trail) do
        for _, v in ipairs(FindEntities(point.x, 0, point.z, WR.TRAIL_RADIUS, { "_combat", "_health" }, aura.auraexcludetags)) do
            if v ~= abigail and v.components.locomotor ~= nil and not v.isplayer
                and not v.components.health:IsDead()
                and aura.auratestfn(abigail, v) then
                Slow(v)
            end
        end
    end
end

OnAbigailBuff("ghostlyelixir_speed_buff", function(buff, abigail)
    buff.wr_trail = {}
    buff:DoPeriodicTask(WR.TRAIL_TICK, UpdateTrail, nil, abigail)
end)
