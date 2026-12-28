local PART = 1 -- 1: darkness, 2: light. Set by run.sh.
-- The elixirs of darkness and of light, on Wendy and on Abigail.
local G = GLOBAL
local Sleep, Spawn, Now = G.Sleep, G.SpawnPrefab, G.GetTime
local function check(name, ok, info) print(string.format("WRTEST %s %s | %s", ok and "PASS" or "FAIL", name, tostring(info))) end
local function near(a, b, e) return math.abs(a - b) <= (e or 0.01) end
local function count(prefab) local n = 0; for _, v in pairs(G.Ents) do if v.prefab == prefab then n = n + 1 end end return n end
local function IsUp(twin) return twin:IsValid() and not twin.vanishing end
local function run()
    local portal; for _, v in pairs(G.Ents) do if v.prefab == "multiplayer_portal" then portal = v end end
    local ox, _, oz = portal.Transform:GetWorldPosition(); ox = ox + 8
    G.TheWorld:PushEvent("ms_setclocksegs", { day = 16, dusk = 0, night = 0 }); G.TheWorld:PushEvent("ms_setphase", "day"); Sleep(.3)
    local function player(prefab, id, x, z)
        local w = Spawn(prefab); w.userid = id; w.entity:SetCanSleep(false); w.Transform:SetPosition(x, 0, z)
        w.components.hunger:Pause(); w.components.grue:AddImmunity("t"); w.components.temperature:SetTemp(30); Sleep(1)
        w.components.health:SetInvincible(false)
        local hat = Spawn("ghostflowerhat"); w.components.inventory:Equip(hat); return w, hat
    end
    local w, hat = player("wendy", "TEST", ox, oz)
    local gb = w.components.ghostlybond; gb:Summon(Spawn("abigail_flower")); local a = gb.ghost
    a.entity:SetCanSleep(false); Sleep(.2); a.sg:GoToState("idle"); a:SetBrain(nil); a.components.aura:Enable(false); a.Transform:SetPosition(ox + 1, 0, oz)
    local h, c, ah = w.components.health, w.components.combat, a.components.health
    w.components.inventory:Equip(Spawn("spear"))
    local function drink(p, n) local el = Spawn("ghostlyelixir_" .. n); el.components.stackable:SetStackSize(2)
        local ok, why = G.ACTIONS.APPLYELIXIR.fn(G.BufferedAction(p, p.components.inventory:GetEquippedItem(G.EQUIPSLOTS.HEAD), G.ACTIONS.APPLYELIXIR, el))
        local left = el:IsValid() and el.components.stackable:StackSize(); el:Remove(); return p:GetDebuff("super_elixir_buff"), ok, why, left end
    local function left(buff) return buff.components.timer:GetTimeLeft("decay") end
    local function dummy(prefab, dx, dz, target)
        local s = Spawn(prefab); s:SetBrain(nil); s.entity:SetCanSleep(false); if s.components.sleeper then s:RemoveComponent("sleeper") end
        s.components.health:SetMaxHealth(50000); s.components.combat:SetRetargetFunction(nil); s.components.combat:SetKeepTargetFunction(function() return true end)
        s.components.locomotor:Stop(); s.Physics:SetActive(false); s.Transform:SetPosition(ox + dx, 0, oz + (dz or 0)); s.components.combat:SetTarget(target); return s
    end
    local function lost(s) return 50000 - s.components.health.currenthealth end
    local s1, s2, neutral = dummy("spider", 2, 0, w), dummy("spider", 2, 2, w), dummy("beefalo", 3, -2, nil)
    local function heal() for _, s in ipairs({ s1, s2, neutral }) do s.components.health:SetPercent(1) end end
    local function swing(who, t) who.components.combat.laststartattacktime = nil; who.components.combat:DoAttack(t) end
    local function vex(s) local d = s:GetDebuff("abigail_vex_debuff"); return d and d.prefab end

    local bond, bf, ok, _, rest = w.components.wr_bond
    if PART == 1 then
    -- darkness on Wendy
    bf, ok, _, rest = drink(w, "shadow"); check("she drinks darkness, one dose", bf and ok and rest == 1, rest); check("8 min", bf and near(left(bf), 480, 1), bf and left(bf))
    drink(w, "attack"); check("alongside a regular one", w:GetDebuff("super_elixir_buff") == bf and w:HasDebuff("super_elixir_buff"), ""); w:RemoveDebuff("elixir_buff")
    local n0 = w.components.combat:CalcDamage(s1, w.components.inventory:GetEquippedItem(G.EQUIPSLOTS.HANDS))
    local got = {}; s1:ListenForEvent("attacked", function(_, d) table.insert(got, d) end)
    check("a twin by her side", count("wr_twin") == 1 and near(math.sqrt(bf.wr_twins[1]:GetDistanceSqToInst(w)), 2.2, .3), count("wr_twin")); swing(w, s1); check("twin steps in", math.sqrt(bf.wr_twins[1]:GetDistanceSqToInst(s1)) < 3.6 and near(lost(s1), n0, .1), lost(s1)); local d0 = math.sqrt(bf.wr_twins[1]:GetDistanceSqToInst(s1)); Sleep(.6); local d1 = math.sqrt(bf.wr_twins[1]:GetDistanceSqToInst(s1)); check("and dives at it", near(d0 - d1, 1.2, .4), d0 .. " " .. d1)
    check("twin: half the blow, planar, once", got[2] ~= nil and near(got[2].damage, n0 * .5, .6) and #got == 2, #got .. " " .. tostring(got[2] and got[2].damage) .. " " .. n0)
    check("twin curses, 4 s", vex(s1) == "abigail_vex_shadow_debuff", vex(s1)); Sleep(2.6); check("still cursed past 2 s", vex(s1) ~= nil, ""); Sleep(1.6); check("then it ends", vex(s1) == nil, vex(s1)); check("she goes back to wendy", math.sqrt(bf.wr_twins[1]:GetDistanceSqToInst(w)) < 4, math.sqrt(bf.wr_twins[1]:GetDistanceSqToInst(w)))
    s1.components.combat:GetAttacked(w, 5); Sleep(.6); check("only her own swings", #got == 3, #got)
    w.components.inventory:GiveItem(w.components.inventory:Unequip(G.EQUIPSLOTS.HEAD)); Sleep(1); check("wreath off ends it", not w:HasDebuff("super_elixir_buff") and count("wr_twin") == 0, count("wr_twin")); w.components.inventory:Equip(hat)
    -- more of them with time in combat
    heal(); bf = drink(w, "shadow")
    local function fight(t) for i = 1, t do bond:TouchCombat(); Sleep(1) end end
    G.TheSim:SetTimeScale(3); check("starts with one", #bf.wr_twins == 1, #bf.wr_twins)
    fight(8); check("one at 8 s of combat", #bf.wr_twins == 1, #bf.wr_twins); fight(4); check("two at 12 s", #bf.wr_twins == 2, #bf.wr_twins); fight(10); check("three at 22 s", #bf.wr_twins == 3, #bf.wr_twins)
    G.TheSim:SetTimeScale(1); heal(); n0 = w.components.combat:CalcDamage(s1, w.components.inventory:GetEquippedItem(G.EQUIPSLOTS.HANDS)); swing(w, s1); check("three appear", count("wr_twin") == 3, count("wr_twin")); Sleep(.8)
    check("50% + 25% + 25% of the blow", near(lost(s1), n0 * 2, 1), lost(s1) .. " " .. n0)
    G.TheSim:SetTimeScale(3); fight(33); check("five at most", #bf.wr_twins == 5, #bf.wr_twins); Sleep(18); check("still five 18 s after", #bf.wr_twins == 5, #bf.wr_twins); Sleep(6); check("four, 15 s out of combat", #bf.wr_twins == 4, #bf.wr_twins)
    Sleep(48); check("back to one", #bf.wr_twins == 1, #bf.wr_twins); Sleep(16); check("never none", #bf.wr_twins == 1, #bf.wr_twins); G.TheSim:SetTimeScale(1)
    -- the lure, and one blow
    for _, s in ipairs({ s1, s2 }) do s.components.combat:SetTarget(w) end; local boss = dummy("deerclops", 5, 3, w); neutral.components.combat:SetTarget(nil); Sleep(.7); local twin = bf.wr_twins[1]
    check("enemies and bosses go for her", s1.components.combat.target == twin and s2.components.combat.target == twin and boss.components.combat.target == twin, tostring(s1.components.combat.target)); check("neutral left alone", neutral.components.combat.target == nil, "")
    swing(w, s1); Sleep(.7); check("even after wendy hits them", s1.components.combat.target == twin, tostring(s1.components.combat.target)); boss:Remove()
    local wh = h.currenthealth; twin.components.combat:GetAttacked(s1, 1); check("one blow undoes her", twin.vanishing and #bf.wr_twins == 0 and h.currenthealth == wh, #bf.wr_twins); Sleep(1); check("and she is gone", not twin:IsValid(), "")
    s1.components.combat:SetTarget(w); Sleep(.7); check("then they turn to wendy", s1.components.combat.target == w, "")
    G.TheSim:SetTimeScale(3); fight(11); check("another in 10 s of combat", #bf.wr_twins == 1, #bf.wr_twins); G.TheSim:SetTimeScale(1); bf.wr_twins[1].components.health:Kill(); Sleep(.2)
    G.TheSim:SetTimeScale(3); Sleep(24); check("or after resting", #bf.wr_twins == 1, #bf.wr_twins); G.TheSim:SetTimeScale(1)
    w.Transform:SetPosition(ox - 30, 0, oz); Sleep(.5); check("follows a long trip", math.sqrt(bf.wr_twins[1]:GetDistanceSqToInst(w)) < 4, math.sqrt(bf.wr_twins[1]:GetDistanceSqToInst(w))); w.Transform:SetPosition(ox, 0, oz); Sleep(.5)
    a.components.combat:SetTarget(nil); check("abigail doesn't hurt her", not a:auratest(bf.wr_twins[1]) and a.components.combat:IsAlly(bf.wr_twins[1]), "")
    -- a spider with a mind of its own
    twin = bf.wr_twins[1]; h:SetPercent(1); s1.components.combat:SetTarget(nil); s2.components.combat:SetTarget(nil); local wild = Spawn("spider"); wild.entity:SetCanSleep(false); wild.Transform:SetPosition(ox - 6, 0, oz); wild.components.combat:SetTarget(w); local h1 = h.currenthealth
    for i = 1, 40 do if not IsUp(twin) then break end Sleep(.25) end; check("a real spider falls for it", not IsUp(twin) and h.currenthealth == h1, h1 - h.currenthealth); wild:Remove(); s1.components.combat:SetTarget(w); s2.components.combat:SetTarget(w)
    w:RemoveDebuff("super_elixir_buff")
    -- darkness on Abigail: the spread
    a:AddDebuff("super_elixir_buff", "ghostlyelixir_shadow_buff"); heal(); local victim = dummy("spider", 3, 1, w); a:PushEvent("onareaattackother", { target = victim })
    check("abigail's vanilla shadow curse", vex(victim) == "abigail_vex_shadow_debuff", vex(victim)); victim.components.health:Kill(); Sleep(.5)
    check("curse spreads: 20 and marked", near(lost(s1), 20, .6) and near(lost(s2), 20, .6) and vex(s1) ~= nil and vex(s2) ~= nil, lost(s1) .. " " .. lost(s2)); check("neutral left out", lost(neutral) == 0 and vex(neutral) == nil, lost(neutral))
    a:PushEvent("onareaattackother", { target = s1 }); Sleep(4); check("8 s, not cut by her next touch", vex(s1) ~= nil and vex(s2) ~= nil, ""); Sleep(5); check("then gone", vex(s1) == nil and vex(s2) == nil, "")
    heal(); local v1, v2 = dummy("spider", 3, 1, w), dummy("spider", 4, 3, w); v2.components.health:SetVal(10); a:PushEvent("onareaattackother", { target = v1 }); v1.components.health:Kill(); Sleep(.9)
    check("a chain: the second death spreads again", v2.components.health:IsDead() and lost(s1) > 38, lost(s1)); a:RemoveDebuff("super_elixir_buff"); Sleep(9)
    heal(); victim = dummy("spider", 3, 1, w); a:PushEvent("onareaattackother", { target = victim }); victim.components.health:Kill(); Sleep(.5); check("a common curse doesn't spread", lost(s1) == 0, lost(s1))

    else
    -- light on Wendy
    bond.lastcombat = nil; bond.lastmark = nil; heal(); local far, out = dummy("spider", 10, 0, w), dummy("spider", 15, 0, w); local h0
    bf, ok = drink(w, "lunar"); check("she drinks light, 4 min", bf and ok and near(left(bf), 240, 1), bf and left(bf)); local moon = bf.wr_moon; local function ph() return moon.phase:value() end; check("moon starts new", ph() == 0, ph())
    for i = 1, 5 do swing(a, neutral) end; neutral.components.combat:SetTarget(nil); neutral.components.health:SetPercent(1); check("blows don't fill it", ph() == 0, ph()); bond.lastcombat = nil; bond.lastmark = nil
    G.TheSim:SetTimeScale(3); Sleep(3); check("new at 3 s", ph() == 0, ph()); Sleep(1.3); check("then a phase at a time", ph() == 1, ph()); Sleep(7); check("three at 11 s", ph() == 3, ph()); Sleep(3.4); check("full before 15 s", ph() == 4, ph())
    Sleep(10); check("full, waits for a fight", ph() == 4 and count("wr_moonfall") == 0 and lost(s1) == 0, ph()); G.TheSim:SetTimeScale(1)
    bond:TouchCombat(); Sleep(.35); check("falls when combat starts", count("wr_moonfall") == 1 and ph() == 0, ph()); Sleep(.6)
    check("100 all around her", near(lost(s1), 100, 1) and near(lost(s2), 100, 1) and near(lost(far), 100, 1), lost(s1) .. " " .. lost(s2) .. " " .. lost(far)); check("not beyond, nor neutrals", lost(out) == 0 and lost(neutral) == 0, lost(out) .. " " .. lost(neutral))
    Sleep(3); check("once, and the light goes away", near(lost(s1), 100, 1) and count("wr_moonfall") == 0, lost(s1))
    local t0 = Now(); local function next_fall(n) while lost(s1) < n - 1 and Now() - t0 < 40 do bond:TouchCombat(); Sleep(.1) end local dt = Now() - t0; t0 = Now(); return dt end
    G.TheSim:SetTimeScale(3); next_fall(200); local dt = next_fall(300); check("in a fight, at most 15 s between two", dt <= 15.05 and dt > 13.5, dt)
    for _, s in ipairs({ s1, s2, far, out }) do s.components.combat:SetTarget(nil) end; bond.lastmark = nil; for i = 1, 24 do bond:TouchCombat(); Sleep(1) end; check("kept if nobody is there", ph() == 4 and near(lost(s1), 300, 1), ph()); G.TheSim:SetTimeScale(1)
    far:Remove(); out:Remove(); s1.components.combat:SetTarget(w); s2.components.combat:SetTarget(w)
    w:RemoveDebuff("super_elixir_buff"); check("moon leaves with it", not moon:IsValid(), "")
    -- light on Abigail
    Sleep(.5); a:AddDebuff("super_elixir_buff", "ghostlyelixir_lunar_buff"); check("vanilla planar bonus kept", a.components.planardamage:GetDamage() >= 10, a.components.planardamage:GetDamage())
    heal(); for i = 1, 4 do swing(a, s1); Sleep(.45) end; check("no burst yet", lost(s2) == 0, lost(s2)); swing(a, s1); check("the fifth bursts: 40 around", near(lost(s2), 40, 1) and lost(neutral) == 0, lost(s2))
    for i = 1, 4 do Sleep(.45); swing(a, s1) end; check("counting again", near(lost(s2), 40, 1), lost(s2))
    end
    -- the rest
    local rec = (drink(w, "lunar")); rec = w.components.debuffable:OnSave(); w:RemoveDebuff("super_elixir_buff"); w.components.debuffable:OnLoad(rec); check("saved and loaded", w:HasDebuff("super_elixir_buff") and count("wr_moon") == 1, count("wr_moon"))
    local o = player("wilson", "TEST2", ox, oz + 6); local _, ok2, why, rest2 = drink(o, "shadow"); check("wilson still refuses", ok2 == false and why == "TOO_SUPER" and rest2 == 2, why)
    check("examine text", G.STRINGS.CHARACTERS.WENDY.DESCRIBE.GHOSTLYELIXIR_LUNAR ~= nil and G.STRINGS.RECIPE_DESC.GHOSTLYELIXIR_SHADOW:find("curse") ~= nil, G.STRINGS.RECIPE_DESC.GHOSTLYELIXIR_SHADOW)
    h:Kill(); Sleep(1); check("death cleans up", not w:HasDebuff("super_elixir_buff") and count("wr_moon") == 0 and count("wr_twin") == 0, count("wr_moon"))
    print("WRTEST DONE")
end
AddSimPostInit(function() G.TheWorld:DoTaskInTime(2, function() G.StartThread(run) end) end)
