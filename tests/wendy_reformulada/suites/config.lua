-- The configuration screen: run.sh starts this world with some of the rules changed.
local G = GLOBAL
local Sleep, Spawn = G.Sleep, G.SpawnPrefab
local MOD = "wendy_reformulada"
local CHANGED = { FUSION_TIME = 10, FUSION_BURST_DAMAGE = 300, BOND_GAIN = 8, DAY_DAMAGE = 30, MAX_ELIXIRS = 1, PASSAGE_COOLDOWN = 0, PASSAGE_SANITY_MULT = 2 }
local function check(name, ok, info) print(string.format("WRTEST %s %s | %s", ok and "PASS" or "FAIL", name, tostring(info))) end
local function run()
    local WR = G.ModManager:GetMod(MOD).env.WR
    local options = G.KnownModIndex:GetModInfo(MOD).configuration_options
    -- the numbers as they are with nothing configured, and which are configurable
    local env, rules = { ipairs = ipairs }, {}
    env.GetModConfigData = function(name) rules[name] = true end
    local fn = G.kleiloadlua(G.MODS_ROOT .. MOD .. "/main/numbers.lua"); G.setfenv(fn, env); fn()
    local seen, bad, listed = {}, {}, 0
    for _, o in ipairs(options) do
        if seen[o.name] then table.insert(bad, "twice " .. o.name) end; seen[o.name] = true
        local found = false; for _, c in ipairs(o.options) do found = found or c.data == o.default end
        if not found then table.insert(bad, "default not offered " .. o.name) end
        if rules[o.name] then
            listed = listed + 1
            if env.WR[o.name] ~= o.default then table.insert(bad, "default differs " .. o.name) end
            local want = CHANGED[o.name]; if want == nil then want = o.default end
            if WR[o.name] ~= want then table.insert(bad, o.name .. "=" .. tostring(WR[o.name])) end
        elseif not o.client and #o.options > 1 and o.name:sub(1, 6) ~= "SKILL_" then table.insert(bad, "does nothing " .. o.name) end
    end
    check("every option is sound and reaches the mod", #bad == 0, table.concat(bad, ", "))
    check("every rule is on the screen", listed == G.GetTableSize(rules) and listed > 0, listed)
    check("fusion: 15 s and 150", env.WR.FUSION_TIME == 15 and env.WR.FUSION_BURST_DAMAGE == 150, "")

    -- the game's own screen, for a world and for a player
    local Screen = G.require("screens/redux/modconfigurationscreen")
    for _, client in ipairs({ false, true }) do
        local ok, ui = G.pcall(Screen, MOD, client)
        check("screen opens, client " .. tostring(client), ok, ui)
        if ok then
            local titles, keys = 0, 0
            for _, d in ipairs(ui.optionwidgets) do if d.is_header then titles = titles + 1 end; if d.option.name:sub(1, 4) == "KEY_" then keys = keys + 1 end end
            check("sections and keys", titles == (client and 6 or 5) and keys == (client and 1 or 0), titles .. " " .. keys); ui:Kill()
        end
    end

    -- in play
    local portal; for _, v in pairs(G.Ents) do if v.prefab == "multiplayer_portal" then portal = v end end
    local x, _, z = portal.Transform:GetWorldPosition(); x = x + 8; G.TheWorld:PushEvent("ms_setphase", "day"); Sleep(.3)
    local w = Spawn("wendy"); w.userid = "TEST"; w.entity:SetCanSleep(false); w.Transform:SetPosition(x, 0, z); w.components.hunger:Pause(); w.components.grue:AddImmunity("t"); Sleep(1)
    local gb = w.components.ghostlybond; gb:Summon(Spawn("abigail_flower")); local a = gb.ghost; a.entity:SetCanSleep(false); Sleep(.2); a.sg:GoToState("idle"); a:SetBrain(nil); a.components.aura:Enable(false)
    local b, rpc = w.components.wr_bond, G.GetModRPCHandler(MOD, "fusion")
    local s = Spawn("spider"); s:SetBrain(nil); s.entity:SetCanSleep(false); s.components.health:SetMaxHealth(5000); s.components.combat:SetRetargetFunction(nil); s.Transform:SetPosition(x + 2, 0, z)
    check("abigail's damage by day", a.components.combat.defaultdamage == 30, a.components.combat.defaultdamage)
    b:Set(0); s.components.combat:GetAttacked(w, 1); s.components.combat:GetAttacked(a, 1); check("bond per hit", b:Get() == 8, b:Get())
    b:Set(100); s.components.combat:SetTarget(w); rpc(w); local t0 = G.GetTime(); s.components.health:SetPercent(1); Sleep(.6); s:RemoveDebuff("abigail_vex_debuff"); while b:IsFused() and G.GetTime() - t0 < 14 do Sleep(0) end
    check("fusion of 10 s", math.abs(G.GetTime() - t0 - 10) < .6, G.GetTime() - t0); local hurt = 5000 - s.components.health.currenthealth; check("burst of 300", hurt >= 299 and hurt < 340, hurt); a.components.aura:Enable(false); a.sg:GoToState("idle")
    -- 5 extra points, the paths closed
    local up = w.components.skilltreeupdater; check("5 extra points", up:GetAvailableSkillPoints() == 5, up:GetAvailableSkillPoints())
    up:AddSkillXP(160, nil, true); check("on top of the earned ones", up:GetAvailableSkillPoints() == 20, up:GetAvailableSkillPoints())
    local TREE = G.require("prefabs/skilltree_defs").SKILLTREE_DEFS.wendy; for _ = 1, 12 do for name, def in pairs(TREE) do if def.rpc_id and not up:IsActivated(name) then up:ActivateSkill(name, nil, true) end end end
    local taken = G.GetTableSize(up:GetActivatedSkills()); check("paths: a boss first, and only one of them", TREE.wendy_shadow_lock_1.lock_open("wendy", {}) == false and TREE.wendy_lunar_lock_1.lock_open("wendy", {}) == false and not (up:IsActivated("wendy_shadow_1") and up:IsActivated("wendy_lunar_1")) and taken <= 20, taken)
    for _, e in ipairs({ "attack", "speed" }) do Spawn("ghostlyelixir_" .. e).components.ghostlyelixir:Apply(w, a) end
    local found; found = 0; for _, d in pairs(a.components.debuffable.debuffs) do if d.inst.prefab:find("^ghostlyelixir_") then found = found + 1 end end
    check("one elixir at a time", found == 1, found)
    print("WRTEST DONE")
end
AddSimPostInit(function() G.TheWorld:DoTaskInTime(2, function() G.StartThread(run) end) end)
