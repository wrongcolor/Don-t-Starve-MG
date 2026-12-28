-- What the elixirs do when Wendy drinks them herself, wearing the Wraith's
-- Wreath as in vanilla. Each one keeps the job it has on Abigail. Other
-- characters who borrow the wreath keep the vanilla effects.
local G = GLOBAL
local TUNING = G.TUNING
local GetTime = G.GetTime
local SpawnPrefab = G.SpawnPrefab

table.insert(PrefabFiles, "wr_elixir_fx")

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
                -- Vanilla only ends one of them when the wreath comes off.
                buff:ListenForEvent("unequip", function(_, data)
                    if data ~= nil and data.eslot == G.EQUIPSLOTS.HEAD then
                        debuff:Stop()
                    end
                end, target)
            end
            return _onattachedfn(buff, target, ...)
        end
    end)
end

WR_OnWendyDrink = OnWendyDrink -- also used by main/superdrinks.lua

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
-- Vigor Mortis: rough ground doesn't slow her (vanilla), she runs faster, and
-- statues, boulders and the like weigh much less.

-- On the clients too: they predict her speed.
AddPrefabPostInit("wendy", function(inst)
    local _modifier = inst.inventory_EquippableWalkSpeedMultModifier
    inst.inventory_EquippableWalkSpeedMultModifier = function(inst, speed, item, ...)
        if _modifier ~= nil then
            speed = _modifier(inst, speed, item, ...)
        end
        return inst:HasTag("vigorbuff") and math.max(speed, WR.DRINK_SPEED_HEAVY_MULT) or speed
    end
end)

OnWendyDrink("speed", function(tunings)
    tunings.ONAPPLY_PLAYER = Chain(tunings.ONAPPLY_PLAYER, function(buff, wendy)
        wendy.components.locomotor:SetExternalSpeedMultiplier(buff, "wr_elixir", WR.DRINK_SPEED_MULT)
    end)
    tunings.ONDETACH_PLAYER = Chain(tunings.ONDETACH_PLAYER, function(buff, wendy)
        wendy.components.locomotor:RemoveExternalSpeedMultiplier(buff, "wr_elixir")
    end)
end)

--------------------------------------------------------------------------
-- Helpers, also used by main/superdrinks.lua.

-- Whoever is already fighting Wendy or her friends, around a point. Neutral
-- creatures nearby are left out of it. `always` counts even if it isn't.
local function ForEachFoe(wendy, pos, radius, always, fn)
    for _, v in ipairs(G.TheSim:FindEntities(pos.x, 0, pos.z, radius, { "_combat", "_health" }, NO_TAGS)) do
        local target = v.components.combat ~= nil and v.components.combat.target or nil
        if v:IsValid() and not v.components.health:IsDead()
            and (v == always or target ~= nil and (target.isplayer or wendy.components.combat:IsAlly(target)))
            and wendy.components.combat:CanTarget(v) and not wendy.components.combat:IsAlly(v) then
            fn(v)
        end
    end
end
WR_ForEachFoe = ForEachFoe

-- fn() when either sister kills something that could fight.
local function OnSistersKill(buff, wendy, fn)
    buff:ListenForEvent("entity_death", function(_, data)
        local killer = data ~= nil and data.afflicter or nil
        if killer ~= nil and data.inst ~= nil and data.inst.components.combat ~= nil
            and (killer == wendy or killer:HasTag("abigail") and killer._playerlink == wendy) then
            fn()
        end
    end, G.TheWorld)
end

--------------------------------------------------------------------------
-- Unyielding Draught: the pain comes later. Most of each blow becomes a debt
-- paid little by little, nothing makes her flinch, and a kill forgives
-- whatever is left. Paying never kills her.

local DEBT_TICK = .5

