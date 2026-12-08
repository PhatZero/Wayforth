-- WayForth original adaptive leveling engine. Live quest evidence drives the next stop.
-- No simulated completion, fabricated travel time, or external addon code.
local _, ns = ...
local Planner = {}
ns:RegisterModule("AdventurePlanner", Planner)

local function number(v)
    if type(issecretvalue)=="function" and issecretvalue(v) then return nil end
    if type(v)=="number" and v==v and v>=0 and v<math.huge then return v end
end
local function point(s)
    return number(s.mapId) and s.mapId>0 and number(s.x) and s.x>0 and s.x<100
        and number(s.y) and s.y>0 and s.y<100
end
local function allowedZones(zones, zone)
    return not zones or zones[zone]==true
end
local function gates(s, state, level, completed)
    if not number(s.minLevel) or level<s.minLevel then return false end
    for _,id in ipairs(s.requires or {}) do if not state(id).turnedIn then return false end end
    if s.requiresAny and #s.requiresAny>0 then
        local met=false
        for _,id in ipairs(s.requiresAny) do if state(id).turnedIn then met=true; break end end
        if not met then return false end
    end
    local c=s.condition
    if c then
        if c.minLevel and level<c.minLevel or c.maxLevel and level>c.maxLevel then return false end
        for _,id in ipairs(c.requiresQuests or {}) do if not state(id).turnedIn then return false end end
        if c.requiresAnyQuests and #c.requiresAnyQuests>0 then
            local met=false
            for _,id in ipairs(c.requiresAnyQuests) do if state(id).turnedIn then met=true;break end end
            if not met then return false end
        end
        for _,id in ipairs(c.requiresSteps or {}) do if not completed[id] then return false end end
    end
    return true
end

