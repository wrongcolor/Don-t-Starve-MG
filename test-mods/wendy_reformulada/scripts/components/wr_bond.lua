-- On Wendy (server only): the 0-100 bond with Abigail. It grows when Abigail
-- hits something Wendy hit moments ago, fades out of combat, and is mirrored
-- to the clients through inst._wr_bond.
-- self.tuning is set by main/bond.lua (components can't see the mod's WR).
local TICK = 0.25

local Bond = Class(function(self, inst)
    self.inst = inst
    self.tuning = nil
    self.value = 0
    self.marks = setmetatable({}, { __mode = "k" }) -- target -> last hit by Wendy
    self.lastmark = nil         -- the target she hit last
    self.lastgain = nil
    self.lastcombat = nil
    self.mourning = nil         -- time Shared Mourning ends
    self.window_mult = nil      -- set while she is under the Nostrum
    self.onmourningfn = nil     -- fn(inst, active)

    inst:DoPeriodicTask(TICK, function() self:Tick(TICK) end)
end)

function Bond:Set(value)
    self.value = math.clamp(value, 0, self.tuning.BOND_MAX)
    self.inst._wr_bond:set(math.floor(self.value))
end

function Bond:Get()
    return self.value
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
    if self.mourning ~= nil
        or mark == nil or now - mark > self.tuning.BOND_WINDOW * (self.window_mult or 1)
        or (self.lastgain ~= nil and now - self.lastgain < self.tuning.BOND_MIN_INTERVAL) then
        return
    end
    self.lastgain = now
    self:Set(self.value + self.tuning.BOND_GAIN * mult)
end

function Bond:IsMourning()
    return self.mourning ~= nil
end

function Bond:StartMourning(duration)
    self.mourning = GetTime() + duration
    self.onmourningfn(self.inst, true)
end

function Bond:StopMourning()
    if self.mourning ~= nil then
        self.mourning = nil
        self.onmourningfn(self.inst, false)
    end
end

-- Either sister died.
function Bond:Break()
    self:Set(0)
    self:StopMourning()
end

function Bond:Tick(dt)
    local now = GetTime()
    if self.mourning ~= nil and now >= self.mourning then
        self:StopMourning()
    end
    if self.value > 0 and (self.lastcombat == nil or now - self.lastcombat > self.tuning.BOND_IDLE_TIME) then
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
