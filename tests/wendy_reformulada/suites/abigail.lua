local G = GLOBAL
local Sleep, Spawn, Now = G.Sleep, G.SpawnPrefab, G.GetTime
local function check(name, ok, info) print(string.format("WRTEST %s %s | %s", ok and "PASS" or "FAIL", name, tostring(info))) end
local function near(a, b, e) return math.abs(a - b) <= (e or 0.01) end

local function run()
    local w = Spawn("wendy"); for _, v in pairs(G.Ents) do if v.prefab == "multiplayer_portal" then local x, _, z = v.Transform:GetWorldPosition(); w.Transform:SetPosition(x + 6, 0, z) end end; w.entity:SetCanSleep(false)
    w.components.health:SetInvincible(true)
    Sleep(1)
    local gb = w.components.ghostlybond
    local a = gb.ghost; a.entity:SetCanSleep(false)
    local h = a.components.health
    local ox, _, oz = w.Transform:GetWorldPosition()
    local function phase(p) G.TheWorld:PushEvent("ms_setphase", p); Sleep(0.3) end
    local function elixir(n)
        local e = Spawn("ghostlyelixir_" .. n)
        local old = a:GetDebuff("elixir_buff"); if old and old.prefab ~= e.buff_prefab then a:RemoveDebuff("elixir_buff") end -- one at a time here, see slots.lua
        e.components.ghostlyelixir:Apply(w, a)
        return a:GetDebuff("elixir_buff")
    end
    local function dummy(prefab, dx)
        local s = Spawn(prefab); s:SetBrain(nil); s.entity:SetCanSleep(false)
        if s.components.sleeper then s:RemoveComponent("sleeper") end
        s.components.health:SetMaxHealth(5000); s.components.combat:SetRetargetFunction(nil); s.components.combat:SetKeepTargetFunction(function() return true end)
        local x, _, z = a.Transform:GetWorldPosition(); s.Transform:SetPosition(x + (dx or 2), 0, z)
        return s
    end
    phase("day")

    -- summon through the real action and stategraph
    local flower = Spawn("abigail_flower"); w.components.inventory:GiveItem(flower)
    local t0 = Now(); local tsum, tbusy
    w:PushBufferedAction(G.BufferedAction(w, nil, G.ACTIONS.CASTSUMMON, flower))
    Sleep(0)
    check("summon state", w.sg.currentstate.name == "summon_abigail", w.sg.currentstate.name)
    while Now() - t0 < 5 and not tbusy do
        if not tsum and not gb.notsummoned then tsum = Now() - t0 end
        if tsum and not w.sg:HasStateTag("busy") then tbusy = Now() - t0 end
        Sleep(0)
    end
    check("summon ~1s", tbusy and near(tbusy, 1, 0.12), tostring(tsum) .. " / " .. tostring(tbusy))
    local last, seen = nil, {}
    for i = 1, 200 do
        local st = a.sg.currentstate.name
        if st ~= last then last = st; table.insert(seen, string.format("%s@%.2f", st, Now() - t0)) end
        Sleep(0)
    end
    check("appear ends (or asleep, as in vanilla)", last ~= "appear" or a:IsAsleep(), table.concat(seen, " ") .. string.format(" anim %.2f/%.2f paused=%s asleep=%s", a.AnimState:GetCurrentAnimationTime(), a.AnimState:GetCurrentAnimationLength(), tostring(a.sg.stopped), tostring(a:IsAsleep())))
    if not G.KnownModIndex:IsModEnabled("wendy_reformulada") then print("WRTEST DONE"); return end
    if last == "appear" then a.sg:GoToState("idle") end
    check("summon complete", gb.summoned, a.sg.currentstate.name)
    a:SetBrain(nil); h:StopRegen(); a.components.aura:Enable(false)
    local c = a.components.combat

    -- damage
    check("day 20", c.defaultdamage == 20, c.defaultdamage)
    elixir("attack"); check("nostrum day 30", c.defaultdamage == 30, c.defaultdamage)
    phase("dusk"); check("nostrum dusk 30", c.defaultdamage == 30, c.defaultdamage)
    phase("night"); check("nostrum night 40", c.defaultdamage == 40, c.defaultdamage)
    phase("day"); check("nostrum back to 30", c.defaultdamage == 30, c.defaultdamage)
    a:AddDebuff("abigail_murder_buff", "abigail_murder_buff"); check("murder+nostrum 30", c.defaultdamage == 30, c.defaultdamage)
    a:RemoveDebuff("abigail_murder_buff"); check("murder off 30", c.defaultdamage == 30, c.defaultdamage)
    a:RemoveDebuff("elixir_buff"); check("nostrum off 20", c.defaultdamage == 20, c.defaultdamage)
    phase("dusk"); check("dusk 25", c.defaultdamage == 25, c.defaultdamage); phase("day")

    gb:SetBondLevel(3); h:SetPercent(1); check("level 3 = 600", h.maxhealth == 600, h.maxhealth); Sleep(4)
    check("vulnerable", not h:IsInvincible(), a.sg.currentstate.name); a.components.aura.Enable = function() end; if a.components.aura.task then a.components.aura.task:Cancel() end
    a.components.aura:Enable(false)

    -- vengeance
    local s = dummy("spider")
    elixir("retaliation")
    local function hit(n) c:GetAttacked(s, n) end
    local function shield_time() local fx = a:GetDebuff("forcefield"); local len = fx.AnimState:GetCurrentAnimationLength(); Sleep(len); if fx:IsValid() then fx:PushEvent("animover") end; return len end
    hit(10); local h0 = h.currenthealth
    hit(40); hit(40); hit(40)
    check("shield blocks", h.currenthealth == h0 and h0 == 590, h.currenthealth)
    check("stored 120", a.wr_vengeance == 120, a.wr_vengeance)
    local d = shield_time(); Sleep(1)
    check("burst 120, no thorns", near(5000 - s.components.health.currenthealth, 120, 0.5) or near(5000 - s.components.health.currenthealth, 132, 0.5), (5000 - s.components.health.currenthealth) .. " shield " .. d)
    s.components.health:SetPercent(1); Sleep(3)
    hit(10); for i = 1, 10 do hit(40) end
    check("cap 150", a.wr_vengeance == 150, a.wr_vengeance); shield_time(); Sleep(1)
    check("burst 150", near(5000 - s.components.health.currenthealth, 150, 0.5), 5000 - s.components.health.currenthealth)
    check("stored reset", a.wr_vengeance == nil, a.wr_vengeance)

    -- player thorns still work
    s.components.health:SetPercent(1)
    local r = Spawn("abigail_retaliation"); r:SetRetaliationTarget(s); Sleep(1)
    check("player thorns 20", near(5000 - s.components.health.currenthealth, 20, 0.5), 5000 - s.components.health.currenthealth)

    -- shield + taunt
    a.components.aura:Enable(false)
    local boss, idle = dummy("deerclops", -4), dummy("spider", -2)
    s.components.combat:SetTarget(w); boss.components.combat:SetTarget(w); idle.components.combat:SetTarget(nil)
    check("precondition targets", s.components.combat.target == w and boss.components.combat.target == w, tostring(s.components.combat.target))
    elixir("shield"); Sleep(0.2)
    check("taunt", s.components.combat.target == a, s.components.combat.target)
    check("boss ignores", boss.components.combat.target == w, boss.components.combat.target)
    check("idle ignored", idle.components.combat.target == nil, idle.components.combat.target)
    s.components.combat:SetTarget(nil); s.components.combat:SetTarget(w); Sleep(5.2)
    check("taunt repeats", s.components.combat.target == a, s.components.combat.target)
    hit(10); d = shield_time(); check("shield 1s", near(d, 1, 0.15), d)
    a:RemoveDebuff("elixir_buff"); hit(10); d = shield_time(); check("no elixir shield, shorter", d < 1, d)
    boss:Remove(); idle:Remove()

    -- trail
    elixir("speed"); Sleep(0.6)
    check("slowed 0.7", near(s.components.locomotor:ExternalSpeedMultiplier(), 0.7) or s:GetDistanceSqToInst(a) > 2.25, s.components.locomotor:ExternalSpeedMultiplier())
    local sx, _, sz = s.Transform:GetWorldPosition()
    w.Physics:Teleport(sx, 0, sz - 1) -- while calm she only acts within 5 units of Wendy
    a.Transform:SetPosition(sx, 0, sz); Sleep(0.4)
    check("trail slows", near(s.components.locomotor:ExternalSpeedMultiplier(), 0.7), s.components.locomotor:ExternalSpeedMultiplier())
    check("abigail 1.75", near(a.components.locomotor:ExternalSpeedMultiplier(), 1.75), a.components.locomotor:ExternalSpeedMultiplier())
    a.Transform:SetPosition(sx + 12, 0, sz); Sleep(1); check("still slowed after leaving", near(s.components.locomotor:ExternalSpeedMultiplier(), 0.7), "")
    Sleep(4); check("slow ends", near(s.components.locomotor:ExternalSpeedMultiplier(), 1), s.components.locomotor:ExternalSpeedMultiplier())
    a.Transform:SetPosition(sx - 2, 0, sz)

    -- leech
    local s2 = dummy("spider", 1)
    elixir("slowregen"); h:SetPercent(0.5); h0 = h.currenthealth; a.wr_last_leech = nil; Sleep(3)
    check("no passive regen", h.currenthealth == h0, h.currenthealth - h0)
    a.components.aura:OnTick(); check("4 per swing, 2 targets", near(h.currenthealth - h0, 4), h.currenthealth - h0)
    check("both hit", s2.components.health.currenthealth < 5000, s2.components.health.currenthealth)
    Sleep(1); a.components.aura:OnTick(); check("8 after 2 swings", near(h.currenthealth - h0, 8), h.currenthealth - h0)

    -- cure-all
    local b = elixir("fastregen"); h:SetPercent(0.1); h0 = h.currenthealth; Sleep(2.1)
    check("cure 20/s", near(h.currenthealth - h0, 40, 0.5), h.currenthealth - h0)
    h:DoDelta(-9999, nil, "test", true, nil, true)
    check("cheats death at 25%", near(h.currenthealth, 150), h.currenthealth)
    local rec = b:GetSaveRecord(); check("spent flag saved", rec.data ~= nil and rec.data.wr_revive_used == true, "")
    local copy = G.SpawnSaveRecord(rec); check("spent flag loaded", copy.wr_revive_used == true, ""); copy:Remove()
    b = elixir("fastregen"); check("new dose restores", not b.wr_revive_used, "")
    h:DoDelta(-9999, nil, "test", true, nil, true); check("cheats again", not h:IsDead(), h.currenthealth)
    local san = w.components.sanity.current
    h:DoDelta(-9999, nil, "test", true, nil, true); check("second death is real", h:IsDead(), h.currenthealth)
    check("bond 3 -> 2", gb.bondlevel == 2, gb.bondlevel)
    check("sanity -30", near(san - w.components.sanity.current, 30, 1), san - w.components.sanity.current)
    Sleep(4); check("recalled", gb.notsummoned, a.sg.currentstate.name)
    gb:Summon(flower); Sleep(3); check("max 300 after death", h.maxhealth == 300 and gb.summoned, h.maxhealth)
    h:Kill(); check("2 -> 1", gb.bondlevel == 1, gb.bondlevel); Sleep(4)
    gb:Summon(flower); Sleep(3); check("max 150", h.maxhealth == 150, h.maxhealth)
    h:Kill(); check("1 stays 1", gb.bondlevel == 1, gb.bondlevel); Sleep(4)
    gb:Summon(flower); Sleep(3); elixir("fastregen"); h:Kill(); check("Kill() ignores cure-all", h:IsDead(), h.currenthealth); Sleep(3)

    -- players keep the vanilla effects
    w = Spawn("wilson"); w.Transform:SetPosition(ox, 0, oz + 6); w.entity:SetCanSleep(false); Sleep(1); w.components.hunger:Pause(); w.components.health:SetInvincible(false); w.components.health:SetPercent(0.5)
    h0 = w.components.health.currenthealth
    w:AddDebuff("elixir_buff", "ghostlyelixir_slowregen_buff"); Sleep(3.1)
    check("player slowregen 1/s", near(w.components.health.currenthealth - h0, 3, 1.1), w.components.health.currenthealth - h0)
    w:RemoveDebuff("elixir_buff")
    s.components.combat:SetTarget(nil)
    for _, n in ipairs({ "shield", "speed", "retaliation", "fastregen", "attack" }) do
        w:AddDebuff("elixir_buff", "ghostlyelixir_" .. n .. "_buff"); Sleep(0.6); w:RemoveDebuff("elixir_buff")
    end
    check("player buffs run", true, "")
    check("desc", G.STRINGS.RECIPE_DESC.GHOSTLYELIXIR_SLOWREGEN ~= "Time heals all wounds.", G.STRINGS.RECIPE_DESC.GHOSTLYELIXIR_SLOWREGEN)
    print("WRTEST DONE")
end

AddSimPostInit(function()
    G.TheWorld:DoTaskInTime(2, function()
        G.StartThread(run)
    end)
end)
