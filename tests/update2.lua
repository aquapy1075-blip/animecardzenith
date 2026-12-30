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
local secretMaps={}
local seen={}
for _,item in ipairs(manager.bossCatalog) do
    assert((item.Kind=="Secret Bosses") == (item.Requires~=nil))
    if item.Requires then
        assert(not secretMaps[item.Map])
        secretMaps[item.Map]=true
    end
    assert(not seen[item.Name],"duplicate boss") seen[item.Name]=true
end
local count=0 for _ in pairs(secretMaps) do count=count+1 end
assert(count==7)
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
do
    local choose=assert(load("return function(self,io,now)\n"..block("        local function available(name)","        self.active={name=pick,").."return pick end"))()
    local state={names={"mini","main","secret"},cursor=1,priority="mini",config={},retryAt={},resultGrace={},
        remaining=function() return 0 end,nextDifficulty=function() return "Easy" end}
    for _,n in ipairs(state.names) do state.config[n]={enabled=true} end
    local api={rank=function(n) return ({secret=1,main=2,mini=3})[n] end}
    assert(choose(state,api,10)=="secret")
    state.retryAt.secret=20
    assert(choose(state,api,10)=="main")
    state.config.main.enabled=false
    assert(choose(state,api,10)=="mini")
    assert(choose(state,api,21)=="secret")
