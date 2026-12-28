-- On every gravestone (server only). Remembers which Wendy built it and
-- whether it is awake. The grave urn stores a full save record of the
-- gravestone it moves, so ownership survives being replanted.
local Passage = Class(function(self, inst)
    self.inst = inst
    self.owner = nil
    self.awake = false
    self.id = nil -- only meaningful while awake, not saved
end)

local function Registry()
    if TheWorld.wr_passages == nil then
        TheWorld.wr_passages = { nextid = 1, graves = {} }
    end
    return TheWorld.wr_passages
end

-- A wisp rises from awake gravestones now and then.
local function Wisp(inst)
    if not inst:IsAsleep() then
        SpawnPrefab("ghostflower_spirit"..math.random(2).."_fx").Transform:SetPosition(inst.Transform:GetWorldPosition())
    end
    inst.components.wr_passage.wisptask = inst:DoTaskInTime(4 + math.random() * 5, Wisp)
end

function Passage:SetOwner(userid)
    self.owner = userid
    self.inst._wr_owner:set(userid or "")
end

function Passage:SetAwake(awake)
    awake = awake and self.owner ~= nil
    if awake == self.awake then
        return
    end
    self.awake = awake
    self.inst._wr_awake:set(awake)

    local registry = Registry()
    if awake then
        self.id = registry.nextid
        registry.nextid = registry.nextid + 1
        registry.graves[self.id] = self.inst
        self.glow = self.inst:SpawnChild("wr_passage_glow")
        self.wisptask = self.inst:DoTaskInTime(2 + math.random() * 4, Wisp)
        self.inst.MiniMapEntity:SetIcon("abigail_flower.png")
    else
        registry.graves[self.id] = nil
        self.id = nil
        if self.glow ~= nil and self.glow:IsValid() then
            self.glow:Remove()
        end
        self.glow = nil
        if self.wisptask ~= nil then
            self.wisptask:Cancel()
            self.wisptask = nil
        end
        self.inst.MiniMapEntity:SetIcon("gravestones.png")
    end
end

function Passage:GetName()
    local name = self.inst.setepitaph or STRINGS.EPITAPHS[self.inst._epitaph_index] or ""
    return (name:gsub("%s+", " "))
end

function Passage:OnRemoveEntity()
    if self.awake then
        Registry().graves[self.id] = nil
        self.awake = false
    end
end

function Passage:OnSave()
    return self.owner ~= nil and { owner = self.owner, awake = self.awake or nil } or nil
end

function Passage:OnLoad(data)
    if data.owner ~= nil then
        self:SetOwner(data.owner)
        self:SetAwake(data.awake == true)
    end
end

return Passage
