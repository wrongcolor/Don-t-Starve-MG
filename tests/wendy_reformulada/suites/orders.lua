-- "Attack at": whatever is at the point, Abigail must come back to Wendy.
local G = GLOBAL
local Sleep, Spawn = G.Sleep, G.SpawnPrefab
local function check(name, ok, info) print(string.format("WRTEST %s %s | %s", ok and "PASS" or "FAIL", name, tostring(info))) end
local KINDS = { "nothing", "wendy", "abigail", "wall_stone", "pigman", "spider", "spiderden", "ghost", "butterfly", "terrorbeak", "friend", "twice", "dies", "asleep", "swarm", "again" }

local function land() -- a dry clearing, away from the others
    local list, map = {}, G.TheWorld.Map
    for x = -600, 600, 40 do for z = -600, 600, 40 do
        local ok = true
        for dx = -24, 24, 12 do for dz = -24, 24, 12 do ok = ok and map:IsVisualGroundAtPoint(x + dx, 0, z + dz) end end
        if ok then table.insert(list, G.Vector3(x, 0, z)) end
    end end
    return list
end

local left = 0
local function trial(center, gestalt, defensive, from)
    local w = Spawn("wendy"); w.entity:SetCanSleep(false); w.Transform:SetPosition(center:Get()); w.components.health:SetInvincible(true)
    for _, v in ipairs(G.TheSim:FindEntities(center.x, 0, center.z, 30, { "_combat" }, { "player" })) do v:Remove() end
    Sleep(1)
    local flower = Spawn("abigail_flower"); w.components.inventory:GiveItem(flower)
    local gb = w.components.ghostlybond; gb:SetBondLevel(3); gb:Summon(flower)
    local a = gb.ghost; a.entity:SetCanSleep(false); Sleep(4)
    if gestalt then a:SetToGestalt() end
    if not defensive then a:BecomeAggressive() end
    w.components.sanity:SetPercent(1)
    for i = from, #KINDS, 2 do
        local kind = KINDS[i]
        local name = string.format("%s, %s, %s", kind, gestalt and "lunar form" or "usual form", defensive and "calm" or "riled up")
        w.Transform:SetPosition(center:Get()); a.Transform:SetPosition(center.x + 2, 0, center.z); a.components.health:SetPercent(1); a.components.combat:SetTarget(nil); a.sg:GoToState("idle"); Sleep(.5)
        local at, it = center + G.Vector3(7, 0, 0), nil
        if kind == "wendy" then at = w:GetPosition() elseif kind == "abigail" then at = a:GetPosition()
        elseif kind == "friend" then it = Spawn("pigman"); w.components.leader:AddFollower(it)
        elseif kind == "dies" or kind == "twice" or kind == "asleep" then it = Spawn("spider")
        elseif kind ~= "nothing" and kind ~= "swarm" and kind ~= "again" then it = Spawn(kind) end
        if it then it.entity:SetCanSleep(false); it.Transform:SetPosition(at:Get()) end
        local swarm = {}
        if kind == "swarm" or kind == "again" then for i = 1, 6 do local v = Spawn("spider"); v.entity:SetCanSleep(false); v.components.health:SetInvincible(true); v.Transform:SetPosition(at.x + 1.5 * math.cos(i), 0, at.z + 1.5 * math.sin(i)); table.insert(swarm, v) end end
        Sleep(.2)
        a:PushEvent("do_ghost_attackat", at)
        if kind == "dies" then Sleep(.3); if it:IsValid() then it.components.health:Kill() end
        elseif kind == "twice" then Sleep(.6); a:PushEvent("do_ghost_attackat", center - G.Vector3(6, 0, 0))
        elseif kind == "asleep" then Sleep(.25); a.entity:SetCanSleep(true); Sleep(4); a.entity:SetCanSleep(false) end
        local worst, state, last, since = 0, "", a.sg.currentstate.name, G.GetTime()
        local function watch(t)
            local t0 = G.GetTime()
            while G.GetTime() - t0 < t do
                Sleep(.1)
                local now = a.sg.currentstate.name
                if now ~= last then last, since = now, G.GetTime() end
                if a.sg:HasStateTag("busy") and G.GetTime() - since > worst then worst, state = G.GetTime() - since, now end
            end
        end
        watch(3)
        local target = a.components.combat.target
        w.Transform:SetPosition(center.x - 14, 0, center.z); watch(9)
        local function away() return math.sqrt(a:GetDistanceSqToInst(w)) end
        if not defensive then for _, v in ipairs(swarm) do if v:IsValid() then v:Remove() end end end -- riled up, she would fight them forever
        for _ = 1, 8 do if away() >= 11 and a.components.combat.target == nil then watch(1) end end -- a fight may have only just ended
        local d = away()
        local info = string.format("ends %.1f away in %s, longest busy %.1f s in %s, leader %s, target then %s now %s, asleep %s", d, last, worst, state, tostring(a.components.follower:GetLeader()), tostring(target), tostring(a.components.combat.target), tostring(a:IsAsleep()))
        check(name, (d < 11 or a.components.combat.target ~= nil and d < 17) and worst < 3 and a.components.follower:GetLeader() == w and (d > 3 or not a.wr_coming_back), info)
        if it and it:IsValid() then it:Remove() end
        for _, v in ipairs(swarm) do if v:IsValid() then v:Remove() end end
    end
    left = left - 1
    if left == 0 then print("WRTEST DONE") end
end

AddSimPostInit(function() G.TheWorld:DoTaskInTime(2, function()
    local spots, n = land(), 0
    print("WRTEST spots", #spots)
    for _, gestalt in ipairs({ false, true }) do for _, defensive in ipairs({ true, false }) do for from = 1, 2 do
        n = n + 1; left = left + 1
        local spot = spots[math.floor((n - .5) * #spots / 8) + 1]
        G.StartThread(function() trial(spot, gestalt, defensive, from) end)
    end end end
end) end)
