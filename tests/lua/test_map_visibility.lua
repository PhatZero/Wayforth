local ns={Modules={},char={trackerVisible=true}}
function ns:RegisterModule(name,m) self.Modules[name]=m end
function ns:Call(name,method,...)
    local m=self.Modules[name]
    if m and m[method] then return true,m[method](m,...) end
end
local function frame(visible)
    local f={visible=visible,hooks={}}
    function f:IsShown() return self.visible end
    function f:Show() self.visible=true;if self.hooks.OnShow then self.hooks.OnShow() end end
    function f:Hide() self.visible=false;if self.hooks.OnHide then self.hooks.OnHide() end end
    function f:HookScript(k,v) self.hooks[k]=v end
    return f
end
local tracker,nav={frame=frame(true)},{frame=frame(true)}
function tracker:Show() self.frame:Show();nav.frame:Show() end
function nav:Show() self.frame:Show() end
ns.Modules.Tracker,ns.Modules.Navigator=tracker,nav
assert(loadfile("shared/core/MapVisibility.lua"))("WayForth",ns)
local map=ns.Modules.MapVisibility
map:Tick()
WorldMapFrame=frame(false)
map:Tick()
WorldMapFrame:Show()
assert(not tracker.frame:IsShown() and not nav.frame:IsShown())
assert(ns.char.trackerVisible==true)
WorldMapFrame:Hide()
assert(tracker.frame:IsShown() and nav.frame:IsShown())
WorldMapFrame:Show()
-- Accidental redraw during open is suppressed.
tracker.frame:Show();nav.frame:Show();map:Tick()
assert(not tracker.frame:IsShown() and not nav.frame:IsShown())
ns.char.trackerVisible=false;map:CancelTracker()
WorldMapFrame:Hide()
assert(not tracker.frame:IsShown() and not nav.frame:IsShown())
WorldMapFrame:Show();ns.char.trackerVisible=true;map:RequestTracker()
assert(not tracker.frame:IsShown())
WorldMapFrame:Hide();assert(tracker.frame:IsShown() and nav.frame:IsShown())
print("MapVisibility: world map hooks, lazy load, redraw suppression, and restore passed")
