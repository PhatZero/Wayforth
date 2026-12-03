-- End-to-end synthetic engine fixture: offline planning, bag/bank counts,
-- live orange recipe fallback, observed successful casts and saved progress.
local ns={Modules={},char={}}
function ns:RegisterModule(name,module) self.Modules[name]=module end
ns.professionProfiles={{id="tailoring",name="Tailoring",skillLine=197,method="Gather cloth."},
    {id="fishing",name="Fishing",skillLine=356,method="Fish the appropriate waters."}}
function GetProfessions() return 1 end
function GetProfessionInfo(index)
    assert(index==1)
    return "Tailoring","icon",1,75,0,0,197
end
function GetTradeSkillLine() return "Tailoring" end
function GetNumTradeSkills() return 1 end
function GetTradeSkillInfo(index) return "Fixture Bolt","optimal" end
function GetTradeSkillNumReagents(index) return 1 end
function GetTradeSkillReagentInfo(index,reagent) return "Cloth","icon",1,5 end
function GetTradeSkillReagentItemLink() return "|Hitem:2100:0|h[Cloth]|h" end
function GetTradeSkillRecipeLink() return "|Henchant:9001:0|h[Fixture Bolt]|h" end
local items={[2100]=5,[2101]=0,[2103]=0}
function GetItemCount(id,includeBank)
    assert(includeBank==true)
    return items[id] or 0
end
local stamp={client="forever",verified=true,checkedBuild="synthetic",url="https://www.wowhead.com/forever/spell=9001"}
ns.professionRecipeCatalog={tailoring={
    {name="Fixture Bolt",spellId=9001,orangeFrom=1,orangeUntil=20,
        outputItemId=2101,yield=1,source="synthetic",provenance=stamp,
        reagents={{itemId=2100,name="Cloth",count=1}}},
    {name="Fixture Garment",spellId=9002,orangeFrom=20,orangeUntil=50,
        outputItemId=2110,yield=1,source="synthetic",provenance=stamp,
        reagents={{itemId=2101,name="Bolt",count=1},{itemId=2103,name="Thread",count=2}}},
    {name="Fixture Tabard",spellId=9003,orangeFrom=50,orangeUntil=301,
        outputItemId=2111,yield=1,source="synthetic",provenance=stamp,
        reagents={{itemId=2103,name="Thread",count=1}}},
}}
assert(loadfile("shared/core/ProfessionRoutes.lua"))("WayForth",ns)
assert(loadfile("shared/core/ProfessionGuides.lua"))("WayForth",ns)
local guides=ns.Modules.ProfessionGuides
local plan=guides:GatherPlan("tailoring")
assert(plan and plan.offline and plan.verified and not plan.ready)
assert(plan.target==300 and #plan.crafts==3 and plan.crafts[1].required==19
    and plan.crafts[2].required==30 and plan.crafts[3].required==250)
