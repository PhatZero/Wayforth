local ns={Modules={}}
function ns:RegisterModule(name,m) self.Modules[name]=m end
assert(loadfile("shared/core/AdventurePlanner.lua"))("WayForth",ns)
local p=ns.Modules.AdventurePlanner
local function step(id,action,extra)
    local s={id=id.."-"..action,questId=id,action=action,level=10,minLevel=8,mapId=1,x=20,y=30,hub="NPC"}
    for k,v in pairs(extra or {}) do s[k]=v end
    return s
end
local guides={{id="a",faction="Alliance",zone="Westfall"},{id="b",faction="Alliance",zone="Redridge"},
    {id="h",faction="Horde",zone="Westfall"},{id="chapter",faction="Alliance",zone="Westfall",generatedChapter=true},
    {id="d",faction="Alliance",zone="Westfall",isDungeon=true}}
local steps={
    a={step(1,"accept"),step(1,"objective"),step(1,"turnin"),step(2,"accept"),step(3,"accept",{requires={99}}),
        step(4,"accept",{minLevel=11}),step(5,"objective"),step(6,"turnin"),step(7,"accept",{optional=true}),
        step(8,"accept",{requiresAny={98,100}}),step(9,"accept",{level=2}),step(10,"accept",{condition={requiresSteps={"checkpoint"}}}),
        step(11,"accept",{x=0}),step(12,"accept",{minLevel=false}),step(13,"turnin")},
    b={step(1,"accept"),step(14,"accept",{hub="Other NPC",x=40})},
    h={step(80,"accept")},chapter={step(81,"accept")},d={step(82,"accept")}
}
local function get(id) return steps[id] end
local index=p:Index(guides,get,"Alliance")
assert(index.count==14 and #index.quests[1].phases.accept==2)
assert(not index.quests[80] and not index.quests[81] and not index.quests[82])
local states={[1]={active=true,ready=true},[5]={active=true},[6]={active=true,ready=true},[100]={turnedIn=true},[13]={turnedIn=true}}
local context={level=10,free=4,state=function(id) return states[id] or {} end,
    distance=function(s) return s.x==40 and 300 or 10 end,
    progress=function() return {skipped={["14-accept"]=true}} end}
local res=p:Plan(index,context)
assert(res.candidates==6,"expected 3 active and 3 eligible pickups")
assert(res.stops[1].phase=="turnin" and #res.stops[1].rows==2)
local found={}
for _,stop in ipairs(res.stops) do for _,row in ipairs(stop.rows) do found[row.questId]=row end end
assert(found[1].phase=="turnin" and found[5].phase=="objective")
assert(found[2] and found[8] and found[11] and found[11].distance==nil)
for _,id in ipairs({3,4,7,9,10,12,13,14}) do assert(not found[id],"unsafe candidate "..id) end
context.free=0
assert(p:Plan(index,context).candidates==3)
context.free=nil
assert(p:Plan(index,context).candidates==3)
context.free=1
assert(p:Plan(index,context).candidates==4)
context.level=60
assert(p:Plan(index,context).candidates==0)
assert(p:Index(guides,get,"Alliance",{Westfall=true}).count==13)
assert(p:Index(guides,get,nil).count==0)
print("AdventurePlanner: dedupe, phases, faction, gates, log capacity and distance passed")

-- Live installation preserves the source guide and groups current NPC tasks.
ns.char={guideProgress={a={current=3,completed={keep=true}}},activeGuide=p.id}
ns.Call=function() return true end
ns.Modules.SmartRoutes={QuestState=function(_,id) return states[id] or {} end}
ns.Modules.QuestLogSpace={Status=function() return {known=true,free=4} end}
local runtimeGuide
ns.Modules.Guides={RegisterAdaptive=function(_,g) runtimeGuide=g end,CurrentStep=function() return runtimeGuide.steps[1] end}
UnitLevel=function() return 10 end
p:Register()
context.level=10;context.free=4
p.LivePlan=function() return p:Plan(index,context) end
assert(p:Update(true))
assert(runtimeGuide.steps[1].questId==1 and runtimeGuide.steps[2].questId==6)
assert(ns.char.guideProgress.a.current==3 and ns.char.guideProgress.a.completed.keep)
states[1].turnedIn=true
p:OnEvent();assert(p:Update(false))
assert(#runtimeGuide.steps==1 and runtimeGuide.steps[1].questId==6)
states[6].turnedIn=true
p:OnEvent();assert(p:Update(false))
assert(runtimeGuide.steps[1].questId==5 and runtimeGuide.steps[1].action=="objective")
assert(not p:Update(false))
print("AdventurePlanner: actual guide installation and live stop progression passed")

-- Active quests remain eligible outside chosen zones and despite old authored flags.
context.level=10;context.free=4;context.zones={Redridge=true};context.liveFallback=true
states[1]={active=true};states[5]={active=true}
local out=p:Plan(index,context)
local foundActive=false
for _,stop in ipairs(out.stops) do for _,row in ipairs(stop.rows) do
    if row.questId==1 and row.phase=="objective" then foundActive=true end
    assert(row.phase~="accept" or row.zone=="Redridge")
end end
assert(foundActive)
local xp,maxXP,now=10,100,0
UnitXP=function() return xp end
UnitXPMax=function() return maxXP end
GetTime=function() return now end
p:SampleXP(true)
xp=40;now=120;p:SampleXP()
local pace=p:Pace()
assert(pace and pace.xpHour==900 and pace.minutes==4)
print("AdventurePlanner: selected zones, live active quests, and measured pace passed")

-- Current hub tasks remain actionable; subsequent phases are separate display rows.
local fixture={questIndex=index.quests,stops={{rows={{questId=1,phase="accept",step=steps.a[1],guideId="a",zone="Westfall"}}},
    {rows={{questId=5,phase="objective",step=steps.a[6],guideId="a",zone="Westfall"}}}}}
local upcoming=p:BuildUpcoming(fixture,fixture.stops[1].rows)
assert(#upcoming>=3 and upcoming[1].questId==1 and upcoming[1].phase=="objective")
assert(upcoming[2].questId==1 and upcoming[2].phase=="turnin")
for _,row in ipairs(upcoming) do assert(row.index==0 and row.action==nil) end
assert(runtimeGuide.steps[1].questId==5,"upcoming must not change current guide")
print("AdventurePlanner: upcoming itinerary preserves safe live navigation")

-- A quest that can be accepted early is still too high for a new route.
local future=step(99,"accept",{level=12,minLevel=8})
local strict=p:Index({{id="strict",faction="Alliance",zone="Westfall"}},function() return {future} end,"Alliance")
local strictContext={level=10,free=1,state=function() return {} end}
assert(p:Plan(strict,strictContext).candidates==0,"Do not recommend quests two levels above the character")
strictContext.level=12
assert(p:Plan(strict,strictContext).candidates==1,"New pickup unlocks at the quest level")