-- Normalized quest/phase index. Retain provenance and every distinct source step.
-- Input guides have already been filtered by the existing character-aware reader.
function Planner:Index(guides, getSteps, faction, zones)
    local index={quests={}, count=0}
    if faction~="Alliance" and faction~="Horde" then return index end
    for _,g in ipairs(guides or {}) do
        -- Keep authored story/tutorial/checkpoint sequences in their existing reader.
        if g.faction==faction and g.zone and allowedZones(zones,g.zone)
            and not g.isProfession and not g.isDungeon and not g.isOptional
            and not g.adaptive and not g.generatedChapter and not g.factionProgression and not g.allianceProgression
            and not tostring(g.id):find("^zephras%-") then
            for i,s in ipairs(getSteps(g.id) or {}) do
                local qid=s.questId
                if number(qid) and qid>0 and not s.hidden and not s.checkpoint
                    and (s.action=="accept" or s.action=="objective" or s.action=="turnin") then
                    local q=index.quests[qid]
                    if not q then
                        q={id=qid, phases={accept={},objective={},turnin={}}}
                        index.quests[qid]=q
                        index.count=index.count+1
                    end
                    local phase=q.phases[s.action]
                    phase[#phase+1]={step=s,guideId=g.id,zone=g.zone,index=i}
                end
            end
        end
    end
    return index
end

-- Current actionable frontier, not speculative future actions. Pickups remain
-- candidates until confirmed by the client. Missing location != zero distance.
function Planner:Plan(index, context)
    local result={stops={}, candidates=0, indexed=index.count, questIndex=index.quests}
    local level=number(context.level)
    if not level or level>=60 or level<1 then return result end
    local statusCache={}
    local function state(id)
        if not statusCache[id] then statusCache[id]=context.state(id) or {} end
        return statusCache[id]
    end
    local rows={}
    local function less(a,b)
        if a.priority~=b.priority then return a.priority<b.priority end
        if context.currentMap and (a.localMap==true)~=(b.localMap==true) then return a.localMap==true end
        if (a.distance~=nil)~=(b.distance~=nil) then return a.distance~=nil end
        if a.distance and a.distance~=b.distance then return a.distance<b.distance end
        if a.questId~=b.questId then return a.questId<b.questId end
        if a.guideId~=b.guideId then return a.guideId<b.guideId end
        return a.index<b.index
    end
    for id,q in pairs(index.quests) do
        local st=state(id)
        if not st.turnedIn and not (context.ignored and context.ignored[id]) and not (context.mismatched and context.mismatched(id)) then
            local phase=st.active and (st.ready and "turnin" or "objective") or "accept"
            -- Unknown capacity is not a promise that another quest can fit.
            if phase~="accept" or (number(context.free) and context.free>0) then
                local best
                for _,r in ipairs(q.phases[phase]) do
                    local s=r.step
                    local saved=context.progress and context.progress(r.guideId) or {}
                    saved=saved or {}
                    local key=s.id or r.index
                    if (st.active or (not (saved.skipped or {})[key] and not (saved.completed or {})[key]))
                        and (st.active or (allowedZones(context.zones,r.zone) and not s.optional and gates(s,state,level,saved.completed or {})
                            and number(s.questLevel or s.level) and (s.questLevel or s.level)>=level-4 and (s.questLevel or s.level)<=level)) then
                        local d=point(s) and context.distance and number(context.distance(s)) or nil
                        local row={questId=id,guideId=r.guideId,index=r.index,zone=r.zone,step=s,
                            phase=phase,distance=d,priority=phase=="turnin" and 1 or phase=="objective" and 2 or 3}
                        if context.nearbyPickups and phase=="accept" and d and d<=80 then row.priority=1.5 end
                        if context.currentMap and s.mapId==context.currentMap then row.localMap=true end
                        if not best or less(row,best) then best=row end
                    end
                end
                -- Some source guides omit the work phase. An accepted quest with
                -- an incomplete live log is still actionable; never use its pickup as a destination.
                if not best and context.liveFallback and phase=="objective" then
                    local r=q.phases.accept[1] or q.phases.turnin[1]
                    if r then
                        local name=r.step.questName or tostring(r.step.title or id):gsub("^Pick up:%s*",""):gsub("^Complete:%s*","")
                        best={questId=id,guideId=r.guideId,index=r.index,zone=r.zone,phase="objective",priority=2,
                            step={questId=id,action="objective",title="Work on: "..name,questName=name,
                                text="Complete the remaining requirements in your quest log.",useLiveInstructions=true,
                                liveLocationOnly=true,zone=r.zone,level=r.step.level}}
                    end
                end
                if best then rows[#rows+1]=best end
            end
        end
    end
    table.sort(rows,less)
    local groups={}
    local free=number(context.free) or 0
    for _,r in ipairs(rows) do
        if r.phase~="accept" or free>0 then
            if r.phase=="accept" then free=free-1 end
            result.candidates=result.candidates+1
            local s=r.step
            -- Group only matching explicit endpoints; never merge nearby but different NPCs.
            local key
            if r.phase~="objective" and point(s) and type(s.hub)=="string" and s.hub~="" then
                key=string.format("%s:%d:%.4f:%.4f:%s",r.phase,s.mapId,s.x,s.y,s.hub)
            end
            local stop=key and groups[key]
            if not stop then
                stop={zone=r.zone,phase=r.phase,distance=r.distance,rows={}}
                result.stops[#result.stops+1]=stop
                if key then groups[key]=stop end
            end
            stop.rows[#stop.rows+1]=r
        end
    end
    return result
end

function Planner:LivePlan(zones)
    local guides,routes=ns.Modules.Guides,ns.Modules.SmartRoutes
    local nav,space,audit=ns.Modules.Navigator,ns.Modules.QuestLogSpace,ns.Modules.QuestAudit
    if not guides or not routes or not ns.char then return nil,"Log into a character first." end
    local faction=type(UnitFactionGroup)=="function" and UnitFactionGroup("player")
    local level=type(UnitLevel)=="function" and UnitLevel("player")
    local status=space and space:Status() or {}
    local index=self:Index(routes:ListGuides(nil,true),function(id) return guides:GetSteps(id) end,faction,nil)
    return self:Plan(index,{
        level=level, free=status.known and status.free or nil,
        ignored=self:Settings().ignored,zones=zones,liveFallback=true,nearbyPickups=true,
        currentMap=C_Map and type(C_Map.GetBestMapForUnit)=="function" and C_Map.GetBestMapForUnit("player") or nil,
        state=function(id) return routes:QuestState(id) end,
        distance=nav and function(s) return nav:DistanceForStep(s) end,
        mismatched=audit and function(id) return audit:IsMismatched(id) end,
        progress=function(id) return (ns.char.guideProgress or {})[id] end,
    })
end


local ID="wayforth-adventure"
Planner.id=ID
local guide={id=ID,title="Leveling Route (1-60)",zone="Adaptive leveling",levelMin=1,levelMax=60,
    adaptive=true,steps={{id="adventure-start",action="manual",title="Start your leveling route",
    text="Select this guide to begin adaptive quest routing. Existing authored guides remain available."}}}
function Planner:Settings()
    if not ns.char then return {ignored={}} end
    if type(ns.char.adventure)~="table" then ns.char.adventure={} end
    local cfg=ns.char.adventure
    if type(cfg.ignored)~="table" then cfg.ignored={} end
    if type(cfg.zones)~="table" then cfg.zones=nil end
    return cfg
end
function Planner:IsActive(id)
    return (id or (ns.char and ns.char.activeGuide))==ID
end
local function currentLevel()
    return type(UnitLevel)=="function" and number(UnitLevel("player"))
end
local function clone(s)
    local row={}
    for k,v in pairs(s) do row[k]=v end
    return row
end
local function actionId(row)
    return "adventure-"..row.questId.."-"..row.phase
end
local function valid(s,st)
    if st.turnedIn then return false end
    if s.action=="accept" then return not st.active end
    if s.action=="objective" then return st.active and not st.ready end
    if s.action=="turnin" then return st.active and st.ready end
    return false
end
function Planner:Register()
    local guides=ns.Modules.Guides
    if guides and guides.RegisterAdaptive then guides:RegisterAdaptive(guide) end
end
-- Show the rolling itinerary beneath the current live stop. Future phases
-- are display-only; they never enter the actionable guide or navigation queue.
function Planner:BuildUpcoming(plan, currentRows)
    local entries,seen,quests={}, {}, {}
    local function add(row, phase, future)
        if #entries>=24 then return end
        local key=tostring(row.questId)..":"..phase
        if seen[key] then return end
        seen[key]=true
        local s=row.step or {}
        local title=s.questName or tostring(s.title or row.questId):gsub("^Pick up:%s*",""):gsub("^Work on:%s*",""):gsub("^Complete:%s*",""):gsub("^Turn in:%s*","")
        local prefix=phase=="accept" and "Accept " or phase=="objective" and "Work on " or "Turn in "
        entries[#entries+1]={index=0,order=#entries+1,label=prefix..title,
            detail=(future and "After previous action | " or "")..tostring(s.zone or row.zone or "")..(s.hub and " | "..s.hub or ""),
            questId=row.questId,phase=phase}
    end
    local function remember(row)
        if not quests[row.questId] then quests[row.questId]=row end
    end
    local function follow(row,phase)
        local q=plan.questIndex and plan.questIndex[row.questId]
        local list=q and q.phases[phase] or {}
        local best
        for _,candidate in ipairs(list) do
            if not best then best=candidate end
            if candidate.guideId==row.guideId then best=candidate;break end
        end
        if best then add({questId=row.questId,step=best.step,zone=best.zone},phase,true)
        elseif phase=="objective" and row.phase=="accept" then
            -- Some catalog quests omit a work phase. Show the conditional
            -- log check, never assume an objective coordinate or completion.
            add({questId=row.questId,step={questName=row.step.questName or row.step.title,zone=row.zone}},phase,true)
        end
    end
    for _,r in ipairs(currentRows or {}) do
        seen[tostring(r.questId)..":"..r.phase]=true
        remember(r)
    end
    -- Finish the currently displayed NPC pickup round before field work.
    for _,r in ipairs(currentRows or {}) do if r.phase=="accept" then follow(r,"objective") end end
    for _,r in ipairs(currentRows or {}) do if r.phase=="accept" or r.phase=="objective" then follow(r,"turnin") end end
    for _,stop in ipairs(plan.stops or {}) do
        for _,r in ipairs(stop.rows or {}) do
            add(r,r.phase,false)
            if not quests[r.questId] then
                remember(r)
                if r.phase=="accept" then follow(r,"objective") end
                if r.phase=="accept" or r.phase=="objective" then follow(r,"turnin") end
            end
        end
    end
    self.upcoming=entries
    self.routePlan=plan
    return entries
end
function Planner:Upcoming()
    return self.upcoming or {}
end
function Planner:ParallelObjectives(current)
    local result={}
    if not current or current.action~="objective" or not point(current) then return result end
    local routes=ns.Modules.SmartRoutes
    for _,stop in ipairs(self.routePlan and self.routePlan.stops or {}) do
        for _,r in ipairs(stop.rows or {}) do
            local s=r.step
            if r.phase=="objective" and r.questId~=current.questId and point(s) and s.mapId==current.mapId
                and (s.x-current.x)^2+(s.y-current.y)^2<=4 then
                local st=routes:QuestState(r.questId)
                if st.active and not st.ready and not st.turnedIn then result[#result+1]=s end
            end
        end
    end
    return result
end
function Planner:Install(rows)
    local cfg=self:Settings()
    local nextSteps={}
    for _,r in ipairs(rows or {}) do
        local s=clone(r.step)
        s.id=actionId(r)
        s.adventureSourceGuide=r.guideId
        s.adventureSourceIndex=r.index
        s.visit,s.concurrentQuestIds,s.condition=nil,nil,nil
        if s.action=="objective" then s.useLiveInstructions=true end
        s.optional=nil
        s.zone=s.zone or r.zone
        if s.action=="accept" then
            if not s.adventureInstructions then s.text=(s.text or "Accept this quest.").." Confirm the quest is offered before accepting."; s.adventureInstructions=true end
        end
        nextSteps[#nextSteps+1]=s
    end
    if #nextSteps>1 and nextSteps[1].action~="objective" then
        local visit={id="adventure-hub-"..nextSteps[1].id,title="Quest giver visit: "..tostring(nextSteps[1].hub or nextSteps[1].zone or "current stop")}
        for _,s in ipairs(nextSteps) do s.visit=visit end
    end
    if #nextSteps==0 then
        local level=currentLevel()
        nextSteps[1]={id="adventure-wait",action="manual",title=level and level>=60 and "Level 60 reached" or "No eligible quest stop",
            text=level and level>=60 and "Congratulations! Choose another WayForth guide whenever you are ready."
                or "Finish quests in your log, gain a level, or choose more zones. Open Leveling Route in the Guide Library to include all main zones. No quest or waypoint has been invented."}
    end
    guide.steps=nextSteps
    cfg.stop=rows and #rows>0 and nextSteps[1].id or nil
    self.availabilityNotice=nil
    local store=ns.char.guideProgress
    store[ID]=store[ID] or {completed={},skipped={}}
    local saved=store[ID]
    saved.current=1
    saved.currentStepId=nextSteps[1].id
    saved.completed={}
    saved.skipped={}
    saved.awaitingQuestMatch=false
    saved.routeMode="recommended"
    ns:Call("Navigator","ResetTarget")
    return true
end

-- Rebuild only when a real game event invalidates the current stop, or by explicit request.
-- Keep the remaining NPC pickups together while the player is at that hub.
function Planner:Update(force)
    if not ns.char or self.updating then return false end
    if not force and not self:IsActive() then return false end
    if not force and not self.dirty then return false end
    self.updating=true
    local ok,changed=pcall(function()
        local db=ns.Modules.Database
        if not force and db and (db:Get("guidePaused")==true or db:Get("autoAdvance")==false) then return false end
        self.dirty=false
        local guides=ns.Modules.Guides
        if guides and guides.RefreshCompletionHistory then guides:RefreshCompletionHistory() end
        local cfg=self:Settings()
        local routes=ns.Modules.SmartRoutes
        local space=ns.Modules.QuestLogSpace
        local status=space and space:Status() or {}
        local level=currentLevel()
        local remaining,free={},status.known and status.free or 0
        if not force and level and level<60 then
            for _,s in ipairs(guide.steps) do
                if s.questId and not cfg.ignored[s.questId] and valid(s,routes:QuestState(s.questId))
                    and (s.action~="accept" or (free>0 and not routes:BlockedReason(s,guide.steps))) then
                    if s.action=="accept" then free=free-1 end
                    remaining[#remaining+1]={step=s,questId=s.questId,phase=s.action,guideId=s.adventureSourceGuide,
                        index=s.adventureSourceIndex,zone=s.zone}
                end
            end
            if #remaining==#guide.steps then return false end
            if #remaining>0 then
                local plan=self:LivePlan(cfg.zones)
                if plan then self:BuildUpcoming(plan,remaining) end
                return self:Install(remaining)
            end
        end
        local plan,err=self:LivePlan(cfg.zones)
        if not plan then error(err or "No route available") end
        -- Keep a single actionable stop plus the ordered upcoming itinerary.
        local rows=plan.stops[1] and plan.stops[1].rows or {}
        self:BuildUpcoming(plan,rows)
        return self:Install(rows)
    end)
    self.updating=false
    if not ok then
        self.dirty=true
        if ns.Modules.Diagnostics then ns.Modules.Diagnostics:Error("AdventurePlanner",changed) end
        return false
    end
    return changed
end
function Planner:OnEvent()
    if self:IsActive() then self.dirty=true end
end
function Planner:Prepare()
    self:Register()
    if self:IsActive() then self:Update(true) end
end
function Planner:Start(msg)
    if not ns.char then ns:Print("Log into a character first.");return false end
    local cfg=self:Settings()
    msg=tostring(msg or ""):match("^%s*(.-)%s*$")
    if msg=="reset" then cfg.ignored={};cfg.lastSkipped=nil
    elseif msg=="all" then cfg.zones=nil
    elseif msg~="" then
        local zones,requested={},{}
        for z in msg:gmatch("[^,]+") do requested[z:match("^%s*(.-)%s*$"):lower()]=true end
        for _,g in ipairs(ns.starterGuides or {}) do
            if g.zone and requested[g.zone:lower()] then zones[g.zone]=true;requested[g.zone:lower()]=nil end
        end
        if next(requested) or not next(zones) then
            ns:Print("Unknown zone. Choose zones in the Guide Library.")
            return false
        end
        cfg.zones=zones
    end
    local guides=ns.Modules.Guides
    if not guides:SetActive(ID) then return false end
    ns:Call("Tracker","Show")
    ns:Call("Navigator","Refresh")
    return true
end
function Planner:Skip(index)
    local s=index and guide.steps[index] or ns.Modules.Guides:CurrentStep(ID)
    if not s or not s.questId then return false end
    local cfg=self:Settings()
    cfg.ignored[s.questId]=true
    cfg.lastSkipped=s.questId
    return self:Update(true)
end
function Planner:UndoSkip()
    local cfg=self:Settings()
    if not cfg.lastSkipped then return false end
    cfg.ignored[cfg.lastSkipped]=nil
    cfg.lastSkipped=nil
    return self:Update(true)
end
function Planner:Zones()
    local faction=type(UnitFactionGroup)=="function" and UnitFactionGroup("player")
    local zones,seen={},{}
    for _,g in ipairs(ns.starterGuides or {}) do
        if g.faction==faction and g.zone and not g.isDungeon and not g.isProfession
            and not g.isOptional and not g.generatedChapter and not g.factionProgression and not g.allianceProgression
            and not tostring(g.id):find("^zephras%-") then
            local z=seen[g.zone]
            if not z then
                z={name=g.zone,level=g.levelMin or 1,maxLevel=g.levelMax}
                zones[#zones+1]=z;seen[g.zone]=z
            else
                z.level=math.min(z.level,g.levelMin or z.level)
                if type(g.levelMax)=="number" then z.maxLevel=math.max(z.maxLevel or g.levelMax,g.levelMax) end
            end
        end
    end
    table.sort(zones,function(a,b) if a.level==b.level then return a.name<b.name end return a.level<b.level end)
    return zones
end
function Planner:ApplyZones(zones)
    local copy, count={},0
    for _,z in ipairs(self:Zones()) do
        if zones==nil or zones[z.name] then copy[z.name]=true;count=count+1 end
    end
    if count==0 then ns:Print("Select at least one zone.");return false end
    local cfg=self:Settings()
    cfg.zones=zones and copy or nil
    return self:Start("")
end
function Planner:Next()
    -- Next is not a substitute for actual quest state. Use explicit Skip if needed.
    self.dirty=true
    if not self:Update(false) then
        local db=ns.Modules.Database
        if db and (db:Get("guidePaused")==true or db:Get("autoAdvance")==false) then
            self:Update(true)
        else ns:Print("Finish the current action or use Skip. Quest completion is verified by the game.") end
    end
end
Planner:Register()

local function api(fn,...)
    if type(fn)~="function" then return nil end
    local ok,a=pcall(fn,...)
    if ok then return a end
end
function Planner:SampleXP(reset)
    local level,xp,maxXP=number(api(UnitLevel,"player")),number(api(UnitXP,"player")),number(api(UnitXPMax,"player"))
    local now=number(api(GetTime))
    if not level or not xp or not maxXP or maxXP==0 or not now then return end
    if not self.pace or reset then self.pace={start=now,earned=0,level=level,xp=xp,maxXP=maxXP};return end
    local p=self.pace
    local gain=0
    if level==p.level then gain=math.max(0,xp-p.xp)
    elseif level==p.level+1 then gain=math.max(0,p.maxXP-p.xp)+xp end
    p.earned=p.earned+gain
    p.level,p.xp,p.maxXP=level,xp,maxXP
end
function Planner:Pace()
    local p=self.pace
    local now=number(api(GetTime))
    if not p or not now or now-p.start<60 or p.earned<=0 or p.level>=60 then return nil end
    local rate=p.earned*3600/(now-p.start)
    return {xpHour=rate,minutes=math.max(0,p.maxXP-p.xp)*60/rate}
end
function Planner:PaceText()
    local p=self:Pace()
    if not p then return "Measuring XP/hour" end
    return string.format("%.1fk XP/h | ~%dm to next level",p.xpHour/1000,math.ceil(p.minutes))
end
-- Local observation of a live gossip list only. A missing API or unrelated NPC
-- is never evidence that a quest is unavailable. Do not auto-skip a quest.
function Planner:CheckGossip()
    if not self:IsActive() then return end
    local step=ns.Modules.Guides:CurrentStep()
    if not step or step.action~="accept" or not step.questId then return end
    local q=(ns.foreverDBQuests or {})[step.questId]
    local pickup=q and q.source=="forever" and q.pickup
    if not pickup or pickup.kind~="npc" or not number(pickup.id) then return end
    local guid=api(UnitGUID,"npc") or api(UnitGUID,"target")
    local npc=type(guid)=="string" and tonumber(guid:match("^Creature%-%d+%-%d+%-%d+%-%d+%-(%d+)%-"))
    if npc~=pickup.id then return end
    local offered=api(C_GossipInfo and C_GossipInfo.GetAvailableQuests)
    if type(offered)~="table" then return end
    for _,quest in ipairs(offered) do
        if quest.questID==step.questId then self.availabilityNotice=nil;return end
    end
    if ns.Modules.SmartRoutes:QuestState(step.questId).active then return end
    if self.availabilityNotice~=step.questId then
        self.availabilityNotice=step.questId
        ns:Print("This NPC is not currently offering "..(step.questName or step.title or "the quest")..". Check prerequisites or use Skip to continue. No quest was abandoned.")
    end
end
