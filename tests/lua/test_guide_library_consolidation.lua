-- Regression for the browser's canonical chapter inventory and saved progress.
local ns={Modules={},char={activeGuide="first-steps",guideProgress={},recentGuides={}},state={}}
function ns:RegisterModule(name,module) self.Modules[name]=module end
UnitFactionGroup=function() return "Alliance" end
UnitClass=function() return "Hunter","HUNTER" end
UnitRace=function() return "Human","HUMAN" end
UnitLevel=function() return 12 end
local function guide(id,zone,lo,hi,extra)
    local g={id=id,title=id,zone=zone,continent="Kalimdor",faction="Alliance",
        levelMin=lo,levelMax=hi,steps={{id=id.."-step",action="manual",title="Test"}}}
    for k,v in pairs(extra or {}) do g[k]=v end
    return g
end
local parent=guide("parent","Zone A",1,20)
local child=guide("chapter-11","Zone A",11,15,{generatedChapter=true,parentGuideId="parent"})
local another=guide("chapter-16","Zone A",16,20,{generatedChapter=true,parentGuideId="parent"})
local other=guide("other","Zone B",10,15)
local empty=guide("unusable","Zone C",10,15,{class="MAGE"})
local old=guide("duplicate","Old",1,10)
local canonical=guide("duplicate","New",1,10)
local prof=guide("profession","Trades",1,60,{isProfession=true})
local starter=guide("first-steps","Starter",1,1)
ns.starterGuides={starter,parent,child,another,other,empty,old,canonical,prof}
assert(loadfile("shared/core/Guides.lua"))("WayForth",ns)
assert(loadfile("shared/core/SmartRoutes.lua"))("WayForth",ns)
local guides,routes=ns.Modules.Guides,ns.Modules.SmartRoutes
local function index(list)
    local result={}
    for _,g in ipairs(list) do assert(not result[g.id],"Duplicate guide "..g.id);result[g.id]=g end
    return result
end
assert(index(guides:List()).duplicate==canonical)
for _,kind in ipairs({"all","leveling"}) do
    local found=index(routes:ListGuides(kind))
    assert(found[child.id] and found[another.id] and not found[parent.id])
    assert(found.profession==(kind=="all" and prof or nil))
end
assert(index(routes:ListGuides("all",true)).parent==parent)
assert(index(routes:ListGuides("professions")).profession==prof)
assert(guides:SetActive(parent.id))
local saved=guides:GetProgress(parent.id)
saved.completed["parent-step"]=true
assert(not guides:SetActive(empty.id))
assert(ns.char.activeGuide==parent.id and ns.char.recentGuides[1]==parent.id)
assert(guides:GetProgress(parent.id)==saved and saved.completed["parent-step"])
local zones={}
for _,entry in ipairs(routes:ZoneSuggestions(20)) do
    assert(not zones[entry.title],"Repeated zone suggestion")
    zones[entry.title]=entry.id
end
assert(zones["Zone A"]==child.id and zones["Zone B"]==other.id)
print("Guide library consolidation, duplicate registrations, progress and unique suggestions passed")

-- Character-aware defaults, no tutorial resurrection, and dependent library filters.
local oldActive=ns.char.activeGuide
local oldProgress=ns.char.guideProgress
local raceToken="Human"
UnitRace=function() return raceToken,raceToken end
UnitClass=function() return "Hunter","HUNTER" end
local level=1
UnitLevel=function() return level end
local function nativeGuide(id,zone,continent,faction,lo,hi,extra)
    local x=guide(id,zone,lo,hi,extra)
    x.continent=continent;x.faction=faction
    return x
end
local human=nativeGuide("human-starter","Elwynn Forest",nil,"Alliance",1,5,{generatedChapter=true})
local dwarf=nativeGuide("dwarf-starter","Dun Morogh",nil,"Alliance",1,5,{generatedChapter=true})
local night=nativeGuide("night-starter","Teldrassil",nil,"Alliance",1,5,{generatedChapter=true})
local skyA=nativeGuide("zephras-alliance","Zephras Isle",nil,"Alliance",1,13)
local skyH=nativeGuide("zephras-horde","Zephras Isle",nil,"Horde",1,13)
local undead=nativeGuide("undead-starter","Tirisfal Glades",nil,"Horde",1,5,{generatedChapter=true})
local orc=nativeGuide("orc-starter","Durotar",nil,"Horde",1,5,{generatedChapter=true})
local nextHuman=nativeGuide("human-next","Elwynn Forest",nil,"Alliance",6,10,{generatedChapter=true})
local mageOnly=nativeGuide("mage-only","Elwynn Forest",nil,"Alliance",1,5,{class="MAGE",generatedChapter=true})
ns.starterGuides={starter,human,dwarf,night,skyA,skyH,undead,orc,nextHuman,mageOnly,prof}
ns.char.activeGuide="first-steps"
ns.char.favorites={["first-steps"]=true,[human.id]=true}
ns.char.recentGuides={"first-steps",human.id}
ns.char.trackerOpenTabs={"first-steps",human.id}
assert(loadfile("shared/core/Guides.lua"))("WayForth",ns)
guides=ns.Modules.Guides
guides:MigrateRetiredGuide()
assert(guides:GetGuide().id==human.id and ns.char.guideProgress==oldProgress)
assert(not guides:GetGuide("first-steps") and not ns.char.favorites["first-steps"])
assert(ns.char.favorites[human.id] and #ns.char.recentGuides==1 and #ns.char.trackerOpenTabs==1)
for _,row in ipairs({{"Human","Alliance","Eastern Kingdoms",human.id},{"Dwarf","Alliance","Eastern Kingdoms",dwarf.id},
    {"Gnome","Alliance","Eastern Kingdoms",dwarf.id},{"NightElf","Alliance","Kalimdor",night.id},
    {"Scourge","Horde","Eastern Kingdoms",undead.id},{"Orc","Horde","Kalimdor",orc.id},
    {"Skyborne","Alliance","Eastern Kingdoms",skyA.id},{"Skyborne","Horde","Kalimdor",skyH.id}}) do
    raceToken=row[1];UnitFactionGroup=function() return row[2] end
    local rec=guides:StartingRecommendation()
    assert(rec.continent==row[3] and rec.guideId==row[4] and rec.classToken=="HUNTER",row[1])
    assert(guides:GetGuide().id==human.id,"Recommendations never replace active guide")
end
raceToken="Human";UnitFactionGroup=function() return "Alliance" end
ns.Modules.UI={};ns.Modules.Theme={};ns.Modules.Database={Get=function() return nil end}
assert(loadfile("shared/ui/Modern.lua"))("WayForth",ns)
local ui=ns.Modules.UI
ui.guideView="leveling"
ui:SetLibraryFilter("continent","Eastern Kingdoms")
ui:SetLibraryFilter("zone","Elwynn Forest")
local bands=ui:LibraryChoices("range")
assert(#bands==3 and bands[2].value=="1-5" and bands[3].value=="6-10","Ranges derive from eligible guides")
ui:SetLibraryFilter("range","6-10")
local list=ui:FilterGuides()
assert(#list==1 and list[1].id==nextHuman.id)
ui:SetLibraryFilter("continent","Kalimdor")
assert(ui.libraryZone==nil and ui.libraryRange==nil)
assert(#ui:FilterGuides()==1 and ui:FilterGuides()[1].id==night.id)
print("Character-aware guide defaults, retired tutorial, and cascading library filters passed")
