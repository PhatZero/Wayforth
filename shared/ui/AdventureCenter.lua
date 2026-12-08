-- Original WayForth compact adventure center. Existing tracker chrome is unchanged.
local _,ns=...
local Center={}
ns:RegisterModule("AdventureCenter",Center)
local theme=ns.Modules.Theme
-- All quest routes use the same center; crafting retains its own workspace.
function Center:Supports(guide)
    return guide~=nil and not guide.isProfession
end
local function read(fn,...)
    if type(fn)~="function" then return nil end
    local ok,a,b,c,d,e,f,g,h=pcall(fn,...)
    if ok then return a,b,c,d,e,f,g,h end
end
local function public(v)
    if type(issecretvalue)=="function" then
        local ok,secret=pcall(issecretvalue,v)
        if not ok or secret then return nil end
    end
    return v
end
local function num(v)
    v=public(v)
    if type(v)=="number" and v==v and v>=0 and v<math.huge then return v end
end
local function str(v)
    v=public(v)
    if type(v)=="string" and v~="" then return v end
end
local function name(s)
    return str(s.questName) or tostring(s.title or "Quest"):gsub("^Pick up:%s*",""):gsub("^Collect:%s*",""):gsub("^Work on:%s*",""):gsub("^Complete:%s*",""):gsub("^Turn in:%s*","")
