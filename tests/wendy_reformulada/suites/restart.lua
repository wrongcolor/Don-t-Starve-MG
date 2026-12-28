local G = GLOBAL
local function check(name, ok, info) print(string.format("WRTEST %s %s | %s", ok and "PASS" or "FAIL", name, tostring(info))) end
AddSimPostInit(function() G.TheWorld:DoTaskInTime(2, function() G.StartThread(function()
    local mine, portal = {}
    for _, v in pairs(G.Ents) do
        if v.prefab == "multiplayer_portal" then portal = v end
        if v.components.wr_passage and v.components.wr_passage.owner == "TEST" then table.insert(mine, v) end
    end
    if #mine == 0 then
        local x, _, z = portal.Transform:GetWorldPosition()
        for i = 1, 3 do local g = G.SpawnPrefab("gravestone"); g.Transform:SetPosition(x + 5, 0, z + 4 * i); g.components.wr_passage:SetOwner("TEST")
            if i < 3 then g.components.wr_passage:SetAwake(true) end end
        G.TheWorld:PushEvent("ms_save"); G.Sleep(8); check("phase 1: created and saved", true, "")
    else
        local awake, glow, ids = 0, 0, {}
        for _, v in ipairs(mine) do local p = v.components.wr_passage
            if p.awake then awake = awake + 1; ids[p.id] = true; if p.glow and v._wr_awake:value() then glow = glow + 1 end end end
        local n = 0; for _ in pairs(ids) do n = n + 1 end
        check("phase 2: network survived restart", #mine == 2 and awake == 2 and glow == 2 and n == 2, #mine .. " " .. awake .. " " .. glow .. " " .. n)
    end
    print("WRTEST DONE")
end) end) end)
