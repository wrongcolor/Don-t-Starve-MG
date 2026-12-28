local G = GLOBAL
local Sleep, Spawn, Now = G.Sleep, G.SpawnPrefab, G.GetTime
local function check(name, ok, info) print(string.format("WRTEST %s %s | %s", ok and "PASS" or "FAIL", name, tostring(info))) end
local function near(a, b, e) return math.abs(a - b) <= (e or 0.01) end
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
    a.entity:SetCanSleep(false); Sleep(.2); a.sg:GoToState("idle"); a:SetBrain(nil); a.components.aura:Enable(false)
    local h, b, c = w.components.health, w.components.wr_bond, w.components.combat
    local function drink(p, n) local hh = p.components.inventory:GetEquippedItem(G.EQUIPSLOTS.HEAD)
        local old = p:GetDebuff("elixir_buff"); if old and old.prefab ~= "ghostlyelixir_" .. n .. "_buff" then p:RemoveDebuff("elixir_buff") end -- one at a time here, see slots.lua
        local r = G.BufferedAction(p, hh, G.ACTIONS.APPLYELIXIR, Spawn("ghostlyelixir_" .. n)):Do(); return p:GetDebuff("elixir_buff"), r end
    local function left(buff) return buff.components.timer:GetTimeLeft("decay") end
    local function dummy(prefab, dx, dz)
        local s = Spawn(prefab); s:SetBrain(nil); s.entity:SetCanSleep(false); if s.components.sleeper then s:RemoveComponent("sleeper") end
        s.components.health:SetMaxHealth(50000); s.components.combat:SetRetargetFunction(nil); s.components.combat:SetKeepTargetFunction(function() return true end)
        s.Transform:SetPosition(ox + dx, 0, oz + (dz or 0)); return s
    end
    local s1, s2, neutral, boss = dummy("spider", 2), dummy("spider", 2, 2), dummy("beefalo", -3), dummy("deerclops", -4, 2)
    local function lost(s) return 50000 - s.components.health.currenthealth end
    local function heal() for _, s in ipairs({ s1, s2, neutral, boss }) do s.components.health:SetPercent(1) end end
    local function hit(n) c:GetAttacked(s1, n) end

    -- nostrum
    local m0 = c.externaldamagemultipliers:Get(); local d0 = c:CalcDamage(s1, Spawn("spear"))
    local bf = drink(w, "attack")
    check("nostrum: damage x1.25", near(c:CalcDamage(s1, Spawn("spear")) / d0, 1.25), c:CalcDamage(s1, Spawn("spear")) / d0)
    check("nostrum: night vision kept, 6 min", w:HasDebuff("ghostvision_buff") and near(left(bf), 360, 1), left(bf))
    s1.components.combat:GetAttacked(w, 1); Sleep(3); s1.components.combat:GetAttacked(a, 1); check("nostrum: mark lasts past 2 s", b:Get() == 4, b:Get()); b:Set(0)
    local rec = w:GetSaveRecord(); check("buff is saved", rec.data.debuffable and rec.data.debuffable.debuffs.elixir_buff ~= nil, "")
    drink(w, "speed"); Sleep(.4)
    check("nostrum ends clean", near(c.externaldamagemultipliers:Get(), m0) and b.window_mult == nil and not w:HasDebuff("ghostvision_buff"), c.externaldamagemultipliers:Get())
    -- vigor
    local l = w.components.locomotor; check("vigor 1.15 and rough ground", near(l:ExternalSpeedMultiplier(), 1.15) and w:HasTag("vigorbuff"), l:ExternalSpeedMultiplier())
    -- unyielding: 25% now, 75% over 10 s
    bf = drink(w, "shield"); check("vigor ends clean", near(l:ExternalSpeedMultiplier(), 1) and not w:HasTag("vigorbuff"), l:ExternalSpeedMultiplier())
    check("unyielding lasts 4 min", near(left(bf), 240, 1), left(bf)); h:SetPercent(1); w.sg:GoToState("idle"); Sleep(.1); local h0 = h.currenthealth
    hit(40); check("unyielding: 10 of 40 now", near(h0 - h.currenthealth, 10, .1) and near(w.wr_debt, 30, .1), h0 - h.currenthealth)
    check("no flinch", w.sg.currentstate.name == "idle" and not w.sg:HasStateTag("nostunlock"), w.sg.currentstate.name)
    w:PushEvent("knockback", { knocker = s1, radius = 3 }); Sleep(.1); check("no knockback", w.sg.currentstate.name == "idle" and not w.sg:HasStateTag("nointerrupt"), w.sg.currentstate.name)
    Sleep(5); check("half paid at 5 s", near(h0 - h.currenthealth, 25, 2.5), h0 - h.currenthealth)
    Sleep(6); check("all paid, once", near(h0 - h.currenthealth, 40, .2) and w.wr_debt == nil and w.wr_debt_task == nil, h0 - h.currenthealth)
    h0 = h.currenthealth; hit(40); local prey = dummy("spider", 4); prey.components.health:SetVal(1); prey.components.combat:GetAttacked(s1, 9999); check("somebody else's kill forgives nothing", w.wr_debt ~= nil, w.wr_debt)
    prey = dummy("spider", 4); prey.components.combat:GetAttacked(w, 99999); check("her kill forgives it", w.wr_debt == nil, w.wr_debt); Sleep(1); check("nothing more to pay", near(h0 - h.currenthealth, 10, .1), h0 - h.currenthealth)
    hit(40); prey = dummy("spider", 4); prey.components.combat:GetAttacked(a, 99999); check("abigail's kill too", w.wr_debt == nil, w.wr_debt)
    h:SetVal(12); hit(40); h:SetVal(5); Sleep(11); check("paying never kills", near(h.currenthealth, 1, .1) and not h:IsDead() and w.wr_debt == nil, h.currenthealth)
    h:SetPercent(1); h0 = h.currenthealth; h:DoDelta(-10, nil, "hunger"); check("hunger isn't a blow", near(h0 - h.currenthealth, 10, .1) and w.wr_debt == nil, h0 - h.currenthealth)
    hit(40); h0 = h.currenthealth
    -- vengeance: whoever hurts her, from out of reach
    for i, s in ipairs({ s1, s2, boss }) do s.Transform:SetPosition(ox + 8, 0, oz + i * 2 - 3) end
    bf = drink(w, "retaliation"); check("debt outlives the elixir", w.wr_debt ~= nil and not w.wr_unyielding, w.wr_debt); Sleep(11); check("and is paid", w.wr_debt == nil and near(h0 - h.currenthealth, 30, .2), h0 - h.currenthealth)
    local sp = bf.wr_spirits; local function n() return sp.count:value() end; check("three spirits, 4 min", n() == 3 and near(left(bf), 229, 2), n())
    heal(); h:SetPercent(1); h0 = h.currenthealth; w.sg:GoToState("idle"); hit(10); check("the blow still hurts, one leaves", near(h0 - h.currenthealth, 10, .1) and n() == 2, n())
    Sleep(2.2); check("it hits the attacker for 60, only it", near(lost(s1), 60, .5) and lost(s2) == 0 and lost(neutral) == 0, lost(s1) .. " " .. lost(s2))
    local far = dummy("spider", 14); c:GetAttacked(far, 5); Sleep(2.5); check("follows a far attacker", near(lost(far), 60, .5), lost(far)); far:Remove(); sp.count:set(1)
    hit(5); check("none left", n() == 0, n()); Sleep(2.2); check("empty: no extra spirit", near(lost(s1), 120, .5), lost(s1))
    prey = dummy("spider", 4); prey.components.combat:GetAttacked(w, 99999); check("a kill brings one back", n() == 1, n())
    c:GetAttacked(w, 1); c:GetAttacked(a, 1); check("not against herself or abigail", n() == 1, n()); Sleep(15.2); check("one comes back by itself", n() >= 2 and n() <= 3, n())
    -- and whoever comes close
    local function place(s, dx, dz) s.Transform:SetPosition(ox + dx, 0, oz + dz) end; local function calm() for _, s in ipairs({ s1, s2, neutral, boss }) do s.components.combat:SetTarget(nil) end end
    calm(); heal(); sp.count:set(3); Sleep(1); check("quiet with nobody close", n() == 3 and lost(s1) == 0 and lost(neutral) == 0, n())
    place(s1, 5, 0); Sleep(.4); check("one goes for a monster that comes close", n() == 2, n()); Sleep(.8); check("and hits it", lost(s1) >= 60, lost(s1)); place(s1, 9, -1); Sleep(1.5); calm()
    heal(); sp.count:set(3); place(s1, 4, 0); place(s2, 4, 2); Sleep(.6); check("one for each", n() == 1, n()); place(s1, 9, -1); place(s2, 9, 1); Sleep(2); check("both hit once", near(lost(s1), 60, .5) and near(lost(s2), 60, .5), lost(s1) .. " " .. lost(s2))
    calm(); heal(); sp.count:set(3); neutral.components.combat:SetTarget(w); Sleep(.4); check("a neutral one only when it's after her", n() == 2, n()); neutral.components.combat:SetTarget(nil); Sleep(1.5); calm()
    sp.count:set(3); local asleep = Spawn("spider"); asleep:SetBrain(nil); asleep.entity:SetCanSleep(false); asleep.components.combat:SetRetargetFunction(nil); asleep.components.sleeper:GoToSleep(60); asleep.Transform:SetPosition(ox + 4, 0, oz); Sleep(.8); check("lets sleepers be", n() == 3 and asleep.components.sleeper:IsAsleep(), n()); asleep:Remove()
    local pet = dummy("spider", 4); w.components.leader:AddFollower(pet); Sleep(.6); check("and her followers", n() == 3, n()); pet:Remove()
    a.Transform:SetPosition(ox + 3, 0, oz); Sleep(.6); check("and abigail", n() == 3, n()); heal()
    for i, s in ipairs({ s1, s2, boss }) do place(s, 9, i * 2 - 3) end; sp.count:set(0)
    -- wreath off
    w.components.inventory:GiveItem(w.components.inventory:Unequip(G.EQUIPSLOTS.HEAD)); h0 = h.currenthealth; hit(10)
    check("wreath off ends it", not w:HasDebuff("elixir_buff") and not sp:IsValid() and near(h0 - h.currenthealth, 10, .1), h0 - h.currenthealth); w.components.inventory:Equip(hat); place(s1, 2, 0); place(s2, 2, 2); place(boss, -4, 2)
    -- leech
    bf = drink(w, "slowregen"); h:SetPercent(.5); h0 = h.currenthealth; Sleep(2.1); check("leech: nothing at rest", h.currenthealth == h0 and near(left(bf), 238, 1.5), h.currenthealth - h0)
    s1.components.combat:GetAttacked(w, 1); s2.components.combat:GetAttacked(w, 1); check("leech: 2 per hit, once a second", near(h.currenthealth - h0, 2), h.currenthealth - h0)
    Sleep(1.05); s1.components.combat:GetAttacked(w, 1); check("leech: again", near(h.currenthealth - h0, 4), h.currenthealth - h0)
    -- cure-all
    local arrow = 0; w:ListenForEvent("starthealthregen", function() arrow = arrow + 1 end)
    bf = drink(w, "fastregen"); h:SetPercent(.1); h0 = h.currenthealth; Sleep(3.1); check("cure: 5 per second", near(h.currenthealth - h0, 15, .1) and arrow == 1, (h.currenthealth - h0) .. " " .. arrow)
    local tm = bf.components.timer; tm:SetTimeLeft("decay", 101.5); Sleep(4); h0 = h.currenthealth; Sleep(3); check("cure: healing stops after 20 s, ward stays", h.currenthealth == h0 and w:HasDebuff("elixir_buff"), h.currenthealth - h0)
    hit(9999); check("ward: 25% health", near(h.currenthealth, h:GetMaxWithPenalty() * .25, .1), h.currenthealth); h0 = h.currenthealth
    hit(9999); check("ward: a second hit right after does nothing", h.currenthealth == h0, h.currenthealth); Sleep(1.2)
    check("ward: spent", not w:HasDebuff("elixir_buff") and not h:IsInvincible(), "")
    -- experience
    b:Set(20); drink(w, "revive"); check("experience: +50 bond", b:Get() == 70, b:Get()); Sleep(2); check("not fading yet", b:Get() == 70, b:Get())
    -- a real save and load of the ward
    bf = drink(w, "fastregen"); bf.components.timer:SetTimeLeft("decay", 60); rec = w.components.debuffable:OnSave(); w:RemoveDebuff("elixir_buff"); w.components.debuffable:OnLoad(rec); bf = w:GetDebuff("elixir_buff")
    h:SetPercent(.5); h0 = h.currenthealth; Sleep(2.1); check("loaded: time kept, no extra healing", bf and left(bf) < 60 and h.currenthealth == h0, bf and left(bf)); hit(9999); check("loaded ward works", not h:IsDead(), h.currenthealth); Sleep(1.2)
    -- other characters
    local o = player("wilson", "TEST2", ox, oz + 4); local oh = o.components.health
    oh:SetPercent(.5); bf = drink(o, "slowregen"); h0 = oh.currenthealth; Sleep(3.1); check("wilson: vanilla regen", near(oh.currenthealth - h0, 3, 1.1) and near(left(bf), 17, 1.5), oh.currenthealth - h0)
    bf = drink(o, "shield"); check("wilson: vanilla shield", near(left(bf), 120, 1), left(bf)); drink(o, "speed"); check("wilson: no extra speed", near(o.components.locomotor:ExternalSpeedMultiplier(), 1), "")
    drink(o, "fastregen"); oh:DoDelta(-9999, nil, "test", true, nil, true); check("wilson: no ward", oh:IsDead(), "")
    check("examine text", G.STRINGS.CHARACTERS.WENDY.DESCRIBE.GHOSTLYELIXIR_SHIELD:find("later") ~= nil, G.STRINGS.CHARACTERS.WENDY.DESCRIBE.GHOSTLYELIXIR_SHIELD)
    h:DoDelta(-9999, nil, "test", true, nil, true); check("no elixir: dies normally", h:IsDead(), "")
    print("WRTEST DONE")
end
AddSimPostInit(function() G.TheWorld:DoTaskInTime(2, function() G.StartThread(run) end) end)
