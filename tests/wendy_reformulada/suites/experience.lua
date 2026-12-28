-- Ghastly Experience on Abigail.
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
    local c, aura = a.components.combat, a.components.aura
    local function size() return (a.Transform:GetScale()) end
    local function mult() return c.externaldamagemultipliers:Get() end
    gb:SetBondLevel(1); local radius = aura.radius; local bf = give(a, "revive")
    check("4 min, top bond", near(left(bf), 240, 2) and gb.bondlevel == 3, left(bf)); check("starts small", bf.wr_level == 0 and size() == 1 and mult() == 1, size())
    s.components.combat:GetAttacked(a, 149); check("149: not yet", bf.wr_level == 0, bf.wr_level); s.components.combat:GetAttacked(w, 5); check("both sisters count", bf.wr_level == 1, bf.wr_level)
    check("bigger, stronger, reaches farther", near(size(), 1.06) and near(mult(), 1.08) and near(aura.radius, radius * 1.06), size() .. " " .. mult() .. " " .. aura.radius)
    s.components.combat:GetAttacked(a, 9999); check("one level a blow", bf.wr_level == 2, bf.wr_level)
    local rec = a.components.debuffable:OnSave(); clear(); check("over: herself again", size() == 1 and mult() == 1 and aura.radius == radius, size()); a.components.debuffable:OnLoad(rec); bf = get(a); check("saved and loaded", bf and bf.wr_level == 2 and near(size(), 1.12) and near(mult(), 1.16), bf and bf.wr_level)
    give(a, "revive"); check("another dose keeps the level", get(a) == bf and bf.wr_level == 2 and near(left(bf), 240, 2), bf.wr_level)
    for _ = 1, 6 do s.components.combat:GetAttacked(a, 150) end; check("five at most", bf.wr_level == 5 and near(size(), 1.3) and near(mult(), 1.4), bf.wr_level)
    Sleep(1.5); local s0 = s.components.health.currenthealth; check("nobody fighting: no howl", a.sg.currentstate.name ~= "wr_mourning", a.sg.currentstate.name)
    s:RemoveTag("noauradamage"); s.components.combat:SetKeepTargetFunction(function() return true end); s.components.combat:SetTarget(w); Sleep(.6); check("fully grown she howls", a.sg.currentstate.name == "wr_mourning", a.sg.currentstate.name); Sleep(.7)
    check("60 to who fights, and fear", near(s0 - s.components.health.currenthealth, 60, 1) and s.components.hauntable.panic, s0 - s.components.health.currenthealth); s0 = s.components.health.currenthealth
    s.components.combat:SetTarget(w); Sleep(8); check("not again so soon", s.components.health.currenthealth == s0, s0 - s.components.health.currenthealth); s.components.combat:SetTarget(w); Sleep(4.5); check("every 12 s", near(s0 - s.components.health.currenthealth, 60, 1), s0 - s.components.health.currenthealth)
    give(a, "attack"); check("with nostrum: 70", near(c:CalcDamage(s), 70, .5), c:CalcDamage(s))
    a.components.health:Kill(); Sleep(.5); check("death ends it", size() == 1 and mult() == 1 and get(a) == nil, size())
    w.components.wr_bond:Set(0); give(w, "revive"); check("on wendy as before", w.components.wr_bond:Get() == 50 and w.Transform:GetScale() == 1, w.components.wr_bond:Get())
    print("WRTEST DONE")
end
AddSimPostInit(function() G.TheWorld:DoTaskInTime(2, function() G.StartThread(run) end) end)
