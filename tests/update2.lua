-- Run with lua tests/update2.lua from the repository root.
local f=assert(io.open("animecardzenith.lua","rb"))
local source=f:read("a") f:close()
local function block(first,last)
    local a=assert(source:find(first,1,true))
    local b=assert(source:find(last,a+#first,true))
    return source:sub(a,b-1)
end
local hidden=false
local clears={}
local manager={}
local env=setmetatable({manager=manager,RS={GetAttribute=function() return hidden end},
    player={GetAttribute=function() return "clears" end},
    HttpService={JSONDecode=function() return clears end}}, {__index=_G})
assert(load(block('manager.bossCatalog={','local themes='),'catalog and unlocks','t',env))()
local seen={}
for _,item in ipairs(manager.bossCatalog) do
    assert(not seen[item.Name],"duplicate boss") seen[item.Name]=true
end
assert(seen['King of Heroes'] and seen['Captain of the Force'] and seen['Tide Curse'])
assert(manager.bossTargetBlockReason('Wrathful Saiyan'),"secret initially locked")
clears.GalacticTyrant_Hard=true
assert(manager.bossTargetBlockReason('Wrathful Saiyan'),"requires native exact boss key")
clears['Galactic Tyrant_Normal']=true
assert(manager.bossTargetBlockReason('Wrathful Saiyan'),"normal clear insufficient")
clears['Galactic Tyrant_Death']=true
assert(not manager.bossTargetBlockReason('Wrathful Saiyan'),"higher clear unlocks secret")
hidden=true
assert(manager.bossTargetBlockReason('Wrathful Saiyan'),"hidden update overrides clear")
assert(not manager.bossTargetBlockReason('Galactic Tyrant'),"old content unaffected")

local left,claimed,active,giftOpen=1,false,true,false
local draws,claims=0,0
local task={spawn=function(fn) fn() end}
local ask=function(name,action)
    if name=='Omikuji' then
        if action=='draw' then draws=draws+1 left=left-1 return {Fortune='Good'} end
        return {Left=left}
    elseif name=='FestivalShop' then
        if action=='claimGift' then claims=claims+1 claimed=true end
        return {Claimed=claimed}
    end
    return {}
end
local requestSource=block('    local function request(action,automatic)','    actions(pane,{{"Draw Free Omikuji"')
local request=assert(load('local busy=false local nextCheck,nextDraw,nextGift=0,0,0 local info,gift={},{}\n'..requestSource..'\nreturn request',
    'free event requests','t',setmetatable({task=task,ask=ask,alive=true,feedback={},games={},
    available=function(method) if method=='giftOpen' then return giftOpen end return active end}, {__index=_G})))()
request('draw') assert(draws==1 and left==0,"one available free draw")
request('draw') assert(draws==1,"never draw with zero free draws")
left=1 active=false request('draw') assert(draws==1,"closed event never draws")
request('gift') assert(claims==0,"gift opening date enforced")
giftOpen=true request('gift') assert(claims==1,"claim free opened gift")
request('gift') assert(claims==1,"claimed gift never claimed again")
print('Update 2 catalog, secret unlocks and free event request guards: all checks passed')
local callbacks,buttons,starts={},{},{}
local function signal(k) return {Connect=function(_,f) callbacks[k]=f return {} end} end
local rs={GetAttribute=function(_,k) return ({RagnarokBoss="White Death",RagnarokBossEnds=1000})[k] end,
FindFirstChild=function(_,k) return {OnClientEvent=signal(k)} end,StartBattle={FireServer=function(_,n,a,d) starts[#starts+1]=n..d end}}
local env=setmetatable({RS=rs,playerGui={FindFirstChild=function() end},player={GetAttribute=function() end},manager={fishing={}},boss={},workspace={GetServerTimeNow=function() return 10 end},ragnarok={BOSSES={["White Death"]={Minis={"Storm God","Golden Axe"}}}},gui={Destroying=signal("exit")},panelRow=function() end,actions=function() end,button=function(_,title) return {Activated=signal(title)} end,UDim2={new=function() end},report={},table=setmetatable({find=function(t,n) for i,v in ipairs(t) do if v==n then return i end end end},{__index=table})},{__index=_G})
local harness="local auto,travel,active=false,false,nil\n"..block("    local tier,mode=","    function manager.update2Step()")
local step=assert(load(harness..[[
visit=function(n) active={name=n,phase="opening",deadline=os.clock()+8} end
return fightStep
]],"Ragnarok","t",env))()
local function sync(n) callbacks.FightUISync({Type="ragnarok",Name=n}) end
step() sync("Storm God") assert(#starts==0)
callbacks["Auto Fight OFF"]() step() sync("White Death") assert(#starts==0)
sync("Storm God") sync("Storm God") assert(#starts==1 and starts[1]=="Storm GodEasy")
callbacks.NPCCooldown("Storm God",120)
callbacks.BattleUpdate({NPCName="Storm God",Phase="ended",Winner="player"})
step() sync("Golden Axe") assert(starts[2]=="Golden AxeEasy")
callbacks["Auto Fight OFF"]() step() sync("White Death") assert(#starts==2)
print("Ragnarok scheduling checks passed")