local function SetDebt(wendy, debt)
    wendy.wr_debt = debt > 0 and debt or nil
    if wendy.wr_debt == nil then
        if wendy.wr_debt_task ~= nil then
            wendy.wr_debt_task:Cancel()
            wendy.wr_debt_task = nil
        end
        wendy.components.colouradder:PopColour("wr_debt")
        return
    end
    -- The more she owes, the redder she gets.
    local shade = math.min(1, debt / WR.DRINK_DEBT_FULL_COLOUR)
    wendy.components.colouradder:PushColour("wr_debt", .15 + .35 * shade, 0, .05 + .15 * shade, 0)
end

local function PayDebt(wendy)
    local health = wendy.components.health
    if health:IsDead() or wendy:HasTag("playerghost") then
        SetDebt(wendy, 0)
        return
    end
    local due = math.min(wendy.wr_debt, wendy.wr_debt_rate * DEBT_TICK)
    SetDebt(wendy, wendy.wr_debt - due)
    local payable = math.min(due, health.currenthealth - 1)
    if payable > 0 then
        health:DoDelta(-payable, true, "wr_debt", nil, nil, true)
    end
end

local function AddDebt(wendy, amount)
    SetDebt(wendy, (wendy.wr_debt or 0) + amount)
    wendy.wr_debt_rate = wendy.wr_debt / WR.DRINK_DEBT_TIME
    if wendy.wr_debt_task == nil then
        wendy.wr_debt_task = wendy:DoPeriodicTask(DEBT_TICK, PayDebt)
    end
end

OnWendyDrink("shield", function(tunings)
    tunings.DURATION_PLAYER = WR.DRINK_UNYIELDING_TIME
    tunings.ONAPPLY_PLAYER = function(buff, wendy)
        wendy.wr_unyielding = true
        OnSistersKill(buff, wendy, function()
            if wendy.wr_debt ~= nil then
                SetDebt(wendy, 0)
                wendy:AddChild(SpawnPrefab("elixir_player_forcefield"))
                wendy.SoundEmitter:PlaySound("dontstarve/characters/wendy/abigail/shield/on")
            end
        end)
    end
    -- What she already owes is still paid.
    tunings.ONDETACH_PLAYER = function(_, wendy)
        wendy.wr_unyielding = nil
    end
end)

AddPrefabPostInit("wendy", function(inst)
    if not G.TheWorld.ismastersim then
        return
    end
    -- After Shared Mourning took Abigail's part (main/bond.lua).
    local health = inst.components.health
    local _deltamodifierfn = health.deltamodifierfn
    health.deltamodifierfn = function(inst, amount, overtime, cause, ignore_invincible, afflicter, ignore_absorb, ...)
        if _deltamodifierfn ~= nil then
            amount = _deltamodifierfn(inst, amount, overtime, cause, ignore_invincible, afflicter, ignore_absorb, ...)
        end
        if inst.wr_unyielding and amount < 0 and not overtime and not ignore_absorb
            and (afflicter ~= nil or cause == "NIL" or cause == "DARKNESS") then -- the last two are Charlie
            AddDebt(inst, -amount * WR.DRINK_DEBT_SHARE)
            amount = amount * (1 - WR.DRINK_DEBT_SHARE)
        end
        return amount
    end
end)

-- The tag only for as long as the vanilla handler reads it: it then plays the
-- sounds without the flinch.
AddStategraphPostInit("wilson", function(sg)
    for event, tag in pairs({ attacked = "nostunlock", knockback = "nointerrupt" }) do
        local handler = sg.events[event]
        if handler ~= nil then
            local _fn = handler.fn
            handler.fn = function(inst, ...)
                if not inst.wr_unyielding or inst.sg:HasStateTag(tag) then
                    return _fn(inst, ...)
                end
                local state = inst.sg.currentstate
                inst.sg:AddStateTag(tag)
                _fn(inst, ...)
                if inst.sg.currentstate == state then
                    inst.sg:RemoveStateTag(tag)
                end
            end
        end
    end
end)

--------------------------------------------------------------------------
-- Distilled Vengeance: spirits circle her. Whoever hurts her is hunted down by
-- one, and so is any enemy that comes close. They come back with time, or at
-- once when the sisters kill.

