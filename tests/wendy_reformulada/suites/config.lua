-- The configuration screen: run.sh starts this world with some of the rules changed.
local G = GLOBAL
local Sleep, Spawn = G.Sleep, G.SpawnPrefab
local MOD = "wendy_reformulada"
local CHANGED = { TWIN_COST = 5, SWAP_COST = 30, MOURNING_COST = 75, BOND_GAIN = 8, DAY_DAMAGE = 30, MAX_ELIXIRS = 1, PASSAGE_COOLDOWN = 0, PASSAGE_SANITY_MULT = 2 }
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
        elseif not o.client and #o.options > 1 and o.name ~= "ALL_SKILLS" then table.insert(bad, "does nothing " .. o.name) end
    end
    check("every option is sound and reaches the mod", #bad == 0, table.concat(bad, ", "))
    check("every rule is on the screen", listed == G.GetTableSize(rules) and listed > 0, listed)
    check("starting costs 10, 20, 50", env.WR.TWIN_COST == 10 and env.WR.SWAP_COST == 20 and env.WR.MOURNING_COST == 50, "")

    -- the game's own screen, for a world and for a player
    local Screen = G.require("screens/redux/modconfigurationscreen")
    for _, client in ipairs({ false, true }) do
        local ok, ui = G.pcall(Screen, MOD, client)
        check("screen opens, client " .. tostring(client), ok, ui)
        if ok then
            local titles, keys = 0, 0
            for _, d in ipairs(ui.optionwidgets) do if d.is_header then titles = titles + 1 end; if d.option.name:sub(1, 4) == "KEY_" then keys = keys + 1 end end
            check("sections and keys", titles == (client and 6 or 5) and keys == (client and 3 or 0), titles .. " " .. keys); ui:Kill()
        end
    end

    -- in play
    local portal; for _, v in pairs(G.Ents) do if v.prefab == "multiplayer_portal" then portal = v end end
    local x, _, z = portal.Transform:GetWorldPosition(); x = x + 8; G.TheWorld:PushEvent("ms_setphase", "day"); Sleep(.3)
    local w = Spawn("wendy"); w.userid = "TEST"; w.entity:SetCanSleep(false); w.Transform:SetPosition(x, 0, z); w.components.hunger:Pause(); w.components.grue:AddImmunity("t"); Sleep(1)
    local gb = w.components.ghostlybond; gb:Summon(Spawn("abigail_flower")); local a = gb.ghost; a.entity:SetCanSleep(false); Sleep(.2); a.sg:GoToState("idle"); a:SetBrain(nil); a.components.aura:Enable(false)
    local b, rpc = w.components.wr_bond, G.GetModRPCHandler(MOD, "strike")
    local s = Spawn("spider"); s:SetBrain(nil); s.entity:SetCanSleep(false); s.components.health:SetMaxHealth(5000); s.components.combat:SetRetargetFunction(nil); s.Transform:SetPosition(x + 2, 0, z)
    local function pays(name, target) b:Set(100); b:TouchCombat(); w.wr_last_strike = nil; rpc(w, name, target); return 100 - b:Get() end
    check("abigail's damage by day", a.components.combat.defaultdamage == 30, a.components.combat.defaultdamage)
    b:Set(0); s.components.combat:GetAttacked(w, 1); s.components.combat:GetAttacked(a, 1); check("bond per hit", b:Get() == 8, b:Get())
    local n = pays("swap"); check("swap", n == 30, n); Sleep(1); n = pays("twin", s); check("twin", n == 5, n); Sleep(3); a.components.aura:Enable(false); a.sg:GoToState("idle")
    n = pays("mourning"); check("mourning", n == 75, n); b:StopMourning()
    for _, e in ipairs({ "attack", "speed" }) do Spawn("ghostlyelixir_" .. e).components.ghostlyelixir:Apply(w, a) end
    local found; found = 0; for _, d in pairs(a.components.debuffable.debuffs) do if d.inst.prefab:find("^ghostlyelixir_") then found = found + 1 end end
    check("one elixir at a time", found == 1, found)
    print("WRTEST DONE")
end
AddSimPostInit(function() G.TheWorld:DoTaskInTime(2, function() G.StartThread(run) end) end)
