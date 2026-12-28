-- The super elixirs, of darkness (Cursed Vexation) and of light (Luminous
-- Wrath). In vanilla Wendy refuses to drink them. As on Abigail, they work
-- alongside a regular elixir.
local G = GLOBAL
local GetTime = G.GetTime
local SpawnPrefab = G.SpawnPrefab

local _apply = G.ACTIONS.APPLYELIXIR.fn
G.ACTIONS.APPLYELIXIR.fn = function(act)
    local hat, elixir = act.target, act.invobject
    if hat ~= nil and elixir ~= nil and hat:HasTag("elixir_drinker") and elixir:HasTag("super_elixir")
        and act.doer ~= nil and act.doer.components.inventory ~= nil then
        local drinker = hat.components.inventoryitem ~= nil and hat.components.inventoryitem.owner or nil
        if drinker ~= nil and drinker.components.wr_bond ~= nil then
            return elixir.components.ghostlyelixir:Apply(act.doer, hat) and true or false
        end
    end
    return _apply(act)
end

-- Like the regular ones, they end when the wreath comes off.
local function EndWithWreath(buff, wendy)
    buff:ListenForEvent("unequip", function(_, data)
        if data ~= nil and data.eslot == G.EQUIPSLOTS.HEAD then
            buff.components.debuff:Stop()
        end
    end, wendy)
end

local function CanCurse(target)
    return target:IsValid() and not target:IsInLimbo()
        and target.components.health ~= nil and not target.components.health:IsDead()
        and target.components.combat ~= nil
end

-- Abigail's shadow curse. time: how long at least, vanilla being 2 seconds.
local function Curse(target, source, time)
    if not CanCurse(target) then
        return
    end
    local old = target:GetDebuff("abigail_vex_debuff")
    if old ~= nil and old.prefab ~= "abigail_vex_shadow_debuff" then
        target:RemoveDebuff("abigail_vex_debuff")
    end
    target:AddDebuff("abigail_vex_debuff", "abigail_vex_shadow_debuff", nil, nil, nil, source)
    local curse = target:GetDebuff("abigail_vex_debuff")
    if curse ~= nil and curse.wr_Hold ~= nil then
        curse:wr_Hold(time)
    end
end

-- Either sister hit something or was hit moments ago.
local function InCombat(wendy)
    local last = wendy.components.wr_bond.lastcombat
    return last ~= nil and GetTime() - last < WR.SUPER_COMBAT_TIME
end

--------------------------------------------------------------------------
-- Darkness on Wendy: the damage she deals calls shadows of Abigail. They
-- circle her, dive at her enemies and draw them away. While one is up,
-- nothing hurts her. They leave some time after the fight.

local function IsUp(twin)
    return twin:IsValid() and not twin.vanishing
end

local function IsGuarded(wendy)
    return wendy.wr_guards ~= nil and #wendy.wr_guards > 0
end

-- Not the game's invincibility: that one also stops healing, hunger, sanity
-- and temperature.
AddPrefabPostInit("wendy", function(inst)
    if not G.TheWorld.ismastersim then
        return
    end
    local combat, health = inst.components.combat, inst.components.health

    local _GetAttacked = combat.GetAttacked_Internal
    combat.GetAttacked_Internal = function(self, attacker, damage, weapon, stimuli, spdamage, ...)
        if IsGuarded(inst) and not health:IsDead() then
            self.lastwasattackedtime = GetTime()
            self.lastattacker = attacker
            if attacker ~= nil then
                inst.components.wr_bond:TouchCombat()
            end
            inst:PushEvent("blocked", { attacker = attacker, damage = damage, spdamage = spdamage, original_damage = damage, weapon = weapon, stimuli = stimuli })
            return false
        end
        return _GetAttacked(self, attacker, damage, weapon, stimuli, spdamage, ...)
    end

    local _DoDelta = health.DoDelta
    health.DoDelta = function(self, amount, overtime, cause, ignore_invincible, ...)
        if amount < 0 and not ignore_invincible and IsGuarded(inst) then
            return 0
        end
        return _DoDelta(self, amount, overtime, cause, ignore_invincible, ...)
    end
end)

-- Abigail herself, even while she is in the flower.
local function GetSister(wendy)
    local ghost = wendy.components.ghostlybond ~= nil and wendy.components.ghostlybond.ghost or nil
    return ghost ~= nil and ghost:IsValid() and ghost or nil
