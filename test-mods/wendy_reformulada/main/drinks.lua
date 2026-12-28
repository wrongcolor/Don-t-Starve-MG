-- What the elixirs do when Wendy drinks them herself, wearing the Wraith's
-- Wreath as in vanilla. Each one keeps the job it has on Abigail. Other
-- characters who borrow the wreath keep the vanilla effects.
local G = GLOBAL
local TUNING = G.TUNING
local GetTime = G.GetTime
local SpawnPrefab = G.SpawnPrefab

local NO_TAGS = { "INLIMBO", "notarget", "noattack", "wall", "player", "companion", "playerghost" }

-- fn(tunings, buff, wendy) edits a copy of the elixir's settings before the
-- vanilla code reads them: the original table is shared by everyone.
local function OnWendyDrink(name, fn)
    AddPrefabPostInit("ghostlyelixir_"..name.."_buff", function(inst)
        local debuff = inst.components.debuff
        if debuff == nil then -- client copy, about to remove itself
            return
        end
        local _onattachedfn = debuff.onattachedfn
        debuff.onattachedfn = function(buff, target, ...)
            if target.components.wr_bond ~= nil then
                local tunings = {}
                for k, v in pairs(buff.potion_tunings) do
                    tunings[k] = v
                end
                fn(tunings, buff, target)
                buff.potion_tunings = tunings
            end
            return _onattachedfn(buff, target, ...)
        end
    end)
end

local function Chain(first, second)
    return function(...)
        if first ~= nil then
            first(...)
        end
        second(...)
    end
end

--------------------------------------------------------------------------
-- Nightshade Nostrum: on top of seeing in the dark, she hits harder and her
-- marks last longer, so the bond is easier to fill.

OnWendyDrink("attack", function(tunings)
    tunings.ONAPPLY_PLAYER = Chain(tunings.ONAPPLY_PLAYER, function(buff, wendy)
        wendy.components.combat.externaldamagemultipliers:SetModifier(buff, WR.DRINK_NOSTRUM_DAMAGE_MULT, "wr_elixir")
        wendy.components.wr_bond.window_mult = WR.DRINK_NOSTRUM_WINDOW_MULT
    end)
    tunings.ONDETACH_PLAYER = Chain(tunings.ONDETACH_PLAYER, function(buff, wendy)
        wendy.components.combat.externaldamagemultipliers:RemoveModifier(buff, "wr_elixir")
        wendy.components.wr_bond.window_mult = nil
    end)
end)

--------------------------------------------------------------------------
-- Vigor Mortis: rough ground doesn't slow her (vanilla), and she runs faster.

OnWendyDrink("speed", function(tunings)
    tunings.ONAPPLY_PLAYER = Chain(tunings.ONAPPLY_PLAYER, function(buff, wendy)
        wendy.components.locomotor:SetExternalSpeedMultiplier(buff, "wr_elixir", WR.DRINK_SPEED_MULT)
    end)
    tunings.ONDETACH_PLAYER = Chain(tunings.ONDETACH_PLAYER, function(buff, wendy)
        wendy.components.locomotor:RemoveExternalSpeedMultiplier(buff, "wr_elixir")
    end)
end)

--------------------------------------------------------------------------
-- Unyielding Draught and Distilled Vengeance: the vanilla one-hit shield,
-- recharged by the wreath, with a different answer when it blocks.

local function GetWreath(wendy)
    local hat = wendy.components.inventory:GetEquippedItem(G.EQUIPSLOTS.HEAD)
    return hat ~= nil and hat.components.rechargeable ~= nil and hat or nil
end

local function RaiseShield(wendy)
    wendy.components.health.externalreductionmodifiers:SetModifier(wendy, TUNING.GHOSTLYELIXIR_PLAYER_SHIELD_REDUCTION, "forcefield")
end

local function LowerShield(wendy)
    wendy.components.health.externalreductionmodifiers:RemoveModifier(wendy, "forcefield")
