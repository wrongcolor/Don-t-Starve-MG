-- The drawing code of the elixirs. A headless server skips it, so this one
-- pretends to have a screen while those prefabs are created.
local G = GLOBAL
local Sleep, Spawn = G.Sleep, G.SpawnPrefab
local function check(name, ok, info) print(string.format("WRTEST %s %s | %s", ok and "PASS" or "FAIL", name, tostring(info))) end
local function run()
    local portal; for _, v in pairs(G.Ents) do if v.prefab == "multiplayer_portal" then portal = v end end
    local x, _, z = portal.Transform:GetWorldPosition(); x = x + 8
    local net = G.TheNet
    local screen = G.setmetatable({ IsDedicated = function() return false end },
        { __index = function(_, key) return function(_, ...) return net[key](net, ...) end end })
    local function draw(name)
        G.TheNet = screen
        local ok, inst = G.pcall(Spawn, name)
        G.TheNet = net
        check(name .. " is created", ok and inst ~= nil, inst); if ok then inst.entity:SetCanSleep(false) end
        return inst
    end
    local function dist(a, b) return math.sqrt(a:GetDistanceSqToInst(b)) end
    local owner = Spawn("spider"); owner:SetBrain(nil); owner.entity:SetCanSleep(false); owner.Physics:SetActive(false); owner.Transform:SetPosition(x, 0, z)

    local s = draw("wr_spirits"); s.entity:SetParent(owner.entity); s.count:set(2); Sleep(.2)
    check("two of three spirits shown, around her", s.spirits[1].entity:IsVisible() and s.spirits[2].entity:IsVisible() and not s.spirits[3].entity:IsVisible() and math.abs(dist(s.spirits[1], owner) - 1.5) < .2, dist(s.spirits[1], owner))
    local px, _, pz = s.spirits[1].Transform:GetWorldPosition(); Sleep(.4); local qx, _, qz = s.spirits[1].Transform:GetWorldPosition(); check("they move", G.distsq(px, pz, qx, qz) > .1, G.distsq(px, pz, qx, qz))
    owner:Hide(); Sleep(.1); check("hidden with her", not s.spirits[1].entity:IsVisible(), ""); owner:Show()
    local all = s.spirits; s:Remove(); check("and removed with her", not all[1]:IsValid() and not all[3]:IsValid(), "")

    local m = draw("wr_moon"); m.entity:SetParent(owner.entity)
    for phase = 0, 4 do m:SetPhase(phase); Sleep(.07) end
    local _, my = m.moon.Transform:GetWorldPosition(); check("moon over her head", my > 3 and my < 4.2 and m.moon.entity:IsVisible(), my)
    local moon = m.moon; m:Remove(); check("moon removed", not moon:IsValid(), "")

    local f = draw("wr_moonfall"); f.Transform:SetPosition(x, 0, z); local landed; f:Fall(4, function() landed = f:GetTimeAlive() end); Sleep(.15)
    local _, h1 = f.moon.Transform:GetWorldPosition(); Sleep(.1); local _, h2 = f.moon.Transform:GetWorldPosition(); check("it falls", h1 > h2 and h2 > 0, h1 .. " " .. h2)
    Sleep(.6); check("lands, lights up", landed ~= nil and not f.moon:IsValid() and f.strength > .9, tostring(landed) .. " " .. f.strength)
    f:Finish(); Sleep(.4); check("fades", f.strength < .3, f.strength); local ring, beam = f.ring, f.beam; Sleep(.5); check("circle removed", not f:IsValid() and not ring:IsValid() and not beam:IsValid(), "")

    local b = draw("wr_burst"); b.Transform:SetPosition(x, 0, z); b.radius:set(4); Sleep(.2); ring = b.ring; Sleep(1.1); check("burst removed", not b:IsValid() and not ring:IsValid(), "")
    s = draw("wr_flowers"); s.entity:SetParent(owner.entity); s.count:set(1); Sleep(.2); check("one flower shown, around her", s.flowers[1].entity:IsVisible() and not s.flowers[2].entity:IsVisible(), ""); all = s.flowers; s:Remove(); check("flowers removed with her", not all[1]:IsValid(), "")
    draw("wr_spirit"):Remove()
    local t = draw("wr_twin"); t:Vanish(); Sleep(1); check("twin fades away", not t:IsValid(), "")
    print("WRTEST DONE")
end
AddSimPostInit(function() G.TheWorld:DoTaskInTime(2, function() G.StartThread(run) end) end)
