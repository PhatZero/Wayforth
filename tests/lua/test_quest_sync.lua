-- Standalone Lua 5.1 guide-sync regression test. No WoW installation required.
local ns = {
    Modules = {},
    state = {},
    char = { guideProgress = {}, activeGuide = "quest-test" },
    starterGuides = {
        {
            id = "quest-test",
            title = "Test route",
            steps = {
                { id = "first-accept", action = "accept", questId = 10 },
                { id = "first-turnin", action = "turnin", questId = 10 },
                { id = "manual", action = "manual" },
                { id = "later-accept", action = "accept", questId = 20 },
                { id = "later-objective", action = "objective", questId = 20 },
                { id = "later-turnin", action = "turnin", questId = 20 },
                { id = "finish", action = "manual" },
            },
        },
    },
}
function ns:RegisterModule(name, module) self.Modules[name] = module end

local active, completed, ready = {}, {}, {}
C_QuestLog = {
    IsQuestFlaggedCompleted = function(id) return completed[id] == true end,
    IsOnQuest = function(id) return active[id] == true end,
    GetLogIndexForQuestID = function(id) return active[id] and 1 or nil end,
    IsComplete = function(id) return ready[id] == true end,
}
local module = assert(loadfile("shared/core/Guides.lua"))
module("WayForth", ns)
local guides = ns.Modules.Guides

local state = guides:GetProgress()
assert(state and state.current == 1, "starts at initial quest")

local changed, report = guides:Sync(nil, true)
assert(changed == false and report:find("No matching"), "empty quest log is not a success")
assert(state.current == 1)

active[10] = true
changed = guides:Sync()
assert(changed == true and state.current == 2, "acceptance advances to turnin")
assert(state.completed["first-accept"] == true)
assert(not state.completed["first-turnin"])

active[10] = nil
completed[10] = true
changed = guides:Sync()
assert(changed == true and state.current == 3, "completed quest advances to manual checkpoint")
assert(state.completed["first-turnin"] == true)

active[20] = true
changed = guides:Sync()
assert(changed == true and state.current == 3, "automatic sync tracks later quests but leaves manual step current")
assert(state.completed["later-accept"] == true)
assert(not state.completed["manual"], "manual steps are not falsely completed")

changed, report = guides:Sync(nil, true)
assert(changed == true and state.current == 5, "explicit sync catches up past earlier manual step")
assert(report:find("Earlier manual steps"), "catch-up explains unverified steps")
assert(not state.completed["manual"], "catch-up does not invent prior completion")

ready[20] = true
changed = guides:Sync()
assert(changed == true and state.current == 6, "objective completion advances to turnin")
assert(state.completed["later-objective"] == true)

-- QUEST_TURNED_IN is an authoritative signal even before completion flags update.
guides:RecordQuestEvent("QUEST_TURNED_IN", 20)
changed = guides:Sync()
assert(changed == true and state.current == 7, "turn-in event advances immediately")
assert(state.completed["later-turnin"] == true)
assert(ns.char.turnedInQuests[20] == true, "turn-in evidence persists per character")
changed = guides:Sync(nil, true)
assert(changed == false and state.current == 7, "repeated sync stays stable")
assert(not state.completed["finish"], "the final manual step stays unverified")

guides:Reset()
state = guides:GetProgress()
assert(state.current == 1, "reset restores guide cursor")
changed = guides:Sync()
assert(changed == true and state.current == 3, "saved completed quests restore progress after reset")

-- Older WoW clients and an API being unavailable do not crash or invent progress.
C_QuestLog = nil
IsQuestFlaggedCompleted = nil
GetQuestLogIndexByID = nil
ns.state.acceptedQuestIDs = nil
ns.char.turnedInQuests = nil
guides:Reset()
state = guides:GetProgress()
changed, report = guides:Sync(nil, true)
assert(changed == false and state.current == 1, "no API cannot invent quest completion")
assert(report:find("unavailable"), "no API condition is reported")

