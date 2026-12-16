-- Pure decisions, shared by the controller and the tests.
local function classify(explicit, actual, normal, rare)
    if explicit == true then return "shiny" end
    if actual and rare and rare ~= normal and actual == rare then return "shiny" end
    if actual and normal and rare and normal ~= rare and actual == normal then return "normal" end
    return "unknown"
end
local function decision(kind, rarity, confirmed, opt)
    if kind ~= "double" and kind ~= "raid" and kind ~= "wild" and kind ~= "horde" and kind ~= "trainer" and kind ~= "story" and kind ~= "npc" then return "manual" end
    if rarity == "shiny" then
        if kind == "wild" and opt.catch then return "catch" end
        return "protect"
    end
    if (kind == "wild" or kind == "horde") and rarity ~= "normal" and not confirmed then return "verify" end
    return "fight"
end
local function bestMove(list)
    local complete=true
    for _,v in ipairs(list) do
        if v.pp>0 and v.fallback>0 and not v.low then complete=false end
    end
    local best,score=nil,0
    for _,v in ipairs(list) do
        if v.pp>0 and v.fallback>0 then
            local value=complete and (v.low+v.high)/2 or v.fallback
            if value>score or (value==score and best and v.fallback>best.fallback) then
                best,score=v,value
            end
        end
    end
    return best and best.button
end

-- Aqua | Anímon • Real / WindUI
-- RightShift opens the menu. F8 pauses. End unloads.
assert(game.GameId == 9936837729, "Only available in Anímon")
local Players = game:GetService("Players")
local UIS = game:GetService("UserInputService")
local Gui = game:GetService("GuiService")
local Run = game:GetService("RunService")
local Paths = game:GetService("PathfindingService")
local player = Players.LocalPlayer
local pg = player:WaitForChild("PlayerGui",10)
local world = workspace
local function at(x,...)
    for i=1,select("#",...) do
        if not x then return nil end
        x=x:FindFirstChild((select(i,...)))
    end
    return x
end
local function visible(x)
    if not x or not x.Parent then return false end
    while x and x~=pg do
        if x:IsA("GuiObject") and not x.Visible then return false end
        if x:IsA("LayerCollector") and not x.Enabled then return false end
        x=x.Parent
    end
    return x==pg
end
local function usable(x)
    return x and x:IsA("GuiButton") and x.Active and x.Interactable and visible(x)
end
local function rig()
    local c=player.Character
    return at(c,"HumanoidRootPart"), c and c:FindFirstChildOfClass("Humanoid")
end
local function currentMap()
    return at(world,"Maps",player:GetAttribute("CurrentMap") or "")
end
local function battleUI() return at(pg,"Battle","Battle UI","Battle UI") end
local function inBattle() return player:GetAttribute("InBattle")==true or visible(battleUI()) end
local function mainUI(name) return at(pg,"Menus","MenuGui","MainGui",name) end
local function trustedFocus()
    return isrbxactive() and not UIS:GetFocusedTextBox() and not Gui.MenuIsOpen
end
local travelling=false
local trainers={webhook=nil,alerted=false,sent=false,held=nil,stable=0,seenCount="",on=false,zone="",seen={},clicks=0,nextAt=0,target=nil}
trainers.hunt={}
local opt={huntGiant=false,huntDabura=false,huntHop=false,GiantLoader="1",DaburaLoader="1",raidProfiles={},huntVisited={},shinyCell="AniCell",rollLimit=5,rollGrade="S",rollStat="Attack",rollAbility="",rollAbilities={},skipHorde=true,learnMode="Manual",eventESP=false,eventAuto=false,healZone="Route 1",healLocations={},antiAFK=true, npcChoices={},autoHeal=false,healSlot=1,repeatNPC=false, npcDelay=60, farm=false, battle=false, area="Nearest", range=250,
    showDamage=true, catchOnce=false,
    zone="Route 1", targets={}, weaken=true, catchHP=25, catchCell="AniCell", catch=false, slot=1, sideQuest=false, sideId="", talk=false, swap=false, ending=false,
    collect=false, radius=35, fly=false, speed=false, walk=24, air=34, noclip=false,
    esp=false, names=true, health=true, dist=true, limit=350, custom=nil, color="Mint",
    cap=false, fps=60, background=false, bgfps=15, hide3d=false}
local active,paused=true,false
local http=game:GetService("HttpService")
local file="AquaAnimon_"..player.UserId..".json"
local function saveConfig()
    local copy=table.clone(opt)
    copy.custom=opt.custom and opt.custom:ToHex() or nil
    copy.paused=paused
    writefile(file,http:JSONEncode(copy))
end
local function loadConfig()
    if not isfile(file) then return end
    local data=http:JSONDecode(readfile(file))
    for k,v in pairs(opt) do
        if type(data[k])==type(v) then opt[k]=data[k] end
    end
    local legacy={["Gần nhất"]="Nearest",["Giữ khu"]="Lock Area",["Ngọc"]="Mint",["Vàng"]="Gold",["Hồng"]="Pink",Lam="Blue"}
    opt.area=legacy[opt.area] or opt.area
    opt.color=legacy[opt.color] or opt.color
    if data.battle==nil then
        opt.battle=data.farm==true
        opt.farm=opt.battle and data.mode~="Battle only"
    end
    if not data.targets and type(data.unit)=="string" and data.unit~="None" and data.unit~="Không chọn" then
        opt.targets[opt.zone]={data.unit}
    end
    paused=data.paused==true
    if type(data.custom)=="string" then opt.custom=Color3.fromHex(data.custom) end
end
local loaded,loadError=pcall(loadConfig)
if not loaded then warn("[Aqua] "..tostring(loadError)) end
local status,prevStatus="Ready",""
local conns={}
local function connect(event,cb) table.insert(conns,event:Connect(cb)) end
local function say(s) status=s end
local menuFrame
local panelShown=true
local function ready()
    return active and not paused and not UIS:GetFocusedTextBox() and not Gui.MenuIsOpen
end
local supported,virtual=pcall(function() return UIS:CreateVirtualInput() end)
local busyUntil=0
trainers.logTimes={}
function trainers.debug(group,key,msg,failed)
    local now=os.clock()
    local tag=group..key
    if now-(trainers.logTimes[tag] or -100)<3 then return end
    trainers.logTimes[tag]=now
    local line="[Aqua]["..group.."] "..msg
    if failed then warn(line) else print(line) end
end
trainers.blockedPoints={}
function trainers.pointBlocked(pos)
    local now=os.clock()
    for key,untilTime in pairs(trainers.blockedPoints) do
        if untilTime<=now then trainers.blockedPoints[key]=nil end
    end
    return trainers.blockedPoints[math.floor(pos.X/8)..","..math.floor(pos.Y/8)]~=nil
end
function trainers.press(pos,hold,label,defer)
    if trainers.pressing or os.clock()<(trainers.releaseUntil or 0) or not ready() or not supported or not virtual then return false end
    local button=Enum.UserInputType.MouseButton1
    if UIS:IsMouseButtonPressed(button) then
        trainers.debug("Input","held","Waiting for mouse release • "..label,true)
        return false
    end
    trainers.pressing=true
    local function send(down)
        local ok,err=pcall(function() virtual:SendMouseButton(pos,button,down,0) end)
        if not ok then
            trainers.debug("Input",label..tostring(down),label.." • "..(down and "press" or "release").." • "..tostring(err),true)
        end
        return ok,tostring(err)
    end
    local pressed,err=send(true)
    if not pressed then
        if err:find("CoreGUI",1,true) then
            trainers.blockedPoints[math.floor(pos.X/8)..","..math.floor(pos.Y/8)]=os.clock()+8
        elseif err:find("duplicate button state",1,true) and not UIS:IsMouseButtonPressed(button) then
            -- Only reconcile the virtual device after it reports a duplicate down.
            send(false)
        end
        trainers.releaseUntil=os.clock()+.3
        trainers.pressing=false
        return false
    end
    local released=false
    local function release()
        released=send(false)
        if not released and UIS:IsMouseButtonPressed(button) then
            task.wait(.08)
            if UIS:IsMouseButtonPressed(button) then released=send(false) end
        end
        trainers.releaseUntil=os.clock()+(defer and 0 or .09)
        trainers.pressing=false
    end
    if defer then task.defer(release); return true end
    task.delay(hold,release)
    repeat task.wait() until not trainers.pressing
    return released
end
local function clickable(btn,x,y)
    x,y=x or .5,y or .5
    if not usable(btn) or not world.CurrentCamera then return nil end
    local center=btn.AbsolutePosition+Vector2.new(btn.AbsoluteSize.X*x,btn.AbsoluteSize.Y*y)
    if panelShown and menuFrame and menuFrame:IsA("GuiObject") and menuFrame.Visible then
        local delta=center-menuFrame.AbsolutePosition
        local size=menuFrame.AbsoluteSize
        if delta.X>=0 and delta.Y>=0 and delta.X<size.X and delta.Y<size.Y then return nil end
    end
    local top=pg:GetGuiObjectsAtPosition(math.floor(center.X),math.floor(center.Y))
    local found=false
    for _,v in ipairs(top) do
        if v==btn or v:IsDescendantOf(btn) then found=true; break end
        if v:IsA("GuiButton") or (v.Active and not btn:IsDescendantOf(v)) then return nil end
    end
    if not found then return nil end
    -- AbsolutePosition uses the Core UI origin even on DeviceSafeInsets screens.
    center=center+Gui:GetGuiInset()
    local size=world.CurrentCamera.ViewportSize
    if center.X<0 or center.Y<0 or center.X>=size.X or center.Y>=size.Y then return nil end
    if trainers.pointBlocked(center) then return nil end
    return center
end
local function click(btn,guard)
    if not btn or not ready() or os.clock()<busyUntil then return false end
    local pos=clickable(btn,.5,.5)
    if not pos and (btn.Name:match("^Move%d$") or btn.Name=="Fight" or btn.Name=="Hit" or btn.Name=="Swap" or btn.Name=="YesButton" or btn.Name=="NoButton" or btn.Name:lower():find("continue") or btn.Name=="MenuClickCatcher") then
        for _,x in ipairs({.25,.75,.12,.88,.5}) do
            pos=clickable(btn,x,.5) or clickable(btn,x,.15) or clickable(btn,x,.85)
            if pos then break end
        end
    end
    if not pos then return false end
    busyUntil=os.clock()+0.9
    if not supported or not virtual then say("Virtual input unavailable"); return false end
    if guard and not guard() then return false end
    local sent=trainers.press(pos,.06,btn.Name)
    if not sent then busyUntil=os.clock()+.32 end
    return sent
end
local templates=at(game:GetService("ReplicatedStorage"),"Assets","Animons","AnimonBattleModels")
local function signature(model)
    local visual=at(model,"Visual")
    if not visual then return nil end
    local parts={}
    for _,v in ipairs(visual:GetDescendants()) do
        if v:IsA("BasePart") then
            local surf=v:FindFirstChildOfClass("SurfaceAppearance")
            table.insert(parts,v.Color:ToHex().."|"..(v:IsA("MeshPart") and (v.MeshId.."|"..v.TextureID) or "").."|"..(surf and surf.ColorMap or ""))
        elseif v:IsA("Decal") then table.insert(parts,v.Texture.."|"..v.Color3:ToHex())
        elseif v:IsA("SpecialMesh") then table.insert(parts,v.MeshId.."|"..v.TextureId)
        end
    end
    if #parts<1 then return nil end
    table.sort(parts)
    return table.concat(parts,",")
end
local refs={}
-- Battle PFP uses AnimonPortraits even when the shiny 3D model is missing.
local function portraitRarity(name,panel)
    if not panel or not visible(panel) or player:GetAttribute("BattleKind")~="wild" then return "unknown" end
    local face=at(panel,"PFP")
    if not face or not visible(face) or not (face:IsA("ImageLabel") or face:IsA("ImageButton")) then return "unknown" end
    local actual=face.Image
    if not actual:match("^rbxassetid://[1-9]%d*$") then return "unknown" end
    local ok,normal,rare=pcall(function()
        local portraits=require(game:GetService("ReplicatedStorage").Data.AnimonPortraits)
        return portraits.get(name,false),portraits.get(name,true)
    end)
    if not ok or type(normal)~="string" or type(rare)~="string" or not normal:match("^rbxassetid://[1-9]%d*$")
        or not rare:match("^rbxassetid://[1-9]%d*$") then return "unknown" end
    return classify(false,actual,normal,rare)
end
local function identify(model,panel)
    if not model then return "unknown" end
    local name=model.Name
    if string.find(string.lower(name),"shiny",1,true) or model:GetAttribute("Shiny")==true or model:GetAttribute("IsShiny")==true then return "shiny" end
    if panel then
        if panel:GetAttribute("Shiny")==true then return "shiny" end
        for _,v in ipairs(panel:GetDescendants()) do
            if v:IsA("GuiObject") and v.Name:lower():find("shiny",1,true) and visible(v) then return "shiny" end
        end
    end
    if not refs[name] and templates then
        local normal=templates:FindFirstChild(name,true)
        local rare=normal and at(normal.Parent,name.."(Shiny)")
        if normal and rare then refs[name]={normal=signature(normal),rare=signature(rare)} end
    end
    local pair=refs[name] or {}
    local portrait=portraitRarity(name,panel)
    if portrait=="shiny" or model:GetAttribute("_ShinyAuraOn")==true then return "shiny" end
    local visual=classify(false,signature(model),pair.normal,pair.rare)
    if visual~="unknown" then return visual end
    return portrait
end
local function picks()
    return opt.targets[opt.zone] or {}
end
local function selected(m)
    if not m then return false end
    local name=m.Name:gsub("%s*%(Shiny%)$","")
    return table.find(picks(),name)~=nil
end
local function selectedInGroup()
    for _,m in ipairs(world:GetChildren()) do
        if m:GetAttribute("BattleOwner")==player.UserId and not m:GetAttribute("BattleFainted") and selected(m) then return true end
    end
    return false
end
local function groupRarity(panel)
    local count,unknown=0,false
    for _,m in ipairs(world:GetChildren()) do
        if m:IsA("Model") and m:GetAttribute("BattleOwner")==player.UserId and not m:GetAttribute("BattleFainted") then
            local r=identify(m,panel)
            if r=="shiny" then return "shiny" end
            if r~="normal" or m:GetAttribute("BattleEnding") then unknown=true end
            count=count+1
        end
    end
    if count>=2 and not unknown then return "normal" end
    return "unknown"
end
local function opponent()
    local found
    for _,m in ipairs(world:GetChildren()) do
        if m:IsA("Model") and m:GetAttribute("BattleOwner")==player.UserId and m:GetAttribute("ScoutSpecies")~=nil and at(m,"Visual") then
            if found then return nil end
            found=m
        end
    end
    return found
end

local target,verified,seenAt,lastBattle=nil,nil,0,nil
local pendingThrow
local soften={state=nil}
local chosenCell,chosenEnemy
local openedCatch,chosenSwap,swapAt=nil,nil,0
local function resetBattle()
    pendingThrow=nil
    chosenCell,chosenEnemy=nil,nil
    target,verified,openedCatch,chosenSwap,lastBattle=nil,nil,nil,nil,nil
end
local throwHistory=setmetatable({}, {__mode="k"})
local watchCatch
local watched=setmetatable({}, {__mode="k"})
local function currentTarget()
    local enemy=opponent()
    if enemy and watchCatch then watchCatch(enemy) end
    local stamp=player:GetAttribute("BattleActivityAt")
    if target~=enemy or stamp~=lastBattle then
        resetBattle()
        target,lastBattle,seenAt=enemy,stamp,os.clock()
    end
    return enemy
end
local function cellAt(index)
    local list=at(mainUI("AniCellSelect_Ui"),"Inventory","MiddleOption","Slots")
    if not visible(list) then return nil end
    local slots={}
    for _,x in ipairs(list:GetChildren()) do
        if x.Name=="Slot" and usable(x) and at(x,"Count") and (tonumber(x.Count.Text:match("%d+")) or 0)>0 then table.insert(slots,x) end
    end
    table.sort(slots,function(a,b)
        local u,v=a.AbsolutePosition,b.AbsolutePosition
        if math.abs(u.Y-v.Y)>3 then return u.Y<v.Y end
        return u.X<v.X
    end)
    return slots[index]
end
local digitOffsets={["6,6"]="0",["133,6"]="1",["207,6"]="2",["338,6"]="3",["455,6"]="4",["590,6"]="5",["6,145"]="6",["122,145"]="7",["261,145"]="8",["379,145"]="9"}
local function movePP(v)
    local pp=at(v,"PPLabel")
    if pp then
        if pp:IsA("TextLabel") or pp:IsA("TextButton") then
            local n=tonumber(pp.Text:match("(%d+)%s*/"))
            if n then return n end
        else
            -- MovePP can still hold the maximum after the final use.
            local slash,nums=nil,{}
            for _,icon in ipairs(pp:GetDescendants()) do
                if icon:IsA("ImageLabel") and icon.Visible then
                    local x=icon.AbsolutePosition.X
                    if icon.Image=="rbxassetid://87940997287621" then
                        slash=x
                    elseif icon.Image=="rbxassetid://125556263208319" then
                        local offset=icon.ImageRectOffset
                        local d=digitOffsets[offset.X..","..offset.Y]
                        if d then table.insert(nums,{x=x,d=d}) end
                    end
                end
            end
            if slash then
                table.sort(nums,function(a,b) return a.x<b.x end)
                local value=""
                for i,g in ipairs(nums) do
                    if g.x>=slash then break end
                    if i>1 and nums[i-1].x==g.x then return nil end
                    value=value..g.d
                end
                return tonumber(value)
            end
        end
    end
    return tonumber(v:GetAttribute("MovePP"))
end
local recovery={home=nil,last=nil,pending=false,locked=false,swap=false,waitUntil=0}
function recovery.enabled()
    return opt.autoHeal and (opt.battle or trainers.on or opt.farm)
end
function recovery.power(value,id)
    local power=tonumber(value)
    if power or not id then return power end
    local ok,def=pcall(function()
        return require(game:GetService("ReplicatedStorage").Data.AnimonData).Moves[id]
    end)
    if ok and def then return tonumber(def.power) end
end
function recovery.empty(moves)
    local attacks=0
    for i=1,4 do
        local v=at(moves,"Move"..i)
        if v and v:GetAttribute("MoveId") then
            local power=recovery.power(v:GetAttribute("MovePower"),v:GetAttribute("MoveId"))
            if not power then return false end
            if power>0 then
                if movePP(v)~=0 then return false end
                attacks=attacks+1
            end
        end
    end
    return attacks>0
end
function recovery.requestSwap()
    if recovery.pp then return end
    local request={untilTime=os.clock()+15}
    recovery.pp=request
    task.spawn(function()
        local ok,party=pcall(function()
            local remote=at(game:GetService("ReplicatedStorage"),"Remotes","AniCenterRemotes","AniCenter_GetParty")
            return remote:InvokeServer()
        end)
        if ok and type(party)=="table" then request.party=party end
    end)
end
function recovery.available(card)
    local index=card:GetAttribute("SwapIndex")
    if (index and recovery.spent and recovery.spent[index]) then return false end
    local unit=recovery.pp and recovery.pp.party and recovery.pp.party[index]
    if not unit or unit.name~=card:GetAttribute("Species") or not unit.moves then return true end
    local known=false
    for _,move in ipairs(unit.moves) do
        local power=recovery.power(move.power,move.id)
        if not power and tonumber(move.pp)~=0 then return true end
        if power and power>0 then
            known=true
            if tonumber(move.pp)~=0 then return true end
        end
    end
    return not known
end
function recovery.needs(party,slot)
    local unit=party and party[slot]
    if not unit or tonumber(unit.hp)==nil then return nil end
    if tonumber(unit.hp)<=0 then return true end
    local attacks=0
    for _,move in ipairs(unit.moves or {}) do
        local power=recovery.power(move.power,move.id)
        if not power and tonumber(move.pp)~=0 then return false end
        if power and power>0 then
            if tonumber(move.pp)~=0 then return false end
            attacks=attacks+1
        end
    end
    return attacks>0
end
function recovery.checkParty()
    local remote=at(game:GetService("ReplicatedStorage"),"Remotes","AniCenterRemotes","AniCenter_GetParty")
    if not remote then return nil end
    local ok,party=pcall(function() return remote:InvokeServer() end)
    if ok and type(party)=="table" then return recovery.needs(party,opt.healSlot) end
end
function recovery.preflight()
    if not recovery.enabled() or inBattle() or player:GetAttribute("InRaid") then return false end
    if recovery.pending then return false end
    local now=os.clock()
    if recovery.checking then
        if now-recovery.checking<10 then return true end
        recovery.checking=nil
        recovery.checkAt=now+3
        recovery.checkFailed=true
    end
    if now<(recovery.checkAt or 0) and recovery.checkedSlot==opt.healSlot then return recovery.pending or recovery.checkFailed end
    recovery.checkedSlot=opt.healSlot
    recovery.checking=now
    task.spawn(function()
        local need=recovery.checkParty()
        if recovery.checking~=now then return end
        recovery.checking=nil
        if not active or inBattle() or not recovery.enabled() or recovery.checkedSlot~=opt.healSlot then return end
        recovery.checkFailed=need==nil
        recovery.checkAt=os.clock()+(need==nil and 4 or 30)
        if need then
            recovery.pending=true
            recovery.waitUntil=os.clock()+.5
            trainers.debug("Heal","pending","Slot "..opt.healSlot.." needs HP or attack PP")
        elseif need==nil then
            trainers.debug("Heal","unknown","Cannot read slot "..opt.healSlot.." • retrying",true)
        end
    end)
    return true
end
function recovery.watch()
    if not recovery.enabled() then
        recovery.pending,recovery.locked,recovery.swap=false,false,false
        recovery.checkAt,recovery.checking,recovery.home=nil,nil,nil
        return
    end
    if not inBattle() then recovery.swap=false; recovery.battleCheck=nil; return end
    recovery.checkAt,recovery.checking=nil,nil
    if not recovery.battleCheck and not player:GetAttribute("InRaid") then
        local id={}
        recovery.battleCheck=id
        task.spawn(function()
            local need=recovery.checkParty()
            if need and active and recovery.battleCheck==id and recovery.enabled() then
                recovery.pending=true
                recovery.waitUntil=os.clock()+2
            end
        end)
    end
    if player:GetAttribute("InRaid") then return end
    local b=battleUI()
    local panel=at(b,"PlayerPanel")
    local view=at(pg,"Battle","SwapBattle","Main","Overview")
    local card=at(mainUI("PartyV2_Ui"),"Main","Overview","Card"..opt.healSlot)
    local species=card and card:GetAttribute("Species")
    local label=at(panel,"NameLabel")
    local hp=at(panel,"HPNumbers")
    local function request()
        recovery.pending=true
        recovery.waitUntil=os.clock()+2
    end
    if visible(view) then
        for i=1,5 do
            local c=at(view,"Card"..i)
            if visible(c) and c:GetAttribute("Fainted")==true and ((species and species~="" and c:GetAttribute("Species")==species and c:GetAttribute("SwapIndex")==opt.healSlot) or (not species and c:GetAttribute("SwapIndex")==opt.healSlot)) then request() end
        end
    end
    if not visible(panel) then return end
    if not label or not species or species=="" or not label.Text:lower():find(species:lower(),1,true) then recovery.swap=false; return end
    if hp and hp.Text:match("^%s*0%s*/") then request(); return end
    local moves=at(b,"MovePanel")
    if not visible(moves) then return end
    local attacks=0
    for i=1,4 do
        local v=at(moves,"Move"..i)
        if visible(v) and v:GetAttribute("MoveId") then
            local power=recovery.power(v:GetAttribute("MovePower"),v:GetAttribute("MoveId"))
            if not power then return end
            if power>0 then
                local n=movePP(v)
                if n~=0 then return end
                attacks=attacks+1
            end
        end
    end
    if attacks>0 then request(); recovery.swap=true end
end
function soften.hp(panel)
    local label=at(panel,"HPNumbers")
    if not label then return nil end
    if label:GetAttribute("Animating") then return -1 end
    local hp,max=tonumber(label:GetAttribute("TargetHP")),tonumber(label:GetAttribute("MaxHP"))
    if not hp or not max then
        local a,b=label.Text:match("(%d+)%s*/%s*(%d+)")
        hp,max=tonumber(a),tonumber(b)
    end
    if hp and max and max>0 and hp<=max then return hp,max end
    return nil
end
function soften.cost(m,hp,goal,lo,hi)
    if not m or not lo or not hi or lo<1 or hi<lo or hi>=hp then return end
    if m.category~="Physical" and m.category~="Special" then return end
    local desc=(m.description or ""):lower()
    if m.multiHit or m.hits or m.fixedDamage or m.recoil or m.charge or m.trap then return end
    for _,word in ipairs({"times","twice","multiple","multi-hit","hits the target two","burn","poison","bleed","confus","trap","recoil","next turn","each turn","every turn","consecutive","in a row","more damage","power doubles","variable","faints","counter","recharge","switches out"}) do
        if desc:find(word,1,true) then return end
    end
    return math.abs(hp-lo-goal)+math.max(0,goal-(hp-hi))*.25
end
function soften.swap(view)
    local s=soften.state
    if not s or not s.request then return false end
    local e=s.enemy
    local hp=at(battleUI(),"PlayerPanel","HPNumbers")
    if not opt.weaken or not inBattle() or opponent()~=e or not selected(e) or (hp and hp.Text:match("^%s*0%s*/")) then
        s.request=nil
        return false
    end
    local now=os.clock()
    if now<s.wait then return true end
    if s.submitted and now<s.deadline then return true end
    local card
    for i=2,5 do
        local c=at(view,"Card"..i)
        if visible(c) and c:GetAttribute("SwapIndex")==s.request.slot and c:GetAttribute("Fainted")==false
            and c:GetAttribute("Species")==s.request.name then card=c; break end
    end
    if now>s.deadline or not card then
        if not card and now<s.deadline-5 then return true end
        if click(at(view.Parent,"Header","Close")) then s.request=nil; s.wait=now+1 end
        return true
    end
    say("Weaken • swap to "..s.request.name)
    if s.card~=card then
        if click(at(card,"Hit")) then s.card=card; s.wait=now+1 end
    elseif click(at(view,"Swap"),function() return visible(view) and card:GetAttribute("Fainted")==false and opponent()==e end) then
        s.wait=now+2
        s.submitted=true
    end
    return true
end
local function autoSwap()
    local view=at(pg,"Battle","SwapBattle","Main","Overview")
    if not visible(view) then
        if recovery.pp and (recovery.pp.submitted or os.clock()>recovery.pp.untilTime) then
            recovery.pp=nil
            recovery.swap=false
        end
        chosenSwap=nil
        return false
    end
    if soften.swap(view) then return true end
    say("Choosing a teammate")
    local hp=at(battleUI(),"PlayerPanel","HPNumbers")
    local fainted=hp and hp.Text:match("^%s*0%s*/")~=nil
    if not (opt.swap or trainers.hunt.session or opt.battle or (not trainers.on and (recovery.swap or (opt.farm and fainted)))) then return true end
    if chosenSwap and chosenSwap.Parent==view and chosenSwap:GetAttribute("Fainted")==false and os.clock()-swapAt<5 then
        if os.clock()-swapAt>1 and os.clock()-swapAt<5 and chosenSwap:GetAttribute("Fainted")==false then
            if click(at(view,"Swap")) then swapAt=os.clock()+1; if recovery.pp then recovery.pp.submitted=true end end
        end
        return true
    end
    if recovery.pp then
        local first=at(view,"Card1")
        local index=first and first:GetAttribute("SwapIndex")
        if index then
            recovery.spent=recovery.spent or {}
            recovery.spent[index]=true
        end
    end
    for i=2,5 do
        local card=at(view,"Card"..i)
        if visible(card) and card:GetAttribute("Fainted")==false and recovery.available(card) and usable(at(card,"Hit")) then
            if click(at(card,"Hit")) then
                chosenSwap,swapAt=card,os.clock()
                trainers.debug("Swap","pick","Selecting card "..i.." slot "..tostring(card:GetAttribute("SwapIndex")))
            else trainers.debug("Swap","blocked","Card "..i.." blocked",true) end
            return true
        end
    end
    say("Waiting for an available teammate")
    return true
end
local function advance(root)
    if not root then return false end
    for _,v in ipairs(root:GetDescendants()) do
        local k=v.Name:lower()
        if (k=="continue" or k=="nextbutton" or k=="continuebutton" or k=="next" or k=="menuclickcatcher") and usable(v) then
            return click(v)
        end
    end
    return false
end
function trainers.continueText(bubble)
    if not ready() or os.clock()<busyUntil or not visible(bubble) then return end
    if visible(at(mainUI("ConfirmBox_Ui"),"Box")) then return end
    for _,v in ipairs(bubble.Parent:GetDescendants()) do
        if (v.Name=="YesButton" or v.Name=="NoButton") and usable(v) then return end
    end
    local catcher=at(bubble.Parent,"MenuClickCatcher")
    if usable(catcher) and (click(catcher) or os.clock()<busyUntil) then return end
    if not supported or not virtual or not world.CurrentCamera then return end
    local size=world.CurrentCamera.ViewportSize
    local inset=Gui:GetGuiInset()
    local function clear(pos)
        local point=pos-inset
        if panelShown and menuFrame and menuFrame.Visible then
            local d=point-menuFrame.AbsolutePosition
            local sz=menuFrame.AbsoluteSize
            if d.X>=0 and d.Y>=0 and d.X<sz.X and d.Y<sz.Y then return false end
        end
        for _,v in ipairs(pg:GetGuiObjectsAtPosition(point.X,point.Y)) do
            if v.Active or v:IsA("GuiButton") then return false end
        end
        return true
    end
    for _,x in ipairs({.12,.88,.22,.78,.5}) do
        for _,y in ipairs({.32,.48,.64}) do
            local pos=Vector2.new(math.floor(size.X*x),math.floor(size.Y*y))
            if not trainers.pointBlocked(pos) and clear(pos) and visible(bubble) and not visible(at(mainUI("ConfirmBox_Ui"),"Box")) then
                busyUntil=os.clock()+.65
                local ok=trainers.press(pos,.05,"Dialogue")
                if ok then return true end
                return false
            end
        end
    end
    say("Dialogue • no clear input area")
