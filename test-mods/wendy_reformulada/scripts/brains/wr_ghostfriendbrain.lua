require("behaviours/follow")
require("behaviours/wander")

local LEASH = 14        -- farther than this, Wendy comes before any fight
local SEE_FOE = 12      -- around Wendy

local FOE_TAGS = { "_combat", "_health" }
local NOT_FOE_TAGS = { "INLIMBO", "noauradamage", "wall", "companion", "notarget", "noattack", "playerghost" }

local GhostFriendBrain = Class(Brain, function(self, inst)
    Brain._ctor(self, inst)
end)

local function GetWendy(inst)
    return inst.components.follower:GetLeader()
end

local function IsAlive(target)
    return target:IsValid() and target.entity:IsVisible() and not target:IsInLimbo()
        and target.components.health ~= nil and not target.components.health:IsDead()
end

local function GetFoe(inst)
    local wendy = GetWendy(inst)
    if wendy == nil or not inst:IsNear(wendy, LEASH) then
        return nil
    end
    local best, bestdist
    local x, y, z = wendy.Transform:GetWorldPosition()
    for _, v in ipairs(TheSim:FindEntities(x, y, z, SEE_FOE, FOE_TAGS, NOT_FOE_TAGS)) do
        local dist = inst:GetDistanceSqToInst(v)
        if (best == nil or dist < bestdist) and IsAlive(v) and inst:IsFoe(v) then
            best, bestdist = v, dist
        end
    end
    return best
end

function GhostFriendBrain:OnStart()
    local root = PriorityNode(
    {
        WhileNode(function()
                self.foe = GetFoe(self.inst)
                return self.foe ~= nil
            end, "Fight",
            Follow(self.inst, function() return self.foe end, 0, 1.5, 3, true)),
        Follow(self.inst, GetWendy, 0, 3, 5, true),
        Wander(self.inst, function()
            local wendy = GetWendy(self.inst)
            return wendy ~= nil and wendy:GetPosition() or nil
        end, 4),
    }, .5)

    self.bt = BT(self.inst, root)
end

return GhostFriendBrain