-- Monsters, and whoever is already after Wendy or her friends. Not the ones
-- asleep, nor what only a troubled mind sees until it goes for someone.
local function IsThreat(wendy, v)
    local combat = v.components.combat
    if combat == nil or v.components.health == nil or v.components.health:IsDead()
        or not wendy.components.combat:CanTarget(v) or wendy.components.combat:IsAlly(v) then
        return false
    end
    local target = combat.target
    if target ~= nil and (target.isplayer or wendy.components.combat:IsAlly(target)) then
        return true
    end
    local leader = v.components.follower ~= nil and v.components.follower:GetLeader() or nil
    return v:HasTag("hostile") and not v:HasTag("structure") and not v:HasTag("shadowcreature")
        and not (leader ~= nil and leader.isplayer) -- another player's pet
        and not (v.components.sleeper ~= nil and v.components.sleeper:IsAsleep())
end

OnWendyDrink("retaliation", function(tunings)
    tunings.DURATION_PLAYER = WR.DRINK_SPIRITS_TIME
    tunings.ONAPPLY_PLAYER = function(buff, wendy)
        local spirits = SpawnPrefab("wr_spirits")
        spirits.entity:SetParent(wendy.entity)
        spirits.count:set(WR.DRINK_SPIRITS_MAX)
        buff.wr_spirits = spirits

        local function Return()
            spirits.count:set(math.min(WR.DRINK_SPIRITS_MAX, spirits.count:value() + 1))
        end
        buff:DoPeriodicTask(WR.DRINK_SPIRIT_RETURN, Return)
        OnSistersKill(buff, wendy, Return)

        local hunted = {} -- one at a time after each enemy that comes close
        local function Send(target)
            spirits.count:set(spirits.count:value() - 1)
            local spirit = SpawnPrefab("wr_spirit")
            hunted[target] = spirit
            spirit.Transform:SetPosition(wendy.Transform:GetWorldPosition())
            spirit.SoundEmitter:PlaySound("dontstarve/characters/wendy/abigail/shield/on")
            spirit:Chase(target, function(target)
                -- Visual only: without a retaliation target it deals no damage.
                SpawnPrefab("abigail_retaliation").Transform:SetPosition(target.Transform:GetWorldPosition())
                spirit.SoundEmitter:PlaySound("dontstarve/characters/wendy/abigail/shield/retaliation_fx")
                target.components.combat:GetAttacked(wendy:IsValid() and wendy or spirit, WR.DRINK_SPIRIT_DAMAGE)
            end)
        end

        buff:ListenForEvent("attacked", function(_, data)
            local attacker = data ~= nil and not data.redirected and data.attacker or nil
            if attacker == nil or attacker == wendy or spirits.count:value() <= 0 or not attacker:IsValid()
                or attacker.components.combat == nil or attacker.components.health == nil
                or not wendy.components.combat:CanTarget(attacker)
                or wendy.components.combat:IsAlly(attacker) then
                return
            end
            Send(attacker)
        end, wendy)

        buff:DoPeriodicTask(.25, function()
            for target, spirit in pairs(hunted) do
                if not spirit:IsValid() or not target:IsValid() then
                    hunted[target] = nil
                end
            end
            if spirits.count:value() <= 0 or wendy.components.health:IsDead() then
                return
            end
            local x, _, z = wendy.Transform:GetWorldPosition()
            -- The closest first.
            for _, v in ipairs(G.TheSim:FindEntities(x, 0, z, WR.DRINK_SPIRIT_RADIUS, { "_combat", "_health" }, NO_TAGS)) do
                if hunted[v] == nil and IsThreat(wendy, v) then
                    Send(v)
                    return
                end
            end
        end)
    end
    tunings.ONDETACH_PLAYER = function(buff)
        if buff.wr_spirits ~= nil and buff.wr_spirits:IsValid() then
            buff.wr_spirits:Remove()
        end
    end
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
            local buff = WR_GetElixir(inst, "ghostlyelixir_fastregen_buff")
            if buff ~= nil and not buff.wr_revive_used then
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