assert(#plan.materials==3)
assert(plan.materials[1].itemId==2100 and plan.materials[1].required==19)
assert(plan.materials[1].owned==5 and plan.materials[1].missing==14)
assert(plan.materials[2].itemId==2101 and plan.materials[2].required==11)
assert(plan.materials[3].itemId==2103 and plan.materials[3].required==310)
assert(ns.char.professionRouteProgress.tailoring.startSkill==1)
-- Preparation expands the missing intermediate Bolt into raw Cloth, without
-- modifying the authoritative external-material list used by the craft route.
local prep=assert(plan.preparation)
assert(#prep.intermediates==1 and prep.intermediates[1].crafts==11)
local cloth,thread
for _,entry in ipairs(prep.materials) do
    if entry.itemId==2100 then cloth=entry end
    if entry.itemId==2103 then thread=entry end
end
assert(cloth and cloth.required==30 and cloth.owned==5 and cloth.missing==25,
    "Raw-material checklist must include cloth for verified bolt conversions")
assert(thread and thread.required==310 and thread.missing==310)
assert(prep.total==340 and prep.collected==5 and prep.missing==335 and not prep.ready)
-- Inventory events repaint live owned/required, independently of craft counts.
items[2100],items[2103]=30,310
local gathered=guides:GatherPlan("tailoring")
assert(gathered.preparation.ready and gathered.preparation.collected==340)
assert(not gathered.ready, "Raw materials alone do not mean intermediate bolts are crafted")
items[2100],items[2103]=5,0
local selected=guides:Recommendation("tailoring")
assert(selected and selected.spellId==9001 and selected.reagents[1].itemId==2100)
local ok,id=guides:RecordCraftEvent("player","CAST-1",9001)
assert(ok and id=="tailoring")
assert(not guides:RecordCraftEvent("target","CAST-2",9001))
assert(not guides:RecordCraftEvent("player","CAST-3",99999))
local ok2,id2=guides:RecordCraftEvent("player","CAST-4",9003)
assert(ok2 and id2=="tailoring")
assert(ns.char.professionSuccessfulCrafts.tailoring[9001]==1)
local progressed=guides:GatherPlan("tailoring")
assert(progressed.crafts[1].completed==1)
assert(progressed.crafts[3].completed==1)
assert(ns.char.professionRouteProgress.tailoring.baseline[9001]==0)
-- A missing Forever-verified range cannot masquerade as a complete route.
ns.professionRecipeCatalog.tailoring[2].provenance={client="forever",verified=false,
    checkedBuild="synthetic",url="https://www.wowhead.com/forever/spell=9002"}
local gap=guides:GatherPlan("tailoring")
assert(not gap.offline and gap.verifiedSegment and gap.segmentEnd==20)
assert(#gap.crafts==1 and gap.crafts[1].required==19)
assert(gap.materials[1].itemId==2100 and gap.materials[1].required==19)
-- Once all client-verified coverage disappears and the window closes,
-- a cached scan cannot claim current orange status.
ns.professionRecipeCatalog.tailoring[1].provenance={client="forever",verified=false,
    checkedBuild="synthetic",url="https://www.wowhead.com/forever/spell=9001"}
GetTradeSkillLine=function() return "Other" end
local stale=guides:GatherPlan("tailoring")
assert(not stale.offline and stale.requiresScan and #stale.materials==0)
-- Live medium/yellow skill-up is a one-step fallback with a rounded
-- 10% reserve; count each actual craft separately from gained skill.
GetTradeSkillLine=function() return "Tailoring" end
GetTradeSkillInfo=function() return "Fixture Bolt","medium" end
local yellow=guides:GatherPlan("tailoring")
assert(yellow.partial and yellow.crafts[1].color=="yellow")
assert(yellow.crafts[1].required==2 and yellow.crafts[1].bufferExtra==1)
assert(yellow.materials[1].required==2)
assert(yellow.yellowPadding==0.10)
-- Crossing an earlier gap must restore the complete verified suffix even
-- when the trade window is closed. No old craft totals are invented.
GetProfessionInfo=function() return "Tailoring","icon",50,75,0,0,197 end
GetTradeSkillLine=function() return "Other" end
local recovered=guides:GatherPlan("tailoring")
assert(recovered.offline and recovered.verified and #recovered.crafts==1)
assert(recovered.crafts[1].spellId==9003 and recovered.crafts[1].required==250 and recovered.crafts[1].completed==0)
assert(ns.char.professionRouteProgress.tailoring.startSkill==50)
GetProfessionInfo=function() return "Tailoring","icon",1,75,0,0,197 end
ns.professionGatheringCatalog={fishing={
    {client="forever",skillFrom=1,skillUntil=301,zone="Durotar",verified=true,
        mapId=1411,instructions="Observed catch."},
    {client="forever",skillFrom=1,skillUntil=301,zone="Elwynn Forest",verified=true,
        mapId=1429,instructions="Observed catch."},
}}
UnitFactionGroup=function(unit) assert(unit=="player") return "Alliance" end
local gathering=guides:GatherPlan("fishing")
assert(gathering.gathering and #gathering.gatheringOptions==1)
assert(gathering.gatheringTarget.zone=="Elwynn Forest")
print("profession runtime fixture: OK")

-- The exception is restricted to the documented skill bands. Never prefer
-- a green recipe when a higher color exists; gray is never eligible.
ns.professionProfiles[#ns.professionProfiles+1]={id="first-aid",name="First Aid",skillLine=129,method="Bandages"}
-- Reload the module to register the added synthetic profile.
assert(loadfile("shared/core/ProfessionGuides.lua"))("WayForth",ns)
guides=ns.Modules.ProfessionGuides
ns.professionRecipeCatalog["first-aid"]={}
GetProfessionInfo=function() return "First Aid","icon",77,150,0,0,129 end
GetTradeSkillLine=function() return "First Aid" end
GetNumTradeSkills=function() return 1 end
GetTradeSkillInfo=function() return "Fixture Bandage","easy" end
local bridge=guides:GatherPlan("first-aid")
assert(bridge.greenFallback and bridge.crafts[1].color=="green")
assert(bridge.crafts[1].required==1 and bridge.crafts[1].skillPoints==0)
assert(bridge.materials[1].required==1 and bridge.yellowBuffer==0)
assert(guides:Recommendation("first-aid")==nil,"green must not escape the scoped fallback")
GetNumTradeSkills=function() return 2 end
GetTradeSkillInfo=function(i) return i==1 and "Fixture Bandage" or "Better Bandage",i==1 and "easy" or "medium" end
assert(guides:Recommendation("first-aid",true).color=="yellow")
GetNumTradeSkills=function() return 1 end
GetTradeSkillInfo=function() return "Fixture Bandage","trivial" end
assert(guides:Recommendation("first-aid",true)==nil)
GetTradeSkillInfo=function() return "Fixture Bandage","easy" end
GetTradeSkillLine=function() return "Other" end
assert(not guides:GatherPlan("first-aid").greenFallback)
print("profession runtime: scoped live green fallback and color priority passed")
