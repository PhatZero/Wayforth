-- Layout and presentation helpers for the native Leveling Route zone picker.
local _,ns=...
local Picker={}
ns:RegisterModule("ZonePicker",Picker)
function Picker:Layout(width,height,count,page)
    width=math.max(480,width or 640)
    height=math.max(390,height or 520)
    local columns=width>=900 and 3 or 2
    local top,footer=110,height-38
    local pager=footer-35
    local cellH,gap=49,7
    local rows=math.max(1,math.floor((pager-top+gap)/(cellH+gap)))
    local perPage=columns*rows
    local pages=math.max(1,math.ceil(count/perPage))
    page=math.max(1,math.min(pages,page or 1))
    return {columns=columns,top=top,footer=footer,pager=pager,cellH=cellH,gap=gap,
        cellW=math.floor((width-16-(columns-1)*gap)/columns),rows=rows,
        perPage=perPage,pages=pages,page=page,first=(page-1)*perPage+1}
end
function Picker:Band(z)
    local lo,hi=z.level,z.maxLevel
    if type(lo)~="number" then return "Level range unavailable" end
    if type(hi)=="number" and hi>lo then return "Levels "..lo.."–"..hi end
    return "Level "..lo.."+"
end
function Picker:Count(zones,choices)
    local n=0
    for _,z in ipairs(zones) do if choices[z.name] then n=n+1 end end
    return n
end
function Picker:Artwork(z)
    local n=z.name
    if n=="Dun Morogh" or n=="Winterspring" or n=="Alterac Mountains" then return "Interface\\Icons\\Spell_Frost_FrostBolt02" end
    if n=="Teldrassil" or n=="Elwynn Forest" or n=="Ashenvale" or n=="Feralas" or n=="Moonglade" or n=="Darkshore" then return "Interface\\Icons\\Spell_Nature_HealingTouch" end
    if n=="Tanaris" or n=="Silithus" or n=="Badlands" or n=="Desolace" or n=="Thousand Needles" then return "Interface\\Icons\\INV_Misc_Gem_Topaz_01" end
    if n=="Duskwood" or n=="Eastern Plaguelands" or n=="Western Plaguelands" or n=="Deadwind Pass" or n=="Tirisfal Glades" then return "Interface\\Icons\\Spell_Shadow_Twilight" end
    if n=="Wetlands" or n=="Dustwallow Marsh" or n=="Swamp of Sorrows" or n=="Stranglethorn Vale" or n=="Un'Goro Crater" then return "Interface\\Icons\\INV_Misc_Herb_03" end
    return "Interface\\Icons\\INV_Misc_Map_01"
end
