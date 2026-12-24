local file=assert(io.open("animecardzenith.lua","rb"))
local source=file:read("a") file:close()
local function block(first,last)
    local a=assert(source:find(first,1,true))
    local b=assert(source:find(last,a+#first,true))
    return source:sub(a,b-1)
end
local manager={}
assert(load(block("function manager.normalizeFishingUpgradeChoices", "manager.fishing={"),"upgrade selection","t",setmetatable({manager=manager},{__index=_G})))()
local normalize=manager.normalizeFishingUpgradeChoices
assert(normalize(nil).Reeling,"legacy default")
assert(normalize({"Reeling","Tank"}).Tank,"dropdown arrays become a selection map")
assert(normalize({Reeling=true,Tank=false}).Reeling,"saved map selection")
assert(not normalize({Tank=false}).Tank,"false selections stay off")
assert(next(normalize({}))==nil,"deselect all survives")
assert(normalize(normalize({"Reeling","Tank"})).Tank,"selection survives refresh")

local vector={}
vector.__index=function(v,k)
    if k=="Magnitude" then return math.sqrt(v.X*v.X+v.Y*v.Y+v.Z*v.Z) end
    return vector[k]
end
local function vec(x,y,z) return setmetatable({X=x,Y=y,Z=z},vector) end
vector.__add=function(a,b) return vec(a.X+b.X,a.Y+b.Y,a.Z+b.Z) end
vector.__sub=function(a,b) return vec(a.X-b.X,a.Y-b.Y,a.Z-b.Z) end
local clock,attempts,arrived=0,0,false
local root={Position=vec(0,0,0),Size=vec(2,2,2)}
local char={}
function char:FindFirstChild(name) return name=="HumanoidRootPart" and root or nil end
function char:FindFirstChildOfClass() return {HipHeight=2} end
function char:PivotTo(position) root.Position=position end
local anchor={WorldPosition=vec(20,3,0),IsA=function(_,class) return class=="Attachment" end}
local prompt={Parent=anchor,Enabled=true,MaxActivationDistance=10,HoldDuration=1,
    IsA=function(_,class) return class=="ProximityPrompt" end}
local host={FindFirstChild=function() return prompt end}
local player={Character=char,GetAttribute=function(_,key) return key=="OnFishingIsland" and arrived or false end}
local options={enabled=true}
local feedback={Text=""}
manager.moveToPoint=function(point) root.Position=vec(point[1],point[2],point[3]) end
manager.refreshFishing=function() end
local env=setmetatable({
    manager=manager,player=player,options=options,feedback=feedback,alive=true,nextTravel=0,
    os={clock=function() return clock end},Vector3={new=vec,zero=vec(0,0,0)},
    CFrame={new=function(position) return position end},Enum={RaycastFilterType={Exclude=1}},
    RaycastParams={new=function() return {} end},
    workspace={FindFirstChild=function(_,name,recursive)
        assert(recursive,"nested NPC lookup")
        assert(name=="FishingNyaw")
        return host
    end,Raycast=function() return {Position=vec(20,0,0)} end},
    task={spawn=function(fn) fn() end,wait=function(dt) clock=clock+dt end},
    bindTravelRemotes=function() return true end,reset=function() end,
    gateFirst=function() return false end,wantsFish=function() return true end,
    waitForPier=function() return true end,
    fireproximityprompt=function(p,duration)
        assert(p==prompt and duration>p.HoldDuration,"respect prompt hold duration")
        assert((root.Position-anchor.WorldPosition).Magnitude<10,"within activation range")
        attempts=attempts+1
        if attempts==2 then arrived=true end
    end,
},{__index=_G})
local ferry=assert(load(block("    local function ferry(toIsland)","    manager.returnFishingLobby=function()").."\nreturn ferry","travel","t",env))()
ferry(true)
assert(attempts==2 and arrived,"retry unanswered prompt and arrive")
assert(env.travel==nil,"clear travel lock")
print("Fishing upgrade selection and nested NPC travel: all checks passed")
