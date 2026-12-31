-- Abigail against the creatures of the shadows (main/shadows.lua).
local G = GLOBAL
local Sleep, Spawn = G.Sleep, G.SpawnPrefab
local function check(name, ok, info) print(string.format("WRTEST %s %s | %s", ok and "PASS" or "FAIL", name, tostring(info))) end

local function run()
    local w = Spawn("wendy"); w.entity:SetCanSleep(false)
    for _, v in pairs(G.Ents) do if v.prefab == "multiplayer_portal" then local x, _, z = v.Transform:GetWorldPosition(); w.Transform:SetPosition(x + 6, 0, z) end end
    w.components.health:SetInvincible(true)
    Sleep(1)
    local flower = Spawn("abigail_flower"); w.components.inventory:GiveItem(flower)
    local gb = w.components.ghostlybond
    gb:SetBondLevel(3); gb:Summon(flower)
    local a = gb.ghost; a.entity:SetCanSleep(false); Sleep(4); a.sg:GoToState("idle") -- it may have slept through its own appearance, and can't be hurt until then
    local c, h, aura = a.components.combat, a.components.health, a.components.aura
    local tick = aura.OnTick
    local x, _, z = w.Transform:GetWorldPosition()
    local function sanity(p) w.components.sanity:SetPercent(p); Sleep(0.2) end
    local function still(prefab) -- stands there and waits
        local s = Spawn(prefab); s.entity:SetCanSleep(false); s:SetBrain(nil)
        s.components.combat:SetRetargetFunction(nil); s.components.combat:SetKeepTargetFunction(function() return true end)
        s.ShouldKeepTarget = nil; s.Transform:SetPosition(x + 1.5, 0, z); a.Transform:SetPosition(x, 0, z)
        return s
    end
    a:SetBrain(nil); aura:Enable(false); c:SetRetargetFunction(nil); h:SetPercent(1)
    local function hurt(s) -- by one beat of her aura
        s.Transform:SetPosition(x + 1.5, 0, z); a.Transform:SetPosition(x, 0, z)
        local before = s.components.health.currenthealth
        tick(aura); return before - s.components.health.currenthealth
    end

    sanity(0.05)
    for _, prefab in ipairs({ "crawlinghorror", "terrorbeak", "crawlingnightmare", "nightmarebeak", "ruinsnightmare", "fused_shadeling" }) do
        local s = still(prefab); Sleep(0.1); s.components.combat:SetTarget(nil); c:SetTarget(nil); w.components.combat:SetTarget(nil)
        check(prefab .. " minding its business is left alone", hurt(s) == 0 and not c:CanTarget(s), "")
        s.components.combat:SetTarget(w)
        check(prefab .. " after Wendy is hit", s.components.combat.target == w and hurt(s) > 0, s.components.combat.target)
        check(prefab .. " turns on Abigail", s.components.combat.target == a, s.components.combat.target)
        -- its blow
        h:SetPercent(1); a:RemoveDebuff("forcefield"); a.wr_shield_ready = G.GetTime() + 99; h:SetInvincible(false)
        local h0 = h.currenthealth
        s.components.combat:DoAttack(a, nil, nil, nil, nil, 99)
        check(prefab .. " hurts Abigail", h.currenthealth < h0, h0 - h.currenthealth)
        s:Remove(); a:RemoveDebuff("forcefield")
    end
    Sleep(0.5)

    -- what Wendy attacks, and what she orders
    local s = still("terrorbeak"); s.components.combat:SetTarget(nil); c:SetTarget(nil)
    w.components.combat:SetTarget(s); check("Wendy's target is hit", hurt(s) > 0, ""); s:Remove()
    w.components.combat:SetTarget(nil); a.components.timer:StopTimer("block_retargets")
    s = still("terrorbeak"); s.components.combat:SetTarget(nil); c:SetTarget(nil); s.Transform:SetPosition(x + 4, 0, z); Sleep(0.1)
    a:PushEvent("do_ghost_attackat", s:GetPosition()); check("ordered: it is her target", c.target == s, c.target)
    check("the order ends", a.wr_ordered == nil, a.wr_ordered); s:Remove(); c:SetTarget(nil); a.sg:GoToState("idle"); aura:Enable(false)
    sanity(1); s = still("terrorbeak"); s.components.combat:SetTarget(nil); Sleep(0.1)
    a:PushEvent("do_ghost_attackat", s:GetPosition()); check("a sane Wendy can't order it", c.target ~= s, c.target)
    s:Remove(); c:SetTarget(nil); a.sg:GoToState("idle"); aura:Enable(false); sanity(0.05)

    -- the bone helm, someone else's shadow, and what must not change
    s = still("terrorbeak"); s.components.combat:SetTarget(w); c:SetTarget(nil); w:AddTag("shadowdominance"); check("under the bone helm it is left alone", hurt(s) == 0, ""); w:RemoveTag("shadowdominance")
    local bernie = Spawn("wilson"); bernie.Transform:SetPosition(x + 6, 0, z); s.components.combat:SetTarget(bernie); check("another player's is left alone", hurt(s) == 0, s.components.combat.target); s:Remove(); bernie:Remove()
    local wall, ghost = Spawn("wall_stone"), Spawn("ghost"); ghost:SetBrain(nil); ghost.components.aura:Enable(false)
    wall.Transform:SetPosition(x + 1.5, 0, z); local wh = wall.components.health.currenthealth
    ghost.components.combat:SetTarget(w); check("ghosts still not", hurt(ghost) == 0, ""); check("walls still not", wall.components.health.currenthealth == wh, ""); wall:Remove(); ghost:Remove()

    -- real fights: brains, states and aura running by themselves
    a:SetBrain(G.require("brains/abigailbrain")); a.sg:GoToState("idle")
    for _, prefab in ipairs({ "crawlinghorror", "terrorbeak", "crawlingnightmare" }) do
        h:SetPercent(1); a:RemoveDebuff("forcefield"); a.wr_shield_ready = nil; a.Transform:SetPosition(x, 0, z); aura:Enable(true)
        s = Spawn(prefab); s.entity:SetCanSleep(false); s.Transform:SetPosition(x + 6, 0, z)
        s.components.combat:SetRetargetFunction(nil); s.components.combat:SetTarget(w)
        local lost, hits, blocked, died, t0 = 0, 0, 0, false, G.GetTime()
        a.wr_t1 = function(_, d) if d.newpercent < d.oldpercent then hits = hits + 1; lost = lost + (d.oldpercent - d.newpercent) * h.maxhealth end end
        a:ListenForEvent("healthdelta", a.wr_t1)
        local onatk = function() blocked = blocked + 1 end
        a:ListenForEvent("attacked", onatk); a:ListenForEvent("blocked", onatk)
        s:ListenForEvent("death", function() died = true end)
        local shield, since
        while G.GetTime() - t0 < 40 and not died and not h:IsDead() do
            Sleep(0.2)
            -- asleep, as nobody sees it, the shield never ends by itself
            local fx = a:GetDebuff("forcefield")
            if fx ~= shield then shield, since = fx, G.GetTime() elseif fx and G.GetTime() - since >= fx.AnimState:GetCurrentAnimationLength() then fx:PushEvent("animover") end
        end
        local info = string.format("%.0f s, shadow dead=%s, blows on her=%d, health lost=%.0f, shadow target=%s state=%s", G.GetTime() - t0, tostring(died), blocked, lost, tostring(s:IsValid() and s.components.combat.target), s:IsValid() and s.sg.currentstate.name or "-")
        check("fight " .. prefab .. ": it is beaten or hurt", died or s.components.health:GetPercent() < 1, info)
        check("fight " .. prefab .. ": Abigail is struck too", blocked > 0, info)
        check("fight " .. prefab .. ": and loses health", lost > 0, info)
        a:RemoveEventCallback("healthdelta", a.wr_t1); a:RemoveEventCallback("attacked", onatk); a:RemoveEventCallback("blocked", onatk)
        if s:IsValid() then s:Remove() end
        if h:IsDead() then break end
    end
    print("WRTEST DONE")
end

AddSimPostInit(function() G.TheWorld:DoTaskInTime(2, function() G.StartThread(run) end) end)
