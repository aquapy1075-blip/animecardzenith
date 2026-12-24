-- Run with lua tests/fishing_rarities.lua from the repository root.
local file=assert(io.open("animecardzenith.lua","rb"))
local source=file:read("a") file:close()
local function block(first,last)
    local a=assert(source:find(first,1,true))
    local b=assert(source:find(last,a+#first,true))
    return source:sub(a,b-1)
end
local manager={}
assert(load(block('manager.fishingRarities=', 'manager.fishing={'),"rarity settings","t",setmetatable({manager=manager},{__index=_G})))()
local normalize=manager.normalizeFishingRarities
assert(normalize(nil).Mythic and normalize(nil).Exotic,"legacy profile defaults")
assert(next(normalize({}))==nil,"explicit empty selection survives")
assert(normalize({"Epic","Mythic"}).Epic and normalize({"Epic","Mythic"}).Mythic,"multi-select array")
assert(normalize({Exotic=true,Common=false,Invalid=true}).Exotic,"map import")
assert(normalize({Invalid=true}).Invalid==nil,"unknown rarity rejected")
assert(normalize(normalize({"Rare","Legendary"})).Legendary,"profile round trip")
local options={keepFish=true,keepRarities=normalize(nil)}
local state={Upgrades={},Tank={}}
local pending={fish={Rarity="Mythic"},size=100}
local env=setmetatable({options=options,state=state,typeof=type,
    data={upgrade=function() return 2 end,FISH={old={}},buffText=function(_,size) return "+"..size.." DMG" end},
    getconnections=function() return {{Function=function() end}} end,
    debug={getupvalues=function() return {pending} end},
},{__index=_G})
local decide=assert(load(block('    local function buffScore(', '    local function buttonLabel(')..'\nreturn shouldKeepPopup',"keep decision","t",env))()
local popup={GetDescendants=function() return {} end}
local function keeps() return decide(popup,{Activated=true}) end
assert(keeps(),"selected Mythic can occupy an empty slot")
pending.fish.Rarity="Exotic" assert(keeps(),"selected Exotic")
pending.fish.Rarity="Common" pending.size=999999 assert(not keeps(),"unselected high buff rejected with empty slots")
options.keepRarities=normalize({"Common","Epic"}) assert(keeps(),"custom selected rarity")
pending.fish.Rarity="Mythic" assert(not keeps(),"custom selection replaces defaults")
options.keepRarities={} assert(not keeps(),"select none releases all")
options.keepRarities=normalize(nil) pending.size=100
state.Tank={['1']={Id="old",Size=150},['2']={Id="old",Size=200}}
assert(not keeps(),"selected weaker buff is still released")
pending.size=250 assert(keeps(),"selected better buff is kept")
pending.fish.Rarity="Rare" assert(not keeps(),"unselected better buff cannot trigger swap")
pending.fish.Rarity=nil assert(not keeps(),"unknown catch rarity fails closed")
pending.fish.Rarity="Mythic" options.keepFish=false assert(not keeps(),"Auto Keep OFF releases all")
print("Fishing rarity filters: all checks passed")