end

local function MakeShield(tunings, recharge, onblock)
    tunings.DURATION_PLAYER = WR.DRINK_SHIELD_TIME
    tunings.ONAPPLY_PLAYER = function(buff, wendy)
        local hat = GetWreath(wendy)
        if hat == nil or hat.components.rechargeable:IsCharged() then
            RaiseShield(wendy)
        end
        buff.recharge = function() RaiseShield(wendy) end -- called by the wreath
        buff:ListenForEvent("attacked", function(_, data)
            local hat = GetWreath(wendy)
            if hat == nil or not hat.components.rechargeable:IsCharged()
                or not G.ShouldProcOnAttackedOrBlocked(wendy, wendy, data) then
                return
            end
            LowerShield(wendy)
            hat.components.rechargeable:Discharge(recharge)
            wendy:AddChild(SpawnPrefab("elixir_player_forcefield"))
            wendy.SoundEmitter:PlaySound("dontstarve/characters/wendy/abigail/shield/on")
            onblock(wendy, data.attacker, math.min(TUNING.GHOSTLYELIXIR_PLAYER_SHIELD_REDUCTION, data.damage or 0))
        end, wendy)
    end
    tunings.ONDETACH_PLAYER = function(_, wendy)
        LowerShield(wendy)
    end
end

-- Whoever is already fighting Wendy or her friends. Neutral creatures nearby
-- are left out of it.
local function ForEachFoe(wendy, radius, attacker, fn)
    local x, y, z = wendy.Transform:GetWorldPosition()
    for _, v in ipairs(G.TheSim:FindEntities(x, y, z, radius, { "_combat", "_health" }, NO_TAGS)) do
        local target = v.components.combat ~= nil and v.components.combat.target or nil
        if v:IsValid() and not v.components.health:IsDead()
            and (v == attacker or target ~= nil and (target.isplayer or wendy.components.combat:IsAlly(target)))
            and wendy.components.combat:CanTarget(v) and not wendy.components.combat:IsAlly(v) then
            fn(v)
        end
    end
end

-- Abigail steps in: what was after Wendy goes after her, except bosses.
OnWendyDrink("shield", function(tunings)
    MakeShield(tunings, WR.DRINK_SHIELD_RECHARGE, function(wendy, attacker)
        local abigail = WR_GetAbigail(wendy)
        if abigail == nil or abigail:HasTag("notarget") or not abigail:IsNear(wendy, WR.DRINK_GUARD_RANGE) then
            return
        end
        ForEachFoe(wendy, WR.TAUNT_RADIUS, attacker, function(foe)
            if not foe:HasTag("epic") and foe.components.combat.target == wendy then
                foe.components.combat:SetTarget(abigail)
            end
        end)
    end)
end)

-- The blow goes back, stronger, to everyone fighting her.
OnWendyDrink("retaliation", function(tunings)
    MakeShield(tunings, WR.DRINK_VENGEANCE_RECHARGE, function(wendy, attacker, blocked)
        local damage = math.max(WR.DRINK_VENGEANCE_MIN, blocked * WR.DRINK_VENGEANCE_MULT)
        ForEachFoe(wendy, WR.DRINK_VENGEANCE_RADIUS, attacker, function(foe)
            -- Visual only: without a retaliation target it deals no damage.
            SpawnPrefab("abigail_retaliation").Transform:SetPosition(foe.Transform:GetWorldPosition())
            foe.components.combat:GetAttacked(wendy, damage)
        end)
    end)
end)

--------------------------------------------------------------------------
-- Revenant Restorative: heals when she hits, instead of over 20 seconds.

