-- The elixirs of darkness and of light, on Wendy and on Abigail.
local G = GLOBAL
local Sleep, Spawn, Now = G.Sleep, G.SpawnPrefab, G.GetTime
local function check(name, ok, info) print(string.format("WRTEST %s %s | %s", ok and "PASS" or "FAIL", name, tostring(info))) end
local function near(a, b, e) return math.abs(a - b) <= (e or 0.01) end
local function count(prefab) local n = 0; for _, v in pairs(G.Ents) do if v.prefab == prefab then n = n + 1 end end return n end
local function run()
    local portal; for _, v in pairs(G.Ents) do if v.prefab == "multiplayer_portal" then portal = v end end
    local ox, _, oz = portal.Transform:GetWorldPosition(); ox = ox + 8
    G.TheWorld:PushEvent("ms_setphase", "day"); Sleep(.3)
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

    -- darkness on Wendy
    local bf, ok, _, rest = drink(w, "shadow"); check("she drinks darkness, one dose", bf and ok and rest == 1, rest); check("8 min", bf and near(left(bf), 480, 1), bf and left(bf))
    drink(w, "attack"); check("alongside a regular one", w:GetDebuff("super_elixir_buff") == bf and w:HasDebuff("super_elixir_buff"), ""); w:RemoveDebuff("elixir_buff")
    local n0 = w.components.combat:CalcDamage(s1, w.components.inventory:GetEquippedItem(G.EQUIPSLOTS.HANDS))
    local got = {}; s1:ListenForEvent("attacked", function(_, d) table.insert(got, d) end)
    swing(w, s1); check("twin appears", count("wr_twin") == 1 and near(lost(s1), n0, .1), lost(s1)); Sleep(.6)
    check("twin: half the blow, planar, once", got[2] ~= nil and near(got[2].damage, n0 * .5, .6) and #got == 2, #got .. " " .. tostring(got[2] and got[2].damage) .. " " .. n0)
    check("twin curses, 4 s", vex(s1) == "abigail_vex_shadow_debuff", vex(s1)); Sleep(2.6); check("still cursed past 2 s", vex(s1) ~= nil, ""); Sleep(1.6); check("then it ends", vex(s1) == nil, vex(s1)); check("twins are gone", count("wr_twin") == 0, count("wr_twin"))
    s1.components.combat:GetAttacked(w, 5); Sleep(.1); check("only her own swings", count("wr_twin") == 0, "")
    w.components.inventory:GiveItem(w.components.inventory:Unequip(G.EQUIPSLOTS.HEAD)); check("wreath off ends it", not w:HasDebuff("super_elixir_buff"), ""); w.components.inventory:Equip(hat)
    -- darkness on Abigail: the spread
    a:AddDebuff("super_elixir_buff", "ghostlyelixir_shadow_buff"); heal(); local victim = dummy("spider", 3, 1, w); a:PushEvent("onareaattackother", { target = victim })
    check("abigail's vanilla shadow curse", vex(victim) == "abigail_vex_shadow_debuff", vex(victim)); victim.components.health:Kill(); Sleep(.5)
    check("curse spreads: 20 and marked", near(lost(s1), 20, .6) and near(lost(s2), 20, .6) and vex(s1) ~= nil and vex(s2) ~= nil, lost(s1) .. " " .. lost(s2)); check("neutral left out", lost(neutral) == 0 and vex(neutral) == nil, lost(neutral))
    a:PushEvent("onareaattackother", { target = s1 }); Sleep(4); check("8 s, not cut by her next touch", vex(s1) ~= nil and vex(s2) ~= nil, ""); Sleep(5); check("then gone", vex(s1) == nil and vex(s2) == nil, "")
    heal(); local v1, v2 = dummy("spider", 3, 1, w), dummy("spider", 4, 3, w); v2.components.health:SetVal(10); a:PushEvent("onareaattackother", { target = v1 }); v1.components.health:Kill(); Sleep(.9)
    check("a chain: the second death spreads again", v2.components.health:IsDead() and lost(s1) > 38, lost(s1)); a:RemoveDebuff("super_elixir_buff"); Sleep(9)
    heal(); victim = dummy("spider", 3, 1, w); a:PushEvent("onareaattackother", { target = victim }); victim.components.health:Kill(); Sleep(.5); check("a common curse doesn't spread", lost(s1) == 0, lost(s1))

    -- light on Wendy
    bf, ok = drink(w, "lunar"); check("she drinks light, 4 min", bf and ok and near(left(bf), 240, 1), bf and left(bf)); local moon = bf.wr_moon; check("moon starts new", moon.phase:value() == 0, moon.phase:value())
    heal(); for i = 1, 6 do swing(w, s1) end; check("two phases after 6", moon.phase:value() == 2, moon.phase:value())
    for i = 1, 6 do Sleep(.45); swing(a, s1) end; check("abigail fills it too: full", moon.phase:value() == 4 and count("wr_moonfall") == 0, moon.phase:value())
    swing(a, s1); check("one of hers per swing", moon.phase:value() == 4, ""); for i = 1, 3 do swing(w, s1) end; check("falls, and starts over", count("wr_moonfall") == 1 and moon.phase:value() == 0, moon.phase:value())
    heal(); h:SetPercent(.3); ah:SetPercent(.3); local h0, ah0 = h.currenthealth, ah.currenthealth; Sleep(.7)
    check("fall: 80 around", near(lost(s1), 80, 1) and near(lost(s2), 80, 1) and lost(neutral) == 0, lost(s1) .. " " .. lost(s2) .. " " .. lost(neutral))
    Sleep(4); check("moonlight heals both", near(h.currenthealth - h0, 12, 3.1) and ah.currenthealth - ah0 >= 45, (h.currenthealth - h0) .. " " .. (ah.currenthealth - ah0)); check("and burns", near(lost(s1) - 80, 40, 11), lost(s1) - 80)
    Sleep(6); check("the circle goes away", count("wr_moonfall") == 0, count("wr_moonfall")); check("8 ticks in all", near(lost(s1), 160, 1) and near(h.currenthealth - h0, 24, .1), lost(s1) .. " " .. (h.currenthealth - h0))
    w:RemoveDebuff("super_elixir_buff"); check("moon leaves with it", not moon:IsValid() and w.wr_FillMoon == nil, ""); swing(a, s1)
    -- light on Abigail
    Sleep(.5); a:AddDebuff("super_elixir_buff", "ghostlyelixir_lunar_buff"); check("vanilla planar bonus kept", a.components.planardamage:GetDamage() >= 10, a.components.planardamage:GetDamage())
    heal(); for i = 1, 4 do swing(a, s1); Sleep(.45) end; check("no burst yet", lost(s2) == 0, lost(s2)); swing(a, s1); check("the fifth bursts: 40 around", near(lost(s2), 40, 1) and lost(neutral) == 0, lost(s2))
    for i = 1, 4 do Sleep(.45); swing(a, s1) end; check("counting again", near(lost(s2), 40, 1), lost(s2))
    -- the rest
    local rec = (drink(w, "lunar")); rec = w.components.debuffable:OnSave(); w:RemoveDebuff("super_elixir_buff"); w.components.debuffable:OnLoad(rec); check("saved and loaded", w:HasDebuff("super_elixir_buff") and w.wr_FillMoon ~= nil, "")
    local o = player("wilson", "TEST2", ox, oz + 6); local _, ok2, why, rest2 = drink(o, "shadow"); check("wilson still refuses", ok2 == false and why == "TOO_SUPER" and rest2 == 2, why)
    check("examine text", G.STRINGS.CHARACTERS.WENDY.DESCRIBE.GHOSTLYELIXIR_LUNAR ~= nil and G.STRINGS.RECIPE_DESC.GHOSTLYELIXIR_SHADOW:find("curse") ~= nil, G.STRINGS.RECIPE_DESC.GHOSTLYELIXIR_SHADOW)
    h:Kill(); Sleep(.5); check("death cleans up", not w:HasDebuff("super_elixir_buff") and count("wr_moon") == 0, count("wr_moon"))
    print("WRTEST DONE")
end
AddSimPostInit(function() G.TheWorld:DoTaskInTime(2, function() G.StartThread(run) end) end)
