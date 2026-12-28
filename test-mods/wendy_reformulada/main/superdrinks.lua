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

--------------------------------------------------------------------------
-- Darkness on Wendy: a twin made of shadow repeats each of her blows.

WR_OnWendyDrink("shadow", function(tunings)
    tunings.DURATION_PLAYER = WR.DRINK_TWIN_TIME
    tunings.fx_player = "ghostlyelixir_player_shadow_fx"
    tunings.dripfx_player = "ghostlyelixir_player_shadow_dripfx"
    tunings.ONAPPLY_PLAYER = function(buff, wendy)
        EndWithWreath(buff, wendy)
        buff:ListenForEvent("onhitother", function(_, data)
            -- from_doattack: her own swings, not the twin's or a spirit's.
            local target = data ~= nil and data.from_doattack and data.target or nil
            local now = GetTime()
            if target == nil or not target:IsValid() or target.components.combat == nil
                or target:HasTag("wall") or target:HasTag("structure")
                or (buff.wr_last_twin ~= nil and now - buff.wr_last_twin < WR.DRINK_TWIN_INTERVAL) then
                return
            end
            buff.wr_last_twin = now

            -- Across the target from Wendy.
            local x, _, z = target.Transform:GetWorldPosition()
            local wx, _, wz = wendy.Transform:GetWorldPosition()
            local dist = math.sqrt(G.distsq(x, z, wx, wz))
            local reach = target:GetPhysicsRadius(0) + 1.3
            local dx, dz = 1, 0
            if dist > .1 then
                dx, dz = (x - wx) / dist, (z - wz) / dist
            end
            local twin = SpawnPrefab("wr_twin")
            twin.Transform:SetPosition(x + dx * reach, 0, z + dz * reach)
            twin:ForceFacePoint(x, 0, z)
            twin:CopyWeapon(wendy)

            local damage = math.max(WR.DRINK_TWIN_MIN, (data.damage or 0) * WR.DRINK_TWIN_MULT)
            twin:DoTaskInTime(WR.DRINK_TWIN_DELAY, function()
                if wendy:IsValid() and CanCurse(target) and wendy.components.combat:CanTarget(target) then
                    twin.SoundEmitter:PlaySound("dontstarve/wilson/attack_whoosh")
                    target.components.combat:GetAttacked(wendy, 0, nil, nil, { planar = damage })
                    Curse(target, wendy, WR.DRINK_TWIN_CURSE_TIME)
                end
            end)
        end, wendy)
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
-- Light on Wendy: a private moon that both sisters fill with their blows.
-- Full, it falls on the last one hit and leaves a circle of moonlight.

local function Moonlight(wendy, pos, target)
    local moonfall = SpawnPrefab("wr_moonfall")
    moonfall.Transform:SetPosition(pos.x, 0, pos.z)
    moonfall:Fall(WR.DRINK_MOON_RADIUS, function()
        if not wendy:IsValid() then
            moonfall:Finish()
            return
        end
        WR_ForEachFoe(wendy, pos, WR.DRINK_MOON_RADIUS, target, function(foe)
            foe.components.combat:GetAttacked(wendy, 0, nil, nil, { planar = WR.DRINK_MOON_DAMAGE })
        end)

        local ticks = 0
        moonfall:DoPeriodicTask(1, function()
            ticks = ticks + 1
            if ticks > WR.DRINK_MOONLIGHT_TIME or not wendy:IsValid() then
                if not moonfall.wr_done then
                    moonfall.wr_done = true
                    moonfall:Finish()
                end
                return
            end
            for sister, heal in pairs({ [wendy] = WR.DRINK_MOONLIGHT_HEAL_WENDY, [WR_GetAbigail(wendy) or 0] = WR.DRINK_MOONLIGHT_HEAL_ABIGAIL }) do
                if sister ~= 0 and not sister.components.health:IsDead()
                    and sister:GetDistanceSqToPoint(pos) <= WR.DRINK_MOON_RADIUS ^ 2 then
                    sister.components.health:DoDelta(heal, true, "wr_moonfall")
                end
            end
            WR_ForEachFoe(wendy, pos, WR.DRINK_MOON_RADIUS, nil, function(foe)
                foe.components.combat:GetAttacked(wendy, 0, nil, nil, { planar = WR.DRINK_MOONLIGHT_DAMAGE })
            end)
        end)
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
        local charge = 0

        -- Also called for Abigail, below.
        wendy.wr_FillMoon = function(target)
            charge = charge + 1
            if charge >= WR.DRINK_MOON_HITS then
                charge = 0
                Moonlight(wendy, target:GetPosition(), target)
            end
            moon:SetPhase(math.floor(charge * 5 / WR.DRINK_MOON_HITS))
        end
        buff:ListenForEvent("onhitother", function(_, data)
            if data ~= nil and data.from_doattack and data.target ~= nil and data.target:IsValid()
                and data.target.components.health ~= nil
                and not data.target:HasTag("wall") and not data.target:HasTag("structure") then
                wendy.wr_FillMoon(data.target)
            end
        end, wendy)
    end
    tunings.ONDETACH_PLAYER = function(buff, wendy)
        wendy.wr_FillMoon = nil
        if buff.wr_moon ~= nil and buff.wr_moon:IsValid() then
            buff.wr_moon:Remove()
        end
    end
end)

--------------------------------------------------------------------------
-- Abigail's blows: they fill Wendy's moon and, under her own elixir of light,
-- every few of them burst.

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
        if wendy.wr_FillMoon ~= nil then
            wendy.wr_FillMoon(target)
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
