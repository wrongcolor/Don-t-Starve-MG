-- The two healing elixirs, on Wendy and on Abigail.
local G = GLOBAL
local Sleep, Spawn, Now = G.Sleep, G.SpawnPrefab, G.GetTime
local function check(name, ok, info) print(string.format("WRTEST %s %s | %s", ok and "PASS" or "FAIL", name, tostring(info))) end
local function near(a, b, e) return math.abs(a - b) <= (e or 0.01) end
local function count(p) local n = 0; for _, v in pairs(G.Ents) do if v.prefab == p then n = n + 1 end end return n end
local function run()
    local portal; for _, v in pairs(G.Ents) do if v.prefab == "multiplayer_portal" then portal = v end end
    local ox, _, oz = portal.Transform:GetWorldPosition(); ox = ox + 8; G.TheWorld:PushEvent("ms_setphase", "day"); Sleep(.3)
    local w = Spawn("wendy"); w.userid = "TEST"; w.entity:SetCanSleep(false); w.Transform:SetPosition(ox, 0, oz)
    w.components.hunger:Pause(); w.components.grue:AddImmunity("t"); w.components.temperature:SetTemp(30); Sleep(1); w.components.health:SetInvincible(false)
    w.components.inventory:Equip(Spawn("ghostflowerhat"))
    local gb = w.components.ghostlybond; gb:SetBondLevel(3); gb:Summon(Spawn("abigail_flower")); local a = gb.ghost
    a.entity:SetCanSleep(false); Sleep(.2); a.sg:GoToState("idle"); a:SetBrain(nil); a.components.aura:Enable(false); a.components.health:StopRegen(); a.Transform:SetPosition(ox + 1, 0, oz + 1)
    local h, ah = w.components.health, a.components.health
    local function dummy(dx, dz) local s = Spawn("spider"); s:SetBrain(nil); s.entity:SetCanSleep(false); if s.components.sleeper then s:RemoveComponent("sleeper") end
        s.components.health:SetMaxHealth(50000); s.components.combat:SetRetargetFunction(nil); s.components.combat:SetKeepTargetFunction(function() return false end); s.Transform:SetPosition(ox + dx, 0, oz + (dz or 0)); return s end
    local s = dummy(3)
    local function get(who) for _, n in ipairs({ "elixir_buff", "elixir_buff_2", "elixir_buff_3" }) do local d = who:GetDebuff(n); if d then return d end end end
    local function clear() for _, who in ipairs({ w, a }) do for _ = 1, 3 do local d = get(who); if d then d.components.debuff:Stop() end end end end
    local function give(who, n) if who == w then G.BufferedAction(w, w.components.inventory:GetEquippedItem(G.EQUIPSLOTS.HEAD), G.ACTIONS.APPLYELIXIR, Spawn("ghostlyelixir_" .. n)):Do()
        else Spawn("ghostlyelixir_" .. n).components.ghostlyelixir:Apply(w, a) end return get(who) end
    local function full() h:SetPercent(1); ah:SetPercent(1) end
    local function left(b) return b.components.timer:GetTimeLeft("decay") end
    local function kill(by) local p = dummy(4, 1); p.components.health:DoDelta(-99999, nil, by.prefab, true, by, true) end

    -- the harvest, on Wendy
    clear(); full(); local bf = give(w, "slowregen"); check("harvest lasts 4 min on her", near(left(bf), 240, 2), left(bf))
    h:SetPercent(.5); local h0 = h.currenthealth; Sleep(1.5); check("nothing at rest", h.currenthealth == h0, h.currenthealth - h0)
    s.components.combat:GetAttacked(w, 60); Sleep(.8); check("60 damage: no soul yet", h.currenthealth == h0 and count("wr_spirit") == 0, h.currenthealth - h0)
    s.components.combat:GetAttacked(w, 60); check("120: a soul leaves the enemy", count("wr_spirit") == 1, count("wr_spirit")); Sleep(1); check("and heals 5 when it arrives", near(h.currenthealth - h0, 5), h.currenthealth - h0)
    h0 = h.currenthealth; for _ = 1, 9 do s.components.combat:GetAttacked(w, 130) end; Sleep(.9); local first = h.currenthealth - h0; Sleep(7); check("one per second, 5 waiting at most", first <= 10 and near(h.currenthealth - h0, 30), first .. " " .. h.currenthealth - h0)
    h0 = h.currenthealth; kill(a); Sleep(1.2); check("a kill of abigail's leaves one too", near(h.currenthealth - h0, 5), h.currenthealth - h0)
    full(); ah:SetPercent(.5); local a0 = ah.currenthealth; s.components.combat:GetAttacked(w, 121); Sleep(1.5); check("not hurt: it goes to abigail", near(ah.currenthealth - a0, 15) and h:GetPercent() == 1, ah.currenthealth - a0)
    full(); s.components.combat:GetAttacked(w, 121); Sleep(.3); check("both healthy: none", count("wr_spirit") == 0, "")
    local wall = Spawn("wall_stone"); wall.Transform:SetPosition(ox - 3, 0, oz); h:SetPercent(.5); wall:PushEvent("x"); w:PushEvent("onhitother", { target = wall, damage = 500 }); Sleep(.3); check("walls have no soul", count("wr_spirit") == 0, ""); wall:Remove()

    -- on Abigail
    clear(); full(); bf = give(a, "slowregen"); ah:SetPercent(.5); a0 = ah.currenthealth; Sleep(1.2); check("abigail: nothing at rest", ah.currenthealth == a0 and near(left(bf), 480, 3), ah.currenthealth - a0)
    s.components.combat:GetAttacked(a, 121); Sleep(1.2); check("abigail: 15 a soul", near(ah.currenthealth - a0, 15), ah.currenthealth - a0)
    ah:SetPercent(1); h:SetPercent(.5); h0 = h.currenthealth; s.components.combat:GetAttacked(a, 121); Sleep(1.2); check("hers go to wendy", near(h.currenthealth - h0, 5), h.currenthealth - h0)
    a.Transform:SetPosition(ox + 30, 0, oz); h0 = h.currenthealth; s.components.combat:GetAttacked(a, 121); Sleep(.5); check("not from afar", h.currenthealth == h0, ""); a.Transform:SetPosition(ox + 1, 0, oz + 1)
    ah:SetPercent(.5); bf.slowed = true; a0 = ah.currenthealth; Sleep(1); s.components.combat:GetAttacked(a, 121); Sleep(1.2); check("blossom skill: half", near(ah.currenthealth - a0, 7.5), ah.currenthealth - a0)
    clear(); full(); ah:SetPercent(.3); give(a, "slowregen"); a0 = ah.currenthealth; a.components.aura:Enable(true); Sleep(13); a.components.aura:Enable(false); check("her own attacks do it", ah.currenthealth - a0 >= 15, ah.currenthealth - a0)

    -- the flowers, on Wendy
    clear(); full(); bf = give(w, "fastregen"); local fx = bf.wr_flowers_fx; check("three flowers, 4 min", bf.wr_flowers == 3 and fx.count:value() == 3 and near(left(bf), 240, 2), left(bf))
    h:SetPercent(.6); h0 = h.currenthealth; Sleep(.6); check("at 60% they wait", h.currenthealth == h0 and bf.wr_flowers == 3, h.currenthealth)
    h:SetPercent(.4); ah:SetPercent(.5); a0 = ah.currenthealth; Sleep(.35); check("under half: one opens, 30%", near(h:GetPercent(), .7, .01) and bf.wr_flowers == 2 and fx.count:value() == 2, h:GetPercent())
    check("and 15% to her sister", near(ah.currenthealth - a0, ah.maxhealth * .15, .5), ah.currenthealth - a0)
    h:SetPercent(.2); Sleep(3); check("5 s between two", bf.wr_flowers == 2 and near(h:GetPercent(), .2), bf.wr_flowers); Sleep(2.3); check("then another", bf.wr_flowers == 1 and near(h:GetPercent(), .5), h:GetPercent())
    give(w, "fastregen"); check("another dose: three again", bf:IsValid() and bf.wr_flowers == 3 and fx.count:value() == 3, bf.wr_flowers)
    w.components.combat:GetAttacked(s, 9999); check("death takes all three: 75%", near(h:GetPercent(), .75, .01), h:GetPercent()); w.components.combat:GetAttacked(s, 9999); check("a second blow right after does nothing", near(h:GetPercent(), .75, .01), h:GetPercent()); Sleep(1.2)
    check("elixir spent", get(w) == nil and not fx:IsValid() and not h:IsInvincible(), get(w))
    -- saved with one left
    full(); bf = give(w, "fastregen"); bf.wr_flowers = 1; bf.components.timer:SetTimeLeft("decay", 60); local rec = w.components.debuffable:OnSave(); clear(); w.components.debuffable:OnLoad(rec); bf = get(w)
    check("saved and loaded: one left", bf and bf.wr_flowers == 1 and bf.wr_flowers_fx.count:value() == 1 and left(bf) <= 60, bf and bf.wr_flowers); w.components.combat:GetAttacked(s, 9999); check("one left: 25%", near(h:GetPercent(), .25, .01), h:GetPercent()); Sleep(1.2)

    -- on Abigail
    clear(); full(); bf = give(a, "fastregen"); check("abigail: 4 min", near(left(bf), 240, 2) and bf.wr_flowers == 3, left(bf))
    ah:SetPercent(.4); h:SetPercent(.6); Sleep(.35); check("abigail: 30%, wendy 15%", near(ah:GetPercent(), .7, .01) and near(h:GetPercent(), .75, .01), ah:GetPercent() .. " " .. h:GetPercent())
    ah:DoDelta(-99999, nil, "test", true, nil, true); check("abigail: death takes two, 50%", near(ah:GetPercent(), .5, .01), ah:GetPercent()); Sleep(.2); check("spent", get(a) == nil, "")
    full(); bf = give(a, "fastregen"); fx = bf.wr_flowers_fx; ah:Kill(); check("Kill() still kills", ah:IsDead(), ""); Sleep(.5); check("flowers gone with her", not fx:IsValid(), "")
    full(); give(w, "fastregen"); h:SetPercent(.4); Sleep(.35); check("alone it still works", near(h:GetPercent(), .7, .01), h:GetPercent())
    print("WRTEST DONE")
end
AddSimPostInit(function() G.TheWorld:DoTaskInTime(2, function() G.StartThread(run) end) end)