end
function trainers.advanceBattle()
    if not (trainers.hunt.session or opt.ending or opt.sideQuest or trainers.on) or not ready() or os.clock()<busyUntil then return false end
    if visible(at(mainUI("ConfirmBox_Ui"),"Box")) or visible(mainUI("AniCellSelect_Ui"))
        or visible(at(pg,"Battle","SwapBattle","Main","Overview")) then return false end
    local level=at(pg,"Battle","LevelUp_Ui")
    local notice=at(pg,"BattleNotify")
    if (visible(level) and advance(level)) or (visible(notice) and advance(notice)) then return true end
    local bubble=at(pg,"World","DialogueBubble","Bubble")
    if inBattle() and visible(bubble) then trainers.continueText(bubble); return true end
    for _,screen in ipairs(pg:GetChildren()) do
        if screen:IsA("ScreenGui") and screen.Enabled and (inBattle() or screen.Name:lower():find("battle") or screen.Name:lower():find("levelup")) then
            local btn=at(screen,"Continue")
            if usable(btn) and visible(at(screen,"Hint")) and btn.AbsoluteSize.X>=screen.AbsoluteSize.X*.9 then
                return click(btn,function() return usable(btn) and visible(at(screen,"Hint")) end)
            end
        end
    end
    if inBattle() then
        local b=battleUI()
        if not visible(at(b,"MovePanel")) and not visible(at(b,"Buttons")) and not visible(at(b,"TargetButtons")) then
            for _,name in ipairs({"Continue","ContinueButton","MenuClickCatcher"}) do
                local hit=b and b:FindFirstChild(name,true)
                if usable(hit) then return click(hit) end
            end
        end
    end
    return false
end
local function dialogue()
    local bubble=at(pg,"World","DialogueBubble","Bubble")
    if not visible(bubble) then return false end
    say("Dialogue")
    if trainers.on or opt.sideQuest then
        trainers.continueText(bubble)
    elseif opt.talk then
        local skip=at(bubble,"Skip")
        if usable(skip) then click(skip) else advance(bubble.Parent) end
    end
    return true
end
local moveScorer
local chooseSoftMove
function trainers.doubleUI(b)
    local screen=at(pg,"DoublesBattleScreen")
    local moves,slot,targets,fight
    for _,root in ipairs({b,screen}) do
        if root and visible(root) then
            for i=1,2 do
                local m=root:FindFirstChild("DoublesMovePanel_slot"..i,true)
                if visible(m) and not moves then moves,slot=m,i end
            end
            for _,v in ipairs(root:GetDescendants()) do
                if v.Name=="TargetButtons" and visible(v) then targets=v end
                if v.Name=="Fight" and usable(v) then fight=v end
            end
        end
    end
    return moves,slot,targets,fight
