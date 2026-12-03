-- Temporarily suppress the tracker and detached arrow on the world map.
-- Do not call their public Hide methods: those change user preferences.
local _,ns=...
local Map={}
ns:RegisterModule("MapVisibility",Map)
local function shown(frame)
    if not frame then return false end
    local method=frame.IsShown or frame.IsVisible
    if type(method)~="function" then return false end
    local ok,value=pcall(method,frame)
    return ok and value==true
end
function Map:IsOpen()
    return shown(WorldMapFrame)
end
function Map:RequestTracker()
    self.restoreTracker=true
    self.restoreArrow=true
    self:Tick()
end
function Map:RequestArrow()
    self.restoreArrow=true
    self:Tick()
end
function Map:CancelTracker()
    self.restoreTracker=false
    self.restoreArrow=false
end
function Map:CancelArrow()
    self.restoreArrow=false
end
function Map:Tick()
    local world=WorldMapFrame
    if world and world~=self.hooked and type(world.HookScript)=="function" then
        self.hooked=world
        pcall(world.HookScript,world,"OnShow",function() self:Tick() end)
        pcall(world.HookScript,world,"OnHide",function() self:Tick() end)
    end
    local tracker,nav=ns.Modules.Tracker,ns.Modules.Navigator
    if self:IsOpen() then
        self.suppressed=true
        if tracker and shown(tracker.frame) then
            self.restoreTracker=true
            tracker.frame:Hide()
            ns:Call("QuestItemButton","Refresh",tracker)
        end
        if nav and shown(nav.frame) then
            self.restoreArrow=true
            nav.frame:Hide()
        end
        return
    end
    if not self.suppressed then return end
    self.suppressed=false
    local restoreTracker=self.restoreTracker and ns.char and ns.char.trackerVisible==true
    local restoreArrow=self.restoreArrow
    self.restoreTracker,self.restoreArrow=nil,nil
    if restoreTracker then ns:Call("Tracker","Show")
    elseif restoreArrow and ns.char and ns.char.trackerVisible==true then ns:Call("Navigator","Show") end
end
