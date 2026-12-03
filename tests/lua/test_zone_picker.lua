local ns={Modules={}}
function ns:RegisterModule(k,m) self.Modules[k]=m end
assert(loadfile("shared/ui/ZonePicker.lua"))("WayForth",ns)
local p=ns.Modules.ZonePicker
for _,size in ipairs({{500,462},{670,522},{790,650},{1000,790}}) do
    local l=p:Layout(size[1],size[2],34,99)
    local bottom=l.top+(l.rows-1)*(l.cellH+l.gap)+l.cellH
    assert(bottom<=l.pager and l.pager+27<=l.footer and l.footer+33<=size[2])
    assert(l.page==l.pages and l.first<=34)
    assert(8+l.columns*l.cellW+(l.columns-1)*l.gap<=size[1]-8)
end
assert(p:Count({{name="A"},{name="B"}},{A=true})==1)
assert(p:Band({level=10,maxLevel=20})=="Levels 10–20")
assert(p:Band({level=10})=="Level 10+")
assert(p:Artwork({name="Dun Morogh"})~=p:Artwork({name="Teldrassil"}))
print("ZonePicker: responsive cards, pagination, selection and level metadata passed")
