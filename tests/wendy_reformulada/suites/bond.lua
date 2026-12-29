local PART = 1
local G = GLOBAL
local Sleep, Spawn, Now = G.Sleep, G.SpawnPrefab, G.GetTime
local function check(name, ok, info) print(string.format("WRTEST %s %s | %s", ok and "PASS" or "FAIL", name, tostring(info))) end
local function near(a, b, e) return math.abs(a - b) <= (e or 0.01) end
local function run()
    local map = G.TheWorld.Map
    local portal; for _, v in pairs(G.Ents) do if v.prefab == "multiplayer_portal" then portal = v end end
    local ox, _, oz = portal.Transform:GetWorldPosition(); ox = ox + 8
    G.TheWorld:PushEvent("ms_setphase", "day"); Sleep(.3)
    local function wendy(id, x, z)
        local w = Spawn("wendy"); w.userid = id; w.entity:SetCanSleep(false); w.Transform:SetPosition(x, 0, z)
        w.components.hunger:Pause(); w.components.grue:AddImmunity("t"); w.components.temperature:SetTemp(30); Sleep(1)
        local gb = w.components.ghostlybond; gb:Summon(Spawn("abigail_flower")); local a = gb.ghost
        a.entity:SetCanSleep(false); Sleep(.2); a.sg:GoToState("idle"); a:SetBrain(nil); a.components.health:StopRegen()
        a.components.aura:Enable(false); a.components.health:SetMaxHealth(600); a.components.health:SetPercent(1)
        return w, a, w.components.wr_bond
    end
    local w, a, b = wendy("TEST", ox, oz)
    local said; w.components.talker.Say = function(_, s) said = s end
    local R = G.STRINGS.WR_BOND.REASONS
    local rpc = G.GetModRPCHandler("wendy_reformulada", "fusion")
    local function press() w.wr_last_fusion = nil; said = nil; rpc(w) end
    local function count(p) local n = 0; for _, v in pairs(G.Ents) do if v.prefab == p then n = n + 1 end end return n end
    local function swing(t) w.components.combat.laststartattacktime = nil; w.components.combat:DoAttack(t) end
    local function lost(s) return s.components.health.maxhealth - s.components.health.currenthealth end
    local function dummy(dx, dz, prefab)
        local s = Spawn(prefab or "spider"); s:SetBrain(nil); s.entity:SetCanSleep(false); if s.components.sleeper then s:RemoveComponent("sleeper") end
        s.components.health:SetMaxHealth(50000); s.components.combat:SetRetargetFunction(nil); s.components.combat:SetKeepTargetFunction(function() return false end)
        s.Transform:SetPosition(ox + dx, 0, oz + (dz or 0)); return s
    end
    local s1, s2 = dummy(2), dummy(2, 1)
    local function whit(t) t.components.combat:GetAttacked(w, 1) end
    local function ahit(t) t.components.combat:GetAttacked(a, 1) end
    local h = w.components.health; local h0, wx, wz
    if PART == 1 then
    check("starts at 0", b:Get() == 0 and w._wr_bond:value() == 0, b:Get())
    ahit(s1); check("abigail alone: no gain", b:Get() == 0, b:Get())
    whit(s1); ahit(s2); check("other target: no gain", b:Get() == 0, b:Get())
    ahit(s1); check("+4", b:Get() == 4 and w._wr_bond:value() == 4, b:Get())
    whit(s2); ahit(s2); check("once per swing", b:Get() == 4, b:Get())
    Sleep(2.1); ahit(s1); check("window of 2 s", b:Get() == 4, b:Get())
    -- the real aura, with Wendy hitting all the time
    b:Set(0); a.Transform:SetPosition(ox + 1, 0, oz); a.components.aura:Enable(true)
    local t0 = Now(); while Now() - t0 < 5.2 do whit(s1); Sleep(.4) end
    check("real aura ~4/s", b:Get() >= 16 and b:Get() <= 24, b:Get()); a.components.aura:Enable(false)
    Spawn("ghostlyelixir_attack").components.ghostlyelixir:Apply(w, a); b.lastgain = nil; b:Set(0); whit(s1); ahit(s1); check("nostrum +6", b:Get() == 6, b:Get())
    a:RemoveDebuff("elixir_buff"); b:Set(50.5); check("synced as whole number", w._wr_bond:value() == 50, w._wr_bond:value()); b:Set(120); check("cap 100", b:Get() == 100, b:Get())
    b:Set(90); b:TouchCombat(); Sleep(9.5); check("holds 10 s", b:Get() == 90, b:Get()); Sleep(3.5); check("then -2/s", b:Get() <= 86 and b:Get() >= 83, b:Get())
    b:Set(100); b.lastcombat = nil; Sleep(1); check("full: it waits", b:Get() == 100, b:Get())
    -- the key
    b:Set(99); press(); check("99: refused", b:Get() == 99 and not b:IsFused() and said == R.NOBOND, said)
    b:Set(100); w.sg:AddStateTag("jumping"); press(); w.sg:RemoveStateTag("jumping"); check("not in the middle of a jump", not b:IsFused() and said == R.BUSY, said)
    local gb = w.components.ghostlybond
    local spear = Spawn("spear"); w.components.inventory:Equip(spear); s1.components.combat:SetTarget(w); s2.components.combat:SetTarget(w)
    a.Transform:SetPosition(ox - 6, 0, oz); w.Physics:Teleport(ox, 0, oz); local speed = w.components.locomotor:GetRunSpeed()
    press(); t0 = Now()
    check("fused: abigail inside wendy", b:IsFused() and a.inlimbo and a.entity:GetParent() == w and w._wr_fused:value() and said == R.FUSED, said)
    check("the flower can't call her", not w:HasTag("ghostfriend_summoned") and not w:HasTag("ghostfriend_notsummoned"), "")
    check("arms open, her shape behind, a soul crossing", w.sg.currentstate.name == "wr_strike" and w.AnimState:IsCurrentAnimation("wendy_recall_pst") and count("wr_fusion") == 1 and count("wr_spirit") == 1, w.sg.currentstate.name)
    check("30% faster", near(w.components.locomotor:GetRunSpeed(), speed * 1.3), w.components.locomotor:GetRunSpeed())
    h0 = h.currenthealth; w.components.combat:GetAttacked(s1, 10); check("safe for a moment", h.currenthealth == h0, h.currenthealth); Sleep(.6); w.components.combat:GetAttacked(s1, 10); check("0.5 s only", h.currenthealth < h0, h.currenthealth); h:SetPercent(1)
    -- blows
    local neutral = dummy(2, -1, "beefalo"); for _, s in ipairs({ s1, s2, neutral }) do s.components.health:SetPercent(1); s:RemoveDebuff("abigail_vex_debuff") end
    if w.sg:HasStateTag("busy") then w.sg:GoToState("idle") end
    local mine, hers = w.components.combat:CalcDamage(s1, spear), a.components.combat:CalcDamage(s1); swing(s1)
    check("wendy's blow plus abigail's", near(lost(s1), mine + hers, .1) and hers >= 20, lost(s1) .. " = " .. mine .. " + " .. hers); check("abigail's on those around", near(lost(s2), hers, .1), lost(s2)); check("neutral ones left out", lost(neutral) == 0, lost(neutral))
    check("abigail's curse on both", s1:HasDebuff("abigail_vex_debuff") and s2:HasDebuff("abigail_vex_debuff"), ""); check("the bar doesn't grow", b:Get() < 100, b:Get())
    check("enemies stay after wendy", s1.components.combat.target == w, s1.components.combat.target)
    s2.components.health:SetPercent(1); w.components.combat.areahitrange = 3; Sleep(.3); swing(s1); w.components.combat.areahitrange = nil; local l = lost(s2); check("one echo for each swing", l < 2 * (mine + hers) * 1.5, l)
    local s0 = lost(s1); s1.components.combat:GetAttacked(w, 5); check("elixir damage has no echo", lost(s1) - s0 <= 6, lost(s1) - s0)
    -- through enemies
    local function walk() w.Physics:Teleport(ox - 8, 0, oz); if w.sg:HasStateTag("busy") then w.sg:GoToState("idle") end; w:ForceFacePoint(ox, 0, oz); w.Physics:SetMotorVel(8, 0, 0); Sleep(.75); w.Physics:Stop(); return w.Transform:GetWorldPosition() - ox end
    local giant = Spawn("beefalo"); giant:SetBrain(nil); giant.entity:SetCanSleep(false); giant.Physics:SetMass(0); giant.Transform:SetPosition(ox - 5.5, 0, oz); Sleep(.1)
    local through = walk(); check("walks through creatures", through > -4.5, through)
    while b:IsFused() and Now() - t0 < 18 do Sleep(0) end; check("lasts 15 s", near(Now() - t0, 15, .4), Now() - t0)
    Sleep(1); local stopped = walk(); check("bumps into them again", stopped < through - .5, stopped); giant:Remove(); neutral:Remove()
    check("speed back", near(w.components.locomotor:GetRunSpeed(), speed), w.components.locomotor:GetRunSpeed()); check("shape gone, bar empty", count("wr_fusion") == 0 and b:Get() == 0, b:Get())
    -- parting early
    a:SetBrain(nil); w.Physics:Teleport(ox, 0, oz); Sleep(1); for _, s in ipairs({ s1, s2 }) do s.components.health:SetPercent(1); s:RemoveDebuff("abigail_vex_debuff"); s.components.combat:SetTarget(w) end
    w.sg:GoToState("idle"); b:Set(100); press(); check("again", b:IsFused(), said); Sleep(1); if w.sg:HasStateTag("busy") then w.sg:GoToState("idle") end
    rpc(w); w.wr_last_fusion = Now(); rpc(w); check("double press does one thing", not b:IsFused() and b:Get() == 0, b:Get())
    check("abigail is out, howling", not a.inlimbo and a.entity:GetParent() == nil and a:IsNear(w, 1) and gb.summoned and w:HasTag("ghostfriend_summoned") and a.sg.currentstate.name == "wr_howl", a.sg.currentstate.name)
    check("the burst: 150 to each", near(lost(s1), 150, .1) and near(lost(s2), 150, .1) and count("wr_burst") == 1, lost(s1) .. " " .. lost(s2)); check("they panic", s1.components.hauntable.panic, "")
    check("wendy throws the flower up", w.AnimState:IsCurrentAnimation("wendy_channel_pst"), w.sg.currentstate.name); check("her aura is back", a.components.aura.active, "")
    a.components.aura:Enable(false); Sleep(1); if w.sg:HasStateTag("busy") then w.sg:GoToState("idle") end
    -- while she can't let go, it waits
    b:Set(100); press(); Sleep(.5); if w.sg:HasStateTag("busy") then w.sg:GoToState("idle") end; b:Set(1); w:Hide(); Sleep(1); check("out of sight: waits", b:IsFused() and b:Get() == 0, ""); w:Show(); Sleep(.6); check("then parts", not b:IsFused() and not a.inlimbo, "")
    end
    if PART == 2 then
    local ah, gb = a.components.health, w.components.ghostlybond
    local function idle() if w.sg:HasStateTag("busy") then w.sg:GoToState("idle") end end
    -- with her elixirs
    Spawn("ghostlyelixir_lunar").components.ghostlyelixir:Apply(w, a); s1.components.combat:SetTarget(w); w.components.inventory:Equip(Spawn("spear"))
    b:Set(100); press(); Sleep(.5); idle(); local bursts = 0; for _ = 1, 5 do swing(s1); if count("wr_burst") > 0 then bursts = 1 end; Sleep(.45) end; check("her elixir of light goes on", bursts == 1, bursts)
    b:Set(30); Spawn("ghostlyelixir_revive"):Remove(); idle(); press(); Sleep(1); a.components.aura:Enable(false); a.sg:GoToState("idle")
    -- lunar form
    a:SetToGestalt(); b:Set(100); idle(); press(); Sleep(.6); idle(); press(); check("lunar form: comes back without the aura", not b:IsFused() and not a.components.aura.active and a:HasTag("gestalt"), ""); Sleep(1); a:SetToNormal(); a.components.aura:Enable(false); a.sg:GoToState("idle")
    -- transparent when it starts
    idle(); a:PushEvent("do_ghost_escape"); b:Set(100); press(); Sleep(.6); idle(); press(); check("escape order undone", not a:HasTag("notarget") and not a.inlimbo, ""); Sleep(1); a.components.aura:Enable(false); a.sg:GoToState("idle")
    -- hands full
    idle(); local rock = Spawn("cavein_boulder"); w.components.inventory:Equip(rock); w.sg:GoToState("idle"); b:Set(100); press(); check("hands full: no gesture", b:IsFused() and w.AnimState:IsCurrentAnimation("heavy_idle"), ""); Sleep(.4); w.components.inventory:DropItem(rock); rock:Remove(); idle()
    -- saved while fused
    b:Set(60); local rec = w:GetSaveRecord(); check("saved with her in the flower", rec.data.ghostlybond.ghostinlimbo == true and near(rec.data.wr_bond.value, 60, .6), rec.data.wr_bond.value)
    b:Break(); check("broken off: no burst", not a.inlimbo and a.sg.currentstate.name == "idle" and b:Get() == 0, a.sg.currentstate.name); a.components.aura:Enable(false)
    -- two Wendys
    local w2, a2, b2 = wendy("TEST2", ox + 3, oz + 3); b:Set(20); b2:Set(0); whit(s1); a2.components.combat:DropTarget(); s1.components.combat:GetAttacked(a2, 1); check("separate bars", b2:Get() == 0 and b:Get() == 20, b2:Get()); w2:Remove()
    -- save
    b:Set(37); rec = w:GetSaveRecord(); check("saved", rec.data.wr_bond and near(rec.data.wr_bond.value, 37, .6), rec.data.wr_bond and rec.data.wr_bond.value)
    b:OnLoad({ value = 12 }); check("loaded", b:Get() == 12 and w._wr_bond:value() == 12, b:Get())
    -- hud, built with a stand-in for the status panel
    w.HUD = { inst = G.CreateEntity(), HasInputFocus = function() return false end }
    local S = G.require("widgets/statusdisplays"); local ok, ui = G.pcall(S, w)
    check("status panel builds", ok, ui)
    if ok then
        local B = ui.wr_bondbadge; b:Set(42); b:TouchCombat(); Sleep(.2)
        check("badge = server = netvar = 42", B.num:GetString() == "42" and w._wr_bond:value() == 42 and b:Get() == 42, B.num:GetString())
        local pulses = 0; local _p = B.PulseGreen; B.PulseGreen = function(...) pulses = pulses + 1; return _p(...) end
        b:Set(50); Sleep(.2); b:Set(100); Sleep(.2); check("pulse when it is full", pulses == 1, pulses)
        ui:ShowStatusNumbers(); check("number shown", B.num.shown, ""); ui:HideStatusNumbers()
        ui:SetGhostMode(true); check("hidden as ghost", not B.shown, ""); ui:SetGhostMode(false); check("shown again", B.shown, ""); ui:Kill()
    end
    w.HUD = nil
    -- arrival with a strong bond
    local g1, g2 = Spawn("gravestone"), Spawn("gravestone"); g1.Transform:SetPosition(ox, 0, oz + 6); g2.Transform:SetPosition(ox - 6, 0, oz - 6)
    for _, g in ipairs({ g1, g2 }) do g.components.wr_passage:SetOwner("TEST"); g.components.wr_passage:SetAwake(true) end
    local function trip(v) w.Physics:Teleport(ox + 1, 0, oz + 6); w.components.wr_traveler.readytime = nil; w.components.wr_traveler.lasthurt = nil; w.components.sanity:SetPercent(1); w.components.inventory:GiveItem(Spawn("ghostflower")); b:Set(v); b:TouchCombat()
        G.GetModRPCHandler("wendy_reformulada", "choose")(w, g1.components.wr_passage.id, g2.components.wr_passage.id); local scared
        local t = Now(); while Now() - t < 6 do if a.sg.currentstate.name == "scare" then scared = w.sg.currentstate.name end; Sleep(0) end; return scared end
    local sc = trip(50); check("bond 50: abigail scares, bar kept", sc ~= nil and b:Get() == 50 and a:IsNear(g2, 6), sc)
    a.sg:GoToState("idle"); check("bond 49: no scare", trip(49) == nil and w:IsNear(g2, 6), b:Get())
    -- deaths
    idle(); a.components.aura:Enable(false); a.sg:GoToState("idle"); b:Set(80); ah:Kill(); Sleep(.2); check("abigail dies: 0", b:Get() == 0 and w._wr_bond:value() == 0, b:Get())
    Sleep(1); a.sg:GoToState("dissipated"); b:Set(100); press(); check("without abigail: refused", b:Get() == 100 and said == R.NOABIGAIL, said)
    gb:Summon(Spawn("abigail_flower")); a.sg:GoToState("idle"); gb:SummonComplete(); idle(); press(); check("works again", b:IsFused(), said)
    ah:SetVal(0); a:PushEvent("death"); Sleep(.2); check("she dies inside: parted, gone", not b:IsFused() and a.entity:GetParent() == nil and not gb.summoned, a.sg.currentstate.name)
    Sleep(1); a.sg:GoToState("dissipated"); gb:Summon(Spawn("abigail_flower")); a.sg:GoToState("idle"); gb:SummonComplete(); idle(); b:Set(100); press(); check("and again", b:IsFused(), said); Sleep(.6)
    h:Kill(); Sleep(.2); check("wendy dies: parted, abigail recalled", b:Get() == 0 and not b:IsFused() and not a.inlimbo and not gb.summoned and count("wr_fusion") == 0, table.concat({ b:Get(), tostring(b:IsFused()), tostring(a.inlimbo), tostring(gb.summoned), count("wr_fusion"), tostring(h:IsDead()), a.sg.currentstate.name }, " ")); press(); check("dead: nothing", said == nil, said)
    end
    print("WRTEST DONE")
end
AddSimPostInit(function() G.TheWorld:DoTaskInTime(2, function() G.StartThread(run) end) end)
