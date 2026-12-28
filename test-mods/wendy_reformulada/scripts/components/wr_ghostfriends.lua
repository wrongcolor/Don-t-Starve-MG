-- The gravestone ghosts following this Wendy. They are saved with her and not
-- with the world, so they come along through caves, and leave when she does.
local GhostFriends = Class(function(self, inst)
    self.inst = inst
    self.friends = {}
    self.waiting = nil -- health of each one still to be spawned after loading

    inst:ListenForEvent("onremove", function()
        for friend in pairs(self.friends) do
            if friend:IsValid() then
                friend:Remove()
            end
        end
    end)
end)

function GhostFriends:Count()
    local count = self.waiting ~= nil and #self.waiting or 0
    for _ in pairs(self.friends) do
        count = count + 1
    end
    return count
end

function GhostFriends:Add(x, y, z, percent)
    local friend = SpawnPrefab("wr_ghostfriend")
    friend.Transform:SetPosition(x, y, z)
    self.friends[friend] = true
    self.inst:ListenForEvent("onremove", function() self.friends[friend] = nil end, friend)
    friend:FollowWendy(self.inst, percent)
    return friend
end

function GhostFriends:OnSave()
    local health = {}
    for _, percent in ipairs(self.waiting or {}) do
        table.insert(health, percent)
    end
    for friend in pairs(self.friends) do
        if not friend.components.health:IsDead() then
            table.insert(health, friend.components.health:GetPercent())
        end
    end
    return #health > 0 and { friends = health } or nil
end

function GhostFriends:OnLoad(data)
    if data == nil or data.friends == nil then
        return
    end
    self.waiting = data.friends
    -- Later, when she has been placed in the world and her bond is loaded.
    self.inst:DoTaskInTime(.5, function()
        local waiting = self.waiting
        self.waiting = nil
        local pos = self.inst:GetPosition()
        for i, percent in ipairs(waiting) do
            local angle = i / #waiting * TWOPI
            self:Add(pos.x + 2 * math.cos(angle), 0, pos.z - 2 * math.sin(angle), percent)
        end
    end)
end

return GhostFriends
