-- WayForth original intelligent-routing foundation. Read-only, explicit preview.
-- Never creates quest completions, mutates the current guide, or infers travel time.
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
            and not g.generatedChapter and not g.factionProgression and not g.allianceProgression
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
function Planner:Preview(index, context)
    local result={stops={}, candidates=0, indexed=index.count}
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
        if (a.distance~=nil)~=(b.distance~=nil) then return a.distance~=nil end
        if a.distance and a.distance~=b.distance then return a.distance<b.distance end
        if a.questId~=b.questId then return a.questId<b.questId end
        if a.guideId~=b.guideId then return a.guideId<b.guideId end
        return a.index<b.index
    end
    for id,q in pairs(index.quests) do
        local st=state(id)
        if not st.turnedIn and not (context.mismatched and context.mismatched(id)) then
            local phase=st.active and (st.ready and "turnin" or "objective") or "accept"
            -- Unknown capacity is not a promise that another quest can fit.
            if phase~="accept" or (number(context.free) and context.free>0) then
                local best
                for _,r in ipairs(q.phases[phase]) do
                    local s=r.step
                    local saved=context.progress and context.progress(r.guideId) or {}
                    saved=saved or {}
                    local key=s.id or r.index
                    if not (saved.skipped or {})[key] and not (saved.completed or {})[key]
                        and (st.active or (not s.optional and gates(s,state,level,saved.completed or {})
                            and number(s.level) and s.level>=level-4 and s.level<=level+2)) then
                        local d=point(s) and context.distance and number(context.distance(s)) or nil
                        local row={questId=id,guideId=r.guideId,index=r.index,zone=r.zone,step=s,
                            phase=phase,distance=d,priority=phase=="turnin" and 1 or phase=="objective" and 2 or 3}
                        if not best or less(row,best) then best=row end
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

function Planner:LivePreview(zones)
    local guides,routes=ns.Modules.Guides,ns.Modules.SmartRoutes
    local nav,space,audit=ns.Modules.Navigator,ns.Modules.QuestLogSpace,ns.Modules.QuestAudit
    if not guides or not routes or not ns.char then return nil,"Log into a character first." end
    local faction=type(UnitFactionGroup)=="function" and UnitFactionGroup("player")
    local level=type(UnitLevel)=="function" and UnitLevel("player")
    local status=space and space:Status() or {}
    local index=self:Index(routes:ListGuides(nil,true),function(id) return guides:GetSteps(id) end,faction,zones)
    return self:Preview(index,{
        level=level, free=status.known and status.free or nil,
        state=function(id) return routes:QuestState(id) end,
        distance=nav and function(s) return nav:DistanceForStep(s) end,
        mismatched=audit and function(id) return audit:IsMismatched(id) end,
        progress=function(id) return (ns.char.guideProgress or {})[id] end,
    })
end

-- Preview is explicit and on demand, so no background scanning or route churn.
function Planner:PrintPreview(msg)
    local zones
    msg=tostring(msg or ""):match("^%s*(.-)%s*$")
    if msg~="" and msg~="all" then
        zones={}
        local requested={}
        for zone in msg:gmatch("[^,]+") do requested[zone:match("^%s*(.-)%s*$"):lower()]=true end
        for _,g in ipairs(ns.starterGuides or {}) do
            if g.zone and requested[g.zone:lower()] then zones[g.zone]=true end
        end
        if not next(zones) then ns:Print("Unknown zone. Use /wfplan or /wfplan Westfall, Redridge Mountains.");return end
    end
    local result,err=self:LivePreview(zones)
    if not result then ns:Print(err);return end
    ns:Print("Route preview (experimental): "..result.indexed.." indexed quests, "..result.candidates.." current candidate actions.")
    for i,stop in ipairs(result.stops) do
        if i>8 then break end
        local names={}
        for j,r in ipairs(stop.rows) do
            if j<=5 then names[#names+1]=r.step.title or tostring(r.questId) end
        end
        if #stop.rows>5 then names[#names+1]="+"..(#stop.rows-5).." more" end
        local distance=stop.distance and string.format(" (%.0f yd straight-line)",stop.distance) or " (distance unknown)"
        ns:Print(i..". "..stop.zone..distance..": "..table.concat(names,"; "))
    end
    ns:Print("Pickups require NPC confirmation. This preview does not switch guides, estimate XP/time, or change quest progress.")
end
if type(SlashCmdList)=="table" then
    SLASH_WAYFORTHADVENTUREPLAN1="/wfplan"
    SlashCmdList.WAYFORTHADVENTUREPLAN=function(msg)
        local ok,err=pcall(Planner.PrintPreview,Planner,msg)
        if not ok then
            if ns.Modules.Diagnostics then ns.Modules.Diagnostics:Error("AdventurePlanner",err) end
            ns:Print("Route preview unavailable; existing guide unchanged.")
        end
    end
end