end

local function AddTwin(buff, wendy)
    local used = {}
    for _, twin in ipairs(buff.wr_twins) do
        used[twin.wr_slot] = true
    end
    local slot = 1
    while used[slot] do
        slot = slot + 1
    end

    local sister = GetSister(wendy)
    local twin = SpawnPrefab("wr_twin")
    twin.wr_slot = slot
    twin.wr_next_dive = GetTime() + .6 + slot * .3 -- not all at once
    twin.components.health:SetMaxHealth(WR.DRINK_TWIN_HEALTH
        * (sister ~= nil and sister.components.health.maxhealth or G.TUNING.ABIGAIL_HEALTH_LEVEL1))
    twin:Follow(wendy, slot * G.TWOPI / WR.DRINK_TWIN_MAX)
    SpawnPrefab("shadow_puff_large_front").Transform:SetPosition(twin.Transform:GetWorldPosition())
    table.insert(buff.wr_twins, twin)
    local function Forget()
        G.table.removearrayvalue(buff.wr_twins, twin)
    end
    buff:ListenForEvent("death", Forget, twin)
    buff:ListenForEvent("onremove", Forget, twin)
    twin:ListenForEvent("attacked", function()
        if wendy:IsValid() then
            wendy.components.wr_bond:TouchCombat()
        end
    end)
end

local function DismissTwins(buff)
    for i = #buff.wr_twins, 1, -1 do
        G.table.remove(buff.wr_twins, i):Vanish()
    end
end