end
local callbacks,buttons,starts={},{},{}
local function signal(k) return {Connect=function(_,f) callbacks[k]=f return {} end} end
local now=0
local rs={FightUISync={FireServer=function() end},GetAttribute=function(_,k) return ({RagnarokBoss="White Death",RagnarokBossEnds=1000})[k] end,
FindFirstChild=function(_,k) return {OnClientEvent=signal(k)} end,StartBattle={FireServer=function(_,n,a,d) starts[#starts+1]=n..d end}}
local env=setmetatable({os={clock=function() return now end},RS=rs,playerGui={FindFirstChild=function() end},player={GetAttribute=function() end},manager={fishing={}},boss={},workspace={GetServerTimeNow=function() return 10 end},ragnarok={BOSSES={["White Death"]={Minis={"Storm God","Golden Axe"}}}},gui={Destroying=signal("exit")},panelRow=function() end,actions=function() end,button=function(_,title) return {Activated=signal(title)} end,UDim2={new=function() end},report={},table=setmetatable({find=function(t,n) for i,v in ipairs(t) do if v==n then return i end end end},{__index=table})},{__index=_G})
local trialData,trialWins={},{}
env.trialThumb={}
env.trialSwitch={Activated=signal("trial"),SetAttribute=function(_,_,v) env.trialOn=v end}
env.C={}
env.UDim2.fromOffset=function() end
env.decode=function(v) return v or {} end
local attr=rs.GetAttribute
rs.GetAttribute=function(self,k)
    if k=="RagnarokTrials" then return trialData end
    return attr(self,k)
end
env.player.GetAttribute=function(_,k) if k=="RagnarokTrialsDone" then return trialWins end end
local harness="local function remember() end local function label() end local auto,travel,active=false,false,nil\n"..block("    local tier,mode=","    function manager.update2Step()")
local step=assert(load(harness..[[
visit=function() error("Unexpected teleport") end
return fightStep
]],"Ragnarok","t",env))()
step() assert(#starts==0)
local world=env.manager
callbacks["Minis + boss"]()
callbacks.Easy()
world.toggleWorld()
local saved=world.exportWorld()
assert(saved.enabled and saved.mode=="Boss only" and saved.tier=="Normal")
world.importWorld(nil)
assert(not world.worldEnabled() and world.exportWorld().tier=="Easy")
world.importWorld(saved)
assert(world.worldEnabled() and world.exportWorld().mode=="Boss only" and world.exportWorld().tier=="Normal")
world.importWorld({tier="unknown",mode="unknown"})
assert(not world.worldEnabled() and world.exportWorld().mode=="Minis + boss" and world.exportWorld().tier=="Easy")
env.manager.toggleWorld()
-- Remote fights should work on the pier without moving the player.
local getAttr=env.player.GetAttribute
env.player.GetAttribute=function(self,key)
    if key=="OnFishingIsland" then return true end
    return getAttr(self,key)
end
world.fishingPriority=function() return true end
env.boss.running=true
env.boss.active={name="King of Heroes"}
step() assert(not env.manager.worldBusy(),"no overlap with story")
env.boss.active=nil
step(true) assert(not env.manager.worldBusy(),"no free slot")
step() assert(env.manager.worldBusy(),"reserve world slot while waiting for sync")
step() assert(#starts==0)
now=2 step() step() assert(#starts==1 and starts[1]=="Storm GodEasy")
callbacks.NPCCooldown("Storm God",120)
callbacks.BattleUpdate({NPCName="Storm God",Phase="ended",Winner="player"})
step() assert(env.manager.worldBusy(),"next ready world target goes first")
step() now=4 step() assert(starts[2]=="Golden AxeEasy")
env.manager.toggleWorld() step() assert(#starts==2)
callbacks.BattleUpdate({NPCName="Golden Axe",Phase="ended",Winner="player"})
callbacks.trial()
assert(env.trialOn and world.exportWorld().autoTrial and not world.worldEnabled())
world.importWorld(world.exportWorld())
step() assert(not world.worldBusy())
trialWins={"Grade 1 Trial"}
trialData={{Name="Grade 1 Trial"},{Name="Grade 2 Trial",Cleared=true},{Name="Grade 3 Trial",Cleared=false}}
step() assert(world.worldBusy())
trialData[3].Cleared=true
now=6 step() assert(not world.worldBusy() and #starts==2)
trialData[3].Cleared=false
step() callbacks.trial() assert(not world.worldBusy())
callbacks.trial() world.toggleWorld()
step() now=8 step() assert(starts[3]=="Grade 3 TrialEasy")
callbacks.BattleUpdate({NPCName="Grade 3 Trial",Phase="ended",Winner="enemy"})
step() now=10 step() assert(starts[4]=="White DeathEasy")
callbacks.BattleUpdate({NPCName="White Death",Phase="ended",Winner="player"})
world.toggleWorld()
now=37 step() assert(not world.worldBusy())
now=39 step() assert(world.worldBusy())
now=41 step() assert(starts[5]=="Grade 3 TrialEasy")
callbacks.BattleUpdate({NPCName="Grade 3 Trial",Phase="ended",Winner="player"})
trialWins[2]="Grade 3 Trial"
now=75 step() assert(not world.worldBusy())
world.importWorld(nil) assert(not env.trialOn)
world.toggleWorld()
now=200 step() now=202 step() now=215 step()
assert(world.worldEnabled() and not world.worldBusy(),"timeout must not disable saved settings")
print("Ragnarok scheduling checks passed")
-- The ranked action must be bound to a confirmed S practice for this booth.
local qualified,lastMenu,rankButtons={},{},{Kingyo={}}
local f={Enabled=true}
local called={}
local function label(value)
    local node={Visible=true,Text=value,IsA=function() return true end,FindFirstAncestorWhichIsA=function(self) return self end}
    node.Activated=node return node
end
local practice,ranked=label("Practice"),label("Ranked run  (3 left)")
local menu={label("Kingyo-sukui"),practice,ranked}
function f:GetDescendants() return menu end
local result="A"
local function play()
    menu={label(result),label("Practice run, so no Tickets this time"),label("Practice"),label("Ranked again  (2 left)")}
end
local env2=setmetatable({qualified=qualified,lastMenu=lastMenu,rankButtons=rankButtons,alive=true,feedback={},
    task={spawn=function(fn) fn() end,wait=function() end},playPointer=play,
    getconnections=function(btn)
        btn.IsDescendantOf=function() return false end
        return {{Function=function() table.insert(called,btn.Text) end}}
    end}, {__index=_G})
local run=assert(load(block('    local function round(f,name,ranked)','    local function festivalQueue(io)')..' return round','festival','t',env2))()
assert(not run(f,"Kingyo",true) and #called==0)
assert(run(f,"Kingyo",false) and not qualified.Kingyo)
assert(not run(f,"Kingyo",true))
result="S"
assert(run(f,"Kingyo",false) and qualified.Kingyo)
assert(not run(f,"Hanetsuki",true))
assert(run(f,"Kingyo",true) and #called==3 and called[3]:find("Ranked again"))
menu={label("Kingyo-sukui"),label("No ranked runs left")}
assert(not run(f,"Kingyo",true))
print("Festival Practice and Ranked guards passed")
local games={"Hanetsuki","Mochitsuki","Fukuwarai","Kingyo"}
local queue=assert(load(block("    local function festivalQueue(io)","    local batchRow=").." return festivalQueue","queue","t",setmetatable({games=games},{__index=_G})))()
local function simulate(counts,stopAt,stale)
    local trace,passed={},{}
    local counters={stop=function() return #trace==stopAt end,left=function(n) return counts[n] end,
        passed=function(n) return passed[n] end,close=function() end,
        play=function(n,r,index,i)
            assert(games[index]==n)
            if r then
                assert(passed[n] and counts[n]>0)
                if not stale then counts[n]=counts[n]-1 end
            else passed[n]=i>=2 end
            trace[#trace+1]=n..(r and "R" or "P")
        end}
    local ok,err=pcall(queue,counters)
    return ok,trace,err
end
local counts={Hanetsuki=3,Mochitsuki=3,Fukuwarai=3,Kingyo=3}
local ok,trace=simulate(counts)
assert(ok and #trace==20 and trace[5]=="HanetsukiR" and trace[20]=="KingyoR")
for _,n in ipairs(games) do assert(counts[n]==0) end
counts.Fukuwarai=2
ok,trace=simulate(counts)
assert(ok and #trace==4 and trace[1]=="FukuwaraiP")
counts.Kingyo=3
ok,trace=simulate(counts,3)
assert(ok and counts.Kingyo==2 and #trace==3)
ok,trace=simulate(counts,nil,true)
assert(not ok and #trace==3)
print("Festival queue: full, partial, cancelled and stale counts passed")

do
    local clock=0
    local travelEnv=setmetatable({alive=true,manager={},nextTravel=0,pausedUntil=0,options={enabled=true},
        player={GetAttribute=function() return clock<28 end},
        os={clock=function() return clock end},
        ferry=function(toIsland) assert(not toIsland) end,
        task={wait=function(dt) clock=clock+dt end}}, {__index=_G})
    assert(load(block("    manager.prepareManualTravel=function()","    manager.returnFishingLobby=function()"),"manual travel","t",travelEnv))()
    travelEnv.manager.prepareManualTravel()
    assert(clock>=28 and travelEnv.pausedUntil>=clock+60)
end
