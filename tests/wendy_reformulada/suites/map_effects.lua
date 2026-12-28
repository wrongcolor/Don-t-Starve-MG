local G = GLOBAL
local Sleep, Spawn = G.Sleep, G.SpawnPrefab
local function check(name, ok, info) print(string.format("WRTEST %s %s | %s", ok and "PASS" or "FAIL", name, tostring(info))) end
local function count(p) local n = 0; for _, v in pairs(G.Ents) do if v.prefab == p then n = n + 1 end end return n end
local function run()
    local portal; for _, v in pairs(G.Ents) do if v.prefab == "multiplayer_portal" then portal = v end end
    local ox, _, oz = portal.Transform:GetWorldPosition(); ox = ox + 8
    local w = Spawn("wendy"); w.userid = "TEST"; w.entity:SetCanSleep(false); w.Transform:SetPosition(ox, 0, oz); w.components.grue:AddImmunity("t"); Sleep(1)
    local gb = w.components.ghostlybond; gb:Summon(Spawn("abigail_flower")); local a = gb.ghost; a.entity:SetCanSleep(false); Sleep(.2); a.sg:GoToState("idle"); a:SetBrain(nil); a.components.aura:Enable(false)
    -- art that must exist
    check("badge icon in atlas", G.TheSim:AtlasContains(G.GetInventoryItemAtlas("abigail_flower_level0.tex"), "abigail_flower_level0.tex"), G.GetInventoryItemAtlas("abigail_flower_level0.tex"))
    check("map icons in atlas", G.GetMinimapAtlas_Internal("abigail_flower.png") and G.TheSim:AtlasContains(G.GetMinimapAtlas_Internal("abigail_flower.png"), "abigail_flower.png") and G.TheSim:AtlasContains(G.GetMinimapAtlas_Internal("gravestones.png"), "gravestones.png"), G.GetMinimapAtlas_Internal("abigail_flower.png"))
    -- graves, menu payload
    local gs = {}; for i, p in ipairs({ { 2, 2 }, { 60, 10 }, { -30, 90 } }) do local g = Spawn("gravestone"); g.Transform:SetPosition(ox + p[1], 0, oz + p[2]); g.components.wr_passage:SetOwner("TEST"); gs[i] = g end
    local before = count("attune_ghost_in_fx")
    for _, g in ipairs(gs) do G.BufferedAction(w, g, G.ACTIONS.WR_WAKE_GRAVE, Spawn("ghostflower")):Do() end
    check("wake effect", count("attune_ghost_in_fx") > before, count("attune_ghost_in_fx"))
    check("wisps scheduled", gs[1].components.wr_passage.wisptask ~= nil, "")
    w.components.inventory:GiveItem(Spawn("ghostflower"))
    local sent; local _send = G.SendModRPCToClient; G.SendModRPCToClient = function(_, _, s) sent = s end
    G.BufferedAction(w, gs[1], G.ACTIONS.WR_TRAVEL):Do(); G.SendModRPCToClient = _send
    local data = G.json.decode(sent); check("positions sent", #data.dests == 2 and math.abs(data.dests[1].x - (ox + 60)) <= 1 and math.abs(data.dests[1].z - (oz + 10)) <= 1, sent)
    -- the map
    w.HUD = { inst = G.CreateEntity(), HasInputFocus = function() return false end, controls = { GetTooltip = function() end, GetTooltipPos = function() end } }
    -- a stand-in minimap: the headless server draws none, and crashes if asked to
    local zoom, off, visible = 1, 0, false
    local real = G.TheWorld.minimap
    G.TheWorld.minimap = { MiniMap = {
        ResetOffset = function() off = 0 end, Offset = function(_, x) off = off + x / 1000 end, GetZoom = function() return zoom end,
        Zoom = function(_, d) zoom = zoom + d end, GetTextureHandle = function() return 0 end,
        IsVisible = function() return visible end, ToggleVisibility = function() visible = not visible end,
        WorldPosToMapPos = function(_, x, z) return (x - ox) / (50 * zoom) + off, (z - oz) / (50 * zoom), 0 end,
        MapPosToWorldPos = function(_, x, z) return (x - off) * 50 * zoom + ox, z * 50 * zoom + oz, 0 end } }
    G.TheInput.GetLocalizedControl = function() return "M" end
    G.require("widgets/mapwidget").UpdateTexture = function() end
    local M = G.require("screens/wr_passagemapscreen"); local went, slept, listed, popped
    local ok, s = G.pcall(M, w, data, function(id) went = id end, function() slept = true end, function() listed = true end)
    check("map builds", ok, s)
    if ok then
        s.Close = function() popped = true end
        local cur = { 5, 5 }; s.GetCursorPosition = function() return cur[1], cur[2] end
        print("WRTEST INFO screen " .. G.tostring(G.TheSim:GetScreenSize())); s:FitMarkers(); check("zooms out to fit", math.abs(zoom - 3) < .01, zoom)
        local function upd() local sim = G.TheSim; G.TheSim = { GetScreenSize = function() return 1280, 720 end }; local o, e = G.pcall(s.UpdateMarkers, s); G.TheSim = sim; if not o then check("update", false, e) end end
        upd(); check("nothing aimed", s.aimed == nil and s.subtitle:GetString() == G.STRINGS.WR_PASSAGE.CHOOSE, s.subtitle:GetString())
        local A = G.CONTROL_ACCEPT
        s:OnControl(A, true); s:OnControl(A, false); check("click on empty map does nothing", not went, "")
        cur = { 60 / 150 + .01, 10 / 150 }; upd(); check("grave name and cost shown", s.subtitle:GetString():find("sanity: 4)", 1, true) ~= nil, s.subtitle:GetString()); check("aims at the near grave", s.aimed == s.markers[1], s.subtitle:GetString())
        s:OnControl(A, true); s:OnMinimapMoved(); s:OnControl(A, false); check("dragging doesn't travel", not went and not popped, "")
        s:OnControl(A, true); check("not on press", not went, ""); s:OnControl(A, false); check("click travels", went == data.dests[1].id and popped, went)
        went = nil; s.markers[1].enabled = false; s:OnControl(A, true); s:OnControl(A, false); check("unavailable grave: no travel", went == nil, "")
        s.sleepbutton.onclick(); s.listbutton.onclick(); check("buttons", slept and listed, "")
        cur = { 5, 5 }; upd(); check("aim released", s.aimed == nil, "")
        local a1, a2 = s:UpdateMapActions(0, 0, 0); check("no other map actions", a1 == nil and a2 == nil, "")
        local o, e = G.pcall(function() local d2 = G.json.decode(sent); d2.reason, d2.cooldown = "COOLDOWN", nil; local s2 = M(w, d2, function() end, function() end, function() end); G.assert(not s2.markers[1].enabled and s2.subtitle:GetString() == G.STRINGS.WR_PASSAGE.REASONS.COOLDOWN); s2:Kill() end); check("blocked: shows why", o, e)
        -- the rest between trips, counting down on the map and on the list
        w.components.wr_traveler:StartCooldown(2.5); local d3; G.SendModRPCToClient = function(_, _, s) d3 = G.json.decode(s) end; G.BufferedAction(w, gs[1], G.ACTIONS.WR_TRAVEL):Do(); G.SendModRPCToClient = _send
        check("menu carries the rest", d3.reason == "COOLDOWN" and math.abs(d3.cooldown - 2.5) < .1, d3.cooldown)
        local L = G.require("screens/wr_passagescreen"); local d4 = G.json.decode(G.json.encode(d3))
        local o3, m2 = G.pcall(M, w, d3, function() end, function() end, function() end); local o4, l2 = G.pcall(L, d4, function() end, function() end)
        check("both build while resting", o3 and o4, G.tostring(m2) .. G.tostring(l2))
        if o3 and o4 then
            local function tick() local r = G.pcall(function() if m2.reason ~= G.require("wr_passagereason")(m2.data) then m2:RefreshReason() end; l2:OnUpdate(0) end); return r end
            check("shows 3 s", m2.subtitle:GetString():find("3 s", 1, true) and l2.subtitle:GetString():find("3 s", 1, true) and not m2.markers[1].enabled and not l2.buttons[1]:IsEnabled(), m2.subtitle:GetString())
            Sleep(1); tick(); check("then 2 s", m2.subtitle:GetString():find("2 s", 1, true) and l2.subtitle:GetString():find("2 s", 1, true), l2.subtitle:GetString())
            Sleep(1.7); tick(); check("then opens by itself", m2.markers[1].enabled == (m2.reason == nil) and m2.reason == l2.reason and not m2.subtitle:GetString():find(" s.", 1, true) and l2.buttons[1]:IsEnabled() == (l2.reason == nil), m2.subtitle:GetString())
            check("nothing else in the way", m2.reason == nil, m2.reason)
            d3.reason, d3.nextreason, d3.cooldown, d3.opened = "COOLDOWN", "NOFLOWER", 0, nil; m2:RefreshReason(); check("then the next reason", m2.reason == G.STRINGS.WR_PASSAGE.REASONS.NOFLOWER and not m2.markers[1].enabled, m2.reason)
            m2:Kill(); l2:Kill()
        end
        w.components.wr_traveler.readytime = nil
        local o2, e2 = G.pcall(function() s:OnBecomeActive(); s:OnUpdate(.03); s:OnBecomeInactive(); s:OnDestroy() end); check("open, update, close", o2, e2); check("zoom restored", math.abs(zoom - 1) < .01 and not visible, zoom)
    end
    w.HUD = nil; G.TheWorld.minimap = real
    -- effects
    local b = w.components.wr_bond; local R = G.GetModRPCHandler("wendy_reformulada", "strike")
    local sp = Spawn("spider"); sp:SetBrain(nil); sp.entity:SetCanSleep(false); sp.components.health:SetMaxHealth(9999); sp.Transform:SetPosition(ox + 3, 0, oz)
    local n = count("abigail_rising_twinkles_fx"); b:Set(100); R(w, "twin", sp); check("twin glow", count("abigail_rising_twinkles_fx") > n, ""); n = count("abigail_gestalt_hit_fx"); sp.components.combat:GetAttacked(w, 5); check("doubled hit effect", count("abigail_gestalt_hit_fx") == n + 1, ""); sp.components.combat:GetAttacked(w, 5); check("only once", count("abigail_gestalt_hit_fx") == n + 1, "")
    Sleep(2); a.components.aura:Enable(false); a.sg:GoToState("idle"); n = count("attune_out_fx"); b:Set(100); R(w, "swap"); check("swap effect", count("attune_out_fx") > n, ""); Sleep(.6)
    n = count("ghostlyelixir_player_retaliation_dripfx"); b:Set(100); R(w, "mourning"); Sleep(1); check("mourning effects", w.wr_mourning_fx ~= nil and count("ghostlyelixir_player_retaliation_dripfx") > n, ""); b:Break(); check("effects end with it", w.wr_mourning_fx == nil, "")
    sp:Remove(); w.components.wr_traveler.lasthurt = nil; w.Physics:Teleport(ox + 3, 0, oz + 2); Sleep(.3)
    G.GetModRPCHandler("wendy_reformulada", "choose")(w, data.id, data.dests[1].id); Sleep(.3); check("praying with the flower, camera close", w.AnimState:IsCurrentAnimation("wendy_channel") and w.player_classified.cameradistance:value() == 16, w.player_classified.cameradistance:value())
    local g; for _, v in pairs(G.Ents) do if (v.prefab == "wr_passage_abigail" or v.prefab == "abigail") and v.AnimState:IsCurrentAnimation("wendy_resurrect") then g = v end end; check("abigail grieves on the grave", g ~= nil and g.entity:IsVisible(), g)
    while w.sg.currentstate.name == "wr_passage_enter" do Sleep(0) end; check("rises from the earth", w.AnimState:IsCurrentAnimation("wendy_resurrect") and w:IsNear(gs[2], 6), w.sg.currentstate.name)
    Sleep(3.2); check("ends clean", w.sg.currentstate.name == "idle" and w.player_classified.cameradistance:value() == 0 and not w.components.health:IsInvincible(), w.sg.currentstate.name)
    G.GetModRPCHandler("wendy_reformulada", "sleep")(w, data.dests[1].id); check("sleeping stops wisps", gs[2].components.wr_passage.wisptask == nil, "")
    Sleep(6); print("WRTEST DONE")
end
AddSimPostInit(function() G.TheWorld:DoTaskInTime(2, function() G.StartThread(run) end) end)