OnWendyDrink("slowregen", function(tunings)
    tunings.DURATION_PLAYER = WR.DRINK_LEECH_TIME
    tunings.TICK_FN_PLAYER = function() end
    tunings.ONAPPLY_PLAYER = function(buff, wendy)
        buff:ListenForEvent("onhitother", function(_, data)
            local target = data ~= nil and data.target or nil
            local now = GetTime()
            if target == nil or target.components.health == nil
                or target:HasTag("wall") or target:HasTag("structure")
                or wendy.components.health:IsDead()
                or (buff.wr_last_leech ~= nil and now - buff.wr_last_leech < WR.DRINK_LEECH_INTERVAL) then
                return
            end
            buff.wr_last_leech = now
            wendy.components.health:DoDelta(WR.DRINK_LEECH_HEAL, true, buff.prefab)
        end, wendy)
    end
end)

--------------------------------------------------------------------------
-- Spectral Cure-All: the vanilla healing, then it stays as a ward that cheats
-- death once and is spent.

OnWendyDrink("fastregen", function(tunings, buff)
    local healtime = tunings.DURATION_PLAYER
    local _tick = tunings.TICK_FN_PLAYER
    tunings.DURATION_PLAYER = WR.DRINK_WARD_TIME

    local function HealTimeLeft()
        return (buff.components.timer:GetTimeLeft("decay") or 0) - (WR.DRINK_WARD_TIME - healtime)
    end
    tunings.TICK_FN_PLAYER = function(buff, wendy)
        if HealTimeLeft() > -.01 then
            _tick(buff, wendy)
        end
    end
    -- The arrow on the health badge lasts as long as what announced it, so it
    -- gets something that goes away with the healing, not with the ward.
    tunings.ONAPPLY_PLAYER = function(buff, wendy)
        buff:DoTaskInTime(0, function() -- the timer is set right after this
            local time = HealTimeLeft()
            if time > 0 then
                buff.wr_arrow = G.CreateEntity()
                buff.wr_arrow.persists = false
                buff.wr_arrow:DoTaskInTime(time, buff.wr_arrow.Remove)
                wendy:PushEvent("starthealthregen", buff.wr_arrow)
            end
        end)
    end
    tunings.ONDETACH_PLAYER = function(buff)
        if buff.wr_arrow ~= nil and buff.wr_arrow:IsValid() then
            buff.wr_arrow:Remove()
        end
    end
end)

AddPrefabPostInit("wendy", function(inst)
    if not G.TheWorld.ismastersim then
        return
    end
    local health = inst.components.health
    local _SetVal = health.SetVal
    health.SetVal = function(self, val, ...)
        -- Health:Kill() sets _ignore_maxdamagetakenperhit and must still kill.
        if val <= 0 and self.currenthealth > 0 and not self._ignore_maxdamagetakenperhit then
            local buff = inst:GetDebuff("elixir_buff")
            if buff ~= nil and buff.prefab == "ghostlyelixir_fastregen_buff" and not buff.wr_revive_used then
                buff.wr_revive_used = true
                buff:DoTaskInTime(0, function() buff.components.debuff:Stop() end)
                val = self:GetMaxWithPenalty() * WR.DRINK_WARD_PERCENT
                -- Same timer as Soul Swap, so the rest of a swarm can't undo it.
                inst.wr_swap_until = math.max(inst.wr_swap_until or 0, GetTime() + WR.DRINK_WARD_INVINCIBLE_TIME)
                inst:AddChild(SpawnPrefab("ghostlyelixir_player_fastregen_fx"))
                inst:AddChild(SpawnPrefab("elixir_player_forcefield"))
            end
        end
        return _SetVal(self, val, ...)
    end
end)

--------------------------------------------------------------------------
-- Ghastly Experience: the vanilla snack, plus a good part of the bond.

OnWendyDrink("revive", function(tunings)
    tunings.ONAPPLY_PLAYER = Chain(tunings.ONAPPLY_PLAYER, function(_, wendy)
        local bond = wendy.components.wr_bond
        if not bond:IsMourning() then
            bond:TouchCombat() -- starts fading later, not right away
            bond:Set(bond:Get() + WR.DRINK_EXPERIENCE_BOND)
        end
    end)
end)
