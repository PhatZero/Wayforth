local ns={Modules={}}
function ns:RegisterModule(k,m) self.Modules[k]=m end
assert(loadfile("shared/ui/AdventureCenter.lua"))("WayForth",ns)
local c=ns.Modules.AdventureCenter
local visit={id="a"}
local a={questId=1,questName="One",action="accept",hub="NPC",visit=visit,zone="Darkshore"}
local b={questId=2,questName="Two",action="accept",hub="NPC",visit=visit,zone="Darkshore"}
local rows=c:Model({current=a,index=1,steps={a,b},zone="Darkshore",band="Levels 10-20",crossZone=true,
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
local step={questId=7,questName="Seven",action="objective"}
rows=c:Model({current=step,index=1,steps={step},snapshot=function() return {active=true,rows={{display="Collect 3/6"}}} end})
assert(rows[3].title=="Collect 3/6")
print("AdventureCenter: hub, travel, live counters, upcoming actions, and off-route log passed")
