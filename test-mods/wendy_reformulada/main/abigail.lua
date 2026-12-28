local FindEntities = function(...) return GLOBAL.TheSim:FindEntities(...) end
local GetTime = GLOBAL.GetTime
local SpawnPrefab = GLOBAL.SpawnPrefab

TUNING.ABIGAIL_DAMAGE.day = WR.DAY_DAMAGE

local function GetElixir(inst, name)
    return WR_GetElixir(inst, name) -- main/slots.lua
end

--------------------------------------------------------------------------
-- Dying costs one bond level instead of all of them. Max health per level is
-- 150/300/600, so this is "half of what she had, never below 150".

AddComponentPostInit("ghostlybond", function(self)
    self._ghost_death = function()
        self:SetBondLevel(math.max(1, self.bondlevel - 1))
        self:Recall(true)
    end
end)

--------------------------------------------------------------------------
-- Nightshade Nostrum: vanilla treats every phase as night (40 damage). Here it
-- is a floor instead. The lunar form uses its own damage table and is left
-- alone.

local function ApplyNostrumDamage(inst)
    if GetElixir(inst, "ghostlyelixir_attack_buff") ~= nil and not inst:HasTag("gestalt") then
        local phase_damage = TUNING.ABIGAIL_DAMAGE[GLOBAL.TheWorld.state.phase] or TUNING.ABIGAIL_DAMAGE.day
        inst.components.combat.defaultdamage = math.max(WR.NOSTRUM_MIN_DAMAGE, phase_damage)
    end
end

-- The murder buff calls abigail.lua's local UpdateDamage directly, bypassing
-- the wrapped inst.UpdateDamage.
AddPrefabPostInit("abigail_murder_buff", function(inst)
    local debuff = inst.components.debuff
    if debuff == nil then
        return
    end
    for _, key in ipairs({ "onattachedfn", "ondetachedfn" }) do
        local original = debuff[key]
        debuff[key] = function(buff, target, ...)
            original(buff, target, ...)
            if target ~= nil and target:IsValid() then
                ApplyNostrumDamage(target)
            end
        end
    end
end)

--------------------------------------------------------------------------
-- Distilled Vengeance: the shield stores what it blocks and releases it as an
-- area hit when it ends, replacing the vanilla 20 damage thorns.

local suppress_thorns = false

AddPrefabPostInit("abigail_retaliation", function(inst)
    -- Players' own shields use this prefab too, so only the ones spawned while
    -- Abigail handles an attack are muted. It can't be removed right here:
    -- the caller still uses what SpawnPrefab returns.
    if suppress_thorns and GLOBAL.TheWorld.ismastersim then
        inst.SetRetaliationTarget = function() end
        inst:Hide()
        inst:DoTaskInTime(0, inst.Remove)
    end
end)

local function ReleaseVengeance(inst)
    local damage = inst.wr_vengeance or 0
    inst.wr_vengeance = nil
    if damage <= 0 or inst.inlimbo or inst.components.health:IsDead() then
        return
    end

    local aura = inst.components.aura
    local combat = inst.components.combat
    local x, y, z = inst.Transform:GetWorldPosition()
    inst.SoundEmitter:PlaySound("dontstarve/characters/wendy/abigail/shield/retaliation_fx")
    for _, v in ipairs(FindEntities(x, y, z, WR.VENGEANCE_RADIUS, { "_combat", "_health" }, aura.auraexcludetags)) do
        if v ~= inst and v:IsValid() and combat:IsValidTarget(v) and aura.auratestfn(inst, v) then
            -- Visual only: without a retaliation target it deals no damage.
            SpawnPrefab("abigail_retaliation").Transform:SetPosition(v.Transform:GetWorldPosition())
            v.components.combat:GetAttacked(inst, damage)
        end
    end
end

--------------------------------------------------------------------------

AddPrefabPostInit("abigail", function(inst)
    if not GLOBAL.TheWorld.ismastersim then
        return
    end

    local health = inst.components.health

    local _UpdateDamage = inst.UpdateDamage
    inst.UpdateDamage = function(inst, ...)
        _UpdateDamage(inst, ...)
        ApplyNostrumDamage(inst)
    end
    -- Registered after the vanilla watcher, so it runs after it.
    inst:WatchWorldState("phase", ApplyNostrumDamage)

    local _DoDelta = health.DoDelta
    health.DoDelta = function(self, amount, overtime, cause, ignore_invincible, afflicter, ignore_absorb, ...)
        if amount < 0 and not ignore_absorb
            and inst:HasDebuff("forcefield")
            and GetElixir(inst, "ghostlyelixir_retaliation_buff") ~= nil
            and (ignore_invincible or not self:IsInvincible()) then
            inst.wr_vengeance = math.min(WR.VENGEANCE_MAX_DAMAGE, (inst.wr_vengeance or 0) - amount)
        end
        return _DoDelta(self, amount, overtime, cause, ignore_invincible, afflicter, ignore_absorb, ...)
    end

    -- Spectral Cure-All: cheat death once per dose. Health:Kill() sets
    -- _ignore_maxdamagetakenperhit and must still kill her.
    local _SetVal = health.SetVal
    health.SetVal = function(self, val, ...)
        if val <= 0 and self.currenthealth > 0 and not self._ignore_maxdamagetakenperhit then
            local buff = GetElixir(inst, "ghostlyelixir_fastregen_buff")
            if buff ~= nil and not buff.wr_revive_used then
                buff.wr_revive_used = true
                val = self:GetMaxWithPenalty() * WR.CUREALL_REVIVE_PERCENT
                local fx = SpawnPrefab("ghostlyelixir_fastregen_fx")
                if fx ~= nil then
                    fx.entity:SetParent(inst.entity)
                end
            end
        end
        return _SetVal(self, val, ...)
    end

    local _PushEvent = inst.PushEvent
    inst.PushEvent = function(self, event, ...)
        if event ~= "attacked" then
            return _PushEvent(self, event, ...)
        end
        suppress_thorns = true
        -- With both, the shield is the longer one.
        WR_WithElixirs(inst, { "ghostlyelixir_shield_buff", "ghostlyelixir_retaliation_buff" }, _PushEvent, self, event, ...)
        suppress_thorns = false
    end

    local debuffable = inst.components.debuffable
    local _ondebuffremoved = debuffable.ondebuffremoved
    debuffable.ondebuffremoved = function(inst, name, ...)
        if _ondebuffremoved ~= nil then
            _ondebuffremoved(inst, name, ...)
        end
        if name == "forcefield" then
            ReleaseVengeance(inst)
        end
    end

    -- Revenant Restorative: heals once per swing, however many it hits.
    inst:ListenForEvent("onhitother", function(inst)
        local buff = GetElixir(inst, "ghostlyelixir_slowregen_buff")
        if buff == nil or health:IsDead() then
            return
        end
        local now = GetTime()
        if inst.wr_last_leech ~= nil and now - inst.wr_last_leech < WR.LEECH_MIN_INTERVAL then
            return
        end
        inst.wr_last_leech = now
        -- buff.slowed: the blossom sisturn skill doubles the duration and
        -- halves the healing, as in vanilla.
        health:DoDelta(WR.LEECH_HEAL * (buff.slowed and 0.5 or 1), true, buff.prefab)
    end)
end)
