local ns={Modules={}}
function ns:RegisterModule(k,m) self.Modules[k]=m end
assert(loadfile("shared/ui/AdventureCenter.lua"))("WayForth",ns)
local c=ns.Modules.AdventureCenter
local visit={id="a"}
local a={questId=1,questName="One",action="accept",hub="NPC",visit=visit,zone="Darkshore"}
local b={questId=2,questName="Two",action="accept",hub="NPC",visit=visit,zone="Darkshore"}
local rows=c:Model({adaptive=true,current=a,index=1,steps={a,b},zone="Darkshore",band="Levels 10-20",crossZone=true,
    upcoming={{questId=1,phase="objective",label="Work on One",index=0},{questId=3,phase="objective",label="Work on Three",index=0}},
    active={{id=3,title="Three"},{id=4,title="Four"}},snapshot=function(id) if id==3 then return {active=true,rows={{display="Kill 2/8",finished=false}}} end end})
assert(rows[1].title=="Darkshore  |  Levels 10-20")
assert(rows[2].kind=="travel" and rows[3].title=="Talk to NPC")
assert(rows[4].title=="Accept One" and rows[5].title=="Accept Two")
local counter,other=false,false
for _,r in ipairs(rows) do
    if r.title=="Kill 2/8" then counter=true;assert(not r.index) end
    if r.title=="Four" then other=true;assert(r.kind=="other") end
    assert(r.title~="Three")
end
assert(counter and other)
assert(c:Supports({id="westfall"}) and c:Supports({id="dungeon",isDungeon=true}) and not c:Supports({isProfession=true}))
local step={questId=7,questName="Seven",action="objective"}
rows=c:Model({current=step,index=1,steps={step},snapshot=function() return {active=true,rows={{display="Collect 3/6"}}} end})
assert(rows[3].title=="Collect 3/6")
print("AdventureCenter: hub, travel, live counters, upcoming actions, and off-route log passed")

