-- Up to three elixirs at once on each sister, their icons, and carrying heavy
-- things with Vigor Mortis.
local G = GLOBAL
local Sleep, Spawn = G.Sleep, G.SpawnPrefab
local function check(name, ok, info) print(string.format("WRTEST %s %s | %s", ok and "PASS" or "FAIL", name, tostring(info))) end
local function near(a, b, e) return math.abs(a - b) <= (e or 0.01) end
local function run()
    local portal; for _, v in pairs(G.Ents) do if v.prefab == "multiplayer_portal" then portal = v end end
    local ox, _, oz = portal.Transform:GetWorldPosition(); ox = ox + 8
    G.TheWorld:PushEvent("ms_setclocksegs", { day = 16, dusk = 0, night = 0 }); G.TheWorld:PushEvent("ms_setphase", "day"); Sleep(.3)
    local w = Spawn("wendy"); w.userid = "TEST"; w.entity:SetCanSleep(false); w.Transform:SetPosition(ox, 0, oz)
    w.components.hunger:Pause(); w.components.grue:AddImmunity("t"); w.components.temperature:SetTemp(30); Sleep(1); w.components.health:SetInvincible(false)
    local hat = Spawn("ghostflowerhat"); w.components.inventory:Equip(hat)
    local gb = w.components.ghostlybond; gb:Summon(Spawn("abigail_flower")); local a = gb.ghost
    a.entity:SetCanSleep(false); Sleep(.2); a.sg:GoToState("idle"); a:SetBrain(nil); a.components.aura:Enable(false)
    local function give(t, n) local e = Spawn("ghostlyelixir_" .. n); local ok = e.components.ghostlyelixir:Apply(w, t == w and hat or a); if e:IsValid() then e:Remove() end return ok end
    local function has(t, list)
        local n, want = 0, {}; for v in list:gmatch("%S+") do want["ghostlyelixir_" .. v .. "_buff"] = true; n = n + 1 end
        local found = {}; for _, d in pairs(t.components.debuffable.debuffs) do if d.inst.prefab:find("ghostlyelixir_") == 1 then table.insert(found, d.inst.prefab) end end
        local ok = #found == n; for _, p in ipairs(found) do ok = ok and want[p] end
        return ok, table.concat(found, " ")
    end
    local bar = w.components.pethealthbar
    local function icons(t, x, y, z)
        local got = t == a and { bar._symbol:value(), bar._symbol2:value(), bar.wr_symbol3:value() } or { w._buffsymbol:value(), w.wr_buffsymbol2:value(), w.wr_buffsymbol3:value() }
        for i, n in ipairs({ x, y, z }) do if got[i] ~= (n == 0 and 0 or G.hash("ghostlyelixir_" .. n .. "_buff")) then return false, i .. " " .. tostring(got[i]) end end
        return true, ""
    end
    local function both(name, ok, info) check(name, ok, info) end
    local dmg = a.components.combat

    -- Abigail
    check("first one", give(a, "attack") and dmg.defaultdamage == 50, dmg.defaultdamage); both("icon", icons(a, "attack", 0, 0))
    give(a, "speed"); give(a, "shield"); both("three at once", has(a, "attack speed shield")); both("three icons", icons(a, "attack", "speed", "shield")); a:UpdateDamage(); check("all of them work", dmg.defaultdamage == 50 and a.components.locomotor:ExternalSpeedMultiplier() > 1.5, a.components.locomotor:ExternalSpeedMultiplier())
    local foe = Spawn("spider"); foe:SetBrain(nil); foe.entity:SetCanSleep(false); foe.components.health:SetMaxHealth(9999); foe.Transform:SetPosition(ox + 3, 0, oz)
    local function shield() a:RemoveDebuff("forcefield"); a.components.combat:GetAttacked(foe, 5); local f = a:GetDebuff("forcefield"); local p = f and f.prefab; a:RemoveDebuff("forcefield"); return p end
    local plain = "abigailforcefield"; local long = shield(); check("the long shield, from the oldest but one", long ~= nil and long ~= plain, long)
    give(a, "retaliation"); both("a fourth takes the oldest's place", has(a, "speed shield retaliation")); a:UpdateDamage(); check("the oldest is really gone", dmg.defaultdamage == 20, dmg.defaultdamage); both("icons move up", icons(a, "speed", "shield", "retaliation")); check("still the long shield", shield() == long, "")
    a:AddDebuff("forcefield", "abigailforcefield"); a.wr_vengeance = nil; a.components.combat:GetAttacked(foe, 5); check("and it stores blows", (a.wr_vengeance or 0) > 0, a.wr_vengeance); a:RemoveDebuff("forcefield")
    give(a, "speed"); both("another dose takes no place", has(a, "speed shield retaliation")); give(a, "shadow"); both("the renewed one isn't the oldest; supers count", has(a, "speed retaliation shadow"))
    give(a, "lunar"); both("both supers", has(a, "speed shadow lunar")); check("lunar's damage", a.components.planardamage:GetDamage() >= 10, a.components.planardamage:GetDamage())
    a:PushEvent("onareaattackother", { target = foe }); local v = foe:GetDebuff("abigail_vex_debuff"); check("shadow's curse", v and v.prefab == "abigail_vex_shadow_debuff", v and v.prefab)
    local p0 = a.components.planardamage:GetDamage(); a:SetToGestalt(); local p1 = a.components.planardamage:GetDamage(); a:SetToNormal(); a.components.aura:Enable(false); check("lunar form's bonus, and back", p1 ~= p0 and near(a.components.planardamage:GetDamage(), p0), p0 .. " " .. p1)
    -- saved, order included
    local rec = a.components.debuffable:OnSave(); for _, slot in ipairs({ "elixir_buff", "elixir_buff_2", "elixir_buff_3", "super_elixir_buff", "super_elixir_buff_2" }) do a:RemoveDebuff(slot) end
    both("all removed", has(a, "")); both("no icons", icons(a, 0, 0, 0)); a.components.debuffable:OnLoad(rec); both("all loaded", has(a, "speed shadow lunar")); both("in the same order", icons(a, "speed", "shadow", "lunar"))
    give(a, "slowregen"); both("the oldest leaves after loading too", has(a, "shadow lunar slowregen")); give(a, "fastregen"); a:updatehealingbuffs(); both("two that heal", has(a, "lunar slowregen fastregen"))
    give(a, "revive"); both("experience takes a place like the others", has(a, "slowregen fastregen revive"))
    rec = a.components.debuffable:OnSave(); for _, slot in ipairs({ "elixir_buff", "elixir_buff_2", "elixir_buff_3" }) do a:RemoveDebuff(slot) end; a.components.debuffable:OnLoad(rec); both("loaded in order", icons(a, "slowregen", "fastregen", "revive"))

    -- Wendy
    local l = w.components.locomotor; local base = l:GetSpeedMultiplier(); local rock = Spawn("cavein_boulder"); w.components.inventory:Equip(rock); check("carrying", w.components.inventory:IsHeavyLifting(), ""); local heavy = l:GetSpeedMultiplier() / base
    check("heavy: 15% of her speed", near(heavy, .15), heavy); give(w, "speed"); heavy = l:GetSpeedMultiplier() / base; check("with vigor: 86%", near(heavy, .75 * 1.15), heavy); w.components.inventory:DropItem(rock); rock:Remove(); check("nothing else changes", near(l:GetSpeedMultiplier() / base, 1.15), l:GetSpeedMultiplier() / base)
    local marble = Spawn("armormarble"); w.components.inventory:Equip(marble); check("marble armor as in vanilla", near(l:GetSpeedMultiplier() / base, 1.15 * .95), l:GetSpeedMultiplier() / base); marble:Remove()
    give(w, "shield"); give(w, "retaliation"); both("wendy: three at once", has(w, "speed shield retaliation")); both("her icons", icons(w, "speed", "shield", "retaliation"))
    local h = w.components.health; h:SetPercent(1); local h0, buff = h.currenthealth; w.components.combat:GetAttacked(foe, 40); for _, d in pairs(w.components.debuffable.debuffs) do if d.inst.wr_spirits then buff = d.inst end end; check("two work on one blow", near(h0 - h.currenthealth, 10, .5) and buff ~= nil and buff.wr_spirits.count:value() < 3, h0 - h.currenthealth)
    give(w, "shadow"); both("a super takes the oldest's place", has(w, "shield retaliation shadow")); check("vigor's gone", not w:HasTag("vigorbuff") and near(l:GetSpeedMultiplier() / base, 1), ""); give(w, "lunar"); both("both supers on her", has(w, "retaliation shadow lunar"))
    -- icons on screen: a headless server can't draw, so the calls are only noted down
    local UIAnim = G.require("widgets/uianim"); local _Get = UIAnim.GetAnimState
    UIAnim.GetAnimState = function(self) if self.noted == nil then self.noted = G.setmetatable({}, { __index = function(t, key) return function(_, ...) G.rawset(t, "_" .. key, { ... }) end end }) end return self.noted end
    local function drawn(icon, n) local o = G.rawget(icon.noted, "_OverrideSymbol"); return o ~= nil and o[2] == "status_abigail" and o[3] == G.hash("ghostlyelixir_" .. n .. "_buff") end
    local ok, err = G.pcall(function()
        for _, k in ipairs({ "health", "pethealth" }) do
            local Badge = G.require("widgets/" .. k .. "badge"); local b = Badge(w, { 1, 1, 1, 1 }, "status_abigail", { 1, 1, 1, 1 })
            if k == "health" then b:UpdateBuff(w._buffsymbol:value()); check("heart: three icons", b.buffsymbol ~= 0 and b.wr_icon2.wr_symbol == G.hash("ghostlyelixir_shadow_buff") and drawn(b.wr_icon2, "shadow") and drawn(b.wr_icon3, "lunar"), "")
            else b:SetValues(bar:GetSymbol(), bar:GetSymbol2(), 1, 0, 100, 0, nil, nil); check("abigail's badge: three icons", b.buffsymbol ~= 0 and b.buffsymbol2 ~= 0 and b.wr_icon3.wr_symbol == bar.wr_symbol3:value() and drawn(b.wr_icon3, "revive"), "") end
        end
    end); check("badges are drawn", ok, err); UIAnim.GetAnimState = _Get
    w.components.inventory:GiveItem(w.components.inventory:Unequip(G.EQUIPSLOTS.HEAD)); both("wreath off: all three go on", has(w, "retaliation shadow lunar")); both("and their icons", icons(w, "retaliation", "shadow", "lunar")); check("they are found again", w:GetDebuff("elixir_buff") ~= nil and not w.wr_wreath_off, ""); check("nothing left behind", not w.wr_unyielding, "")
    w.components.inventory:Equip(hat); give(w, "attack"); give(w, "speed"); give(w, "fastregen"); h:Kill(); Sleep(.5); both("death too", has(w, ""))
    -- somebody else with the wreath keeps the vanilla rule
    local x = Spawn("wilson"); x.userid = "T2"; x.entity:SetCanSleep(false); x.Transform:SetPosition(ox + 6, 0, oz); Sleep(.5); local hat2 = Spawn("ghostflowerhat"); x.components.inventory:Equip(hat2)
    for _, n in ipairs({ "attack", "speed" }) do local e = Spawn("ghostlyelixir_" .. n); e.components.ghostlyelixir:Apply(w, hat2) end; both("others: one, as in vanilla", has(x, "speed")); x.components.inventory:Unequip(G.EQUIPSLOTS.HEAD); both("and it ends with the wreath", has(x, ""))
    print("WRTEST DONE")
end
AddSimPostInit(function() G.TheWorld:DoTaskInTime(2, function() G.StartThread(run) end) end)