-- Whoever is after Wendy goes after a shadow instead, bosses too.
local function Lure(buff, foe, wendy)
    if #buff.wr_twins > 0 and foe.components.combat.target == wendy then
        foe.components.combat:SetTarget(buff.wr_twins[math.random(#buff.wr_twins)])
    end
end

local function TwinDive(buff, wendy, twin, target)
    -- Each one comes from its own side.
    local x, _, z = target.Transform:GetWorldPosition()
    local angle = twin.wr_slot * G.TWOPI / WR.DRINK_TWIN_MAX + math.random()
    local reach = target:GetPhysicsRadius(0) + 1.3
    twin:Dive(x + math.cos(angle) * reach, z + math.sin(angle) * reach, target)

    twin:DoTaskInTime(WR.DRINK_TWIN_DELAY, function()
        if not (IsUp(twin) and wendy:IsValid() and CanCurse(target) and wendy.components.combat:CanTarget(target)) then
            return
        end
        local sister = GetSister(wendy)
        local damage, spdamage
        if sister ~= nil then
            damage, spdamage = sister.components.combat:CalcDamage(target)
        else
            damage = G.TUNING.ABIGAIL_DAMAGE[G.TheWorld.state.phase] or G.TUNING.ABIGAIL_DAMAGE.day
        end
        twin.SoundEmitter:PlaySound("dontstarve/wilson/attack_whoosh")
        -- In Wendy's name, but it isn't her blow: the tag keeps the curse from
        -- adding her extra damage, the flag keeps it out of the bond and of
        -- the damage that calls more shadows.
        wendy:AddTag("attacktriggereddebuff")
        wendy.wr_shadow_blow = true
        target.components.combat:GetAttacked(wendy, damage, nil, nil, spdamage)
        wendy.wr_shadow_blow = nil
        wendy:RemoveTag("attacktriggereddebuff")
        wendy.components.wr_bond:TouchCombat()
        Curse(target, wendy, WR.DRINK_TWIN_CURSE_TIME)
        if buff:IsValid() and CanCurse(target) then
            Lure(buff, target, wendy) -- being hit turned it back to Wendy
        end
    end)
end

local function UpdateTwins(buff, wendy)
    local bond = wendy.components.wr_bond
    if bond.lastcombat == nil or GetTime() - bond.lastcombat >= WR.DRINK_TWIN_REST_TIME then
        DismissTwins(buff)
        buff.wr_dealt = 0
        return
    elseif #buff.wr_twins <= 0 then
        return
    end

    -- What Wendy hit last, or else whoever is closest to her.
    local mark = InCombat(wendy) and bond.lastmark or nil
    local target, best
    WR_ForEachFoe(wendy, wendy:GetPosition(), WR.DRINK_TWIN_RADIUS, mark, function(foe)
        Lure(buff, foe, wendy)
        local dist = foe == mark and -1 or wendy:GetDistanceSqToInst(foe)
        if best == nil or dist < best then
            target, best = foe, dist
        end
    end)
    if target ~= nil then
        for _, twin in ipairs(buff.wr_twins) do
            if GetTime() >= twin.wr_next_dive then
                twin.wr_next_dive = GetTime() + WR.DRINK_TWIN_PERIOD
                TwinDive(buff, wendy, twin, target)
            end
        end
    end
end

WR_OnWendyDrink("shadow", function(tunings)
    tunings.DURATION_PLAYER = WR.DRINK_TWIN_TIME
    tunings.fx_player = "ghostlyelixir_player_shadow_fx"
    tunings.dripfx_player = "ghostlyelixir_player_shadow_dripfx"
    tunings.ONAPPLY_PLAYER = function(buff, wendy)
        EndWithWreath(buff, wendy)
        buff.wr_twins = {}
        buff.wr_dealt = 0
        wendy.wr_guards = buff.wr_twins
        buff:DoPeriodicTask(.25, function() UpdateTwins(buff, wendy) end)

        buff:ListenForEvent("onhitother", function(_, data)
            local target = data ~= nil and data.target or nil
            if wendy.wr_shadow_blow or target == nil or target.components.health == nil
                or target:HasTag("wall") or target:HasTag("structure")
                or #buff.wr_twins >= WR.DRINK_TWIN_MAX then
                return
            end
            buff.wr_dealt = buff.wr_dealt + math.max(0, data.damageresolved or data.damage or 0)
            while buff.wr_dealt >= WR.DRINK_TWIN_COST and #buff.wr_twins < WR.DRINK_TWIN_MAX do
                buff.wr_dealt = buff.wr_dealt - WR.DRINK_TWIN_COST
                AddTwin(buff, wendy)
            end
            if #buff.wr_twins >= WR.DRINK_TWIN_MAX then
                buff.wr_dealt = 0
            end
        end, wendy)
    end
    tunings.ONDETACH_PLAYER = function(buff)
        if buff.wr_twins ~= nil then
            DismissTwins(buff)
        end
    end
end)

--------------------------------------------------------------------------
-- Darkness on Abigail: whoever dies cursed passes the curse on.

local function SpreadCurse(victim, source)
    local wendy = source:HasTag("abigail") and source._playerlink or source
    if wendy == nil or not wendy:IsValid() or wendy.components.wr_bond == nil then
        return -- another player's sisters without this mod's bond
    end
    local pos = victim:GetPosition()
    -- A beat later, so a chain of deaths is seen as a chain.
    G.TheWorld:DoTaskInTime(WR.CURSE_SPREAD_DELAY, function()
        if not wendy:IsValid() then
            return
        end
        local attacker = source:IsValid() and not source:IsInLimbo() and source or wendy
        SpawnPrefab("shadow_puff_large_front").Transform:SetPosition(pos:Get())
        WR_ForEachFoe(wendy, pos, WR.CURSE_SPREAD_RADIUS, nil, function(foe)
            Curse(foe, attacker, WR.CURSE_SPREAD_TIME) -- first: if this kills it, it spreads again
            foe.components.combat:GetAttacked(attacker, 0, nil, nil, { planar = WR.CURSE_SPREAD_DAMAGE })
        end)
    end)
end

AddPrefabPostInit("abigail_vex_shadow_debuff", function(inst)
    local debuff = inst.components.debuff
    if debuff == nil then
        return
    end

    local function Rest() -- keeps a longer curse from being cut to 2 seconds
        if inst.wr_until ~= nil and inst.decaytimer ~= nil
            and inst.wr_until - GetTime() > G.GetTaskRemaining(inst.decaytimer) then
            inst.decaytimer:Cancel()
            inst.decaytimer = inst:DoTaskInTime(inst.wr_until - GetTime(), function() debuff:Stop() end)
        end
    end
    inst.wr_Hold = function(inst, time)
        inst.wr_until = math.max(inst.wr_until or 0, GetTime() + time)
        Rest()
    end

    local _onextendedfn = debuff.onextendedfn
    debuff.onextendedfn = function(...)
        _onextendedfn(...)
        Rest()
    end

    local _onattachedfn = debuff.onattachedfn
    debuff.onattachedfn = function(inst, target, symbol, offset, data, buffer, ...)
        -- First, because the vanilla listener ends the curse.
        if buffer ~= nil then
            inst:ListenForEvent("death", function()
                if not inst.wr_spread and buffer:IsValid() then
                    inst.wr_spread = true
                    SpreadCurse(target, buffer)
                end
            end, target)
        end
        return _onattachedfn(inst, target, symbol, offset, data, buffer, ...)
    end
end)

--------------------------------------------------------------------------
-- Light on Wendy: a private moon that fills by itself. Once full it waits for
-- a fight, falls all around her and starts over.

local FULL_MOON = 4 -- the last phase of the wr_moon prefab

local function DropMoon(wendy)
    local pos = wendy:GetPosition()
    local moonfall = SpawnPrefab("wr_moonfall")
    moonfall.Transform:SetPosition(pos.x, 0, pos.z)
    moonfall:Fall(WR.DRINK_MOON_RADIUS, function()
        if wendy:IsValid() then
            WR_ForEachFoe(wendy, pos, WR.DRINK_MOON_RADIUS, wendy.components.wr_bond.lastmark, function(foe)
                foe.components.combat:GetAttacked(wendy, 0, nil, nil, { planar = WR.DRINK_MOON_DAMAGE })
            end)
        end
        moonfall:DoTaskInTime(WR.DRINK_MOON_LINGER, moonfall.Finish)
    end)
end

WR_OnWendyDrink("lunar", function(tunings)
    tunings.DURATION_PLAYER = WR.DRINK_MOON_TIME
    tunings.fx_player = "ghostlyelixir_player_lunar_fx"
    tunings.dripfx_player = "ghostlyelixir_player_lunar_dripfx"
    tunings.ONAPPLY_PLAYER = function(buff, wendy)
        EndWithWreath(buff, wendy)
        local moon = SpawnPrefab("wr_moon")
        moon.entity:SetParent(wendy.entity)
        buff.wr_moon = moon

        -- Full a bit early, so that falling fits in DRINK_MOON_TIME_TO_FALL too.
        local filltime = WR.DRINK_MOON_TIME_TO_FALL - .8
        local since = GetTime()
        buff:DoPeriodicTask(.25, function()
            local phase = math.min(FULL_MOON, math.floor(FULL_MOON * (GetTime() - since) / filltime))
            moon:SetPhase(phase)
            if phase == FULL_MOON and InCombat(wendy) then
                local foes = 0
                WR_ForEachFoe(wendy, wendy:GetPosition(), WR.DRINK_MOON_RADIUS, wendy.components.wr_bond.lastmark, function() foes = foes + 1 end)
                if foes > 0 then -- not wasted when the fight is already over
                    since = GetTime()
                    moon:SetPhase(0)
                    DropMoon(wendy)
                end
            end
        end)
    end
    tunings.ONDETACH_PLAYER = function(buff)
        if buff.wr_moon ~= nil and buff.wr_moon:IsValid() then
            buff.wr_moon:Remove()
        end
    end
end)

--------------------------------------------------------------------------
-- Light on Abigail: every few of her blows burst.

AddPrefabPostInit("abigail", function(inst)
    if not G.TheWorld.ismastersim then
        return
    end
    local last, blows = nil, 0
    inst:ListenForEvent("onhitother", function(inst, data)
        local target = data ~= nil and data.target or nil
        local now = GetTime()
        if target == nil or not data.from_doattack or not target:IsValid()
            or (last ~= nil and now - last < WR.BOND_MIN_INTERVAL) then -- one swing, many hits
            return
        end
        last = now

        local wendy = inst._playerlink
        if wendy == nil then
            return
        end
        local elixir = inst:GetDebuff("super_elixir_buff")
        if elixir == nil or elixir.prefab ~= "ghostlyelixir_lunar_buff" then
            blows = 0
            return
        end
        blows = blows + 1
        if blows >= (inst:HasTag("gestalt") and WR.BURST_BLOWS_GESTALT or WR.BURST_BLOWS) then
            blows = 0
            local pos = target:GetPosition()
            local burst = SpawnPrefab("wr_burst")
            burst.Transform:SetPosition(pos:Get())
            burst.radius:set(WR.BURST_RADIUS)
            SpawnPrefab("abigail_gestalt_hit_fx").Transform:SetPosition(pos:Get())
            WR_ForEachFoe(wendy, pos, WR.BURST_RADIUS, target, function(foe)
                foe.components.combat:GetAttacked(inst, 0, nil, nil, { planar = WR.BURST_DAMAGE })
            end)
        end
    end)
end)