end
local function battleStep()
    local b=battleUI()
    local function readKind()
        if player:GetAttribute("InRaid")==true then return "raid" end
        return string.lower(tostring(player:GetAttribute("BattleKind")))
    end
    local kind=readKind()
    local macro=kind=="raid" and trainers.hunt.session
    local automatic=opt.battle or macro
    if kind~="double" and kind~="raid" and kind~="wild" and kind~="horde" and kind~="trainer" and kind~="story" and kind~="npc" then say("Manual battle"); return end
    local enemy=currentTarget()
    local dual=kind=="double"
    if kind=="horde" and selectedInGroup() then say("Selected target in horde • catch manually"); return end
    if not visible(b) or (not dual and enemy and enemy:GetAttribute("BattleEnding")) then
        say("Waiting for transition")
        if opt.ending or opt.sideQuest or trainers.on then
            if not advance(at(pg,"Battle","LevelUp_Ui")) then advance(at(pg,"BattleNotify")) end
        end
        return
    end
    if not (automatic or opt.catch or #picks()>0) then say("Manual battle"); return end
    local panel=at(b,"EnemyPanel")
    if dual and not visible(panel) then panel=at(b,"EnemyPanel2") end
    if (kind~="raid" and kind~="horde" and not visible(panel)) or os.clock()-seenAt<1.4 then say("Waiting for opponent"); return end
    local function readRarity()
        if dual then
            for _,key in ipairs({"EnemyPanel","EnemyPanel2"}) do
                local foe=at(b,key)
                if visible(foe) then
                    if foe:GetAttribute("Shiny") or foe:GetAttribute("IsShiny") then return "shiny" end
                    for _,icon in ipairs(foe:GetDescendants()) do
                        if icon:IsA("GuiObject") and icon.Name:lower():find("shiny",1,true) and visible(icon) then return "shiny" end
                    end
                end
            end
            for _,m in ipairs(world:GetChildren()) do
                if m:IsA("Model") and m:GetAttribute("BattleOwner")==player.UserId and m:GetAttribute("ScoutSpecies")~=nil
                    and not m:GetAttribute("BattleFainted") and identify(m,nil)=="shiny" then return "shiny" end
            end
            return "unknown"
        end
        if kind=="horde" then return groupRarity(panel) end
        return identify(enemy,panel)
    end
    local function confirmedForBattle(value)
        return enemy~=nil and (verified==enemy or
            (kind=="wild" and enemy.Name=="Pirate Hunter" and value=="unknown"))
    end
    local rarity=readRarity()
    if kind=="horde" and rarity=="unknown" then say("Checking horde"); return end
    local action=decision(kind,rarity,confirmedForBattle(rarity),opt)
    if enemy and enemy:GetAttribute("BattleCaught") then pendingThrow=nil; throwHistory[enemy]=nil; return end
    local wanted=kind=="wild" and selected(enemy)
    if wanted then action="catch" end
    local function stillHere()
        return inBattle() and (dual or (opponent()==enemy and (not enemy or not enemy:GetAttribute("BattleEnding"))))
            and lastBattle==player:GetAttribute("BattleActivityAt") and readKind()==kind
    end
    local moves=at(b,"MovePanel")
    local slot,dualTargets,dualFight
    if dual then
        local live
        live,slot,dualTargets,dualFight=trainers.doubleUI(b)
        moves=live or moves
    end
    if action=="protect" then say("Shiny • attacks paused"); return end
    if action=="catch" then
        say(wanted and "Catching "..enemy.Name or "Shiny • one catch attempt only")
        local ball=rarity=="shiny" and opt.shinyCell or opt.catchCell
        local ballName=trainers.cellLabels and trainers.cellLabels[ball]
        if not ballName then say("Select a valid Catch Ball"); return end
        local previous=throwHistory[enemy]
        if previous then
            if previous.shiny or rarity=="shiny" then
                say("Shiny protected • one ball attempted")
                return
            end
            local controls=usable(at(b,"Buttons","Catch")) or usable(at(moves,"BackBtn")) or visible(mainUI("AniCellSelect_Ui"))
            if not controls then previous.busy=true end
            local elapsed=os.clock()-previous.at
            if elapsed<2 or not controls or (not previous.busy and elapsed<8) then
                say("Waiting for next catch turn")
                return
            end
            throwHistory[enemy]=nil
            pendingThrow=nil
        end
        local function canCatch() return stillHere() and (selected(enemy) or (opt.catch and identify(enemy,panel)=="shiny")) end
        local picker=mainUI("AniCellSelect_Ui")
        local remote=at(game:GetService("ReplicatedStorage"),"Remotes","BattleRemotes","Battle_ThrowBall")
        if not remote or not remote:IsA("RemoteEvent") then say("Battle_ThrowBall unavailable"); return end
        if not canCatch() or not ready() then return end
        if pendingThrow and pendingThrow.enemy~=enemy then pendingThrow=nil end
        if opt.weaken and wanted and rarity=="normal" and not visible(picker) then
            local hp,max=soften.hp(panel)
            if not hp or hp<=0 then say("Waiting for HP"); return end
            if not soften.state or soften.state.enemy~=enemy then
                soften.state={enemy=enemy,tried={},wait=0}
            end
            local s=soften.state
            if os.clock()<s.wait then return end
            if hp and hp*100>max*opt.catchHP then
                local function guard()
                    return opt.weaken and not paused and canCatch() and selected(enemy) and identify(enemy,panel)=="normal"
                        and soften.hp(panel)==hp and not enemy:GetAttribute("BattleCaught")
                end
                local ok,handled=pcall(chooseSoftMove,b,panel,enemy,moves,s,hp,max,guard)
                if ok and handled then return end
                if not ok then say("Weaken failed • "..tostring(handled)); return end
                if not canCatch() then return end
            end
        end
        if not visible(picker) and not usable(at(b,"Buttons","Catch")) and not usable(at(moves,"BackBtn")) then
            say("Waiting to throw "..ballName)
            return
        end
        if enemy:GetAttribute("BattleCaught") or not canCatch() then return end
        pendingThrow={enemy=enemy,at=os.clock()}
        throwHistory[enemy]={at=pendingThrow.at,shiny=rarity=="shiny"}
        local ok,err=pcall(function() remote:FireServer(ball) end)
        local record=getgenv().AquaCombatRecord
        if type(record)=="function" then pcall(record,remote.Name,ok,err,ball) end
        if not ok then throwHistory[enemy]=nil; pendingThrow=nil; say(ballName.." throw failed"); warn("[Aqua Catch] "..tostring(err)); return end
        print("[Aqua Catch] Battle_ThrowBall "..ball.." sent")
        say(ballName.." thrown • awaiting confirmation")
        return
    end
    if not automatic then say("Manual battle • watching for shinies"); return end
    if action=="verify" then say("Unverified shiny • F7 confirms normal"); return end
    if action~="fight" or visible(mainUI("AniCellSelect_Ui")) then say("Waiting for your choice"); return end
    local function safe()
        if (kind=="wild" and selected(enemy)) or (kind=="horde" and selectedInGroup()) then return false end
        if not stillHere() or not automatic or (kind~="raid" and kind~="horde" and not visible(panel)) then return false end
        local latest=readRarity()
        return decision(kind,latest,confirmedForBattle(latest),opt)=="fight"
    end
    if visible(moves) and recovery.empty(moves) then recovery.requestSwap() end
    if recovery.pp or recovery.swap then
        local swap=at(b,"Buttons","Animon")
        if usable(swap) then click(swap,safe) else click(at(moves,"BackBtn") or at(b,"Back"),safe) end
        say("Out of PP • switching teammates")
        return
    end
    local targets=dualTargets or at(b,"TargetButtons")
    if visible(targets) then
        for i=1,6 do
            local btn=at(targets,"Target"..i)
            if usable(btn) then
                say("Target "..i)
                click(btn,function() return safe() and usable(btn) end)
                return
            end
        end
        say("Waiting for a live target")
        return
    end
    local list={}
    local scoreMove=moveScorer(b,slot)
    for i=1,4 do
        local v=at(moves,"Move"..i)
        if usable(v) then
            local fallback,low,high=scoreMove(v)
            if dual then
                -- Target buttons use screen order. Score the first remaining foe.
                local base,lo,hi=scoreMove(v,panel)
                if lo then fallback,low,high=base,lo,hi end
            end
            table.insert(list,{button=v,pp=movePP(v) or 0,fallback=fallback,low=low,high=high})
        end
    end
    if #list>0 then
        local move,sent
        if macro then move,sent=trainers.hunt.pick(moves,list) else move=bestMove(list) end
        if not move then say("No usable attack • check PP or immunity"); return end
        say("Using "..tostring(move:GetAttribute("MoveId")))
        if click(move,function() return safe() and (movePP(move) or 0)>0 end) and sent then sent() end
    else
        say("Waiting for Fight")
        click(dualFight or at(b,"Buttons","Fight"),safe)
    end
end

local items,bushes={},{}
local map,added,anchor,lockedArea=nil,nil,nil,nil
local pickupTarget,pickupUntil
trainers.caves={"Cave 1 - Cave Entrance","Cave 2 - Cave Depths","Cave 3 - Cursed King's Lair"}
function trainers.caveLabel(id)
    local n=id:match("^Cave([123])$")
    return n and trainers.caves[tonumber(n)]
end
function trainers.caveSelected()
    return opt.farm and not trainers.on and not opt.sideQuest and table.find(trainers.caves,opt.area)
end
local function index(x)
    if x:IsA("ClickDetector") or (x:IsA("ProximityPrompt") and x.ActionText=="Interact") then
        local model=x.Parent
        while model and model~=map do
            local name=model.Name:lower():gsub("%W","")
            if (model:IsA("Model") or model:IsA("BasePart")) and (name:match("anicell$") or name:match("starcandy$") or name:match("^pickup") or name:match("^itemdrop")) then
                local entry=items[model] or {}
                entry[x.ClassName]=x
                items[model]=entry
                break
            end
            model=model.Parent
        end
    elseif x.Parent and x.Parent.Name=="WildEncounters" and x:IsA("PVInstance") then
        local section=x.Parent.Parent
        local id=x.Name:gsub("%s*%(G%d+%)$","")
        bushes[x]=trainers.caveLabel(id) or ({Sewers1="Shibuya Sewers",Route2Grass="Dawn Island",["Seaweed Grass"]="Route 3"})[id] or (section and section.Name or "Map")
    end
end
local function updateMap()
    local m=currentMap()
    if map==m then return end
    if added then added:Disconnect(); added=nil end
    map,items,bushes,anchor,lockedArea=m,{},{},nil,nil
    if m then
        added=m.DescendantAdded:Connect(index)
        for _,x in ipairs(m:GetDescendants()) do index(x) end
    end
end
local function where(x)
    if not x then return nil end
    if x:IsA("Attachment") then return x.WorldPosition end
    if x:IsA("PVInstance") then return x:GetPivot().Position end
    return nil
end
local route,step,goal,moving,serial=nil,1,nil,false,0
local issued,issuedAt,lastPos,lastProgress,planning=nil,0,nil,0,false
local function halt()
    if moving then
        local root,h=rig()
        if h and root then h:MoveTo(root.Position) end
    end
    if goal then serial=serial+1 end
    goal,route,issued,moving,planning=nil,nil,nil,false,false
end
local function flat(a,b)
    local d=a-b
    return math.sqrt(d.X*d.X+d.Z*d.Z)
end
local function drivePath(root,h,now)
    if not goal or (planning and not route) then return end
    local pos=root.Position
    if flat(pos,lastPos)>1 then lastPos,lastProgress=pos,now end
    while route and route[step] do
        local v=route[step]
        if math.abs(v.Position.Y-pos.Y)>6 or flat(v.Position,pos)>math.clamp(h.WalkSpeed*0.14,2,4) then break end
        if v.Action==Enum.PathWaypointAction.Jump then h.Jump=true end
        step=step+1
    end
    local point=route and route[step]
    local targetPos=point and point.Position or goal
    if not issued or (targetPos-issued).Magnitude>0.25 or now-issuedAt>2 or (h.WalkToPoint-targetPos).Magnitude>1 then
        if point and point.Action==Enum.PathWaypointAction.Jump then h.Jump=true end
        issued,issuedAt,moving=targetPos,now,true
        h:MoveTo(targetPos)
    end
end
local function go(root,h,to,strict)
    local now=os.clock()
    local changed=not goal or (to-goal).Magnitude>1
    if changed or (not planning and now-lastProgress>1.2) then
        serial=serial+1
        local seq=serial
        if changed then route=nil; if moving then h:MoveTo(root.Position); moving=false; issued=nil end end
        goal,lastPos,lastProgress,planning=to,root.Position,now,true
        local from=root.Position
        task.spawn(function()
            local path=Paths:CreatePath({AgentRadius=2,AgentHeight=5,AgentCanJump=true,WaypointSpacing=7})
            local ok=pcall(function() path:ComputeAsync(from,to) end)
            if seq==serial and active then
                planning=false
                if ok and path.Status==Enum.PathStatus.Success then
                    route,step=path:GetWaypoints(),2
                    while route[step] and route[step+1] and flat(route[step+1].Position,root.Position)<flat(route[step].Position,root.Position) do step=step+1 end
                elseif strict then
                    strict()
                    halt()
                end
            end
            path:Destroy()
        end)
    end
    drivePath(root,h,now)
end
local tickAt=0
connect(Run.Heartbeat,function()
    if not active or not goal or os.clock()<tickAt then return end
    tickAt=os.clock()+0.05
    local root,h=rig()
    if paused or not root or not h or inBattle() or not ready() or opt.fly or h.WalkSpeed<=0 or root.Anchored then
        halt()
        return
    end
    drivePath(root,h,os.clock())
end)
local nextKey=0
local function interact(prompt)
    if not ready() or os.clock()<nextKey or not prompt or prompt.KeyboardKeyCode~=Enum.KeyCode.E then return end
    nextKey=os.clock()+2
    if not supported or not virtual or UIS:IsKeyDown(Enum.KeyCode.E) then return end
    virtual:SendKey(true,Enum.KeyCode.E,false)
    task.wait(0.075)
    virtual:SendKey(false,Enum.KeyCode.E,false)
end
local bush,avoid,stuckAt,tries=nil,nil,0,{}
function trainers.stop()
    trainers.shore=nil; trainers.shoreTries=0; trainers.sailing=nil; trainers.shoreClick=nil
    trainers.on=false
    trainers.target=nil
end
function trainers.groups(m)
    local groups={}
    local function add(g) if g then table.insert(groups,g) end end
    add(at(m,"NPCs","Trainers"))
    add(at(m,"Section(Route3)","Trainers"))
    return groups
end
function trainers.belongs(m,npc)
    for _,g in ipairs(trainers.groups(m)) do
        if npc:IsDescendantOf(g) then return true end
    end
    return false
end
function trainers.list(m)
    local result={}
    for _,g in ipairs(trainers.groups(m)) do
        for _,v in ipairs(g:GetDescendants()) do
            if trainers.valid(v) then table.insert(result,v) end
        end
    end
    return result
end
function trainers.label(v)
    if v:FindFirstAncestor("Section(Route3)") then
        return "Route 3 / "..(v:GetAttribute("TrainerName") or v.Name).." ("..v.Name..")"
    end
    return v.Parent.Name.." / "..v.Name
end
function trainers.valid(v)
    if not v:IsA("Model") or not (v:GetAttribute("TrainerParty") or v:GetAttribute("TrainerSpeciesId")) or not v:FindFirstChild("HumanoidRootPart") then return false end
    local d=v:FindFirstChildWhichIsA("ClickDetector",true)
    return d and d.MaxActivationDistance>0
end
function trainers.rematch(box)
    local npc=trainers.target
    if not npc and trainers.on and not inBattle() then
        local m=currentMap()
        local r=rig()
        if m and r and m.Name==trainers.zone then
            for _,candidate in ipairs(trainers.list(m)) do
                if (candidate.HumanoidRootPart.Position-r.Position).Magnitude<10 and table.find(opt.npcChoices[m.Name] or {},trainers.label(candidate)) then
                    if npc then say("Multiple trainers nearby"); return end
                    npc=candidate
                end
            end
            trainers.target=npc
        end
    end
    if os.clock()<(trainers.yesUntil or 0) then return end
    local yes=at(box,"YesButton")
    local function allowed()
        local q=at(box,"QuestionPanel","Question")
        local m=currentMap()
        return trainers.on and npc and trainers.target==npc and not recovery.pending and not inBattle()
            and m and m.Name==trainers.zone and trainers.belongs(m,npc)
            and table.find(opt.npcChoices[m.Name] or {},trainers.label(npc))~=nil
            and visible(q) and q:IsA("TextLabel")
            and q.Text:upper():match("^%s*REMATCH%s*%?%s*$")~=nil
            and usable(yes)
    end
    if not allowed() then say("Manual confirmation required"); return end
    trainers.nextAt=os.clock()+6
    trainers.noteResponse("rematch prompt")
    say("Confirming rematch • "..npc.Name)
    if click(yes,allowed) then
        trainers.debug("NPC","yes","Rematch Yes sent • "..npc.Name)
        trainers.yesUntil=os.clock()+1.6
        trainers.nextAt=os.clock()+10
    elseif not trainers.pressing and os.clock()>=busyUntil then
        trainers.debug("NPC","blockedYes","Rematch button blocked • waiting for a clear spot",true)
    end
end
function trainers.prompt(box)
    if not visible(box) or paused then return false end
    local q=box:FindFirstChild("Question",true)
    if not visible(q) or not q:IsA("TextLabel") then return false end
    local line=q.Text:upper():match("^%s*(.-)%s*$")
    local function unchanged()
        return not paused and visible(q) and q.Text:upper():match("^%s*(.-)%s*$")==line
    end
    if line=="SWAP ANIMON?" and inBattle() and (opt.battle or opt.swap) then
        local b=battleUI()
        local hp=at(b,"PlayerPanel","HPNumbers")
        local empty=recovery.empty(at(b,"MovePanel"))
        local swap=(hp and hp.Text:match("^%s*0%s*/")) or empty
        if empty then recovery.requestSwap() end
        say(swap and "Switching • fainted or out of PP" or "Keeping current Animon")
        click(at(box,swap and "YesButton" or "NoButton"),function() return unchanged() and inBattle() end)
        return true
    end
    local function boarding()
        return (trainers.on or trainers.wildSea()) and trainers.shore and trainers.shore==currentMap() and not inBattle()
            and player.Character and not player.Character:GetAttribute("Surfing")
    end
    if boarding() and (line=="SURF?" or line=="USE SURF?" or line=="WOULD YOU LIKE TO SURF?") then
        click(at(box,"YesButton"),function() return unchanged() and boarding() end)
        trainers.nextAt=os.clock()+3
        say("Waiting for Surf")
        return true
    end
    return false
end
function trainers.clickWater(map,water,root,point)
    local cam=world.CurrentCamera
    if not cam or not supported or not virtual or not ready() or os.clock()<busyUntil then return false end
    local params=RaycastParams.new()
    params.FilterType=Enum.RaycastFilterType.Exclude
    params.FilterDescendantsInstances={player.Character,map.Surf.ShoreWalls,map.Surf.OceanBlockers}
    for _,dx in ipairs({0,-4,4,-8,8}) do
        for _,dz in ipairs({-8,-11,-14}) do
            local target=Vector3.new(root.Position.X+dx,point.Y,root.Position.Z+dz)
            local pt,on=cam:WorldToViewportPoint(target)
            if on and pt.Z>0 then
                local pixel=Vector2.new(pt.X,pt.Y)
                local ui=pixel-Gui:GetGuiInset()
                local blocked=false
                if panelShown and menuFrame and menuFrame.Visible then
                    local off=ui-menuFrame.AbsolutePosition
                    local size=menuFrame.AbsoluteSize
                    blocked=off.X>=0 and off.Y>=0 and off.X<size.X and off.Y<size.Y
                end
                for _,v in ipairs(pg:GetGuiObjectsAtPosition(ui.X,ui.Y)) do
                    if v.Active or v:IsA("GuiButton") then blocked=true; break end
                end
                local hit=not blocked and world:Raycast(cam.CFrame.Position,(target-cam.CFrame.Position)*1.2,params)
                if hit and hit.Instance:IsDescendantOf(water) and (hit.Position-root.Position).Magnitude<18 then
                    busyUntil=os.clock()+.65
                    local ok=trainers.press(pixel,.07,"Surf")
                if ok then return true end
                end
            end
        end
    end
    return false
end
function trainers.wildSea()
    if not opt.farm or trainers.on or opt.fly or opt.sideQuest then return false end
    if opt.area=="Route 3" then return true end
    if opt.area~="Nearest" and opt.area~="Lock Area" then return false end
    return player:GetAttribute("CurrentMap")=="Map3(DawnIsland)" and (trainers.seaFarm or
        (player.Character and player.Character:GetAttribute("Surfing")==true))

end
function trainers.startSurf(map,root,h)
    if player.Character:GetAttribute("Surfing")==true then
        trainers.shore=nil
        trainers.shoreClick=nil
        trainers.shoreTries=0
        return true
    end
    local water=at(map,"Surf","OceanWater")
    if not water then say("Waiting for ocean"); trainers.nextAt=os.clock()+2; return false end
    trainers.shore=map
    trainers.sailing=nil
    local pending=trainers.shoreClick
    if pending then
        trainers.shoreClick=nil
        local detector=at(water,"ClickDetector")
        local dist=(root.Position-pending).Magnitude
        local attempt=trainers.shoreTries or 1
        local sent=false
        if attempt~=2 and detector and dist<=math.min(14,detector.MaxActivationDistance) then
            local ok,result=pcall(fireclickdetector,detector)
            sent=ok and result~=false
            if not sent then trainers.debug("Surf","detector","Water click failed • "..tostring(result),true) end
        end
        if sent or (dist<=18 and trainers.clickWater(map,water,root,pending)) then
            trainers.nextAt=os.clock()+7
            trainers.debug("Surf","water"..attempt,(sent and "Detector" or "Virtual click").." • waiting for Surf • "..attempt.."/3")
            say("Surf • waiting for water prompt")
            return false
        end
        trainers.debug("Surf","miss",string.format("Water click unavailable • %.1f studs",dist),true)
    end
    local n= trainers.shoreTries or 0
    if n>=3 then
        if not trainers.surfWarned then trainers.debug("Surf","timeout","Surf not confirmed after 3 attempts",true); trainers.surfWarned=true end
        say("Surf not confirmed • waiting for Surf or restart Auto NPC")
        trainers.nextAt=os.clock()+3
        return false
    end
    trainers.surfWarned=nil
    trainers.shoreTries=n+1
    trainers.nextAt=os.clock()+8
    local x=({-282,-305,-318})[n+1]
    local z=({103,97,95})[n+1]
    local params=RaycastParams.new()
    params.FilterType=Enum.RaycastFilterType.Exclude
    params.FilterDescendantsInstances={player.Character,map.Surf.ShoreWalls,map.Surf.OceanBlockers}
    local land=world:Raycast(Vector3.new(x,25,z),Vector3.new(0,-25,0),params)
    local sea=world:Raycast(Vector3.new(x,25,z-15),Vector3.new(0,-25,0),params)
    if not land or not land.Instance.CanCollide or land.Normal.Y<.8 or not sea or not sea.Instance:IsDescendantOf(water) then
        say("Waiting for Route 3 shore"); return false
    end
    local pos=land.Position+Vector3.new(0,3,0)
    root.CFrame=CFrame.lookAt(pos,Vector3.new(x,pos.Y,z-15))
    root.AssemblyLinearVelocity=Vector3.zero
    h:MoveTo(sea.Position)
    trainers.shoreClick=sea.Position
    trainers.nextAt=os.clock()+1.1
    say("Entering Surf • "..(n+1).."/3")
    return false
end
-- Follow Route 3 in short steps. Never reposition an active surfer.
function trainers.sail(root,h,npc)
    local part=npc.HumanoidRootPart
    local dest=part.Position
    local here=root.Position
    local now=os.clock()
    local state=trainers.sailing
    if not state or state.npc~=npc then
        state={npc=npc,last=here,at=now}
        trainers.sailing=state
    end
    local distance=flat(here,dest)
    if distance<=9 then
        h:MoveTo(here)
        trainers.sailing=nil
        trainers.target,trainers.clicks=npc,0
        trainers.nextAt=now+.2
        return
    end
    if flat(here,state.last)>4 then state.last,state.at=here,now end
    if now-state.at>10 then
        state.aim=nil
        say("Surf stalled • move into open water")
        trainers.nextAt=now+1
        return
    end
    local aim=dest
    local route={{-400,0},{-570,-95},{-730,-180},{-840,-305},{-1150,-255},{-1430,-140},{-1650,-80},{-1940,-80},{-2210,55}}
    local direction=dest.X<here.X and 1 or -1
    for i=1,#route do
        local point=route[direction==1 and i or #route+1-i]
        if (here.X-point[1])*direction>20 and (point[1]-dest.X)*direction>35 then
            aim=Vector3.new(point[1],here.Y,point[2])
            break
        end
    end
    local delta=Vector3.new(aim.X-here.X,0,aim.Z-here.Z)
    state.aim=here+delta
    state.expires=now+.8
    trainers.nextAt=now+.3
    say("Surf • "..npc.Name.." • "..math.floor(distance).." studs")
end
connect(game:GetService("RunService").PreSimulation,function()
    local wild=trainers.wildSea()
    local state=wild and trainers.weed or trainers.sailing
    if not state or not state.aim or not active or paused or travelling or os.clock()>state.expires then return end
    if wild then
        if not state.patch or not state.patch.Parent or recovery.pending or player:GetAttribute("CurrentMap")~="Map3(DawnIsland)" then return end
    elseif not trainers.on or not state.npc.Parent or player:GetAttribute("CurrentMap")~=trainers.zone then return end
    local c=player.Character
    if not c or not c:GetAttribute("Surfing") or player:GetAttribute("InBattle") or player:GetAttribute("InCutscene")
        then return end
    local root=at(c,"HumanoidRootPart")
    local velocity=at(root,"LinearVelocity")
    if not velocity or not at(root,"SurfAttachment") or root.Anchored or velocity.RelativeTo~=Enum.ActuatorRelativeTo.World then return end
    local offset=state.aim-root.Position
    local flatDelta=Vector3.new(offset.X,0,offset.Z)
    local dist=flatDelta.Magnitude
    local stopAt=wild and 0.5 or 5
    velocity.VectorVelocity=dist>stopAt and flatDelta.Unit*math.min(28,(dist-stopAt)*4) or Vector3.zero
end)
function trainers.noteResponse(stage)
    local npc=trainers.target
    if not npc or not npc.Parent then return end
    local key=npc:GetFullName()
    if not trainers.seen[key] then
        trainers.seen[key]=true
        trainers.debug("NPC","reply"..key,npc.Name.." • "..stage)
    end
end
function trainers.screenHit(npc,hit)
    local cam=world.CurrentCamera
    if not cam or not supported or not virtual then return false,"virtual input unavailable" end
    local params=RaycastParams.new()
    params.FilterType=Enum.RaycastFilterType.Exclude
    params.FilterDescendantsInstances={player.Character}
    for _,part in ipairs({hit,npc:FindFirstChild("Head"),npc.HumanoidRootPart}) do
        local pt,on=cam:WorldToViewportPoint(part.Position)
        if on and pt.Z>0 then
            local pixel=Vector2.new(pt.X,pt.Y)
            local ui=pixel-Gui:GetGuiInset()
            local blocked=false
            if panelShown and menuFrame and menuFrame.Visible then
                local d=ui-menuFrame.AbsolutePosition
                blocked=d.X>=0 and d.Y>=0 and d.X<menuFrame.AbsoluteSize.X and d.Y<menuFrame.AbsoluteSize.Y
            end
            for _,obj in ipairs(pg:GetGuiObjectsAtPosition(ui.X,ui.Y)) do
                if obj.Active or obj:IsA("GuiButton") then blocked=true; break end
            end
            local ray=not blocked and world:Raycast(cam.CFrame.Position,(part.Position-cam.CFrame.Position)*1.05,params)
            if ray and ray.Instance:IsDescendantOf(npc) and trainers.target==npc and not inBattle() then
                busyUntil=os.clock()+.75
                return trainers.press(pixel,.07,"NPC "..npc.Name),"virtual press failed"
            end
        end
    end
    return false,"NPC off screen or covered • face the trainer and clear the menu"
end
function trainers.interact(npc,detector,hit,dist)
    local attempt=trainers.clicks+1
    local prefix=("%s • %.1f/%.1f studs • attempt %d/3 • "):format(npc.Name,dist,detector.MaxActivationDistance,attempt)
    if not ready() or os.clock()<busyUntil or trainers.pressing or UIS:IsMouseButtonPressed(Enum.UserInputType.MouseButton1) then
        trainers.debug("NPC","busy",prefix.."waiting for input",true)
        trainers.nextAt=os.clock()+.5
        return
    end
    trainers.clicks=attempt
    trainers.nextAt=os.clock()+4
    local ok,result,method
    if attempt<=2 then
        method="ClickDetector (single argument)"
        ok,result=pcall(function() return fireclickdetector(detector) end)
    else
        method="visible NPC"
        ok,result=trainers.screenHit(npc,hit)
    end
    if not ok or result==false then
        trainers.debug("NPC","fail"..attempt,prefix..method.." failed • "..tostring(result),true)
        trainers.nextAt=os.clock()+1
    else
        trainers.debug("NPC","try"..attempt,prefix..method.." • waiting for dialogue or battle")
    end
    say("Talking to "..npc.Name.." • "..attempt.."/3")
end
trainers.retryNPC=setmetatable({},{__mode="k"})
function trainers.step(root,h)
    halt()
    local now=os.clock()
    local map=currentMap()
    if not map or root.Anchored or h.WalkSpeed<=0 or player:GetAttribute("InCutscene") or player:GetAttribute("InRaid") then
        trainers.nextAt=now+2
        return
    end
    if map.Name~=trainers.zone or opt.fly then trainers.stop(); say("Auto NPC stopped • map changed or Fly enabled"); return end
    if now<trainers.nextAt then return end
    if #trainers.groups(map)==0 then say("Waiting for trainers"); trainers.nextAt=now+3; return end
    local npc=trainers.target
    if npc and npc:GetAttribute("Swimming") and not player.Character:GetAttribute("Surfing") then
        trainers.seen[npc:GetFullName()]=nil
        trainers.target=nil
        trainers.nextAt=now+2
        return
    end
    if npc then
        local detector=npc:FindFirstChildWhichIsA("ClickDetector",true)
        if trainers.belongs(map,npc) and detector and npc:FindFirstChild("HumanoidRootPart") then
            local hit=detector.Parent:IsA("BasePart") and detector.Parent or npc.HumanoidRootPart
            local dist=(root.Position-hit.Position).Magnitude
            if trainers.seen[npc:GetFullName()] then
                trainers.target=nil
                return
            end
            if dist<=detector.MaxActivationDistance and trainers.clicks<3 then
                trainers.interact(npc,detector,hit,dist)
                return
            end
            trainers.retryNPC[npc]=now+8
            trainers.debug("NPC","miss"..npc.Name,("%s • no response after %d attempts • %.1f/%.1f studs • retry in 8s"):format(npc.Name,trainers.clicks,dist,detector.MaxActivationDistance),true)
        else
            trainers.debug("NPC","lost","Trainer, root or ClickDetector missing • "..npc.Name,true)
        end
        trainers.target=nil
    end
    local best,distance,retry
    for _,v in ipairs(trainers.list(map)) do
        if table.find(opt.npcChoices[map.Name] or {},trainers.label(v)) and not trainers.seen[v:GetFullName()] then
            local part=v:FindFirstChild("HumanoidRootPart")
            local detector=v:FindFirstChildWhichIsA("ClickDetector",true)
            if part and detector and detector.MaxActivationDistance>0 then
                local d=(part.Position-root.Position).Magnitude
                if (trainers.retryNPC[v] or 0)>now then retry=true
                elseif not distance or d<distance then best,distance=v,d end
            end
        end
    end
    if not best then
        if retry then say("NPC • waiting to retry"); trainers.nextAt=now+1; return end
        if not next(trainers.seen) then
            say("No available trainers • retrying in 5s")
            trainers.nextAt=now+5
            return
        end
        if opt.repeatNPC then
            trainers.seen={}
            trainers.nextAt=now+opt.npcDelay
            say("NPC • scanning again in "..opt.npcDelay.."s")
        else
            trainers.stop()
            say("Trainer round complete")
        end
        return
    end
    local sea=best:GetAttribute("Swimming")==true and best:FindFirstAncestor("Section(Route3)")
    if sea then
        if trainers.startSurf(map,root,h) then trainers.sail(root,h,best) end
        return
    end
    trainers.nextAt=now+1.5
    local part=best.HumanoidRootPart
    local pos=(part.CFrame*CFrame.new(0,0,-4)).Position
    local params=RaycastParams.new()
    params.FilterDescendantsInstances={player.Character,best}
    params.RespectCanCollide=true
    local ground=world:Raycast(pos+Vector3.new(0,2,0),Vector3.new(0,-10,0),params)
    if not ground or ground.Normal.Y<0.6 then trainers.retryNPC[best]=now+8; trainers.debug("NPC","ground"..best.Name,"No safe ground • "..best.Name,true); return end
    trainers.target,trainers.clicks=best,0
    local stand=ground.Position+Vector3.new(0,3,0)
    root.CFrame=CFrame.lookAt(stand,Vector3.new(part.Position.X,stand.Y,part.Position.Z))
    root.AssemblyLinearVelocity=Vector3.zero
    say("Approaching trainer • "..best.Name)
end
function trainers.weedStep(root,h)
    halt()
    if not map or map.Name~="Map3(DawnIsland)" then say("Route 3 • travel to Dawn Island first"); return end
    local now=os.clock()
    if player:GetAttribute("InCutscene") or root.Anchored then return end
    trainers.seaFarm=true
    if not player.Character:GetAttribute("Surfing") then
        trainers.weed=nil
        if now>=trainers.nextAt then trainers.startSurf(map,root,h) end
        return
    end
    trainers.startSurf(map,root,h)
    local pos=root.Position
    local state=trainers.weed
    if not state then state={}; trainers.weed=state end
    local patch=state.patch
    if patch and (not patch:IsDescendantOf(map) or now>state.deadline or flat(state.aim or where(patch),pos)<3) then
        if patch.Parent and flat(where(patch),pos)<3 then state.center=state.center or where(patch) end
        state.previous=patch
        state.patch=nil
        state.aim=nil
    end
    if not state.patch then
        local closest=math.huge
        for obj,area in pairs(bushes) do
            if area=="Route 3" and obj:IsDescendantOf(map) and obj~=state.previous then
                local pt=where(obj)
                local dist=flat(pt,pos)
                if dist<closest and (not state.center or flat(pt,state.center)<=opt.range) then
                    closest=dist
                    state.patch=obj
                end
            end
        end
        if not state.patch and state.previous and state.previous:IsDescendantOf(map) then
            state.patch=state.previous
            state.sign=-(state.sign or 1)
        else state.sign=nil end
        if not state.patch then say("Waiting for Route 3 seaweed"); return end
        state.deadline=now+math.max(9,closest<math.huge and closest/15+5 or 9)
    end
    local target=where(state.patch)
    if state.sign then target=target+Vector3.new(state.sign*5,0,0) end
    state.aim=target
    state.expires=now+.8
    say("Route 3 • seaweed • "..math.floor(flat(pos,target)).." studs")
end
function trainers.caveStep(root,h)
    if map.Name~="Map1(Route1Cave)" then halt(); say("Enter Sukuna Cave first"); return end
    local now=os.clock()
    local state=trainers.caveState
    if not state or state.map~=map or state.area~=opt.area then
        halt()
        state={map=map,area=opt.area,nextAt=0,attempts=0}
        trainers.caveState=state
    end
    local pos=root.Position
    local patch,dist=nil,math.huge
    for obj,area in pairs(bushes) do
        if area==opt.area and obj:IsDescendantOf(map) then
            local d=(where(obj)-pos).Magnitude
            if d<dist then patch,dist=obj,d end
        end
    end
    if not patch then
        halt()
        say("Loading "..opt.area)
        trainers.debug("Cave","loading"..opt.area,"Waiting for encounter patch • "..opt.area,true)
        return
    end
    local cf,size
    if patch:IsA("BasePart") then cf,size=patch.CFrame,patch.Size
    elseif patch:IsA("Model") then cf,size=patch:GetBoundingBox()
    else halt(); return end
    local params=RaycastParams.new()
    params.RespectCanCollide=true
    params.FilterType=Enum.RaycastFilterType.Exclude
    params.FilterDescendantsInstances={player.Character,patch}
    local function ground(offset)
        local p=cf:PointToWorldSpace(offset)
        local hit=world:Raycast(p+Vector3.new(0,7,0),Vector3.new(0,-21,0),params)
        if hit and hit.Normal.Y>.6 then return hit.Position end
    end
    local center=ground(Vector3.zero)
    if not center then halt(); say("Waiting for ground • "..opt.area); return end
    local radius=math.min(opt.range,math.max(5,math.max(size.X,size.Z)*.32))
    local rel=cf:PointToObjectSpace(pos)
    if math.abs(rel.X)>size.X*.5 or math.abs(rel.Z)>size.Z*.5 or math.abs(center.Y-pos.Y)>10 then
        halt()
        if now<state.nextAt or player:GetAttribute("InCutscene") or player:GetAttribute("InIndoorArea") then return end
        if state.attempts>=3 then
            trainers.debug("Cave","return","Position not confirmed • "..opt.area.." • retry in 20s",true)
            state.attempts,state.nextAt=0,now+20
            return
        end
        state.attempts=state.attempts+1
        state.nextAt=now+4
        state.aim=nil
        player.Character:PivotTo(CFrame.new(center+Vector3.new(0,3,0)))
        say("Returning to "..opt.area)
        return
    end
    state.attempts=0
    state.confirmed=player.Character:GetPivot()
    if not state.aim or flat(pos,state.aim)<2.5 or now>state.deadline then
        state.sign=-(state.sign or 1)
        local offset=(size.X>=size.Z and Vector3.new(1,0,0) or Vector3.new(0,0,1))*radius*state.sign
        state.aim=ground(offset) or ground(offset*.5) or center
        state.deadline=now+6
    end
    say("Wild • "..opt.area)
    go(root,h,state.aim)
end
local function navigate(root,h,questArea)
    updateMap()
    if not map then halt(); say("Waiting for map"); return end
    if trainers.wildSea() and not questArea then trainers.weedStep(root,h); return end
    local pos=root.Position
    if opt.collect and not questArea then
        local best,part,pick,object=opt.radius,nil,nil,nil
        local now=os.clock()
        for obj,entry in pairs(items) do
            local x,q=entry.ClickDetector,entry.ProximityPrompt
            if not obj:IsDescendantOf(map) then items[obj]=nil
            elseif now>(tries[obj] or 0) and not obj:FindFirstAncestor("Rooms") and not obj:FindFirstAncestor("BattleScenes") then
                if not x or not x:IsDescendantOf(obj) or x.MaxActivationDistance<=0 then x=q and q.Enabled and q or nil end
                if x and x:IsDescendantOf(obj) and x.MaxActivationDistance>0 then
                    local dst=where(x.Parent) or where(obj)
                    local d=dst and (dst-pos).Magnitude
                    if d and d<=best and math.abs(dst.Y-pos.Y)<12 then best,part,pick,object=d,dst,x,obj end
                end
            end
        end
        if pick then
            if pickupTarget~=object then pickupTarget,pickupUntil=object,now+math.max(6,best/math.max(h.WalkSpeed,1)*2+3) end
            local function skipItem() tries[object]=os.clock()+10; pickupTarget=nil end
            if now>pickupUntil then skipItem(); halt(); return end
            say("Collecting "..object.Name.." • "..math.floor(best).." studs")
            if best>math.min(5,pick.MaxActivationDistance) then go(root,h,part,skipItem) else
                halt()
                skipItem()
                if pick:IsA("ClickDetector") then
                    local ok,err=pcall(fireclickdetector,pick)
                    if not ok then warn("[Aqua Item] "..tostring(err)) end
                elseif pick.Enabled then
                    pick:InputHoldBegin()
                    task.delay(pick.HoldDuration+.08,function() if pick.Parent then pick:InputHoldEnd() end end)
                end
            end
            return
        end
    end
    if pickupTarget then pickupTarget=nil; halt() end
    if not opt.farm and not questArea then halt(); say("Waiting for battle or items"); return end
    if not questArea and trainers.caveSelected() then trainers.caveStep(root,h); return end
    local searchArea=questArea or opt.area
    if anchor and math.abs(anchor.Y-pos.Y)>60 then anchor,bush,avoid,lockedArea=nil,nil,nil,nil end
    anchor=anchor or pos
    local areaFound=false
    for obj,area in pairs(bushes) do
        if obj.Parent and area==searchArea then areaFound=true; break end
    end
    if bush and questArea and bushes[bush]~=questArea then bush=nil end
    if bush and (not bush:IsDescendantOf(map) or os.clock()>stuckAt or (flat(where(bush),pos)<3.5 and math.abs(where(bush).Y-pos.Y)<6)) then
        avoid,bush=bush,nil
    end
    if not bush then
        local best=math.huge
        local velocity=root.AssemblyLinearVelocity*Vector3.new(1,0,1)
        local forward=velocity.Magnitude>2 and velocity.Unit or Vector3.zero
        for obj,area in pairs(bushes) do
            if not obj:IsDescendantOf(map) then bushes[obj]=nil
            elseif (searchArea=="Nearest" or searchArea=="Lock Area" or area==searchArea or (not questArea and not areaFound and area=="Shibuya Sewers")) and (questArea or not lockedArea or area==lockedArea) and (questArea or (where(obj)-anchor).Magnitude<=opt.range) then
                local d=flat(where(obj),pos)
                if obj~=avoid and d>=4 and os.clock()>(tries[obj] or 0) and math.abs(where(obj).Y-pos.Y)<20 then
                    local direction=(where(obj)-pos)*Vector3.new(1,0,1)/d
                    local score=d+math.max(0,14-d)*3+18*(1-forward:Dot(direction))
                    if score<best then best,bush=score,obj end
                end
            end
        end
        stuckAt=os.clock()+math.max(12,best/math.max(h.WalkSpeed,1)*2+4)
    end
    if not bush then halt(); avoid=nil; say("No encounters within range"); return end
    if searchArea=="Lock Area" then lockedArea=bushes[bush] end
    say("Wild • "..bushes[bush])
    local selectedPatch=bush
    local dst=where(bush)
    if bushes[bush]=="Shibuya Sewers" then
        local params=RaycastParams.new()
        params.RespectCanCollide=true
        params.FilterDescendantsInstances={player.Character,bush}
        local floor=world:Raycast(dst+Vector3.new(0,4,0),Vector3.new(0,-12,0),params)
        if floor then dst=floor.Position end
    end
    go(root,h,dst,function()
        tries[selectedPatch]=os.clock()+8
        if bush==selectedPatch then bush=nil end
    end)
end

local savedSpeed,savedHum,collisions,drive,attach=nil,nil,{},nil,nil
local function restoreMove()
    if savedHum and savedHum.Parent then savedHum.WalkSpeed=savedSpeed end
    savedSpeed,savedHum=nil,nil
    for v,old in pairs(collisions) do if v.Parent then v.CanCollide=old end end
    collisions={}
    if drive then drive:Destroy(); drive=nil end
    if attach then attach:Destroy(); attach=nil end
end
local function movement()
    if not (opt.fly or opt.noclip or opt.speed or savedHum or drive or next(collisions)) then return end
    local root,h=rig()
    if not root or not h or not ready() or inBattle() or h.Health<=0 then restoreMove(); return end
    if savedHum and (h~=savedHum or not opt.speed) or drive and (drive.Parent~=root or not opt.fly) or next(collisions) and not opt.noclip then restoreMove() end
    if opt.speed then
        if not savedHum then savedHum,savedSpeed=h,h.WalkSpeed end
        if h.WalkSpeed~=opt.walk then h.WalkSpeed=opt.walk end
    end
    if opt.noclip then
        for _,v in ipairs(root.Parent:GetChildren()) do
            if v:IsA("BasePart") and v.CanCollide then
                collisions[v]=true
                v.CanCollide=false
            end
        end
    end
    if opt.fly then
        if not drive then
            attach=Instance.new("Attachment")
            attach.Parent=root
            drive=Instance.new("LinearVelocity")
            drive.Attachment0=attach
            drive.MaxForce=math.max(1e4,root.AssemblyMass*world.Gravity*4)
            drive.VectorVelocity=Vector3.zero
            drive.Parent=root
        end
        local function key(k) return UIS:IsKeyDown(k) and 1 or 0 end
        local cam=world.CurrentCamera.CFrame
        local dir=cam.LookVector*(key(Enum.KeyCode.W)-key(Enum.KeyCode.S))+cam.RightVector*(key(Enum.KeyCode.D)-key(Enum.KeyCode.A))+Vector3.yAxis*(key(Enum.KeyCode.Space)-key(Enum.KeyCode.LeftControl))
        drive.VectorVelocity=dir/math.max(dir.Magnitude,1)*opt.air
    end
end
local palette={["Mint"]=Color3.fromRGB(86,241,198),["Gold"]=Color3.fromRGB(255,214,92),["Pink"]=Color3.fromRGB(255,143,189),["Blue"]=Color3.fromRGB(114,183,255)}
local labels={}
local function clearTag(p)
    local t=labels[p]
    if t then t.gui:Destroy(); t.outline:Destroy(); labels[p]=nil end
end
local function showPlayers(root)
    for p in pairs(labels) do if not root or not opt.esp or paused or not p.Parent or not p.Character then clearTag(p) end end
    if not root or not opt.esp or paused then return end
    for _,p in ipairs(Players:GetPlayers()) do
        if p~=player then
            local c=p.Character
            local part=at(c,"Head")
            local h=at(c,"Humanoid")
            local d=part and (part.Position-root.Position).Magnitude or math.huge
            if d>opt.limit then clearTag(p) else
                local t=labels[p]
                if not t or t.gui.Adornee~=part then
                    clearTag(p)
                    local gui=Instance.new("BillboardGui")
                    gui.Name="AquaName"
                    gui.Adornee=part
                    gui.Size=UDim2.fromOffset(285,32)
                    gui.StudsOffset=Vector3.new(0,2.8,0)
                    gui.AlwaysOnTop=true
                    gui.Parent=pg
                    local label=Instance.new("TextLabel")
                    label.BackgroundTransparency=1
                    label.Size=UDim2.fromScale(1,1)
                    label.Font=Enum.Font.GothamBold
                    label.TextSize=14
                    label.TextStrokeTransparency=0.25
                    label.Parent=gui
                    local line=Instance.new("Highlight")
                    line.Adornee=c
                    line.FillTransparency=0.92
                    line.DepthMode=Enum.HighlightDepthMode.AlwaysOnTop
                    line.Parent=c
                    t={gui=gui,txt=label,outline=line}
                    labels[p]=t
                end
                local fields={}
                if opt.names then table.insert(fields,p.DisplayName) end
                if opt.health and h then table.insert(fields,math.ceil(h.Health).." HP") end
                if opt.dist then table.insert(fields,math.floor(d).." st") end
                local color=opt.custom or palette[opt.color]
                t.txt.Text=table.concat(fields,"  •  ")
                t.txt.TextColor3=color
                t.outline.OutlineColor=color
                t.outline.FillColor=color
            end
        end
    end
end
local beforeCap,appliedCap,hidden=nil,nil,false
local function performance(reset)
    local back=not isrbxactive()
    local on=not reset and not paused
    local cap=on and ((back and opt.background and math.max(opt.bgfps,(trainers.on or opt.farm or opt.battle) and 20 or 5)) or (opt.cap and opt.fps)) or nil
    if cap~=appliedCap then
        if beforeCap==nil then beforeCap=getfpscap() end
        if cap then setfpscap(cap) else setfpscap(beforeCap); beforeCap=nil end
        appliedCap=cap
    end
    local off=on and opt.hide3d and back and not (trainers.on or opt.battle or opt.farm)
    if off~=hidden then
        local ok=pcall(function() Run:Set3dRenderingEnabled(not off) end)
        if ok then hidden=off else opt.hide3d=false; say("3D control unavailable") end
    end
end

local env=getgenv()
local old=env.AquaAnimonClose
local resumeTrainer=false
if old and type(env.AquaAnimonStatus)=="function" then
    local ok,last=pcall(env.AquaAnimonStatus)
    resumeTrainer=ok and last and last.npc and not last.paused
end
if type(old)=="function" then pcall(old) end
local damageLabels=setmetatable({}, {__mode="k"})
local specialMoves={}
for id in string.gmatch("AirPunch,FireArrow,WorldCuttingSlash,DismantleCross,FallingLights,Fuga,SpiderWeb,MalevolentShrine,FrozenDeath,SlashVoid,RiftSlashes,Shadowstorm,PortalHit,DimensionCuts,OrbsOfDarkness,AtomicPortal,KitchenSlicer,TripleLife,AetherShot,SoulArrows,ArcBolt,CruelSun,SolarExplosion,TimeStopGear,SpiralShurikenGear,GiganticRoar,GiganticMeteor,PsychicBlast,YellowExplosion,EraserShotVolley,GetsugaRequiem,ElThor,ElTora,ElRaigo,JudgementCut,AbyssalExcalibur,CrimsonBarrage,SoulSnatcher,CosmicNuke,Kamehameha,CellBarrier,CelestialBeam,HeavensBolt,PiercingBlood,JudgementVoidSlash,DivineRoar,Rasengan,ReversalRed1,RasenganCombo,MeteorStrike,AngryKamehameha,SpiritShot,FoxSummon,FoxRoar,CurseQueenCalamity,DuskCannon,UmbralBomb,UmbraVolley,MoonFang,CrossFang,DreadCannon,BlackMoonFang,RecoilBlast,AbyssMaw,StormBrand,OozeBeam,BlazeShot,PyreEruption,MindWallCrush,RepulseWave,MeteorRain,StringCage,MirrorVolley,Surf,RimuruVortex,RimuruLightning,RimuruGluttony,TripleShot,DirectPull,BloodShower,Supernova,DismantleTechnique,CollateralStream,CursedElectricalCurrent,NailBullet,AtomicRadiation,SphereOfDestruction,CataclysmicOrb,DestroyersWrath,Hakai,KiBlast,GodKamehameha,UniversalSpiritBomb,CutsceneLordBills,CutsceneSaiyan,CutsceneBlackSwordsmanArmor,CutsceneBlackSwordsmanStrike,CutsceneSoulReaper,CutsceneSoulReaperBankai,Cutscene01,Cutscene02,Cutscene03,Cutscene04,CutsceneEnragedEsper,CutsceneDevilSwordsman,Cutscene05,CutsceneKingOfCurses,CutsceneHawkEyes,Cutscene06,Cutscene07,Cutscene08,Cutscene09,Cutscene10,Cutscene11,Cutscene12,Cutscene13,Cutscene14,Cutscene15,CutsceneLightAdmiral,CutsceneKingOfCurses2,Cutscene16,CutsceneRestlessGambler,CutsceneLawyer,Cutscene17,Cutscene18,Cutscene19,Cutscene20,Cutscene21,Cutscene22,Cutscene23,Cutscene24,Cutscene25,Cutscene26,Cutscene27,Cutscene28,CutsceneSoulReaper2,Cutscene29,Cutscene30,Cutscene31,Cutscene32,Cutscene33,Cutscene34,Cutscene35,Cutscene36,Cutscene37,Cutscene38,Cutscene39,Cutscene40,UchihaMight,ItoItoBarrage,ItoItoClash,GravitionAttack,StrongPunch,MageBlast,MageBlast2,MageSpike,MageTornado,MarineShot,MarineBarrage,SpiderAcid,SpiderWebShot,DemonKingLava,DemonKingMeteor,DemonKingRoar,CurseSpit,CurseBlast,CoyotePistolGear,HakaiGear,HollowPurpleGear,CutsceneExplosionGear,CutsceneHakiGear,FullPowerKamehameha,IceForm","[^,]+") do specialMoves[id]=true end
local typeIcons={Air="79483558907638",Dark="88147736516014",Demon="111087426444874",Dragon="104519483308971",Electric="103119584110113",Fighting="128226159489576",Fire="76572390654306",Ground="130569807304194",Ice="134896520755004",Leaf="110251585006823",Light="133525458711681",Normal="89962051438076",Power="129180709907244",Psychic="130256126834577",Shadow="128610041160515",Summon="72238382321921",Water="122293559553940",Weapon="77617206390189"}
local function drawerStat(panel,index)
    local strip=at(panel,"DrawerStripClip","Strip")
    local frame=strip and strip:FindFirstChild("Value"..index,true)
    if not frame then return nil end
    local glyphs={}
    for _,icon in ipairs(frame:GetDescendants()) do
        if icon:IsA("ImageLabel") and icon.Visible then
            if not icon.Image:find("125556263208319",1,true) then return nil end
            local digit=digitOffsets[icon.ImageRectOffset.X..","..icon.ImageRectOffset.Y]
            if not digit then return nil end
            table.insert(glyphs,{x=icon.AbsolutePosition.X,digit=digit})
        elseif icon:IsA("TextLabel") and icon.Visible and icon.Text~="" then
            return tonumber(icon.Text:match("^%s*(%d+)%s*$"))
        end
    end
    table.sort(glyphs,function(a,b) return a.x<b.x end)
    local digits={}
    for i,glyph in ipairs(glyphs) do
        if i>1 and glyphs[i-1].x==glyph.x then return nil end
        digits[i]=glyph.digit
    end
    return tonumber(table.concat(digits))
end
local function matchesType(panel,moveType)
    local iconId=typeIcons[tostring(moveType)]
    if not iconId then return false end
    for i=1,2 do
        local pin=at(panel,"TypePin"..i)
        if pin and pin.Visible then
            for _,icon in ipairs(pin:GetDescendants()) do
                if icon:IsA("ImageLabel") and icon.Image:find(iconId,1,true) then return true end
            end
        end
    end
    return false
end
local baseStats={
    ["Rubber Boy"]={65,40,35,45},
    ["Ramen Boy"]={40,45,65,50},
    ["Soul Boy"]={65,50,35,45},
    ["Space Detective"]={80,70,35,58},
    ["Blood Manipulator"]={40,50,60,45},
    ["Blood Brother"]={55,80,95,80},
    ["Shadow Sorcerer"]={50,42,50,42},
    ["Shikigami Sorcerer"]={82,60,82,58},
    ["Saiyan Kid"]={85,50,40,50},
    ["Saiyan"]={102,60,51,61},
    ["Dark Saiyan"]={135,80,70,80},
    ["Saiyan Luz"]={135,80,70,80},
    ["Saiyan Azul"]={135,80,70,80},
    ["Saiyan Rojo"]={135,80,70,80},
    ["Saiyan Primal"]={136,82,73,82},
    ["Cursed Hammer"]={40,35,85,50},
    ["Puppet Manipulator"]={40,60,50,55},
    ["Restricted Robot"]={56,82,72,75},
    ["Teen Vessel"]={62,43,30,40},
    ["Lucky Coward"]={50,35,40,35},
    ["Soul Manipulator"]={45,40,70,50},
    ["Ramen Teen"]={66,66,102,70},
    ["Soul Transfigurator"]={70,60,98,74},
    ["Soul Reaper"]={100,72,54,66},
    ["Mastered Puppet"]={72,100,95,93},
    ["Panda"]={90,75,40,60},
    ["Adminmon"]={150,150,150,150},
    ["Lightning Warrior"]={68,40,58,42},
    ["Brother"]={65,50,35,40},
    ["Jacked Brother"]={95,70,45,55},
    ["6 Eyed Prodigy"]={50,48,72,55},
    ["The Honored One"]={62,62,100,72},
    ["The Strongest"]={80,85,135,100},
    ["Star Sorcerer"]={40,48,80,55},
    ["Nova Sorcerer"]={50,65,110,83},
    ["Lucky Normie"]={54,50,54,50},
    ["Divine General"]={110,90,85,80},
    ["True Vessel"]={88,58,42,55},
    ["Traumatized Vessel"]={115,74,55,70},
    ["True Brother"]={125,90,55,70},
    ["Soul Mugetsu"]={120,80,66,76},
    ["Fire Spirit"]={55,65,110,78},
    ["Weak Student"]={50,44,70,55},
    ["Cursed Student"]={68,61,98,73},
    ["Rubber Boy (Cog 2)"]={97,60,51,66},
    ["Rubber King"]={120,70,60,74},
    ["Cursed King"]={80,55,75,55},
    ["Star Student"]={60,81,121,101},
    ["Ratio Teacher"]={45,48,62,50},
    ["Overtime Teacher"]={68,64,90,66},
    ["Lawyer"]={55,52,50,52},
    ["Blood Commander"]={115,90,60,75},
    ["Ant King"]={125,80,85,80},
    ["Lightning Beast"]={96,56,77,61},
    ["Ramen Sage"]={72,76,120,84},
    ["Sorcerer Killer"]={120,70,35,52},
    ["Spirit Manipulator"]={40,52,75,60},
    ["Possessed Manipulator"]={50,75,110,90},
    ["Immortal Being"]={60,100,105,110},
    ["Restricted Sorcerer"]={75,65,15,50},
    ["Heavenly Sorcerer"]={115,90,20,70},
    ["King of Curses"]={124,81,115,77},
    ["Light Lawyer"]={83,73,73,79},
    ["Jane Juliet"]={60,60,75,60},
    ["Corrupted Tyrant"]={90,95,125,100},
    ["Gambler"]={75,55,40,50},
    ["Lucky Gambler"]={100,75,60,65},
    ["Restless Gambler"]={118,84,70,75},
    ["War Chief"]={117,95,78,89},
    ["Beast Titan"]={145,115,95,105},
    ["Lord Bills"]={123,96,133,96},
    ["Pirate Hunter"]={100,65,35,60},
    ["Navigator"]={40,50,75,55},
    ["Dead Musician"]={65,95,60,90},
    ["Hawk Eyes"]={120,70,45,65},
    ["Flame Emperor"]={60,65,100,70},
    ["Longnose"]={55,50,60,45},
    ["Master Navigator"]={45,60,100,65},
    ["Sogeking"]={65,60,90,60},
    ["Larp God"]={75,75,115,75},
    ["Kid Esper"]={58,70,111,81},
    ["Enraged Esper"]={91,87,137,96},
    ["The Digger"]={75,55,40,45},
    ["Starbound Digger"]={115,85,60,75},
    ["Tengen Toppa"]={137,103,84,94},
    ["Goliath"]={100,85,35,65},
    ["Goliath Monarch"]={130,115,45,85},
    ["King of Dragons"]={100,65,75,65},
    ["Monarch of Destruction"]={135,90,80,85},
    ["China's Strongest"]={120,85,60,75},
    ["Beast King"]={100,75,85,70},
    ["Adaptability Genius"]={70,60,75,63},
    ["The Egoist"]={88,70,92,73},
    ["The King"]={70,45,40,40},
    ["King of the Field"]={100,65,55,60},
    ["Lazy Genius"]={70,55,80,60},
    ["Soccer Devil"]={80,50,70,50},
    ["Zombie Player"]={70,70,55,60},
    ["Sandal-Hat"]={55,50,65,55},
    ["Mr. Hat-Clogs"]={90,70,105,75},
    ["Last Great Mage"]={45,65,115,90},
    ["Big Green"]={90,95,80,80},
    ["Cutty Flam"]={85,80,80,65},
    ["General Flam"]={110,100,110,70},
    ["Sea Knight"]={95,90,50,80},
    ["Fire Fist"]={110,65,85,65},
    ["Red-Haired"]={135,90,80,90},
    ["Dead Rockstar"]={85,105,80,105},
    ["Mountain Tyrant"]={95,110,65,70},
    ["Nightbeard"]={115,85,100,80},
    ["Ice Admiral"]={95,105,115,100},
    ["Magma Admiral"]={130,100,100,90},
    ["Light Admiral"]={110,80,110,80},
    ["Lord of the Sea"]={135,100,85,95},
    ["Death God"]={70,85,145,110},
    ["The Black Swordsman"]={147,103,54,93},
    ["Demon Hunter"]={120,85,45,75},
    ["Fullmetal Alchemist"]={115,135,65,120},
    ["Cuatro Espada"]={105,85,125,85},
    ["Hero of the Marines"]={145,110,50,95},
    ["Young Lord of the Sea"]={110,80,70,75},
    ["Clown Pirate"]={90,55,65,55},
    ["Clown Prisoner"]={110,70,75,75},
    ["Devil Swordsman"]={105,65,30,80},
    ["Turtle Disciple"]={85,65,85,65},
    ["Saiyan Prince"]={110,75,95,70},
    ["Frost Overlord"]={95,90,110,80},
    ["Young Emperor"]={45,50,75,55},
    ["Galactic Emperor"]={60,65,95,70},
    ["Full Power Emperor"]={75,80,110,80},
    ["Golden Emperor"]={95,90,130,90},
    ["Angel Attendant"]={80,95,115,95},
    ["Bio Android"]={70,60,60,55},
    ["Perfect Brood"]={85,75,85,70},
    ["Perfect Being"]={105,90,105,85},
    ["Future Warrior"]={75,55,50,55},
    ["Hope of the Future"]={115,75,70,75},
    ["The White Hawk"]={45,75,120,85},
    ["Wings of Darkness"]={54,93,147,103},
    ["Demon Pirate Hunter"]={115,75,40,70},
    ["King of Hell"]={135,85,45,80},
    ["Shark Devil"]={120,75,70,70},
    ["Wishing Dragon"]={75,80,95,80},
}
local function estimatedStat(model,lv,index)
    if not model or not lv then return nil end
    local stats=baseStats[(model.Name:gsub("%s*%(Shiny%)$",""))]
    if stats then return math.floor((2*stats[index]+15)*lv/100)+5 end
    return nil
end
-- Attacker rows from the supplied Animon chart. A shared TipTag cannot describe both foes.
trainers.matchups={
 Fire={"Ice Leaf Weapon","Fire Water Dragon"},
 Water={"Fire Ground","Water Leaf Dragon"},
 Ice={"Ground Air Leaf Dragon","Fire Water Ice Weapon"},
 Ground={"Fire Electric Weapon","Leaf","Air"},
 Air={"Leaf Fighting","Electric Weapon"},
 Leaf={"Water Ground","Fire Air Leaf Dragon Weapon"},
 Electric={"Water Air","Leaf Electric Dragon","Ground"},
 Dragon={"Dragon Summon Power","Weapon Light"},
 Normal={"","Weapon","Shadow"},
 Summon={"Fighting Shadow Dark Demon","Light Psychic"},
 Fighting={"Ice Normal Weapon Dark","Air Summon Power Light Psychic"},
 Power={"Ice Fighting","Dragon Power Weapon Shadow Psychic"},
 Weapon={"Ice Air Leaf Dragon Power","Fire Water Ground Fighting"},
 Shadow={"Light Psychic","Summon Dark","Normal"},
 Light={"Dragon Shadow Dark Demon","Power Weapon Light"},
 Dark={"Summon Psychic","Fighting Light Dark"},
 Psychic={"Fighting Power","Shadow Dark Psychic"},
 Demon={"Normal Light","Shadow Dark Demon"},
}
function trainers.panelEffect(panel,kind)
    local row=trainers.matchups[kind]
    if not row then return end
    local effect,seen=1,{}
    for i=1,2 do
        local pin=at(panel,"TypePin"..i)
        if pin and pin.Visible then
            local name
            for _,icon in ipairs(pin:GetDescendants()) do
                if icon:IsA("ImageLabel") and icon.Visible then
                    for key,id in pairs(typeIcons) do
                        if icon.Image:find(id,1,true) then name=key; break end
                    end
                end
                if name then break end
            end
            if not name then return end
            if not seen[name] then
                seen[name]=true
                if name==row[3] then return 0 end
                if row[1]:find(name,1,true) then effect=effect*2 end
                if row[2]:find(name,1,true) then effect=effect*.5 end
            end
        end
    end
    if next(seen) then return effect end
end
moveScorer=function(b,slot)
    local own=slot==2 and "PlayerPanel2" or "PlayerPanel"
    local levelLabel=at(b,own,"LevelLabel")
    local level=levelLabel and tonumber(levelLabel.Text:match("%d+"))
    local playerPanel=at(b,own)
    local enemyPanel=at(b,"EnemyPanel")
    local enemyLevel=at(enemyPanel,"LevelLabel")
    local enemyLv=enemyLevel and tonumber(enemyLevel.Text:match("%d+"))
    local foe,actor
    for _,model in ipairs(world:GetChildren()) do
        if model:IsA("Model") and model:GetAttribute("BattleOwner")==player.UserId and at(model,"Visual") then
            if model:GetAttribute("ScoutSpecies")~=nil then foe=model else actor=model end
        end
    end
    local horde=tostring(player:GetAttribute("BattleKind")):lower()=="horde"
    return function(move,targetPanel)
        local power=tonumber(move:GetAttribute("MovePower")) or 0
        local tag=at(move,"TipTag")
        local effect=1
        if targetPanel then
            if not visible(targetPanel) then return 0 end
            effect=trainers.panelEffect(targetPanel,move:GetAttribute("MoveType"))
            if not effect then return 0 end
        elseif visible(tag) and tag:IsA("ImageLabel") then
            if tag.ImageRectOffset.Y==0 then effect=2
            elseif tag.ImageRectOffset.Y==140 then effect=.5
            elseif tag.ImageRectOffset.Y==280 then effect=0 end
        end
        local special=specialMoves[tostring(move:GetAttribute("MoveId"))]==true
        local attack=playerPanel and drawerStat(playerPanel,special and 3 or 1) or nil
        local defense=drawerStat(targetPanel or enemyPanel,special and 4 or 2) or nil

        local estimated=not attack or not defense
        if not slot then attack=attack or estimatedStat(actor,level,special and 3 or 1) end
        if not targetPanel then defense=defense or estimatedStat(foe,enemyLv,special and 4 or 2) end
        local stab=matchesType(playerPanel,move:GetAttribute("MoveType")) and 1.5 or 1
        local fallback=power*effect*stab
        if power<=0 or (horde and not targetPanel) or not level or not attack or attack<=0 or not defense or defense<=0 then
            return fallback,nil,nil,estimated
        end
        local base=math.floor(((2*level/5+2)*power*math.max(1,attack)/math.max(1,defense))/50)+2
        local low=effect==0 and 0 or math.max(1,math.floor(base*effect*stab*.85))
        local high=effect==0 and 0 or math.max(low,math.floor(base*effect*stab))
        return fallback,low,high,estimated
    end
end
chooseSoftMove=function(b,panel,e,moves,s,hp,max,guard)
    local now=os.clock()
    if now<s.wait then return true end
    if s.submitted then s.request=nil; s.submitted=nil; s.card=nil end
    if s.request then
        if now>s.deadline then s.request=nil; return false end
        if usable(at(moves,"BackBtn")) then click(at(moves,"BackBtn"),guard)
        elseif usable(at(b,"Buttons","Animon")) then
            if click(at(b,"Buttons","Animon"),guard) then s.wait=now+.8 end
        end
        return true
    end
    if not visible(moves) then
        if usable(at(b,"Buttons","Fight")) then click(at(b,"Buttons","Fight"),guard) end
        return true
    end
    if s.panel~=moves then s.panel=moves; s.since=now; return true end
    if now-s.since<.55 then return true end
    local data=require(at(game:GetService("ReplicatedStorage"),"Data","AnimonData"))
    local species=data.Anidex[tonumber(e:GetAttribute("ScoutSpecies")) or -1]
    if not species or species.name~=e.Name then
        species=nil
        for _,v in pairs(data.Anidex) do
            if type(v)=="table" and v.name==e.Name then species=v; break end
        end
    end
    local goal=math.max(1,math.floor(max*opt.catchHP/100))
    local function effect(t)
        if not species or not species.type1 or not t then return nil end
        return data.GetEffectiveness(t,species.type1,species.type2)
    end
    local best,score
    local enemyLevel=at(panel,"LevelLabel")
    local foeLevel=enemyLevel and tonumber(enemyLevel.Text:match("%d+"))
    local scoreMove=moveScorer(b)
    local ids={}
    for i=1,4 do
        local v=at(moves,"Move"..i)
        if usable(v) then
            local id=v:GetAttribute("MoveId")
            ids[i]=id
            local def=data.Moves[id]
            if def and (movePP(v) or 0)>0 then
                local _,lo,hi,estimated=scoreMove(v)
                local mult=effect(def.type)
                if lo and mult and mult>0 then
                    local tag=at(v,"TipTag")
                    local shown=1
                    if visible(tag) and tag:IsA("ImageLabel") then
                        shown=tag.ImageRectOffset.Y==0 and 2 or (tag.ImageRectOffset.Y==140 and .5 or 0)
                    end
                    if shown>0 then
                        hi=math.ceil(hi*math.max(1,mult/shown)*(estimated and 1.25 or 1))
                        local cost=soften.cost(def,hp,goal,lo,hi)
                        if cost and (not score or cost<score) then best,score=v,cost end
                    end
                end
            end
        end
    end
    if best then
        if s.hitHP==hp and now-s.hitAt<5 then say("Waiting for attack result"); return true end
        say("Weaken • "..tostring(best:GetAttribute("MoveId")))
        if click(best,function() return guard() and (movePP(best) or 0)>0 end) then s.hitHP=hp; s.hitAt=now; s.wait=now+2; s.panel=nil end
        return true
    end
    if not species or s.failed then return false end
    if not s.party then
        if not s.loading then
            s.loading=now
            task.spawn(function()
                local ok,result=pcall(function()
                    local r=at(game:GetService("ReplicatedStorage"),"Remotes","AniCenterRemotes","AniCenter_GetParty")
                    return r:InvokeServer()
                end)
                if ok and type(result)=="table" then s.party=result else s.failed=true end
            end)
        end
        return now-s.loading<5
    end
    local choice
    for slot,unit in ipairs(s.party) do
        local same=true
        for i,m in ipairs(unit.moves or {}) do if ids[i]~=m.id then same=false end end
        if same then s.tried[slot]=true end
        if not s.tried[slot] and (unit.hp or 0)>0 and unit.level then
            for _,m in ipairs(unit.moves or {}) do
                local special=m.category=="Special"
                local atk=special and unit.spAttack or unit.attack
                local def=drawerStat(panel,special and 4 or 2)
                local margin=def and 1 or 1.25
                def=def or estimatedStat(e,foeLevel,special and 4 or 2)
                local mult=effect(m.type)
                if atk and def and def>0 and mult and mult>0 and (m.pp or 0)>0 and (m.power or 0)>0 then
                    local stab=(unit.type1==m.type or unit.type2==m.type) and 1.5 or 1
                    local raw=(math.floor((2*unit.level/5+2)*m.power*atk/def/50)+2)*mult*stab
                    local cost=soften.cost(m,hp,goal,math.max(1,math.floor(raw*.85)),math.ceil(raw*margin))
                    if cost and (not score or cost<score) then
                        choice,score={slot=slot,name=unit.name},cost
                    end
                end
            end
        end
    end
    if not choice then return false end
    s.tried[choice.slot]=true
    s.request,s.card,s.deadline=choice,nil,now+10
    return true
end
local function updateDamageLabels()
    for label in pairs(damageLabels) do
        if label.Parent then label.Visible=false else damageLabels[label]=nil end
    end
    if not opt.showDamage or not inBattle() then return end
    local b=battleUI()
    local panel=at(b,"MovePanel")
    local slot
    if player:GetAttribute("BattleKind")=="double" then
        local live
        live,slot=trainers.doubleUI(b)
        panel=live or panel
    end
    if not panel then return end
    if not visible(panel) then return end
    local scoreMove=moveScorer(b,slot)
    for i=1,4 do
        local move=at(panel,"Move"..i)
        if move and move:IsA("GuiButton") then
            local label=move:FindFirstChild("AquaDamageEstimate")
            if not label then
                label=Instance.new("TextLabel")
                label.Name="AquaDamageEstimate"
                label.BackgroundColor3=Color3.fromRGB(15,25,35)
                label.BackgroundTransparency=.18
                label.TextColor3=Color3.fromRGB(255,230,138)
                label.TextStrokeTransparency=.5
                label.TextScaled=true
                label.Font=Enum.Font.GothamBold
                label.Size=UDim2.fromScale(.36,.22)
                label.Position=UDim2.fromScale(.60,.54)
                label.ZIndex=move.ZIndex+5
                label.Parent=move
            end
            damageLabels[label]=true
            local power=tonumber(move:GetAttribute("MovePower")) or 0
            if power<=0 then label.Text=""; continue end
            local second=at(b,"EnemyPanel2")
            if visible(second) or player:GetAttribute("BattleKind")=="double" then
                local function rangeFor(foePanel)
                    if not visible(foePanel) then return "—" end
                    local _,lo,hi,approx=scoreMove(move,foePanel)
                    if not lo then return "?" end
                    return tostring(lo)..(lo==hi and "" or "–"..hi)..(approx and "*" or "")
                end
                label.Size=UDim2.fromScale(.40,.39)
                label.Position=UDim2.fromScale(.57,.39)
                label.Text="1  "..rangeFor(at(b,"EnemyPanel")).."\n2  "..rangeFor(second)
                label.Visible=true
                continue
            end
            label.Size=UDim2.fromScale(.36,.22)
            label.Position=UDim2.fromScale(.60,.54)
            local _,low,high,estimated=scoreMove(move)
            if not low then
                label.Text=player:GetAttribute("BattleKind")=="horde" and "Horde" or "Missing stats"
                label.Visible=true
                continue
            end
            label.Visible=opt.showDamage and visible(panel) and power>0
            label.Text=low==high and ("≈"..low.." HP") or ("≈"..low.."–"..high.." HP")
            if estimated then label.Text=label.Text.."*" end
        end
    end
end
local WindUI = loadstring(game:HttpGet("https://github.com/Footagesus/WindUI/releases/latest/download/main.lua"))()
local win=WindUI:CreateWindow({
    Folder="AquaAnimon",Title="Aqua  /  Anímon",Author="Den v2 • Right Shift • Menu    F8 • Pause",
    Size=UDim2.fromOffset(630,476),SideBarWidth=166,Theme="Dark",ToggleKey=Enum.KeyCode.RightShift,
    Transparent=false,Resizable=true,ScrollBarEnabled=true,User={Enabled=false}
})
local drops={held=nil,listening=nil,removing=nil,pending=nil,best=nil,sources={},marks={},retry=setmetatable({},{__mode="k"}),nextScan=0}
function drops.add(x)
    if x:IsA("ClickDetector") or x:IsA("ProximityPrompt") then drops.sources[x]=true end
end
function drops.clear()
    for _,gui in pairs(drops.marks) do gui:Destroy() end
    table.clear(drops.marks)
    if drops.held then pcall(function() drops.held:InputHoldEnd() end); drops.held=nil end
    drops.pending=nil
    drops.best=nil
end
function drops.inspect(x)
    local prompt=x:IsA("ProximityPrompt")
    if not x.Parent or x.MaxActivationDistance<=0 or (prompt and not x.Enabled) then return end
    local action=prompt and x.ActionText:lower():gsub("%W","") or ""
    local pickup=action:match("^pickup") or action:match("^collect") or action:match("^gather") or action:match("^grab") or action:match("^take")
    if prompt and not pickup and action~="" and action~="interact" then return end
    local obj=x.Parent
    if obj:IsA("Attachment") then obj=obj.Parent end
    if not obj or not obj:IsA("PVInstance") then return end
    local part=obj:IsA("BasePart") and obj or obj:FindFirstChildWhichIsA("BasePart",true)
    if not part then return end
    local v=obj
    local event,loot,label,known
    while v and v~=world do
        local name=v.Name:lower():gsub("%W","")
        if name=="npcs" or name=="sharedrooms" or name=="battlescenes" or name=="rooms" or name=="shootingstar"
            or name:find("shop") or name:find("door") or name:find("machine") or name:find("chest")
            or name:find("npc") or v:GetAttribute("TrainerParty") or v:FindFirstChildOfClass("Humanoid") then return end
        if name:find("event") or name=="worlddrops" or name=="worldpickups" or name=="meteordrops" or name=="cometdrops" or v:GetAttribute("EventId") or v:GetAttribute("EventName") or v:GetAttribute("EventDrop") or v:GetAttribute("WorldEvent") or v:GetAttribute("EventItem") then
            event=true
            if name=="stareventfx" and v~=obj then
                local comet=obj:FindFirstChild("Comet_low",true)
                if part.Name=="Comet_low" or comet or obj:FindFirstAncestor("Comet_low") then
                    label="Comet • "..obj.Name
                    known=true
                end
            elseif name=="deathnoteeventfx" and (obj.Name=="Note" or obj:FindFirstAncestor("Note")) then
                label="Death Note"
                known=true
            end
        end
        if v:GetAttribute("EventDrop") or v:GetAttribute("EventItem") or name:find("pickup") or name:find("drop") or name:find("collectible") or name:find("shard")
            or name:find("fragment") or name:find("item") or v:GetAttribute("ItemId") or v:GetAttribute("PickupId") then loot=true end
        v=v.Parent
    end
    if v~=world or not event then return end
    local hint=obj:FindFirstChildWhichIsA("ProximityPrompt",true)
    if hint then
        local a=hint.ActionText:lower()
        if a:find("talk") or a:find("buy") or a:find("open") or a:find("battle") or a:find("enter") or a:find("trade") or a:find("place") then return end
        pickup=pickup or a:find("pick up") or a:find("collect") or a:find("gather")
    end
    local title=label or (hint and hint.ObjectText~="" and hint.ObjectText) or obj.Name
    return {part=part,obj=obj,input=x,prompt=prompt,title=title,auto=not not (known or loot or pickup)}
end
function drops.lair(map)
    if not map then return end
    local key,title
    if map.Name=="Map1(Route1Cave)" then
        key,title="ToSecretLair","Secret Lair entrance"
    elseif map.Name=="Map1(SecretLair)" then
        key,title="ToRoute1Cave","Return to Route 1 Cave"
    else return end
    local obj=map:FindFirstChild(key,true)
    if not obj then return end
    local part=obj:IsA("BasePart") and obj or obj:FindFirstChildWhichIsA("BasePart",true)
    if part then return {part=part,title=title,guide=true,auto=false} end
end
function drops.scan(root)
    if not opt.eventESP and not opt.eventAuto then
        if drops.listening then
            drops.listening:Disconnect()
            drops.removing:Disconnect()
            drops.listening=nil
            table.clear(drops.sources)
            drops.clear()
        end
        return
    end
    if not drops.listening then
        drops.listening=world.DescendantAdded:Connect(drops.add)
        drops.removing=world.DescendantRemoving:Connect(function(x) drops.sources[x]=nil end)
        for _,v in ipairs(world:GetDescendants()) do drops.add(v) end
    end
    local now=os.clock()
    if now<drops.nextScan then return end
    drops.nextScan=now+.45
    local found={}
    drops.best=nil
    for x in pairs(drops.sources) do
        local d=drops.inspect(x)
        if d and (not found[d.part] or not d.prompt) then found[d.part]=d end
    end
    if opt.eventESP then
        local guide=drops.lair(currentMap())
        if guide then found[guide.part]=guide end
    end
    for part,gui in pairs(drops.marks) do
        if not opt.eventESP or not found[part] then gui:Destroy(); drops.marks[part]=nil end
    end
    if not root then return end
    for part,d in pairs(found) do
        d.dist=(root.Position-part.Position).Magnitude
        if opt.eventESP then
            local gui=drops.marks[part]
            if not gui then
                gui=Instance.new("BillboardGui")
                gui.Name="AquaEventDrop"
                gui.Adornee=part
                gui.AlwaysOnTop=true
                gui.Size=UDim2.fromOffset(310,32)
                gui.StudsOffsetWorldSpace=Vector3.new(0,3,0)
                local text=Instance.new("TextLabel")
                text.Name="Caption"
                text.Size=UDim2.fromScale(1,1)
                text.BackgroundTransparency=1
                text.Font=Enum.Font.GothamBold
                text.TextStrokeTransparency=.15
                text.TextSize=14
                text.Parent=gui
                gui.Parent=pg
                drops.marks[part]=gui
            end
            gui.Caption.TextColor3=d.auto and Color3.fromRGB(255,219,98) or Color3.fromRGB(177,210,255)
            gui.Caption.Text=((d.auto or d.guide) and "" or "? ")..d.title.." • "..math.floor(d.dist).." studs"
        end
        if d.auto and now>=(drops.retry[part] or 0) and (not drops.best or d.dist<drops.best.dist) then drops.best=d end
    end
end
function drops.step(root,h)
    local now=os.clock()
    if not opt.eventAuto or opt.fly or h.WalkSpeed<=0 or root.Anchored or player:GetAttribute("InIndoorArea")
        or player:GetAttribute("InRaid") or player:GetAttribute("InCutscene") or trainers.target or recovery.pending then
        drops.pending=nil
        return false
    end
    if drops.held then return true end
    local d=drops.pending or drops.best
    if not d or (drops.retry[d.part] or 0)>now then return false end
    local fresh=drops.inspect(d.input)
    if not fresh or fresh.part~=d.part or not fresh.auto then drops.pending=nil; drops.best=nil; return false end
    local pos=d.part.Position
    local dist=(pos-root.Position).Magnitude
    if not drops.pending then
        if dist>d.input.MaxActivationDistance or dist>6 then
            local params=RaycastParams.new()
            params.FilterDescendantsInstances={player.Character,d.obj}
            params.RespectCanCollide=true
            local hit
            for _,offset in ipairs({Vector3.new(3,0,0),Vector3.new(-3,0,0),Vector3.new(0,0,3),Vector3.new(0,0,-3)}) do
                local r=world:Raycast(pos+offset+Vector3.new(0,4,0),Vector3.new(0,-12,0),params)
                if r and r.Normal.Y>.65 and (r.Position+Vector3.new(0,3,0)-pos).Magnitude<=d.input.MaxActivationDistance then hit=r.Position; break end
            end
            if not hit then drops.retry[d.part]=now+5; return false end
            halt()
            player.Character:PivotTo(CFrame.lookAt(hit+Vector3.new(0,3,0),Vector3.new(pos.X,hit.Y+3,pos.Z)))
            root.AssemblyLinearVelocity=Vector3.zero
        end
        halt()
        drops.pending=d
        d.at=now+.5
        say("Event • "..d.title)
        return true
    end
    if now<d.at then return true end
    drops.pending=nil
    drops.retry[d.part]=now+10
    if dist>d.input.MaxActivationDistance then return false end
    if d.prompt then
        local input=d.input
        if not pcall(function() input:InputHoldBegin() end) then return false end
        drops.held=input
        task.delay(input.HoldDuration+.1,function()
            if drops.held==input then drops.held=nil; if input.Parent then pcall(function() input:InputHoldEnd() end) end end
        end)
    else
        pcall(fireclickdetector,d.input)
    end
    say("Pickup requested • "..d.title)
    return true
end
local function stop()
    if drops.listening then drops.listening:Disconnect(); drops.removing:Disconnect() end
    drops.clear()
    if not active then return end
    if loaded then pcall(saveConfig) end
    active=false
    for _,connection in pairs(watched) do connection:Disconnect() end
    for label in pairs(damageLabels) do if label.Parent then label:Destroy() end end
    for _,v in ipairs(conns) do v:Disconnect() end
    if added then added:Disconnect() end
    halt()
    restoreMove()
    showPlayers(nil)
    performance(true)
    env.AquaAnimonClose=nil
end
local function unload()
    stop()
    pcall(function() win:Destroy() end)
end
env.AquaAnimonClose=unload
env.AquaAnimonStatus=function()
    return {build="Heal4",battleEnabled=opt.battle,autoHeal=opt.autoHeal,slot=opt.healSlot,npc=trainers.on,healPending=recovery.pending,healing=recovery.locked,status=status,focus=trustedFocus(),inputReady=ready(),paused=paused,chosen=tostring(chosenCell),pending=pendingThrow~=nil,picker=visible(mainUI("AniCellSelect_Ui"))}
end
win:OnDestroy(stop)
menuFrame=win.UIElements.Main
win:OnClose(function() panelShown=false end)
if win.OnOpen then win:OnOpen(function() panelShown=true end) end
local function notify(msg)
    WindUI:Notify({Title="Aqua  /  Anímon",Content=msg,Duration=4})
end
local function button(page,title,desc,cb)
    return page:Button({Title=title,Desc=desc,Callback=cb})
end
local switches={}
local function toggle(page,title,k,desc)
    switches[k]={value=opt[k]}
    switches[k].ui=page:Toggle({Title=title,Desc=desc,Value=opt[k],Callback=function(v)
        switches[k].value=v
        opt[k]=v
        if k=="autoHeal" and not v then recovery.failed=nil; recovery.pending,recovery.locked,recovery.swap=false,false,false end
        if k=="farm" then trainers.weed=nil; trainers.seaFarm=nil; trainers.shoreTries=0; trainers.shoreClick=nil; anchor,bush,avoid,lockedArea=nil,nil,nil,nil end
    end})
end
local function slider(page,title,k,lo,hi)
    page:Slider({Title=title,Step=1,Value={Min=lo,Max=hi,Default=opt[k]},Callback=function(v)
        opt[k]=tonumber(v) or opt[k]
        if k=="range" then bush=nil end
    end})
end
local syncZone
local function choice(page,title,k,vals)
    return page:Dropdown({Title=title,Values=vals,Value=opt[k],Multi=false,Callback=function(v)
        if k=="color" and v~=opt.color then opt.custom=nil end
        opt[k]=type(v)=="table" and v[1] or v
        
        if k=="area" then
            trainers.weed=nil; trainers.seaFarm=nil; trainers.shoreTries=0; trainers.shoreClick=nil
            trainers.caveState=nil
            anchor,bush,lockedArea=nil,nil,nil
            if syncZone then syncZone(opt.area) end
        end
    end})
end
local side={rows={},labels={},byId={},givers={},defs={},seen={},nextAt=0,refreshAt=0,revision=0,claimAt=0,
    loading=false,ready=false,menu=nil,sync=false,stamp="",key="",focus=nil,focusAt=0,attempts=0,mask="",goal=nil}
function side.reset()
    side.seen={}
    side.focus=nil
    side.attempts=0
    side.nextAt=os.clock()+.7
    side.goal=nil
    side.claimAt=0
end
function side.render()
    if not side.menu then return end
    local names,ids,labels={},{},{}
    local function add(id)
        local row=side.rows[id]
        local def=side.defs[id]
        local giver=side.givers[id]
        if not row and not giver then return end
        local name=(def and def.name) or (row and row.name) or id
        local status=row and (row.done and "[Done] " or "[Active] ") or ""
        local area=giver and tostring(giver.map):match("%((.-)%)")
        local title=status..(area and area.." / " or "")..(giver and giver.npc.." • " or "")..name
        if ids[title] then title=title.." ("..id..")" end
        ids[title],labels[id]=id,title
        table.insert(names,title)
    end
    for id in pairs(side.defs) do add(id) end
    for id in pairs(side.rows) do if not labels[id] then add(id) end end
    table.sort(names)
    local key=table.concat(names,"|")
    if key==side.key then return end
    side.labels,side.byId=ids,labels
    side.sync=true
    local ok,err=pcall(function()
        side.menu:Refresh(names)
        if labels[opt.sideId] then side.menu:Select(labels[opt.sideId]) end
    end)
    side.sync=false
    if ok then side.key=key else warn(tostring(err)) end
end
function side.receive(data)
    if type(data)~="table" or type(data.sideQuests)~="table" then return end
    local rows={}
    for _,q in pairs(data.sideQuests) do
        if type(q)=="table" and q.id then rows[q.id]=q end
    end
    side.rows=rows
    side.revision=side.revision+1
    side.ready=true
    side.render()
end
function side.refresh()
    if side.loading then return end
    side.loading=true
    side.refreshAt=os.clock()+12
    local rev=side.revision
    task.spawn(function()
        local ok,err=pcall(function()
            local rs=game:GetService("ReplicatedStorage")
            local rem=at(rs,"Remotes","QuestRemotes")
            if not rem then return end
            local defs=require(at(rs,"Data","QuestData"))
            side.defs=defs.SideQuests
            local raw=rem:GetAttribute("SideGivers")
            if raw then
                for id,list in pairs(http:JSONDecode(raw)) do
                    if list[1] then side.givers[id]=list[1] end
                end
            end
            local data=rem.Quest_GetState:InvokeServer()
            if not active then return end
            if rev==side.revision then side.receive(data) else side.render() end
        end)
        side.loading=false
        if not ok then warn("[Aqua] Side quests: "..tostring(err)) end
    end)
end
function side.done(id)
    local q=side.rows[id]
    return q and q.done==true
end
function side.setup(page)
    side.menu=page:Dropdown({Title="Side Quest • NPC",Values={},Multi=false,AllowNone=true,Callback=function(v)
        if side.sync then return end
        local id=side.labels[type(v)=="table" and v[1] or v]
        if id and id~=opt.sideId then
            opt.sideId=id
            side.reset()
            if side.done(id) then opt.sideQuest=false end
        end
    end})
    toggle(page,"Auto Side Quest","sideQuest","Visit the selected NPC, follow supported objectives and return for rewards. Enable Auto Battle for fights.")
    button(page,"Refresh Quests","Reload quest progress. [Done] means the objective is complete.",side.refresh)
    button(page,"Show Objective","Show the selected quest step and restart navigation.",function()
        local q=side.rows[opt.sideId]
        notify(q and q.text or side.byId[opt.sideId] or "Select a quest first.")
        side.reset()
        side.refresh()
    end)
    local event=at(game:GetService("ReplicatedStorage"),"Remotes","QuestRemotes","Quest_Update")
    if event then connect(event.OnClientEvent,side.receive) end
    side.refresh()
end
local farm=win:Tab({Title="Farming",Icon="leaf"})
local npcPage=win:Tab({Title="Trainers",Icon="users"})
local chat=win:Tab({Title="Battle",Icon="swords"})
local shiny=win:Tab({Title="Catching",Icon="sparkles"})
local story=win:Tab({Title="Quests & Items",Icon="backpack"})
local travelPage=win:Tab({Title="Travel",Icon="map-pin"})
local move=win:Tab({Title="Movement",Icon="navigation"})
do
    local events=win:Tab({Title="Events",Icon="sparkles"})
    toggle(events,"Event ESP","eventESP","Gold = pickups. Blue = Secret Lair directions. ? = unverified object.")
    button(events,"Meteor Crash Guide","The entrance marker shows the route even when the raid is closed.",function()
        local g=drops.lair(currentMap())
        local root=rig()
        if g and root then
            notify(g.title.." • "..math.floor((root.Position-g.part.Position).Magnitude).." studs. Enable Event ESP for directions.")
        else
            notify("Enter Sukuna Cave from Route 1 and look for Secret Lair. Wait for the entrance marker to load.")
        end
    end)
    toggle(events,"Auto Collect Events","eventAuto","Teleport to nearby event drops and interact. Waits during battles, dialogue and travel.")
end
local arcade=win:Tab({Title="Arcade",Icon="gamepad-2"})
local esp=win:Tab({Title="Player ESP",Icon="eye"})
local perf=win:Tab({Title="Settings",Icon="settings"})
do
    local page=win:Tab({Title="Auto Roll",Icon="dice-5"})
    local rank={F=1,D=2,C=3,B=4,A=5,S=6,SS=7,SSS=8}
    local names,seen={},{}
    local ok,data=pcall(function() return require(game:GetService("ReplicatedStorage").Data.AnimonData) end)
    if ok then
        for _,entry in pairs(data.Abilities or {}) do
            local name=type(entry)=="table" and entry.name
            if type(name)=="string" and not seen[name] then
                table.insert(names,name)
                seen[name]=true
            end
        end
    end
    table.sort(names)
    local job
    local function finish(message)
        local current=job
        if current and message then trainers.debug("Roll","end"..message,message) end
        job=nil
        if current and current.ui then pcall(function() current.ui:Set(false) end) end
        if message then notify(message) end
    end
    local faces={HP="123882291419656",Attack="85127042305994",Defense="108300326341025",SpAttack="87488731512881",SpDefense="134600248143402",Speed="140341439096871"}
    local function shopRead(view,kind,stat)
        local card=at(view,"FocusCard")
        local row=at(view,"PartyRow")
        local ability=kind=="Ability"
        local start=at(view,ability and "AbilityRollDrop" or "AutoRollDrop","Start")
        if not row or not card or not start or start.Image~="rbxassetid://119807523425156" then return end
        local value,unit
        if ability then
            local label=at(card,"AbilityFace","Value")
            local detail=at(view,"StatsPanel","Details","Ability","Name")
            if card.Image~="rbxassetid://102987580949388" or not visible(label) or not detail then return end
            local name=label:GetAttribute("BitmapText")
            if type(name)~="string" or name=="" or name~=detail:GetAttribute("BitmapText") then return end
            value=name:upper()
        else
            local grade=at(view,"StatsPanel","Details","Rows",stat,"Grade")
            local face=at(card,"StatFace","Grade")
            if not faces[stat] or card.Image~="rbxassetid://"..faces[stat] or not grade or not face then return end
            if not visible(face) or grade.Image=="" or face.Image~=grade.Image then return end
            for k in pairs(rank) do
                if view:GetAttribute("Art_grade_"..k)==grade.Image then
                    if value then return end
                    value=k
                end
            end
        end
        for _,slot in ipairs(row:GetChildren()) do
            local glow=at(slot,"Circle","LeadGlow")
            if glow and glow.Enabled and visible(slot) then
                if unit then return end
                unit=glow
            end
        end
        if unit and value then return unit.Parent,value,at(view,"Btn_Roll"),view end
    end
    local function read(kind,stat)
        local view=at(pg,"Menus","RShop","Main","StatsView")
        if visible(view) then
            return shopRead(view,kind,stat)
        end
        local summary=at(mainUI("PartyV2_Ui"),"Main","Summary")
        local selected=at(summary,"Selected")
        local row=kind=="Ability" and at(summary,"Details","Ability") or at(summary,"Details","Rows",stat)
        if not visible(summary) or not selected or not visible(row) then return end
        local id=selected:GetAttribute("PartyIndex")
        local species=selected:GetAttribute("Species")
        local label=at(row,kind=="Ability" and "Name" or "Grade")
        local value=label and label:GetAttribute(kind=="Ability" and "BitmapText" or "Grade")
        if not id or not species or type(value)~="string" or value=="" then return end
        local btn=at(row,"Reroll")
        if not btn or (kind=="Ability" and not btn:GetAttribute("RerollAbility")) or (kind=="Stat" and btn:GetAttribute("RerollStat")~=stat) then return end
        return tostring(id).." / "..species,value:upper(),btn
    end
    local function reached(kind,value,target)
        if kind=="Ability" then
            for _,name in ipairs(target) do if value==name:upper() then return true end end
            return false
        end
        return rank[value] and rank[target] and rank[value]>=rank[target]
    end
    page:Paragraph({Title="RShop / Party Details",Desc="RShop: stop native Auto Roll, select a party unit and Ability or a matching stat. Uses Jewels. Keep Roll uncovered. Stops on any selected ability."})
    slider(page,"Max attempts per run","rollLimit",1,100)
    local function add(kind)
        local ui
        ui=page:Toggle({Title="Auto Roll "..kind,Value=false,Desc="Stops at target, attempt limit, party change or F8.",Callback=function(on)
            if not on then if job and job.kind==kind then job=nil end; return end
            local id,value,btn,shop=read(kind,opt.rollStat)
            local target=kind=="Ability" and table.clone(opt.rollAbilities) or opt.rollGrade
            local function reject(msg)
                notify(msg)
                task.defer(function() if ui then ui:Set(false) end end)
            end
            if job then reject("Stop the current roll first."); return end
            if paused or travelling or inBattle() or opt.farm or trainers.on or opt.sideQuest or opt.collect or opt.eventAuto then
                reject("Stop farming, travel and collection before rolling."); return
            end
            if not id or not usable(btn) then reject("Check party unit, selected stat and grade. Stop native Auto Roll first."); return end
            if not target or target=="" or (kind=="Ability" and #target==0) then reject("Select a target first."); return end
            if reached(kind,value,target) then reject("Target already reached."); return end
            local stage=shop and world:FindFirstChild("_StatsStage",true)
            if shop and (not stage or stage:FindFirstChild("StatsRollSilhouette")) then reject("Wait for the RShop animation to finish."); return end
            job={stage=stage,shop=shop,kind=kind,stat=opt.rollStat,target=target,id=id,ui=ui,left=math.clamp(math.floor(opt.rollLimit),1,100),nextAt=os.clock()+(shop and .35 or 1),button=btn}
            notify((shop and "RShop" or id).." • "..kind.." → "..(kind=="Ability" and table.concat(target,", ") or target).." • up to "..job.left.." attempts")
        end})
    end
    if #opt.rollAbilities==0 and seen[opt.rollAbility] then opt.rollAbilities={opt.rollAbility} end
    opt.rollAbility=""
    page:Dropdown({Title="Target Abilities",Values=names,Value=opt.rollAbilities,Multi=true,AllowNone=true,Callback=function(v)
        if type(v)~="table" then return end
        local targets={}
        for _,name in ipairs(v) do if seen[name] then table.insert(targets,name) end end
        if job and job.kind=="Ability" and table.concat(targets,"|")~=table.concat(job.target,"|") then
            finish("Targets changed. Restart Auto Roll Ability.")
        end
        opt.rollAbilities=targets
    end})
    add("Ability")
    choice(page,"Stat","rollStat",{"HP","Attack","Defense","SpAttack","SpDefense","Speed"})
    choice(page,"Minimum Grade","rollGrade",{"B","A","S","SSS"})
    add("Stat")
    function trainers.rollStep()
        local j=job
        if not j then return false end
        if paused or inBattle() or travelling or trainers.on or opt.farm or opt.sideQuest or opt.eventAuto or opt.collect then
            finish("Auto Roll stopped."); return false
        end
        local now=os.clock()
        if now<j.nextAt then return true end
        local id,value,btn,shop=read(j.kind,j.stat)
        local balance=tonumber(player:GetAttribute("Jewels"))
        if j.shop then
            if not visible(j.shop) or not j.id.Parent or (j.kind=="Stat" and (opt.rollStat~=j.stat or opt.rollGrade~=j.target)) then
                finish("RShop selection changed"); return true
            end
            if not j.stage.Parent then finish("RShop stage closed"); return true end
            local fx=j.stage:FindFirstChild("StatsRollSilhouette")
            if j.before then
                if id and id~=j.id then finish("Selected unit changed. Stopped."); return true end
                local elapsed=now-j.sentAt
                if elapsed>10 then finish("Result timed out. Check RShop and Jewels."); return true end
                if balance and balance~=j.before and balance~=j.before-1 then finish("Unexpected Jewel change. Stopped."); return true end
                if fx then
                    if j.fx and j.fx~=fx then finish("Another roll started. Stopped."); return true end
                    j.fx=fx
                    -- The same button becomes Skip during the initial spin only.
                    if not j.skipped and elapsed>=.18 and elapsed<.65 and player:GetAttribute("SkipRerolls")==true
                        and id==j.id and btn==j.button and ready() and not visible(at(mainUI("ConfirmBox_Ui"),"Box")) then
                        local pos=clickable(btn)
                        if pos and fx.Parent==j.stage and os.clock()-j.sentAt<.65 then
                            j.skipped=trainers.press(pos,.05,"RShop Skip")
                            if j.skipped then trainers.debug("Roll","skip"..j.left,"Skip sent") end
                        end
                    end
                    say("Auto Roll • waiting for animation")
                    return true
                end
                if not balance or balance==j.before then return true end
                if not id or j.lastGrade~=value then
                    j.lastGrade=value; j.stableAt=now
                    return true
                end
                if not j.fx and elapsed<2.6 then return true end
                if now-j.stableAt<.16 then return true end
                j.left=j.left-1
                j.before=nil
                trainers.debug("Roll","result"..j.left,string.format("%s • %s • %.2fs • %d left",j.kind=="Ability" and j.kind or j.stat,value,elapsed,j.left))
            elseif fx then finish("RShop is already rolling."); return true end
            if not balance or balance<1 then finish("No Jewels available"); return true end
        end
        if not j.shop and j.partyBalance then
            if not balance or balance==j.partyBalance then
                if now-j.sentAt>8 then finish("Party roll was not confirmed. Stopped.") end
                return true
            end
            if balance~=j.partyBalance-1 then finish("Unexpected Jewel change. Stopped."); return true end
            j.partyBalance=nil
        end
        if not id or not value or not btn or (j.kind=="Stat" and not rank[value]) then
            j.missing=j.missing or now
            if now-j.missing>3 then finish("Cannot read "..j.kind.." details. Check selection and native Auto Roll.") end
            return true
        end
        j.missing=nil
        if id~=j.id or shop~=j.shop then finish("Selected unit changed. Stopped."); return true end
        j.button=btn
        if reached(j.kind,value,j.target) then finish("Target reached • "..value); return true end
        if j.left<=0 then finish("Attempt limit reached • "..value); return true end
        if visible(at(mainUI("ConfirmBox_Ui"),"Box")) then finish("Review the game prompt before continuing."); return true end
        if not usable(btn) or not ready() or not clickable(btn) then
            say("Auto Roll • waiting for Reroll to be visible")
            return true
        end
        j.nextAt=now+(j.shop and .15 or 2)
        if click(btn,function()
            local who,current,button=read(j.kind,j.stat)
            return job==j and who==j.id and current==value and button==btn and not paused and not inBattle()
        end) then
            if j.shop then
                j.before=balance; j.sentAt=now; j.lastGrade=nil
                j.nextAt=now+.1; j.fx=nil; j.skipped=false
                trainers.debug("Roll","stat",(j.kind=="Ability" and j.kind or j.stat).." • waiting for result")
            else
                j.left=j.left-1
                j.partyBalance=balance; j.sentAt=now
            end
            say("Auto Roll • "..j.left.." attempts left")
        end
        return true
    end
end
local function pause()
    paused=not paused
    if paused then halt(); restoreMove(); performance(true); showPlayers(nil) end
    notify(paused and "Paused • F8 to resume" or "Resumed")
end
switches.pause={value=paused}
switches.pause.ui=farm:Toggle({Title="Pause Automation",Desc="F8 to pause or resume. Right Shift to show or hide the menu.",Value=paused,Callback=function(v)
    switches.pause.value=v
    if paused~=v then pause() end
end})
toggle(farm,"Auto Wild Farm","farm","Search grass and moss. Select Route 3 on Dawn Island to Surf through seaweed.")
do
    local picker,zone,refreshing,checkAt,last
    local function refresh(force)
        if not force and checkAt and os.clock()<checkAt then return end
        checkAt=os.clock()+4
        local m=currentMap()
        if not m then return end
        local names={}
        for _,v in ipairs(trainers.list(m)) do table.insert(names,trainers.label(v)) end
        table.sort(names)
        local key=m.Name.."|"..table.concat(names,"|")
        if not force and key==last then return end
        zone=m.Name
        refreshing=true
        local saved=table.clone(opt.npcChoices[zone] or {})
        picker:Refresh(names)
        picker:Select(saved)
        refreshing=false
        last=key
    end
    picker=npcPage:Dropdown({Title="Trainers",Desc="Choose one or more trainers. Selections are saved per map.",Values={},Value={},Multi=true,AllowNone=true,Callback=function(v)
        if refreshing or not zone or type(v)~="table" then return end
        opt.npcChoices[zone]=table.clone(v)
        trainers.target=nil
        trainers.seen={}
        trainers.nextAt=os.clock()+1
        if #v==0 and trainers.on then trainers.stop(); notify("Trainer selection cleared") end
    end})
    trainers.refresh=refresh
    refresh(true)
    button(npcPage,"Refresh Trainers","Scan the current map.",function() refresh(true) end)
end
switches.npc={value=false}
switches.npc.ui=npcPage:Toggle({Title="Auto NPC",Desc="Visit selected trainers and accept rematches. Enable Auto Battle to fight.",Value=false,Callback=function(v)
    switches.npc.value=v
    if not v then trainers.stop(); return end
    if trainers.on then return end
    local m=currentMap()
    if not m or #trainers.groups(m)==0 or opt.fly or inBattle() or travelling then notify("Wait for trainers, finish battle and disable Fly."); return end
    if #(opt.npcChoices[m.Name] or {})==0 then notify("Select a trainer first."); return end
    trainers.on,trainers.zone,trainers.seen,trainers.nextAt=true,m.Name,{},os.clock()+1
    notify("Auto NPC on • "..m.Name)
end})
if resumeTrainer then
    local m=currentMap()
    if m and not opt.fly and #(opt.npcChoices[m.Name] or {})>0 then
        trainers.on,trainers.zone,trainers.nextAt=true,m.Name,os.clock()+2
    end
end
toggle(npcPage,"Repeat NPC","repeatNPC","Repeat the route when rematches are available.")
slider(npcPage,"Round Delay (seconds)","npcDelay",1,600)
toggle(chat,"Auto Battle","battle","Prefer the highest estimated damage. Skip immune targets and empty moves.")
choice(chat,"Move Learning","learnMode",{"Manual","Smart","Skip"})
chat:Paragraph({Title="Level-up moves",Desc="Smart upgrades similar attacks and skips uncertain choices. Skip keeps your four moves. Manual leaves the decision to you."})
toggle(chat,"Run from Hordes","skipHorde","Flee normal hordes. Hold for shinies, Target Species or unverified groups.")
chat:Input({Title="Discord Webhook • Horde Alerts",Desc="Optional. Session only. Clear to disable. Sends map and target names once per protected horde.",Value="",Placeholder="https://discord.com/api/webhooks/...",Callback=function(value)
    local url=tostring(value or ""):match("^%s*(.-)%s*$")
    trainers.webhook=url:match("^https://discord%.com/api/webhooks/%d+/[%w_%-]+$")
end})
toggle(chat,"Show Damage Estimates","showDamage","Includes buffs, STAB and type matchups. * marks estimated stats. Excludes critical hits.")
local function areas()
    updateMap()
    local seen,options={},{"Nearest","Lock Area"}
    for _,label in ipairs(trainers.caves) do
        seen[label]=true
        table.insert(options,label)
    end
    for obj,area in pairs(bushes) do
        if obj.Parent and not seen[area] then
            seen[area]=true
            table.insert(options,area)
        end
    end
    return options
end
local areaPicker=choice(farm,"Encounter Area","area",areas())
button(farm,"Refresh Areas","Scan the current map.",function()
    areaPicker:Refresh(areas())
end)
button(farm,"Set Farm Center","Lock Area uses the nearest encounter patch.",function()
    updateMap()
    local r=rig()
    if r and not inBattle() then anchor,bush,lockedArea,avoid=r.Position,nil,nil,nil; notify("Farm center saved") end
end)
slider(farm,"Search Radius (studs)","range",10,450)
if env.AquaResumeHealOnce then
    env.AquaResumeHealOnce=nil
    opt.autoHeal=true
end
toggle(farm,"Auto Heal","autoHeal","Return after battle if this slot faints or runs out of attack PP. Works with Auto Battle, Auto Farm and Auto NPC.")
slider(farm,"Party Slot","healSlot",1,5)
local zones,folders={},{}
for _,zone in ipairs(templates:GetChildren()) do
    if not zone.Name:find("Skins") and zone.Name~="Starters" and zone.Name~="Special" and zone.Name~="WishingEgg" then
        local name=zone.Name:gsub("(%a)(%d)","%1 %2"):gsub("(%l)(%u)","%1 %2")
        folders[name]=zone
        table.insert(zones,name)
    end
end
table.sort(zones)
local function species(zone)
    local list,seen={},{}
    local folder=folders[zone]
    if not folder then return list end
    for _,m in ipairs(folder:GetDescendants()) do
        if m:IsA("Model") then
            local name=m.Name
            local template=at(m,"Visual") or m.Parent==folder
            if template and not name:find("Shiny") and not seen[name] then
                seen[name]=true
                table.insert(list,name)
            end
        end
    end
    table.sort(list)
    return list
end
local function zoneFor(area)
    if table.find(trainers.caves,area) then
        return folders["Sukuna Cave"] and "Sukuna Cave" or (folders["Cursed King's Cave"] and "Cursed King's Cave" or nil)
    end
    local key=tostring(area):gsub("^Section%((.-)%)$","%1"):lower():gsub("%W","")
    for name,folder in pairs(folders) do
        if folder.Name:lower()==key then return name end
    end
    return nil
end
opt.zone=zoneFor(opt.area) or (folders[opt.zone] and opt.zone) or "Route 1"
local function filtered(name)
    local result={}
    local allowed=species(name)
    for _,unit in ipairs(opt.targets[name] or {}) do
        if table.find(allowed,unit) then table.insert(result,unit) end
    end
    opt.targets[name]=result
    return table.clone(result)
end
filtered(opt.zone)
local unitPicker
watchCatch=function(enemy)
    if watched[enemy] or not opt.catchOnce or not selected(enemy) then return end
    local zone=opt.zone
    local name=enemy.Name:gsub("%s*%(Shiny%)$","")
    local function confirmed()
        if not active or not opt.catchOnce or not enemy:GetAttribute("BattleCaught") then return end
        local list=opt.targets[zone]
        local index=list and table.find(list,name)
        if not index then return end
        table.remove(list,index)
        local saved=pcall(saveConfig)
        if zone==opt.zone and unitPicker then
            pcall(function() unitPicker:Select(table.clone(list)) end)
        end
        notify("Caught "..name.." • Removed from "..zone..(saved and "" or " • Save failed"))
    end
    watched[enemy]=enemy:GetAttributeChangedSignal("BattleCaught"):Connect(confirmed)
    confirmed()
end
button(shiny,"Open AniDex","Open the in-game AniDex. Right Shift hides Aqua.",function()
    local dex=at(pg,"Menus","AnidexV2_Ui")
    local event=game:GetService("ReplicatedStorage"):FindFirstChild("ToggleAnidex")
    if not dex or not event or not event:IsA("BindableEvent") then
        notify("AniDex is not ready yet.")
        return
    end
    if dex.Enabled then notify("AniDex is already open."); return end
    if world:GetAttribute("NoAnidex") or inBattle() or travelling or player:GetAttribute("DialogueOpen") or player:GetAttribute("InCutscene") then
        notify("AniDex is unavailable right now.")
        return
    end
    event:Fire()
end)
do
    local data=require(game:GetService("ReplicatedStorage").Data.AnimonData)
    local names,ids,labels={},{},{}
    for _,id in ipairs(data.CellOrder) do
        if data.CellTypes[id] then
            local item=data.Items[id]
            local label=item and item.name or id
            if ids[label] then label=label.." ("..id..")" end
            ids[label],labels[id]=id,label
            table.insert(names,label)
        end
    end
    trainers.cellLabels=labels
    shiny:Dropdown({Title="Shiny Catch Ball",Desc="Only for shiny encounters.",Values=names,Value=labels[opt.shinyCell],Multi=false,Callback=function(v)
        local name=type(v)=="table" and v[1] or v
        if ids[name] then opt.shinyCell=ids[name]; pcall(saveConfig) end
    end})
    shiny:Dropdown({Title="Catch Ball",Desc="Used for selected non-shiny species. No automatic substitution. Rare cells are consumed if selected.",Values=names,Value=labels[opt.catchCell],Multi=false,Callback=function(value)
        local name=type(value)=="table" and value[1] or value
        if ids[name] and opt.catchCell~=ids[name] then
            opt.catchCell=ids[name]
            pcall(saveConfig)
        end
    end})
end
toggle(shiny,"Weaken Before Catch","weaken","Normal targets only. Max damage must be below HP. Critical hits can KO. Retries missed catches.")
slider(shiny,"Target HP (%)","catchHP",1,60)
toggle(shiny,"Catch Once","catchOnce","Remove each caught species from this area’s selection.")
local zonePicker=shiny:Dropdown({Title="Catch Area",Values=zones,Value=opt.zone,Multi=false,Callback=function(v)
    local name=type(v)=="table" and v[1] or v
    if not folders[name] or name==opt.zone then return end
    opt.zone=name
    if zoneFor(opt.area) and zoneFor(opt.area)~=name then areaPicker:Select("Nearest") end
    local saved=filtered(name)
    if unitPicker then
        unitPicker:Select({})
        unitPicker:Refresh(species(name))
        unitPicker:Select(saved)
    end
end})
unitPicker=shiny:Dropdown({Title="Target Species",Desc="Select species and evolutions in this area.",Values=species(opt.zone),Value=table.clone(picks()),Multi=true,AllowNone=true,Callback=function(v)
    if type(v)~="table" then return end
    local allowed=species(opt.zone)
    local result={}
    for k,item in pairs(v) do
        local name=item==true and k or item
        if table.find(allowed,name) and not table.find(result,name) then table.insert(result,name) end
    end
    opt.targets[opt.zone]=result
end})
syncZone=function(area)
    local name=zoneFor(area)
    if name and name~=opt.zone then zonePicker:Select(name) end
end
toggle(shiny,"Auto Catch Shinies","catch","Throw the selected Shiny Catch Ball once per shiny without attacking.")
shiny:Paragraph({Title="Shiny Protection",Desc="Unverified wild Pirate Hunter can be attacked. Other unverified wild targets pause for F7."})
side.densToggle=story:Toggle({Title="Auto Den Rewards",Desc="Visit Route 1, Shibuya and Route 2 once. Skip claimed rewards. Start outdoors.",Value=false,Callback=function(v)
    if side.setDens then return side.setDens(v) end
    if v then
        notify("Den travel is still loading. Try again shortly.")
        if side.densToggle then side.densToggle:Set(false) end
    end
end})
story:Toggle({Title="Include Marine Outpost Den",Desc="Enable only after unlocking Map 4. Applies to the next run.",Value=false,Callback=function(v)
    side.includeMarine=v==true
end})
side.setup(story)
toggle(story,"Auto Dialogue","talk","Advance text without choosing purchases or move changes.")
toggle(chat,"Auto Swap","swap","Auto Battle also selects a teammate when prompted.")
toggle(chat,"Auto Continue","ending","Advance combat dialogue, full-screen Continue prompts, results and level-ups.")
toggle(story,"Auto Collect","collect","Collect nearby AniCells and Star Candies.")
slider(story,"Pickup Radius (studs)","radius",5,120)
local healMaps={["Route 1"]="Map1(TimberTown)",Shibuya="Map2(Shibuya)",["Dawn Island"]="Map3(DawnIsland)",["Marine Ford"]="Map4(MarineOutpost)"}
local function mapPath(destination)
    local exits={
        ["Map2(ShibuyaMall)"]={["Map2(Shibuya)"]={"ToShibuya"}},
        ["Map1(TimberTown)"]={ ["Map2(Tunnel)"]={"Section(Route1)","TunnelEnter"}, ["Map1(Route1Cave)"]={"Triggers","CaveStart"} },
        ["Map2(Tunnel)"]={ ["Map1(TimberTown)"]={"Tunnel","ToRoute1"}, ["Map2(Shibuya)"]={"Tunnel","ToShibuya"} },
        ["Map2(Shibuya)"]={ ["Map2(ShibuyaMall)"]={"ToShibuyaMall"}, ["Map2(Tunnel)"]={"ToTunnel"}, ["Map2(ShibuyaStation)"]={"ToShibuyaStation"} },
        ["Map2(ShibuyaStation)"]={ ["Map2(Shibuya)"]={"ToShibuya"}, ["Map2(DevilsSewer)"]={"ShibuyaStation","DevilsSewerEntrance","DevilsSewerEnter"}, ["Map3(DawnIsland)"]={"NPCs","Misc","Conductor"} },
        ["Map2(DevilsSewer)"]={ ["Map2(ShibuyaStation)"]={"ToShibuyaStation"} },
        ["Map3(DawnIsland)"]={ ["Map2(ShibuyaStation)"]={"MapBuilds","Npcs","WaPieceGreeter"}, ["Map4(MarineOutpost)"]={"Surf","ToMarineFord"} },
        ["Map4(MarineOutpost)"]={ ["Map3(DawnIsland)"]={"ToDawnIsland"} },
        ["Map1(Route1Cave)"]={ ["Map1(TimberTown)"]={"Section(Route1Cave)","CaveExit"}, ["Map1(SecretLair)"]={"ToSecretLair"} },
        ["Map1(SecretLair)"]={ ["Map1(Route1Cave)"]={"ToRoute1Cave"} },
    }
    local start=player:GetAttribute("CurrentMap")
    if not start then return nil end
    local queue={start}
    local paths={[start]={}}
    for i=1,20 do
        local current=queue[i]
        if not current or current==destination then break end
        for nextMap,path in pairs(exits[current] or {}) do
            if not paths[nextMap] then
                paths[nextMap]=table.clone(paths[current])
                table.insert(paths[nextMap],{from=current,to=nextMap,path=path})
                table.insert(queue,nextMap)
            end
        end
    end
    return paths[destination]
end
local function healDoor(map)
    local saved=opt.healLocations[map.Name]
    local reference=map.Name=="Map2(Shibuya)" and Vector3.new(-13.53,.397,-68.32)
    if type(saved)=="table" and #saved==3 then reference=Vector3.new(saved[1],saved[2],saved[3]) end
    local door,score=nil,math.huge
    for _,v in ipairs(map:GetDescendants()) do
        if v.Name=="EntranceTrigger" and v:IsA("BasePart") and v.Parent.Name=="AniCenter" and not v:FindFirstAncestor("BattleScenes") then
            local cost=reference and (v.Position-reference).Magnitude or v.Position.X
            if cost<score then door,score=v,cost end
        end
    end
    if door then
        local pos=door.Position
        opt.healLocations[map.Name]={pos.X,pos.Y,pos.Z}
    end
    return door
end
if not healMaps[opt.healZone] then opt.healZone="Route 1" end
choice(travelPage,"Healing Center","healZone",{"Route 1","Shibuya","Dawn Island","Marine Ford"})
function trainers.travelPrompt(line,dest)
    for _,bad in ipairs({"trade","purchase","buy ","sell ","robux","rematch","battle","quest","invite","gift","delete"}) do
        if line:find(bad,1,true) then return false end
    end
    local name=dest:match("%((.-)%)") or ""
    name=name:gsub("(%l)(%u)","%1 %2"):lower()
    if #name>0 and line:find(name,1,true) then return true end
    if dest=="Map3(DawnIsland)" and line:find("route 2",1,true) then return true end
    for _,word in ipairs({"travel","teleport","board","train","ride","surf","enter","leave","depart","return to","go to","proceed","continue"}) do
        if line:find("%f[%a]"..word.."%f[%A]") then return true end
    end
    return false
end
local function followMaps(path,dest,zone,heal,keepGoing)
    local lastGate
    for i=1,#path+1 do
        local leg=path[i]
        local expected=leg and leg.from or dest
        local gate=leg and leg.path[#leg.path]
        local outbound=gate=="Conductor"
        local train=outbound or gate=="WaPieceGreeter"
        local ticket=outbound and "Wa Piece Train -> Route 2" or "Wa Piece Train -> Shibuya Station"
        local confirmTransition=train or gate=="ToSecretLair" or gate=="ToRoute1Cave" or gate=="TunnelEnter" or (gate=="ToShibuya" and expected=="Map2(Tunnel)")
        local attempts,retryAt=0,0
        local untilTime=os.clock()+120
        local stable,previous,previousRoot,previousMap
        local stage=("Step %d/%d • %s"):format(i,#path+1,expected)
        while true do
            if keepGoing and not keepGoing() then return end
            if not active or paused or inBattle() or player:GetAttribute("InRaid") then return end
            local map=currentMap()
            if confirmTransition and map and map.Name==leg.to then break end
            local root,h=rig()
            local fade=at(pg,"ChunkFadeGui")
            local cover=fade and fade:FindFirstChildWhichIsA("Frame")
            local loading=cover and visible(cover) and cover.BackgroundTransparency<.98
            if lastGate and map and map.Name==lastGate.from then
                local box=at(mainUI("ConfirmBox_Ui"),"Box")
                local question=box and box:FindFirstChild("Question",true)
                local yes=at(box,"YesButton")
                local bubble=at(pg,"World","DialogueBubble","Bubble")
                if not visible(box) and visible(bubble) and (lastGate.path[#lastGate.path]=="Conductor" or lastGate.path[#lastGate.path]=="WaPieceGreeter") then
                    trainers.continueText(bubble)
                    retryAt=os.clock()+3
                elseif visible(question) and question:IsA("TextLabel") and usable(yes) then
                    local line=question.Text:lower()
                    if trainers.travelPrompt(line,lastGate.to) then
                        local sent=click(yes,function()
                            return travelling and active and not paused and not inBattle() and currentMap()==map
                                and visible(question) and question.Text:lower()==line and usable(yes)
                        end)
                        if sent then say("Travel • waiting for map change"); trainers.debug("Travel","yes","Yes sent • "..lastGate.to)
                        elseif os.clock()>=busyUntil then say("Travel • waiting for Yes button to be clear") end
                    end
                    retryAt=os.clock()+5
                end
            end
            local point
            local reason="waiting for map"
            if map and map.Name==expected then
                reason="waiting for transition"
                if root and h and h.Health>0 and h.WalkSpeed>0 and not root.Anchored and not player:GetAttribute("InCutscene") and not loading then
                    if leg then
                        point=map
                        for _,key in ipairs(leg.path) do point=point and (point:FindFirstChild(key) or point:FindFirstChild(key,true)) end
                        reason="waiting for gate "..leg.path[#leg.path]
                    elseif heal then
                        point=healDoor(map)
                        reason="waiting for AniCenter"
                    else
                        point=map:FindFirstChildWhichIsA("BasePart",true) and map
                        reason="waiting for terrain"
                    end
                end
            end
            if point and (point==map or point:IsA("PVInstance")) then
                if point~=previous or root~=previousRoot or map~=previousMap then stable=os.clock() end
                previous,previousRoot,previousMap=point,root,map
                if os.clock()-stable>=1.2 and os.clock()>=retryAt and attempts<5 then
                    if leg or heal then
                        lastGate=leg
                        local cf=point:GetPivot()
                        local offset=leg and 2 or 1
                        if train then
                            local detector=point:FindFirstChildWhichIsA("ClickDetector",true)
                            if not detector or point:GetAttribute("TravelNPC")~=ticket then
                                notify("Train NPC unavailable • "..gate); return
                            end
                            local pos=cf:PointToWorldSpace(Vector3.new(0,1,-5))
                            player.Character:PivotTo(CFrame.lookAt(pos,Vector3.new(cf.Position.X,pos.Y,cf.Position.Z)))
                            root.AssemblyLinearVelocity=Vector3.zero
                            task.wait(.65)
                            if not active or paused or inBattle() or (keepGoing and not keepGoing()) then return end
                            if currentMap()==map and detector.Parent and not player:GetAttribute("InCutscene") then
                                local distance=(root.Position-cf.Position).Magnitude
                                if distance<=detector.MaxActivationDistance then fireclickdetector(detector) end
                            end
                        elseif confirmTransition and attempts>0 then
                            -- Re-enter from outside the trigger if the first touch was missed.
                            local z=(attempts%2==1 and 1 or -1)*6
                            player.Character:PivotTo(cf*CFrame.new(0,2,z))
                            h:MoveTo(cf.Position)
                        else
                            player.Character:PivotTo(cf*CFrame.new(0,offset,0))
                        end
                        root.AssemblyLinearVelocity=Vector3.zero
                        root.AssemblyAngularVelocity=Vector3.zero
                    end
                    if not confirmTransition then break end
                    attempts=attempts+1
                    retryAt=os.clock()+9
                end
                reason=attempts>0 and ("waiting for "..leg.to.." • "..gate.." "..attempts.."/5") or "waiting for stability"
            else
                previous=nil
            end
            if not visible(at(mainUI("ConfirmBox_Ui"),"Box")) then say(stage.." • "..reason) end
            if os.clock()>=untilTime then notify(stage.." • Timed out after 120s "..reason); return end
            task.wait(.25)
        end
    end
    if heal then pcall(saveConfig) end
    notify((heal and "At AniCenter • " or "Arrived • ")..zone)
    return true
end
local function travelTask(callback)
    if travelling then notify("Travelling"); return end
    travelling=true
    task.spawn(function()
        local ok,err=pcall(callback)
        travelling=false
        if not ok then warn(tostring(err)); notify("Travel interrupted") end
    end)
end
function trainers.hop(auto)
    if travelling or inBattle() or player:GetAttribute("InRaid") then notify("Finish travel or battle first."); return end
    travelTask(function()
        halt()
        local cursor=nil
        local ids={}
        local seen={}
        for page=1,5 do
            local url=("https://games.roblox.com/v1/games/%s/servers/Public?sortOrder=Asc&excludeFullGames=true&limit=100"):format(tostring(game.PlaceId))
            if cursor then url=url.."&cursor="..http:UrlEncode(cursor) end
            local ok,data=pcall(function() return http:JSONDecode(game:HttpGet(url)) end)
            if not active then return end
            if not ok or type(data)~="table" or type(data.data)~="table" then
                trainers.debug("Travel","servers","Server list unavailable • "..tostring(data),true)
                notify("Server list unavailable. Try again later."); return
            end
            for _,server in ipairs(data.data) do
                local id=server.id
                if type(id)=="string" and id~="" and id~=game.JobId and (not auto or (opt.huntVisited[id] or 0)<os.time()-1200) and not seen[id] and tonumber(server.playing) and tonumber(server.maxPlayers) and tonumber(server.playing)<tonumber(server.maxPlayers) then
                    seen[id]=true
                    table.insert(ids,id)
                end
            end
            cursor=data.nextPageCursor
            if #ids>0 or not cursor or cursor=="" then break end
        end
        if #ids==0 then notify("No other open server found."); return end
        local service=game:GetService("TeleportService")
        local function valid()
            return not auto or (opt.huntHop and not paused and not (opt.farm and opt.huntDabura and not opt.huntGiant and workspace:GetAttribute("MeteorCrashMap")==nil) and trainers.hunt.signature()==auto and (not opt.huntDabura or trainers.hunt.hopMeteor==(workspace:GetAttribute("MeteorCrashMap")~=nil)))
        end
        if not valid() then return end
        if auto then
            for id,t in pairs(opt.huntVisited) do if t<os.time()-1200 then opt.huntVisited[id]=nil end end
            opt.huntVisited[game.JobId]=os.time()
            if not pcall(saveConfig) then notify("Cannot save hunt settings"); return end
        else pcall(saveConfig) end
        if auto or queue_on_teleport or queue_on_tp then
            if not trainers.hunt.queued then
                local q=queue_on_teleport or queue_on_tp
                local ok,result=pcall(q,[[repeat task.wait(1) until game:IsLoaded() and game.Players.LocalPlayer
if game.GameId==9936837729 and not getgenv().AquaAnimonStatus then
    loadstring(game:HttpGet("https://raw.githubusercontent.com/aquapy1075-blip/animecardzenith/main/animecardzenith.lua?t="..os.time()"))()
end]])
                if not ok or result==false then notify("Teleport queue unavailable"); if auto then return end
                else trainers.hunt.queued=true end
            end
        end
        for attempt=1,math.min(3,#ids) do
            if not valid() then return end
            if not active or inBattle() or player:GetAttribute("InRaid") then return end
            local id=table.remove(ids,math.random(#ids))
            local failed=false
            local conn=service.TeleportInitFailed:Connect(function(who,result,msg,place,options)
                if who==player and place==game.PlaceId and (not options or options.ServerInstanceId=="" or options.ServerInstanceId==id) then
                    failed=true
                    trainers.debug("Travel","hop"..attempt,tostring(result).." • "..tostring(msg),true)
                end
            end)
            say("Joining another server • attempt "..attempt)
            local ok,err=pcall(function() service:TeleportToPlaceInstance(game.PlaceId,id,player) end)
            local deadline=os.clock()+15
            while active and ok and not failed and os.clock()<deadline do task.wait(.25) end
            conn:Disconnect()
            if not active then return end
            if ok and not failed then notify("Server change requested. If still here, retry Hop Server."); return end
            if not ok then trainers.debug("Travel","hop"..attempt,tostring(err),true) end
            task.wait(1)
        end
        notify("Could not join another server.")
    end)
end
button(travelPage,"Hop Server","Join a different public server. Run the loader again after joining.",function() trainers.hop(false) end)
function trainers.bossTravel(giant)
    if paused or opt.fly or inBattle() or player:GetAttribute("InRaid") then notify("Resume, turn off Fly and finish battle first."); return end
    local zone=giant and "Map3(DawnIsland)" or "Map1(SecretLair)"
    local title=giant and "Ancient Giant" or "Dabura"
    local marker=giant and "AncientGiantRaidWalkTo" or "DaburaRaidWalkTo"
    local function allowed()
        return active and not paused and not inBattle() and not player:GetAttribute("InRaid")
    end
    travelTask(function()
        halt()
        if trainers.on then trainers.stop() end
        opt.farm,opt.sideQuest,opt.collect,opt.eventAuto=false,false,false,false
        local route=mapPath(zone)
        if not route then notify("No route to "..title.." from here."); return end
        if #route>0 and not followMaps(route,zone,title.." area",false,allowed) then return end
        local deadline=os.clock()+20
        repeat
            if not allowed() then return end
            local m=currentMap()
            local r,h=rig()
            if m and m.Name==zone and r and h and h.WalkSpeed>0 and not r.Anchored and not player:GetAttribute("InCutscene") then
                local spot=m:FindFirstChild(marker,true)
                if spot and spot:IsA("PVInstance") and not spot:FindFirstAncestor("BattleScenes") then
                    local pos=spot:GetPivot().Position+Vector3.new(0,3,0)
                    player.Character:PivotTo(CFrame.new(pos))
                    task.wait(1)
                    local after=rig()
                    if after and currentMap()==m and (after.Position-pos).Magnitude<12 then
                        notify("At "..title.." raid entrance."); return
                    end
                    notify(title.." position not confirmed."); return
                end
            end
            say("Waiting for "..title.." raid marker")
            task.wait(.5)
        until os.clock()>deadline
        notify(giant and "Ancient Giant marker not loaded." or "Dabura marker missing. Check Meteor Crash.")
    end)
end
button(travelPage,"Teleport to Ancient Giant","Dawn Island • Stops farming, quests and collection.",function() trainers.bossTravel(true) end)
button(travelPage,"Teleport to Dabura","Meteor Crash • Secret Lair via Sukuna Cave. Stops farming, quests and collection.",function() trainers.bossTravel(false) end)

function recovery.run(huntValid,huntCheck)
    local origin=currentMap()
    local root=rig()
    local home=recovery.home
    local function allowed()
        return active and not paused and ((huntValid and huntValid()) or (not huntValid and recovery.enabled())) and not inBattle() and not player:GetAttribute("InRaid")
    end
    local function waitFor(check,seconds)
        local deadline=os.clock()+seconds
        repeat
            if not allowed() then return false end
            if check() then return true end
            task.wait(.2)
        until os.clock()>deadline
        return false
    end
    if not origin or not root or not allowed() then return end
    local room=at(world,"SharedRooms","Room(AniCenter)")
    local nurse=at(room,"Nurse","HumanoidRootPart")
    local detector=at(room,"Nurse","ClickDetector")
    local door=at(room,"AniDoor")
    if not nurse or not detector then
        trainers.debug("Heal","missing","AniCenter nurse or detector is not loaded",true)
        return
    end
    local r,h=rig()
    if not r or not h or h.WalkSpeed<=0 or r.Anchored or player:GetAttribute("InCutscene") then return end
    local nursePos=nurse.Position+nurse.CFrame.LookVector*5
    trainers.debug("Heal","direct","Teleporting directly to AniCenter nurse")
    player.Character:PivotTo(CFrame.lookAt(nursePos,nurse.Position))
    if not waitFor(function()
        local current,hum=rig()
        return current and hum and hum.WalkSpeed>0 and not current.Anchored and (current.Position-nurse.Position).Magnitude<=15
    end,12) then
        trainers.debug("Heal","direct-failed","Direct nurse teleport did not reach AniCenter",true)
        return
    end
    local healed=false
    for attempt=1,3 do
        if not allowed() then return end
        local pos=nurse.Position+nurse.CFrame.LookVector*(attempt==1 and 4 or 7)
        local r,h=rig()
        if not r or not h then return end
        h:MoveTo(pos)
        if not waitFor(function() return (r.Position-pos).Magnitude<2 end,4) then
            if not allowed() then return end
            player.Character:PivotTo(CFrame.lookAt(pos,nurse.Position))
        end
        task.wait(2)
        if not allowed() then return end
        say("Auto Heal • nurse "..attempt.."/3")
        local distance=(r.Position-nurse.Position).Magnitude
        local ok,result=false,"out of range"
        if distance<=detector.MaxActivationDistance then ok,result=pcall(fireclickdetector,detector) end
        local sent=ok and result~=false
        trainers.debug("Heal","nurse"..attempt,string.format("Nurse %d/3 • %.1f studs • ",attempt,distance)..(sent and "waiting for dialogue" or tostring(result)),not sent)
        local started=false
        local quiet=os.clock()
        local nextClick=quiet+1
        waitFor(function()
            local bubble=at(pg,"World","DialogueBubble","Bubble")
            local now=os.clock()
            if visible(bubble) then
                started=true
                if now>=nextClick then
                    trainers.continueText(bubble)
                    nextClick=now+1.25
                end
                quiet=now
            elseif h.WalkSpeed<=0 or r.Anchored or player:GetAttribute("InCutscene") then
                quiet=now
            elseif now-quiet>(started and 4 or 8) then return true end
            return false
        end,sent and 35 or 1)
        if not allowed() then return end
        if (huntCheck and huntCheck()) or (not huntCheck and recovery.checkParty()==false) then trainers.debug("Heal","ok","Party recovery confirmed"); healed=true; break end
        trainers.debug("Heal","retry"..attempt,started and "Party recovery not confirmed" or "No nurse dialogue",true)
        task.wait(3)
    end
    if huntCheck then return healed end
    if not healed then
        recovery.failed=true
        say("Auto Heal • nurse failed, farming paused")
        notify("Healing not confirmed. Check the nurse and toggle Auto Heal to retry.")
        return
    end
    if not allowed() then return end
    if not home then
        trainers.debug("Heal","no-return","Heal complete • no farm return point saved")
        recovery.checkAt=nil
        recovery.pending,recovery.locked=false,false
        recovery.last=os.clock()
        return
    end
    if player:GetAttribute("CurrentMap")~=home.zone then
        if door and player:GetAttribute("InIndoorArea") then
            player.Character:PivotTo(door.CFrame+Vector3.new(0,3,0))
            if not waitFor(function() return not player:GetAttribute("InIndoorArea") end,30) then return end
        end
        local back=mapPath(home.zone)
        if not back or not followMaps(back,home.zone,"Returning to farm",false,allowed) or not allowed() then return end
    end
    trainers.debug("Heal","back","Returning to "..home.zone)
    if home.zone=="Map1(Route1Cave)" and trainers.caveSelected() then
        local previous=trainers.caveState
        trainers.caveState=nil
        anchor,bush,avoid,lockedArea=nil,nil,nil,nil
        halt()
        if waitFor(function()
            updateMap()
            local r,h=rig()
            return map and map.Name==home.zone and r and h and not r.Anchored and h.WalkSpeed>0 and not player:GetAttribute("InCutscene")
        end,12) and allowed() and trainers.caveSelected() then
            if previous and previous.area==opt.area and previous.confirmed then
                player.Character:PivotTo(previous.confirmed)
            else
                trainers.caveStep(rig())
            end
        end
    elseif home.sea then
        trainers.shoreTries=0
        trainers.shoreClick=nil
        trainers.sailing=nil
    else
        local arrived=false
        for attempt=1,3 do
            if not allowed() then return end
            player.Character:PivotTo(home.cf)
            task.wait(.8)
            local r=rig()
            if r and (r.Position-home.cf.Position).Magnitude<15 then arrived=true; break end
        end
        if not arrived then
            trainers.debug("Heal","returnFail","Farm position not confirmed",true)
            recovery.failed=true
            return
        end
    end
    recovery.checkAt=nil
    recovery.home=nil
    trainers.nextAt=os.clock()+2
    recovery.pending,recovery.locked=false,false
    recovery.last=os.clock()
end
function trainers.hunt.setup()
    local H=trainers.hunt
    local page=win:Tab({Title="Boss Hunt",Icon="swords"})
    local rs=game:GetService("ReplicatedStorage").Remotes
    local defs={
        Giant={map="Map3(DawnIsland)",spot="Ancient Giant",walk="AncientGiantRaidWalkTo",flag="huntGiant"},
        Dabura={map="Map1(SecretLair)",spot="Corrupted Tyrant RAID SPOT",walk="DaburaRaidWalkTo",flag="huntDabura"}
    }
    local function log(msg,bad)
        H.message=msg
        trainers.debug("Hunt",msg,msg,bad)
    end
    local function waitUntil(test,seconds,valid)
        local deadline=os.clock()+seconds
        repeat
            if not active or (valid and not valid()) then return end
            local result=test()
            if result then return result end
            task.wait(.25)
        until os.clock()>deadline
    end
    local function call(remote,...)
        local args=table.pack(...)
        local result,done
        task.spawn(function()
            local ok,data=pcall(function() return remote:InvokeServer(table.unpack(args,1,args.n)) end)
            if ok then result=data end
            done=true
        end)
        if waitUntil(function() return done end,8) then return result end
    end
    local function ids()
        local data,snapshot
        local pc=rs.PCRemotes
        local conn=pc.PC_Data.OnClientEvent:Connect(function(d)
            if type(d)=="table" and type(d.party)=="table" then data,snapshot=d.party,d end
        end)
        local sent=pcall(function() pc.PC_Request:FireServer() end)
        if sent then waitUntil(function() return data end,6) end
        conn:Disconnect()
        if not data then return end
        local result={}
        for i=1,5 do
            if data[i] then
                if not data[i].pid or i~=#result+1 then return end
                result[i]=data[i].pid
            end
        end
        if #result>0 then return result,snapshot end
    end
    local function same(a,b)
        if not a or not b or #a~=#b then return false end
        for i,v in ipairs(a) do if tostring(v)~=tostring(b[i]) then return false end end
        return true
    end
    -- PC arrangements refer to positions in this snapshot, never persistent IDs.
    local function arrange(data,want)
        if not data or not data.token or type(data.boxes)~="table" then return nil,"PC snapshot unavailable" end
        local count,size=tonumber(data.maxBoxes),tonumber(data.maxPerBox) or 30
        if not count or count<1 or not want or #want<1 or #want>5 then return nil,"Invalid PC capacity or party" end
        local byId,partyRefs,boxes,used={},{},{},{}
        local function add(unit,ref)
            if type(unit)~="table" or not unit.pid or byId[tostring(unit.pid)] then return false end
            byId[tostring(unit.pid)]=ref
            return true
        end
        for i,u in pairs(data.party) do
            if u then
                local ref="P"..i
                if type(i)~="number" or i<1 or i>5 or not add(u,ref) then return nil,"Invalid party entry" end
                partyRefs[i]=ref
            end
        end
        for b,box in pairs(data.boxes) do
            if box then
                local n=tonumber(b)
                if not n or n<1 or n>count or type(box)~="table" then return nil,"Invalid PC box" end
                for k,u in pairs(box) do
                    if u then
                        local j=tonumber(k)
                        local ref="B"..b.."S"..k
                        if not j or j<1 or j>size or not add(u,ref) then return nil,"Invalid PC unit" end
                        boxes[tostring(b)]=boxes[tostring(b)] or {}
                        boxes[tostring(b)][tostring(k)]=ref
                    end
                end
            end
        end
        local target,spare={},{}
        for i,id in ipairs(want) do
            local ref=byId[tostring(id)]
            if not ref or used[ref] then return nil,"Missing or duplicate unit in slot "..i end
            used[ref]=true
            target[i]=ref
        end
        for _,ref in ipairs(partyRefs) do if not used[ref] then table.insert(spare,ref) end end
        local nextRef=1
        local function fill(b,k)
            local row=boxes[b] or {}
            row[k]=spare[nextRef]
            if row[k] then nextRef=nextRef+1 end
            if next(row) then boxes[b]=row else boxes[b]=nil end
        end
        for _,ref in ipairs(target) do
            local b,k=ref:match("^B(%d+)S(%d+)$")
            if b then fill(b,k) end
        end
        for i=1,count do
            if not spare[nextRef] then break end
            local b=tostring(i)
            for j=1,size do
                if not spare[nextRef] then break end
                local k=tostring(j)
                if not (boxes[b] and boxes[b][k]) then fill(b,k) end
            end
        end
        if spare[nextRef] then return nil,"No free PC space for outgoing units" end
        return {party=target,boxes=boxes}
    end
    local function party() return call(rs.AniCenterRemotes.AniCenter_GetParty) end
    local function matches(profile,units,full)
        if not units or #units~=#profile.ids then return false end
        for i,u in ipairs(units) do
            local saved=profile.units[i]
            if not saved or saved.name~=u.name or not u.moves then return false end
            if full and (not u.maxHp or u.hp~=u.maxHp) then return false end
            for j,m in ipairs(u.moves) do
                if saved.moves[j]~=m.id or (full and (not m.maxPp or m.pp~=m.maxPp)) then return false end
            end
            if #saved.moves~=#u.moves then return false end
        end
        return true
    end
    local function key(b) return b.."/"..opt[b.."Loader"] end
    local timer=page:Paragraph({Title="Ancient Giant",Desc="Waiting for Dawn Island"})
    local info=page:Paragraph({Title="Hunt status",Desc="Idle"})
    local function describe(ui,msg) pcall(function() ui:SetDesc(msg) end) end
    for _,boss in ipairs({"Giant","Dabura"}) do
        local b=boss
        local d=defs[b]
        toggle(page,"Auto Hunt "..b,d.flag,"Equip saved party, heal and join this raid.")
        choice(page,b.." Loader",b.."Loader",{"1","2","3"})
        local summary=page:Paragraph({Title=b.." party and moves",Desc="No party saved"})
        local function render()
            local profile=opt.raidProfiles[key(b)]
            local lines={}
            for i,u in ipairs(profile and profile.units or {}) do
                table.insert(lines,i..". "..u.name.." • "..table.concat(u.moves," / ").." → "..(u.order or "Auto"))
            end
            describe(summary,#lines>0 and table.concat(lines,"\n") or "No party saved")
        end
        H[b.."Render"]=render
        button(page,"Save "..b.." Party","Save party and moves to local config. No Teams slot required.",function()
            if travelling or H.busy or inBattle() or player:GetAttribute("InRaid") then notify("Finish the current action first."); return end
            local k=key(b)
            travelTask(function()
                local p=ids()
                local units=party()
                if not p or not units or #p~=#units then notify("Party unavailable. Open PC and retry."); return end
                local old=opt.raidProfiles[k]
                local profile={ids=p,units={}}
                for i,u in ipairs(units) do
                    local entry={name=u.name,moves={}}
                    for j,m in ipairs(u.moves) do entry.moves[j]=m.id end
                    if old and old.ids[i]==p[i] and same(entry.moves,old.units[i].moves) then entry.order=old.units[i].order end
                    profile.units[i]=entry
                end
                if not same(ids(),p) then notify("Party changed or PC unavailable. Retry."); return end
                opt.raidProfiles[k]=profile
                render()
                notify(pcall(saveConfig) and ("Saved "..k) or "Saved in memory only")
            end)
        end)
        page:Input({Title=b.." move sequence",Placeholder="Slot: moves, e.g. 2: 1 3 2 4",Callback=function(value)
            local profile=opt.raidProfiles[key(b)]
            local slot,seq=tostring(value):match("^%s*([1-5])%s*:%s*(.-)%s*$")
            local unit=profile and profile.units[tonumber(slot)]
            if not unit then notify("Save party first. Enter slot: moves."); return end
            seq=seq:gsub("[%s,%-]","")
            if seq=="auto" then unit.order=nil
            elseif #seq==0 or #seq>100 or seq:find("[^1-4]") then notify("Use 1-4 or auto"); return
            else
                for n in seq:gmatch(".") do if not unit.moves[tonumber(n)] then notify("Move unavailable"); return end end
                unit.order=seq
            end
            render()
            if not pcall(saveConfig) then notify("Could not save macro to disk") end
        end})
    end
    toggle(page,"Auto Hop Server","huntHop","Only after all enabled bosses are confirmed unavailable. Requires teleport queue.")
    local function clockText(m)
        local spot=m:FindFirstChild("AncientGiantRaidTimer",true)
        if not spot then return end
        local labels=spot:GetDescendants()
        table.insert(labels,spot)
        for _,label in ipairs(labels) do
            if label:IsA("TextLabel") and label.Visible and not (label:FindFirstAncestorWhichIsA("BillboardGui") and not label:FindFirstAncestorWhichIsA("BillboardGui").Enabled) then
                local mins,secs=label.Text:match("(%d+):(%d%d)")
                if mins and tonumber(secs)<60 and tonumber(mins)<=30 then return tonumber(mins)*60+tonumber(secs) end
            end
        end
    end
    local function scan(b)
        local d=defs[b]
        local m=currentMap()
        if not m or m.Name~=d.map then return end
        if b=="Giant" then
            local seconds=clockText(m)
            if seconds and seconds>0 then H.due=os.time()+seconds; return false end
        end
        local walk=m:FindFirstChild(d.walk,true)
        local target=m:FindFirstChild(d.spot,true)
        local trigger=b=="Dabura" and m:FindFirstChild("DaburaRaidTrigger",true)
        if b=="Dabura" and not trigger and not walk and m:FindFirstChild("AreaTrigger(Secret Lair)",true) then return false end
        if walk and walk:IsA("PVInstance") and (target or trigger) then
            local detector=(target and target:FindFirstChildWhichIsA("ClickDetector",true)) or (trigger and trigger:FindFirstChildWhichIsA("ClickDetector",true))
            if detector or trigger then
                if b=="Giant" then H.due=nil end
                return {walk=walk,detector=detector,trigger=trigger}
            end
        end
    end
    local function prepare(b,profile,valid)
        log(b.." • checking team")
        local current,data=ids()
        if not current then return "PC unavailable" end
        if not same(current,profile.ids) then
            local layout,err=arrange(data,profile.ids)
            if not layout then return err end
            if not valid() or inBattle() then return "Party switch cancelled" end
            local ok=pcall(function() rs.PCRemotes.PC_Commit:FireServer(data.token,data.currentBox or 1,layout) end)
            if not ok then return "PC switch unavailable" end
            task.wait(1)
        end
        if not same(ids(),profile.ids) or not matches(profile,party()) or not valid() then return "Party or moves changed. Save again." end
        local home=player.Character:GetPivot()
        log(b.." • healing party")
        local ok=recovery.run(function() return valid() end,function() return matches(profile,party(),true) end)
        if active and not inBattle() and currentMap() and currentMap().Name==defs[b].map and player.Character then player.Character:PivotTo(home) end
        if not ok or not valid() or not same(ids(),profile.ids) then return "Heal or team not confirmed" end
        local spot=scan(b)
        if not spot or not valid() then return "Boss unavailable after heal" end
        log(b.." • entering raid")
        player.Character:PivotTo(spot.walk:GetPivot()+Vector3.new(0,3,0))
        task.wait(1)
        if not valid() then return "Stopped" end
        local function inspectButton()
            return at(pg,"World","RaidInspect_Ui","Battle")
        end
        local attempts,retryAt,saw=0,0,false
        if visible(inspectButton()) then saw=true
        elseif spot.detector then fireclickdetector(spot.detector)
        elseif spot.trigger and spot.trigger:IsA("BasePart") then player.Character:PivotTo(spot.trigger.CFrame+Vector3.new(0,2,0)) end
        local panel=waitUntil(function()
            local slots=pg:FindFirstChild("PartySlots",true)
            if slots and visible(slots) and at(slots.Parent,"Ready") then return slots.Parent end
            for _,x in ipairs(pg:GetChildren()) do
                if x.Name:lower():find("raid") then
                    local btn=x:FindFirstChild("Ready",true)
                    if visible(btn) and at(btn.Parent,"PartySlots") then return btn.Parent end
                end
            end
            local battle=inspectButton()
            if visible(battle) then
                saw=true
                if attempts<3 and os.clock()>=retryAt and usable(battle) then
                    local function canPress()
                        local map=currentMap()
                        return valid() and map and map.Name==defs[b].map and battle==inspectButton() and usable(battle)
                    end
                    if canPress() and click(battle,canPress) then
                        attempts=attempts+1
                        retryAt=os.clock()+2
                        log(b.." • Battle sent "..attempts.."/3")
                    else
                        retryAt=os.clock()+.6
                    end
                end
            end
        end,20,valid)
        if not panel and saw then
            return attempts==0 and "Battle button blocked or inactive" or "Battle sent but lobby did not open"
        end
        if not panel then return "Raid lobby not detected" end
        local lobby=call(rs.RaidRemotes.Raid_Lobby)
        local refs,keys,seen={},{},{}
        for _,v in ipairs(lobby and lobby.roster or {}) do
            local i=tonumber(v.partyIndex)
            if i and v.ref then
                if refs[i] or seen[v.ref] or not profile.ids[i] then return "Ambiguous raid roster" end
                seen[v.ref]=true
                refs[i]=v.ref
                keys[i]=table.concat({tostring(v.ref),tostring(v.speciesId),tostring(v.shiny),tostring(v.skin)},"|")
            end
        end
        for i=1,#profile.ids do if not refs[i] then return "Raid party incomplete" end end
        local function open()
            return valid() and visible(panel) and opt.raidProfiles[key(b)]==profile
        end
        local function circle(i) return at(panel,"PartySlots","Slot"..i,"Circle") end
        local function check()
            local used,wrong={},{}
            for i=1,5 do
                local c=circle(i)
                local k=c and c:GetAttribute("RaidMonKey")
                if k then used[k]=true end
                if k~=keys[i] or (keys[i] and not visible(c)) then wrong[i]=true end
            end
            if not next(wrong) then return true end
            for i=1,#refs do
                if wrong[i] and not used[keys[i]] then return false,i end
            end
            return false
        end
        local function rowButton(i)
            local view=at(panel.Parent,"PCView")
            if view then
                for _,c in ipairs(view:GetDescendants()) do
                    if c.Name=="Circle" and usable(c) and c:GetAttribute("RaidMonKey")==keys[i] then return c end
                end
            end
        end
        task.wait(.6)
        for step=1,5 do
            if not open() then return "Lobby closed" end
            local matched,i=check()
            if matched or not i then break end
            local c=circle(i)
            if not usable(c) then break end
            log(b.." • selecting saved slot "..i)
            if not waitUntil(function()
                if c:FindFirstChild("SelectGlow") then return true end
                click(c,open)
            end,3,open) then break end
            if not waitUntil(function()
                local btn=rowButton(i)
                if btn and c:FindFirstChild("SelectGlow") then return click(btn,open) end
            end,3,open) then break end
            if not waitUntil(function() return c:GetAttribute("RaidMonKey")==keys[i] end,3,open) then break end
        end
        if not open() or not check() then return "Raid slots mismatch - Ready withheld" end
        rs.RaidRemotes.Raid_Lineup:FireServer(refs,nil)
        task.wait(.8)
        if not open() or not check() then return "Lineup changed - Ready withheld" end
        H.session={boss=b,profile=profile,steps={},start=os.clock()}
        rs.RaidRemotes.Raid_Lineup:FireServer(refs,true)
        log(b.." • lineup submitted")
    end
    function H.pick(panel,list)
        local s=H.session
        local index
        if not panel then return end
        for i,u in ipairs(s.profile.units) do
            local match=true
            for j=1,4 do
                local btn=at(panel,"Move"..j)
                local id=btn and btn:GetAttribute("MoveId")
                if id=="" then id=nil end
                if id~=u.moves[j] then match=false; break end
            end
            if match then
                if index then log("Duplicate movesets • cannot identify slot"); return end
                index=i
            end
        end
        if not index then log("Waiting for matching moveset"); return end
        local u=s.profile.units[index]
        if not u.order then return bestMove(list) end
        local step=s.steps[index] or {pos=1}
        s.steps[index]=step
        if step.last then
            local pp=movePP(at(panel,"Move"..step.last))
            if not pp then return end
            if pp<step.pp then step.pos=step.pos%#u.order+1; step.last=nil end
        end
        for offset=0,#u.order-1 do
            local pos=(step.pos+offset-1)%#u.order+1
            local n=u.order:sub(pos,pos)
            local btn=at(panel,"Move"..n)
            local pp=btn and movePP(btn)
            if not pp then return end
            if pp>0 then
                if usable(btn) then
                    return btn,function() step.pos=pos; step.last=n; step.pp=pp end
                end
                return
            end
        end
        log(u.name.." • macro out of PP")
    end
    local function signature()
        return (opt.huntGiant and key("Giant") or "-").."|"..(opt.huntDabura and key("Dabura") or "-")
    end
    local function meteorActive()
        return workspace:GetAttribute("MeteorCrashMap")~=nil
    end
    local function cycle(sig)
        local function valid()
            return active and not paused and not opt.fly and not inBattle() and signature()==sig
        end
        local unknown=false
        local order={"Giant","Dabura"}
        for _,b in ipairs(order) do
            local d=defs[b]
            if b=="Dabura" and opt.huntDabura and not meteorActive() then
                if not unknown then log("Dabura • no Meteor Crash, skipping cave") end
            elseif opt[d.flag] and not (b=="Giant" and H.due and H.due>os.time()) then
                if not valid() or player:GetAttribute("InRaid") then return end
                local profile=opt.raidProfiles[key(b)]
                do
                    log("Checking "..b)
                    local path=mapPath(d.map)
                    local found
                    local function canTravel()
                        return valid() and (b~="Dabura" or meteorActive())
                    end
                    if path and (#path==0 or followMaps(path,d.map,b,false,canTravel)) then
                        task.wait(3)
                        local result=waitUntil(function()
                            local v=scan(b)
                            if v~=nil then return {v} end
                        end,15,valid)
                        if result then found=result[1] end
                    end
                    if not valid() then return end
                    if b=="Dabura" and not meteorActive() then found=false end
                    if found then
                        if not profile then log("Save "..key(b).." party first"); return end
                        local err=prepare(b,profile,valid)
                        if err then log(b.." • "..err,true) end
                        return
                    elseif found==nil then unknown=true; log(b.." • map or raid status unknown",true) end
                end
            end
        end
        if valid() and not unknown then
            if opt.huntGiant and H.due and H.due<=os.time()+10 then return end
            log("No enabled boss available")
            if opt.huntHop then H.wantHop=sig; H.hopMeteor=opt.huntDabura and meteorActive() end
        end
    end
    function H.tick()
        local now=os.clock()
        local sig=signature()
        local meteor=opt.huntDabura and meteorActive()
        if H.meteor~=meteor then H.meteor=meteor; H.next=0; H.wantHop=nil end
        if not H.refresh or now>=H.refresh then
            H.refresh=now+1
            local m=currentMap()
            local seconds=m and m.Name==defs.Giant.map and clockText(m)
            if seconds==0 then H.due=nil end
            if seconds and seconds>0 then H.due=os.time()+seconds end
            local left=H.due and H.due-os.time()
            describe(timer,left and left>0 and string.format("%02d:%02d • %s",math.floor(left/60),left%60,seconds and "Dawn Island" or "Estimated") or "Check Dawn Island • 30 min cycle")
            describe(info,H.message or "Idle")
            if H.keys~=key("Giant")..key("Dabura") then
                H.keys=key("Giant")..key("Dabura")
                H.GiantRender(); H.DaburaRender()
            end
        end
        if H.lastSig~=sig then H.lastSig=sig; H.next=0; H.wantHop=nil; H.message=nil end
        if H.session then
            local s=H.session
            if inBattle() then s.seen=true; s.exit=nil; return false end
            if player:GetAttribute("InRaid") then return true end
            s.exit=s.exit or now
            if (s.seen and now-s.exit>4) or now-s.start>90 then
                H.session=nil; H.next=now+8; log("Checking raid status again")
            else return true end
        end
        if sig=="-|-" or paused or not active or inBattle() or player:GetAttribute("InRaid") then return false end
        -- An event watcher must not claim the movement loop between spawns.
        if opt.huntDabura and not meteor and not opt.huntGiant and (opt.farm or not opt.huntHop) and not H.busy then
            H.wantHop=nil
            H.next=0
            H.message="Waiting for Meteor Crash"
            return false
        end
        if travelling or H.busy or opt.fly or not rig() or not currentMap() or player:GetAttribute("InCutscene") then return true end
        if H.wantHop then
            local wanted=H.wantHop
            H.wantHop=nil
            if opt.huntHop and wanted==sig and H.hopMeteor==meteor then H.next=now+60; log("Searching for another server"); trainers.hop(sig) end
        elseif now>=(H.next or 0) then
            H.busy=true
            travelTask(function()
                local ok,err=pcall(cycle,sig)
                H.busy=nil
                H.next=os.clock()+math.min(30,math.max(1,(H.due or os.time()+30)-os.time()))
                if not ok then log(tostring(err),true) end
            end)
        end
        return true
    end
    H.signature=signature
end
trainers.hunt.setup()

local function travelHeal()
    local zone=opt.healZone
    local dest=healMaps[zone]
    local path=mapPath(dest)
    if not path then notify("No route to "..zone); return end
    local function allowed()
        local root,h=rig()
        return active and not paused and not inBattle() and not player:GetAttribute("InRaid") and root and h and h.Health>0
    end
    if not allowed() then notify("Finish battle or resume first."); return end
    if player:GetAttribute("InIndoorArea") then
        local nurse=at(world,"SharedRooms","Room(AniCenter)","Nurse","HumanoidRootPart")
        local root=rig()
        if #path==0 and nurse and (nurse.Position-root.Position).Magnitude<250 then
            player.Character:PivotTo(CFrame.lookAt(nurse.Position+nurse.CFrame.LookVector*5,nurse.Position))
        else notify("Leave the room before travelling.") end
        return
    end
    trainers.stop()
    opt.farm,opt.sideQuest,opt.fly,opt.collect=false,false,false,false
    halt()
    restoreMove()
    pcall(saveConfig)
    followMaps(path,dest,zone,true)
end
button(travelPage,"Teleport to Pawn Shop","Shibuya only. Waits up to 15 seconds for the shopkeeper.",function()
    if player:GetAttribute("CurrentMap")~="Map2(Shibuya)" then notify("Go to Shibuya first."); return end
    if player:GetAttribute("InIndoorArea") then notify("Exit the building first."); return end
    travelTask(function()
        local deadline=os.clock()+15
        repeat
            if not active or paused or player:GetAttribute("CurrentMap")~="Map2(Shibuya)" then return end
            if inBattle() or player:GetAttribute("InRaid") or player:GetAttribute("InIndoorArea") then notify("Travel unavailable here."); return end
            local map=currentMap()
            local root,h=rig()
            if map and root and h and h.Health>0 and not root.Anchored and not player:GetAttribute("InCutscene") then
                for _,obj in ipairs(map:GetDescendants()) do
                    if obj:GetAttribute("PawnShopNPC") and not obj:FindFirstAncestor("Rooms") and not obj:FindFirstAncestor("BattleScenes") then
                        local npc=obj:IsA("Model") and obj or obj:FindFirstAncestorOfClass("Model")
                        local part=at(npc,"HumanoidRootPart") or (obj:IsA("BasePart") and obj)
                        if part and part:IsA("BasePart") then
                            local target=part.Position
                            local pos=part.CFrame:PointToWorldSpace(Vector3.new(0,1,-4))
                            halt()
                            trainers.stop()
                            opt.farm,opt.sideQuest,opt.fly,opt.collect=false,false,false,false
                            restoreMove()
                            player.Character:PivotTo(CFrame.lookAt(pos,Vector3.new(target.X,pos.Y,target.Z)))
                            root.AssemblyLinearVelocity=Vector3.zero
                            return
                        end
                    end
                end
            end
            task.wait(.75)
        until os.clock()>=deadline
        notify("Pawn Shop NPC not found in loaded Shibuya.")
    end)
end)
button(travelPage,"Teleport to AniCenter","Route 1 leads to Timber Town. Stops farming, quests, flight and collection.",function()
    travelTask(travelHeal)
end)
local dance={on=false,played=false,nextStart=0,notes={},frame=0}
function dance.machine()
    local cabinet=at(currentMap(),"Ani-Dance On")
    return cabinet and cabinet:FindFirstChild("AniDanceStart",true)
end
function dance.travel()
    if inBattle() or player:GetAttribute("InRaid") then notify("Finish battle first."); return end
    local map=currentMap()
    if not map then return end
    local gate=at(map,"ToShibuyaMall")
    if not gate and not dance.machine() then notify("Go to Shibuya or Shibuya Mall first."); return end
    local root,h=rig()
    if not root or not h or h.Health<=0 or root.Anchored then return end
    halt()
    trainers.stop()
    opt.farm,opt.sideQuest,opt.fly,opt.collect=false,false,false,false
    restoreMove()
    if gate then player.Character:PivotTo(gate.CFrame*CFrame.new(0,2,0)) end
    local deadline=os.clock()+25
    repeat
        if not active or paused or inBattle() then return end
        root,h=rig()
        local detector=dance.machine()
        if detector and root and not root.Anchored and not player:GetAttribute("InCutscene") then
            local t=detector.Parent.Position
            local pos=Vector3.new(13,6.6,t.Z)
            player.Character:PivotTo(CFrame.lookAt(pos,Vector3.new(t.X,pos.Y,t.Z)))
            root.AssemblyLinearVelocity=Vector3.zero
            notify("Arrived at AniDance")
            return
        end
        task.wait(.3)
    until os.clock()>deadline
    notify("AniDance machine not loaded")
end
local function dancePress(btn)
    local pos=clickable(btn)
    if not pos or not virtual or not supported then return false end
    return trainers.press(pos,0,"AniDance",true)
end
function dance.tick()
    if not dance.on or not ready() or inBattle() then return end
    local screen=at(pg,"AniDance_Ui")
    local f=at(screen,"Field")
    local now=os.clock()
    if not visible(f) then
        if now<dance.nextStart then return end
        dance.nextStart=now+4
        local d=dance.machine()
        local root=rig()
        if root and d then
            local dist=(root.Position-d.Parent.Position).Magnitude
            if dist<=d.MaxActivationDistance then
                fireclickdetector(d)
            elseif dance.played and dist<45 and not root.Anchored then
                dance.played=false
                task.spawn(dance.travel)
            end
        end
        return
    end
    dance.played=true
    if usable(at(f,"Start")) then
        if now>=dance.nextStart then
            dance.nextStart=now+2
            table.clear(dance.notes)
            dancePress(f.Start)
        end
        return
    end
    local dt=math.clamp(now-(dance.frame or now-1/60),1/240,.05)
    dance.frame=now
    local pressed={}
    for i=1,24 do
        local note=at(f,"Note"..i)
        if not note or not note.Visible then dance.notes[i]=nil; continue end
        local center=note.AbsolutePosition+note.AbsoluteSize/2
        local last=dance.notes[i]
        local best,lane,dy=math.huge,nil,0
        for j=1,4 do
            local target=at(f,"Target"..j)
            if target then
                local delta=center-target.AbsolutePosition-target.AbsoluteSize/2
                if math.abs(delta.X)<best then best,lane,dy=math.abs(delta.X),j,delta.Y end
            end
        end
        if not lane then continue end
        local target=f["Target"..lane]
        local scale=math.max(1,target.AbsoluteSize.Y)
        if last and (last.lane~=lane or last.note~=note or dy<last.y-3 or now-last.time>.25) then last=nil end
        local hit=last and last.hit or false
        local speed=last and last.speed or 0
        if last and dy>last.y and now>last.time then
            local sample=(dy-last.y)/(now-last.time)
            speed=speed>0 and .6*speed+.4*sample or sample
        end
        local lead=math.clamp(speed*dt*.7,3,math.max(10,scale*.32))
        local crossed=last and last.y<0 and dy>=0
        local due=dy>=-lead and dy<=math.max(10,scale*.22)
        if best<math.max(15,target.AbsoluteSize.X*.5) and not hit and not pressed[lane]
            and (due or (crossed and dy<math.max(45,scale*.65))) then
            local tap=at(f,"Tap"..lane)
            if usable(tap) then
                hit=dancePress(tap)
            else
                local key=Enum.KeyCode[({ "A","S","W","D" })[lane]]
                if supported and virtual and not UIS:IsKeyDown(key) then
                    virtual:SendKey(true,key,false)
                    task.delay(.016,function() pcall(function() virtual:SendKey(false,key,false) end) end)
                    hit=true
                end
            end
        end
        if hit and not (last and last.hit) then pressed[lane]=true end
        dance.notes[i]={y=dy,hit=hit,lane=lane,note=note,time=now,speed=speed}
    end
end
button(arcade,"Teleport to AniDance","Available from Shibuya or Shibuya Mall.",dance.travel)
switches.dance={value=false}
switches.dance.ui=arcade:Toggle({Title="Auto AniDance",Desc="Start and play each round. May spend Berry.",Value=false,Callback=function(v)
    switches.dance.value=v
    dance.on=v
    dance.played=false
    if v then halt() end
end})
connect(Run.RenderStepped,function()
    if not active or not dance.on then return end
    local ok,err=pcall(dance.tick)
    if not ok then dance.on=false; warn(tostring(err)); notify("AniDance stopped after an error") end
end)
local karoo={on=false,nextStart=0,tracks={},jumpAt=0}
local function karooMachine()
    local root=rig()
    local games=at(currentMap(),"ArcadeGames")
    local best,nearest=nil,math.huge
    if root and games then
        for _,machine in ipairs(games:GetChildren()) do
            if machine.Name=="KarooRun" then
                local prompt=machine:FindFirstChildWhichIsA("ProximityPrompt",true)
                if prompt and prompt.Enabled and prompt.Parent:IsA("BasePart") then
                    local dist=(root.Position-prompt.Parent.Position).Magnitude
                    if dist<nearest then best,nearest=prompt,dist end
                end
            end
        end
    end
    return best,nearest
end
local function karooTravel()
    if inBattle() or player:GetAttribute("InRaid") then notify("Finish battle first."); return end
    local gate=at(currentMap(),"ToShibuyaMall")
    if not gate and not karooMachine() then notify("Go to Shibuya or Shibuya Mall first."); return end
    local root=rig()
    if not root or root.Anchored then return end
    trainers.stop()
    opt.farm,opt.fly,opt.sideQuest,opt.collect=false,false,false,false
    halt()
    restoreMove()
    if gate then player.Character:PivotTo(gate.CFrame*CFrame.new(0,2,0)) end
    local deadline=os.clock()+25
    repeat
        if not active or paused or inBattle() then return end
        local q=karooMachine()
        root=rig()
        if q and root and not root.Anchored and not player:GetAttribute("InCutscene") then
            local t=q.Parent.Position
            player.Character:PivotTo(CFrame.lookAt(t+Vector3.new(0,0,3),t))
            root.AssemblyLinearVelocity=Vector3.zero
            notify("Arrived at Karoo Run")
            return
        end
        task.wait(.3)
    until os.clock()>deadline
    notify("Karoo Run machine not found")
end
function karoo.tick()
    if not ready() or inBattle() or not supported or not virtual then return end
    local now=os.clock()
    local ui=at(pg,"MiniGames","KarooRun_Ui")
    if not visible(ui) then
        if now<karoo.nextStart or visible(at(pg,"AniDance_Ui")) then return end
        karoo.nextStart=now+3
        local q,dist=karooMachine()
        if q and dist<=q.MaxActivationDistance and not UIS:IsKeyDown(Enum.KeyCode.E) then
            virtual:SendKey(true,Enum.KeyCode.E,false)
            task.delay(math.max(.08,q.HoldDuration+.04),function() virtual:SendKey(false,Enum.KeyCode.E,false) end)
        end
        return
    end
    local start=at(ui,"Main","Side","Start")
    local sprites=at(ui,"Main","Board","Sprites")
    local bird=at(sprites,"Karoo")
    if not bird then return end
    if usable(start) then
        if now>=karoo.nextStart then
            karoo.nextStart=now+2
            table.clear(karoo.tracks)
            karoo.ground=bird.AbsolutePosition.Y
            dancePress(start)
        end
        return
    end
    local y=bird.AbsolutePosition.Y
    karoo.ground=math.max(karoo.ground or y,y)
    local center=bird.AbsolutePosition.X+bird.AbsoluteSize.X*.5
    for i=1,8 do
        local o=at(sprites,"Obstacle"..i)
        if not o or not o.Visible then karoo.tracks[i]=nil; continue end
        local x=o.AbsolutePosition.X+o.AbsoluteSize.X*.5
        local track=karoo.tracks[i]
        if not track or x>track.x+5 then
            karoo.tracks[i]={x=x,time=now,firstX=x,firstTime=now}
        elseif now-track.time>=.045 and x<track.x then
            local speed=(track.firstX-x)/(now-track.firstTime)
            if track.speed then speed=math.clamp(speed,track.speed*.85,track.speed*1.15) end
            track.speed=track.speed and track.speed*.75+speed*.25 or speed
            track.x,track.time=x,now
        end
        if track and track==karoo.tracks[i] and track.speed and not track.jumped and x>center
            and (x-center)/track.speed<=.285 and now-karoo.jumpAt>.39
            and y>=karoo.ground-6 and not UIS:IsKeyDown(Enum.KeyCode.Space) then
            virtual:SendKey(true,Enum.KeyCode.Space,false)
            task.delay(.20,function() virtual:SendKey(false,Enum.KeyCode.Space,false) end)
            karoo.jumpAt,track.jumped=now,true
        end
    end
end
button(arcade,"Teleport to Karoo Run","Available from Shibuya or Shibuya Mall.",karooTravel)
switches.karoo={value=false}
switches.karoo.ui=arcade:Toggle({Title="Auto Karoo Run",Desc="Stand near the machine to play repeatedly. May spend Berry.",Value=false,Callback=function(v)
    switches.karoo.value=v
    karoo.on=v
    karoo.ground=nil
    table.clear(karoo.tracks)
    if v then halt() end
end})
connect(Run.RenderStepped,function()
    if not active or not karoo.on then return end
    local ok,err=pcall(karoo.tick)
    if not ok then karoo.on=false; warn(tostring(err)); notify("Karoo Run stopped after an error") end
end)
-- Travel is independent of the encounter models streamed into this client.
local destinations={
    ["Route 1"]="Map1(TimberTown)",
    ["Sukuna Cave"]="Map1(Route1Cave)",
    ["Tunnel"]="Map2(Tunnel)",
    ["Shibuya"]="Map2(Shibuya)",
    ["Shibuya Mall"]="Map2(ShibuyaMall)",
    ["Shibuya Station"]="Map2(ShibuyaStation)",
    ["Shibuya Sewers"]="Map2(DevilsSewer)",
    ["Dawn Island"]="Map3(DawnIsland)",
    ["Marine Ford"]="Map4(MarineOutpost)",
}
local routeOptions={}
for name in pairs(destinations) do table.insert(routeOptions,name) end
table.sort(routeOptions)
local routeDestination=destinations[opt.zone] and opt.zone or "Route 1"
travelPage:Dropdown({Title="Destination",Values=routeOptions,Value=routeDestination,Multi=false,Callback=function(v)
    routeDestination=type(v)=="table" and v[1] or v
end})
button(travelPage,"Teleport to Area","Wait for each map to load before continuing.",function()
    if travelling then notify("Travelling"); return end
    if inBattle() or player:GetAttribute("InRaid") then notify("Finish battle before travelling."); return end
    local root,h=rig()
    if not root or not h or h.Health<=0 or root.Anchored then notify("Character cannot move yet."); return end
    local map=currentMap()
    local marker
    if map and map.Name==destinations[routeDestination] then
        local triggers=map:FindFirstChild("Triggers")
        marker=triggers and triggers:FindFirstChild("AreaTrigger("..tostring(routeDestination)..")")
        if not marker then
            local wanted=tostring(routeDestination):lower():gsub("%W","")
            for _,section in ipairs(map:GetChildren()) do
                if section.Name:match("^Section%(") and section.Name:lower():gsub("%W",""):find(wanted,1,true) then
                    local wild=section:FindFirstChild("WildEncounters")
                    marker=wild and wild:FindFirstChildWhichIsA("BasePart",true)
                    if marker then break end
                end
            end
        end
        if not marker then
            if map.Name==destinations[routeDestination] then
                local wild=map:FindFirstChild("WildEncounters")
                local nearest=math.huge
                if wild then
                    for _,obj in ipairs(wild:GetChildren()) do
                        if obj:IsA("PVInstance") then
                            local distance=(obj:GetPivot().Position-root.Position).Magnitude
                            if distance<nearest then nearest,marker=distance,obj end
                        end
                    end
                end
            end
        end
    end
    if not marker or not marker:IsA("PVInstance") then
        local dest=destinations[routeDestination]
        if not dest then notify("No route to "..tostring(routeDestination)); return end
        local route=mapPath(dest)
        if not route then notify("No route from here to "..routeDestination); return end
        trainers.stop()
        opt.farm,opt.sideQuest,opt.fly=false,false,false
        halt()
        restoreMove()
        local zone=routeDestination
        travelTask(function() followMaps(route,dest,zone,false) end)
        pcall(saveConfig)
        return
    end
    local point=marker:GetPivot().Position
    local origin=point+Vector3.new(0,3,0)
    local params=RaycastParams.new()
    params.FilterType=Enum.RaycastFilterType.Exclude
    params.FilterDescendantsInstances={player.Character,marker}
    local hit=world:Raycast(origin,Vector3.new(0,-12,0),params)
    if not hit then notify("No ground found at "..routeDestination); return end
    trainers.stop()
    opt.farm,opt.sideQuest,opt.fly=false,false,false
    halt()
    restoreMove()
    player.Character:PivotTo(CFrame.new(hit.Position+Vector3.new(0,4,0)))
    root.AssemblyLinearVelocity=Vector3.zero
    root.AssemblyAngularVelocity=Vector3.zero
    pcall(saveConfig)
    notify("Arrived at "..routeDestination)
end)
toggle(move,"Fly","fly","WASD to move, Space to rise, Left Ctrl to descend.")
slider(move,"Flight Speed","air",5,100)
toggle(move,"Custom Walk Speed","speed")
slider(move,"Walk Speed","walk",8,60)
toggle(move,"Noclip","noclip","Disable collisions. Use with Fly to avoid falling.")
toggle(esp,"Player ESP","esp")
toggle(esp,"Display Names","names")
toggle(esp,"Health","health")
toggle(esp,"Distance","dist")
slider(esp,"Max Distance (studs)","limit",25,2000)
choice(esp,"Color","color",{"Mint","Blue","Pink","Gold"})
esp:Input({Title="Custom HEX Color",Value=opt.custom and opt.custom:ToHex() or "",Placeholder="#56F1C6",Callback=function(s)
    local hex=tostring(s):match("^#?(%x%x%x%x%x%x)$")
    opt.custom=hex and Color3.fromHex(hex) or nil
end})
toggle(perf,"Anti-AFK","antiAFK","Send virtual Right Ctrl when idle. F8 pauses it.")
local lastIdle=-math.huge
connect(player.Idled,function()
    if not opt.antiAFK or not ready() or os.clock()-lastIdle<30 then return end
    if not supported or not virtual then
        notify("Anti-AFK • virtual input unavailable")
        return
    end
    local key=Enum.KeyCode.RightControl
    if UIS:IsKeyDown(key) then return end
    lastIdle=os.clock()
    local ok,err=pcall(function()
        virtual:SendKey(true,key,false)
        virtual:SendKey(false,key,false)
    end)
    if not ok then
        pcall(function() virtual:SendKey(false,key,false) end)
        warn("[Aqua] Anti-AFK: "..tostring(err))
    end
end)
toggle(perf,"Limit FPS","cap")
slider(perf,"Foreground FPS","fps",20,240)
toggle(perf,"Limit Background FPS","background")
slider(perf,"Background FPS","bgfps",5,60)
toggle(perf,"Disable Background Rendering","hide3d","Restore rendering when Roblox regains focus.")
button(perf,"Save Now","Settings auto-save every 5 seconds per account.",function() notify(pcall(saveConfig) and "Saved" or "Save failed") end)
button(perf,"Unload Aqua • End","Stop automation and restore changed settings.",unload)
if win.SelectTab then win:SelectTab(1) end
local drawerAttempts={}
local function openStats()
    if not inBattle() then table.clear(drawerAttempts); return false end
    if not (opt.showDamage or (opt.weaken and selected(opponent()))) or not ready() or not supported or not virtual then return false end
    local b=battleUI()
    if not visible(b) or visible(at(pg,"Battle","SwapBattle","Main","Overview")) or visible(mainUI("AniCellSelect_Ui")) then return false end
    for _,side in ipairs({"EnemyPanel","EnemyPanel2","PlayerPanel","PlayerPanel2"}) do
        local panel=at(b,side)
        local hit=at(panel,"DrawerHit")
        -- Doubles drawers on the same side close each other. Read live glyphs even when collapsed.
        local dual=player:GetAttribute("BattleKind")=="double"
        local index=side:find("Enemy",1,true) and 2 or 1
        if dual and visible(panel) and drawerStat(panel,index) and drawerStat(panel,index+2) then
            drawerAttempts[side]=nil
        elseif usable(hit) then
            if panel:GetAttribute("DrawerOpen") then
                drawerAttempts[side]=nil
            else
                local now=os.clock()
                local state=drawerAttempts[side]
                if not state or state.hit~=hit then
                    state={hit=hit,tries=0,nextTry=now+.35}
                    drawerAttempts[side]=state
                end
                if state.tries<3 then
                    if now<state.nextTry or now<busyUntil then return true end
                    state.tries+=1
                    state.nextTry=now+1.1
                    if click(hit,function()
                        return ready() and inBattle() and usable(hit) and not panel:GetAttribute("DrawerOpen")
                    end) then return true end
                end
            end
        end
    end
    return false
end
function switches.sync()
    for k,state in pairs(switches) do
        if type(state)=="table" and state.ui then
            local v=opt[k]
            if k=="npc" then v=trainers.on elseif k=="pause" then v=paused elseif k=="dance" then v=dance.on elseif k=="karoo" then v=karoo.on end
            if v~=state.value then
                state.value=v
                pcall(function() state.ui:Set(v) end)
            end
        end
    end
end
local learn={untilAt=0,recent=0,wait=0,expected="",mode="",picker=nil,started=0,index=nil,chars={}}
function learn.key(name)
    return name:upper():gsub("[^A-Z0-9]","")
end
function learn.glyph(icon)
    return icon.Image.."@"..tostring(icon.ImageRectOffset)
end
function learn.init()
    local rs=game:GetService("ReplicatedStorage")
    local font=require(at(rs,"UI","AnimonBitmapFont"))
    local defs=require(at(rs,"Data","AnimonData")).Moves
    local index={}
    for _,def in pairs(defs) do
        if type(def)=="table" and type(def.name)=="string" then
            local key=learn.key(def.name)
            if index[key]~=nil then index[key]=false else index[key]=def end
        end
    end
    for c in ("ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789"):gmatch(".") do
        local frame=Instance.new("Frame")
        frame.Size=UDim2.fromOffset(200,60)
        font.renderStable(frame,c,.9,{align="left",wrap=1,zindex=2})
        local icon=frame:FindFirstChildWhichIsA("ImageLabel",true)
        if icon then learn.chars[learn.glyph(icon)]=c end
        frame:Destroy()
    end
    learn.index=index
end
function learn.read(card)
    if not learn.index then learn.init() end
    local holder=at(card,"MoveName")
    if not holder then return nil end
    local letters={}
    for _,v in ipairs(holder:GetDescendants()) do
        if v:IsA("TextLabel") and v.Visible and v.Text~="" then return learn.index[learn.key(v.Text)] end
        if v:IsA("ImageLabel") and v.Visible then
            local letter=learn.chars[learn.glyph(v)]
            if not letter then return nil end
            table.insert(letters,{x=v.AbsolutePosition.X,c=letter})
        end
    end
    table.sort(letters,function(a,b) return a.x<b.x end)
    local key=""
    for _,v in ipairs(letters) do key=key..v.c end
    return learn.index[key]
end
function learn.rank(new,old)
    if not new or not old or not new.type or new.type~=old.type or new.category~=old.category then return end
    if new.category~="Physical" and new.category~="Special" then return end
    if old.name=="Surf" or (old.priority or 0)~=0 or (new.priority or 0)<0 then return end
    local desc=(new.description or ""):lower()
    for _,word in ipairs({"recoil","next turn","recharge","faints","hurts itself","its partner","two turns","charges up"}) do
        if desc:find(word,1,true) then return end
    end
    if (new.pp or 0)<5 or (new.pp or 0)<(old.pp or 0)*.5 then return end
    local before,after=tonumber(old.power),tonumber(new.power)
    local acc,prev=tonumber(new.accuracy),tonumber(old.accuracy)
    if not before or before<=0 or not after or not acc or not prev or acc<prev or prev<=0 then return end
    if after>=before+5 and after>=before*1.1 then return after-before end
    return nil
end
function learn.pick(root)
    local new,old=nil,{}
    for _,card in ipairs(root:GetChildren()) do
        if card.Name=="MoveCard" and visible(card) and usable(at(card,"Button")) then
            local y=card.Position.Y.Scale
            if math.abs(y-.195)<.025 then new=card
            elseif math.abs(y-.44)<.025 or math.abs(y-.68)<.025 then table.insert(old,card) end
        end
    end
    if not new or #old~=4 then return end
    local def=learn.read(new)
    if not def then return end
    local best,gain
    for _,card in ipairs(old) do
        local prev=learn.read(card)
        if not prev then return end
        local score=learn.rank(def,prev)
        if score and (not gain or score>gain) then
            best,gain={button=card.Button,name=prev.name,new=def.name},score
        end
    end
    return best
end
function learn.step()
    local now=os.clock()
    if inBattle() then learn.recent=now+20 end
    if opt.learnMode~=learn.mode then
        learn.mode=opt.learnMode
        learn.expected,learn.picker,learn.untilAt,learn.wait="",nil,0,0
    end
    local skipMode=opt.learnMode=="Skip"
    if (opt.learnMode~="Smart" and not skipMode) or paused or not ready() then return false end
    local root=at(pg,"MoveLearnPicker","Root")
    local bubble=at(pg,"World","DialogueBubble","Bubble")
    local text=at(bubble,"TextBox","TextClip","DialogueText")
    local msg=visible(bubble) and text and text.Text:lower() or ""
    local box=at(mainUI("ConfirmBox_Ui"),"Box")
    local question=at(box,"QuestionPanel","Question")
    local q=visible(question) and question.Text:upper():match("^%s*(.-)%s*$") or ""
    if now>learn.untilAt then learn.expected="" end
    if now>learn.recent and now>learn.untilAt then return false end
    if q~="" then
        local ans,expected
        if q=="LEARN MOVE?" then
            ans=opt.learnMode=="Smart" and "YesButton" or "NoButton"
            expected=ans=="NoButton" and "GIVE UP MOVE?" or ""
        elseif q=="GIVE UP MOVE?" and (learn.expected==q or opt.learnMode=="Skip") then
            ans="YesButton"
        elseif q:match("^FORGET .+%?$") and visible(root) then
            if opt.learnMode=="Smart" and learn.picker==root and learn.expected==q then ans="YesButton"
            elseif skipMode or learn.expected~="" then ans="NoButton"
            else return false end
        else return false end
        say("Move learning • "..opt.learnMode.." • "..q)
        if now>=learn.wait and click(at(box,ans),function() return visible(question) and question.Text:upper():match("^%s*(.-)%s*$")==q and not paused end) then
            learn.expected=expected or ""
            learn.untilAt,learn.wait=now+25,now+1.1
        end
        return true
    end
    if visible(box) then return false end
    if visible(bubble) and (msg:find("wants to learn",1,true) or msg:find("already knows four",1,true) or msg:find("should a move be deleted",1,true) or msg:find("which move should",1,true) or msg:find("give up on learning",1,true) or msg:find("in order to learn",1,true) or msg:find("did not learn",1,true) or msg:find(" learned ",1,true) or msg:find(" forgot ",1,true)) then
        learn.untilAt=now+25
        trainers.continueText(bubble)
        return true
    end
    if visible(root) then
        if learn.picker~=root then learn.picker,learn.started,learn.expected=root,now,"" end
        learn.untilAt=now+25
        if now<learn.wait or now-learn.started<1.25 or visible(bubble) then return true end
        local choice
        if opt.learnMode=="Smart" then
            local ok,result=pcall(learn.pick,root)
            if ok then choice=result end
            if not choice and now-learn.started<2.5 then return true end
        end
        local button=choice and choice.button or at(root,"GiveUp")
        if not choice and not usable(button) then
            for _,card in ipairs(root:GetChildren()) do
                if card.Name=="MoveCard" and math.abs(card.Position.Y.Scale-.195)<.025 then button=at(card,"Button") end
            end
        end
        say(choice and ("Learn "..choice.new.." • replace "..choice.name) or "Skip new move")
        if click(button,function() return visible(root) and not visible(box) and not paused end) then
            learn.expected=choice and ("FORGET "..choice.name:upper().."?") or "GIVE UP MOVE?"
            learn.wait=now+1.2
        end
        return true
    end
    return false
end
side.targets={
    gramps_wife={{"Granny"}},parent_kid={{"Kid2","Room(Lab)"}},dash_mom={{"Mr.Dash"}},
    hunter_license={{"Hunter License","Room(AniCenter)"}},running_late={{"GateBoyfriend"}},
    not_speaking={{"Brian"}},the_line={{"LineFront"}},
    shelby_creep={{"Rob Banks|Chris P. Bacon","Room(ShibuyaPoliceStation)"}},
    case_delivery={{"Receoptionest|Receptionist|AniCorpReceptionist","Room(AniCorpLobby)"}},
    dealer_deals={{"Random Cop"}},mr_cool_tribute={{"MrCool|GraffitiArtist|Artist"}},
    dawn_quality_control={{"LeftoversChef"},{"Zalekoth"}},
    dawn_whats_chasing={{"SeaKnight|Sea Knight"}},dawn_route2_giant={{"GiantLongnose|LongnoseGiant"}},
    dawn_festival={[2]={"FestivalChampion"}},picnic_delivery={{"GrassWatcher"}},
    station_delivery={{"FountainLoner"}},
}
side.groups={
    street_pot={"streetbattlerdaichi","streetbattlerrei"},
    road_rage={"siteguard","constructiongrunt","constructionworker","constructionboy"},
    lab_pests={"lablawyer","labratio","labovertime","labpest"},
    dawn_bandit_waters={"booeybandit","buoybandit"},
    dawn_road_champion={"islanderpair","route2islander"},
    kid_pirates={"kidpirate","piratekid"},
    medic_rounds={"hurtmarine","injuredmarine","woundedmarine"}
}
function side.room(name)
    if not name or name=="" then return "" end
    return tostring(name):match("^Room%((.+)%)$") or name
end
function side.door(m,room)
    local key=side.room(room)
    for _,v in ipairs(m:GetDescendants()) do
        if v.Name=="EntranceTrigger" and v:IsA("BasePart") and not v:FindFirstAncestor("BattleScenes") then
            local a=v.Parent
            for _=1,3 do
                if not a or a==m then break end
                if side.room(a:GetAttribute("RoomName") or a.Name)==key then return v end
                a=a.Parent
            end
        end
    end
    return nil
end
function side.exit(room)
    if not room then return end
    for _,v in ipairs(room:GetDescendants()) do
        if v:IsA("BasePart") and (v.Name=="ExitTrigger" or v.Name=="DoorExit" or v.Name=="RoomExit" or (v.Name:match("Door$") and v.Size.Y<1)) then return v end
    end
    return nil
end
function side.denRun()
    local includeMarine=side.includeMarine==true
    local function running()
        return active and side.densOn and not paused and not opt.fly and not inBattle() and not player:GetAttribute("InRaid")
    end
    local function waitUntil(test,seconds)
        local deadline=os.clock()+seconds
        repeat
            if not running() then return false end
            if test() then return true end
            task.wait(.3)
        until os.clock()>=deadline
        return false
    end
    local function room()
        return side.room(player:GetAttribute("CurrentRoom") or "")
    end
    local function door(target)
        local entering=target~=nil
        local retry=0
        return waitUntil(function()
            local cur=room()
            if entering and cur==side.room(target) or not entering and cur=="" and not player:GetAttribute("InIndoorArea") then return true end
            local m=currentMap()
            local root,h=rig()
            if not m or not root or not h or root.Anchored or h.WalkSpeed<=0 or player:GetAttribute("InCutscene") or os.clock()<retry then return end
            retry=os.clock()+1
            local gate
            if entering and cur=="" then
                gate=side.door(m,target)
            elseif not entering and cur~="" and cur:match("Den$") then
                gate=side.exit(at(m,"Rooms","Room("..cur..")") or at(world,"SharedRooms","Room("..cur..")"))
            end
            if gate then
                retry=os.clock()+4
                player.Character:PivotTo(gate.CFrame+Vector3.new(0,2,0))
                h:MoveTo(gate.Position)
            end
        end,24)
    end
    local function visit(d,name)
        if room()==side.room(d.room) then return true end
        if room()~="" or player:GetAttribute("InIndoorArea") then
            if not door(nil) then return false,"Cannot exit room • "..room() end
        end
        if not running() then return false end
        local m=currentMap()
        if not m or m.Name~=d.map then
            local path=mapPath(d.map)
            if not path or not followMaps(path,d.map,name,false,running) then return false,"Travel failed" end
        end
        say("Entering "..name)
        return door(d.room),"Entrance not confirmed"
    end
    halt()
    local rev=side.revision
    side.refresh()
    if not waitUntil(function() return side.revision>rev and not side.loading end,15) then
        if running() then notify("Den • Quest journal unavailable") end
        return
    end
    local claimed,skipped,failed=0,0,0
    local route={"den_route1","den_shibuya","den_route2"}
    if includeMarine then table.insert(route,"den_marine_outpost") end
    for _,id in ipairs(route) do
        if not running() then return end
        local def=side.defs[id]
        local name=def and def.name or id
        local function received() return side.rows[id] and side.rows[id].claimed==true end
        local function check(test)
            if waitUntil(test,3) then return true end
            if running() then side.refresh() end
            return waitUntil(test,8)
        end
        local function collect()
            if not def or not def.den then return false,"Missing quest data" end
            if not side.done(id) then
                local ok,why=visit(def.den,name)
                if not ok then return false,why end
                if not check(function() return side.done(id) or received() end) then return false,"Discovery not confirmed" end
            end
            if received() then return true end
            if not running() or not side.done(id) then return false,"Not ready" end
            local event=at(game:GetService("ReplicatedStorage"),"Remotes","QuestRemotes","Quest_ClaimReward")
            if not event or not event:IsA("RemoteEvent") then return false,"Claim unavailable" end
            event:FireServer(id)
            return check(received),"Reward unconfirmed • check journal"
        end
        if received() then
            skipped=skipped+1
        else
            say("Den • "..name)
            local ok,why=collect()
            if not running() then return end
            if ok then claimed=claimed+1 else failed=failed+1 end
            trainers.debug("Den",id,name.." • "..(ok and "Claimed" or tostring(why)),not ok)
        end
    end
    notify(("Dens • %d claimed • %d already claimed • %d unconfirmed"):format(claimed,skipped,failed))
end
function side.setDens(v)
    if not v then side.densOn=false; return end
    if side.densOn then return end
    if travelling or inBattle() or paused or opt.fly or player:GetAttribute("InRaid") then
        notify("Finish travel or battle, resume and turn off Fly first.")
        if side.densToggle then side.densToggle:Set(false) end
        return
    end
    side.densOn=true
    travelTask(function()
        local ok,err=pcall(side.denRun)
        side.densOn=false
        if side.densToggle then side.densToggle:Set(false) end
        if not ok then warn("[Aqua][Den] "..tostring(err)); notify("Den run interrupted") end
    end)
end

function side.matches(v,id,group)
    if not v:IsA("Model") or not v:FindFirstChild("HumanoidRootPart") then return false end
    if id=="road_rage" and v:GetAttribute("StoryEvent") then return false end
    if v:GetAttribute("Defeated")==true or v:GetAttribute("Fainted")==true then return false end
    local name=(v.Name.." "..tostring(v:GetAttribute("TrainerClass")).." "..tostring(v:GetAttribute("TrainerName"))):lower():gsub("%W","")
    for _,word in ipairs(group) do if name:find(word,1,true) then return true end end
    return id=="lab_pests" and v:GetAttribute("ScoutSpecies")~=nil
end
function side.find(area,id,names,group,root)
    if not area then return end
    local best,distance
    for _,v in ipairs(area:GetDescendants()) do
        if not v:FindFirstAncestor("BattleScenes") and not v:FindFirstAncestor("BattleScene") and (area.Name:match("^Room%(") or not v:FindFirstAncestor("Rooms"))
            and (v:IsA("Model") or v:IsA("BasePart")) and not side.seen[v:GetFullName()] then
            local match=false
            if group then match=side.matches(v,id,group)
            elseif names then
                for name in names:gmatch("[^|]+") do if v.Name==name then match=true; break end end
            end
            if match then
                local dist=(v:GetPivot().Position-root.Position).Magnitude
                if not distance or dist<distance then best,distance=v,dist end
            end
        end
    end
    return best
end
function side.approach(x,root,h,trigger)
    local part=x:FindFirstChild("HumanoidRootPart") or x
    local pos=part:GetPivot().Position
    local d=(root.Position-pos).Magnitude
    local cd=x:FindFirstChildWhichIsA("ClickDetector",true)
    local prompt=x:FindFirstChildWhichIsA("ProximityPrompt",true)
    local reach=trigger and 3.5 or math.min(8,cd and cd.MaxActivationDistance>0 and cd.MaxActivationDistance or 5)
    say("Side quest • "..x.Name.." • "..math.floor(d).." studs")
    if d>reach then
        if trigger and d<9 then halt(); h:MoveTo(pos) else go(root,h,pos) end
        return
    end
    halt()
    if trigger then
        h:MoveTo(pos)
        side.nextAt=os.clock()+1.5
        return
    end
    side.focus=x
    side.focusAt=os.clock()
    side.attempts=side.attempts+1
    side.nextAt=os.clock()+4
    if cd and cd.MaxActivationDistance>0 then
        pcall(fireclickdetector,cd)
    elseif prompt and prompt.Enabled then
        pcall(function()
            prompt:InputHoldBegin()
            task.delay(prompt.HoldDuration+.1,function() if prompt.Parent then prompt:InputHoldEnd() end end)
        end)
    else
        h:MoveTo(pos)
    end
end
function side.wait(msg)
    halt()
    say("Side quest • "..msg)
    side.nextAt=os.clock()+1.5
end
function side.step(root,h)
    local now=os.clock()
    if now<side.nextAt then halt(); return end
    if now>=side.refreshAt then side.refresh() end
    if opt.sideId=="" then opt.sideQuest=false; halt(); notify("Choose a side quest first."); return end
    if not side.ready then side.wait("Loading quest progress"); return end
    local id=opt.sideId
    local q=side.rows[id]
    local info=side.givers[id]
    local def=side.defs[id]
    local stage=q and q.currentStep or 0
    local stamp=id.."|"..tostring(stage).."|"..tostring(q and q.done)
    if stamp~=side.stamp then
        side.stamp=stamp
        side.reset()
        halt()
        return
    end
    if side.done(id) then
        halt()
        if not q.claimed and def and def.rewards and side.claimAt==0 then
            side.claimAt=now
            local claim=at(game:GetService("ReplicatedStorage"),"Remotes","QuestRemotes","Quest_ClaimReward")
            if claim and claim:IsA("RemoteEvent") then claim:FireServer(id) end
            side.nextAt=now+2
            side.refreshAt=0
            return
        end
        opt.sideQuest=false
        notify("[Done] "..(q.name or id)..(def and def.rewards and not q.claimed and " • Check reward in journal" or ""))
        return
    end
    if not info then
        opt.sideQuest=false
        notify(q and q.text or "No NPC for this quest")
        side.wait(q and q.text or "Select a side quest")
        return
    end
    if opt.fly or h.WalkSpeed<=0 or root.Anchored or player:GetAttribute("InCutscene") or player:GetAttribute("InRaid") then
        side.wait("Waiting for movement")
        return
    end
    local m=currentMap()
    if not m then side.wait("Waiting for map"); return end
    local room,who,dest=info.room,info.npc,info.map
    local group
    local wild=q and stage==1 and (id=="dawn_clear_shallows" or id=="dawn_buster_call")
    if wild then room=nil
    elseif q then
        local taskInfo=side.targets[id] and side.targets[id][stage]
        if taskInfo then who,room=taskInfo[1],taskInfo[2]
        elseif stage==1 and side.groups[id] then group=side.groups[id]
        end
    end
    local cur=player:GetAttribute("CurrentRoom")
    if type(cur)~="string" or cur=="" then cur=nil end
    if player:GetAttribute("InIndoorArea") and not cur then
        local door=at(world,"SharedRooms","Room(AniCenter)","AniDoor")
        if door and (root.Position-door.Position).Magnitude<160 then cur="Room(AniCenter)"
        else side.wait("Leave the current room"); return end
    end
    if cur and (side.room(cur)~=side.room(room) or dest~=m.Name) then
        local exit=side.exit(at(m,"Rooms","Room("..side.room(cur)..")") or at(world,"SharedRooms","Room("..side.room(cur)..")"))
        if exit then side.approach(exit,root,h,true) else side.wait("Exit "..cur.." to continue") end
        return
    end
    if dest~=m.Name then
        local route=mapPath(dest)
        if not route then side.wait("Travel to "..tostring(dest)); return end
        halt()
        side.nextAt=now+6
        travelTask(function() followMaps(route,dest,"Side Quest",false,function() return opt.sideQuest and opt.sideId==id end) end)
        return
    end
    if wild then
        if not opt.battle then side.wait("Enable Auto Battle for Route 2"); return end
        navigate(root,h,"Dawn Island")
        return
    end
    if room and not cur then
        local entry=side.door(m,room)
        if entry then side.approach(entry,root,h,true) else side.wait("Enter "..room) end
        return
    end
    local area=room and (at(m,"Rooms",room) or at(world,"SharedRooms",room)) or m
    if room and area==m then side.wait("Loading "..room); return end
    local x=side.goal
    if not x or not x:IsDescendantOf(area) or side.seen[x:GetFullName()] then
        x=side.find(area,id,who,group,root)
        if not x and group and next(side.seen) then x=side.find(area,id,info.npc,nil,root) end
        side.goal=x
        side.attempts=0
    end
    if not x then
        side.wait(q and q.text or "Looking for "..tostring(who))
        return
    end
    if side.attempts>=2 then
        if group and x.Name~=info.npc then
            side.seen[x:GetFullName()]=true
            side.goal=nil
        else
            opt.sideQuest=false
            side.attempts=0
            side.nextAt=now+20
            halt()
            local msg=q and q.text or "Check prerequisites for "..who
            say(msg)
            notify(msg)
        end
        return
    end
    side.approach(x,root,h,false)
end
function side.confirm(box)
    if not opt.sideQuest or not side.focus or os.clock()-side.focusAt>45 then return false end
    local q=at(box,"QuestionPanel","Question")
    if not visible(q) then return false end
    local line=q.Text:upper():match("^%s*(.-)%s*$")
    if line=="REMATCH?" then
        local x=side.focus
        if click(at(box,"NoButton")) then
            side.seen[x:GetFullName()]=true
            side.goal=nil
            side.focus=nil
            side.nextAt=os.clock()+2
        end
        return true
    end
    if line=="ACCEPT QUEST?" or line=="ACCEPT SIDE QUEST?" or line=="START QUEST?" or line=="BATTLE?" then
        click(at(box,"YesButton"))
        return true
    end
    return false
end
function trainers.hordeCheck(fx)
    if not fx.active() then return "wait" end
    local count,unknown=0,false
    local names={}
    for slot=1,12 do
        local mon,model=fx.member(slot)
        if not mon then break end
        count=count+1
        local name=mon.name or (model and model.Name)
        if type(name)~="string" or name=="" then unknown=true; name="Unknown" end
        local base=name:gsub("%s*%(Shiny%)$","")
        local wanted=table.find(picks(),base) or (model and selected(model))
        local shiny=mon.shiny==true or mon.isShiny==true or name:lower():find("shiny",1,true)
        if model then
            shiny=shiny or model:GetAttribute("Shiny")==true or model:GetAttribute("IsShiny")==true
        end
        if shiny or wanted then
            table.insert(names,(shiny and "Shiny " or "Target ")..base)
        elseif mon.shiny~=false and mon.isShiny~=false then
            local rarity=model and identify(model,nil) or "unknown"
            if rarity=="shiny" then table.insert(names,"Shiny "..base)
            elseif rarity~="normal" then unknown=true end
        end
    end
    if #names>0 then return "hold",table.concat(names,", ") end
    if count<2 or unknown then return "wait" end
    return "run",tostring(count)
end
function trainers.hordeAlert(msg)
    if not trainers.alerted then
        trainers.alerted=true
        notify("Horde paused • "..msg)
    end
    local url=trainers.webhook
    if trainers.sent or not url then return end
    trainers.sent=true
    local body=http:JSONEncode({content="Anímon • Horde paused in "..tostring(player:GetAttribute("CurrentMap")).." • "..msg,allowed_mentions={parse={}}})
    task.spawn(function()
        local ok,r=pcall(request,{Url=url,Method="POST",Headers={["Content-Type"]="application/json"},Body=body})
        if active and not (ok and r and tonumber(r.StatusCode) and r.StatusCode>=200 and r.StatusCode<300) then
            notify("Discord alert failed. Check the webhook URL.")
        end
    end)
end
function trainers.skipHorde()
    if not inBattle() or player:GetAttribute("InRaid") or tostring(player:GetAttribute("BattleKind")):lower()~="horde" then
        trainers.alerted,trainers.sent,trainers.held,trainers.stable,trainers.seenCount=false,false,nil,0,""
        return false
    end
    if paused or not (opt.farm or opt.battle) then return false end
    halt()
    local ok,result,msg=pcall(function()
        local fx=require(at(game:GetService("ReplicatedStorage"),"Modules","BattleGuiModules","HordeFx"))
        return trainers.hordeCheck(fx)
    end)
    if ok and result=="hold" then trainers.held=msg end
    if trainers.held then
        say("Horde paused • "..trainers.held)
        trainers.hordeAlert(trainers.held)
        return true
    end
    if not ok or result~="run" then
        trainers.seenCount=""
        say("Horde • waiting for verified members")
        return true
    end
    if not opt.skipHorde then return false end
    if trainers.seenCount~=msg then trainers.seenCount=msg; trainers.stable=os.clock() end
    if os.clock()-trainers.stable<1 then return true end
    if player:GetAttribute("BattleNoRun") then say("Horde • escape disabled by game"); return true end
    local b=battleUI()
    local box=at(mainUI("ConfirmBox_Ui"),"Box")
    local bubble=at(pg,"World","DialogueBubble","Bubble")
    local run=at(b,"Buttons","Run")
    say("Horde • running away")
    if visible(box) then
        local q=at(box,"QuestionPanel","Question")
        if visible(q) and q.Text:upper():match("^%s*RUN AWAY%?%s*$") then
            click(at(box,"YesButton"))
        else say("Manual confirmation required") end
    elseif visible(bubble) then
        local line=at(bubble,"TextBox","TextClip","DialogueText")
        if (run and run:GetAttribute("_asking")) or (line and line.Text:lower():find("are you sure you want to run",1,true)) then
            trainers.continueText(bubble)
        end
    elseif visible(at(pg,"Battle","SwapBattle","Main","Overview")) then
        autoSwap()
    elseif usable(at(b,"MovePanel","BackBtn")) then
        click(at(b,"MovePanel","BackBtn"))
    elseif usable(run) and not run:GetAttribute("_asking") then
        click(run)
    elseif not visible(b) then
        advance(at(pg,"BattleNotify"))
    end
    return true
end
local function update()
    local play=at(pg,"LoadScreenUi","PlayButton")
    if usable(play) and not paused then
        if os.clock()>=(trainers.playAt or 0) then
            trainers.playAt=os.clock()+1.5
            local sent=click(play,function() return usable(play) end)
            trainers.debug("Travel","start",sent and "Start Game sent" or "Start Game blocked",not sent)
        end
        return
    end
    switches.sync()
    if not paused and visible(at(pg,"Battle","SwapBattle","Main","Overview")) and
        (trainers.hunt.session or (player:GetAttribute("InRaid") and (opt.swap or opt.battle))) then
        autoSwap()
        return
    end
    if trainers.rollStep() then halt(); return end
    if trainers.hunt.tick() then halt(); return end
    drops.scan(rig())
    if not opt.eventAuto or paused or inBattle() or travelling then drops.pending=nil end
    if travelling then halt(); return end
    if (dance.on or karoo.on) and not inBattle() then halt(); return end
    if not active then return end
    local root,h=rig()
    performance(false)
    showPlayers(root)
    if not inBattle() or not opt.weaken then soften.state=nil end
    if not inBattle() or not (opt.battle or trainers.hunt.session) then recovery.pp=nil; recovery.spent=nil end
    if not inBattle() and (target or lastBattle) then resetBattle() end
    if trainers.prompt(at(mainUI("ConfirmBox_Ui"),"Box")) then return end
    if trainers.advanceBattle() then return end
    if trainers.skipHorde() then return end
    if not paused then recovery.watch() end
    if opt.sideQuest and inBattle() then
        if side.focus and side.focus.Parent and side.groups[opt.sideId] then
            side.seen[side.focus:GetFullName()]=true
            side.goal=nil
        end
        side.focus=nil
        side.refreshAt=0
        side.nextAt=os.clock()+2
    end
    if not opt.farm or (not travelling and not inBattle() and player:GetAttribute("CurrentMap")~="Map3(DawnIsland)") then trainers.seaFarm=nil; trainers.weed=nil end
    if inBattle() and trainers.weed then trainers.weed.aim=nil end
    if trainers.on and inBattle() then
        trainers.noteResponse("battle started")
        if trainers.sailing then
            local npc=trainers.sailing.npc
            if npc and npc.Parent and npc:FindFirstChild("HumanoidRootPart") and root and flat(root.Position,npc.HumanoidRootPart.Position)<25 then
                trainers.seen[npc:GetFullName()]=true
            end
            trainers.sailing=nil
        end
        trainers.target=nil; trainers.nextAt=os.clock()+3
    end
    if opt.sideQuest and trainers.on then trainers.stop() end
    if not opt.sideQuest and side.stamp~="" then side.stamp=""; side.reset(); halt() end
    if not inBattle() and trainers.refresh then trainers.refresh(false) end
    if learn.step() then halt(); return end
    if not paused and openStats() then return end
    if not (trainers.hunt.session or opt.eventAuto or trainers.on or opt.farm or opt.battle or opt.sideQuest or opt.catch or opt.talk or opt.swap or opt.ending or opt.collect or #picks()>0) and not paused then
        halt()
        say("Ready")
        return
    end
    if paused then halt(); say("Paused • F8"); return end
    if autoSwap() then halt(); return end
    if not ready() and not inBattle() then
        halt()
        return
    end
    if not root or not h or h.Health<=0 then halt(); say("Waiting for respawn"); return end
    local healing=recovery.pending and not inBattle()
    if not healing and recovery.preflight() then
        halt()
        if recovery.pending then
            trainers.debug("Heal","pending","Target slot exhausted attack PP • returning to heal")
        else
            say(recovery.checking and "Auto Heal • checking party" or "Auto Heal • party unavailable, retrying")
            return
        end
    end
    local confirm=at(mainUI("ConfirmBox_Ui"),"Box")
    if recovery.pending and not inBattle() and visible(confirm) then
        local q=confirm:FindFirstChild("Question",true)
        if visible(q) and q.Text:upper():match("^%s*REMATCH%s*%?%s*$") then
            click(at(confirm,"NoButton"))
            trainers.target=nil
            return
        end
    end
    if visible(confirm) then halt(); if not side.confirm(confirm) then trainers.rematch(confirm) end; return end
    if trainers.on and dialogue() then trainers.noteResponse("dialogue opened"); halt(); trainers.nextAt=os.clock()+2; return end
    if inBattle() then halt(); battleStep(); return end
    if dialogue() then halt(); if opt.sideQuest then side.nextAt=os.clock()+1; side.refreshAt=0 end; return end
    if (opt.ending or opt.sideQuest or trainers.on) and visible(at(pg,"Battle","LevelUp_Ui")) then halt(); advance(at(pg,"Battle","LevelUp_Ui")); return end
    if recovery.enabled() then
        if recovery.pending then
            halt()
            if recovery.failed then say("Auto Heal • nurse failed, farming paused"); return end
            if recovery.locked then say("Auto Heal stopped • check nurse, PP and return route"); return end
            if os.clock()<recovery.waitUntil or root.Anchored or h.WalkSpeed<=0 or player:GetAttribute("InCutscene") then return end
            if recovery.last and os.clock()-recovery.last<30 then say("Auto Heal • cooldown"); return end
            local m=currentMap()
            if not m then return end
            if player:GetAttribute("InIndoorArea") then
                local nurse=at(world,"SharedRooms","Room(AniCenter)","Nurse","HumanoidRootPart")
                if not nurse then
                    trainers.debug("Heal","indoor-wait","Waiting for AniCenter nurse",true)
                    return
                end
            end
            if not recovery.home or (not recovery.home.inTransit and recovery.home.zone~=m.Name) then
                recovery.home={cf=player.Character:GetPivot(),zone=m.Name}
            end
            if player.Character:GetAttribute("Surfing") then recovery.home.sea=true end
            recovery.home.inTransit=true
            recovery.locked=true
            trainers.target=nil
            travelTask(function()
                local ok,err=pcall(recovery.run)
                recovery.locked=false
                if recovery.pending and not recovery.failed then recovery.waitUntil=os.clock()+12; say("Auto Heal • retry in 12s") end
                if not ok then warn(tostring(err)) end
            end)
            return
        end
        local m=currentMap()
        if m and not root.Anchored and not player:GetAttribute("InIndoorArea") and not player:GetAttribute("InCutscene") then
            recovery.home={cf=player.Character:GetPivot(),zone=m.Name,sea=player.Character:GetAttribute("Surfing")==true}
        end
    end
    if opt.sideQuest then side.step(root,h); return end
    if opt.eventAuto and drops.step(root,h) then return end
    if trainers.on then trainers.step(root,h); return end
    if opt.fly or (not opt.farm and not opt.sideQuest and not opt.collect) then halt(); say("Ready"); return end
    if (h.WalkSpeed<=0 and not trainers.wildSea()) or root.Anchored then
        halt()
        say("Waiting for movement")
        return
    end
    navigate(root,h)
end
connect(UIS.InputBegan,function(input,processed)
    if UIS:GetFocusedTextBox() then return end
    if input.KeyCode==Enum.KeyCode.End then unload()
    elseif input.KeyCode==Enum.KeyCode.F8 then pause()
    elseif input.KeyCode==Enum.KeyCode.F7 and not processed and inBattle() and ready() then
        local enemy=currentTarget()
        if enemy and os.clock()-seenAt>1.4 and identify(enemy,at(battleUI(),"EnemyPanel"))=="unknown" then
            verified=enemy
            notify("Confirmed normal • "..enemy.Name)
        end
    end
end)
connect(player:GetAttributeChangedSignal("InBattle"),resetBattle)
connect(UIS.WindowFocused,function() if active then performance(false) end end)
connect(Run.PreSimulation,movement)
local savedAt=os.clock()
local failed=false
connect(Run.Heartbeat,function()
    if active and loaded and os.clock()-savedAt>=5 then
        savedAt=os.clock()
        local ok=pcall(saveConfig)
        if not ok and not failed then notify("Settings save failed") end
        failed=not ok
    end
end)
local running=false
local damageUpdatedAt=0
connect(Run.Heartbeat,function()
    if active and player:GetAttribute("BattleKind")~="horde" and os.clock()-damageUpdatedAt>=.4 then
        damageUpdatedAt=os.clock()
        local ok,err=pcall(updateDamageLabels)
        if not ok and not env.AquaDamageWarning then env.AquaDamageWarning=true; warn(tostring(err)) end
    end
end)
connect(Run.Heartbeat,function()
    if not active or running then return end
    running=true
    local ok,err=pcall(update)
    if not ok then
        paused=true
        halt()
        say("Stopped • check console")
        warn("[Aqua] "..tostring(err))
    end
    if status~=prevStatus then
        prevStatus=status
        pcall(function()
            win:SetAuthor(status.."    •    F8")
            if status:find("Tip") or status:find("Shiny") or status:find("F7") or not ok then notify(status) end
        end)
    end
    task.wait(moving and 0.1 or 0.32)
    running=false
end)
print("[Aqua] 13 tabs ready • Boss Hunt",opt.zone,table.concat(species(opt.zone),", "),table.concat(picks(),", "))

