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
    local rpc = G.GetModRPCHandler("wendy_reformulada", "strike")
    local function strike(n, t) w.wr_last_strike = nil; said = nil; rpc(w, n, t) end
    local function dummy(dx, dz)
        local s = Spawn("spider"); s:SetBrain(nil); s.entity:SetCanSleep(false); if s.components.sleeper then s:RemoveComponent("sleeper") end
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
    b:TouchCombat(); t0 = Now(); Sleep(9.5); check("holds 10 s", b:Get() == 100, b:Get()); Sleep(3.5); check("then -2/s", b:Get() <= 96 and b:Get() >= 93, b:Get())
    -- costs
    b:Set(9); strike("twin", s1); check("twin 9: refused", b:Get() == 9 and said == R.NOBOND, said)
    strike("nope"); rpc(w, nil); rpc(w, 5, 5); check("bad rpc ignored", b:Get() == 9, "")
    -- twin
    b:Set(50); w.components.combat:SetTarget(nil); b.lastmark = nil; a.components.combat:SetTarget(nil)
    strike("twin", nil); check("no target", b:Get() == 50 and said == R.NOTARGET, said)
    strike("twin", a); check("not on abigail", b:Get() == 50, said)
    local pig = Spawn("wall_stone"); pig.Transform:SetPosition(ox - 3, 0, oz); strike("twin", pig); check("not on walls", b:Get() == 50, said); pig:Remove()
    a.Transform:SetPosition(ox - 4, 0, oz); local far = dummy(4)
    local hp = far.components.health.currenthealth
    strike("twin", far); check("twin paid, dashing", b:Get() == 40 and a.sg.currentstate.name == "abigail_attack_start", a.sg.currentstate.name)
    local base = 34 -- dmg check: same call with and without the bonus
    local sp = Spawn("spear"); w.components.inventory:Equip(sp)
    local d2 = w.components.combat:CalcDamage(s1); local hs = s1.components.health.currenthealth
    s1.components.combat:GetAttacked(w, d2, sp); local d1 = w.components.combat:CalcDamage(s1)
    check("2x once", near(d2, 2 * d1) and near(hs - s1.components.health.currenthealth, d2), d2 .. " " .. d1)
    t0 = Now(); while Now() - t0 < 3 and a.sg:HasStateTag("swoop") do Sleep(0) end
    check("dash reaches and hits", far.components.health.currenthealth < hp and a:GetDistanceSqToInst(far) < 16, math.sqrt(a:GetDistanceSqToInst(far))); check("aura back on", a.components.aura.active, a.sg.currentstate.name)
    a.components.aura:Enable(false); a.sg:GoToState("idle")
    b:Set(30); strike("twin", far); s1:RemoveDebuff("abigail_vex_debuff"); Sleep(2.7); local before = w.components.combat:CalcDamage(s1); Sleep(.4); s1:RemoveDebuff("abigail_vex_debuff"); check("bonus expires in 3 s", before >= 2 * d1 and near(w.components.combat:CalcDamage(s1), d1), before .. " " .. w.components.combat:CalcDamage(s1) .. " " .. d1)
    a.components.aura:Enable(false); a.sg:GoToState("idle")
    b:Set(60); w.wr_last_strike = nil; rpc(w, "twin", far); rpc(w, "twin", far); check("double press charges once", b:Get() == 50, b:Get()); Sleep(2.5); w.wr_twin_until = nil
    a.components.aura:Enable(false); a.sg:GoToState("idle"); far:Remove()
    -- swap
    w.Physics:Teleport(ox, 0, oz); a.Physics:Teleport(ox + 3, 0, oz + 4); b:Set(20); strike("swap")
    local _; wx, _, wz = w.Transform:GetWorldPosition(); local ax, _, az = a.Transform:GetWorldPosition()
    check("swap: arms open, abigail shows up", w.sg.currentstate.name == "wr_strike" and w.AnimState:IsCurrentAnimation("wendy_recall_pst") and a.sg.currentstate.name == "wr_swap", w.sg.currentstate.name .. " " .. a.sg.currentstate.name)
    check("swapped", near(wx, ox + 3, .1) and near(wz, oz + 4, .1) and near(ax, ox, .1) and near(az, oz, .1) and b:Get() == 0, wx - ox .. " " .. wz - oz)
    h0 = h.currenthealth; w.components.combat:GetAttacked(s1, 10); check("invulnerable", h.currenthealth == h0, h.currenthealth)
    Sleep(.55); w.components.combat:GetAttacked(s1, 10); check("0.5 s only", h.currenthealth < h0, h.currenthealth); Sleep(.5); if w.sg:HasStateTag("busy") then w.sg:GoToState("idle") end; h:SetPercent(1)
    local vx, vz; for r = 20, 800, 10 do for d = 0, 350, 10 do local x, z = ox + r * math.cos(math.rad(d)), oz + r * math.sin(math.rad(d)); if not vx and not map:IsPassableAtPoint(x, 0, z) then vx, vz = x, z end end end
    a.Physics:Teleport(vx, 0, vz); b:Set(40); wx = w.Transform:GetWorldPosition(); strike("swap"); check("over water/void: free, no move", b:Get() == 40 and said == R.NOGROUND and w.Transform:GetWorldPosition() == wx, said)
    a.Physics:Teleport(ox + 1, 0, oz)
    end
    if PART == 2 then
    -- mourning
    b:Set(49); strike("mourning"); check("mourning 49: refused", b:Get() == 49 and said == R.NOBOND, said)
    local ah = a.components.health; ah:SetPercent(1); a.components.aura:Enable(true)
    local ticks = 0; local _tick = a.components.aura.OnTick; a.components.aura.OnTick = function(...) ticks = ticks + 1; return _tick(...) end
    Sleep(4); local slow = ticks; ticks = 0; w.wr_last_strike = nil; b:Set(100); strike("mourning"); t0 = Now()
    check("mourning paid", b:Get() == 50 and b:IsMourning(), said); strike("mourning"); check("no second one meanwhile", b:Get() == 50 and said == R.ALREADY, said); b:Set(0)
    Sleep(4); check("attacks 2x faster", slow >= 3 and near(ticks, 2 * slow, 1), slow .. " -> " .. ticks); a.components.aura:Enable(false)
    whit(s1); ahit(s1); check("bar doesn't fill", b:Get() == 0, b:Get())
    h:SetPercent(1); ah:SetPercent(1); h0 = h.currenthealth; local a0 = ah.currenthealth; w.components.combat:GetAttacked(s1, 40)
    check("damage halved and shared", near(h0 - h.currenthealth, 20) and near(a0 - ah.currenthealth, 20), h0 - h.currenthealth .. " " .. a0 - ah.currenthealth)
    h0 = h.currenthealth; a0 = ah.currenthealth; h:DoDelta(-10, false, "builder", true); h:DoDelta(-3, true, "hunger"); check("other costs not shared", near(h0 - h.currenthealth, 13) and ah.currenthealth == a0, h0 - h.currenthealth)
    local floor = .1 * ah.maxhealth; ah:SetCurrentHealth(floor + 5); h0 = h.currenthealth; w.components.combat:GetAttacked(s1, 40); check("stops at 10% (max " .. ah.maxhealth .. ")", near(ah.currenthealth, floor) and near(h0 - h.currenthealth, 35), ah.currenthealth .. " " .. h0 - h.currenthealth)
    while b:IsMourning() and Now() - t0 < 12 do Sleep(0) end
    check("lasts 10 s", near(Now() - t0, 10, .35), Now() - t0); check("speed back", a.components.aura.tickperiod == 1 and a.components.combat.min_attack_period == a.wr_attack_period, "")
    h:SetPercent(1); h0 = h.currenthealth; w.components.combat:GetAttacked(s1, 20); check("no sharing after", near(h0 - h.currenthealth, 20), h0 - h.currenthealth)
    -- the gestures
    local function burst(p) local n = 0; for _, v in pairs(G.Ents) do if v.prefab == p then n = n + 1 end end return n end
    w.sg:GoToState("idle"); a.sg:GoToState("idle"); b:Set(100); w.wr_last_strike = nil; strike("mourning"); check("mourning: flower thrown up, abigail swells", w.AnimState:IsCurrentAnimation("wendy_channel_pst") and w.sg:HasStateTag("busy") and burst("abigailsummonfx") >= 1 and a.AnimState:IsCurrentAnimation("abigail_scare"), w.sg.currentstate.name .. " " .. a.sg.currentstate.name)
    h0 = h.currenthealth; w.components.combat:GetAttacked(s1, 10); Sleep(.1); check("a blow hurts but doesn't stop it", h.currenthealth < h0 and w.sg.currentstate.name == "wr_strike", w.sg.currentstate.name); Sleep(.45); check("free to act after half a second", w.sg.currentstate.name == "wr_strike" and not w.sg:HasStateTag("busy"), w.sg.currentstate.name); Sleep(1.4); check("both back to normal", w.sg:HasStateTag("idle") and not w.sg:HasStateTag("busy") and a.sg.currentstate.name ~= "wr_mourning", w.sg.currentstate.name .. " " .. a.sg.currentstate.name); b:StopMourning()
    b:Set(30); w.wr_last_strike = nil; strike("twin", s1); check("twin: whispers to the flower", w.sg.currentstate.name == "wr_strike" and w.AnimState:IsCurrentAnimation("wendy_commune_pre"), w.sg.currentstate.name); Sleep(.4); w:PushEvent("locomote"); check("can be cut short", not w.sg:HasStateTag("busy"), ""); Sleep(1.8); w.wr_twin_until = nil
    w.sg:GoToState("hit"); b:Set(10); w.wr_last_strike = nil; strike("twin", s1); check("flinching: the strike goes, she waits", b:Get() == 0 and w.sg.currentstate.name == "hit", w.sg.currentstate.name); Sleep(.75); check("then she does it", w.sg.currentstate.name == "wr_strike", w.sg.currentstate.name); Sleep(2); w.wr_twin_until = nil
    local rock = Spawn("cavein_boulder"); w.components.inventory:Equip(rock); w.sg:GoToState("idle"); b:Set(30); w.wr_last_strike = nil; strike("twin", s1); check("hands full: no gesture", w.AnimState:IsCurrentAnimation("heavy_idle"), ""); Sleep(.4); check("only a pause", w.sg.currentstate.name ~= "wr_strike", w.sg.currentstate.name); w.components.inventory:DropItem(rock); rock:Remove(); Sleep(2); w.wr_twin_until = nil; a.components.aura:Enable(false); a.sg:GoToState("idle")
    -- form change in the middle
    b:Set(100); strike("mourning"); a:SetToGestalt(); check("lunar form: 3 -> 1.5", a.components.combat.min_attack_period == 1.5, a.components.combat.min_attack_period)
    b:StopMourning(); check("lunar form back to 3", a.components.combat.min_attack_period == 3, ""); b:Set(10); strike("twin", s1); check("lunar twin", b:Get() == 0 and a.sg.currentstate.name == "gestalt_attack", a.sg.currentstate.name)
    Sleep(4); a:SetToNormal(); a.components.aura:Enable(false); a.sg:GoToState("idle")
    -- two Wendys
    local w2, a2, b2 = wendy("TEST2", ox + 3, oz + 3); b:Set(20); b2:Set(0); whit(s1); a2.components.combat:DropTarget(); s1.components.combat:GetAttacked(a2, 1); check("separate bars", b2:Get() == 0 and b:Get() == 20, b2:Get()); w2:Remove()
    -- save
    b:Set(37); local rec = w:GetSaveRecord(); check("saved", rec.data.wr_bond and near(rec.data.wr_bond.value, 37, .6), rec.data.wr_bond and rec.data.wr_bond.value)
    b:OnLoad({ value = 12 }); check("loaded", b:Get() == 12 and w._wr_bond:value() == 12, b:Get())
    -- hud, built with a stand-in for the status panel
    w.HUD = { inst = G.CreateEntity(), HasInputFocus = function() return false end }
    local S = G.require("widgets/statusdisplays"); local ok, ui = G.pcall(S, w)
    check("status panel builds", ok, ui)
    if ok then
        local B = ui.wr_bondbadge; b:Set(42); b:TouchCombat(); Sleep(.2)
        check("badge = server = netvar = 42", B.num:GetString() == "42" and w._wr_bond:value() == 42 and b:Get() == 42, B.num:GetString())
        local pulses = 0; local _p = B.PulseGreen; B.PulseGreen = function(...) pulses = pulses + 1; return _p(...) end
        b:Set(49); Sleep(.2); b:Set(50); Sleep(.2); check("pulse when a strike is ready", pulses == 1, pulses)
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
    b:Set(100); a.components.aura:Enable(false); strike("mourning"); b:Set(80); ah:Kill(); Sleep(.2); check("abigail dies: 0, mourning over", b:Get() == 0 and not b:IsMourning() and w._wr_bond:value() == 0, b:Get())
    Sleep(1); a.sg:GoToState("dissipated"); b:Set(100); strike("mourning"); check("without abigail: refused", b:Get() == 100 and said == R.NOABIGAIL, said)
    w.components.ghostlybond:Summon(Spawn("abigail_flower")); a.sg:GoToState("idle"); strike("mourning"); check("works again", b:IsMourning(), said)
    w.components.ghostlybond:Recall(); a.sg:GoToState("dissipated"); check("recall ends mourning", not b:IsMourning() and a.components.aura.tickperiod == 1, "")
    b:Set(70); h:Kill(); Sleep(.2); check("wendy dies: 0", b:Get() == 0, b:Get()); strike("twin", s1); check("dead: nothing", said == nil, said)
    end
    print("WRTEST DONE")
end
AddSimPostInit(function() G.TheWorld:DoTaskInTime(2, function() G.StartThread(run) end) end)