-- Actual center frame rendering, including resize and hide without replacing chrome.
local function widget()
    local w={shown=true,width=500,height=300,text="",scroll=0}
    function w:SetPoint() end
    function w:ClearAllPoints() end
    function w:SetWidth(v) self.width=v end
    function w:SetHeight(v) self.height=v end
    function w:SetSize(a,b) self.width,self.height=a,b end
    function w:GetWidth() return self.width end
    function w:GetHeight() return self.height end
    function w:Show() self.shown=true end
    function w:Hide() self.shown=false end
    function w:IsShown() return self.shown end
    function w:SetText(v) self.text=v end
    function w:SetTextColor() end
    function w:SetWordWrap() end
    function w:GetStringHeight() return math.max(12,math.ceil(#self.text/40)*12) end
    function w:SetColorTexture() end
    function w:SetTexture(v) self.texture=v end
    function w:SetAllPoints() end
    function w:CreateTexture() return widget() end
    function w:EnableMouse() end
    function w:EnableMouseWheel() end
    function w:SetScript() end
    function w:SetScrollChild() end
    function w:SetVerticalScroll(v) self.scroll=v end
    function w:GetVerticalScroll() return self.scroll end
    return w
end
CreateFrame=function() return widget() end
local color={1,1,1,1}
local theme={teal=color,muted=color,gold=color,ivory=color,green=color,panel=color}
function theme:Text(_,caption) local w=widget();w:SetText(caption);return w end
function theme:Button() return widget() end
function theme:Panel() return widget() end
ns.Modules.Theme=theme
assert(loadfile("shared/ui/AdventureCenter.lua"))("WayForth",ns)
c=ns.Modules.AdventureCenter
ns.char={}
function c:Collect() return rows end
function c:Stats() return "Level 10",0.5 end
local tracker={frame=widget(),displayStep=step,displayIndex=1,progressBar=widget()}
c:Render(tracker)
assert(c.frame:IsShown() and #c.widgets==#rows and c.stats.text=="Level 10")
assert(c.widgets[3].title.text=="Collect" and c.widgets[3].count.text=="3/6")
assert(c.widgets[2].status:IsShown() and not c.widgets[3].status:IsShown())
assert(c.widgets[2].accent:IsShown() and not c.widgets[3].accent:IsShown())
c:Render(tracker);assert(c.widgets[2].accent:IsShown())
tracker.frame:SetWidth(700);c:Render(tracker)
assert(c.content:GetWidth()==664)
ns.char.trackerMinimized=true;c:Render(tracker)
assert(not c.frame:IsShown())
ns.char.trackerMinimized=false;c:Render(tracker)
assert(c.frame:IsShown())
c:Hide();assert(not c.frame:IsShown())
print("AdventureCenter: frame render, resize, minimize and restore passed")

-- Existing routes retain authored order, stable step indices, action callbacks,
-- checkpoint/recovery instructions and complete-route quest membership.
local authored={{id="a1",questId=10,action="accept",title="Pick up: Ten",hub="NPC"},
    {id="a2",questId=10,action="objective",title="Work on: Ten",text="Defeat enemies"},
    {id="a3",action="manual",title="Travel to town",text="Follow the road"},
    {id="a4",questId=20,action="turnin",title="Turn in: Twenty"}}
local nextZone=function() end
local upcoming=c:AuthoredUpcoming({{index=2,label="2. Work on: Ten",detail="Defeat enemies"},{index=3,label="3. Travel to town"},{index=4,label="4. Turn in: Twenty"},{index=0,label="NEXT CHAPTER",action=nextZone}},authored)
assert(upcoming[1].questId==10 and upcoming[1].index==2 and upcoming[4].action==nextZone)
local view=c:Model({current=authored[1],steps=authored,index=1,upcoming=upcoming,routeIDs={[10]=true,[20]=true,[30]=true},active={{id=30,title="Later quest"},{id=40,title="Other"}},snapshot=function() end})
local sequence,callback,other={},false,false
for _,r in ipairs(view) do
    if r.kind=="future" then sequence[#sequence+1]=r.index or 0;if r.action==nextZone then callback=true end end
    if r.title=="Other" then other=true end
    assert(r.title~="Later quest")
end
assert(table.concat(sequence,",")=="2,3,4,0" and callback and other)
view=c:Model({current=authored[1],steps=authored,index=1,upcoming=upcoming,recovery="Missing prerequisite"})
for _,r in ipairs(view) do assert(r.index==nil);assert(r.title~="Accept Ten") end
assert(view[2].title=="Quest chain needs review")
view=c:Model({current=authored[3],steps=authored,index=3,checkpoint={display="Arrive in town",finished=false}})
assert(view[3].title=="Arrive in town")
print("AdventureCenter: existing route order, navigation, membership, and recovery passed")

local compact=c:Model({current=authored[1],steps=authored,index=1,upcoming=upcoming,active={{id=40,title="Other"}},otherExpanded=false,toggleOther=nextZone})
local collapsed=false
for _,r in ipairs(compact) do
    if r.kind=="log" then collapsed=true;assert(r.title=="Other quests (1)" and not r.expanded and r.action==nextZone) end
    assert(r.title~="Other")
end
assert(collapsed)
local title,count=c:DisplayTitle({kind="objective",title="Collect scraps (2/8)"})
assert(title=="Collect scraps" and count=="2/8")
print("AdventureCenter: native artwork, counters, and collapsed quest log passed")

-- Route-end model must not emit a stale NPC visit or turn-in row.
local ended = ns.Modules.AdventureCenter:Model({
    current={action="turnin",questId=42,hub="Madame Eva",title="Turn in Supplies from Darkshire"},
    index=1,routeEnded=true,zone="Duskwood",
    upcoming={{index=0,label="NEXT CHAPTER | Wetlands",action=function() end}},
})
local hasEnd,hasChapter=false,false
for _,row in ipairs(ended) do
    assert(row.kind~="talk" and row.kind~="turnin" and row.kind~="travel")
    if row.title=="End of route" then hasEnd=true end
    if row.title=="NEXT CHAPTER | Wetlands" then hasChapter=true end
end
assert(hasEnd and hasChapter, "end of route keeps chapter action without completed quest")