-- Completion history from the game, even if no WayForth event was recorded
-- and individual flags do not report historical turn-ins.
ns.char.turnedInQuests=nil
ns.state.lastTurnedInQuestID=nil
C_QuestLog={
    GetAllCompletedQuestIDs=function() return {10,20} end,
    IsQuestFlaggedCompleted=function() return false end,
    IsOnQuest=function() return false end,
}
guides:Reset()
state=guides:GetProgress()
assert(guides:Sync()==true and state.current==3)
assert(state.completed["first-turnin"] and state.completed["later-turnin"])
assert(guides:Sync(nil,true)==true and state.current==7)
assert(not state.completed.finish)
-- A completed final quest must stop providing a destination.
local last=ns.starterGuides[1].steps[7]
last.action,last.questId="turnin",20
guides:Sync()
assert(guides:IsRouteEnd(), "historical final quest is no longer actionable")
C_QuestLog.IsOnQuest=function(id) return id==20 end
guides:Sync()
assert(not guides:IsRouteEnd(), "a new repeatable run is not already complete")
assert(not state.completed.finish)
last.action,last.questId="manual",nil
print("WayForth quest sync regression tests passed")

-- Regression #110: a generated pickup block must not prevent doing
-- already accepted, level-appropriate quest objectives.
local ns2={Modules={},state={},char={activeGuide="dun-morogh-test",guideProgress={}},starterGuides={{
    id="dun-morogh-test",title="1-5 Dun Morogh",generatedChapter=true,steps={
        {id="outfit-accept",action="accept",questId=179,minLevel=1},
        {id="boar-accept",action="accept",questId=183,minLevel=1},
        {id="refugee-accept",action="accept",questId=3361,minLevel=1,level=3},
        {id="troll-accept",action="accept",questId=182,minLevel=1,level=4},
        {id="outfit-work",action="objective",questId=179},
        {id="boar-work",action="objective",questId=183},
        {id="refugee-work",action="objective",questId=3361},
        {id="outfit-turnin",action="turnin",questId=179},
        {id="manual",action="manual"},
        {id="troll-work",action="objective",questId=182},
    }
}}}
function ns2:RegisterModule(name,module) self.Modules[name]=module end
local lvl=1
local log={[179]=true,[183]=true}
local done={}
local ready2={}
UnitLevel=function() return lvl end
C_QuestLog={
    IsQuestFlaggedCompleted=function(id) return done[id]==true end,
    IsOnQuest=function(id) return log[id]==true end,
    ReadyForTurnIn=function(id) return ready2[id]==true end,
}
ns2.Modules.Database={Get=function(_,k) return k=="simpleStepReader" and true or nil end}
assert(loadfile("shared/core/Guides.lua"))("WayForth",ns2)
assert(loadfile("shared/core/SmartRoutes.lua"))("WayForth",ns2)
local gm=ns2.Modules.Guides
local progress=gm:GetProgress()
assert(ns2.Modules.SmartRoutes:BlockedReason(gm:GetSteps()[3],gm:GetSteps()):find("Quest level 3",1,true))
assert(gm:Sync() and progress.current==5,"Level 1 should work on Dwarven Outfitters rather than higher-level pickups")
assert(progress.deferredLevelSteps["refugee-accept"] and progress.deferredLevelSteps["troll-accept"])
assert(not progress.completed["refugee-accept"] and not progress.skipped["refugee-accept"])
gm:Sync()
assert(progress.current==5,"Repeated sync should not interrupt an active objective")
lvl=3
gm:Sync()
assert(progress.current==5,"Level-up does not interrupt live objective")
ready2[179]=true
ready2[183]=true
gm:Sync()
assert(progress.current==3,"Newly unlocked refugee pickup returns to route once active work is complete")
assert(not progress.completed["refugee-accept"])
log[3361]=true
gm:Sync()
assert(progress.completed["refugee-accept"] and progress.current==7,"Deferred quest returns to its live objective")
ready2[3361]=true
gm:Sync()
assert(progress.current==8,"Ready turn-in is actionable")
log[179]=nil;done[179]=true;ready2[179]=nil
gm:Sync()
assert(progress.current==9 and not progress.completed.manual,"Manual checkpoint cannot be bypassed")
print("Level-gated chapter deferral regression passed")
