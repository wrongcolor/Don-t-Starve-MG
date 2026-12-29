-- On Wendy (server only): the 0-100 bond with Abigail. It grows when Abigail
-- hits something Wendy hit moments ago, fades out of combat unless it is full,
-- and is mirrored to the clients through inst._wr_bond.
-- While the sisters are fused the bar is the clock: it drains until they part.
-- self.tuning and the two functions are set by main/bond.lua (components can't
-- see the mod's WR).
local TICK = 0.25

local Bond = Class(function(self, inst)
    self.inst = inst
    self.tuning = nil
    self.value = 0
    self.marks = setmetatable({}, { __mode = "k" }) -- target -> last hit by Wendy
    self.lastmark = nil         -- the target she hit last
    self.lastgain = nil
    self.lastcombat = nil
    self.fused = nil            -- Abigail, while she is inside Wendy
    self.window_mult = nil      -- set while Wendy is under the Nostrum
    self.onfusedfn = nil        -- fn(inst, abigail)
    self.onpartedfn = nil       -- fn(inst, abigail, burst)
    self.canpartfn = nil        -- fn(inst): false makes a drained bar wait

    inst:DoPeriodicTask(TICK, function() self:Tick(TICK) end)
end)

function Bond:Set(value)
    self.value = math.clamp(value, 0, self.tuning.BOND_MAX)
    self.inst._wr_bond:set(math.floor(self.value))
end

function Bond:Get()
    return self.value
end

function Bond:IsFull()
    return self.value >= self.tuning.BOND_MAX
end

function Bond:TouchCombat()
    self.lastcombat = GetTime()
end

function Bond:OnWendyHit(target)
    self:TouchCombat()
    self.marks[target] = GetTime()
    self.lastmark = target
end

-- Once per swing, however many enemies it hits.
function Bond:OnAbigailHit(target, mult)
    self:TouchCombat()
    local now = GetTime()
    local mark = self.marks[target]
    if self.fused ~= nil
        or mark == nil or now - mark > self.tuning.BOND_WINDOW * (self.window_mult or 1)
        or (self.lastgain ~= nil and now - self.lastgain < self.tuning.BOND_MIN_INTERVAL) then
        return
    end
    self.lastgain = now
    self:Set(self.value + self.tuning.BOND_GAIN * mult)
end

function Bond:IsFused()
    return self.fused ~= nil
end

function Bond:Fuse(abigail)
    self.fused = abigail
    self.lastdrain = GetTime()
    self:TouchCombat()
    self.onfusedfn(self.inst, abigail)
end

-- burst: she leaves hurting whoever is around, instead of just leaving.
function Bond:Part(burst)
    local abigail = self.fused
    if abigail ~= nil then
        self.fused = nil
        self:Set(0)
        self:TouchCombat()
        self.onpartedfn(self.inst, abigail, burst)
    end
end

-- Either sister died.
function Bond:Break()
    self:Part(false)
    self:Set(0)
end

function Bond:Tick(dt)
    if self.fused ~= nil then
        -- By the clock: the ticks run a little late.
        local now = GetTime()
        self:Set(self.value - self.tuning.BOND_MAX / self.tuning.FUSION_TIME * (now - self.lastdrain))
        self.lastdrain = now
        if self.value <= 0 and self.canpartfn(self.inst) then
            self:Part(true)
        end
    elseif self.value > 0 and not self:IsFull()
        and (self.lastcombat == nil or GetTime() - self.lastcombat > self.tuning.BOND_IDLE_TIME) then
        self:Set(self.value - self.tuning.BOND_DECAY * dt)
    end
end

function Bond:OnSave()
    return self.value > 0 and { value = self.value } or nil
end

function Bond:OnLoad(data)
    if data.value ~= nil then
        self:Set(data.value)
        self:TouchCombat() -- don't start fading before the player is in control
    end
end

return Bond
