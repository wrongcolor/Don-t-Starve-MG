-- On Wendy (server only): travel cooldown, saved with the player, and when
-- she last took damage.
local Traveler = Class(function(self, inst)
    self.inst = inst
    self.readytime = nil
    self.lasthurt = nil

    inst:ListenForEvent("healthdelta", function(_, data)
        if data ~= nil and not data.overtime and (data.amount or 0) < 0 then
            self.lasthurt = GetTime()
        end
    end)
end)

function Traveler:StartCooldown(time)
    self.readytime = GetTime() + time
end

function Traveler:GetCooldown()
    return self.readytime ~= nil and math.max(0, self.readytime - GetTime()) or 0
end

function Traveler:WasHurtWithin(time)
    return self.lasthurt ~= nil and GetTime() - self.lasthurt < time
end

function Traveler:OnSave()
    local cooldown = self:GetCooldown()
    return cooldown > 0 and { cooldown = cooldown } or nil
end

function Traveler:OnLoad(data)
    if data.cooldown ~= nil then
        self:StartCooldown(data.cooldown)
    end
end

return Traveler
