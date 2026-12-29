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
    local function twins() return #bf.wr_twins end
    local function deal(n) s1.components.combat:GetAttacked(w, n) end
    local function calm() for _, s in ipairs({ s1, s2, neutral }) do s.components.combat:SetTarget(nil) end; bond.lastmark = nil end
    local function away(i) return math.sqrt(bf.wr_twins[i or 1]:GetDistanceSqToInst(w)) end
    local function bearing() local x, _, z = bf.wr_twins[1].Transform:GetWorldPosition(); local wx, _, wz = w.Transform:GetWorldPosition(); return math.atan2(z - wz, x - wx) end
    calm(); Sleep(.5); check("none until she fights", twins() == 0 and count("wr_twin") == 0, twins())
    local h0 = h.currenthealth; c:GetAttacked(s2, 10); check("and she can be hurt", near(h0 - h.currenthealth, 10, .1), h0 - h.currenthealth)
    deal(300); deal(99); check("none at 399 damage", twins() == 0, bf.wr_dealt); deal(5); check("one at 400", twins() == 1 and near(bf.wr_dealt, 4, .1), bf.wr_dealt); local twin = bf.wr_twins[1]
    check("half of abigail's health", twin.components.health.currenthealth == ah.maxhealth / 2, twin.components.health.currenthealth .. " " .. ah.maxhealth)
    -- circling
    calm(); Sleep(1.5); local b0, d0 = bearing(), away(); Sleep(.5); local turn = (bearing() - b0) % G.TWOPI; check("she circles wendy", turn > .4 and turn < .8 and near(d0, 2.5, .6) and near(away(), 2.5, .6), turn .. " " .. d0 .. " " .. away())
    -- nothing hurts wendy
    h:SetPercent(.5); h0 = h.currenthealth; local armor = Spawn("armorwood"); w.components.inventory:Equip(armor); local cond = armor.components.armor.condition; local blocked, flinched = 0, 0
    local function onb() blocked = blocked + 1 end; local function onf() flinched = flinched + 1 end; w:ListenForEvent("blocked", onb); w:ListenForEvent("attacked", onf)
    c:GetAttacked(s2, 60); c:GetAttacked(s2, 0, nil, nil, { planar = 40 }); h:DoDelta(-10, nil, "fire"); check("nothing hurts wendy", h.currenthealth == h0 and blocked == 2 and flinched == 0, h0 - h.currenthealth); check("nor her armor", armor.components.armor.condition == cond, "")
    h:DoDelta(10); check("but she can heal", near(h.currenthealth - h0, 10, .01), h.currenthealth - h0); check("and isn't invincible to hunger and cold", not h:IsInvincible(), ""); w:RemoveEventCallback("blocked", onb); w:RemoveEventCallback("attacked", onf); armor:Remove()
    -- dives
    local want = a.components.combat:CalcDamage(s2); local got = {}; local function ong(_, d) table.insert(got, d) end; s1:ListenForEvent("attacked", ong); bond.lastmark = s1; bond:TouchCombat(); local dealt, bv, near_target = bf.wr_dealt, bond:Get(), 99
    for i = 1, 45 do Sleep(.1); near_target = math.min(near_target, math.sqrt(twin:GetDistanceSqToInst(s1))) end
    check("dives every 2 s", #got >= 2 and #got <= 3 and near_target < 2.2, #got .. " " .. near_target); check("as strong as abigail", got[1] and near(got[1].damage, want, .1) and got[1].attacker == w, tostring(got[1] and got[1].damage) .. " " .. want)
    check("curses it", vex(s1) == "abigail_vex_shadow_debuff", vex(s1)); check("its blows call no shadows", bf.wr_dealt == dealt and bond:Get() <= bv, bf.wr_dealt); s1:RemoveEventCallback("attacked", ong)
    local dmg = a.components.combat.defaultdamage; a.components.combat.defaultdamage = 40; got = {}; s1:ListenForEvent("attacked", ong); Sleep(2.6); check("follows her damage, as at night", got[1] and near(got[1].damage, 40, .1), got[1] and got[1].damage); s1:RemoveEventCallback("attacked", ong); a.components.combat.defaultdamage = dmg
    -- three at most
    deal(400); check("two", twins() == 2, twins()); deal(1700); check("three at most", twins() == 3 and count("wr_twin") == 3 and bf.wr_dealt == 0, twins()); deal(300); check("nothing saved up meanwhile", bf.wr_dealt == 0, bf.wr_dealt)
    -- the lure
    heal(); neutral.components.combat:SetTarget(nil); s1.components.combat:SetTarget(w); s2.components.combat:SetTarget(w); local boss = dummy("deerclops", 5, 3, w); Sleep(.4); local function on_twin(s) local t = s.components.combat.target; return t ~= nil and t.prefab == "wr_twin" end
    check("enemies and bosses go for them", on_twin(s1) and on_twin(s2) and on_twin(boss), ""); check("neutral left alone", neutral.components.combat.target == nil, "")
    swing(w, s1); Sleep(.4); check("even after wendy hits them", on_twin(s1), ""); boss:Remove()
    -- they die by health
    twin.components.combat:GetAttacked(s1, 30); check("a blow doesn't undo her", IsUp(twin) and near(ah.maxhealth / 2 - twin.components.health.currenthealth, 30, .1), twin.components.health.currenthealth); twin.components.combat:GetAttacked(s1, 5000); check("losing all her health does", twin.vanishing and twins() == 2, twins()); Sleep(1); check("and she is gone", not twin:IsValid(), "")
    h0 = h.currenthealth; c:GetAttacked(s2, 10); check("safe with two left", h.currenthealth == h0, ""); for i = twins(), 1, -1 do bf.wr_twins[i].components.health:Kill() end; c:GetAttacked(s2, 10); check("with none, hurt again", twins() == 0 and h.currenthealth < h0, h0 - h.currenthealth)
    deal(410); check("another for 400 more", twins() == 1, twins())
    w.Transform:SetPosition(ox - 30, 0, oz); Sleep(.5); check("follows a long trip", away() < 4, away()); w.Transform:SetPosition(ox, 0, oz); Sleep(.5)
    check("abigail doesn't hurt her", not a:auratest(bf.wr_twins[1]) and a.components.combat:IsAlly(bf.wr_twins[1]), "")
    -- a spider with a mind of its own
    twin = bf.wr_twins[1]; h:SetPercent(1); calm(); local wild = Spawn("spider"); wild.components.health:SetMaxHealth(5000); wild.entity:SetCanSleep(false); wild.Transform:SetPosition(ox - 6, 0, oz); wild.components.combat:SetTarget(w); h0 = h.currenthealth; local th = twin.components.health
    for i = 1, 140 do if th.currenthealth < th.maxhealth then break end Sleep(.25) end; check("a real spider falls for it", th.currenthealth < th.maxhealth and h.currenthealth == h0, th.currenthealth); wild:Remove()
    -- rest
    calm(); deal(100); calm(); G.TheSim:SetTimeScale(3); Sleep(18.5); check("still there 18 s after", twins() == 1, twins()); Sleep(3); check("gone 20 s after the fight", twins() == 0 and count("wr_twin") == 0 and bf.wr_dealt == 0, twins()); G.TheSim:SetTimeScale(1); check("the elixir goes on", w:GetDebuff("super_elixir_buff") == bf, "")
    deal(400); check("and calls again", twins() == 1, twins()); w.components.inventory:GiveItem(w.components.inventory:Unequip(G.EQUIPSLOTS.HEAD)); Sleep(1); check("wreath off: it goes on", w:GetDebuff("super_elixir_buff") == bf and twins() == 1, count("wr_twin")); bf.components.timer:SetTimeLeft("decay", .05); Sleep(1); check("until its time is up", not w:HasDebuff("super_elixir_buff") and count("wr_twin") == 0, count("wr_twin")); h0 = h.currenthealth; c:GetAttacked(s2, 10); check("and she can be hurt again", h.currenthealth < h0, ""); w.components.inventory:Equip(hat)
    heal(); s1.components.combat:SetTarget(w); s2.components.combat:SetTarget(w)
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