end
function Center:Log()
    local api=C_QuestLog or {}
    local count=num(read(api.GetNumQuestLogEntries)) or num(read(GetNumQuestLogEntries))
    if not count then return nil end
    local log,seen={},{}
    for i=1,math.min(count,500) do
        local info=public(read(api.GetInfo,i)) or public(read(api.GetQuestLogInfo,i))
        if type(info)~="table" then
            local title,_,_,header,_,_,_,id=read(GetQuestLogTitle,i)
            info={title=title,isHeader=header,questID=id}
        end
        local id=num(info.questID)
        local header,hidden=public(info.isHeader),public(info.isHidden)
        if id and id>0 and not seen[id] and header~=true and header~=1 and hidden~=true and hidden~=1 then
            seen[id]=true
            log[#log+1]={id=id,title=str(info.title) or "Quest "..id}
        end
    end
    return log
end
-- The model is independently testable and never changes a quest, cursor, or pin.
function Center:Model(args)
    local rows,routeIDs,seen,shownPhases={}, {}, {}, {}
    local current=args.current or {}
    local steps=args.steps or {}
    local upcoming=args.upcoming or {}
    local active=args.active or {}
    local snapshot=args.snapshot or function() end
    local function add(kind,title,detail,index,done,action)
        rows[#rows+1]={kind=kind,title=title,detail=detail,index=index,done=done,action=action}
    end
    local function quest(s,i)
        local id=s.questId
        if id then routeIDs[id]=true end
        local snap=id and snapshot(id)
        local phase=s.action
        if id then shownPhases[tostring(id)..":"..tostring(phase)]=true end
        local saved=args.saved or {}
        local key=s.id or i
        local skipped=key and saved.skipped and saved.skipped[key]
        local done=(key and saved.completed and saved.completed[key]) or (snap and (snap.state=="turnedIn" or phase=="accept" and snap.active or phase=="objective" and snap.ready))
        if skipped then add("detail","Skipped: "..name(s));return end
        local prefix=phase=="accept" and "Accept " or phase=="turnin" and "Turn in " or phase=="objective" and "Complete " or ""
        add(phase or "manual",prefix..name(s),nil,i,done)
        if i==args.index and args.checkpoint then add("detail",args.checkpoint.display or args.checkpoint.text or "Follow the checkpoint instructions.",nil,nil,args.checkpoint.finished) end
        if snap and snap.active and phase=="objective" then
            for _,r in ipairs(snap.rows or {}) do
                if not r.heading then add("objective",r.display or r.text or "Objective",nil,nil,r.finished) end
            end
            if snap.failed then add("notice","Quest failed",snap.status)
            elseif #(snap.rows or {})==0 and not snap.ready then add("detail",str(s.text) or snap.status or "Check the quest log.") end
        elseif phase=="objective" and str(s.text) then
            add("detail",s.text)
        elseif phase=="manual" or not id or (not args.adaptive and (phase=="accept" or phase=="turnin")) then
            if str(s.text) and s.text~=s.title then add("detail",s.text) end
        end
    end
    local zone=args.zone or current.zone or "Leveling Route"
    add("heading",zone..(args.band and "  |  "..args.band or ""))
    if args.routeEnded then
        add("notice","End of route","The last step is already complete. Choose the next chapter if available, or review remaining work.")
    elseif args.travel then
        add("travel",args.travel.text or "Follow travel instructions")
    elseif args.crossZone then
        add("travel","Travel to "..zone,"Use the in-game map and available transport.")
    end
    if args.blocked then add("notice",args.blocked) end
    if args.routeEnded then
        -- No completed NPC visit, quest instruction or travel target.
    elseif args.recovery then
        add("notice","Quest chain needs review",args.recovery)
    else
    if (current.action=="accept" or current.action=="turnin") and str(current.hub) then
        add("talk","Talk to "..current.hub)
    end
    local first=args.index or 1
    if current.visit then
        while first>1 and steps[first-1].visit and steps[first-1].visit.id==current.visit.id do first=first-1 end
        for i=first,#steps do
            local s=steps[i]
            if not s.visit or s.visit.id~=current.visit.id then break end
            quest(s,i);seen[i]=true
        end
    else quest(current,args.index or 1);seen[args.index or 1]=true end
    -- Add other truly active objectives at the same location if supplied by the planner.
    for _,s in ipairs(args.parallel or {}) do
        if s.questId and not routeIDs[s.questId] then quest(s,nil) end
    end
    for _,r in ipairs(args.concurrent or {}) do
        if r.questId then routeIDs[r.questId]=true end
        add("objective",r.display or r.text or "Objective",nil,nil,r.finished)
    end
    end -- recovery hides unverified current quest actions
    local upcomingRows={}
    for id in pairs(args.routeIDs or {}) do routeIDs[id]=true end
    for _,entry in ipairs(upcoming) do
        if entry.questId then routeIDs[entry.questId]=true end
        if (not args.recovery or entry.action) and (not args.adaptive or not entry.questId or not shownPhases[tostring(entry.questId)..":"..tostring(entry.phase)])
            and (not entry.index or entry.index==0 or not seen[entry.index]) then
            upcomingRows[#upcomingRows+1]=entry
        end
    end
    local other={}
    for _,q in ipairs(active) do if not routeIDs[q.id] then other[#other+1]=q end end
    if #other>0 then
        add("log","Other quests ("..#other..")",nil,nil,nil,args.toggleOther)
        rows[#rows].expanded=args.otherExpanded~=false
        if args.otherExpanded~=false then
            for _,q in ipairs(other) do add("other",q.title) end
        end
    end
    if #upcomingRows>0 then
        add("heading","Up next")
        for _,entry in ipairs(upcomingRows) do
            add("future",entry.label,entry.detail,entry.index and entry.index>0 and entry.index or nil,nil,entry.action)
            if entry.phase=="objective" and entry.questId then
                local snap=snapshot(entry.questId)
                if snap and snap.active and not snap.ready then
                    for _,r in ipairs(snap.rows or {}) do
                        if not r.heading then add("objective",r.display or r.text or "Objective",nil,nil,r.finished) end
                    end
                end
            end
        end
    end
    if args.logUnknown then add("detail","Quest log details unavailable.") end
    return rows
end

-- Reuse the authored reader's already-filtered sequence, navigation actions,
-- prerequisite recovery, and exact stable step indices. No route mutation.
function Center:AuthoredUpcoming(entries,steps)
    local upcoming={}
    for _,entry in ipairs(entries or {}) do
        local s=entry.index and steps[entry.index]
        local copy={}
        for k,v in pairs(entry) do copy[k]=v end
        if s then
            copy.questId=s.questId;copy.phase=s.action
            copy.detail=s.hub or s.zone or copy.detail
            -- Keep the numbered gap notices and authored titles from the reader.
        end
        upcoming[#upcoming+1]=copy
        if #upcoming>=48 then break end
    end
    return upcoming
end
function Center:Collect(tracker)
    local guides=ns.Modules.Guides
    local planner=ns.Modules.AdventurePlanner
    local g=guides:GetGuide()
    if not self:Supports(g) then return {} end
    local s,index=tracker.displayStep,tracker.displayIndex
    if not s then s,index=guides:CurrentStep() end
    if not s then return {{kind="notice",title="Choose a guide from the Guide Library."}} end
    local steps=guides:GetSteps()
    local saved=guides:GetProgress() or {}
    local routeEnded=guides.IsRouteEnd and guides:IsRouteEnd() and (not tracker.displayStep or index==saved.current)
    local source=(g.adaptive and s.adventureSourceGuide and guides:GetGuide(s.adventureSourceGuide)) or g
    local low,high=source and source.levelMin,source and source.levelMax
    local band=low and high and ("Levels "..low.."-"..high) or nil
    local map=num(read(C_Map and C_Map.GetBestMapForUnit,"player"))
    local travel=ns.Modules.Travel
    local progress=ns.Modules.QuestProgress
    local cache={}
    local function snapshot(id)
        if cache[id]==nil then cache[id]=progress and progress:Get(id) or false end
        return cache[id]
    end
    local log=self:Log()
    local routes=ns.Modules.SmartRoutes
    local blocked=routes and routes.BlockedReason and routes:BlockedReason(s,steps)
    if not blocked and guides.ConditionReason then blocked=guides:ConditionReason(s,g.id) end
    local recovery=saved.awaitingQuestMatch and (saved.recoveryReason or "Resolve the missing prerequisite, then use Sync.")
    local leg=not recovery and travel and travel:Current(s)
    if leg and travel.CheckpointInstruction and (leg.kind=="flightPath" or leg.kind=="fly" or leg.kind=="bindHearth" or leg.kind=="hearth") then
        leg={text=(leg.text or "Travel").."\n"..travel:CheckpointInstruction(leg)}
    end
    local routeIDs={}
    if not g.adaptive then
        for _,step in ipairs(steps) do if step.questId then routeIDs[step.questId]=true end end
    end
    local upcoming=g.adaptive and planner and planner:Upcoming() or self:AuthoredUpcoming(tracker.upcomingEntries,steps)
    local parallel=g.adaptive and planner and planner:ParallelObjectives(s) or {}
    local concurrent=not g.adaptive and not recovery and not leg and guides.ConcurrentSnapshot and guides:ConcurrentSnapshot(index) or {}
    return self:Model({current=s,index=index,steps=steps,zone=s.zone or source.zone or g.title,band=band,
        travel=leg,crossZone=not recovery and not g.isDungeon and map and type(s.mapId)=="number" and map~=s.mapId,
        routeEnded=routeEnded,blocked=not routeEnded and blocked,upcoming=upcoming,active=log or {},logUnknown=log==nil,routeIDs=routeIDs,
        snapshot=snapshot,parallel=parallel,concurrent=concurrent,adaptive=g.adaptive,saved=saved,recovery=recovery,
        otherExpanded=self.otherExpanded==true,toggleOther=function() self.otherExpanded=not self.otherExpanded;self.layoutKey=nil;self:Render(tracker) end,
        checkpoint=not recovery and s.checkpoint and guides.Checkpoint and guides:Checkpoint(s)})
end

local function line(parent,text,size,color)
    local l=theme:Text(parent,text,size,color)
    l:SetWordWrap(true)
    return l
end
function Center:Make(tracker)
    if self.frame then return end
    local frame=CreateFrame("Frame",nil,tracker.frame)
    frame:SetPoint("TOPLEFT",tracker.frame,"TOPLEFT",9,-149)
    frame:SetPoint("BOTTOMRIGHT",tracker.frame,"BOTTOMRIGHT",-9,54)
    theme:Panel(frame,theme.panel)
    self.frame=frame
    local bar=CreateFrame("Frame",nil,frame)
    bar:SetPoint("TOPLEFT",frame,"TOPLEFT",6,-5)
    bar:SetPoint("TOPRIGHT",frame,"TOPRIGHT",-6,-5)
    bar:SetHeight(29)
    self.itemAnchor=bar
    local caption=line(bar,"Route overview",11,theme.muted)
    self.caption=caption
    caption:SetPoint("LEFT",bar,"LEFT",3,0)
    self.pin=theme:Button(bar,75,24,"MAP PIN",function()
        local guides=ns.Modules.Guides
        local nav=ns.Modules.Navigator
        local ok,message=guides:PinCurrent(nav.overrideIndex)
        if message then ns:Print(message) end
        if ok then nav:ShowMapPin() end
    end,"quiet")
    self.pin:SetPoint("RIGHT",bar,"RIGHT",-3,0)
    local footer=CreateFrame("Frame",nil,frame)
    footer:SetPoint("BOTTOMLEFT",frame,"BOTTOMLEFT",8,6)
    footer:SetPoint("BOTTOMRIGHT",frame,"BOTTOMRIGHT",-8,6)
    footer:SetHeight(34)
    self.stats=line(footer,"",10,theme.muted)
    self.stats:SetPoint("TOPLEFT",footer,"TOPLEFT",0,0)
    self.stats:SetPoint("TOPRIGHT",footer,"TOPRIGHT",0,0)
    local bg=footer:CreateTexture(nil,"BACKGROUND")
    bg:SetPoint("BOTTOMLEFT",footer,"BOTTOMLEFT",0,3)
    bg:SetPoint("BOTTOMRIGHT",footer,"BOTTOMRIGHT",0,3)
    bg:SetHeight(5);bg:SetColorTexture(.18,.26,.31,1)
    local fill=footer:CreateTexture(nil,"ARTWORK")
    fill:SetPoint("LEFT",bg,"LEFT",0,0);fill:SetHeight(5)
    fill:SetColorTexture(unpack(theme.gold))
    self.fill=fill
    local scroll=CreateFrame("ScrollFrame",nil,frame)
    scroll:SetPoint("TOPLEFT",bar,"BOTTOMLEFT",0,-3)
    scroll:SetPoint("BOTTOMRIGHT",footer,"TOPRIGHT",0,5)
    scroll:EnableMouse(true);scroll:EnableMouseWheel(true)
    local content=CreateFrame("Frame",nil,scroll)
    content:SetSize(1,1);scroll:SetScrollChild(content)
    self.scroll,self.content=scroll,content
    self.widgets={}
    local function wheel(_,delta)
        scroll:SetVerticalScroll(math.max(0,math.min(self.maxScroll or 0,scroll:GetVerticalScroll()-delta*44)))
    end
    scroll:SetScript("OnMouseWheel",wheel)
    self.wheel=wheel
    frame:Hide()
end
local colors={heading="teal",accept="gold",turnin="gold",objective="ivory",travel="teal",talk="teal",other="muted",future="muted",notice="gold",detail="muted",manual="ivory"}
-- Native artwork and checkbox states instead of text glyphs. The left icon
-- is semantic; the right checkbox is visual only and reflects live evidence.
local icons={
    accept="Interface\\GossipFrame\\AvailableQuestIcon",
    turnin="Interface\\GossipFrame\\ActiveQuestIcon",
    objective="Interface\\Icons\\INV_Misc_Book_09",
    travel="Interface\\Icons\\INV_Misc_Map_01",
    talk="Interface\\GossipFrame\\GossipGossipIcon",
    other="Interface\\Icons\\INV_Misc_Note_01",
    future="Interface\\Icons\\INV_Misc_Map_01",
    manual="Interface\\Icons\\INV_Misc_Book_09",
    notice="Interface\\GossipFrame\\AvailableQuestIcon",
    log="Interface\\Icons\\INV_Misc_Book_09",
}
function Center:DisplayTitle(row)
    local title=row.title or ""
    if row.kind=="objective" and not row.index then
        local body,count=title:match("^(.-)%s*%((%d+%s*/%s*%d+)%)%s*$")
        if not body then body,count=title:match("^(.-)%s+(%d+%s*/%s*%d+)%s*$") end
        if body and body~="" then return body,count:gsub("%s","") end
    end
    return title,nil
end
function Center:Widget(i,tracker)
    if self.widgets[i] then return self.widgets[i] end
    local button=CreateFrame("Button",nil,self.content)
    local bg=button:CreateTexture(nil,"BACKGROUND");bg:SetAllPoints(button)
    button.bg=bg
    local accent=button:CreateTexture(nil,"ARTWORK");accent:SetPoint("TOPLEFT",button,"TOPLEFT",0,0);accent:SetPoint("BOTTOMLEFT",button,"BOTTOMLEFT",0,0);accent:SetWidth(2);accent:SetColorTexture(unpack(theme.gold));accent:Hide();button.accent=accent
    local icon=button:CreateTexture(nil,"ARTWORK")
    icon:SetSize(15,15);icon:SetPoint("TOPLEFT",button,"TOPLEFT",8,-5);button.icon=icon
    local status=button:CreateTexture(nil,"ARTWORK")
    status:SetSize(18,18);status:SetPoint("TOPRIGHT",button,"TOPRIGHT",-7,-3)
    status:SetTexture("Interface\\Buttons\\UI-CheckBox-Up");button.status=status
    local check=button:CreateTexture(nil,"OVERLAY")
    check:SetAllPoints(status);check:SetTexture("Interface\\Buttons\\UI-CheckBox-Check");button.check=check
    local rule=button:CreateTexture(nil,"ARTWORK")
    rule:SetPoint("BOTTOMLEFT",button,"BOTTOMLEFT",8,0)
    rule:SetPoint("BOTTOMRIGHT",button,"BOTTOMRIGHT",-8,0)
    rule:SetHeight(1);rule:SetColorTexture(.25,.34,.40,.60);button.rule=rule
    button.count=line(button,"",11,theme.gold)
    button.count:SetPoint("TOPRIGHT",button,"TOPRIGHT",-9,-5)
    button.count:SetWidth(62)
    if button.count.SetJustifyH then button.count:SetJustifyH("RIGHT") end
    button.title=line(button,"",12,theme.ivory);button.title:SetPoint("TOPLEFT",button,"TOPLEFT",32,-5)
    button.detail=line(button,"",10,theme.muted);button.detail:SetPoint("TOPLEFT",button.title,"BOTTOMLEFT",0,-2)
    button:EnableMouseWheel(true);button:SetScript("OnMouseWheel",self.wheel)
    button:SetScript("OnClick",function(b)
        local row=b.row
        if row and row.action then row.action()
        elseif row and row.index and row.index>0 then
            ns:Call("Navigator","SetOverride",row.index,false)
            tracker:Refresh()
        end
    end)
    button:SetScript("OnEnter",function(b)
        if GameTooltip and b.row then
            GameTooltip:SetOwner(b,"ANCHOR_RIGHT");GameTooltip:SetText(b.row.title)
            if b.row.detail then GameTooltip:AddLine(b.row.detail,1,1,1,true) end
            GameTooltip:Show()
        end
    end)
    button:SetScript("OnLeave",function(b) if GameTooltip and GameTooltip:IsOwned(b) then GameTooltip:Hide() end end)
    self.widgets[i]=button
    return button
end
function Center:Stats()
    local p=ns.Modules.AdventurePlanner
    local level=num(read(UnitLevel,"player"))
    local xp,maxXP=num(read(UnitXP,"player")),num(read(UnitXPMax,"player"))
    local fraction=xp and maxXP and maxXP>0 and math.min(1,xp/maxXP) or 0
    local stats="Level "..tostring(level or "?").."  |  "..(maxXP and maxXP>0 and math.floor(fraction*100).."%" or "XP unavailable").." XP"
    if level and level>=60 then stats="Level 60  |  Level cap reached";fraction=1
    elseif p then stats=stats.."  |  "..p:PaceText() end
    return stats,fraction
end
function Center:Render(tracker)
    self:Make(tracker)
    if ns.char.trackerMinimized then self.frame:Hide();return end
    self.frame:Show()
    local guides=ns.Modules.Guides
    local g=guides and guides:GetGuide()
    self.caption:SetText(g and g.isDungeon and "Dungeon route" or "Route overview")
    local rows=self:Collect(tracker)
    local w=math.max(200,tracker.frame:GetWidth()-36)
    self.content:SetWidth(w)
    local signature=tostring(g and g.id)..":"..tostring(tracker.displayStep and tracker.displayStep.id)..":"..tostring(tracker.displayIndex)
    if signature~=self.signature then self.scroll:SetVerticalScroll(0);self.signature=signature end
    local parts={signature,tostring(w),tostring(self.scroll:GetHeight())}
    for _,row in ipairs(rows) do parts[#parts+1]=table.concat({row.kind,tostring(row.title),tostring(row.detail),tostring(row.index),tostring(row.done),tostring(row.expanded)},"\031") end
    local layoutKey=table.concat(parts,"\030")
    local stats,fraction=self:Stats()
    self.stats:SetText(stats)
    if tracker.progressBar and g and g.adaptive then tracker.progressBar:SetWidth(math.max(1,(tracker.frame:GetWidth()-83)*fraction)) end
    self.fill:SetWidth(math.max(1,(tracker.frame:GetWidth()-38)*fraction))
    if self.layoutKey==layoutKey then
        -- Refresh row callbacks after guide/zone option changes without relayout.
        for i,row in ipairs(rows) do if self.widgets[i] then self.widgets[i].row=row end end
        return
    end
    self.layoutKey=layoutKey
    local y=0
    for i,row in ipairs(rows) do
        local b=self:Widget(i,tracker);b.row=row
        local heading=row.kind=="heading"
        local selected=row.index and row.index==tracker.displayIndex
        local isLog=row.kind=="log"
        b:ClearAllPoints();b:SetPoint("TOPLEFT",self.content,"TOPLEFT",0,-y)
        b:SetWidth(w)
        local title,counter=self:DisplayTitle(row)
        local hasCheck=not counter and (row.kind=="accept" or row.kind=="turnin" or row.kind=="objective")
        local inset=(heading or row.kind=="detail") and 9 or (row.kind=="objective" and not row.index and 47 or 32)
        local reserved=counter and 76 or (hasCheck and 31 or (isLog and 76 or 12))
        local icon=icons[row.kind]
        if icon then
            b.icon:SetTexture(icon)
            b.icon:ClearAllPoints();b.icon:SetPoint("TOPLEFT",b,"TOPLEFT",inset-24,-5)
            b.icon:Show()
        else b.icon:Hide() end
        if hasCheck then b.status:Show() else b.status:Hide() end
        if hasCheck and row.done then b.check:Show() else b.check:Hide() end
        b.count:SetText(counter or (isLog and (row.expanded and "Hide" or "Show") or ""))
        if counter or isLog then b.count:Show() else b.count:Hide() end
        b.count:SetTextColor(unpack(row.done and theme.green or theme.muted))
        b.title:ClearAllPoints();b.title:SetPoint("TOPLEFT",b,"TOPLEFT",inset,-5)
        b.title:SetWidth(math.max(100,w-inset-reserved))
        b.title:SetText(title)
        b.title:SetTextColor(unpack(row.done and theme.green or (heading and theme.teal or theme[colors[row.kind] or "ivory"])))
        b.detail:SetWidth(math.max(100,w-inset-12));b.detail:SetText(row.detail or "")
        if heading or isLog then b.rule:Show() else b.rule:Hide() end
        if row.detail and row.detail~="" then b.detail:Show() else b.detail:Hide() end
        local h=math.max(heading and 27 or 24,(b.title:GetStringHeight() or 13)+9)
        if row.detail and row.detail~="" then h=h+(b.detail:GetStringHeight() or 10)+3 end
        b:SetHeight(h)
        if selected then b.bg:SetColorTexture(.11,.20,.27,1);b.accent:Show()
        elseif heading or isLog then b.bg:SetColorTexture(.08,.13,.19,1);b.accent:Hide()
        else b.bg:SetColorTexture(.05,.09,.14,i%2==0 and .58 or .20);b.accent:Hide() end
        b:Show();y=y+h+1
    end
    for i=#rows+1,#self.widgets do self.widgets[i]:Hide() end
    self.content:SetHeight(math.max(1,y))
    self.maxScroll=math.max(0,y-self.scroll:GetHeight())
    self.scroll:SetVerticalScroll(math.min(self.maxScroll,self.scroll:GetVerticalScroll()))
end
function Center:Hide()
    if self.frame then self.frame:Hide() end
end
