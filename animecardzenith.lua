-- Run on the client (LocalScript). Uses the game's existing SkillTreeData/Remote.
-- Named loadouts and profiles; optional executor-local JSON storage.
-- Kamio Mint v2 presentation: grouped sidebar rail, header search, mint dark palette,
-- collapsible menu groups, keybind reference panel, toast notifications and confirm exit.
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local UIS = game:GetService("UserInputService")
local HttpService = game:GetService("HttpService")
local env = getgenv and getgenv() or _G
local session = type(env.SkillTreeBuildSession)=="table" and env.SkillTreeBuildSession or {}
session.profiles = type(session.profiles)=="table" and session.profiles or {}
env.SkillTreeBuildSession = session
local manager = {ui={},autoYamato=false,autoGateway=false,gatewayChoice="Any",gatewayWebhook="",weatherSelected={},hideBattleUI=false,hideBossSyncUI=false,serverOptions={["Anti-AFK"]=false,["Auto Execute After Hop"]=false,["Auto Reconnect"]=false}}
local nav={page="Auto Boss",skill="Build",misc="NPCs",core=1,buttons={},subButtons={},miscButtons={}}
local selected=-3
local navigate=function() end
local layoutPages=function() end
local boss
local refreshBoss=function() end
local geometry = {width=836,height=550,zoom=0,x=.5,y=.5}
local render, resize
local refreshManagers = function() end
local remember = function() end
local applySearch = function() end
local player = Players.LocalPlayer
assert(player, "Run animecardzenith on the client.")
local playerGui = player:WaitForChild("PlayerGui")
local uiHost=playerGui
if type(gethui)=="function" then
    local ok,host=pcall(gethui)
    if ok and typeof(host)=="Instance" then uiHost=host end
end
local old=uiHost:FindFirstChild("SkillTreeBuildUI") or (uiHost~=playerGui and playerGui:FindFirstChild("SkillTreeBuildUI"))
if old and old:GetAttribute("BuildVersion") == 102 then
    old.Enabled = true
    old.DisplayOrder=2147483647
    local window = old:FindFirstChild("Window")
    local restore = old:FindFirstChild("Restore")
    if window then window.Visible = true end
    if restore then restore.Visible = false end
    return
end
if old then old:Destroy() end

local dataModule = RS:WaitForChild("SkillTreeData", 10)
local remote = RS:WaitForChild("SkillTreeRemote", 10)
assert(dataModule and remote and remote:IsA("RemoteFunction"), "Missing SkillTreeData / SkillTreeRemote.")
local data = require(dataModule)
assert(type(data) == "table" and type(data.CORES) == "table", "SkillTreeData.CORES unavailable.")


-- EvoQuestData.StoryDiff contains the game's six story-boss difficulty IDs.
manager.bossDifficulties={
    {Id="Easy",Label="Sealed (Easy)"},{Id="Normal",Label="Gold (Normal)"},
    {Id="Hard",Label="Prismatic (Hard)"},{Id="Extreme",Label="Stellar (Extreme)"},
    {Id="Nightmare",Label="Paragon (Nightmare)"},{Id="Death",Label="Zenith (Death)"},
}
do
    local module=RS:FindFirstChild("EvoQuestData")
    local ok,live=pcall(function() return module and require(module) end)
    if ok and type(live)=="table" and type(live.StoryDiff)=="table" then
        local items={}
        for id,rank in pairs(live.StoryDiff) do
            if type(id)=="string" and #id<=32 and type(rank)=="number" and rank==rank and rank>=1 and rank<=64 then
                local alias=type(live.DiffNames)=="table" and live.DiffNames[rank]
                items[#items+1]={Id=id,Rank=rank,Label=type(alias)=="string" and (alias.." ("..id..")") or id}
            end
        end
        table.sort(items,function(a,b) return a.Rank==b.Rank and a.Id<b.Id or a.Rank<b.Rank end)
        if #items>0 then manager.bossDifficulties=items end
    end
end

manager.bossCatalog={
    {Name="Galactic Tyrant",Map="Namek",Kind="Bosses"},
    {Name="War Sovereign",Map="Forbidden Valley",Kind="Bosses"},
    {Name="Lightning God",Map="Cloud Town",Kind="Bosses"},
    {Name="Illusion King",Map="Hueco Mundo",Kind="Bosses"},
    {Name="King of Curses",Map="Shibuya",Kind="Bosses"},
    {Name="The Devil of Paradise",Map="Liberio",Kind="Bosses"},
    {Name="Ego Prince",Map="Namek",Kind="Mini Bosses"},
    {Name="Hungry Warrior",Map="Namek",Kind="Mini Bosses"},
    {Name="Rogue Shinobi",Map="Forbidden Valley",Kind="Mini Bosses"},
    {Name="Fox Vessel",Map="Forbidden Valley",Kind="Mini Bosses"},
    {Name="Ball Priest",Map="Cloud Town",Kind="Mini Bosses"},
    {Name="Sky Knight",Map="Cloud Town",Kind="Mini Bosses"},
    {Name="Iron Priest",Map="Cloud Town",Kind="Mini Bosses"},
    {Name="Airhead Priest",Map="Cloud Town",Kind="Mini Bosses"},
    {Name="Savage Panther",Map="Hueco Mundo",Kind="Mini Bosses"},
    {Name="Cifer",Map="Hueco Mundo",Kind="Mini Bosses"},
    {Name="Hollow Gunslinger",Map="Hueco Mundo",Kind="Mini Bosses"},
    {Name="Volcano Curse",Map="Shibuya",Kind="Mini Bosses"},
    {Name="Brain Sorcerer",Map="Shibuya",Kind="Mini Bosses"},
    {Name="Soul Shaper",Map="Shibuya",Kind="Mini Bosses"},
    {Name="Walking Arsenal",Map="Liberio",Kind="Mini Bosses"},
    {Name="Crystal Architect",Map="Liberio",Kind="Mini Bosses"},
    {Name="Dreadnought",Map="Liberio",Kind="Mini Bosses"},
    {Name="Predatory Maw",Map="Liberio",Kind="Mini Bosses"},
    {Name="Humanity's Blade",Map="Liberio",Kind="Mini Bosses"},
    {Name="Skyborne Predator",Map="Liberio",Kind="Mini Bosses"},
    {Name="King of Heroes",Map="Fuyuki City",Kind="Bosses",Update2=true},
    {Name="Spiked Brute",Map="Namek",Kind="Mini Bosses",Update2=true},
    {Name="Vain Knight",Map="Namek",Kind="Mini Bosses",Update2=true},
    {Name="Captain of the Force",Map="Namek",Kind="Mini Bosses",Update2=true},
    {Name="Tide Curse",Map="Shibuya",Kind="Mini Bosses",Update2=true},
    {Name="Mad Caster",Map="Fuyuki City",Kind="Mini Bosses",Update2=true},
    {Name="Cursed Spearman",Map="Fuyuki City",Kind="Mini Bosses",Update2=true},
    {Name="Witch of Betrayal",Map="Fuyuki City",Kind="Mini Bosses",Update2=true},
    {Name="Crimson Guardian",Map="Fuyuki City",Kind="Mini Bosses",Update2=true},
    {Name="King of Conquerors",Map="Fuyuki City",Kind="Mini Bosses",Update2=true},
    {Name="Divine Berserker",Map="Fuyuki City",Kind="Mini Bosses",Update2=true},
    {Name="Corrupted King",Map="Fuyuki City",Kind="Mini Bosses",Update2=true},
    {Name="Wrathful Saiyan",Map="Namek",Kind="Bosses",Update2=true,Requires="Galactic Tyrant"},
    {Name="Firstborn of the Sage",Map="Forbidden Valley",Kind="Bosses",Update2=true,Requires="War Sovereign"},
    {Name="The Golden Explorer",Map="Cloud Town",Kind="Bosses",Update2=true,Requires="Lightning God"},
    {Name="Moonless Reaper",Map="Hueco Mundo",Kind="Bosses",Update2=true,Requires="Illusion King"},
    {Name="Sorcerer Killer",Map="Shibuya",Kind="Bosses",Update2=true,Requires="King of Curses"},
    {Name="Founder of Paths",Map="Liberio",Kind="Bosses",Update2=true,Requires="The Devil of Paradise"},
    {Name="Corrupted Grail",Map="Fuyuki City",Kind="Bosses",Update2=true,Requires="King of Heroes"},
}

-- Match the native BattleUI unlock check before scheduling secret targets.
function manager.bossTargetBlockReason(name)
    for _,item in ipairs(manager.bossCatalog) do
        if item.Name==name then
            if item.Update2 and RS:GetAttribute("UPD2Hidden") then return "Update 2 unavailable on this server" end
            if item.Requires then
                local ok,clears=pcall(function() return HttpService:JSONDecode(player:GetAttribute("DifficultyBeaten") or "{}") end)
                if ok and type(clears)=="table" then
                    for _,diff in ipairs({"Hard","Extreme","Nightmare","Death"}) do
                        if clears[item.Requires.."_"..diff] then return nil end
                    end
                end
                return "Requires "..item.Requires.." / Hard or higher"
            end
            return nil
        end
    end
end

local themes={
    ["Kamio Mint"]={bg='0C0D10',side='111216',panel='16171C',row='212329',text='F1F4F7',muted='C2C7D0',accent='41F6B4',line='272930',selected='14332B',selectedText='F1F4F7',mint='41F6B4',gold='FFD47A',rose='FFA4BE',violet='C1AAFF'},
    Midnight={bg='071522',side='091D2B',panel='0C2634',row='102F3E',text='EAFBFF',muted='88A8B8',accent='42DDEB',line='2D6274',selected='104B59',selectedText='D8FFFF',mint='53E1B0',gold='FFD47A',rose='FFA4BE',violet='C1AAFF'},
    Ocean={bg='08182B',side='0B2036',panel='0E2B42',row='12364D',text='EAF8FF',muted='8DADC6',accent='65C9FF',line='315A7A',selected='17465F',selectedText='DEF6FF',mint='53E1B0',gold='FFD47A',rose='FFA4BE',violet='C1AAFF'},
    Emerald={bg='071C23',side='09252D',panel='0B3036',row='103B3F',text='EAFFF8',muted='8AB7AE',accent='35DCB2',line='2C6663',selected='104F4A',selectedText='D5FFF1',mint='68E9B6',gold='FFD47A',rose='FFA4BE',violet='C1AAFF'},
    Violet={bg='151224',side='1D1931',panel='26203D',row='30294A',text='F5EFFF',muted='AAA0C4',accent='B49CFF',line='574B7C',selected='443364',selectedText='F4EAFF',mint='68E9B6',gold='FFD47A',rose='FFA4BE',violet='CBB5FF'},
    Rose={bg='211421',side='2B1C2B',panel='352236',row='402B42',text='FFF0F7',muted='BEA0B4',accent='F19EC3',line='735068',selected='58364F',selectedText='FFF0F8',mint='68E9B6',gold='FFD47A',rose='FFB3CC',violet='CBB5FF'},
    Light={bg='EDF5F7',side='E4EFF2',panel='F9FDFF',row='DDECF0',text='17333E',muted='526F7A',accent='0B7B8D',line='A3C4CE',selected='C9E8EA',selectedText='14566A',mint='197C61',gold='8D650B',rose='A74570',violet='7753A7'},
}
local function rgb(hex)
    return Color3.fromRGB(tonumber(hex:sub(1, 2), 16), tonumber(hex:sub(3, 4), 16), tonumber(hex:sub(5, 6), 16))
end
local C, themeName, opacity = {}, "Kamio Mint", 0
local roles = {bg="bg", side="side", panel="panel", field="row", text="text", muted="muted", accent="accent", selected="selected", line="line", selectedText="selectedText", green="mint", red="rose", gold="gold"}
for key, role in pairs(roles) do C[key] = rgb(themes["Kamio Mint"][role]) end
local styled, surfaces = setmetatable({}, {__mode="k"}), setmetatable({}, {__mode="k"})
local refreshAppearance = function() end
local function make(className, parent, properties)
    local obj = Instance.new(className)
    for key, value in pairs(properties or {}) do
        obj[key] = value
        if key == "BackgroundColor3" or key == "TextColor3" or key == "Color" or key == "ScrollBarImageColor3" then
            for role, color in pairs(C) do
                if value == color then
                    styled[obj] = styled[obj] or {}
                    styled[obj][key] = role
                    break
                end
            end
        end
    end
    obj.Parent = parent
    if obj:IsA("GuiObject") then
        obj.Selectable = false
        local base = obj.BackgroundTransparency
        if base < 1 then
            surfaces[obj] = base
            obj.BackgroundTransparency = base + (1 - base) * opacity / 100 * .3
        end
    end
    return obj
end
local function skin(obj,property,role)
    styled[obj]=styled[obj] or {} styled[obj][property]=role obj[property]=C[role]
    return obj
end
local function applyAppearance()
    for key, role in pairs(roles) do C[key] = rgb(themes[themeName][role]) end
    for obj, properties in pairs(styled) do
        if obj.Parent then for key, role in pairs(properties) do obj[key] = C[role] end end
    end
    for obj, base in pairs(surfaces) do
        if obj.Parent then obj.BackgroundTransparency = base + (1 - base) * opacity / 100 * .3 end
    end
    refreshAppearance()
    remember()
end
local function round(obj, radius)
    make("UICorner", obj, {CornerRadius = UDim.new(0, radius or 8)})
end
local function text(parent, value, pos, size, fontSize)
    return make("TextLabel", parent, {
        BackgroundTransparency = 1, Text = value, Position = pos, Size = size,
        Font = Enum.Font.BuilderSans, TextSize = fontSize or 14, TextColor3 = C.text,
        TextXAlignment = Enum.TextXAlignment.Left, TextWrapped = true,
    })
end
local function button(parent, value, pos, size, color)
    local fill = color == C.panel and C.row or color or C.row
    local b = make("TextButton", parent, {
        Text = value, Position = pos, Size = size, BackgroundColor3 = fill,
        TextColor3 = (color == C.accent or color == C.green or color == C.red) and C.bg or C.text,
        Font = Enum.Font.BuilderSansMedium, TextSize = 12, TextTruncate=Enum.TextTruncate.AtEnd,
        BorderSizePixel = 0, AutoButtonColor = false,
    })
    round(b, 8)
    local edge=make("UIStroke", b, {Name="ButtonOutline", Thickness=1, Transparency=.55, Color=C.line})
    if value=="" and size.X.Offset==48 and size.Y.Offset==28 then
        b.Size=UDim2.fromOffset(42,22)
        b.Position=UDim2.new(pos.X.Scale,pos.X.Offset+3,pos.Y.Scale,pos.Y.Offset+3)
        b.BackgroundColor3=C.line
        round(b,11)
        edge:Destroy()
        return b
    end
    b.MouseEnter:Connect(function() edge.Transparency=.2 end)
    b.MouseLeave:Connect(function() edge.Transparency=.55 end)
    b.MouseButton1Down:Connect(function() edge.Transparency=.05 end)
    b.MouseButton1Up:Connect(function() edge.Transparency=.2 end)
    return b
end

local corner=round
local function vortexIcon(parent,kind,size,role)
    local edge=size or 18
    local host=make('Frame',parent,{Name='NavIcon',BackgroundTransparency=1,
        Size=UDim2.fromOffset(edge,edge),Active=false})
    local paths={
        Boss={{3,7,7,11,12,3,17,11,21,7,19,20,5,20,3,7},{5,16,19,16}},
        Dungeon={{6,3,6,21,18,21,18,3,6,3},{10,21,10,15,14,15,14,21},{9,7,9,9},{15,7,15,9}},
        EX={{14,2,4,14,11,14,9,22,20,9,13,9,14,2}},
        ['Boss Rush']={{2,7,12,7,12,3,20,10,12,17,12,13,2,13},{19,16,22,16,22,20,16,20}},
        ['Divinity Tower']={{6,3,18,3,16,8,8,8,6,3},{8,8,16,16,18,21,6,21,8,16,16,8}},
        Frenzy={{3,8,3,20,21,20,21,8,3,8},{3,8,6,3,18,3,21,8},{3,12,21,12},{11,10,13,10,13,15,11,15,11,10}},
        Hardcore={{12,2,21,6,19,16,12,22,5,16,3,6,12,2},{8,16,16,8},{8,8,16,16}},
        Hunt={{12,4,20,12,12,20,4,12,12,4},{12,1,12,7},{12,17,12,23},{1,12,7,12},{17,12,23,12}},
        Config={{3,6,10,6,12,9,21,9,21,21,3,21,3,6},{3,12,21,12}},
        Settings={{9,3,15,3,21,9,21,15,15,21,9,21,3,15,3,9,9,3},{12,8,16,12,12,16,8,12,12,8}},
    }
    paths["Skill Tree"]=paths.EX paths.Misc=paths.Hunt paths.Guild=paths.Boss paths.Raid=paths.Boss paths.Traits=paths.Hardcore paths.Weather=paths.EX paths.Infinite=paths["Divinity Tower"] paths.Fishing={{3,7,9,7,14,12,9,17,3,17,6,12,3,7},{14,12,21,7,21,17,14,12}}
    for _,path in ipairs(paths[kind]or paths.Config)do
        for index=1,#path-2,2 do
            local x1,y1,x2,y2=path[index],path[index+1],path[index+2],path[index+3]
            local dx,dy=x2-x1,y2-y1
            local line=make('Frame',host,{Name='VectorStroke',BorderSizePixel=0,Active=false,
                AnchorPoint=Vector2.new(.5,.5),
                Position=UDim2.fromOffset((x1+x2)*edge/48,(y1+y2)*edge/48),
                Size=UDim2.fromOffset(math.sqrt(dx*dx+dy*dy)*edge/24,1.5),
                Rotation=math.deg(math.atan2(dy,dx)),
            })
            skin(line,'BackgroundColor3',role or'muted')
        end
    end
    return host
end


local function dropdownChevron(control)
    make("UIPadding",control,{PaddingRight=UDim.new(0,25),PaddingLeft=UDim.new(0,10)})
    for i,rotation in ipairs({45,-45}) do
        local arm=make("Frame",control,{Name="DropdownChevron"..i,AnchorPoint=Vector2.new(.5,.5),Position=UDim2.new(1,-17+(i-1)*4,.5,0),Size=UDim2.fromOffset(6,2),Rotation=rotation,BorderSizePixel=0})
        skin(arm,"BackgroundColor3","muted")
    end
end
local gui = make("ScreenGui", uiHost, {
    Name = "SkillTreeBuildUI", ResetOnSpawn = false, DisplayOrder = 2147483647, IgnoreGuiInset = true,
    ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
})
-- Own GUI only: keep it above game ScreenGuis without editing their properties.
do
    local TOP=2147483647
    local stopped=false
    local listeners,peerListeners={},{}
    local raisedFor=setmetatable({},{__mode="k"})
    local function raise(peer)
        if stopped or not gui.Parent then return end
        if gui.DisplayOrder~=TOP then gui.DisplayOrder=TOP end
        if peer and peer~=gui and peer.DisplayOrder>=TOP and not raisedFor[peer] then
            raisedFor[peer]=true
            -- Resolve a tie once per peer, preserving the existing UI state.
            local parent=gui.Parent
            gui.Parent=nil gui.Parent=parent
        end
    end
    local function watch(peer)
        if stopped or peer==gui or not peer:IsA("ScreenGui") or peerListeners[peer] then return end
        peerListeners[peer]=peer:GetPropertyChangedSignal("DisplayOrder"):Connect(function() raise(peer) end)
        raise(peer)
    end
    local roots={uiHost}
    if uiHost~=playerGui then roots[#roots+1]=playerGui end
    for _,root in ipairs(roots) do
        for _,peer in ipairs(root:GetDescendants()) do watch(peer) end
        listeners[#listeners+1]=root.DescendantAdded:Connect(watch)
    end
    listeners[#listeners+1]=gui:GetPropertyChangedSignal("DisplayOrder"):Connect(function() raise() end)
    gui.Destroying:Connect(function()
        stopped=true
        for _,connection in ipairs(listeners) do connection:Disconnect() end
        for _,connection in pairs(peerListeners) do connection:Disconnect() end
    end)
    raise()
end

local TweenService = game:GetService("TweenService")
local tint = function(object, properties)
    TweenService:Create(object, TweenInfo.new(.15, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), properties):Play()
end
local window, scale, header, headerTitle, search, badge, restore, minimize, close, shade, setWindow, askExit, rail
local body, skillRoot, skillTabs, activeLoadout, skillBuild, pane, title, treeMenu, description, paths, summary, status, apply, resetApply, stop, clear, enabledButton, enabledKnob
local scrollPage, panelRow, panelLabel, field, actions, listHost

do
local GuiService = game:GetService("GuiService")
local guiInset = 36
pcall(function() guiInset = math.max(36, GuiService:GetGuiInset().Y) end)
local function glyph(parent, kind, role)
    local color = C[role or "muted"]
    local holder = make("Frame", parent, {Size = UDim2.fromOffset(20, 20), BackgroundTransparency = 1})
    local function bar(x, y, w, h, rot)
        local f = make("Frame", holder, {
            AnchorPoint = Vector2.new(.5, .5), Position = UDim2.fromOffset(x + w / 2, y + h / 2),
            Size = UDim2.fromOffset(w, h), BackgroundColor3 = color, BorderSizePixel = 0, Rotation = rot or 0,
        })
        round(f, math.min(w, h) / 2)
        return f
    end
    if kind == "minus" then
        bar(3, 9, 14, 2)
    elseif kind == "close" then
        bar(10, 10, 15, 2, 45)
        bar(10, 10, 15, 2, -45)
    elseif kind == "keys" then
        for i = 0, 2 do bar(2 + i * 6, 5, 4, 4) end
        bar(5, 12, 12, 3)
    elseif kind == "search" then
        local ring = make("Frame", holder, {Position = UDim2.fromOffset(1, 1), Size = UDim2.fromOffset(11, 11), BackgroundTransparency = 1})
        make("UIStroke", ring, {Color = color, Thickness = 1.5})
        round(ring, 6)
        bar(13, 13, 7, 2, 45)
    end
    return holder
end

window = make("Frame", gui, {
    Name = "Window", Size = UDim2.fromOffset(836, 550),
    Position = UDim2.fromScale(0.5, 0.5), AnchorPoint = Vector2.new(0.5, 0.5),
    BackgroundColor3 = C.bg, BorderSizePixel = 0,
})
gui:SetAttribute("BuildVersion", 102)
if STATE and STATE.onCleanup then STATE.onCleanup(function() if gui.Parent then gui:Destroy() end end) end
gui:SetAttribute("KamioMint", true)
round(window, 13)
make("UIStroke", window, {Thickness = 1, Transparency = 0, Color = C.line})
scale = make("UIScale", window, {Scale = 1})

local sidebar = make("Frame", window, {Name = "Sidebar", Size = UDim2.new(0, 180, 1, 0), BackgroundColor3 = C.side, BorderSizePixel = 0})
round(sidebar, 13)
make("Frame", window, {Name = "SidebarEdge", Position = UDim2.fromOffset(153, 0), Size = UDim2.new(0, 27, 1, 0), BackgroundColor3 = C.side, BorderSizePixel = 0})
make("Frame", window, {Name = "SidebarDivider", Position = UDim2.new(0, 179, 0, 0), Size = UDim2.new(0, 1, 1, 0), BackgroundColor3 = C.line, BorderSizePixel = 0})

local brand = make("Frame", window, {Name = "Brand", Position = UDim2.fromOffset(16, 15), Size = UDim2.fromOffset(33, 33), BackgroundTransparency = 1})
local function slash(x, y, w, h, r)
    local part = make("Frame", brand, {AnchorPoint = Vector2.new(.5, .5), Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, h), BackgroundColor3 = C.accent, BorderSizePixel = 0, Rotation = r or 0})
    round(part, 2)
end
slash(7, 16, 6, 24, 12)
slash(20, 11, 22, 6, -41)
slash(20, 23, 17, 6, 46)
local brandTitle = text(window, "Kamio", UDim2.fromOffset(56, 14), UDim2.fromOffset(64, 34), 21)
brandTitle.Font = Enum.Font.BuilderSansBold brandTitle.TextWrapped = false brandTitle.TextTruncate = Enum.TextTruncate.AtEnd
local versionBadge = make("Frame", window, {Position = UDim2.fromOffset(124, 22), Size = UDim2.fromOffset(48, 18), BackgroundColor3 = C.selected, BorderSizePixel = 0})
round(versionBadge, 5)
local versionTag = text(versionBadge, "V94", UDim2.fromOffset(0, 0), UDim2.fromScale(1, 1), 11)
versionTag.TextXAlignment = Enum.TextXAlignment.Center versionTag.Font = Enum.Font.BuilderSansBold versionTag.TextWrapped = false
skin(versionTag, "TextColor3", "accent")
make("Frame", window, {Position = UDim2.fromOffset(15, 62), Size = UDim2.fromOffset(150, 1), BackgroundColor3 = C.line, BorderSizePixel = 0})

rail = make("ScrollingFrame", window, {
    Name = "SidebarRail", Position = UDim2.fromOffset(0, 64), Size = UDim2.new(0, 180, 1, -132),
    BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 3, ScrollBarImageColor3 = C.line,
    ScrollingDirection = Enum.ScrollingDirection.Y, CanvasSize = UDim2.new(0, 0, 0, 0),
})

make("Frame", window, {Position = UDim2.new(0, 15, 1, -70), Size = UDim2.fromOffset(150, 1), BackgroundColor3 = C.line, BorderSizePixel = 0})
local profile = make("Frame", window, {Name = "Profile", Position = UDim2.new(0, 8, 1, -62), Size = UDim2.fromOffset(164, 54), BackgroundTransparency = 1})
local avatar = make("Frame", profile, {Position = UDim2.fromOffset(6, 9), Size = UDim2.fromOffset(36, 36), BackgroundColor3 = C.selected, BorderSizePixel = 0})
round(avatar, 18)
local initial = text(avatar, string.upper(player.DisplayName:sub(1, 1)), UDim2.new(), UDim2.fromScale(1, 1), 16)
initial.TextXAlignment = Enum.TextXAlignment.Center initial.Font = Enum.Font.BuilderSansBold
skin(initial, "TextColor3", "accent")
local nameLabel = text(profile, player.DisplayName, UDim2.fromOffset(52, 7), UDim2.fromOffset(106, 18), 12)
nameLabel.Font = Enum.Font.BuilderSansBold nameLabel.TextWrapped = false nameLabel.TextTruncate = Enum.TextTruncate.AtEnd
badge = text(profile, "READY", UDim2.fromOffset(52, 25), UDim2.fromOffset(62, 16), 10)
badge.Font = Enum.Font.BuilderSansBold badge.TextColor3 = C.green badge.TextWrapped = false badge.TextTruncate = Enum.TextTruncate.AtEnd
local subtitle = text(profile, "-- FPS | -- ms", UDim2.fromOffset(106, 25), UDim2.fromOffset(52, 16), 10)
subtitle.Name = "PerformanceStats" subtitle.TextXAlignment = Enum.TextXAlignment.Right subtitle.TextWrapped = false
subtitle.TextTruncate = Enum.TextTruncate.AtEnd subtitle.TextSize = 10 subtitle.Text = "-- FPS | -- ms"
skin(subtitle, "TextColor3", "muted")
do
    local frames, elapsed = 0, 0
    local function readPing()
        return player:GetNetworkPing() * 1000
    end
    local perfConnection = game:GetService("RunService").RenderStepped:Connect(function(dt)
        frames = frames + 1
        elapsed = elapsed + dt
        if elapsed < 1 then return end
        local fps = math.floor(frames / elapsed + .5)
        frames, elapsed = 0, 0
        local ok, ms = pcall(readPing)
        local ping = ok and ms > 0 and tostring(math.floor(ms + .5)) or "--"
        subtitle.Text = string.format("%d FPS | %s ms", fps, ping)
    end)
    subtitle.Destroying:Connect(function() perfConnection:Disconnect() end)
end

header = make("Frame", window, {Name = "Header", BackgroundTransparency = 1, Position = UDim2.fromOffset(0, 0), Size = UDim2.new(1, 0, 0, 54), Active = true})
headerTitle = text(header, "Auto Boss", UDim2.fromOffset(199, 4), UDim2.fromOffset(270, 33), 21)
headerTitle.Font = Enum.Font.BuilderSansBold headerTitle.Name = "PageTitle" headerTitle.TextWrapped = false headerTitle.TextTruncate = Enum.TextTruncate.AtEnd
local author = text(header, "animecardzenith  |  Right Shift: menu  |  F4: keybinds", UDim2.fromOffset(199, 35), UDim2.fromOffset(270, 20), 12)
skin(author, "TextColor3", "muted") author.Name = "AuthorLine" author.TextWrapped = false author.TextTruncate = Enum.TextTruncate.AtEnd
local searchShell = make("Frame", header, {Name = "SearchBox", Position = UDim2.fromOffset(479, 15), Size = UDim2.fromOffset(210, 34), BackgroundColor3 = C.side, BorderSizePixel = 0})
round(searchShell, 8)
local searchStroke = make("UIStroke", searchShell, {Color = C.line, Thickness = 1})
local searchGlyph = glyph(searchShell, "search")
searchGlyph.Position = UDim2.fromOffset(9, 7)
search = make("TextBox", searchShell, {
    Name = "SearchControls", Position = UDim2.fromOffset(36, 0), Size = UDim2.fromOffset(166, 34),
    BackgroundTransparency = 1, Text = "", PlaceholderText = "Search controls", PlaceholderColor3 = C.muted,
    ClearTextOnFocus = false, Font = Enum.Font.BuilderSans, TextSize = 13, TextColor3 = C.text,
    TextXAlignment = Enum.TextXAlignment.Left,
})
search.Focused:Connect(function() tint(searchStroke, {Color = C.accent}) end)
search.FocusLost:Connect(function() tint(searchStroke, {Color = C.line}) end)
search:GetPropertyChangedSignal("Text"):Connect(function() if applySearch then applySearch() end end)

local quickKeys = button(header, "", UDim2.fromOffset(699, 15), UDim2.fromOffset(34, 34), C.side)
quickKeys.Name = "KeybindsButton"
local quickGlyph = glyph(quickKeys, "keys")
quickGlyph.Position = UDim2.fromOffset(7, 7)
minimize = button(header, "", UDim2.fromOffset(741, 15), UDim2.fromOffset(34, 34), C.side)
minimize.Name = "Minimize"
local minGlyph = glyph(minimize, "minus")
minGlyph.Position = UDim2.fromOffset(7, 7)
close = button(header, "", UDim2.fromOffset(783, 15), UDim2.fromOffset(34, 34), C.side)
close.Name = "Close"
local closeGlyph = glyph(close, "close")
closeGlyph.Position = UDim2.fromOffset(7, 7)

restore = button(gui, "K", UDim2.fromOffset(12, guiInset + 8), UDim2.fromOffset(44, 44), C.side)
restore.Name = "Restore"
restore.TextColor3 = C.accent restore.TextSize = 20 restore.Visible = false
round(restore, 8)
restore.ZIndex = 50

function setWindow(show)
    window.Visible = show
    restore.Visible = not show
    if show and manager.closeChoice then pcall(manager.closeChoice) end
end

local confirming = false
shade = make("TextButton", gui, {
    Name = "ExitConfirmation", Position = UDim2.fromScale(0, 0), Size = UDim2.fromScale(1, 1),
    BackgroundColor3 = Color3.fromRGB(0, 0, 0), BackgroundTransparency = .38, Text = "",
    AutoButtonColor = false, Active = true, Visible = false, ZIndex = 100,
})
local dialog = make("Frame", shade, {
    Name = "ExitDialog", AnchorPoint = Vector2.new(.5, .5), Position = UDim2.fromScale(.5, .5),
    Size = UDim2.fromOffset(360, 176), BackgroundColor3 = C.panel, BorderSizePixel = 0, ZIndex = 101,
})
round(dialog, 13)
make("UIStroke", dialog, {Thickness = 1, Transparency = .3, Color = C.line})
local dialogTitle = text(dialog, "Exit Zenith?", UDim2.fromOffset(22, 15), UDim2.fromOffset(314, 32), 20)
dialogTitle.Font = Enum.Font.BuilderSansBold dialogTitle.ZIndex = 102
local dialogLine1 = text(dialog, "This closes the menu and stops the script.", UDim2.fromOffset(22, 54), UDim2.fromOffset(320, 21), 13)
dialogLine1.ZIndex = 102
local dialogLine2 = text(dialog, "Run the script again to reopen Zenith.", UDim2.fromOffset(22, 77), UDim2.fromOffset(320, 21), 13)
skin(dialogLine2, "TextColor3", "muted") dialogLine2.ZIndex = 102
local cancel = button(dialog, "Cancel", UDim2.fromOffset(20, 118), UDim2.fromOffset(154, 38), C.row)
cancel.Name = "Cancel" cancel.ZIndex = 102
local exit = button(dialog, "Exit Zenith", UDim2.fromOffset(186, 118), UDim2.fromOffset(154, 38), C.red)
exit.Name = "ConfirmExit" exit.ZIndex = 102
function askExit()
    confirming = true
    if manager.closeChoice then manager.closeChoice() end
    shade.Visible = true
end
cancel.Activated:Connect(function()
    confirming = false
    shade.Visible = false
end)
exit.Activated:Connect(function()
    confirming = false
    shade.Visible = false
    if manager.closeChoice then manager.closeChoice() end
    gui:Destroy()
end)

gui:SetAttribute("ShowKeybinds", false)
local keyPanel = make("Frame", gui, {
    Name = "Keybinds", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -8, 0, guiInset + 8),
    Size = UDim2.fromOffset(262, 166), BackgroundColor3 = C.side, BorderSizePixel = 0, Visible = false, ZIndex = 20,
})
round(keyPanel, 15)
make("UIStroke", keyPanel, {Thickness = 1, Transparency = .2, Color = C.line})
local keysMark = glyph(keyPanel, "keys", "accent")
keysMark.Position = UDim2.fromOffset(12, 11) keysMark.ZIndex = 21
local keyTitle = text(keyPanel, "Keybinds", UDim2.fromOffset(42, 0), UDim2.fromOffset(160, 42), 15)
keyTitle.Font = Enum.Font.BuilderSansBold keyTitle.ZIndex = 21
local hideBinds = button(keyPanel, "x", UDim2.fromOffset(222, 5), UDim2.fromOffset(34, 34), C.side)
hideBinds.Name = "HideKeybinds" hideBinds.ZIndex = 21 hideBinds.TextColor3 = C.muted
local function bindRow(index, name, keyText, action)
    local item = button(keyPanel, "", UDim2.fromOffset(8, 44 + (index - 1) * 38), UDim2.fromOffset(246, 36), C.panel)
    item.Name = "Bind_" .. name item.ZIndex = 21
    local edge = item:FindFirstChild("ButtonOutline")
    if edge then edge.Transparency = .8 end
    local light = make("Frame", item, {Name = "Indicator", Position = UDim2.fromOffset(8, 15), Size = UDim2.fromOffset(6, 6), BackgroundColor3 = C.muted, BorderSizePixel = 0, ZIndex = 22})
    round(light, 3)
    local caption = text(item, name, UDim2.fromOffset(25, 0), UDim2.fromOffset(122, 36), 13)
    caption.TextWrapped = false caption.TextTruncate = Enum.TextTruncate.AtEnd caption.ZIndex = 22
    local keyBadge = make("Frame", item, {Position = UDim2.fromOffset(159, 5), Size = UDim2.fromOffset(82, 26), BackgroundColor3 = C.row, BorderSizePixel = 0, ZIndex = 22})
    round(keyBadge, 5)
    local keyLabel = text(keyBadge, keyText, UDim2.fromOffset(0, 0), UDim2.fromScale(1, 1), 12)
    keyLabel.TextXAlignment = Enum.TextXAlignment.Center keyLabel.Font = Enum.Font.BuilderSansBold keyLabel.TextWrapped = false keyLabel.ZIndex = 23
    item.Activated:Connect(action)
    return {item = item, light = light}
end
local menuBind = bindRow(1, "Menu", "RShift", function() setWindow(not window.Visible) end)
local searchBind = bindRow(2, "Search", "/", function() if window.Visible then search:CaptureFocus() end end)
local hideBind = bindRow(3, "Keybinds", "F4", function() gui:SetAttribute("ShowKeybinds", false) end)
local function paintBinds()
    menuBind.light.BackgroundColor3 = window.Visible and C.accent or C.muted
    searchBind.light.BackgroundColor3 = C.muted
    hideBind.light.BackgroundColor3 = C.accent
end
gui:GetAttributeChangedSignal("ShowKeybinds"):Connect(function()
    keyPanel.Visible = gui:GetAttribute("ShowKeybinds") == true
    paintBinds()
end)
window:GetPropertyChangedSignal("Visible"):Connect(paintBinds)
hideBinds.Activated:Connect(function() gui:SetAttribute("ShowKeybinds", false) end)
quickKeys.Activated:Connect(function() gui:SetAttribute("ShowKeybinds", not gui:GetAttribute("ShowKeybinds")) end)
paintBinds()

local toastHolder = make("Frame", gui, {
    Name = "Notifications", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -12, 0, guiInset + 12),
    Size = UDim2.fromOffset(330, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, ZIndex = 30,
})
make("UIListLayout", toastHolder, {Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder})
local toastCount = 0
function manager.notify(title, content, duration)
    if not gui.Parent then return end
    toastCount = toastCount + 1
    local toast = make("Frame", toastHolder, {Name = "Toast_" .. toastCount, Size = UDim2.fromOffset(330, 64), BackgroundColor3 = C.side, BorderSizePixel = 0, LayoutOrder = -toastCount, ZIndex = 30})
    round(toast, 10)
    make("UIStroke", toast, {Thickness = 1, Transparency = .2, Color = C.line})
    local toastTitle = text(toast, title or "Zenith", UDim2.fromOffset(22, 8), UDim2.fromOffset(290, 18), 13)
    toastTitle.Font = Enum.Font.BuilderSansBold toastTitle.ZIndex = 31
    local bodyText = tostring(content or "")
    local msg = text(toast, bodyText, UDim2.fromOffset(22, 27), UDim2.fromOffset(294, 30), 12)
    skin(msg, "TextColor3", "muted") msg.ZIndex = 31
    local lines = math.clamp(math.ceil(#bodyText / 40), 1, 4)
    local height = 38 + lines * 15
    toast.Size = UDim2.fromOffset(330, height)
    make("Frame", toast, {Position = UDim2.fromOffset(10, 10), Size = UDim2.fromOffset(4, height - 20), BackgroundColor3 = C.accent, BorderSizePixel = 0, ZIndex = 31})
    task.delay(duration or 4, function() if toast.Parent then toast:Destroy() end end)
end

body = make("Frame", window, {Name = "WindowBody", Position = UDim2.fromOffset(196, 65), Size = UDim2.new(1, -204, 1, -78), BackgroundTransparency = 1, ClipsDescendants = true})
skillRoot = make("Frame", body, {Name = "SkillTree", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Visible = false})
skillTabs = make("Frame", skillRoot, {Name = "SkillSections", Size = UDim2.new(1, 0, 0, 40), BackgroundTransparency = 1})
activeLoadout = text(skillTabs, "", UDim2.fromOffset(224, 3), UDim2.new(1, -236, 0, 32), 12)
activeLoadout.TextTruncate = Enum.TextTruncate.AtEnd
activeLoadout.TextWrapped = false
skillBuild = make("Frame", skillRoot, {Name = "Build", Position = UDim2.fromOffset(0, 44), Size = UDim2.new(1, 0, 1, -44), BackgroundTransparency = 1})

pane = make("Frame", skillBuild, {
    Position = UDim2.fromOffset(10, 100), Size = UDim2.new(1, -20, 0, 290),
    BackgroundColor3 = C.panel, BorderSizePixel = 0,
})
round(pane)
title = button(pane, "Tree: Luck", UDim2.fromOffset(12, 8), UDim2.new(1, -212, 0, 30))
title.Name = "TreeSelector"
treeMenu = make("Frame", pane, {Name = "TreeMenu", Position = UDim2.fromOffset(12, 44), Size = UDim2.new(1, -24, 0, 120), BackgroundColor3 = C.panel, BorderSizePixel = 0, Visible = false, ZIndex = 51})
round(treeMenu)
text(pane, "Use this tree", UDim2.new(1, -178, 0, 10), UDim2.fromOffset(108, 28), 13).TextColor3 = C.muted
enabledButton = button(pane, "", UDim2.new(1, -60, 0, 10), UDim2.fromOffset(48, 28))
round(enabledButton, 14)
enabledKnob = make("Frame", enabledButton, {Size = UDim2.fromOffset(16, 16), Position = UDim2.fromOffset(3, 3), BackgroundColor3 = C.panel, BorderSizePixel = 0})
round(enabledKnob, 10)
description = text(pane, "", UDim2.fromOffset(12, 42), UDim2.new(1, -24, 0, 28), 12)
description.TextColor3 = C.muted
paths = make("ScrollingFrame", pane, {
    Name = "TreePaths",
    Position = UDim2.fromOffset(12, 76), Size = UDim2.new(1, -24, 1, -88),
    BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 3,
    CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y,
})
make("UIListLayout", paths, {Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder})
make("UIPadding", paths, {PaddingBottom = UDim.new(0, 6), PaddingRight = UDim.new(0, 6)})
summary = text(skillBuild, "", UDim2.fromOffset(18, 400), UDim2.new(1, -36, 0, 48), 13)
status = text(skillBuild, "Ready. Choose paths, then apply.",
    UDim2.fromOffset(18, 452), UDim2.new(1, -36, 0, 42), 13)
status.TextColor3 = C.muted
apply = button(skillBuild, "APPLY BUILD", UDim2.fromOffset(18, geometry.height - 59), UDim2.fromOffset(180, 36), C.green)
resetApply = button(skillBuild, "RESET + APPLY", UDim2.fromOffset(210, geometry.height - 59), UDim2.fromOffset(210, 36), C.accent)
stop = button(skillBuild, "STOP", UDim2.fromOffset(432, geometry.height - 59), UDim2.fromOffset(100, 36), C.red)
clear = button(skillBuild, "CLEAR BUILD", UDim2.fromOffset(544, geometry.height - 59), UDim2.fromOffset(160, 36))
function scrollPage(name, parent)
    local page = make("ScrollingFrame", parent or body, {
        Name = name, Position = UDim2.new(), Size = UDim2.fromScale(1, 1),
        BackgroundTransparency = 1, BorderSizePixel = 0, Visible = false,
        CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollBarThickness = 3,
        ScrollBarImageColor3 = C.line,
    })
    round(page)
    make("UIPadding", page, {PaddingTop = UDim.new(0, 4), PaddingBottom = UDim.new(0, 12), PaddingLeft = UDim.new(0, 4), PaddingRight = UDim.new(0, 8)})
    make("UIListLayout", page, {Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder})
    return page
end
function panelRow(page, height)
    local row = make("Frame", page, {Size = UDim2.new(1, -2, 0, height or 44), BackgroundColor3 = C.panel, BorderSizePixel = 0})
    make("UIStroke", row, {Name = "RowOutline", Thickness = 1, Transparency = .72, Color = C.line})
    row.LayoutOrder = #page:GetChildren()
    round(row, 8)
    row:SetAttribute("SearchRow", true)
    return row
end
function panelLabel(page, caption)
    local row = make("Frame", page, {Size = UDim2.new(1, 0, 0, 26), BackgroundTransparency = 1})
    row.LayoutOrder = #page:GetChildren()
    local label = text(row, caption, UDim2.fromOffset(4, 2), UDim2.new(1, -8, 1, -4), 12)
    label.Font = Enum.Font.BuilderSansBold
    skin(label, "TextColor3", "accent")
    row:SetAttribute("SearchRow", true)
    return row
end
function field(parent, name, value, position, size)
    local box = make("TextBox", parent, {
        Name = name, Text = value, ClearTextOnFocus = false,
        Position = position, Size = size, Font = Enum.Font.BuilderSans, TextSize = 13,
        TextColor3 = C.text, BackgroundColor3 = C.row, BorderSizePixel = 0, PlaceholderColor3 = C.muted,
    })
    round(box, 7)
    local edge = make("UIStroke", box, {Name = "FieldOutline", Thickness = 1, Transparency = .5, Color = C.line})
    box.Focused:Connect(function() edge.Transparency = .1 edge.Color = C.accent end)
    box.FocusLost:Connect(function() edge.Transparency = .5 edge.Color = C.line end)
    return box
end
function actions(page, definitions)
    local row = panelRow(page, 44)
    for i, def in ipairs(definitions) do
        local callback = def[2]
        local b = button(row, def[1], UDim2.new((i - 1) / #definitions, 6, 0, 6), UDim2.new(1 / #definitions, -12, 0, 32))
        b.Activated:Connect(callback)
    end
    return row
end
function listHost(page)
    local host = make("Frame", page, {Size = UDim2.new(1, -4, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1})
    host.LayoutOrder = #page:GetChildren()
    make("UIListLayout", host, {Padding = UDim.new(0, 5), SortOrder = Enum.SortOrder.LayoutOrder})
    return host
end
end
local raidPane=scrollPage("Raid")
local weatherPane=scrollPage("Weather")
manager.ui.guildPane=scrollPage("Guild")
manager.ui.traitPane=scrollPage("Traits")
manager.ui.fishingPane=scrollPage("Fishing")
manager.ui.eventsPane=scrollPage("Events")
manager.update2={autoOmikuji=false,autoGift=false}
manager.fishingRarities={"Common","Uncommon","Rare","Epic","Legendary","Mythic","Exotic"}
function manager.normalizeFishingRarities(raw)
    if type(raw)~="table" then return {Mythic=true,Exotic=true} end
    local selected={}
    for _,name in ipairs(manager.fishingRarities) do
        if raw[name]==true then selected[name]=true end
    end
    for _,name in ipairs(raw) do
        for _,known in ipairs(manager.fishingRarities) do
            if name==known then selected[known]=true break end
        end
    end
    return selected
end
function manager.normalizeFishingUpgradeChoices(raw)
    local selected={}
    if type(raw)~="table" then return {Reeling=true} end
    for key,value in pairs(raw) do
        local id=type(key)=="number" and value or (value==true and key)
        if type(id)=="string" then selected[id]=true end
    end
    return selected
end
manager.fishing={enabled=false,advance=false,autoUpgrade=false,upgradeChoices={Reeling=true},keepFish=false,keepRarities={Mythic=true,Exotic=true}}
local infinitePane=scrollPage("Infinite")
local appearancePane = scrollPage("Appearance")

panelLabel(appearancePane,"SERVER")
manager.ui.serverStatus=text(panelRow(appearancePane,54),"Ready. Hop selects a different public server.",UDim2.fromOffset(10,0),UDim2.new(1,-20,1,0),13)
actions(appearancePane,{{"HOP SERVER",function() manager.hopServer() end},{"REJOIN",function() manager.rejoinServer() end},{"COPY SERVER ID",function() manager.copyServerId() end}})
manager.ui.serverToggles={} manager.ui.serverToggleParts={}
for _,key in ipairs({"Anti-AFK","Auto Execute After Hop","Auto Reconnect"}) do
    local option=key
    local row=panelRow(appearancePane,44)
    text(row,key,UDim2.fromOffset(10,0),UDim2.new(1,-125,1,0),13).Font=Enum.Font.BuilderSansBold
    local value=text(row,"OFF",UDim2.new(1,-114,0,0),UDim2.fromOffset(46,44),11) value.TextXAlignment=Enum.TextXAlignment.Right value.Visible=false
    local b=button(row,"",UDim2.new(1,-62,.5,-14),UDim2.fromOffset(48,28)) round(b,14)
    local thumb=make("Frame",b,{Name="ToggleThumb",Position=UDim2.fromOffset(3,3),Size=UDim2.fromOffset(16,16),BackgroundColor3=C.panel,BorderSizePixel=0}) round(thumb,10)
    b.Name="ServerToggle_"..key manager.ui.serverToggles[key]=b manager.ui.serverToggleParts[key]={value=value,thumb=thumb}
    b.Activated:Connect(function() manager.serverOptions[option]=not manager.serverOptions[option] manager.refreshServerServices() remember() end)
end

panelLabel(appearancePane, "THEME")
local themeButtons = {}
do
    local row=panelRow(appearancePane,44)
    text(row,"Theme",UDim2.fromOffset(10,0),UDim2.new(.4,0,1,0),13)
    manager.ui.themeSelector=button(row,"Midnight  v",UDim2.new(1,-154,.5,-14),UDim2.fromOffset(144,28))
    manager.ui.themeSelector.Name="ThemeSelector"
    manager.ui.themeSelector.Activated:Connect(function()
        local choices={} for _,name in ipairs({"Kamio Mint","Midnight","Ocean","Emerald","Violet","Rose","Light"}) do choices[#choices+1]={Id=name,Label=name} end
        manager.openChoice("Theme",choices,themeName,function(value) themeName=value applyAppearance() end,manager.ui.themeSelector,"ThemeOption_")
    end)
end
local opacityRow = panelRow(appearancePane)
text(opacityRow, "Transparency", UDim2.fromOffset(10, 0), UDim2.new(1, -200, 1, 0), 13)
local opacityValue = text(opacityRow, "15%", UDim2.new(1, -122, 0, 6), UDim2.fromOffset(60, 32), 13)
opacityValue.TextXAlignment = Enum.TextXAlignment.Center
button(opacityRow, "-5", UDim2.new(1, -174, 0, 6), UDim2.fromOffset(44, 32)).Activated:Connect(function() opacity=math.max(0, opacity-5) applyAppearance() end)
button(opacityRow, "+5", UDim2.new(1, -54, 0, 6), UDim2.fromOffset(44, 32)).Activated:Connect(function() opacity=math.min(65, opacity+5) applyAppearance() end)
panelLabel(appearancePane, "WINDOW SIZE")
do
    local row=panelRow(appearancePane,44)
    local presets={{"Auto",0},{"Small",65},{"Medium",80},{"Large",100},{"Extra large",115}}
    manager.ui.presets={}
    text(row,"Window scale",UDim2.fromOffset(10,0),UDim2.new(.4,0,1,0),13)
    manager.ui.scaleSelector=button(row,"Auto  v",UDim2.new(1,-154,.5,-14),UDim2.fromOffset(144,28))
    manager.ui.scaleSelector.Name="ScaleSelector"
    manager.ui.scaleSelector.Activated:Connect(function()
        local choices={} for _,preset in ipairs(presets) do choices[#choices+1]={Id=tostring(preset[2]),Label=preset[1]} end
        manager.openChoice("Window scale",choices,tostring(geometry.zoom),function(value) geometry.zoom=tonumber(value) resize() end,manager.ui.scaleSelector,"ScaleOption_")
    end)
    row = panelRow(appearancePane)
    text(row, "Size adjustment", UDim2.fromOffset(10,0), UDim2.new(1,-190,1,0),13)
    manager.ui.zoom = text(row, "Auto", UDim2.new(1,-126,0,6), UDim2.fromOffset(70,32),13)
    manager.ui.zoom.TextXAlignment = Enum.TextXAlignment.Center
    local function step(amount)
        local value=geometry.zoom==0 and (UIS.TouchEnabled and 80 or 100) or geometry.zoom
        geometry.zoom=math.clamp(value+amount,55,125)
        resize()
    end
    button(row, "Size -", UDim2.new(1,-186,0,6), UDim2.fromOffset(54,32)).Activated:Connect(function() step(-5) end)
    button(row, "Size +", UDim2.new(1,-54,0,6), UDim2.fromOffset(48,32)).Activated:Connect(function() step(5) end)
    row = panelRow(appearancePane)
    text(row, "Width / Height", UDim2.fromOffset(10,0), UDim2.new(1,-180,1,0),13)
    manager.ui.width = field(row,"WindowWidth","805",UDim2.new(1,-164,0,6),UDim2.fromOffset(72,32))
    manager.ui.height = field(row,"WindowHeight","565",UDim2.new(1,-82,0,6),UDim2.fromOffset(72,32))
    manager.ui.width.FocusLost:Connect(function() manager.setDimension("width",manager.ui.width.Text) end)
    manager.ui.height.FocusLost:Connect(function() manager.setDimension("height",manager.ui.height.Text) end)
    actions(appearancePane, {{"CENTER",function() geometry.x=.5 geometry.y=.5 resize() end},
        {"RESET SIZE",function() geometry.width=805 geometry.height=565 geometry.zoom=0 geometry.x=.5 geometry.y=.5 resize() end}})
end
panelLabel(appearancePane, "Right Shift: show/hide. Drag the corner to resize.")
actions(appearancePane, {{"UNLOAD UI",function() gui:Destroy() end}})

local loadoutPane = scrollPage("Loadouts",skillRoot)
loadoutPane.Position=UDim2.fromOffset(0,44)
loadoutPane.Size=UDim2.new(1,0,1,-44)
panelLabel(loadoutPane, "LOADOUTS")
manager.ui.loadoutStatus=text(panelRow(loadoutPane,42),"Choose a loadout or create a copy.",UDim2.fromOffset(10,0),UDim2.new(1,-20,1,0),13)
do
    local row=panelRow(loadoutPane)
    text(row,"Name",UDim2.fromOffset(10,0),UDim2.fromOffset(70,44),13)
    manager.ui.loadoutName=field(row,"LoadoutName","Loadout 1",UDim2.fromOffset(80,6),UDim2.new(1,-90,0,32))
end
actions(loadoutPane, {{"NEW / COPY",function() manager.createLoadout() end},
    {"RENAME",function() manager.renameLoadout() end}, {"DELETE LOADOUT",function() manager.deleteLoadout() end}})
panelLabel(loadoutPane, "Select to switch. Edits are kept automatically.")
manager.ui.loadoutList=listHost(loadoutPane)
manager.ui.loadoutSelector=button(panelRow(loadoutPane,44),"Loadout 1  v",UDim2.fromOffset(6,6),UDim2.new(1,-12,0,32))
manager.ui.loadoutSelector.Name="LoadoutSelector"
manager.ui.loadoutSelector.Activated:Connect(function() manager.chooseLoadout() end)
panelLabel(loadoutPane, "Auto Save keeps changes every 5 seconds when enabled.")

local configPane = scrollPage("Config")
panelLabel(configPane,"AUTO SAVE")
do
    local row=panelRow(configPane,44)
    text(row,"Auto Save / 5 seconds",UDim2.fromOffset(10,0),UDim2.new(1,-125,1,0),13).Font=Enum.Font.BuilderSansBold
    local stateLabel=text(row,"ON",UDim2.new(1,-114,0,0),UDim2.fromOffset(46,44),11) stateLabel.TextXAlignment=Enum.TextXAlignment.Right stateLabel.Visible=false
    local toggle=button(row,"",UDim2.new(1,-62,.5,-14),UDim2.fromOffset(48,28)) toggle.Name="AutoSaveConfigToggle" round(toggle,14)
    local thumb=make("Frame",toggle,{Name="ToggleThumb",Position=UDim2.fromOffset(23,3),Size=UDim2.fromOffset(16,16),BackgroundColor3=C.panel,BorderSizePixel=0}) round(thumb,10)
    manager.ui.autoSaveToggle=toggle manager.ui.autoSaveState=stateLabel manager.ui.autoSaveThumb=thumb
    toggle.Activated:Connect(function() manager.toggleAutoSave() end)
end
manager.ui.autoSaveStatus=text(panelRow(configPane,40),"Saves changes to the selected profile every 5 seconds.",UDim2.fromOffset(10,0),UDim2.new(1,-20,1,0),12)
panelLabel(configPane, "PROFILES")
do
    local row=panelRow(configPane)
    text(row,"Profile name",UDim2.fromOffset(10,0),UDim2.fromOffset(100,44),13)
    manager.ui.profileName=field(row,"ProfileName","Default",UDim2.fromOffset(114,6),UDim2.new(1,-124,0,32))
end
actions(configPane, {{"SAVE",function() manager.saveProfile() end}, {"LOAD",function() manager.loadProfile() end}, {"DELETE PROFILE",function() manager.deleteProfile() end}})
panelLabel(configPane,"IMPORT / EXPORT CONFIG")
local transferRow=panelRow(configPane,132)
manager.ui.configTransfer=make("TextBox",transferRow,{Name="ConfigTransferBox",Position=UDim2.fromOffset(8,8),Size=UDim2.new(1,-16,1,-16),Text="",PlaceholderText="Exported JSON appears here. Paste JSON here to import.",ClearTextOnFocus=false,MultiLine=true,TextWrapped=false,TextXAlignment=Enum.TextXAlignment.Left,TextYAlignment=Enum.TextYAlignment.Top,Font=Enum.Font.Code,TextSize=11,TextColor3=C.text,PlaceholderColor3=C.muted,BackgroundColor3=C.bg,BorderSizePixel=0})
round(manager.ui.configTransfer,8)
actions(configPane,{{"EXPORT / COPY",function() if manager.exportConfigClipboard then manager.exportConfigClipboard() end end},{"IMPORT / APPLY",function() if manager.importConfigText then manager.importConfigText() end end}})
panelLabel(configPane,"Export copies JSON to clipboard. Paste JSON above, then Import.")
panelLabel(configPane, "SAVED PROFILES")
manager.ui.profileList=listHost(configPane)
manager.ui.profileSelector=button(panelRow(configPane,44),"Select profile  v",UDim2.fromOffset(6,6),UDim2.new(1,-12,0,32))
manager.ui.profileSelector.Name="ProfileSelector"
manager.ui.profileSelector.Activated:Connect(function() manager.chooseProfile() end)
manager.ui.autoStatus=text(panelRow(configPane,36),"Auto Load: Off",UDim2.fromOffset(10,0),UDim2.new(1,-20,1,0),13)
actions(configPane, {{"SET AUTO LOAD",function() manager.setAutoProfile() end}, {"CLEAR AUTO LOAD",function() manager.clearAutoProfile() end}})
manager.ui.storage=text(panelRow(configPane,56),"",UDim2.fromOffset(10,0),UDim2.new(1,-20,1,0),13)
panelLabel(configPane, "Profiles include builds, boss choices and appearance.")

local miscRoot=make("Frame",body,{Name="Misc",Size=UDim2.fromScale(1,1),BackgroundTransparency=1,Visible=false})
local miscTabs=make("Frame",miscRoot,{Name="MiscSections",Size=UDim2.new(1,0,0,40),BackgroundTransparency=1})
local miscPane=scrollPage("NPCServices",miscRoot)
miscPane.Position=UDim2.fromOffset(0,44) miscPane.Size=UDim2.new(1,0,1,-44)
panelLabel(miscPane,"TELEPORT / NPC SERVICES")
do
    local row=panelRow(miscPane,44)
    local go=button(row,"Enter Christmas World",UDim2.fromOffset(6,6),UDim2.new(1,-12,0,32),C.accent)
    local busy=false
    go.Activated:Connect(function()
        if busy then return end
        busy=true
        local ok,msg=pcall(function()
            local lobby=workspace:FindFirstChild("NewLobby")
            local gate=lobby and lobby:FindFirstChild("Gate_Christmas",true)
            local zone=gate and gate:FindFirstChild("TouchZone",true)
            local world=workspace:FindFirstChild("ChristmasWorld")
            local back=world and world:FindFirstChild("Gate_ChristmasReturn",true)
            local char=player.Character
            local root=char and char:FindFirstChild("HumanoidRootPart")
            local hum=char and char:FindFirstChildOfClass("Humanoid")
            if not root or not hum or hum.Health<=0 then return "Character not ready." end
            local function arrived()
                return back and (root.Position-back:GetPivot().Position).Magnitude<1500
            end
            if arrived() then return "Already in Christmas World." end
            if not zone or not zone:IsA("BasePart") or not zone.CanTouch then return "Christmas portal unavailable." end
            manager.ui.npcStatus.Text="Entering Christmas World..."
            local cf=zone.CFrame*CFrame.new(0,3.2-zone.Size.Y/2,0)
            root.AssemblyLinearVelocity=Vector3.zero
            char:PivotTo(cf*CFrame.new(0,0,3))
            hum:MoveTo((cf*CFrame.new(0,0,-5)).Position)
            for i=1,40 do
                task.wait(.15)
                if not gui.Parent or player.Character~=char then return "Travel interrupted." end
                if arrived() then
                    hum:MoveTo(root.Position)
                    return "Entered Christmas World."
                end
            end
            return "Entry unconfirmed. Walk through the Christmas portal."
        end)
        busy=false
        if gui.Parent then manager.ui.npcStatus.Text=ok and msg or "Christmas travel failed." end
    end)
end
actions(miscPane,{{"RETURN LOBBY",function()
    if manager.returnFishingLobby and player:GetAttribute("OnFishingIsland") then
        manager.returnFishingLobby()
    elseif player.Character then
        player.Character:PivotTo(CFrame.new(-29997,46,30889))
    end
end}})
manager.ui.npcStatus=text(panelRow(miscPane,46),"Click Refresh to find NPC services.",UDim2.fromOffset(10,0),UDim2.new(1,-20,1,0),13)
do
    local row=panelRow(miscPane,44)
    manager.ui.npcSearch=field(row,"NPCSearch","",UDim2.fromOffset(6,6),UDim2.new(1,-114,0,32))
    manager.ui.npcSearch.PlaceholderText="Search NPCs..."
    button(row,"REFRESH",UDim2.new(1,-100,0,6),UDim2.fromOffset(94,32)).Activated:Connect(function() manager.scanNpcs() end)
    manager.ui.npcSearch:GetPropertyChangedSignal("Text"):Connect(function() manager.refreshNpcs() end)
end
manager.ui.npcList=listHost(miscPane)

local automationPane=scrollPage("MiscAutomation",miscRoot)
automationPane.Position=UDim2.fromOffset(0,44) automationPane.Size=UDim2.new(1,0,1,-44)
panelLabel(automationPane,"YAMATO")
do
    local row=panelRow(automationPane,44)
    text(row,"Auto Claim Yamato",UDim2.fromOffset(10,0),UDim2.new(1,-125,1,0),13).Font=Enum.Font.BuilderSansBold
    local value=text(row,"OFF",UDim2.new(1,-114,0,0),UDim2.fromOffset(46,44),11) value.TextXAlignment=Enum.TextXAlignment.Right value.Visible=false
    local toggle=button(row,"",UDim2.new(1,-62,.5,-14),UDim2.fromOffset(48,28)) toggle.Name="AutoClaimYamatoToggle" round(toggle,14)
    local thumb=make("Frame",toggle,{Position=UDim2.fromOffset(3,3),Size=UDim2.fromOffset(16,16),BackgroundColor3=C.panel,BorderSizePixel=0}) round(thumb,10)
    manager.ui.yamatoToggle=toggle manager.ui.yamatoState=value manager.ui.yamatoThumb=thumb
    toggle.Activated:Connect(function() manager.autoYamato=not manager.autoYamato manager.refreshYamato() remember() end)
end
manager.ui.yamatoStatus=text(panelRow(automationPane,56),"Off.",UDim2.fromOffset(10,0),UDim2.new(1,-20,1,0),12)
panelLabel(automationPane,"Visits the sword when ready, then returns to your position.")

local gatewayPane=scrollPage("MiscGateway",miscRoot)
gatewayPane.Position=UDim2.fromOffset(0,44) gatewayPane.Size=UDim2.new(1,0,1,-44)
panelLabel(gatewayPane,"GATEWAY")
manager.ui.gatewayStatus=text(panelRow(gatewayPane,58),"Watching for a gateway...",UDim2.fromOffset(10,0),UDim2.new(1,-20,1,0),12)
do
    local row=panelRow(gatewayPane,44)
    text(row,"Gateway",UDim2.fromOffset(10,0),UDim2.new(1,-175,1,0),13)
    manager.ui.gatewaySelector=button(row,"Any",UDim2.new(1,-164,0,6),UDim2.fromOffset(156,32))
    manager.ui.gatewaySelector.Name="GatewaySelector"
    manager.ui.gatewaySelector.Activated:Connect(function() manager.chooseGateway() end)
end
do
    local row=panelRow(gatewayPane,44)
    text(row,"Auto Join Gateway",UDim2.fromOffset(10,0),UDim2.new(1,-125,1,0),13)
    manager.ui.gatewayToggle=button(row,"",UDim2.new(1,-62,.5,-14),UDim2.fromOffset(48,28))
    manager.ui.gatewayToggle.Name="AutoJoinGatewayToggle"
    manager.ui.gatewayThumb=make("Frame",manager.ui.gatewayToggle,{Position=UDim2.fromOffset(3,3),Size=UDim2.fromOffset(16,16),BackgroundColor3=C.panel,BorderSizePixel=0}) round(manager.ui.gatewayThumb,10)
    manager.ui.gatewayToggle.Activated:Connect(function() manager.autoGateway=not manager.autoGateway manager.refreshGateway() remember() end)
end
do
    local row=panelRow(gatewayPane,44)
    text(row,"Min Infinite floor (0 = off)",UDim2.fromOffset(10,0),UDim2.new(1,-175,1,0),13)
    local box=field(row,"GatewayMinFloor","0",UDim2.new(1,-164,0,6),UDim2.fromOffset(156,32))
    manager.gatewayMinFloor=0
    function manager.setGatewayMinFloor(value)
        local n=tonumber(value)
        if n and n>=0 and n<=1000000 and n%1==0 then manager.gatewayMinFloor=n end
        box.Text=tostring(manager.gatewayMinFloor)
    end
    function manager.gatewayFloorReady()
        local minimum=manager.gatewayMinFloor
        if minimum==0 then return true end
        local best=0
        for _,run in pairs(manager.towerRuns or {}) do
            if run.running and not run.paused and type(run.floor)=="number" then
                best=math.max(best,run.floor)
            end
        end
        if best>=minimum then return true end
        return false,"Waiting for tower floor "..minimum.." | "..(best>0 and "Current: "..best or "No active tower")
    end
    box.FocusLost:Connect(function()
        manager.setGatewayMinFloor(box.Text)
        manager.refreshGateway()
        remember()
    end)
end
actions(gatewayPane,{{"JOIN NOW",function() manager.joinGateway() end}})
panelLabel(weatherPane,"WEATHER ALERTS")
do
    local row=panelRow(weatherPane,44)
    text(row,"Weather to notify",UDim2.fromOffset(10,0),UDim2.new(1,-175,1,0),13)
    manager.ui.weatherSelector=button(row,"None",UDim2.new(1,-164,0,6),UDim2.fromOffset(156,32))
    manager.ui.weatherSelector.Name="WeatherSelector"
    manager.ui.weatherSelector.Activated:Connect(function() manager.chooseWeather() end)
end
manager.ui.weatherStatus=text(panelRow(weatherPane,40),"Select weather names to notify when they begin.",UDim2.fromOffset(10,0),UDim2.new(1,-20,1,0),12)
panelLabel(gatewayPane,"GATEWAY WEBHOOK")
do
    local row=panelRow(gatewayPane,44)
    manager.ui.gatewayWebhook=field(row,"GatewayWebhook","",UDim2.fromOffset(8,6),UDim2.new(1,-16,0,32))
    manager.ui.gatewayWebhook.PlaceholderText="Discord webhook URL (optional)"
    manager.ui.gatewayWebhook.FocusLost:Connect(function()
        manager.gatewayWebhook=manager.ui.gatewayWebhook.Text
        if manager.ui.weatherWebhook then manager.ui.weatherWebhook.Text=manager.gatewayWebhook end
        remember()
    end)
end
panelLabel(gatewayPane,"One alert per gateway/weather spawn. Uses @everyone. URL stays in your local profile.")

panelLabel(weatherPane,"WEATHER WEBHOOK")
do
    local row=panelRow(weatherPane,44)
    manager.ui.weatherWebhook=field(row,"WeatherWebhook","",UDim2.fromOffset(8,6),UDim2.new(1,-16,0,32))
    manager.ui.weatherWebhook.PlaceholderText="Discord webhook URL (shared with Gateway)"
    manager.ui.weatherWebhook.FocusLost:Connect(function()
        manager.gatewayWebhook=manager.ui.weatherWebhook.Text
        manager.ui.gatewayWebhook.Text=manager.gatewayWebhook
        if manager.ui.weatherWebhook then manager.ui.weatherWebhook.Text=manager.gatewayWebhook end
        remember()
    end)
end

local eggPane=scrollPage("EasterEggs",miscRoot)
eggPane.Position=UDim2.fromOffset(0,44) eggPane.Size=UDim2.new(1,0,1,-44)
panelLabel(eggPane,"EASTER EGGS")
manager.ui.eggEspButton=button(panelRow(eggPane,40),"Easter Egg ESP: OFF",UDim2.fromOffset(6,4),UDim2.new(1,-12,0,32))
manager.ui.eggEspButton.Name="EasterEggESPToggle"
manager.ui.eggEspButton.Activated:Connect(function() manager.toggleEggESP() end)
do
    local row=panelRow(eggPane,44)
    manager.ui.eggSelector=button(row,"Hidden Coins  v",UDim2.fromOffset(6,6),UDim2.new(1,-12,0,32))
    manager.ui.eggSelector.Name="EasterEggSelector"
    manager.ui.eggSelector.Activated:Connect(function() manager.openEggChoice() end)
end
manager.ui.eggStatus=text(panelRow(eggPane,76),"",UDim2.fromOffset(10,0),UDim2.new(1,-20,1,0),13)
manager.ui.eggNote=text(panelRow(eggPane,44),"",UDim2.fromOffset(10,0),UDim2.new(1,-20,1,0),12)
manager.ui.eggList=listHost(eggPane)

local bossPane=scrollPage("AutoBoss")
do
    local row=make("Frame",bossPane,{Name="BossSubNavigation",Size=UDim2.new(1,-4,0,34),BackgroundTransparency=1}) row.LayoutOrder=5
    manager.ui.bossKindButtons={}
    for i,spec in ipairs({{"Bosses","Main Boss"},{"Mini Bosses","Mini Boss"},{"Event","Event Boss"}}) do
        local kind,label=spec[1],spec[2]
        local b=button(row,label,UDim2.new((i-1)/3,(i-1)*2,0,0),UDim2.new(1/3,-2,1,0))
        b.Name="BossKindTab_"..kind manager.ui.bossKindButtons[kind]=b
        b.Activated:Connect(function()
            manager.bossView=manager.bossViews[kind]
            bossPane.CanvasPosition=Vector2.new(0,0)
            if manager.applyBossTab then manager.applyBossTab() end
            refreshBoss()
        end)
    end
end
do
    local picks={regular=0,christmas=0}
    manager.bossPresets=picks
    local labels={[0]="Keep current","Preset 1","Preset 2"}
    local controls={}
    local pending,ready
    local pendingAt,pendingId,nextRequest=0,0,0
    local pendingThread
    local retry={}
    local function set(key,value)
        picks[key]=(value==1 or value==2) and value or 0
        controls[key].Text=labels[picks[key]]
        retry[key]=nil
        ready=nil
    end
    for _,spec in ipairs({{"regular","Main & Mini preset",25},{"christmas","Christmas preset",135}}) do
        local key,label=spec[1],spec[2]
        local row=panelRow(bossPane,44) row.LayoutOrder=spec[3]
        text(row,label,UDim2.fromOffset(10,0),UDim2.new(1,-166,1,0),13)
        local b=button(row,labels[0],UDim2.new(1,-154,0,6),UDim2.fromOffset(144,32))
        controls[key]=b b.Name="BossPreset_"..key dropdownChevron(b)
        b.Activated:Connect(function()
            local choices={}
            for i=0,2 do choices[i+1]={Id=tostring(i),Label=labels[i]} end
            manager.openChoice(label,choices,tostring(picks[key]),function(value)
                set(key,tonumber(value)) remember()
            end,b,"BossPreset_"..key.."_")
        end)
    end
    manager.importBossPresets=function(raw)
        for key in pairs(controls) do set(key,type(raw)=="table" and raw[key]) end
    end
    manager.prepareBossPreset=function(key)
        local slot=picks[key]
        local now=os.clock()
        if pending then
            if now-(pendingAt or now)<12 then return false,"Waiting for preset confirmation..." end
            -- A lost invoke reply must not freeze every boss scheduler forever.
            pending=nil pendingId=0 ready=nil retry[key]=now+3
            if pendingThread and type(task.cancel)=="function" then pcall(task.cancel,pendingThread) end
            pendingThread=nil
            return false,"Preset load timed out. Retrying..."
        end
        if slot==0 then ready=nil return true end
        if ready and ready.key==key and ready.slot==slot and now<ready.untilTime then
            ready=nil return true
        end
        if now<(retry[key] or 0) then
            return false,labels[slot].." failed. Check saved Bosses preset. Retry in "..math.ceil(retry[key]-now).."s"
        end
        ready=nil pending=true pendingAt=now
        nextRequest=nextRequest+1
        local requestId=nextRequest
        pendingId=requestId
        pendingThread=task.spawn(function()
            local ok,loaded=pcall(function()
                return RS:FindFirstChild("TeamPresetAction"):InvokeServer("loadPreset",2,slot)
            end)
            if pendingId~=requestId then return end
            pending=nil pendingId=0 pendingThread=nil
            if not gui.Parent or picks[key]~=slot then return end
            if ok and loaded then
                ready={key=key,slot=slot,untilTime=os.clock()+3}
            else
                retry[key]=os.clock()+10
            end
        end)
        return false,"Loading Bosses / "..labels[slot].."..."
    end
    gui.Destroying:Connect(function()
        pending=nil pendingId=0
        if pendingThread and type(task.cancel)=="function" then pcall(task.cancel,pendingThread) end
        pendingThread=nil
    end)
end
manager.ui.bossStatus=text(panelRow(bossPane,40),"Stopped.",UDim2.fromOffset(10,0),UDim2.new(1,-20,1,0),12)
manager.ui.bossStatus.TextWrapped=true
manager.ui.bossToggles={} manager.ui.bossToggleStates={} manager.ui.bossToggleThumbs={}
do
    local display=panelRow(bossPane,38) display.LayoutOrder=1 display.Name="BossDisplay"
    local fight=panelRow(bossPane,40) fight.LayoutOrder=3 fight.Name="BossAutoFight"
    panelLabel(bossPane,"Auto Fight").LayoutOrder=2
    local specs={
        {"Hide Sync UI","HideBossSyncUIToggle","hide",display,0,2},
        {"Hide Battle UI","HideBattleUIToggle","battle",display,1,2},
        {"Main","AutoBossToggle_Main","main",fight,0,3},
        {"Mini","AutoBossToggle_Mini","mini",fight,1,3},
        {"Event (Silent Night)","AutoBossToggle_Event","event",fight,2,3},
    }
    for _,spec in ipairs(specs) do
        local label,key,kind,host,col,count=table.unpack(spec)
        local row=make("Frame",host,{Name="BossSetting_"..kind,BackgroundTransparency=1,Position=UDim2.fromScale(col/count,0),Size=UDim2.fromScale(1/count,1)})
        local labelText=text(row,label,UDim2.fromOffset(10,0),UDim2.new(1,-62,1,0),13) labelText.Font=Enum.Font.BuilderSansBold
        labelText.TextWrapped=true
        local value=text(row,"OFF",UDim2.new(1,-114,0,0),UDim2.fromOffset(46,44),11)
        value.TextXAlignment=Enum.TextXAlignment.Right value.Visible=false
        local toggle=button(row,"",UDim2.new(1,-50,.5,-11),UDim2.fromOffset(42,22))
        toggle.Name=key round(toggle,14)
        local thumb=make("Frame",toggle,{Name="ToggleThumb",Position=UDim2.fromOffset(3,3),Size=UDim2.fromOffset(16,16),BackgroundColor3=C.panel,BorderSizePixel=0}) round(thumb,10)
        if kind=="battle" then
            manager.ui.hideBattleUI=toggle manager.ui.hideBattleState=value manager.ui.hideBattleThumb=thumb
            toggle.Activated:Connect(function() manager.hideBattleUI=not manager.hideBattleUI manager.refreshBattleVisibility() remember() end)
        elseif kind=="hide" then
            manager.ui.hideBossSyncUI=toggle manager.ui.hideBossSyncState=value manager.ui.hideBossSyncThumb=thumb
            toggle.Activated:Connect(function() manager.hideBossSyncUI=not manager.hideBossSyncUI manager.refreshBossSyncVisibility() remember() end)
        else
            local group=kind=="main" and "Bosses" or (kind=="mini" and "Mini Bosses" or "Event")
            manager.ui.bossToggles[group]=toggle manager.ui.bossToggleStates[group]=value manager.ui.bossToggleThumbs[group]=thumb
            toggle.Activated:Connect(function()
                if group=="Event" then
                    manager.silent.boss=not manager.silent.boss
                    if manager.refreshSilent then manager.refreshSilent() end
                    remember() refreshBoss() return
                end
                if manager.bossKindsEnabled[group] then manager.stopBoss(group) else manager.startBoss(group) end
                remember() refreshBoss()
            end)
        end
    end
end
manager.bossViews={Bosses={kind="Bosses",map="All maps"},["Mini Bosses"]={kind="Mini Bosses",map="All maps"},Event={kind="Event",map="Event"}}
manager.bossView=manager.bossViews.Bosses
manager.bossKindsEnabled={Bosses=false,["Mini Bosses"]=false,Event=false}
manager.ui.bossRows={}
manager.bossViewChoices=function()
    local choices={}
    for _,item in ipairs(manager.bossCatalog) do
        if item.Kind==manager.bossView.kind and (manager.bossView.map=="All maps" or item.Map==manager.bossView.map) then
            choices[#choices+1]={Id=item.Name,Label=item.Name.." / "..item.Map}
        end
    end
    return choices
end


do
    local choices={{Id="All maps",Label="All maps"},{Id="Namek",Label="Namek"},{Id="Forbidden Valley",Label="Forbidden Valley"},{Id="Cloud Town",Label="Cloud Town"},{Id="Hueco Mundo",Label="Hueco Mundo"},{Id="Shibuya",Label="Shibuya"},{Id="Liberio",Label="Liberio"}}
    local row=panelRow(bossPane,44)
    text(row,"Map",UDim2.fromOffset(10,0),UDim2.new(1,-178,1,0),13).Font=Enum.Font.BuilderSansBold
    local choose=button(row,"All maps",UDim2.new(1,-154,.5,-14),UDim2.fromOffset(144,28))
    choose.Name="BossMapSelector" manager.ui.BossMapSelector=choose
    choose.Activated:Connect(function()
        manager.openChoice("Map",choices,manager.bossView.map,function(value) manager.bossView.map=value refreshBoss() end,choose,"BossMapSelectorOption_")
    end)
end

do
    local row=panelRow(bossPane,44)
    text(row,"Bosses",UDim2.fromOffset(10,0),UDim2.new(1,-178,1,0),13).Font=Enum.Font.BuilderSansBold
    local choose=button(row,"Select bosses  v",UDim2.new(1,-154,.5,-14),UDim2.fromOffset(144,28))
    choose.Name="BossTargetsSelector" manager.ui.bossTargets=choose
    choose.Activated:Connect(function()
        manager.openChoice("Targets",manager.bossViewChoices(),function()
            local picked={} for name,item in pairs(boss.config) do if item.enabled then picked[name]=true end end return picked
        end,function(values)
            local picked={} for _,name in ipairs(values) do picked[name]=true end
            for _,choice in ipairs(manager.bossViewChoices()) do manager.editBoss(choice.Id,picked[choice.Id]==true,nil) end
        end,choose,"BossTargetOption_",true)
    end)
end
manager.ui.bossDifficultyHeading=panelLabel(bossPane,"Difficulty & cooldowns")
for _,item in ipairs(manager.bossCatalog) do
    local name=item.Name
    local row=panelRow(bossPane,58) row.Name="BossOptions_"..name
    text(row,name,UDim2.fromOffset(10,4),UDim2.new(1,-190,0,30),13).Font=Enum.Font.BuilderSansBold
    local timer=text(row,"Not synced",UDim2.fromOffset(10,30),UDim2.new(1,-190,0,20),12)
    local choose=button(row,"Difficulties",UDim2.new(1,-154,.5,-14),UDim2.fromOffset(144,28))
    choose.Name="BossDifficulty_"..name choose.TextTruncate=Enum.TextTruncate.AtEnd
    choose.Activated:Connect(function()
        manager.openChoice(name.." / difficulties",manager.bossDifficulties,function()
            local picked={} for _,id in ipairs(boss.config[name].difficulties) do picked[id]=true end return picked
        end,function(values) manager.editBoss(name,nil,values) end,choose,"DifficultyOption_",true)
    end)
    manager.ui.bossRows[name]={frame=row,timer=timer,choose=choose,kind=item.Kind,map=item.Map}
end
manager.ui.bossEmpty=text(panelRow(bossPane,36),"Select targets above. Only selected difficulties are fought.",UDim2.fromOffset(10,0),UDim2.new(1,-20,1,0),12)

manager.ui.BossMapSelector.Parent.LayoutOrder=10
manager.ui.bossTargets.Parent.LayoutOrder=20
manager.ui.bossStatus.Parent.LayoutOrder=40
manager.ui.bossDifficultyHeading.LayoutOrder=50
for index,item in ipairs(manager.bossCatalog) do manager.ui.bossRows[item.Name].frame.LayoutOrder=60+index end
manager.ui.bossEmpty.Parent.LayoutOrder=100


local state, tabButtons = {}, {}


local compact = false
local busy, cancelled, alive = false, false, true
for index, core in ipairs(data.CORES) do
    state[index] = {enabled = false, paths = {}}
    for p, branch in ipairs(core.Paths) do
        state[index].paths[p] = {enabled = false, level = math.min(1, #branch.Values)}
    end
end

local newBossController=(function()
-- Only explicitly selected difficulties are scheduled; confirmed losses retry the same tier.
return function(io)
    local app={running=false,active=nil,external=nil,cursor=1,cooldowns={},tierCooldowns={},retryAt={},resultGrace={},progress={},lastResult={},wins=0,losses=0,status="Stopped.",priority=nil,slotBlockedAt=nil}
    app.names=io.names or {"Galactic Tyrant","War Sovereign","Lightning God","Illusion King"}
    app.difficulties=io.difficulties or {
        {Id="Easy",Label="Sealed (Easy)"},{Id="Normal",Label="Gold (Normal)"},
        {Id="Hard",Label="Prismatic (Hard)"},{Id="Extreme",Label="Stellar (Extreme)"},
        {Id="Nightmare",Label="Paragon (Nightmare)"},{Id="Death",Label="Zenith (Death)"},
    }
    local rank,aliases={},{}
    for index,item in ipairs(app.difficulties) do
        rank[item.Id]=index aliases[item.Id]=item.Id
        local alias=type(item.Label)=="string" and item.Label:match("^(.-)%s*%(")
        if alias then aliases[(alias:gsub("%s+$",""))]=item.Id end
    end
    local defaults={"Extreme","Normal","Normal","Easy"}
    app.config={}
    local function finite(n) return type(n)=="number" and n==n and math.abs(n)<math.huge end
    local function validDifficulty(value) return type(value)=="string" and rank[value]~=nil end
    local function clean(raw,fallback)
        local picked={}
        if type(raw)=="string" and validDifficulty(raw) then picked[raw]=true
        elseif type(raw)=="table" then
            for key,value in pairs(raw) do
                local id=type(key)=="number" and value or (value==true and key or nil)
                if validDifficulty(id) then picked[id]=true end
            end
        elseif fallback then picked[fallback]=true end
        local out={}
        for _,item in ipairs(app.difficulties) do if picked[item.Id] then out[#out+1]=item.Id end end
        return out
    end
    for i,name in ipairs(app.names) do
        local default=validDifficulty(defaults[i]) and defaults[i] or app.difficulties[1].Id
        app.config[name]={enabled=false,difficulties={default},difficulty=default}
        app.progress[name]=1
    end
    function app:nextDifficulty(name,readyOnly)
        local item=self.config[name]
        if not item or #item.difficulties==0 then return nil end
        local first=math.min(self.progress[name] or 1,#item.difficulties)
        if not readyOnly then return item.difficulties[first] end
        for offset=0,#item.difficulties-1 do
            local diff=item.difficulties[(first+offset-1)%#item.difficulties+1]
            local cd=self:remaining(name,diff)
            if not cd or cd<=0 then return diff end
        end
    end
    function app:exportConfig()
        local out={}
        for _,name in ipairs(self.names) do
            local item=self.config[name] local selected={}
            for i,id in ipairs(item.difficulties) do selected[i]=id end
            out[name]={enabled=item.enabled,difficulties=selected,difficulty=item.difficulty}
        end
        return out
    end
    function app:importConfig(raw)
        if self.running or self.active then return false end
        for _,name in ipairs(self.names) do
            local item=type(raw)=="table" and raw[name]
            item=type(item)=="table" and item or {}
            local previous=self.config[name]
            local selected=clean(item.difficulties or item.difficulty,previous.difficulty)
            self.config[name]={enabled=item.enabled==true,difficulties=selected,difficulty=selected[1]}
            self.progress[name]=1
        end
        self.retryAt={} self.resultGrace={} self.lastResult={} self.priority=nil
        return true
    end
    function app:setConfig(name,enabled,difficulties)
        if self.running or self.active then self.status="Stop Auto Boss and finish the battle first." return false end
        if not self.config[name] or (type(difficulties)~="table" and not validDifficulty(difficulties)) then
            self.status="Choose valid difficulties." return false
        end
        local selected=clean(difficulties)
        self.progress[name]=1 self.retryAt[name]=nil self.resultGrace[name]=nil
        if self.priority==name then self.priority=nil end
        self.config[name]={enabled=enabled==true,difficulties=selected,difficulty=selected[1]}
        if #selected==0 then self.status="Choose at least one difficulty for this target." end
        return true
    end
    function app:remaining(name,difficulty)
        difficulty=difficulty or self:nextDifficulty(name)
        local general=self.cooldowns[name]
        local specific=self.tierCooldowns[name] and self.tierCooldowns[name][difficulty]
        if general==nil and specific==nil then return nil end
        return math.max(0,(general or 0)-io.clock(),(specific or 0)-io.clock())
    end
    function app:hasKnownCooldown(name)
        return self.cooldowns[name]~=nil or self.tierCooldowns[name]~=nil
    end
    function app:onCooldown(name,seconds,difficulty,bossOnly)
        if not self.config[name] or not finite(seconds) or seconds<0 then return end
        local now=io.clock()
        if self.external and self.external.name==name and not validDifficulty(difficulty) then bossOnly=true end
        if not bossOnly and not validDifficulty(difficulty) then
            local pending=self.active
            local recent=self.lastResult[name]
            if pending and pending.name==name and pending.phase~="syncing" then difficulty=pending.difficulty
            elseif recent and now-recent.at<=5 then difficulty=recent.difficulty
            else difficulty=nil end
        end
        if not bossOnly and validDifficulty(difficulty) then
            self.tierCooldowns[name]=self.tierCooldowns[name] or {}
            self.tierCooldowns[name][difficulty]=now+seconds
        else
            -- Unattributed events / existing NPC billboards remain boss-wide guards.
            self.cooldowns[name]=now+seconds
        end
    end
    function app:start()
        local any=false
        for name,item in pairs(self.config) do if item.enabled and #item.difficulties>0 and (not io.enabled or io.enabled(name)) then any=true break end end
        if not any then self.status="Select a target and at least one difficulty first." return false end
        local now=io.clock()
        if self.external and now-(self.external.lastSeen or 0)>=180 then self.external=nil end
        self.running=true
        self.status=self.active and "Waiting for the current battle." or "Checking selected difficulties."
        return true
    end
    function app:canStartNow()
        return not self.active and not self.external
    end
    function app:stop()
        self.running=false
        self.external=nil
        if self.active and self.active.phase~="fighting" then self.active=nil end
        self.status=self.active and "Stopped. Waiting for the current battle to end." or "Stopped."
    end
    function app:recoverTransient()
        local now=io.clock()
        if self.external and now-(self.external.lastSeen or 0)>=180 then self.external=nil end
        local active=self.active
        if active and active.phase=="fighting" and now-(active.lastSeen or active.at)>=180 then
            self.active=nil self.retryAt[active.name]=now+5
            self.status="No battle updates. Retrying."
        end
    end
    function app:onBattle(packet)
        if type(packet)~="table" or type(packet.Phase)~="string" then return end
        local name=packet.NPCName
        if not name and type(packet.EnemyTeam)=="table" and type(packet.EnemyTeam[1])=="table" then name=packet.EnemyTeam[1].BaseName end
        local phase=packet.Phase
        local pending=self.active
        local incomingDifficulty=aliases[packet.Difficulty] or packet.Difficulty
        local matches=pending and name==pending.name and (packet.Difficulty==nil or incomingDifficulty==pending.difficulty)
        if phase=="error" then
            if self.external and (name==nil or self.external.name==name) then self.external=nil end
            if pending and (pending.phase=="starting" or pending.phase=="fighting") and (matches or name==nil) then
                self.retryAt[pending.name]=io.clock()+15 self.resultGrace[pending.name]=nil
                self.status="Battle rejected: "..tostring(packet.Message or "check the game panel")
                self.active=nil
            end
            return
        end
        if not matches or pending.phase=="syncing" then
            if phase=="ended" or phase=="error" then
                if self.external and self.external.name==name then self.external=nil end
            elseif type(name)=="string" then self.external={name=name,lastSeen=io.clock()} end
            return
        end
        if phase=="ended" then
            self.active=nil
            self.lastResult[name]={difficulty=pending.difficulty,at=io.clock()}
            if packet.Winner=="player" then
                self.wins=self.wins+1
                local selected=self.config[name].difficulties
                for index,id in ipairs(selected) do
                    if id==pending.difficulty then self.progress[name]=index%#selected+1 break end
                end
                self.priority=nil
                self.status="Won "..name.." / "..pending.difficulty..". Selected tiers only."
                self.retryAt[name]=io.clock()+1 self.resultGrace[name]=io.clock()+1
            elseif type(packet.Winner)=="string" and packet.Winner~="" then
                self.losses=self.losses+1 self.priority=name
                for index,id in ipairs(self.config[name].difficulties) do
                    if id==pending.difficulty then self.progress[name]=index break end
                end
                self.retryAt[name]=io.clock()+2 self.resultGrace[name]=io.clock()+2
                self.status="Lost "..name.." / "..pending.difficulty..". Retry queued."
            else
                self.retryAt[name]=io.clock()+5 self.resultGrace[name]=io.clock()+5
                self.status="Result missing for "..name..". Retrying."
            end
        else
            pending.phase="fighting" pending.lastSeen=io.clock()
            self.status="Fighting "..name.." / "..pending.difficulty
        end
    end
    function app:tick()
        if not self.running then return end
        self:recoverTransient()
        local now=io.clock()
        if self.external then
            self.status="Waiting for the manual battle to end." return
        end
        local active=self.active
        if active then
            if active.phase=="syncing" and io.enabled and not io.enabled(active.name) then self.active=nil return end
            if active.phase=="syncing" and now>=active.at+1 then
                local cd=self:remaining(active.name,active.difficulty)
                if cd and cd>0 then self.active=nil self.status="Cooldown: "..active.name.." / "..active.difficulty return end
                if io.slotAvailable and io.slotAvailable()==false then
                    self.slotBlockedAt=self.slotBlockedAt or now
                    -- A stale slot read must not block forever; let the server arbitrate.
                    if now-self.slotBlockedAt<20 then self.status="Waiting for a battle slot" return end
                else
                    self.slotBlockedAt=nil
                end
                if io.prepare then
                    local prepared,msg=io.prepare("regular")
                    if not prepared then
                        self.status=msg
                        if msg:find("failed",1,true) or msg:find("timed out",1,true) then self.active=nil self.retryAt[active.name]=now+3 end
                        return
                    end
                end
                active.phase="starting" active.at=now active.lastSeen=now
                self.status="Starting "..active.name.." / "..active.difficulty
                local ok,err=pcall(io.start,active.name,active.difficulty)
                if not ok then
                    self.active=nil self.retryAt[active.name]=now+10
                    self.status="Start request uncertain: "..tostring(err).." Retrying."
                else
                    self.slotBlockedAt=nil
                end
            elseif active.phase=="starting" and now>=active.at+15 then
                self.active=nil self.retryAt[active.name]=now+5
                self.status="No start response. Retrying."
            end
            return
        end
        local function available(name)
            return self.config[name].enabled and (not io.enabled or io.enabled(name)) and self:nextDifficulty(name,true)~=nil and now>=(self.retryAt[name] or 0)
        end
        local pick
        local hasMain=false
        for _,name in ipairs(self.names) do if io.primary(name) and available(name) then hasMain=true break end end
        if self.priority and (not hasMain or io.primary(self.priority)) and self.config[self.priority].enabled and (not io.enabled or io.enabled(self.priority)) then
            local cd=self:remaining(self.priority)
            if (not cd or cd<=0) and now<(self.resultGrace[self.priority] or 0) then
                self.status="Preparing "..self.priority.." / "..self:nextDifficulty(self.priority)
                return
            end
            if available(self.priority) then pick=self.priority end
        end
        if not pick then
            for offset=0,#self.names-1 do
                local index=(self.cursor+offset-1)%#self.names+1
                if (not hasMain or io.primary(self.names[index])) and available(self.names[index]) then pick=self.names[index] self.cursor=index%#self.names+1 break end
            end
        end
        if not pick then self.status="Waiting for cooldowns." return end
        self.active={name=pick,difficulty=self:nextDifficulty(pick,true),phase="syncing",at=now}
        self.status="Syncing "..pick.." / "..self.active.difficulty
        local ok,err=pcall(io.sync,pick)
        if not ok then self.active=nil self.retryAt[pick]=now+5 self.status="Sync failed: "..tostring(err).." Retrying." end
    end
    return app
end

end)()
do
    local ports={}
    local signalConnections={}
    for _,key in ipairs({"FightUISync","StartBattle","NPCCooldown","BattleUpdate"}) do
        local remoteEvent=RS:FindFirstChild(key)
        if remoteEvent and remoteEvent:IsA("RemoteEvent") then ports[key]=remoteEvent end
    end
    manager.bossAvailable=ports.FightUISync and ports.StartBattle and ports.NPCCooldown and ports.BattleUpdate
    manager.bossAvailable=ports.FightUISync and ports.StartBattle and ports.NPCCooldown and ports.BattleUpdate
    local names,kinds={},{} for _,item in ipairs(manager.bossCatalog) do names[#names+1]=item.Name kinds[item.Name]=item.Kind end
    local function slotAvailable()
        local update=RS:FindFirstChild("BattleUpdate")
        local state=update and update:FindFirstChild("State")
        if not state or not state:IsA("StringValue") then return nil end
        local ok,decoded=pcall(function() return HttpService:JSONDecode(state.Value) end)
        if not ok or type(decoded)~="table" then return nil end
        local modes=decoded.Modes or decoded.Battles or decoded
        if type(modes)~="table" then return nil end
        local used=0
        for _,mode in pairs(modes) do if type(mode)=="string" and mode~="" then used=used+1 end end
        return used<(player:GetAttribute("ExtraBattleSlot") and 4 or 3)
    end
    boss=newBossController({clock=os.clock,prepare=manager.prepareBossPreset,difficulties=manager.bossDifficulties,names=names,
        enabled=function(name) return manager.bossKindsEnabled[kinds[name]]==true and not manager.bossTargetBlockReason(name) end,
        primary=function(name) return kinds[name]=="Bosses" end,
        sync=function(name) assert(ports.FightUISync,"FightUISync unavailable"):FireServer(name) end,
        start=function(name,difficulty) assert(ports.StartBattle,"StartBattle unavailable"):FireServer(name,true,difficulty) end,
        slotAvailable=slotAvailable})
    local generation=0
    local schedulerBusy=false
    local bossSessionRunning=false
    refreshBoss=function()
        if not alive then return end
        if manager.applyBossTab and manager.ui.lastBossView~=manager.bossView then manager.applyBossTab() end
        local function paint(group,on)
            local toggle=manager.ui.bossToggles[group]
            if not toggle then return end
            local state=manager.ui.bossToggleStates[group]
            local thumb=manager.ui.bossToggleThumbs[group]
            toggle:SetAttribute("ToggleState",on)
            toggle.BackgroundColor3=on and C.accent or C.line
            if thumb then thumb.Position=UDim2.fromOffset(on and 23 or 3,3) thumb.BackgroundColor3=C.panel end
            if state then state.Text=on and "ON" or "OFF" state.TextColor3=on and C.accent or C.muted end
        end
        paint("Bosses",manager.bossKindsEnabled.Bosses==true)
        paint("Mini Bosses",manager.bossKindsEnabled["Mini Bosses"]==true)
        paint("Event",manager.silent and manager.silent.boss==true)
        if manager.refreshBossSyncVisibility then manager.refreshBossSyncVisibility() end
        if manager.refreshBattleVisibility then manager.refreshBattleVisibility() end
        if not busy then
            badge.Text=bossSessionRunning and "AUTO BOSS" or "READY"
            badge.TextColor3=bossSessionRunning and C.gold or C.green
        end
        if not bossPane.Visible or not window.Visible then return end
        manager.ui.bossStatus.Text=(manager.bossAvailable and boss.status or "Boss remotes unavailable.")..("  |  %d wins / %d retries"):format(boss.wins,boss.losses)
        for kind,b in pairs(manager.ui.bossKindButtons) do
            local selected=kind==manager.bossView.kind
            b.BackgroundColor3=selected and C.selected or C.field b.TextColor3=selected and C.selectedText or C.text
        end
        manager.ui.BossMapSelector.Text=manager.bossView.map..""
        local selectedCount,visibleCount=0,0
        for name,row in pairs(manager.ui.bossRows) do
            local config=boss.config[name]
            local inView=row.kind==manager.bossView.kind and (manager.bossView.map=="All maps" or row.map==manager.bossView.map)
            if config.enabled and inView then selectedCount=selectedCount+1 end
            row.frame.Visible=config.enabled and inView
            if row.frame.Visible then visibleCount=visibleCount+1 end
            local labels={}
            for _,id in ipairs(config.difficulties) do
                for _,choice in ipairs(manager.bossDifficulties) do if choice.Id==id then labels[#labels+1]=choice.Label break end end
            end
            row.choose.Text=(#config.difficulties>2 and (#config.difficulties.." selected") or #config.difficulties>0 and table.concat(config.difficulties,", ") or "None")..""
            local nextDiff=boss:nextDifficulty(name,true) or boss:nextDifficulty(name)
            local remaining=nextDiff and boss:remaining(name,nextDiff)
            local description=remaining==nil and "Not synced" or remaining>0 and ("Cooldown: "..math.ceil(remaining).."s") or "Ready"
            if boss.active and boss.active.name==name then description=({syncing="Syncing",starting="Starting",fighting="In battle"})[boss.active.phase] or "Waiting" end
            row.timer.Text=manager.bossTargetBlockReason(name) or description..(nextDiff and (" / "..nextDiff) or "")
            row.timer.TextColor3=remaining and remaining>0 and C.gold or C.muted
        end
        manager.ui.bossTargets.Text=selectedCount.." selected  v"
        manager.ui.bossEmpty.Parent.Visible=visibleCount==0 and manager.bossView.kind~="Event"
        manager.ui.bossDifficultyHeading.Visible=visibleCount>0
    end
    function manager.editBoss(name,enabled,difficulties)
        local config=boss.config[name]
        if enabled==nil then enabled=config.enabled end
        if difficulties==nil then difficulties=config.difficulties end
        boss:setConfig(name,enabled,difficulties)
        refreshBoss() remember()
    end
    function manager.seedBossCooldowns()
        -- Native BattleUI renders NPCCooldown as <seconds>s above each NPC.
        -- Read an existing countdown after attaching; its absence is unknown.
        for _,name in ipairs(boss.names) do
            local npc=workspace:FindFirstChild((name:gsub(" ","")).."NPC",true)
            local head=npc and npc:FindFirstChild("Head")
            local timer=head and head:FindFirstChild("CooldownTimer")
            local label=timer and timer:FindFirstChild("TextLabel")
            if label and label:IsA("TextLabel") then
                local seconds=tonumber(label.Text:match("^%s*(%d+)%s*s%s*$"))
                if seconds and seconds>0 and not boss:hasKnownCooldown(name) then boss:onCooldown(name,seconds,nil,true) end
            end
        end
    end
    function manager.startBoss(kind)
        kind=kind or manager.bossView.kind
        if not manager.bossAvailable then refreshBoss() return end
        if type(task.delay)~="function" then boss.status="Task scheduling unavailable." refreshBoss() return end
        local selected=false
        for _,item in ipairs(manager.bossCatalog) do
            local config=boss.config[item.Name]
            if item.Kind==kind and config.enabled and #config.difficulties>0 then selected=true break end
        end
        if not selected then boss.status="Select a target and at least one difficulty in this tab first." refreshBoss() return end
        manager.seedBossCooldowns()
        manager.bossKindsEnabled[kind]=true
        remember()
        if not boss:start() then manager.bossKindsEnabled[kind]=false refreshBoss() return end
        bossSessionRunning=true
        if manager.schedulerStep then manager.schedulerStep() end
        refreshBoss()

    end
    function manager.stopBoss(kind)
        if kind=="Event" or kind==nil then
            if manager.silent then manager.silent.boss=false end
            if manager.refreshSilent then manager.refreshSilent() end
        end
        if kind=="Event" then remember() refreshBoss() return end
        if kind then manager.bossKindsEnabled[kind]=false
        else manager.bossKindsEnabled.Bosses=false manager.bossKindsEnabled["Mini Bosses"]=false end
        if not manager.bossKindsEnabled.Bosses and not manager.bossKindsEnabled["Mini Bosses"] then generation=generation+1 boss:stop() bossSessionRunning=false end
        remember()
        refreshBoss()
    end
    if ports.NPCCooldown then
        signalConnections[#signalConnections+1]=ports.NPCCooldown.OnClientEvent:Connect(function(name,seconds,difficulty)
            if not alive then return end
            if manager.eventCooldown and manager.eventCooldown(name,seconds) then return end
            boss:onCooldown(name,seconds,difficulty) pcall(refreshBoss)
        end)
    end
    if ports.BattleUpdate then
        signalConnections[#signalConnections+1]=ports.BattleUpdate.OnClientEvent:Connect(function(packet)
            if not alive then return end
            if type(packet)=="table" then
                local first=type(packet.EnemyTeam)=="table" and packet.EnemyTeam[1]
                local detail=string.lower(tostring(packet.NPCName).." "..tostring(type(first)=="table" and first.BaseName).." "..tostring(packet.Message))
                if manager.eventPacket and manager.eventPacket(packet,detail) then return end
            end
            boss:onBattle(packet) pcall(refreshBoss)
        end)
    end
    manager.schedulerStep=function()
        if schedulerBusy or not alive then return end
        schedulerBusy=true
        local ok,err=pcall(function()
        boss:recoverTransient()
        if manager.silentPending and manager.silentPending() then
            manager.silentTick() refreshBoss() return
        end
        if not boss.active and not boss.external and not (manager.roamBusy and manager.roamBusy())
            and manager.eventTick and manager.eventTick(ports.StartBattle,slotAvailable) then refreshBoss() return end
        if boss.running and not (manager.roamBusy and manager.roamBusy()) then boss:tick() end
            refreshBoss()
        end)
        schedulerBusy=false
        if not ok then warn("[Zenith scheduler] ",err) end
    end
    local function sharedPulse()
        if not alive then return end
        manager.schedulerStep()
        if type(task.delay)=="function" then task.delay(.25,sharedPulse) end
    end
    manager.refreshBoss=refreshBoss
    if type(task.delay)=="function" then task.delay(.25,sharedPulse) end
    gui.Destroying:Connect(function()
        generation=generation+1 boss:stop()
        for _,connection in ipairs(signalConnections) do connection:Disconnect() end
    end)
end

do
    -- Shared occupancy indicator for manual and event battles.
    local update=RS:FindFirstChild("RoamingBossBattleUpdate")
    local seenAt=0
    manager.roamBusy=function()
        if not manager.manualRoam then return false end
        if os.clock()-seenAt>180 then manager.manualRoam=false return false end
        return true
    end
    if update then
        local connection=update.OnClientEvent:Connect(function(packet)
            if not alive or type(packet)~="table" then return end
            seenAt=os.clock()
            manager.manualRoam=packet.Phase~="ended" and packet.Phase~="error"
            if not manager.manualRoam then seenAt=0 end
        end)
        gui.Destroying:Connect(function() connection:Disconnect() end)
    end
end

do
    local extra="Between Christmas Bosses"
    local names={"Father Christmas","Scourge of Christmas",extra}
    local discovered={}
    local registry={}
    task.spawn(function()
        local ok,data=pcall(function() return require(RS:FindFirstChild("ChristmasBossData")) end)
        if ok and type(data)=="table" and type(data.BOSSES)=="table" then registry=data.BOSSES end
    end)
    local function extraBoss(folder)
        if not folder or folder:FindFirstChild(names[1]) or folder:FindFirstChild(names[2]) then return end
        local candidate
        for _,obj in ipairs(folder:GetChildren()) do
            if obj:IsA("Model") and obj.Name~="" then
                if registry[obj.Name] then return obj.Name end
                if obj:FindFirstChildOfClass("Humanoid") or obj:FindFirstChild("HumanoidRootPart") then
                    if candidate then return end
                    candidate=obj.Name
                end
            end
        end
        return candidate
    end
    local enabled,buttons={},{}
    manager.xmasBoss=enabled
    local pending,retry=nil,{}
    panelLabel(bossPane,"Christmas World Bosses").LayoutOrder=134
    local status=text(panelRow(bossPane,48),"Off",UDim2.fromOffset(10,0),UDim2.new(1,-20,1,0),12)
    status.Parent.LayoutOrder=139
    manager.refreshXmas=function()
        for name,b in pairs(buttons) do
            b.Text=enabled[name] and "ON" or "OFF"
            b:SetAttribute("ToggleState",enabled[name]==true)
            b.BackgroundColor3=enabled[name] and C.selected or C.field
        end
    end
    for i,key in ipairs(names) do
        local name=key
        local row=panelRow(bossPane,44) row.LayoutOrder=135+i
        text(row,name==extra and "Between Christmas bosses" or name,UDim2.fromOffset(10,0),UDim2.new(1,-125,1,0),13)
        local b=button(row,"OFF",UDim2.new(1,-110,0,6),UDim2.fromOffset(100,32))
        b.Name="Remote"..name:gsub(" ","")
        buttons[name]=b
        b.Activated:Connect(function()
            enabled[name]=not enabled[name]
            manager.refreshXmas() remember()
        end)
    end
    manager.refreshXmas()
    local last=""
    manager.eventCooldown=function(name,seconds)
        if not (buttons[name] or discovered[name]) or not tonumber(seconds) then return false end
        retry[name]=os.clock()+math.max(0,tonumber(seconds))
        return true
    end
    manager.eventPacket=function(packet,detail)
        local name
        for _,key in ipairs(names) do
            if detail:find(key:lower(),1,true) then name=key break end
        end
        if pending and detail:find(pending.name:lower(),1,true) then name=pending.name end
        if not name then
            for key in pairs(discovered) do
                if detail:find(key:lower(),1,true) then name=key break end
            end
        end
        local phase=tostring(packet.Phase):lower()
        if not name and pending and not pending.fighting and phase=="error" and not packet.NPCName and not packet.EnemyTeam then name=pending.name end
        if not name then return false end
        local now=os.clock()
        if phase=="error" then
            local seconds=tonumber(detail:match("(%d+)%s*s%s+remaining"))
            retry[name]=now+(seconds and seconds+1 or 30)
            last=seconds and "Cooldown" or tostring(packet.Message or "Request rejected")
            if pending and pending.name==name and not pending.fighting then pending=nil end
        elseif phase=="ended" then
            if pending and pending.name==name then pending=nil end
            if (retry[name] or 0)<=now then retry[name]=now+120 end
            last="Battle ended"
        elseif phase~="" and (enabled[name] or (discovered[name] and enabled[extra])) then
            pending={name=name,fighting=true,deadline=now+180}
        end
        return true
    end
    manager.eventTick=function(start,free)
        local now=os.clock()
        if pending then
            if now<pending.deadline then
                status.Text=(pending.fighting and "Fighting " or "Starting ")..pending.name
                return true
            end
            retry[pending.name]=now+30
            last="No confirmation"
            pending=nil
        end
        if not enabled[names[1]] and not enabled[names[2]] and not enabled[extra] then status.Text="Off" return false end
        local world=workspace:FindFirstChild("ChristmasWorld")
        local folder=world and world:FindFirstChild("Bosses")
        for _,key in ipairs(names) do
            local name=key
            if key==extra then
                name=enabled[key] and extraBoss(folder)
                if name then discovered[name]=true end
            end
            if enabled[key] and name and folder and folder:FindFirstChild(name) then
                local remaining=math.ceil((retry[name] or 0)-now)
                if remaining>0 then
                    status.Text=name.." | "..last.." | Retry in "..remaining.."s"
                    return false
                end
                if not start then status.Text="StartBattle unavailable" return false end
                if free()==false then status.Text="Waiting for a battle slot" return true end
                local prepared,msg=manager.prepareBossPreset("christmas")
                if not prepared then
                    status.Text=msg
                    return not msg:find("failed",1,true)
                end
                pending={name=name,deadline=now+8}
                last=""
                status.Text="Starting "..name
                if not pcall(function() start:FireServer(name,true,"Easy") end) then
                    pending=nil retry[name]=now+30 last="Request failed"
                    return false
                end
                return true
            end
        end
        status.Text="Waiting for a selected Christmas boss"
        return false
    end
end

do
    -- Silent Night (Christmas intermission): helper sweep + event boss automation.
    local data
    do
        local module=RS:FindFirstChild("SilentNightData")
        local ok,live=pcall(function() return module and require(module) end)
        if ok and type(live)=="table" and type(live.BY_NAME)=="table" then data=live end
    end
    local bosses,byName={},{}
    do
        if data then
            for name,info in pairs(data.BY_NAME) do
                bosses[#bosses+1]={Name=name,BaseN=tonumber(info.BaseN) or 0,Minis=type(info.Minis)=="table" and info.Minis or {}}
            end
        end
        if #bosses==0 then
            for _,name in ipairs({"Golden Padoru","Winter Diva","Night-Shift Santa","The Humbug Miser"}) do
                bosses[#bosses+1]={Name=name,BaseN=0,Minis={}}
            end
        end
        local fallback={
            ["Golden Padoru"]={"Rebel Caroler","Stocking Hatchling","Obsidian Stargazer"},
            ["Winter Diva"]={"Moonlit Snow Hare","Snow Sprite A","Snow Sprite B"},
            ["Night-Shift Santa"]={"Yato Reindeer","Four-Eyed Reindeer","Giant Sleigh Hound"},
            ["The Humbug Miser"]={"Lantern of Yesteryear","Spirit of Plenty","The Silent Omen"},
        }
        for _,item in ipairs(bosses) do
            if #item.Minis==0 then
                for _,key in ipairs(fallback[item.Name] or {}) do
                    local model=key=="Snow Sprite A" and "Snow Spirit A" or key=="Snow Sprite B" and "Snow Spirit B" or key
                    item.Minis[#item.Minis+1]={Key=key,Name=key,Model=model,Boss=item.Name}
                end
            end
        end
        table.sort(bosses,function(a,b) if a.BaseN==b.BaseN then return a.Name<b.Name end return a.BaseN<b.BaseN end)
        for _,item in ipairs(bosses) do byName[item.Name]=item end
    end
    manager.silent={boss=true,helpers=true,target="any",difficulty="Normal",range=true,progress={},caps={},mode="climb",losses={},lossWindow=nil}
    manager.silentBosses=byName
    -- Two boss modes: "climb" walks seal -> highest unlocked; "top" only fights the highest unlocked.
    -- Intermission fights run on the roaming remote; Normal is the lowest seal.
    local TIERS={"Normal","Gold","Prismatic","Umbral","Stellar","Secret"}
    manager.silentTiers=TIERS
    local LOSS_LIMIT=2
    local function eventWindow()
        return tonumber(RS:GetAttribute("SNEnds")) or 0
    end
    local function lossesMap()
        if type(manager.silent.losses)~="table" then manager.silent.losses={} end
        local window=eventWindow()
        if manager.silent.lossWindow~=window then
            manager.silent.lossWindow=window
            manager.silent.losses={}
        end
        return manager.silent.losses
    end
    local function lossCount(name,tier)
        local byTier=lossesMap()[name]
        return byTier and tonumber(byTier[tier]) or 0
    end
    local function tierStopped(name,tier)
        return lossCount(name,tier)>=LOSS_LIMIT
    end
    local function recordLoss(name,tier)
        local map=lossesMap()
        local byTier=map[name]
        if type(byTier)~="table" then byTier={} map[name]=byTier end
        local count=(tonumber(byTier[tier]) or 0)+1
        byTier[tier]=count
        return count
    end
    function manager.exportSilent()
        local raw=table.clone(manager.silent)
        raw.progress=table.clone(raw.progress) raw.caps=table.clone(raw.caps)
        raw.losses={}
        for name,tiers in pairs(manager.silent.losses) do raw.losses[name]=table.clone(tiers) end
        return raw
    end
    local function decodeClears(raw)
        local ok,decoded=pcall(function() return HttpService:JSONDecode(raw or "{}") end)
        return ok and type(decoded)=="table" and decoded or {}
    end
    local function clearsMap()
        return decodeClears(player:GetAttribute("SilentNightClears"))
    end
    -- Ladder order: each tier unlocks once the previous tier meets the required clears.
    local function topFrom(clears,tiers,required,name)
        local index=1
        for position=2,#tiers do
            if (tonumber(clears[name.."_"..tiers[position-1]]) or 0)>=required then index=position else break end
        end
        return math.clamp(index,1,math.max(1,#tiers))
    end
    local function tierLabel(id)
        if type(id)=="table" then id=id.Id end
        if id=="Normal" then return "Sealed (Normal)" end
        return tostring(id or "?")
    end
    local function tierIndex(name)
        local index=tonumber(manager.silent.progress[name]) or 1
        if index<1 then index=1 end
        if index>#TIERS then index=#TIERS end
        return index
    end
    local function chooseTier(name,packet)
        local tiers=type(packet)=="table" and type(packet.Difficulties)=="table" and #packet.Difficulties>0 and packet.Difficulties or TIERS
        local required=type(packet)=="table" and tonumber(packet.ClearsRequired) or 10
        local clears=type(packet)=="table" and type(packet.ClearsJSON)=="string" and decodeClears(packet.ClearsJSON) or clearsMap()
        local owner=type(packet)=="table" and tostring(packet.CharacterId or name) or name
        local unlocked=topFrom(clears,tiers,required,owner)
        local index
        if manager.silent.mode=="top" then
            index=unlocked
            local cap=tonumber(manager.silent.caps[name])
            if cap then index=math.min(index,cap) end
        else
            index=math.min(tierIndex(name),unlocked)
        end
        index=math.clamp(index,1,#tiers)
        -- A border that already lost twice is skipped for this event window.
        local picked
        for candidate=index,1,-1 do
            if not tierStopped(name,tiers[candidate]) then picked=candidate break end
        end
        if not picked then return nil end
        index=picked
        local tier=tiers[index]
        local ladder=index
        for position,value in ipairs(TIERS) do if value==tier then ladder=position break end end
        return tier,ladder,unlocked
    end
    local function tierAt(name) return chooseTier(name) end
    local function tierChoices()
        local list={}
        for _,id in ipairs(TIERS) do list[#list+1]={Id=id,Label=tierLabel(id)} end
        return list
    end
    for _,item in ipairs(bosses) do manager.silent.progress[item.Name]=tierIndex(item.Name) end
    local state,retry,cooldownUntil=nil,0,0
    local returnedFor=nil
    local roamStart=RS:FindFirstChild("StartRoamingBossBattle")
    local roamUpdate=RS:FindFirstChild("RoamingBossBattleUpdate")
    local bossRemotes=RS:FindFirstChild("BossRemotes")
    local openUI=bossRemotes and bossRemotes:FindFirstChild("OpenRoamingBossUI")
    local openPackets={}
    -- Leaves the raid view once, so the walk happens in the world and not in a lobby.
    local function raidReturn(marker)
        local raid=RS:FindFirstChild("RaidEvent")
        if not raid or returnedFor==marker then return end
        returnedFor=marker
        pcall(function() raid:FireServer("return") end)
    end
    local function lobbyPoint()
        local spots=data and data.MINI_SPOTS
        local spot=type(spots)=="table" and spots[1]
        if typeof(spot)=="Vector3" then return {spot.X,spot.Y,spot.Z} end
        return nil
    end
    local function goLobby()
        if player:GetAttribute("InRaid")~=nil or manager.raidTrip or manager.enteringGate then
            raidReturn("lobby:"..tostring(math.floor(os.clock())))
            task.wait(.4)
        end
        local point=lobbyPoint()
        local char=player.Character
        if point and char and char:FindFirstChild("HumanoidRootPart") and manager.moveToPoint then
            pcall(manager.moveToPoint,point)
            task.wait(.25)
        end
    end
    panelLabel(bossPane,"Silent Night").LayoutOrder=120
    local function silentRow(label,value,width,order,name)
        local row=panelRow(bossPane,44) row.LayoutOrder=order
        text(row,label,UDim2.fromOffset(10,0),UDim2.new(1,-(width+25),1,0),13)
        local b=button(row,value,UDim2.new(1,-(width+10),0,6),UDim2.fromOffset(width,32))
        b.Name=name
        return b
    end
    local targetButton=silentRow("Boss target","Any unlocked",220,121,"SilentTarget")
    local function targetChoices()
        local list={{Id="any",Label="Any unlocked"}}
        for _,item in ipairs(bosses) do list[#list+1]={Id=item.Name,Label=item.Name} end
        return list
    end
    targetButton.Activated:Connect(function()
        if not manager.openChoice then return end
        manager.openChoice("Silent Night boss target",targetChoices(),manager.silent.target,function(id)
            manager.silent.target=id
            manager.refreshSilent() remember()
        end,targetButton,"SilentTargetOption_")
    end)
    local difficultyButton=silentRow("Start tier","Sealed (Normal)",220,123,"SilentDifficulty")
    difficultyButton.Activated:Connect(function()
        if not manager.openChoice then return end
        manager.openChoice("Silent Night start tier",tierChoices(),manager.silent.difficulty,function(id)
            manager.silent.difficulty=id
            local index=1
            for position,tier in ipairs(TIERS) do if tier==id then index=position break end end
            for _,item in ipairs(bosses) do manager.silent.progress[item.Name]=index end
            manager.refreshSilent() remember()
        end,difficultyButton,"SilentDifficultyOption_")
    end)
    local rangeButton=silentRow("Boss from range","ON",100,124,"SilentRange")
    rangeButton.Activated:Connect(function()
        manager.silent.range=not manager.silent.range
        manager.refreshSilent() remember()
    end)
    local modeButton=silentRow("Boss mode","Climb: seal → top unlocked",220,122,"SilentMode")
    local function modeLabel()
        return manager.silent.mode=="top" and "Top unlocked only" or "Climb: seal → top unlocked"
    end
    modeButton.Activated:Connect(function()
        if not manager.openChoice then return end
        manager.openChoice("Silent Night boss mode",{
            {Id="climb",Label="Climb: seal → top unlocked"},
            {Id="top",Label="Top unlocked only"},
        },manager.silent.mode,function(id)
            manager.silent.mode=id=="top" and "top" or "climb"
            manager.refreshSilent() remember()
        end,modeButton,"SilentModeOption_")
    end)
    local helpersLabel=text(panelRow(bossPane,76),"Mini helpers: waiting for an event boss.",UDim2.fromOffset(10,0),UDim2.new(1,-20,1,0),12)
    helpersLabel.Name="SilentHelpersStatus" helpersLabel.Parent.LayoutOrder=125
    helpersLabel.TextWrapped=true
    local status=text(panelRow(bossPane,64),"Off",UDim2.fromOffset(10,0),UDim2.new(1,-20,1,0),12)
    status.Name="SilentBossStatus"
    status.Parent.LayoutOrder=126
    status.TextWrapped=true
    manager.refreshSilent=function()
        difficultyButton.Parent.Visible=manager.bossView.kind=="Event" and manager.silent.mode~="top"
        rangeButton.Text=manager.silent.range and "ON" or "OFF"
        rangeButton:SetAttribute("ToggleState",manager.silent.range==true)
        rangeButton.BackgroundColor3=manager.silent.range and C.selected or C.field
        local target=manager.silent.target
        if type(target)=="string" and byName[target] then
            targetButton.Text=target
        else
            targetButton.Text="Any unlocked"
        end
        difficultyButton.Text=tierLabel(manager.silent.difficulty)
        modeButton.Text=modeLabel()
        if manager.refreshSilentHelpers then manager.refreshSilentHelpers() end
    end
    local function beatMap()
        local ok,decoded=pcall(function() return HttpService:JSONDecode(player:GetAttribute("SilentNightBeat") or "{}") end)
        return ok and type(decoded)=="table" and decoded or {}
    end
    local function aliases(mini)
        local list={}
        for _,v in pairs({mini.Key,mini.Model,mini.Name,mini.Who}) do
            if type(v)=="string" and v~="" then list[#list+1]=v:lower() end
        end
        return list
    end
    local function activeBoss()
        local name=tostring(RS:GetAttribute("SNBoss") or "")
        if name=="" then return nil,nil end
        return byName[name],name
    end
    local function helpersLeft(item)
        local beat=beatMap()
        local normalized={}
        for key,value in pairs(beat) do if type(key)=="string" and value==true then normalized[key:lower()]=true end end
        local left={}
        for _,mini in ipairs(item.Minis) do
            local cleared=false
            local key=mini.Key
            if type(key)=="string" and key~="" and beat[key] then cleared=true end
            if not cleared then
                for _,alias in ipairs(aliases(mini)) do
                    if normalized[alias] then cleared=true break end
                end
            end
            if not cleared then left[#left+1]=mini end
        end
        return left
    end
    local helperToggle=silentRow("Auto mini helpers (3 per boss)","ON",100,127,"SilentHelpersToggle")
    helperToggle.Activated:Connect(function()
        manager.silent.helpers=not manager.silent.helpers
        manager.refreshSilent() remember()
    end)
    local helperRows={}
    for index,item in ipairs(bosses) do
        local label=text(panelRow(bossPane,68),item.Name,UDim2.fromOffset(10,0),UDim2.new(1,-20,1,0),12)
        label.Name="SilentMinis_"..item.Name:gsub("%W","")
        label.Parent.LayoutOrder=127+index label.TextWrapped=true
        helperRows[item.Name]=label
    end
    manager.refreshSilentHelpers=function()
        helperToggle.Text=manager.silent.helpers and "ON" or "OFF"
        helperToggle:SetAttribute("ToggleState",manager.silent.helpers==true)
        helperToggle.BackgroundColor3=manager.silent.helpers and C.selected or C.field
        for _,entry in ipairs(bosses) do
            local remaining={}
            for _,mini in ipairs(helpersLeft(entry)) do remaining[mini]=true end
            local parts={}
            for _,mini in ipairs(entry.Minis) do
                parts[#parts+1]=(remaining[mini] and "[ ] " or "[x] ")..tostring(mini.Key or mini.Name or "?")
            end
            helperRows[entry.Name].Text=entry.Name.."\n"..table.concat(parts,", ")
        end
        local item,name=activeBoss()
        if not item then
            local target=manager.silent.target
            if type(target)=="string" and byName[target] then item=byName[target] name=target end
        end
        if not item then
            helpersLabel.Text="Mini helpers: waiting for a Silent Night boss (3 per boss)."
            return
        end
        if #item.Minis==0 then
            helpersLabel.Text=name.." mini helpers: data unavailable"
            return
        end
        local left=helpersLeft(item)
        local leftSet={}
        for _,mini in ipairs(left) do leftSet[mini]=true end
        local parts={}
        for _,mini in ipairs(item.Minis) do
            parts[#parts+1]=(leftSet[mini] and "[ ] " or "[x] ")..tostring(mini.Key or mini.Name or "?")
        end
        helpersLabel.Text=name.." minis "..(#item.Minis-#left).."/"..#item.Minis..": "..table.concat(parts,", ")
    end
    manager.refreshSilent()
    local function pointOf(object)
        if not object then return nil end
        local ok,value=pcall(function()
            if object:IsA("BasePart") then return object.Position end
            return object:GetPivot().Position
        end)
        return ok and value or nil
    end
    local function moveTo(object)
        local char=player.Character
        local root=char and char:FindFirstChild("HumanoidRootPart")
        local point=pointOf(object)
        if root and point and manager.moveToPoint then
            manager.moveToPoint({point.X,point.Y,point.Z},object:IsA("Model") and object or nil)
            task.wait(.35)
            return true
        end
        return false
    end
    local function normalizeLabel(value)
        return (tostring(value or ""):lower():gsub("[^%w]",""))
    end
    local function modelScore(candidate,mini)
        local name=normalizeLabel(candidate.Name)
        local tagged=candidate:GetAttribute("SilentNightKey")
        if type(tagged)=="string" and tagged~="" and tagged==mini.Key then return 5 end
        -- Snow Sprite A/B share Name/Who; Key and Model must win over those aliases.
        for _,value in pairs({mini.Key,mini.Model}) do
            if type(value)=="string" and name==normalizeLabel(value) then return 4 end
        end
        for _,value in pairs({mini.Name,mini.Who}) do
            if type(value)=="string" and name==normalizeLabel(value) then return 2 end
        end
        return 0
    end
    -- Helpers are walked to: lobby first, then the prompt, then the prompt is fired.
    local function startHelper(mini)
        if type(fireproximityprompt)~="function" then retry=os.clock()+30 status.Text="Executor prompt support unavailable." return false end
        local live=workspace:FindFirstChild("SilentNightLive")
        if not live then retry=os.clock()+5 status.Text="Waiting for Silent Night helpers to spawn." return false end
        local model,score=nil,0
        for _,candidate in ipairs(live:GetChildren()) do
            if candidate:IsA("Model") then
                local match=modelScore(candidate,mini)
                if match>score then model=candidate score=match end
            end
        end
        if not model then
            for _,candidate in ipairs(live:GetDescendants()) do
                if candidate:IsA("Model") then
                    local match=modelScore(candidate,mini)
                    if match>score then model=candidate score=match end
                end
            end
        end
        if not model then retry=os.clock()+5 status.Text="Waiting for "..mini.Key.."." return false end
        local prompt=model:FindFirstChildWhichIsA("ProximityPrompt",true)
        if not prompt then retry=os.clock()+5 status.Text="No prompt on "..mini.Key.."." return false end
        local stamp=eventWindow()
        goLobby()
        status.Text="Walking to "..mini.Key
        if not moveTo(prompt.Parent) then retry=os.clock()+5 status.Text="Character not ready." return false end
        task.wait(.3)
        if not alive or not manager.silent.boss or not manager.silent.helpers or stamp~=eventWindow() then return false end
        if tostring(RS:GetAttribute("SNBoss") or "")~=mini.Boss then return false end
        if not prompt.Enabled then prompt.Enabled=true end
        state={key=mini.Key,mini=mini,phase="starting",at=os.clock(),window=eventWindow()}
        status.Text="Fighting "..mini.Key
        if not pcall(fireproximityprompt,prompt) then
            state=nil retry=os.clock()+5 status.Text="Prompt refused on "..mini.Key return false
        end
        return true
    end
    -- Boss: open the challenge first; the difficulty is picked from the open answer.
    local function startBoss(item)
        local remotes=RS:FindFirstChild("SilentNightRemotes")
        local open=remotes and remotes:FindFirstChild("OpenBoss")
        if not roamStart then status.Text="StartRoamingBossBattle unavailable." return false end
        if not openUI then status.Text="OpenRoamingBossUI unavailable." return false end
        if not open then status.Text="OpenBoss unavailable." return false end
        local model=RS:FindFirstChild("SilentNightBoss")
        if model and not manager.silent.range then moveTo(model) end
        openPackets[item.Name]=nil
        state={key=item.Name,phase="opening",at=os.clock(),window=eventWindow()}
        status.Text="Opening "..item.Name
        if not pcall(function() open:FireServer() end) then
            state=nil retry=os.clock()+15 status.Text="Boss open request failed."
            return false
        end
        return true
    end
    local openConnection
    if openUI then
        openConnection=openUI.OnClientEvent:Connect(function(packet)
            if type(packet)~="table" then return end
            local key=tostring(packet.CharacterId or "")
            if key=="" then return end
            openPackets[key]=packet
            if state and state.phase=="opening" and state.key==key then state.openPacket=packet end
        end)
    end
    manager.silentCooldown=function(name,seconds)
        if not byName[name] then return false end
        cooldownUntil=os.clock()+math.max(0,tonumber(seconds) or 0)
        return true
    end
    local function onSilentBattle(packet)
            if not state or state.phase=="opening" or type(packet)~="table" then return end
            local name=tostring(packet.NPCName or "")
            if name~=state.key then
                local matched=false
                if state.mini then
                    for _,alias in ipairs(aliases(state.mini)) do if name:lower()==alias then matched=true break end end
                end
                if not matched then return end
            end
            if state.window~=eventWindow() then state=nil return end
            local phase=tostring(packet.Phase or ""):lower()
            if phase=="active" or phase=="running" or phase=="turn" then
                state.phase="fighting" state.at=os.clock()
                return
            end
            if phase~="ended" and phase~="error" then return end
            local key=state.key
            local index=state.index or tierIndex(key)
            local tier=state.tier or TIERS[math.clamp(index,1,#TIERS)]
            if phase=="error" then
                if byName[key] and index>1 then
                    if manager.silent.mode=="top" then manager.silent.caps[key]=index-1 else manager.silent.progress[key]=index-1 end
                    status.Text=tierLabel(TIERS[index]).." locked - dropping to "..tierLabel(TIERS[index-1])
                else
                    status.Text=key..": "..tostring(packet.Message or "request rejected")
                end
                state=nil retry=os.clock()+10 remember()
                return
            end
            local winner=tostring(packet.Winner or ""):lower()
            if winner=="" then
                status.Text="Result missing for "..key.." - checking again"
                state=nil retry=os.clock()+5
                return
            end
            local won=winner=="player"
            if not byName[key] then
                status.Text=(won and "Beat " or "Lost ")..key
                state=nil retry=os.clock()+(won and 2 or 15)
                return
            end
            if won then
                local clears=type(packet.DifficultyClears)=="table" and packet.DifficultyClears or {}
                local current=tonumber(clears.Current) or 0
                local required=tonumber(clears.Required) or 10
                if index<#TIERS and current>=required then
                    if manager.silent.mode=="top" then
                        manager.silent.caps[key]=nil
                        status.Text="Beat "..key.." / "..tierLabel(tier).." - "..tierLabel(TIERS[index+1]).." unlocked"
                    else
                        manager.silent.progress[key]=index+1
                        status.Text="Beat "..key.." / "..tierLabel(tier).." - "..tierLabel(TIERS[index+1]).." unlocked"
                    end
                else
                    if manager.silent.mode~="top" then manager.silent.progress[key]=index end
                    -- A win advances the clear count, not completion of this event window.
                    status.Text="Beat "..key.." / "..tierLabel(tier).." - repeating"
                end
                retry=os.clock()+2
            else
                local tierId=tier or TIERS[math.clamp(index,1,#TIERS)]
                local count=recordLoss(key,tierId)
                if count>=LOSS_LIMIT then
                    status.Text="Lost "..key.." / "..tierLabel(tier).." "..count.."x - border stopped"
                    retry=os.clock()+5
                else
                    status.Text="Lost "..key.." / "..tierLabel(tier).." ("..count.."/"..LOSS_LIMIT..") - retrying same tier"
                    retry=os.clock()+15
                end
            end
            state=nil remember()
    end
    manager.silentPacket=function(packet,detail)
        if not state or state.phase=="opening" then return false end
        local name=packet.NPCName
        if not name and type(packet.EnemyTeam)=="table" and type(packet.EnemyTeam[1])=="table" then name=packet.EnemyTeam[1].BaseName end
        if name~=state.key and not (detail and detail:find(state.key:lower(),1,true)) then return false end
        local copy=table.clone(packet) copy.NPCName=state.key
        onSilentBattle(copy)
        return true
    end
    local roamConnection
    if roamUpdate then
        roamConnection=roamUpdate.OnClientEvent:Connect(onSilentBattle)
    end
    local lastWindow=eventWindow()
    manager.silentPending=function() return state~=nil end
    manager.silentTick=function()
        local now=os.clock()
        local stamp=eventWindow()
        if lastWindow~=stamp then
            lastWindow=stamp state=nil retry=0 cooldownUntil=0 openPackets={}
            manager.silent.caps={}
        end
        if bossPane.Visible and manager.bossView.kind=="Event" then manager.refreshSilentHelpers() end
        if state then
            if state.phase=="opening" then
                if not manager.silent.boss then state=nil status.Text="Off" return false end
                local target=manager.silent.target
                if tostring(RS:GetAttribute("SNBoss") or "")~=state.key
                    or (target~="any" and target~=state.key) then state=nil return false end
                local packet=state.openPacket or openPackets[state.key]
                if packet then
                    local key=state.key
                    local tier,index=chooseTier(key,packet)
                    state.openPacket=nil
                    if not tier then
                        state=nil retry=now+30
                        status.Text=key.." borders stopped after "..LOSS_LIMIT.." losses"
                        return true
                    end
                    state.tier=tier state.index=index state.phase="starting" state.at=now
                    status.Text="Starting "..key.." / "..tierLabel(tier)
                    if not pcall(function() roamStart:FireServer(tier,false) end) then
                        state=nil retry=now+15 status.Text="Boss start request failed."
                    end
                    return true
                end
                if now<state.at+4 then
                    status.Text="Opening "..state.key
                    return true
                end
                local key=state.key
                state=nil retry=now+5 status.Text="No open answer from "..key.." - retrying"
                return false
            end
            local limit=state.phase=="starting" and 20 or 300
            if now<state.at+limit then
                local prefix=state.phase=="starting" and "Starting " or "Fighting "
                status.Text=prefix..state.key
                    ..(state.tier and (" / "..tierLabel(state.tier)) or "")
                return true
            end
            state=nil retry=now+10 status.Text="No answer from the intermission battle - retrying"
        end
        if not manager.silent.boss then status.Text="Off" return false end
        local item,name=activeBoss()
        if not item then
            local at=tonumber(RS:GetAttribute("SNNextAt")) or 0
            if at>os.time() then
                status.Text="Silent Night in "..math.max(0,at-os.time()).."s ("..tostring(RS:GetAttribute("SNNextBoss") or "?")..")"
            else
                status.Text="Silent Night idle"
            end
            return false
        end
        if player:GetAttribute("InRaid")~=nil or manager.raidTrip or manager.enteringGate then
            status.Text=name.." open / paused: raid in progress"
            return false
        end
        local target=manager.silent.target
        if type(target)=="string" and target~="any" and target~=name then
            status.Text=name.." open / target is "..target
            return false
        end
        if now<retry then status.Text="Waiting to retry" return false end
        if cooldownUntil>now then status.Text=name.." cooldown "..math.ceil(cooldownUntil-now).."s" return false end
        if boss and (boss.active or boss.external) then status.Text="Waiting for the boss slot" return false end
        if manager.roamBusy and manager.roamBusy() then status.Text="Waiting for the roaming slot" return false end
        local left=helpersLeft(item)
        if #left>0 then
            local done=#item.Minis-#left
            status.Text=name.." locked: helpers "..done.."/"..#item.Minis
            if not manager.silent.helpers then status.Text=status.Text.." (auto helpers OFF)" return false end
            return startHelper(left[1])
        end
        local tier=tierAt(name)
        if not tier then
            status.Text=name.." borders stopped after "..LOSS_LIMIT.." losses"
            return false
        end
        status.Text=name.." unlocked / "..tierLabel(tier)
        return startBoss(item)
    end
    manager.silentActive=function()
        if not manager.silent.boss then return false end
        local item,name=activeBoss()
        if not item then return false end
        local target=manager.silent.target
        if type(target)=="string" and target~="any" and target~=name then return false end
        if #helpersLeft(item)>0 then return manager.silent.helpers==true end
        return chooseTier(name)~=nil
    end
    local eventTick=manager.eventTick
    manager.eventTick=function(start,free)
        if manager.silentTick() then return true end
        return eventTick and eventTick(start,free) or false
    end
    local eventPacket=manager.eventPacket
    manager.eventPacket=function(packet,detail)
        if manager.silentPacket(packet,detail) then return true end
        return eventPacket and eventPacket(packet,detail) or false
    end
    local eventCooldown=manager.eventCooldown
    manager.eventCooldown=function(name,seconds)
        if manager.silentCooldown(name,seconds) then return true end
        return eventCooldown and eventCooldown(name,seconds) or false
    end
    gui.Destroying:Connect(function()
        state=nil
        if roamConnection then roamConnection:Disconnect() roamConnection=nil end
        if openConnection then openConnection:Disconnect() openConnection=nil end
    end)
end

manager.applyBossTab=function()
    local event=manager.bossView and manager.bossView.kind=="Event"
    manager.ui.lastBossView=manager.bossView
    for _,child in ipairs(bossPane:GetChildren()) do
        if child:IsA("Frame") then
            local order=child.LayoutOrder
            if order<60 or order>=120 then
                child.Visible=order<=5 or (event==(order>=120))
            elseif event then child.Visible=false end
        end
    end
    if event then manager.refreshSilent() end
end

local newServiceTeleporter=(function()
-- Discover NPC services only. Never fires prompts or starts an interaction.
return function(ctx)
    local app={entries={},status="Click Refresh to find NPC services."}
    local fightNames={"Ego Prince","Hungry Warrior","Galactic Tyrant","Rogue Shinobi","Fox Vessel","War Sovereign","Ball Priest","Sky Knight","Iron Priest","Airhead Priest","Lightning God","Savage Panther","Cifer","Hollow Gunslinger","Illusion King","Volcano Curse","Brain Sorcerer","Soul Shaper","King of Curses","Walking Arsenal","Crystal Architect","Dreadnought","Predatory Maw","Humanity's Blade","Skyborne Predator","The Devil of Paradise","Evolved Heavenly Demon","Evolved Hell Angel","Freedom Titan","Evolved Cape Warrior","Evolved Battle Maniac","Evolved War Sovereign","Evolved Mind Weaver","Evolved Cursed Weapon Master","BattleNPC"}
    local excluded={}
    local function norm(s) return (tostring(s):lower():gsub("[^%w]","")):gsub("npc$","") end
    for _,item in ipairs(manager.bossCatalog) do fightNames[#fightNames+1]=item.Name end
    for _,name in ipairs(fightNames) do excluded[norm(name)]=true end
    local function children(obj)
        return obj and obj:GetDescendants() or {}
    end
    local function tagBoss(obj)
        if not ctx.collection then return false end
        local ok,result=pcall(function() return ctx.collection:HasTag(obj,"RoamingBossNPC") end)
        return ok and result==true
    end
    function app:isBoss(model)
        local ancestor=model
        while ancestor and ancestor~=ctx.root do
            local name=tostring(ancestor.Name):lower()
            if excluded[norm(name)] or name:find("boss",1,true) and not name:find("shop",1,true) or tagBoss(ancestor) then return true end
            if ancestor:IsA("Model") and ctx.players and type(ctx.players.GetPlayerFromCharacter)=="function" and ctx.players:GetPlayerFromCharacter(ancestor) then return true end
            ancestor=ancestor.Parent
        end
        for _,item in ipairs(children(model)) do
            if tagBoss(item) then return true end
            if item:IsA("ProximityPrompt") then
                local action=tostring(item.ActionText):lower()
                if action:find("challenge",1,true) or action=="fight" or action=="battle" then return true end
            end
        end
        return false
    end
    local function position(model)
        if not model then return nil end
        local ok,value=pcall(function()
            local point=model:IsA("Model") and model:GetPivot().Position or model.Position
            return {point.X,point.Y,point.Z}
        end)
        if ok and value[1] and value[2] and value[3] then return value end
    end
    local function resolvePath(path)
        if not path then return nil end
        local obj=ctx.root
        for _,key in ipairs(path) do obj=obj and obj:FindFirstChild(key) end
        if obj and (obj:IsA("Model") or obj:IsA("BasePart")) then return obj end
    end
    function app:scan()
        -- Resolve nested service paths without scanning the entire map.
        local all=ctx.root:GetChildren()
        for _,container in ipairs(ctx.root:GetChildren()) do
            if (container:IsA("Folder") or container:IsA("Model")) and (container.Name=="NPCs" or container.Name=="Services" or container.Name=="Vendors") then
                for _,child in ipairs(container:GetChildren()) do all[#all+1]=child end
            end
        end
        local byName={}
        for _,item in ipairs(all) do
            if item:IsA("Model") then
                byName[item.Name]=byName[item.Name] or {}
                table.insert(byName[item.Name],item)
            end
        end
        local entries,known={},{RaidNPC=true,EdwardElric=true,Deku=true,SkinNPC=true,PotionCrafterNPC=true,BorderTrialsNPC=true,LuckFountainNPC=true,CharmMerchantNPC=true,DailyChest=true}
        for _,saved in ipairs(ctx.catalog) do
            local model=resolvePath(saved.Path)
            local best=math.huge
            for _,candidate in ipairs(not saved.Path and byName[saved.Name] or {}) do
                local p=position(candidate)
                if p then
                    local d=(p[1]-saved.Position[1])^2+(p[2]-saved.Position[2])^2+(p[3]-saved.Position[3])^2
                    if d<best and d<1000^2 then model=candidate best=d end
                end
            end
            known[saved.Name]=true
            if not model or not self:isBoss(model) then
                entries[#entries+1]={Id=saved.Name,Name=saved.Name,Label=saved.Label,Position=saved.Position,Path=saved.Path,Model=model,Live=model~=nil}
            end
        end
        for _,model in ipairs(all) do
            if model:IsA("Model") and not known[model.Name] then
                local humanoid=model:FindFirstChildOfClass("Humanoid")
                if humanoid or model.Name:match("NPC$") then
                    local prompt=model:FindFirstChildWhichIsA("ProximityPrompt",true)
                    local click=model:FindFirstChildWhichIsA("ClickDetector",true)
                    if (prompt or click) and position(model) and not self:isBoss(model) then
                    local label=prompt and prompt.ObjectText
                    if type(label)~="string" or label=="" then label=(model.Name:gsub("NPC$",""):gsub("(%l)(%u)","%1 %2")) end
                    entries[#entries+1]={Id=model:GetFullName(),Name=model.Name,Label=label,Model=model,Live=true}
                    known[model.Name]=true
                    end
                end
            end
        end
        table.sort(entries,function(a,b) return a.Label==b.Label and a.Id<b.Id or a.Label<b.Label end)
        self.entries=entries
        self.status=("%d NPC services. Bosses excluded."):format(#entries)
        return entries
    end
    function app:teleport(entry)
        if ctx.blocked and ctx.blocked() then self.status="Stop active runs before teleporting." return false end
        if type(entry)~="table" then self.status="Select an NPC first." return false end
        local found=false
        for _,item in ipairs(self.entries) do if item==entry then found=true break end end
        if not found then self.status="Refresh the NPC list first." return false end
        local target=resolvePath(entry.Path) or entry.Model
        if target and (not target.Parent or not target:IsDescendantOf(ctx.root)) then target=nil end
        if target and self:isBoss(target) then self.status="Boss NPCs are excluded." return false end
        local point=position(target) or entry.Position
        if not point then self.status="NPC not loaded. Refresh the list." return false end
        local ok,result=pcall(ctx.move,point,target)
        if not ok then self.status="Teleport failed: "..tostring(result) return false end
        self.status="Teleported to "..entry.Label.."."
        return true
    end
    return app
end

end)()
manager.npcCatalog={
    {Name="TraitNPC",Label="Trait Reroll",Position={-29209.414,57.809,30534.047}},
    {Name="LANDSHARK1246EE3",Label="Landshark (EE3)",Position={-30879.361328125, 180.1812286376953, 29343.908203125}},
    {Name="Index Chud",Label="Card Index",Position={-29111,60.6,30523.199}},
    {Name="TowerGuardianNPC",Label="Infinite Tower (Old Lobby)",Position={-120.855,24.256,-855.109}},
    {Name="CardPackNPC",Label="Card Packs (Old Lobby)",Position={-267.0,5.802,-36.0}},
    {Name="LANDSHARK1246Infinite",Label="Landshark (Infinite) (Old Lobby)",Position={-119.411,23.177,-874.419}},
    {Name="BattleTowerNPC",Label="Battle Tower (Old Lobby)",Position={-69.505,23.931,-812.619}},
    {Name="LANDSHARK1246CodeLock",Label="Landshark (Code Lock)",Position={-29319.46875, 253, 28623.767578125}},
    {Name="AdvCharmMerchantNPC",Label="Advanced Charms (Old Lobby)",Position={-173.515,23.337,-795.383}},
    {Name="LANDSHARK1246Boat",Label="Landshark (Boat)",Position={10801.264,-546.839,-5051.923}},
    {Name="LANDSHARK1246EE2",Label="Landshark (EE2)",Position={4670.767578125, -156.6099090576172, -19176.8125}},
    {Name="SoleumSkins",Label="Soleum Wardrobe (Old Lobby)",Position={-443.427,38.936,-125.029}},
    {Name="LANDSHARK1246EE1",Label="Landshark (EE1)",Position={-2796.41015625, 14.572504043579102, -640.482421875}},
    {Name="Muzashi PVP",Label="PVP",Position={-29569.975,49.717,30662.062}},
    {Name="JinMori",Label="Raid Lobby (Jin Mori)",Position={-31054,106.4,29485.199},Path={"NewLobby","AdventurersGuild","Interior","RaidHall","RaidDesk","JinMori"}},
    {Name="Maomao",Label="Craft Potions (Maomao)",Position={-30360,46,30234.301},Path={"NewLobby","PotionApothecary","MainHall","Interior","Maomao"}},
    {Name="Edward",Label="Card Merger (Edward)",Position={-30444.004,42.544,30522.098},Path={"NewLobby","AlchemistCourtyard","Edward"}},
    {Name="GojoWardrobeNPC",Label="Wardrobe (Gojo)",Position={-29874,59.902,30086.5},Path={"NewLobby","BlessingGarden","GojoPavilion","Interior","GojoWardrobeNPC"}},
    {Name="TrialKeeper",Label="Border Trials",Position={-31020,88.25,29970},Path={"NewLobby","BorderTrials","TrialKeeper"}},
    {Name="EvoBossShopNPC",Label="Evo Boss Shop",Position={-29569,58.05,30138},Path={"NewLobby","UraharaShop","EvoBossShopNPC"}},
    {Name="MarketCharmMerchant",Label="Craft Charms",Position={-30654.199,44.497,30401},Path={"NewLobby","MarketSquare","CharmMerchantStall","MarketCharmMerchant"}},
    {Name="TavernBarkeep",Label="Lucky Draw Tavern",Position={-30590,44.5,30267.551},Path={"NewLobby","LuckyDrawTavern","TavernBarkeep"}},
    {Name="MarketDailyChest",Label="Daily Chest",Position={-30531.688,44.915,30400.998},Path={"NewLobby","MarketSquare","DailyChestStall","MarketDailyChest","DailyChest"}},
    {Name="BlackMarketNPC",Label="Black Market",Position={-30572.6,-144.5,30420},Path={"NewLobby","BlackMarket","SewerDen","Dealer","BlackMarketNPC"}},
    {Name="Dokja",Label="Guild (Dokja)",Position={-30880,108,29305.299},Path={"NewLobby","AdventurersGuild","Interior","Reception","Dokja"}},
    {Name="Sakamoto",Label="Guild Shop",Position={-30725,106.4,29372},Path={"NewLobby","AdventurersGuild","Interior","GuildShop","Checkout","Sakamoto"}},
    {Name="Reze",Label="Guild Expeditions",Position={-30744.898,107.6,29370.504},Path={"NewLobby","AdventurersGuild","Interior","EastAisle","ExpeditionDesk","Reze"}},
    {Name="Yamato",Label="Yamato",Position={-30087.643,36.916,30570.262},Path={"NewLobby","OldLobbyGuests","VergilYamato","Yamato","Sword2"}},
    {Name="FishingNyaw",Label="Fishing (Nyaw)",Position={-30167.352,56.249,29704.572},Path={"FishingNyaw"}},
    {Name="OfferingSouth",Label="Luck Fountain",Position={-30000,63.6,30093},Path={"NewFountain","BlessingFountain","Offerings","OfferingSouth","FountainTrigger"}},
    {Name="WarTable",Label="Guild Wars",Position={-30772,147.7,29372},Path={"NewLobby","AdventurersGuild","Interior","GuildWarsRoom","WarTable","PromptAnchor"}},
    {Name="DonationLedger",Label="Guild Donations",Position={-30747.699,179.7,29345},Path={"NewLobby","AdventurersGuild","Interior","GuildBar","DonationLedger","PromptAnchor"}},
    {Name="WeddingLectern",Label="Marriage Island (Lectern)",Position={-29194,103.898,29566.98},Path={"NewLobby","MarriageChurch","Interior","Altar","WeddingLectern","pedestule","Trim_38"}},
    {Name="grinchinf",Label="Christmas Tower",Position={-41,5,-29972},Path={"ChristmasWorld","TownSquare","MarketChalets","Chalet_ChristmasInfinite","grinchinf"}},
    {Name="ElfShop",Label="Christmas Shop",Position={41,5,-29972},Path={"ChristmasWorld","TownSquare","MarketChalets","Chalet_ChristmasShop","ElfShop"}},
    {Name="QuestElf",Label="Christmas Quests",Position={-17,3,-30018},Path={"ChristmasWorld","TownSquare","QuestElf"}},
}
do
    local ok,collection=pcall(function() return game:GetService("CollectionService") end)
    manager.moveToPoint=function(point,target)
            local character=player.Character
            local root=character and (character:FindFirstChild("HumanoidRootPart") or character.PrimaryPart)
            assert(character and root,"Character not ready")
            local direction=Vector3.new(0,0,1)
            if target and target:IsA("Model") then
                local look=(target:IsA("Model") and target:GetPivot() or target.CFrame).LookVector
                local flat=Vector3.new(look.X,0,look.Z)
                if flat.Magnitude>.01 then direction=flat.Unit end
            end
            local origin=Vector3.new(point[1],point[2],point[3])
            local offset=target and target:IsA("Model") and 5 or 0
            local destination=origin+direction*offset+Vector3.new(0,3,0)
            pcall(function() root.AssemblyLinearVelocity=Vector3.new(0,0,0) end)
            pcall(function() root.AssemblyAngularVelocity=Vector3.new(0,0,0) end)
            local facing=offset>0 and Vector3.new(origin.X,destination.Y,origin.Z) or destination+Vector3.new(0,0,1)
            character:PivotTo(CFrame.lookAt(destination,facing))
    end
    local npcApp=newServiceTeleporter({root=workspace,player=player,players=Players,collection=ok and collection or nil,catalog=manager.npcCatalog,
        blocked=function() return false end,
        move=manager.moveToPoint})
    manager.refreshNpcs=function()
        if not alive then return end
        manager.ui.npcStatus.Text=npcApp.status
        local query=tostring(manager.ui.npcSearch.Text):lower()
        for _,child in ipairs(manager.ui.npcList:GetChildren()) do if child:IsA("Frame") then child:Destroy() end end
        local count=0
        for _,entry in ipairs(npcApp.entries) do
            if query=="" or (entry.Label.." "..entry.Name):lower():find(query,1,true) then
                count=count+1
                local destination=entry
                local row=make("Frame",manager.ui.npcList,{Name="NPCRow_"..entry.Id,Size=UDim2.new(1,0,0,48),BackgroundColor3=C.field,BorderSizePixel=0,LayoutOrder=count})
                round(row)
                text(row,entry.Label,UDim2.fromOffset(10,1),UDim2.new(1,-118,0,26),13).Font=Enum.Font.BuilderSansBold
                text(row,entry.Live and "Live NPC" or "Saved map location",UDim2.fromOffset(10,25),UDim2.new(1,-118,0,18),11).TextColor3=C.muted
                local b=button(row,"TELEPORT",UDim2.new(1,-102,0,8),UDim2.fromOffset(92,32))
                b.Name="TeleportNPC_"..entry.Id
                b.Activated:Connect(function() npcApp:teleport(destination) manager.ui.npcStatus.Text=npcApp.status end)
            end
        end
        if count==0 then
            local empty=make("Frame",manager.ui.npcList,{Size=UDim2.new(1,0,0,36),BackgroundTransparency=1})
            text(empty,"No matching NPCs.",UDim2.fromOffset(10,0),UDim2.new(1,-20,1,0),13)
        end
    end
    manager.scanNpcs=function()
        local success,err=pcall(function() npcApp:scan() end)
        if not success then npcApp.status="Refresh failed: "..tostring(err) end
        manager.miscScanned=true
        manager.refreshNpcs()
    end
end

manager.eggGroups={
    {Key="Coins",Label="Hidden Coins",Reward="+2 Luck",Note="Use each coin's prompt after teleporting.",Points={
        {Id="Coin1",Label="Hidden Coin 1",Kind="Item",Path={"Eastereggs","Coin1"},AnchorPath={"Eastereggs","Coin1"},Position={-29815.603515625, 58.22998046875, 29690.318359375}},
        {Id="Coin2",Label="Hidden Coin 2",Kind="Item",Path={"Eastereggs","Coin2"},AnchorPath={"Eastereggs","Coin2"},Position={-30719.767578125, 106.33888244628906, 29366.0234375}},
        {Id="Coin3",Label="Hidden Coin 3",Kind="Item",Path={"Eastereggs","Coin3"},AnchorPath={"Eastereggs","Coin3"},Position={-30011.814453125, 73.46484375, 30059.294921875}},
    }},
    {Key="Pages",Label="Pages",Reward="+2 Luck, +5% Border",Note="Interact with each page after teleporting.",Points={
        {Id="Page1",Label="Page 1",Kind="Item",Path={"Eastereggs","Page 1"},AnchorPath={"Eastereggs","Page 1"},Position={-29793.611328125, 18.109235763549805, 30937.064453125}},
        {Id="Page2",Label="Page 2",Kind="Item",Path={"Eastereggs","Page 2"},AnchorPath={"Eastereggs","Page 2"},Position={-30245.83203125, 13.057329177856445, 30976.9765625}},
        {Id="Page3",Label="Page 3",Kind="Item",Path={"Eastereggs","Page 3"},AnchorPath={"Eastereggs","Page 3"},Position={-31410.251953125, 11.3123779296875, 30914.533203125}},
        {Id="Page4",Label="Page 4",Kind="Item",Path={"Eastereggs","Page 4"},AnchorPath={"Eastereggs","Page 4"},Position={-31351.7109375, 9.662463188171387, 32197.935546875}},
        {Id="Page5",Label="Page 5",Kind="Item",Path={"Eastereggs","Page 5"},AnchorPath={"Eastereggs","Page 5"},Position={-29450.654296875, 13.44775390625, 32613.82421875}},
        {Id="Page6",Label="Page 6",Kind="Item",Path={"Eastereggs","Page 6"},AnchorPath={"Eastereggs","Page 6"},Position={-31718.650390625, 8.175247192382812, 30824.2734375}},
        {Id="Page7",Label="Page 7",Kind="Item",Path={"Eastereggs","Page 7"},AnchorPath={"Eastereggs","Page 7"},Position={-29212.142578125, 11.604357719421387, 31319.529296875}},
        {Id="Page8",Label="Page 8",Kind="Item",Path={"Eastereggs","Page 8"},AnchorPath={"Eastereggs","Page 8"},Position={-30706.810546875, 9.654620170593262, 32010.501953125}},
    }},
    {Key="SukunaHunt",Label="Cursed Chants",Reward="+2 Luck",Note="Collect the five shrine objects in game.",Points={
        {Id="Chant1",Label="Cursed Chant 1",Kind="Item",Path={"Eastereggs","SukunaShrineCollectable1"},AnchorPath={"Eastereggs","SukunaShrineCollectable1","Sketchfab_model","Malevolent Shrine.fbx","RootNode","MS_shrine","MS_shrine_GTA_Mtl_0_Node","MS_shrine_GTA_Mtl_0"},Position={-30012.501953125, 57.023765563964844, 30473.552734375}},
        {Id="Chant2",Label="Cursed Chant 2",Kind="Item",Path={"Eastereggs","SukunaShrineCollectable2"},AnchorPath={"Eastereggs","SukunaShrineCollectable2","Sketchfab_model","Malevolent Shrine.fbx","RootNode","MS_shrine","MS_shrine_GTA_Mtl_0_Node","MS_shrine_GTA_Mtl_0"},Position={-30890.85546875, 55.66959762573242, 30634.919921875}},
        {Id="Chant3",Label="Cursed Chant 3",Kind="Item",Path={"Eastereggs","SukunaShrineCollectable3"},AnchorPath={"Eastereggs","SukunaShrineCollectable3","Sketchfab_model","Malevolent Shrine.fbx","RootNode","MS_shrine","MS_shrine_GTA_Mtl_0_Node","MS_shrine_GTA_Mtl_0"},Position={-31056.88671875, 144.6675262451172, 29484.9296875}},
        {Id="Chant4",Label="Cursed Chant 4",Kind="Item",Path={"Eastereggs","SukunaShrineCollectable4"},AnchorPath={"Eastereggs","SukunaShrineCollectable4","Sketchfab_model","Malevolent Shrine.fbx","RootNode","MS_shrine","MS_shrine_GTA_Mtl_0_Node","MS_shrine_GTA_Mtl_0"},Position={-29179.607421875, 100.21768951416016, 29542.37109375}},
        {Id="Chant5",Label="Cursed Chant 5",Kind="Item",Path={"Eastereggs","SukunaShrineCollectable5"},AnchorPath={"Eastereggs","SukunaShrineCollectable5","Sketchfab_model","Malevolent Shrine.fbx","RootNode","MS_shrine","MS_shrine_GTA_Mtl_0_Node","MS_shrine_GTA_Mtl_0"},Position={-29550.60546875, 73.48412322998047, 30138.29296875}},
    }},
    {Key="EEHunt",Label="Void Stalkers",Reward="+2 Luck, +10% Border",Note="EE1 / EE2 / EE3 Cleanse NPC locations.",Points={
        {Id="Void1",Label="Cleanse NPC 1",Kind="NPC",Path={"Eastereggs","LANDSHARK1246EE1"},AnchorPath={"Eastereggs","LANDSHARK1246EE1","HumanoidRootPart"},Position={-2796.41015625, 14.572504043579102, -640.482421875}},
        {Id="Void2",Label="Cleanse NPC 2",Kind="NPC",Path={"Eastereggs","LANDSHARK1246EE2"},AnchorPath={"Eastereggs","LANDSHARK1246EE2","HumanoidRootPart"},Position={4670.767578125, -156.6099090576172, -19176.8125}},
        {Id="Void3",Label="Cleanse NPC 3",Kind="NPC",Path={"Eastereggs","LANDSHARK1246EE3"},AnchorPath={"Eastereggs","LANDSHARK1246EE3","HumanoidRootPart"},Position={-30879.361328125, 180.1812286376953, 29343.908203125}},
    }},
    {Key="DialLock",Label="The Vault",Reward="+2 Luck",Note="Code-lock NPC location. Complete the puzzle in game.",Points={
        {Id="CodeLockNPC",Label="Code-lock NPC",Kind="NPC",Path={"Eastereggs","LANDSHARK1246CodeLock"},AnchorPath={"Eastereggs","LANDSHARK1246CodeLock","HumanoidRootPart"},Position={-29319.46875, 253, 28623.767578125}},
    }},
    {Key="IshtarFlags",Label="Ishtar's Flags",Reward="+5 Luck",Note="Use Claim on each flag after teleporting.",Points={
        {Id="Flag1",Label="Ishtar's Flag 1",Kind="Item",Path={"Eastereggs","IshtarFlagOne"},AnchorPath={"Eastereggs","IshtarFlagOne","Part"},Position={-3157.06005859375, -331.6719665527344, 3132.7001953125}},
        {Id="Flag2",Label="Ishtar's Flag 2",Kind="Item",Path={"Eastereggs","IshtarFlagTwo"},AnchorPath={"Eastereggs","IshtarFlagTwo","Part"},Position={-38563.28125, 439.38616943359375, 3530.41064453125}},
        {Id="Flag3",Label="Ishtar's Flag 3",Kind="Item",Path={"Eastereggs","IshtarFlagThree"},AnchorPath={"Eastereggs","IshtarFlagThree","Part"},Position={5434.41259765625, -361.85302734375, -19220.216796875}},
    }},
    {Key="NightCoins",Label="Nightlord Coins",Reward="Unknown",Note="Use Take on each Nightlord Coin after teleporting.",Points={
        {Id="NightCoin1",Label="Nightlord Coin 1",Kind="Item",Path={"Eastereggs","NightCoin1"},AnchorPath={"Eastereggs","NightCoin1"},Position={-31295.689453125, 36.91000747680664, 24945.52734375}},
        {Id="NightCoin2",Label="Nightlord Coin 2",Kind="Item",Path={"Eastereggs","NightCoin2"},AnchorPath={"Eastereggs","NightCoin2"},Position={-30963.63671875, 179.0326385498047, 29317.88671875}},
        {Id="NightCoin3",Label="Nightlord Coin 3",Kind="Item",Path={"Eastereggs","NightCoin3"},AnchorPath={"Eastereggs","NightCoin3"},Position={220.0238494873047, 778.9879760742188, -7054.86376953125}},
        {Id="NightCoin4",Label="Nightlord Coin 4",Kind="Item",Path={"Eastereggs","NightCoin4"},AnchorPath={"Eastereggs","NightCoin4"},Position={29999.630859375, 0.3114729523658753, -30949.1015625}},
        {Id="NightCoin5",Label="Nightlord Coin 5",Kind="Item",Path={"Eastereggs","NightCoin5"},AnchorPath={"Eastereggs","NightCoin5"},Position={5098.42041015625, -364.44830322265625, -19163.435546875}},
        {Id="NightCoin6",Label="Nightlord Coin 6",Kind="Item",Path={"Eastereggs","NightCoin6"},AnchorPath={"Eastereggs","NightCoin6"},Position={-38505.30078125, 476.6841125488281, 3591.16015625}},
        {Id="NightCoin7",Label="Nightlord Coin 7",Kind="Item",Path={"Eastereggs","NightCoin7"},AnchorPath={"Eastereggs","NightCoin7"},Position={-29593.01171875, 71.61184692382812, 30715.0546875}},
        {Id="NightCoin8",Label="Nightlord Coin 8",Kind="Item",Path={"Eastereggs","NightCoin8"},AnchorPath={"Eastereggs","NightCoin8"},Position={-31040.212890625, 47.138668060302734, 30636.771484375}},
    }},
}
do
    manager.eggKey="Coins"
    local rows,lastGroup={},nil
    local function groupOf(key)
        for _,group in ipairs(manager.eggGroups) do if group.Key==key then return group end end
    end
    local function resolve(path)
        local current=workspace
        for _,name in ipairs(path or {}) do current=current and current:FindFirstChild(name) end
        return current
    end
    local function liveTarget(item)
        local anchor=resolve(item.AnchorPath)
        if anchor and anchor:IsA("BasePart") then return anchor end
        local root=resolve(item.Path)
        if not root then return nil end
        if root:IsA("BasePart") then return root end
        local prompt=root:FindFirstChildWhichIsA("ProximityPrompt",true)
        local ancestor=prompt and prompt.Parent
        while ancestor and ancestor~=root do
            if ancestor:IsA("BasePart") then return ancestor end
            ancestor=ancestor.Parent
        end
        local part=root:FindFirstChild("HumanoidRootPart") or root.PrimaryPart
        if part and part:IsA("BasePart") then return part end
        return nil
    end
    local function readStates()
        local ok,value=pcall(function() return HttpService:JSONDecode(player:GetAttribute("EasterEggs") or "") end)
        return ok and type(value)=="table" and value or {}
    end
    manager.refreshEggs=function()
        if not alive then return end
        local group=groupOf(manager.eggKey)
        local states=readStates()
        local done=0
        for _,item in ipairs(manager.eggGroups) do if states[item.Key]==true then done=done+1 end end
        manager.ui.eggSelector.Text=group.Label..""
        local summary=states[group.Key]==true and (group.Label.." complete ("..group.Reward..").") or ("Reward: "..group.Reward..".")
        manager.ui.eggStatus.Text=(manager.eggMessage and (manager.eggMessage.."\n") or "")..summary..("\n%d teleport locations | Easter Eggs: %d / %d"):format(#group.Points,done,#manager.eggGroups)
        manager.ui.eggNote.Text=group.Note
        if lastGroup~=group.Key then
            for _,child in ipairs(manager.ui.eggList:GetChildren()) do if child:IsA("Frame") then child:Destroy() end end
            rows={} lastGroup=group.Key
            for index,item in ipairs(group.Points) do
                local pointId=item.Id
                local row=make("Frame",manager.ui.eggList,{Name="EggPointRow_"..group.Key.."_"..item.Id,Size=UDim2.new(1,0,0,58),BackgroundColor3=C.field,BorderSizePixel=0,LayoutOrder=index})
                round(row)
                text(row,item.Label,UDim2.fromOffset(10,2),UDim2.new(1,-120,0,28),14).Font=Enum.Font.BuilderSansBold
                local hint=text(row,"",UDim2.fromOffset(10,30),UDim2.new(1,-120,0,20),11)
                hint.TextColor3=C.muted
                local b=button(row,"TELEPORT",UDim2.new(1,-108,0,13),UDim2.fromOffset(98,32))
                b.Name=group.Key=="Coins" and ("TeleportCoin_"..item.Id) or ("TeleportEgg_"..group.Key.."_"..item.Id)
                b.Activated:Connect(function() manager.teleportEgg(pointId) end)
                rows[item.Id]=hint
            end
        end
        for _,item in ipairs(group.Points) do
            rows[item.Id].Text=liveTarget(item) and (item.Kind=="NPC" and "Live NPC location" or "Live item location") or "Saved map location"
        end
    end
    manager.openEggChoice=function()
        local choices={}
        for _,group in ipairs(manager.eggGroups) do choices[#choices+1]={Id=group.Key,Label=group.Label.." | "..group.Reward} end
        manager.openChoice("Easter Eggs",choices,manager.eggKey,function(key)
            if not groupOf(key) then return end
            manager.eggKey=key manager.eggMessage=nil manager.refreshEggs()
        end,manager.ui.eggSelector,"EasterEggOption_")
    end
    manager.teleportEgg=function(id)
        -- Manual travel is independent of skill purchases and the boss scheduler.
        local item
        for _,point in ipairs(groupOf(manager.eggKey).Points) do if point.Id==id then item=point break end end
        if not item then return end
        local target=liveTarget(item)
        local point=item.Position
        if target then
            local ok,value=pcall(function() local p=target.Position return {p.X,p.Y,p.Z} end)
            if ok then point=value else target=nil end
        end
        local ok,err=pcall(manager.moveToPoint,point,target)
        manager.eggMessage=ok and ("Teleported to "..item.Label..".") or ("Teleport failed: "..tostring(err))
        manager.refreshEggs()
    end
    local connection=player:GetAttributeChangedSignal("EasterEggs"):Connect(function()
        if alive and eggPane.Visible then manager.eggMessage=nil manager.refreshEggs() end
    end)
    gui.Destroying:Connect(function() connection:Disconnect() end)
end

-- Loadouts keep independent builds. Profiles also include appearance/geometry.
do
    local function finite(value, fallback, low, high)
        local n=tonumber(value)
        if not n or n~=n or n==math.huge or n==-math.huge then return fallback end
        return math.clamp(n,low,high)
    end
    local function nameOf(value, profile)
        if type(value)~="string" then return nil end
        local name=value:match("^%s*(.-)%s*$")
        if #name<1 or #name>40 or name:find("[%c]") then return nil end
        if profile and not name:match("^[%w_-]+$") then return nil end
        return name
    end
    local function pack(build)
        local out={}
        for i,core in ipairs(data.CORES) do
            local item={enabled=build[i].enabled,paths={}}
            for p,path in ipairs(build[i].paths) do item.paths[tostring(p)]={enabled=path.enabled,level=path.level} end
            out[core.Name]=item
        end
        return out
    end
    local function unpackBuild(raw)
        local out={}
        for i,core in ipairs(data.CORES) do
            local item=type(raw)=="table" and raw[core.Name]
            item=type(item)=="table" and item or {}
            out[i]={enabled=item.enabled==true,paths={}}
            for p,path in ipairs(core.Paths) do
                local incoming=type(item.paths)=="table" and (item.paths[tostring(p)] or item.paths[p])
                incoming=type(incoming)=="table" and incoming or {}
                local level=math.floor(finite(incoming.level,1,0,#path.Values))
                out[i].paths[p]={enabled=incoming.enabled==true and level>0,level=level}
            end
        end
        return out
    end
    local function sorted(map)
        local names={}
        for name in pairs(map) do names[#names+1]=name end
        table.sort(names)
        return names
    end
    local function copyGeometry(raw)
        raw=type(raw)=="table" and raw or {}
        local zoom=finite(raw.zoom,0,0,125)
        return {width=finite(raw.width,805,600,1200),height=finite(raw.height,565,420,1000),
            zoom=zoom==0 and 0 or math.max(55,zoom),x=finite(raw.x,.5,0,1),y=finite(raw.y,.5,0,1)}
    end
    local folder="SkillTreeBuildUI/"..tostring(player.UserId or "Local")
    local disk=type(readfile)=="function" and type(writefile)=="function" and type(makefolder)=="function"
    local function readJson(path)
        if not disk then return nil end
        local ok,value=pcall(function() return HttpService:JSONDecode(readfile(path)) end)
        return ok and type(value)=="table" and value or nil
    end
    local function writeJson(path,value)
        if not disk then return false end
        return pcall(function()
            for _,dir in ipairs({"SkillTreeBuildUI",folder,folder.."/profiles"}) do
                if type(isfolder)~="function" or not isfolder(dir) then pcall(makefolder,dir) end
            end
            writefile(path,HttpService:JSONEncode(value))
        end)
    end
    manager.loadouts={["Loadout 1"]=pack(state),["Loadout 2"]=pack(state)}
    manager.active="Loadout 1"
    manager.names={}
    manager.auto=session.auto
    manager.profile="Default"
    manager.autoSaveEnabled=session.autoSaveEnabled~=false
    local lastSaved={}
    local autoSaveBound=false
    local autoSaveStopped=false
    local autoSaveWriting=false
    local deletedAutoSaveProfile
    local autoLoadCleared=session.autoLoadCleared==true
    manager.storage=disk and "Local storage ready." or "Session only. File APIs unavailable."
    local function stash() manager.loadouts[manager.active]=pack(state) end
    local function snapshot()
        stash()
        local builds={}
        for name,build in pairs(manager.loadouts) do builds[name]=pack(unpackBuild(build)) end
        local weather={}
        for _,name in ipairs(manager.weatherCatalog or {}) do if manager.weatherSelected[name] then weather[#weather+1]=name end end
        return {version=3,misc={update2={autoOmikuji=manager.update2.autoOmikuji,autoGift=manager.update2.autoGift},fishing={enabled=manager.fishing.enabled,advance=manager.fishing.advance,autoUpgrade=manager.fishing.autoUpgrade,upgradeChoices=manager.fishing.upgradeChoices,keepFish=manager.fishing.keepFish,keepRarities=manager.normalizeFishingRarities(manager.fishing.keepRarities)},bossPresets={regular=manager.bossPresets.regular,christmas=manager.bossPresets.christmas},remoteChristmas=manager.xmasBoss,silent=manager.exportSilent(),rareCards=manager.exportRare and manager.exportRare() or nil,eggESP=manager.eggESPEnabled==true,autoYamato=manager.autoYamato,autoGateway=manager.autoGateway,gatewayMinFloor=manager.gatewayMinFloor,gatewayChoice=manager.gatewayChoice,gatewayWebhook=manager.gatewayWebhook,weatherSelected=weather,weatherPotion=manager.exportWeatherPotion and manager.exportWeatherPotion() or nil,autoEndInfinite=manager.exportAutoEndInfinite and manager.exportAutoEndInfinite() or nil,autoTower=manager.exportAutoTower and manager.exportAutoTower() or nil,autoRaid=manager.exportAutoRaid and manager.exportAutoRaid() or nil,expedition=manager.exportExpedition and manager.exportExpedition() or nil},selections={mainMap=manager.bossViews.Bosses.map,miniMap=manager.bossViews["Mini Bosses"].map,category=manager.bossView.kind,eggGroup=manager.eggKey},bossKindsEnabled={Bosses=manager.bossKindsEnabled.Bosses,["Mini Bosses"]=manager.bossKindsEnabled["Mini Bosses"]},hideBossSyncUI=manager.hideBossSyncUI,hideBattleUI=manager.hideBattleUI,loadouts=builds,active=manager.active,theme=themeName,opacity=opacity,geometry=copyGeometry(geometry),boss=boss:exportConfig(),server={antiAfk=manager.serverOptions["Anti-AFK"],autoExecute=manager.serverOptions["Auto Execute After Hop"],autoReconnect=manager.serverOptions["Auto Reconnect"]}}
    end
    remember=function() session.current=snapshot() end
    local function message(value)
        manager.storage=value
        status.Text=value
        manager.ui.loadoutStatus.Text=value
        if manager.notify then manager.notify("Zenith", value, 3) end
        refreshManagers()
    end
    local function idle(requireStoppedBoss)
        if busy then message("Finish the current skill-tree request first.") return false end
        if requireStoppedBoss and (boss.running or boss.active) then message("Stop Auto Boss before loading a full config.") return false end
        return true
    end
    local function restore(raw)
        if type(raw)~="table" or (raw.version~=1 and raw.version~=2 and raw.version~=3) or type(raw.loadouts)~="table" then return false end
        local builds,count={},0
        for name,build in pairs(raw.loadouts) do
            if nameOf(name) and type(build)=="table" then
                builds[name]=pack(unpackBuild(build)) count=count+1
                if count>=64 then break end
            end
        end
        if count==0 then return false end
        manager.loadouts=builds
        manager.active=builds[raw.active] and raw.active or sorted(builds)[1]
        state=unpackBuild(builds[manager.active])
        manager.ui.loadoutName.Text=manager.active
        if raw.version<3 then
            themeName="Kamio Mint"
            opacity=0
        else
            themeName=themes[raw.theme] and raw.theme or "Kamio Mint"
            opacity=finite(raw.opacity,0,0,65)
        end
        geometry=copyGeometry(raw.geometry)
        local selections=type(raw.selections)=="table" and raw.selections or {}
        local maps={["All maps"]=true} for _,item in ipairs(manager.bossCatalog) do maps[item.Map]=true end
        manager.bossViews.Bosses.map=maps[selections.mainMap] and selections.mainMap or "All maps"
        manager.bossViews["Mini Bosses"].map=maps[selections.miniMap] and selections.miniMap or "All maps"
        manager.bossView=manager.bossViews[selections.category] or manager.bossViews.Bosses
        for _,group in ipairs(manager.eggGroups) do if group.Key==selections.eggGroup then manager.eggKey=group.Key break end end
        manager.autoYamato=type(raw.misc)=="table" and raw.misc.autoYamato==true
        local fishing=type(raw.misc)=="table" and raw.misc.fishing
        manager.fishing.enabled=type(fishing)=="table" and fishing.enabled==true
        manager.fishing.advance=type(fishing)=="table" and fishing.advance==true
        manager.fishing.autoUpgrade=type(fishing)=="table" and fishing.autoUpgrade==true
        manager.fishing.upgradeChoices=manager.normalizeFishingUpgradeChoices(type(fishing)=="table" and fishing.upgradeChoices or nil)
        manager.fishing.keepFish=type(fishing)=="table" and fishing.keepFish==true
        manager.fishing.keepRarities=manager.normalizeFishingRarities(type(fishing)=="table" and fishing.keepRarities or nil)
        if manager.importUpdate2 then manager.importUpdate2(type(raw.misc)=="table" and raw.misc.update2) end
        if manager.refreshFishing then manager.refreshFishing() end
        if manager.refreshYamato then manager.refreshYamato() end
        manager.autoGateway=type(raw.misc)=="table" and raw.misc.autoGateway==true
        manager.setGatewayMinFloor(tonumber(type(raw.misc)=="table" and raw.misc.gatewayMinFloor) or 0)
        manager.gatewayChoice=type(raw.misc)=="table" and type(raw.misc.gatewayChoice)=="string" and raw.misc.gatewayChoice or "Any"
        manager.gatewayWebhook=type(raw.misc)=="table" and type(raw.misc.gatewayWebhook)=="string" and raw.misc.gatewayWebhook or ""
        manager.ui.gatewayWebhook.Text=manager.gatewayWebhook
        manager.ui.weatherWebhook.Text=manager.gatewayWebhook
        if manager.restoreRare then manager.restoreRare(type(raw.misc)=="table" and raw.misc.rareCards) end
        manager.weatherSelected={}
        if type(raw.misc)=="table" and type(raw.misc.weatherSelected)=="table" then
            local allowed={}
            for _,name in ipairs(manager.weatherCatalog or {}) do allowed[name]=true end
            for _,name in ipairs(raw.misc.weatherSelected) do if allowed[name] then manager.weatherSelected[name]=true end end
        end
        if manager.refreshGateway then manager.refreshGateway() end
        if manager.refreshWeather then manager.refreshWeather() end
        local eggESP=type(raw.misc)=="table" and raw.misc.eggESP==true
        if manager.toggleEggESP and eggESP~=(manager.eggESPEnabled==true) then manager.toggleEggESP() end
        boss:importConfig(raw.boss)
        manager.hideBossSyncUI=raw.hideBossSyncUI==true or (raw.hideBossSyncUI==nil and raw.hideBattleUI==true)
        if manager.refreshBossSyncVisibility then manager.refreshBossSyncVisibility() end
        manager.hideBattleUI=raw.hideBattleUI==true
        if manager.refreshBattleVisibility then manager.refreshBattleVisibility() end
        local activeKinds=type(raw.bossKindsEnabled)=="table" and raw.bossKindsEnabled or {}
        manager.bossKindsEnabled.Bosses=activeKinds.Bosses==true
        manager.bossKindsEnabled["Mini Bosses"]=activeKinds["Mini Bosses"]==true
        manager.importBossPresets(type(raw.misc)=="table" and raw.misc.bossPresets)
        local remoteChristmas=type(raw.misc)=="table" and raw.misc.remoteChristmas
        for _,name in ipairs({"Father Christmas","Scourge of Christmas","Between Christmas Bosses"}) do
            manager.xmasBoss[name]=type(remoteChristmas)=="table" and remoteChristmas[name]==true
        end
        manager.refreshXmas()
        local silentConfig=type(raw.misc)=="table" and raw.misc.silent
        if type(silentConfig)=="table" and manager.silent then
            manager.silent.boss=silentConfig.boss~=false
            manager.silent.helpers=silentConfig.helpers~=false
            manager.silent.range=silentConfig.range~=false
            manager.silent.mode=silentConfig.mode=="top" and "top" or "climb"
            if type(silentConfig.caps)=="table" then
                for name in pairs(manager.silent.caps) do manager.silent.caps[name]=nil end
                for name,value in pairs(silentConfig.caps) do
                    local n=tonumber(value)
                    if n and n>=1 then manager.silent.caps[name]=math.floor(n) end
                end
            end
            local target=type(silentConfig.target)=="string" and silentConfig.target or "any"
            manager.silent.target=target
            local difficulty=type(silentConfig.difficulty)=="string" and silentConfig.difficulty or "Normal"
            local known=false
            for _,tier in ipairs(manager.silentTiers or {}) do if tier==difficulty then known=true break end end
            manager.silent.difficulty=known and difficulty or "Normal"
            if type(silentConfig.progress)=="table" then
                for name in pairs(manager.silent.progress) do
                    local saved=tonumber(silentConfig.progress[name])
                    if saved and saved>=1 then manager.silent.progress[name]=math.floor(saved) end
                end
            end
            local savedLosses={}
            if type(silentConfig.losses)=="table" then
                for name,tiers in pairs(silentConfig.losses) do
                    if manager.silentBosses[name] and type(tiers)=="table" then
                        local clean={}
                        for tierId,count in pairs(tiers) do
                            local n=tonumber(count)
                            local known=false
                            for _,tier in ipairs(manager.silentTiers) do if tier==tierId then known=true break end end
                            if known and n and n==n and n>=1 and n<math.huge then clean[tierId]=math.min(99,math.floor(n)) end
                        end
                        if next(clean) then savedLosses[name]=clean end
                    end
                end
            end
            manager.silent.losses=savedLosses
            manager.silent.lossWindow=tonumber(silentConfig.lossWindow)
        end
        if manager.refreshSilent then manager.refreshSilent() end

        if manager.restoreWeatherPotion then manager.restoreWeatherPotion(type(raw.misc)=="table" and raw.misc.weatherPotion) end
        if manager.restoreAutoEndInfinite then manager.restoreAutoEndInfinite(type(raw.misc)=="table" and raw.misc.autoEndInfinite) end
        if manager.restoreAutoTower then manager.restoreAutoTower(type(raw.misc)=="table" and raw.misc.autoTower) end
        if manager.restoreAutoRaid then manager.restoreAutoRaid(type(raw.misc)=="table" and raw.misc.autoRaid) end
        if manager.restoreExpedition then manager.restoreExpedition(type(raw.misc)=="table" and raw.misc.expedition) end
        if activeKinds.Bosses then manager.startBoss("Bosses") end
        if activeKinds["Mini Bosses"] then manager.startBoss("Mini Bosses") end
        if manager.refreshBoss then manager.refreshBoss() end
        local incoming=type(raw.server)=="table" and raw.server or {}
        manager.serverOptions["Anti-AFK"]=incoming.antiAfk==true
        manager.serverOptions["Auto Execute After Hop"]=incoming.autoExecute==true
        manager.serverOptions["Auto Reconnect"]=incoming.autoReconnect==true
        if manager.refreshServerServices then manager.refreshServerServices() end
        if render and resize then resize() applyAppearance() end
        return true
    end
    function manager.exportConfigClipboard()
        local encoded=HttpService:JSONEncode(snapshot())
        manager.ui.configTransfer.Text=encoded
        if type(setclipboard)~="function" then
            message("Config JSON is in the box. Clipboard API unavailable; copy it manually.")
            return false
        end
        local copied,err=pcall(setclipboard,encoded)
        if not copied then
            message("Clipboard copy failed: "..tostring(err))
            return false
        end
        message("Config JSON copied to clipboard.")
        return true
    end
    function manager.importConfigText()
        if not idle(true) then return false end
        local decoded,raw=pcall(function() return HttpService:JSONDecode(manager.ui.configTransfer.Text) end)
        if not decoded then message("Invalid JSON. Paste an exported config first.") return false end
        if not restore(raw) then message("Invalid or unsupported config data.") return false end
        deletedAutoSaveProfile=nil
        remember()
        refreshManagers()
        message(manager.autoSaveEnabled and "Config imported. Auto Save will persist it." or "Config imported for this session. Use SAVE to persist it.")
        return true
    end
    function manager.selectLoadout(name)
        if not idle() or not manager.loadouts[name] then return end
        stash()
        manager.active=name state=unpackBuild(manager.loadouts[name])
        manager.ui.loadoutName.Text=name
        render()
        status.Text="Selected "..name..". Apply when ready."
        manager.ui.loadoutStatus.Text=status.Text
    end
    function manager.createLoadout()
        if not idle() then return end
        local name=nameOf(manager.ui.loadoutName.Text)
        if not name then message("Use a loadout name (1-40 characters).") return end
        if manager.loadouts[name] then message("Name already exists. Select or rename it.") return end
        if #sorted(manager.loadouts)>=64 then message("Maximum 64 loadouts.") return end
        stash() manager.loadouts[name]=pack(state) manager.active=name
        render() message("Created "..name.." from the current build.")
    end
    function manager.renameLoadout()
        if not idle() then return end
        local name=nameOf(manager.ui.loadoutName.Text)
        if not name then message("Enter a valid loadout name.") return end
        if manager.loadouts[name] and name~=manager.active then message("Name already exists.") return end
        stash()
        local build=manager.loadouts[manager.active]
        manager.loadouts[manager.active]=nil manager.loadouts[name]=build manager.active=name
        render() message("Renamed to "..name..".")
    end
    function manager.deleteLoadout()
        if not idle() then return end
        if #sorted(manager.loadouts)<2 then message("Keep at least one loadout.") return end
        manager.loadouts[manager.active]=nil
        manager.active=sorted(manager.loadouts)[1] state=unpackBuild(manager.loadouts[manager.active])
        manager.ui.loadoutName.Text=manager.active
        render() message("Loadout deleted.")
    end
    local function profileName()
        return nameOf(manager.ui.profileName.Text,true)
    end
    local function addName(name) manager.names[name]=true end
    function manager.saveProfile()
        if not idle() then return false end
        local name=profileName()
        if not name then message("Profile name: letters, numbers, _ or -.") return false end
        local value=snapshot()
        if disk and not writeJson(folder.."/profiles/"..name..".json",value) then message("Save failed. Check local storage.") return false end
        session.profiles[name]=value addName(name) manager.profile=name
        manager.autoSaveProfile=name session.autoSaveProfile=name autoSaveBound=true
        lastSaved[name]=value deletedAutoSaveProfile=nil
        local indexed=not disk or writeJson(folder.."/index.json",sorted(manager.names))
        local automatic=not disk or writeJson(folder.."/autoload.json",{profile=name})
        if automatic then manager.auto=name session.auto=name autoLoadCleared=false session.autoLoadCleared=false end
        if manager.persistAutoSavePreferences then manager.persistAutoSavePreferences() end
        if not indexed or not automatic then lastSaved[name]=nil message("Saved "..name..". Index or Auto Load write failed.")
        else message((disk and "Saved: " or "Saved for this session: ")..name..". Auto Load set.") end
        remember()
        return true
    end
    function manager.loadProfile()
        if not idle(true) then return false end
        local name=profileName()
        if not name then message("Enter a valid profile name.") return false end
        local value
        if disk then value=readJson(folder.."/profiles/"..name..".json") else value=session.profiles[name] end
        if not restore(value) then message("Profile missing or invalid.") return false end
        addName(name) manager.profile=name
        manager.autoSaveProfile=name session.autoSaveProfile=name autoSaveBound=true
        lastSaved[name]=snapshot() deletedAutoSaveProfile=nil
        message("Loaded "..name..". No points spent.") remember()
        return true
    end
    function manager.deleteProfile()
        if not idle() then return end
        local name=profileName()
        if not name or not manager.names[name] then message("Select a saved profile.") return end
        if manager.auto==name then message("Clear Auto Load before deleting this profile.") return end
        if disk and (type(delfile)~="function" or not pcall(delfile,folder.."/profiles/"..name..".json")) then message("Delete failed or unavailable.") return end
        session.profiles[name]=nil manager.names[name]=nil lastSaved[name]=nil
        if manager.profile==name then deletedAutoSaveProfile=name end
        local indexed=not disk or writeJson(folder.."/index.json",sorted(manager.names))
        message(indexed and "Profile deleted." or "Deleted. Profile index write failed.")
    end
    function manager.setAutoProfile()
        if not idle() then return end
        local name=profileName()
        if not name or not manager.names[name] then message("Save the profile first.") return end
        if disk and not writeJson(folder.."/autoload.json",{profile=name}) then message("Auto Load write failed.") return end
        manager.auto=name session.auto=name autoLoadCleared=false session.autoLoadCleared=false
        if manager.persistAutoSavePreferences then manager.persistAutoSavePreferences() end
        message("Auto Load: "..name)
    end
    function manager.clearAutoProfile()
        if not idle() then return end
        if disk and not writeJson(folder.."/autoload.json",{}) then message("Auto Load write failed.") return end
        manager.auto=nil session.auto=nil autoLoadCleared=true session.autoLoadCleared=true
        if manager.persistAutoSavePreferences then manager.persistAutoSavePreferences() end
        message("Auto Load off.")
    end
    function manager.setDimension(key,value)
        geometry[key]=math.floor(finite(value,geometry[key],key=="width" and 600 or 420,key=="width" and 1200 or 1000))
        resize()
    end
    function manager.refreshGeometry()
        manager.ui.width.Text=tostring(math.floor(geometry.width))
        manager.ui.height.Text=tostring(math.floor(geometry.height))
        manager.ui.zoom.Text=geometry.zoom==0 and "Auto" or tostring(geometry.zoom).."%"
        manager.ui.scaleSelector.Text=manager.ui.zoom.Text..""
        for value,b in pairs(manager.ui.presets) do
            b.BackgroundColor3=value==geometry.zoom and C.selected or C.field
            b.TextColor3=value==geometry.zoom and C.accent or C.text
        end
    end
    function manager.chooseLoadout()
        local choices={} for _,name in ipairs(sorted(manager.loadouts)) do choices[#choices+1]={Id=name,Label=name} end
        manager.openChoice("Loadouts",choices,manager.active,manager.selectLoadout,manager.ui.loadoutSelector,"LoadoutOption_")
    end
    function manager.chooseProfile()
        local choices={} for _,name in ipairs(sorted(manager.names)) do choices[#choices+1]={Id=name,Label=name} end
        manager.openChoice("Profiles",choices,manager.profile,function(name)
            manager.ui.profileName.Text=name manager.profile=name refreshManagers()
        end,manager.ui.profileSelector,"ProfileOption_")
    end
    refreshManagers=function()
        if manager.refreshAutoSaveUI then manager.refreshAutoSaveUI() end
        manager.ui.storage.Text=manager.storage
        manager.ui.autoStatus.Text="Auto Load: "..(manager.auto or "Off")
        manager.ui.loadoutSelector.Text=manager.active..""
        manager.ui.profileSelector.Text=(manager.profile or "Select profile")..""
        manager.refreshGeometry()
    end
    local function same(a,b)
        if type(a)~=type(b) then return false end
        if type(a)~="table" then return a==b end
        for key,value in pairs(a) do if not same(value,b[key]) then return false end end
        for key in pairs(b) do if a[key]==nil then return false end end
        return true
    end
    manager.autoSaveProfile=nameOf(session.autoSaveProfile,true) or "Default"
    function manager.refreshAutoSaveUI()
        local enabled=manager.autoSaveEnabled
        manager.ui.autoSaveToggle:SetAttribute("ToggleState",enabled)
        manager.ui.autoSaveToggle.BackgroundColor3=enabled and C.accent or C.line
        manager.ui.autoSaveState.Text=enabled and "ON" or "OFF"
        manager.ui.autoSaveState.TextColor3=enabled and C.accent or C.muted
        manager.ui.autoSaveThumb.Position=UDim2.fromOffset(enabled and 23 or 3,3)
        manager.ui.autoSaveThumb.BackgroundColor3=C.panel
        if not enabled then manager.ui.autoSaveStatus.Text="Auto Save is off. Use SAVE to keep changes." end
    end
    function manager.persistAutoSavePreferences()
        session.autoSaveEnabled=manager.autoSaveEnabled session.autoSaveProfile=manager.autoSaveProfile
        session.autoLoadCleared=autoLoadCleared
        if not disk then return true end
        return writeJson(folder.."/autosave.json",{enabled=manager.autoSaveEnabled,profile=manager.autoSaveProfile,autoLoadCleared=autoLoadCleared})
    end
    function manager.toggleAutoSave()
        manager.autoSaveEnabled=not manager.autoSaveEnabled
        deletedAutoSaveProfile=nil
        manager.refreshAutoSaveUI()
        local saved=manager.persistAutoSavePreferences()
        if not saved then manager.ui.autoSaveStatus.Text="Auto Save preference write failed. Current toggle applies this session."
        elseif manager.autoSaveEnabled then manager.ui.autoSaveStatus.Text="Auto Save -> "..manager.autoSaveProfile.." / every 5 seconds." end
    end
    function manager.autoSaveTick()
        if autoSaveStopped or autoSaveWriting or not manager.autoSaveEnabled then return end
        local name=nameOf(manager.autoSaveProfile,true)
        if not name then manager.ui.autoSaveStatus.Text="Auto Save needs a valid profile. Save or load one first." return end
        if deletedAutoSaveProfile==name then manager.ui.autoSaveStatus.Text="Auto Save paused for deleted profile. Save/load another profile to continue." return end
        if not lastSaved[name] and manager.names[name] and not autoSaveBound then
            manager.ui.autoSaveStatus.Text="Load or SAVE "..name.." before Auto Save can update it." return
        end
        local value=snapshot()
        session.current=value
        if same(value,lastSaved[name]) then return end
        autoSaveWriting=true
        local ok,problem=pcall(function()
            assert(manager.persistAutoSavePreferences(),"preferences write failed")
            if disk then assert(writeJson(folder.."/profiles/"..name..".json",value),"profile write failed") end
            autoSaveBound=true
            session.profiles[name]=value addName(name)
            if disk then assert(writeJson(folder.."/index.json",sorted(manager.names)),"profile index write failed") end
            if not manager.auto and not autoLoadCleared then
                if disk then assert(writeJson(folder.."/autoload.json",{profile=name}),"Auto Load write failed") end
                manager.auto=name session.auto=name
            end
            lastSaved[name]=value
            manager.ui.autoSaveStatus.Text=(disk and "Auto saved: " or "Session saved: ")..name.." / "..os.date("%H:%M:%S")..(disk and "" or " / File APIs unavailable.")
            refreshManagers()
        end)
        autoSaveWriting=false
        if not ok then manager.ui.autoSaveStatus.Text="Auto Save failed; retry in 5s: "..tostring(problem) end
    end
    function manager.startAutoSave()
        manager.refreshAutoSaveUI()
        if type(task.delay)~="function" then manager.ui.autoSaveStatus.Text="Auto Save unavailable: task scheduler missing." return end
        local function pulse()
            if autoSaveStopped or not alive then return end
            local ok,problem=pcall(manager.autoSaveTick)
            if not ok then manager.ui.autoSaveStatus.Text="Auto Save failed; retry in 5s: "..tostring(problem) end
            if not autoSaveStopped and alive then task.delay(5,pulse) end
        end
        task.delay(5,pulse)
    end
    gui.Destroying:Connect(function() autoSaveStopped=true end)

    function manager.initialize()
        local prefs=readJson(folder.."/autosave.json")
        if prefs then
            if type(prefs.enabled)=="boolean" then manager.autoSaveEnabled=prefs.enabled session.autoSaveEnabled=prefs.enabled end
            manager.autoSaveProfile=nameOf(prefs.profile,true) or manager.autoSaveProfile
            autoLoadCleared=prefs.autoLoadCleared==true session.autoLoadCleared=autoLoadCleared
        end
        local index=readJson(folder.."/index.json")
        if index then for _,name in ipairs(index) do if nameOf(name,true) then addName(name) end end end
        for name in pairs(session.profiles) do if nameOf(name,true) then addName(name) end end
        if session.current then autoSaveBound=restore(session.current) and nameOf(session.autoSaveProfile,true)~=nil end
        local auto=readJson(folder.."/autoload.json")
        if auto then manager.auto=nameOf(auto.profile,true) session.auto=manager.auto end
        if manager.auto then
            manager.ui.profileName.Text=manager.auto
            manager.loadProfile()
        end
        manager.ui.loadoutName.Text=manager.active
        refreshManagers()
    end
end

local function getPlan()
    local plan, nodes = {}, 0
    for index, core in ipairs(data.CORES) do
        local config = state[index]
        if config.enabled then
            local targets, highest = {}, 0
            for p in ipairs(core.Paths) do
                local branch = config.paths[p]
                targets[p] = branch.enabled and branch.level or 0
                highest = math.max(highest, targets[p])
            end
            -- Validate from zero, so the same build works after reset.
            for _, gate in ipairs(core.Gates or {}) do
                if highest >= gate.At then
                    local count = 0
                    for _, level in ipairs(targets) do
                        if level >= gate.NeedIndex then count = count + 1 end
                    end
                    if count < gate.Count then
                        return nil, 0, ("%s: level %d needs %d paths at level %d (%d/%d).")
                            :format(core.Name, gate.At, gate.Count, gate.NeedIndex, count, gate.Count)
                    end
                end
            end
            table.insert(plan, core.Name)
            nodes = nodes + 1
            for level = 1, highest do
                for p, target in ipairs(targets) do
                    if level <= target then
                        table.insert(plan, ("%s.%d.%d"):format(core.Name, p, level))
                        nodes = nodes + 1
                    end
                end
            end
        end
    end
    return plan, nodes
end

local function updateSummary()
    local active, nodes = 0, 0
    for index, config in ipairs(state) do
        if config.enabled then
            active = active + 1
            nodes = nodes + 1
            for _, path in ipairs(config.paths) do
                if path.enabled then nodes = nodes + path.level end
            end
        end
        local b = tabButtons[index]
        if b then
            b.Text = (config.enabled and "[ON]  " or "[OFF]  ") .. data.CORES[index].Name
            b.BackgroundColor3 = selected == index and C.selected or C.side
            b.TextColor3 = selected == index and C.accent or C.muted
        end
    end
    local _, _, err = getPlan()
    summary.Text = ("%s | %d trees | %d nodes | %d points from empty.\n%s")
        :format(manager.active, active, nodes, nodes * (tonumber(data.COST) or 2), err or "Apply sends the selected build.")
    summary.TextColor3 = err and C.gold or C.text
    for name,b in pairs(nav.buttons) do
        local active=nav.page==name
        b.BackgroundColor3=active and C.selected or C.side
        b.TextColor3=active and C.accent or C.muted
        local caption=b:FindFirstChild("NavCaption")
        if caption then caption.TextColor3=active and C.selectedText or C.muted end
        local marker=b:FindFirstChild("SelectedMarker")
        if marker then marker.Visible=active end
        for _,part in ipairs(b:GetDescendants()) do if part.Name=="VectorStroke" then skin(part,"BackgroundColor3",active and "accent" or "muted") end end
    end
    for name,b in pairs(nav.subButtons) do
        b.BackgroundColor3=nav.skill==name and C.selected or C.field
        b.TextColor3=nav.skill==name and C.accent or C.muted
    end
    for name,b in pairs(nav.miscButtons) do
        b.BackgroundColor3=nav.misc==name and C.selected or C.field
        b.TextColor3=nav.misc==name and C.accent or C.muted
    end
end

render = function()
    selected=nav.page=="Auto Boss" and -3 or nav.page=="Misc" and -4 or nav.page=="Config" and -2 or nav.page=="Settings" and 0 or nav.skill=="Loadouts" and -1 or nav.core
    local isSkill=nav.page=="Skill Tree"
    local isBuild=isSkill and nav.skill=="Build"
    miscRoot.Visible=nav.page=="Misc"
    miscPane.Visible=nav.page=="Misc" and nav.misc=="NPCs"
    eggPane.Visible=nav.page=="Misc" and nav.misc=="Easter Eggs"
    automationPane.Visible=nav.page=="Misc" and nav.misc=="Automation"
    gatewayPane.Visible=nav.page=="Misc" and nav.misc=="Gateway"
    bossPane.Visible=nav.page=="Auto Boss"
    if manager.applyBossTab then manager.applyBossTab() end
    raidPane.Visible=nav.page=="Raid"
    weatherPane.Visible=nav.page=="Weather"
    manager.ui.guildPane.Visible=nav.page=="Guild"
    manager.ui.traitPane.Visible=nav.page=="Traits"
    manager.ui.fishingPane.Visible=nav.page=="Fishing"
    manager.ui.eventsPane.Visible=nav.page=="Events"
    infinitePane.Visible=nav.page=="Infinite"
    configPane.Visible=nav.page=="Config"
    appearancePane.Visible=nav.page=="Settings"
    skillRoot.Visible=isSkill
    skillBuild.Visible=isBuild
    pane.Visible=isBuild
    loadoutPane.Visible=isSkill and nav.skill=="Loadouts"
    treeMenu.Visible=false
    for _,obj in ipairs({summary,status,apply,resetApply,stop,clear}) do obj.Visible=isBuild end
    manager.closeChoice()
    layoutPages(window.Size.Y.Offset,window.Size.X.Offset)
    updateSummary()
    remember()
    refreshManagers()
    refreshBoss()
    if nav.page=="Misc" and nav.misc=="NPCs" and not manager.miscScanned then manager.scanNpcs() end
    if nav.page=="Misc" and nav.misc=="Easter Eggs" then manager.refreshEggs() end
    activeLoadout.Text="Loadout: "..manager.active
    headerTitle.Text=nav.page
    applySearch()
    if not isBuild then return end
    for _, child in ipairs(paths:GetChildren()) do
        if child:IsA("Frame") then child:Destroy() end
    end
    local core, config = data.CORES[selected], state[selected]
    title.Text = "Tree: "..core.Name..""

    enabledButton.Text = ""
    enabledButton.BackgroundColor3 = config.enabled and C.selected or C.field
    enabledKnob.Position = UDim2.fromOffset(config.enabled and 23 or 3, 3)
    enabledKnob.BackgroundColor3 = config.enabled and C.accent or C.muted
    description.Text = "Enable paths and set target levels. Root first."
    if core.Gates then
        description.Text = "Level 6: 4 paths at 5. Level 10: 3 paths at 9."
    end
    for p, branch in ipairs(core.Paths) do
        local branchIndex = p
        local chosen = config.paths[p]
        local maximum = #branch.Values
        local row = make("Frame", paths, {
            Size = UDim2.new(1, 0, 0, compact and 88 or 52), BackgroundColor3 = C.field,
            BorderSizePixel = 0, LayoutOrder = p,
        })
        round(row)
        local toggle = button(row, "", UDim2.fromOffset(6, 12), UDim2.fromOffset(44, 28), chosen.enabled and C.selected or C.panel)
        toggle.Name = "PathToggle"
        round(toggle, 14)
        local knob = make("Frame", toggle, {Position=UDim2.fromOffset(chosen.enabled and 20 or 4, 4), Size=UDim2.fromOffset(20, 20), BackgroundColor3=chosen.enabled and C.accent or C.muted, BorderSizePixel=0})
        round(knob, 10)
        local label = text(row, tostring(p) .. ". " .. branch.Name,
            UDim2.fromOffset(60, 4), compact and UDim2.new(1, -70, 0, 36) or UDim2.new(1, -290, 1, -8), 12)
        label.TextColor3 = chosen.enabled and C.text or C.muted
        local controlY = compact and 46 or 10
        local minus = button(row, "-", UDim2.new(1, -220, 0, controlY), UDim2.fromOffset(28, 32), C.panel)
        local input = make("TextBox", row, {
            Text = tostring(chosen.level), ClearTextOnFocus = false,
            Position = UDim2.new(1, -186, 0, controlY), Size = UDim2.fromOffset(38, 32),
            BackgroundColor3 = C.bg, BorderSizePixel = 0, TextColor3 = C.text,
            Font = Enum.Font.BuilderSansBold, TextSize = 14,
        })
        round(input, 5)
        text(row, "/ " .. maximum, UDim2.new(1, -142, 0, controlY), UDim2.fromOffset(35, 32), 12)
        local plus = button(row, "+", UDim2.new(1, -102, 0, controlY), UDim2.fromOffset(28, 32), C.panel)
        local maxButton = button(row, "MAX", UDim2.new(1, -68, 0, controlY), UDim2.fromOffset(60, 32), C.panel)
        local function setLevel(value)
            if busy then input.Text = tostring(chosen.level) return end
            chosen.level = math.clamp(math.floor(value), 0, maximum)
            chosen.enabled = chosen.level > 0
            if chosen.enabled then config.enabled = true end
            render()
        end
        toggle.Activated:Connect(function()
            if busy then return end
            local item = state[selected].paths[branchIndex]
            item.enabled = not item.enabled
            if item.enabled then
                item.level = math.max(1, item.level)
                config.enabled = true
            end
            render()
        end)
        minus.Activated:Connect(function() setLevel(chosen.level - 1) end)
        plus.Activated:Connect(function() setLevel(chosen.level + 1) end)
        maxButton.Activated:Connect(function() setLevel(maximum) end)
        input.FocusLost:Connect(function()
            setLevel(tonumber(input.Text) or chosen.level)
        end)
    end
    updateSummary()
end

title.Activated:Connect(function()
    local choices={} for index,core in ipairs(data.CORES) do choices[#choices+1]={Id=tostring(index),Label=core.Name} end
    manager.openChoice("Skill tree",choices,tostring(nav.core),function(value)
        if busy then return end
        nav.page="Skill Tree" nav.skill="Build" nav.core=tonumber(value) selected=nav.core render()
    end,title,"TreeOption_")
end)
nav.groups = {
    {name="FARMING", tabs={"Auto Boss","Raid","Infinite"}},
    {name="WORLD", tabs={"Guild","Weather","Fishing","Events","Traits"}},
    {name="SYSTEM", tabs={"Skill Tree","Misc","Config","Settings"}},
}
local navCaptionLabels={["Auto Boss"]="Boss"}
local navGlyphKinds={["Auto Boss"]="Boss",Raid="Dungeon",Infinite="Infinite",Guild="Guild",Weather="EX",Fishing="Fishing",Events="Boss",Traits="Hardcore",["Skill Tree"]="EX",Misc="Hunt",Config="Config",Settings="Settings"}
local function arrangeRail()
    local y=4
    for _,group in ipairs(nav.groups) do
        if group.header then
            group.header.Position=UDim2.fromOffset(12,y)
            group.header.Text=group.name
            if group.arrow then group.arrow.Text=group.closed and ">" or "v" end
            y=y+24
        end
        for _,name in ipairs(group.tabs) do
            local b=nav.buttons[name]
            if b then
                b.Visible=not group.closed
                b.Position=UDim2.fromOffset(10,y)
                if b.Visible then y=y+38 end
            end
        end
        y=y+8
    end
    rail.CanvasSize=UDim2.new(0,0,0,y)
end
for _,group in ipairs(nav.groups) do
    local headerButton=make("TextButton",rail,{
        Name="NavGroup_"..group.name,Text=group.name,Size=UDim2.fromOffset(150,22),Position=UDim2.fromOffset(12,0),
        BackgroundTransparency=1,BorderSizePixel=0,Font=Enum.Font.BuilderSansBold,TextSize=10,TextColor3=C.muted,
        TextXAlignment=Enum.TextXAlignment.Left,AutoButtonColor=false,TextTruncate=Enum.TextTruncate.AtEnd,
    })
    local groupArrow=text(headerButton,"v",UDim2.fromOffset(134,0),UDim2.fromOffset(14,22),10)
    groupArrow.Name="GroupArrow" groupArrow.TextXAlignment=Enum.TextXAlignment.Right groupArrow.TextWrapped=false
    group.header=headerButton group.arrow=groupArrow
    headerButton.Activated:Connect(function()
        group.closed=not group.closed
        arrangeRail()
    end)
    for _,name in ipairs(group.tabs) do
        local pageName=name
        local b=button(rail,"",UDim2.fromOffset(10,0),UDim2.fromOffset(160,34),C.side)
        b.Name="MainNav_"..name
        local edge=b:FindFirstChild("ButtonOutline")
        if edge then edge:Destroy() end
        local marker=make("Frame",b,{Name="SelectedMarker",Position=UDim2.fromOffset(0,7),Size=UDim2.fromOffset(3,20),BackgroundColor3=C.accent,BorderSizePixel=0,Visible=false})
        round(marker,2)
        local navGlyph=vortexIcon(b,navGlyphKinds[name] or "Config",18,"muted")
        navGlyph.Name="NavIcon" navGlyph.Position=UDim2.fromOffset(12,8)
        local caption=text(b,navCaptionLabels[name] or name,UDim2.fromOffset(42,0),UDim2.fromOffset(112,34),13)
        caption.Name="NavCaption" caption.TextWrapped=false caption.TextTruncate=Enum.TextTruncate.AtEnd
        caption.TextColor3=C.muted
        nav.buttons[name]=b
        b.BackgroundColor3=C.side
        b.Activated:Connect(function() navigate(pageName) end)
        b.MouseEnter:Connect(function() if nav.page~=pageName then tint(b,{BackgroundColor3=Color3.fromRGB(26,28,34)}) end end)
        b.MouseLeave:Connect(function() tint(b,{BackgroundColor3=nav.page==pageName and C.selected or C.side}) end)
    end
end
arrangeRail()
for index,name in ipairs({"Build","Loadouts"}) do
    local section=name
    local b=button(skillTabs,name,UDim2.fromOffset(10+(index-1)*104,4),UDim2.fromOffset(96,30))
    b.Name="SkillNav_"..name
    nav.subButtons[name]=b
    b.Activated:Connect(function() nav.page="Skill Tree" nav.skill=section render() end)
end
for index,name in ipairs({"NPCs","Easter Eggs","Automation","Gateway"}) do
    local section=name
    local b=button(miscTabs,name,UDim2.new((index-1)/4,6,0,4),UDim2.new(1/4,-12,0,30))
    b.Name="MiscNav_"..name nav.miscButtons[name]=b
    b.Activated:Connect(function() nav.page="Misc" nav.misc=section render() end)
end
navigate=function(page)
    if not nav.buttons[page] then return end
    nav.page=page
    if page=="Traits" and manager.loadTraitCards then manager.loadTraitCards() end
    bossPane.CanvasPosition=Vector2.new(0,0)
    search.Text=""
    render()
end

refreshAppearance = function()
    for name, b in pairs(themeButtons) do
        b.BackgroundColor3 = name == themeName and C.selected or C.field
        b.TextColor3 = name == themeName and C.accent or C.text
    end
    if manager.refreshYamato then manager.refreshYamato() end
    if manager.refreshGateway then manager.refreshGateway() end
    if manager.refreshServerServices then manager.refreshServerServices() end
    manager.ui.themeSelector.Text=themeName..""
    opacityValue.Text = tostring(opacity) .. "%"
    badge.TextColor3 = busy and C.gold or C.green
    render()
end
enabledButton.Activated:Connect(function()
    if busy or selected <= 0 then return end
    state[selected].enabled = not state[selected].enabled
    render()
end)
clear.Activated:Connect(function()
    if busy or nav.page~="Skill Tree" or nav.skill~="Build" then return end
    for _, config in ipairs(state) do
        config.enabled = false
        for _, branch in ipairs(config.paths) do branch.enabled = false end
    end
    render()
end)

local function run(withReset)
    if busy or nav.page~="Skill Tree" or nav.skill~="Build" then return end
    local plan, _, err = getPlan()
    if not plan then status.Text = err return end
    if #plan == 0 then status.Text = "Select a tree or path first." return end
    busy, cancelled = true, false
    badge.Text = "RUNNING"
    badge.TextColor3 = C.gold
    apply.Text, resetApply.Text = "RUNNING...", "RUNNING..."
    task.spawn(function()
        local sent, rejected = 0, 0
        local function invoke(action, node)
            if cancelled or not alive then return false end
            local ok, result, detail = pcall(function()
                if node then return remote:InvokeServer(action, node) end
                return remote:InvokeServer(action)
            end)
            print("[animecardzenith]", action, node or "", "pcall:", ok, "response:", result, detail)
            if not alive then return false end
            if not ok then
                status.Text = "Request failed: " .. tostring(result)
                return false
            end
            -- The server contract is unavailable: report replies without assuming purchases.
            local refused = result == false or (type(result) == "table" and (result.success == false or result.ok == false))
            if refused then rejected = rejected + 1 end
            if action == "reset" and refused then
                status.Text = "Reset rejected: " .. tostring(detail or result)
                return false
            end
            task.wait(0.3)
            return true
        end
        local function execute()
            if withReset then
                status.Text = "Resetting..."
                if not invoke("reset") then return end
                task.wait(0.5)
            end
            for index, node in ipairs(plan) do
                if cancelled or not alive then break end
                status.Text = ("Sending %d/%d: %s"):format(index, #plan, node)
                if not invoke("buyTo", node) then return end
                sent = sent + 1
            end
            if alive then
                status.Text = ("%s Sent %d/%d requests; %d rejected. Check the tree or console.")
                    :format(cancelled and "Stopped." or "Finished.", sent, #plan, rejected)
            end
        end
        local ok, problem = pcall(execute)
        busy = false
        if alive then
            badge.Text = boss.running and "AUTO BOSS" or "READY"
            badge.TextColor3 = boss.running and C.gold or C.green
            apply.Text, resetApply.Text = "APPLY BUILD", "RESET + APPLY"
            if not ok then status.Text = "Error: " .. tostring(problem) end
        end
    end)
end
apply.Activated:Connect(function() run(false) end)
resetApply.Activated:Connect(function() run(true) end)
stop.Activated:Connect(function()
    if nav.page~="Skill Tree" or nav.skill~="Build" then return end
    if busy then
        cancelled = true
        status.Text = "Stopping after the pending request."
    end
end)
minimize.Activated:Connect(function() manager.closeChoice() treeMenu.Visible=false setWindow(false) end)
restore.Activated:Connect(function() setWindow(true) end)
close.Activated:Connect(askExit)
gui.Destroying:Connect(function() remember() alive = false cancelled = true end)

do
    local dismiss=make("TextButton",window,{Name="ChoiceDismiss",Text="",Size=UDim2.fromScale(1,1),BackgroundColor3=Color3.fromRGB(0,0,0),BackgroundTransparency=.6,BorderSizePixel=0,Visible=false,ZIndex=90,AutoButtonColor=false})
    local popup=make("Frame",window,{Name="ChoiceMenu",Size=UDim2.fromOffset(380,340),BackgroundColor3=C.panel,BorderSizePixel=0,Visible=false,ZIndex=91})
    round(popup,12)
    make("UIStroke",popup,{Thickness=1,Transparency=.35,Color=C.accent})
    local heading=text(popup,"Select",UDim2.fromOffset(12,2),UDim2.new(1,-65,0,32),13) heading.ZIndex=92
    local closeMenu=button(popup,"Close",UDim2.new(1,-62,0,5),UDim2.fromOffset(54,28)) closeMenu.Name="CloseDropdown" closeMenu.ZIndex=93
    local search=field(popup,"DropdownSearch","",UDim2.fromOffset(10,38),UDim2.new(1,-20,0,30))
    search.PlaceholderText="Search..." search.ZIndex=93
    local toolbar=make("Frame",popup,{Name="MultiSelectToolbar",Position=UDim2.fromOffset(10,74),Size=UDim2.new(1,-20,0,30),BackgroundTransparency=1,Visible=false,ZIndex=92})
    local all=button(toolbar,"Select all",UDim2.new(),UDim2.new(.5,-3,1,0)) all.Name="SelectAllOptions" all.ZIndex=93
    local none=button(toolbar,"Deselect all",UDim2.new(.5,3,0,0),UDim2.new(.5,-3,1,0)) none.Name="DeselectAllOptions" none.ZIndex=93
    local options=make("ScrollingFrame",popup,{Name="DropdownOptions",Position=UDim2.fromOffset(10,74),Size=UDim2.new(1,-20,1,-84),BackgroundTransparency=1,CanvasSize=UDim2.new(),AutomaticCanvasSize=Enum.AutomaticSize.Y,ScrollBarThickness=4,BorderSizePixel=0,ZIndex=92})
    make("UIListLayout",options,{Padding=UDim.new(0,4),SortOrder=Enum.SortOrder.LayoutOrder})
    local active
    local function selected()
        local current=active and active.current
        if type(current)=="function" then local ok,value=pcall(current) return ok and type(value)=="table" and value or {} end
        return {}
    end
    local function paint()
        if not active then return end
        local picked=selected()
        for _,child in ipairs(options:GetChildren()) do
            local id=child:GetAttribute("ChoiceId")
            if id then
                local checked=active.multi and picked[id] or (not active.multi and active.current==id)
                child:SetAttribute("Selected",checked==true)
                child.BackgroundColor3=checked and C.selected or C.field
                child.TextColor3=checked and C.accent or C.text
                child.Text=(active.multi and (checked and "[x]  " or "[ ]  ") or "")..child:GetAttribute("ChoiceLabel")
            end
        end
    end
    local function renderOptions()
        for _,child in ipairs(options:GetChildren()) do if child:IsA("TextButton") or child:IsA("TextLabel") then child:Destroy() end end
        if not active then return end
        local query=tostring(search.Text):lower() local count=0
        for index,item in ipairs(active.choices) do
            local id,label=item.Id,tostring(item.Label)
            if label:lower():find(query,1,true) then
                count=count+1
                local b=button(options,label,UDim2.new(),UDim2.new(1,-6,0,32))
                b.Name=active.prefix..id b.LayoutOrder=index b.ZIndex=93
                b.TextXAlignment=Enum.TextXAlignment.Left
                make("UIPadding",b,{PaddingLeft=UDim.new(0,10),PaddingRight=UDim.new(0,8)})
                b:SetAttribute("ChoiceId",id) b:SetAttribute("ChoiceLabel",label)
                b.Activated:Connect(function()
                    local data=active if not data then return end
                    if data.multi then
                        local picked=selected() local values={}
                        for _,choice in ipairs(data.choices) do if (choice.Id==id and not picked[id]) or (choice.Id~=id and picked[choice.Id]) then values[#values+1]=choice.Id end end
                        data.callback(values) paint()
                    else manager.closeChoice() data.callback(id) end
                end)
            end
        end
        if count==0 then local label=text(options,"No matching options",UDim2.new(),UDim2.new(1,-6,0,32),12) label.ZIndex=93 end
        paint()
    end
    manager.closeChoice=function()
        active=nil popup.Visible=false dismiss.Visible=false
        for _,child in ipairs(options:GetChildren()) do if child:IsA("TextButton") or child:IsA("TextLabel") then child:Destroy() end end
        pcall(function() if UIS:GetFocusedTextBox()==search then search:ReleaseFocus() end end)
    end
    dismiss.Activated:Connect(manager.closeChoice) closeMenu.Activated:Connect(manager.closeChoice)
    search:GetPropertyChangedSignal("Text"):Connect(renderOptions)
    all.Activated:Connect(function() if not active or not active.multi then return end local values={} for _,choice in ipairs(active.choices) do values[#values+1]=choice.Id end active.callback(values) paint() end)
    none.Activated:Connect(function() if active and active.multi then active.callback({}) paint() end end)
    manager.openChoice=function(caption,choices,current,callback,anchor,optionPrefix,multi)
        manager.closeChoice()
        heading.Text=caption search.Text=""
        local w=math.min(400,window.Size.X.Offset-24)
        local h=math.min(multi and 360 or 315,window.Size.Y.Offset-24)
        local x=(window.Size.X.Offset-w)/2 local y=math.max(12,math.min(90,window.Size.Y.Offset-h-12))
        if anchor and anchor.AbsolutePosition and anchor.AbsoluteSize and window.AbsolutePosition then
            x=math.clamp((anchor.AbsolutePosition.X-window.AbsolutePosition.X)/scale.Scale,12,math.max(12,window.Size.X.Offset-w-12))
            local below=(anchor.AbsolutePosition.Y-window.AbsolutePosition.Y+anchor.AbsoluteSize.Y)/scale.Scale+6
            y=math.clamp(below+h<=window.Size.Y.Offset-12 and below or below-h-anchor.AbsoluteSize.Y/scale.Scale-12,12,math.max(12,window.Size.Y.Offset-h-12))
        end
        popup.Size=UDim2.fromOffset(w,h) popup.Position=UDim2.fromOffset(x,y)
        toolbar.Visible=multi==true
        options.Position=UDim2.fromOffset(10,multi and 110 or 74)
        options.Size=UDim2.new(1,-20,1,multi and -120 or -84)
        active={choices=choices,current=current,callback=callback,multi=multi==true,prefix=optionPrefix or "DifficultyOption_"}
        options.CanvasPosition=Vector2.new(0,0)
        dismiss.Visible=true popup.Visible=true renderOptions()
    end
end

local resizeHandle=button(window,"/",UDim2.new(1,-24,1,-22),UDim2.fromOffset(18,18))
resizeHandle.Name="ResizeHandle"
resizeHandle.BackgroundTransparency=1
resizeHandle.TextColor3=C.muted
do
    local edge=resizeHandle:FindFirstChild("ButtonOutline")
    if edge then edge:Destroy() end
end
-- Drag the title bar or resize handle with mouse or touch.
local dragging, dragStart, startPosition, dragInput
local resizing, resizeStart, resizeWidth, resizeHeight, resizeInput
local connections = {}
table.insert(connections, UIS.InputBegan:Connect(function(input, used)
    if used or UIS:GetFocusedTextBox() or shade.Visible then return end
    if input.KeyCode == Enum.KeyCode.RightShift then
        manager.closeChoice() treeMenu.Visible=false
        setWindow(not window.Visible)
    elseif input.KeyCode == Enum.KeyCode.F4 then
        gui:SetAttribute("ShowKeybinds", not gui:GetAttribute("ShowKeybinds"))
    elseif input.KeyCode == Enum.KeyCode.Slash and window.Visible then
        search:CaptureFocus()
    end
end))
header.InputBegan:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
        dragging, dragStart, startPosition = true, input.Position, window.Position
        if input.UserInputType == Enum.UserInputType.Touch then dragInput = input end
    end
end)
resizeHandle.InputBegan:Connect(function(input)
    if input.UserInputType==Enum.UserInputType.MouseButton1 or input.UserInputType==Enum.UserInputType.Touch then
        resizing=true resizeStart=input.Position resizeWidth=geometry.width resizeHeight=geometry.height
        if input.UserInputType==Enum.UserInputType.Touch then resizeInput=input end
    end
end)
table.insert(connections, UIS.InputChanged:Connect(function(input)
    if resizing and (input.UserInputType==Enum.UserInputType.MouseMovement or input==resizeInput) then
        local delta=input.Position-resizeStart
        geometry.width=math.clamp(math.floor(resizeWidth+delta.X/scale.Scale),600,1200)
        geometry.height=math.clamp(math.floor(resizeHeight+delta.Y/scale.Scale),420,1000)
        resize()
        return
    end
    if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input == dragInput) then
        local delta = input.Position - dragStart
        local camera = workspace.CurrentCamera
        if not camera then return end
        local view = camera.ViewportSize
        local halfW, halfH = window.Size.X.Offset * scale.Scale / 2, window.Size.Y.Offset * scale.Scale / 2
        window.Position = UDim2.fromOffset(
            math.clamp(startPosition.X.Scale * view.X + startPosition.X.Offset + delta.X, halfW, view.X - halfW),
            math.clamp(startPosition.Y.Scale * view.Y + startPosition.Y.Offset + delta.Y, halfH, view.Y - halfH))
        geometry.x=math.clamp((window.Position.X.Offset-halfW)/math.max(1,view.X-2*halfW),0,1)
        geometry.y=math.clamp((window.Position.Y.Offset-halfH)/math.max(1,view.Y-2*halfH),0,1)
    end
end))
table.insert(connections, UIS.InputEnded:Connect(function(input)
    if input.UserInputType==Enum.UserInputType.MouseButton1 or input==resizeInput then
        resizing,resizeInput=false,nil
        remember()
    end
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input == dragInput then
        dragging, dragInput = false, nil
        remember()
    end
end))
layoutPages=function(height,width)
    local buildHeight=height-122
    local reserve=compact and 220 or 154
    pane.Position=UDim2.fromOffset(10,0)
    pane.Size=UDim2.new(1,-20,0,math.max(100,buildHeight-reserve))
    summary.Position=UDim2.fromOffset(12,buildHeight-(compact and 212 or 148))
    summary.Size=UDim2.new(1,-24,0,compact and 56 or 42)
    status.Position=UDim2.fromOffset(12,buildHeight-(compact and 152 or 102))
    status.Size=UDim2.new(1,-24,0,compact and 48 or 36)
    if compact then
        apply.Position=UDim2.fromOffset(12,buildHeight-96)
        resetApply.Position=UDim2.new(.5,6,0,buildHeight-96)
        stop.Position=UDim2.fromOffset(12,buildHeight-52)
        clear.Position=UDim2.new(.5,6,0,buildHeight-52)
        for _,b in ipairs({apply,resetApply,stop,clear}) do b.Size=UDim2.new(.5,-18,0,36) end
    else
        for index,b in ipairs({apply,resetApply,stop,clear}) do
            b.Position=UDim2.new((index-1)/4,12-(index-1)*4,0,buildHeight-56)
            b.Size=UDim2.new(.25,-12,0,36)
        end
    end
end

applySearch=function()
    local hidden=manager.ui.searchRowsHidden
    if hidden then
        for _,row in ipairs(hidden) do
            if row.Parent then row.Visible=true end
        end
    end
    manager.ui.searchRowsHidden={}
    local query=tostring(search.Text or ""):lower():match("^%s*(.-)%s*$")
    if query=="" then return end
    local active={}
    if nav.page=="Auto Boss" then active[bossPane]=true
    elseif nav.page=="Raid" then active[raidPane]=true
    elseif nav.page=="Guild" then active[manager.ui.guildPane]=true
    elseif nav.page=="Weather" then active[weatherPane]=true
    elseif nav.page=="Infinite" then active[infinitePane]=true
    elseif nav.page=="Fishing" then active[manager.ui.fishingPane]=true
    elseif nav.page=="Events" then active[manager.ui.eventsPane]=true
    elseif nav.page=="Traits" then active[manager.ui.traitPane]=true
    elseif nav.page=="Misc" then
        if nav.misc=="NPCs" then active[miscPane]=true
        elseif nav.misc=="Easter Eggs" then active[eggPane]=true
        elseif nav.misc=="Automation" then active[automationPane]=true
        elseif nav.misc=="Gateway" then active[gatewayPane]=true
        end
    elseif nav.page=="Config" then active[configPane]=true
    elseif nav.page=="Settings" then active[appearancePane]=true
    elseif nav.page=="Skill Tree" then active[skillRoot]=true
    end
    local hiddenRows=manager.ui.searchRowsHidden
    for _,row in ipairs(body:GetDescendants()) do
        if row:GetAttribute("SearchRow") and row.Visible then
            local inside=false
            local parent=row.Parent
            while parent and parent~=body do
                if active[parent] then inside=true break end
                parent=parent.Parent
            end
            if inside then
                local parts={}
                for _,item in ipairs(row:GetDescendants()) do
                    if item:IsA("TextLabel") or item:IsA("TextButton") then
                        parts[#parts+1]=item.Text
                    elseif item:IsA("TextBox") then
                        parts[#parts+1]=item.Text.." "..tostring(item.PlaceholderText)
                    end
                end
                if not table.concat(parts," "):lower():find(query,1,true) then
                    row.Visible=false
                    hiddenRows[#hiddenRows+1]=row
                end
            end
        end
    end
end

resize = function()
    local camera = workspace.CurrentCamera
    if camera then
        local size = camera.ViewportSize
        local wasCompact = compact
        compact = size.X < 680
        local width = compact and math.min(geometry.width,math.max(260,size.X-16)) or geometry.width
        local height = compact and math.max(650,geometry.height) or geometry.height
        window.Size = UDim2.fromOffset(width, height)
        local fit=math.min((size.X-16)/width,(size.Y-16)/height)
        local zoom=geometry.zoom==0 and (UIS.TouchEnabled and .8 or 1) or geometry.zoom/100
        scale.Scale=math.max(.01,math.min(fit,math.min(1,fit)*zoom))
        local actualW,actualH=width*scale.Scale,height*scale.Scale
        window.Position=UDim2.fromOffset(actualW/2+(size.X-actualW)*geometry.x,actualH/2+(size.Y-actualH)*geometry.y)
        badge.Visible = not compact
        resizeHandle.Visible=not compact
        manager.closeChoice()
        layoutPages(height,width)
        manager.refreshGeometry()
        remember()
        if compact ~= wasCompact then render() end
    end
end
local cameraConnection
local function watchCamera()
    if cameraConnection then cameraConnection:Disconnect() end
    if workspace.CurrentCamera then
        cameraConnection = workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(resize)
    end
    resize()
end
table.insert(connections, workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(watchCamera))
gui.Destroying:Connect(function()
    for _, connection in ipairs(connections) do connection:Disconnect() end
    if cameraConnection then cameraConnection:Disconnect() end
end)

do
    local enabled=false
    local generation=0
    local markers={}
    local function clear()
        for _,entry in ipairs(markers) do entry.gui:Destroy() entry.anchor:Destroy() end
        markers={}
    end
    local function resolve(path)
        local target=workspace
        for _,name in ipairs(path or {}) do target=target and target:FindFirstChild(name) end
        return target
    end
    local function refresh()
        local root=player.Character and player.Character:FindFirstChild("HumanoidRootPart")
        for _,entry in ipairs(markers) do
            local target=resolve(entry.item.AnchorPath) or resolve(entry.item.Path)
            local ok,point=pcall(function()
                if target and target:IsA("BasePart") then return target.Position end
                return Vector3.new(table.unpack(entry.item.Position))
            end)
            if ok then
                entry.anchor.Position=point
                local distance=root and math.floor((root.Position-point).Magnitude)
                entry.label.Text=entry.item.Label..(distance and ("  ["..distance.."m]") or "")..(target and "" or "  [saved]")
            end
        end
    end
    manager.toggleEggESP=function()
        enabled=not enabled generation=generation+1
        manager.eggESPEnabled=enabled
        manager.ui.eggEspButton.Text="Easter Egg ESP: "..(enabled and "ON" or "OFF")
        manager.ui.eggEspButton:SetAttribute("ToggleState",enabled)
        clear()
        if not enabled then return end
        for _,group in ipairs(manager.eggGroups) do
            for _,item in ipairs(group.Points) do
                local anchor=Instance.new("Part")
                anchor.Name="EggESPAnchor" anchor.Size=Vector3.new(.1,.1,.1)
                anchor.Anchored=true anchor.CanCollide=false anchor.CanTouch=false anchor.CanQuery=false anchor.Transparency=1
                anchor.Parent=workspace
                local billboard=make("BillboardGui",gui,{Name="EggESP_"..group.Key.."_"..item.Id,Adornee=anchor,AlwaysOnTop=true,Size=UDim2.fromOffset(230,42),StudsOffset=Vector3.new(0,2,0),MaxDistance=100000})
                local label=text(billboard,item.Label,UDim2.new(),UDim2.fromScale(1,1),13)
                label.TextColor3=C.accent label.TextStrokeColor3=Color3.fromRGB(0,0,0) label.TextStrokeTransparency=.15
                label.TextXAlignment=Enum.TextXAlignment.Center
                markers[#markers+1]={anchor=anchor,gui=billboard,label=label,item=item}
            end
        end
        local token=generation
        local function pulse()
            if not alive or not enabled or token~=generation then return end
            refresh()
            task.delay(.5,pulse)
        end
        pulse()
    end
    gui.Destroying:Connect(function() enabled=false generation=generation+1 clear() end)
end

do
    local ok,teleport=pcall(function() return game:GetService("TeleportService") end)
    local teleports=ok and teleport or nil
    local connections={}
    local busyHop=false
    local queued=false
    local lastReconnect=-math.huge
    local reconnects=0
    local monitorToken=0
    session.visitedServers=type(session.visitedServers)=="table" and session.visitedServers or {}
    local visited=session.visitedServers
    local function show(message)
        if alive then manager.ui.serverStatus.Text=message end
    end
    local function stopRuns()
        cancelled=true
        manager.stopBoss()
        remember()
    end
    local function join(id)
        assert(teleports,"TeleportService unavailable")
        stopRuns()
        teleports:TeleportToPlaceInstance(game.PlaceId,id,player)
    end
    function manager.rejoinServer()
        local success,err=pcall(function() join(game.JobId) end)
        show(success and "Rejoin requested." or ("Rejoin failed: "..tostring(err)))
    end
    function manager.copyServerId()
        if type(setclipboard)~="function" then show("Clipboard unavailable. Job ID: "..tostring(game.JobId)) return end
        local success=pcall(setclipboard,tostring(game.JobId))
        show(success and "Server ID copied." or "Clipboard failed.")
    end
    function manager.hopServer()
        if busyHop then return end
        busyHop=true show("Searching public servers...")
        task.spawn(function()
            local success,err=pcall(function()
                assert(teleports,"TeleportService unavailable")
                local pool,seen,cursors={},{},{}
                local cursor
                for page=1,3 do
                    if not alive then return end
                    local url="https://games.roblox.com/v1/games/"..tostring(game.PlaceId).."/servers/Public?sortOrder=Asc&excludeFullGames=true&limit=100"
                    if cursor then url=url.."&cursor="..HttpService:UrlEncode(cursor) end
                    local client=request or http_request or (type(syn)=="table" and syn.request)
                    local body
                    if type(client)=="function" then
                        local response=client({Url=url,Method="GET"})
                        assert(type(response)=="table" and tonumber(response.StatusCode)==200,"Server list request failed")
                        body=response.Body
                    else body=game:HttpGet(url) end
                    local data=HttpService:JSONDecode(body)
                    assert(type(data)=="table" and type(data.data)=="table","Invalid server list")
                    for _,server in ipairs(data.data) do
                        local id=server.id local count=tonumber(server.playing) local cap=tonumber(server.maxPlayers)
                        if type(id)=="string" and id~="" and id~=game.JobId and not seen[id] and count and cap and count>=0 and count<cap then
                            seen[id]=true
                            pool[#pool+1]={id=id,count=count,ping=tonumber(server.ping) or math.huge,visited=visited[id]~=nil}
                        end
                    end
                    cursor=data.nextPageCursor
                    if #pool>=20 or type(cursor)~="string" or cursor=="" or cursors[cursor] then break end
                    cursors[cursor]=true
                end
                assert(#pool>0,"No other available server found")
                table.sort(pool,function(a,b)
                    if a.visited~=b.visited then return not a.visited end
                    if a.count~=b.count then return a.count<b.count end
                    return a.ping<b.ping
                end)
                if not alive then return end
                local best=pool[1]
                visited[tostring(game.JobId)]=os.time() visited[best.id]=os.time()
                local ids={} for id,time in pairs(visited) do ids[#ids+1]={id=id,time=time} end
                table.sort(ids,function(a,b) return a.time>b.time end)
                for index=21,#ids do visited[ids[index].id]=nil end
                show("Joining server with "..best.count.." players. Ping is an estimate.")
                join(best.id)
            end)
            if not success then show("Hop failed: "..tostring(err)) end
            if alive then task.delay(15,function() busyHop=false end) else busyHop=false end
        end)
    end
    function manager.refreshServerServices()
        for key,b in pairs(manager.ui.serverToggles) do
            local on=manager.serverOptions[key]==true local parts=manager.ui.serverToggleParts[key]
            b.Text="" b:SetAttribute("ToggleState",on) b.BackgroundColor3=on and C.accent or C.line
            parts.value.Text=on and "ON" or "OFF" parts.value.TextColor3=on and C.accent or C.muted
            parts.thumb.Position=UDim2.fromOffset(on and 23 or 3,3) parts.thumb.BackgroundColor3=C.panel
        end
        monitorToken=monitorToken+1
        local token=monitorToken
        local function monitor()
            if not alive or token~=monitorToken or not manager.serverOptions["Auto Reconnect"] then return end
            local success,message=pcall(function() return game:GetService("GuiService"):GetErrorMessage() end)
            message=success and tostring(message):lower() or ""
            local excluded=message:find("kick",1,true) or message:find("ban",1,true) or message:find("moderation",1,true) or message:find("267",1,true) or message:find("268",1,true)
            local disconnected=message:find("disconnected",1,true) or message:find("lost connection",1,true) or message:find("277",1,true) or message:find("279",1,true)
            if not excluded and disconnected and reconnects<3 and os.clock()-lastReconnect>=10 then
                reconnects=reconnects+1 lastReconnect=os.clock() manager.rejoinServer()
            end
            task.delay(3,monitor)
        end
        if manager.serverOptions["Auto Reconnect"] then monitor() end
    end
    local nextPulse,pending,closed=0,false,false
    local function pulse(idled)
        if closed or not alive or pending or not manager.serverOptions["Anti-AFK"] then return end
        if not idled and os.clock()<nextPulse then return end
        pending=true
        local received=false
        local listener=UIS.InputBegan:Connect(function(input)
            if input.KeyCode==Enum.KeyCode.F15 then received=true end
        end)
        local ok=pcall(function()
            local vim=game:GetService("VirtualInputManager")
            vim:SendKeyEvent(true,Enum.KeyCode.F15,false,game)
            task.wait(.08)
            vim:SendKeyEvent(false,Enum.KeyCode.F15,false,game)
        end)
        task.wait(.25)
        listener:Disconnect()
        pending=false
        if closed or not alive or not manager.serverOptions["Anti-AFK"] then return end
        nextPulse=os.clock()+(ok and received and 60 or 15)
        if ok and received then
            gui:SetAttribute("AntiAfkConfirmed",(gui:GetAttribute("AntiAfkConfirmed") or 0)+1)
        else
            pcall(function()
                local user=game:GetService("VirtualUser")
                user:CaptureController()
                user:Button2Down(Vector2.zero,workspace.CurrentCamera.CFrame)
                task.wait(.1)
                user:Button2Up(Vector2.zero,workspace.CurrentCamera.CFrame)
            end)
        end
    end
    if player.Idled then connections[#connections+1]=player.Idled:Connect(function() pulse(true) end) end
    gui.Destroying:Connect(function() closed=true end)
    task.defer(function()
        while alive and not closed do
            if manager.serverOptions["Anti-AFK"] then pulse(false) else nextPulse=0 end
            task.wait(2)
        end
    end)
    if player.OnTeleport then connections[#connections+1]=player.OnTeleport:Connect(function(state)
        if not alive or not manager.serverOptions["Auto Execute After Hop"] or queued then return end
        if state~=Enum.TeleportState.Started and state~=Enum.TeleportState.InProgress then return end
        local queue=queue_on_teleport or queueonteleport or (type(syn)=="table" and syn.queue_on_teleport)
        if type(queue)~="function" then show("Auto execute unavailable: no teleport queue API.") return end
        local success=pcall(queue,[[if not game:IsLoaded() then game.Loaded:Wait() end
loadstring(game:HttpGet("https://raw.githubusercontent.com/aquapy1075-blip/animecardzenith/main/animecardzenith.lua?t="..os.time(),false))()]])
        queued=success show(success and "Script queued for the next server. Save Config to restore preferences." or "Teleport queue failed.")
    end) end
    if teleports and teleports.TeleportInitFailed then connections[#connections+1]=teleports.TeleportInitFailed:Connect(function(who,_,message)
        if who==player then busyHop=false queued=false show("Teleport failed: "..tostring(message)) end
    end) end
    gui.Destroying:Connect(function()
        monitorToken=monitorToken+1
        for _,connection in ipairs(connections) do connection:Disconnect() end
    end)
end

do
    -- FightUISync opens FightUIGui. Hide only this pre-fight selection popup.
    local tracked={}
    local connections={}
    local stopped=false
    local function suppress(record)
        if stopped or record.changing or not record.object.Parent then return end
        record.changing=true
        if manager.hideBossSyncUI then
            record.object.Enabled=false
        else
            record.object.Enabled=record.desired
        end
        record.changing=false
    end
    local function watch(object)
        if tracked[object] then return end
        if not object:IsA("ScreenGui") or object.Name~="FightUIGui" or not object:IsDescendantOf(playerGui) then return end
        local record={object=object,desired=object.Enabled~=false,changing=false}
        tracked[object]=record
        record.change=object:GetPropertyChangedSignal("Enabled"):Connect(function()
            if stopped or record.changing then return end
            if manager.hideBossSyncUI then
                -- Ignore our own false write, including deferred property signals.
                if object.Enabled then record.desired=true suppress(record) end
            else record.desired=object.Enabled end
        end)
        record.destroy=object.Destroying:Connect(function()
            record.change:Disconnect() record.destroy:Disconnect() tracked[object]=nil
        end)
        suppress(record)
    end
    function manager.refreshBossSyncVisibility()
        local b=manager.ui.hideBossSyncUI
        b.Text=""
        manager.ui.hideBossSyncState.Text=manager.hideBossSyncUI and "ON" or "OFF"
        manager.ui.hideBossSyncState.TextColor3=manager.hideBossSyncUI and C.accent or C.muted
        manager.ui.hideBossSyncThumb.Position=UDim2.fromOffset(manager.hideBossSyncUI and 23 or 3,3)
        manager.ui.hideBossSyncThumb.BackgroundColor3=C.panel
        b:SetAttribute("ToggleState",manager.hideBossSyncUI)
        b.BackgroundColor3=manager.hideBossSyncUI and C.accent or C.line
        b.TextColor3=manager.hideBossSyncUI and C.accent or C.text
        for _,record in pairs(tracked) do suppress(record) end
        -- Keep the script accessible if a native dialog hides other ScreenGuis.
        if manager.hideBossSyncUI then pcall(function() if gui.Enabled==false then gui.Enabled=true end end) end
    end
    for _,object in ipairs(playerGui:GetDescendants()) do watch(object) end
    connections[#connections+1]=playerGui.DescendantAdded:Connect(watch)
    connections[#connections+1]=gui:GetPropertyChangedSignal("Enabled"):Connect(function()
        if not stopped and manager.hideBossSyncUI then pcall(function() if gui.Enabled==false then gui.Enabled=true end end) end
    end)
    gui.Destroying:Connect(function()
        stopped=true
        for _,connection in ipairs(connections) do connection:Disconnect() end
        for object,record in pairs(tracked) do
            record.change:Disconnect() record.destroy:Disconnect()
            if object.Parent then object.Enabled=record.desired end
        end
        tracked={}
    end)
end

do
    -- Use the game's Hide action once per boss battle. Its dock owns Show Battle.
    local stopped=false
    local pending=false
    local handled=false
    local ended=false
    local hiddenMode=nil
    local connections={}
    local view
    do
        local module=RS:FindFirstChild("BattleView")
        local ok,value=pcall(function() return module and require(module) end)
        if ok and type(value)=="table" then view=value end
    end
    local function openMode()
        if not view or type(view.isOpen)~="function" then return nil end
        for _,mode in ipairs({"Story","Roaming"}) do
            local ok,isOpen=pcall(view.isOpen,mode)
            if ok and isOpen then return mode end
        end
    end
    local function shown(node)
        while node and node~=playerGui do
            if node:IsA("GuiObject") and not node.Visible then return false end
            if node:IsA("ScreenGui") and not node.Enabled then return false end
            node=node.Parent
        end
        return node==playerGui
    end
    -- The dock button stays visible even when its slot picker is closed.
    local function pickerOpen()
        for _,root in ipairs(playerGui:GetChildren()) do
            if root:IsA("ScreenGui") and root.Enabled and root.Name:lower():find("battle",1,true)
                and not root.Name:lower():find("pass",1,true) then
                for _,label in ipairs(root:GetDescendants()) do
                    if label:IsA("TextLabel") or label:IsA("TextButton") then
                        local title=label.ContentText:upper():match("^%s*(.-)%s*$")
                        if (title=="BATTLES" or title:match("^BATTLE%s+SLOT%s*%d") or title=="CARDS THIS GEN")
                            and shown(label) then return true end
                    end
                end
            end
        end
        return false
    end
    local function hideOnce()
        if stopped or handled or not manager.hideBattleUI then return false end
        local mode=openMode()
        if not mode then return false end
        local frame=playerGui:FindFirstChild("BattleViewGui")
        local button=frame and frame:FindFirstChild("HideButton",true)
        if not button or not button:IsA("GuiButton") or not shown(button) then return false end
        if pickerOpen() then return true end
        -- Real's firesignal and Connection:Fire can be no-ops; Function is usable.
        if type(getconnections)=="function" then
            local ok,handlers=pcall(getconnections,button.Activated)
            if ok and type(handlers)=="table" then
                for _,connection in ipairs(handlers) do
                    if not shown(button) or openMode()~=mode or pickerOpen() then break end
                    if type(connection.Function)=="function" then pcall(connection.Function)
                    elseif type(connection.Fire)=="function" then pcall(function() connection:Fire() end) end
                    if not openMode() then break end
                end
            end
        end
        if shown(button) and openMode()==mode and not pickerOpen() and type(firesignal)=="function" then pcall(firesignal,button.Activated) end
        local ok,open=pcall(view.isOpen,mode)
        if ok and not open then
            handled=true hiddenMode=mode
            pcall(function() if gui.Enabled==false then gui.Enabled=true end end)
            return true
        end
        return false
    end
    local function scheduleHide()
        if stopped or pending or handled or not manager.hideBattleUI then return end
        pending=true
        local attempts=0
        local function attempt()
            if stopped or not alive or not manager.hideBattleUI or handled then pending=false return end
            attempts=attempts+1
            if hideOnce() or attempts>=4 then pending=false return end
            if type(task.delay)=="function" then task.delay(.15,attempt) else pending=false end
        end
        if type(task.defer)=="function" then task.defer(attempt)
        elseif type(task.delay)=="function" then task.delay(0,attempt)
        else pending=false end
    end
    function manager.refreshBattleVisibility()
        local b=manager.ui.hideBattleUI
        b.Text=""
        manager.ui.hideBattleState.Text=manager.hideBattleUI and "ON" or "OFF"
        manager.ui.hideBattleState.TextColor3=manager.hideBattleUI and C.accent or C.muted
        manager.ui.hideBattleThumb.Position=UDim2.fromOffset(manager.hideBattleUI and 23 or 3,3)
        manager.ui.hideBattleThumb.BackgroundColor3=C.panel
        b:SetAttribute("ToggleState",manager.hideBattleUI)
        b.BackgroundColor3=manager.hideBattleUI and C.accent or C.line
        b.TextColor3=manager.hideBattleUI and C.accent or C.text
        if manager.hideBattleUI then scheduleHide()
        else
            handled=false ended=false
            if hiddenMode and not pickerOpen() and view and type(view.show)=="function" then
                local mode=hiddenMode hiddenMode=nil
                local ok,open=pcall(view.isOpen,mode)
                if ok and not open then pcall(view.show,mode) end
            end
        end
    end
    local function onBattle(packet)
        if type(packet)~="table" then return end
        if packet.Phase=="ended" then
            local name=packet.NPCName
            if not name and type(packet.EnemyTeam)=="table" and type(packet.EnemyTeam[1])=="table" then name=packet.EnemyTeam[1].BaseName end
            if (boss and boss.config and boss.config[name]) or (not name and hiddenMode) then ended=true hiddenMode=nil end
        elseif packet.Phase~="error" then
            if ended then handled=false ended=false end
            scheduleHide()
        end
    end
    local update=RS:FindFirstChild("BattleUpdate")
    if update and update:IsA("RemoteEvent") then
        connections[#connections+1]=update.OnClientEvent:Connect(onBattle)
    end
    connections[#connections+1]=playerGui.DescendantAdded:Connect(function(object)
        if object:IsA("ScreenGui") and object.Name=="BattleViewGui" then
            if ended and boss and boss.active then handled=false ended=false end
            scheduleHide()
        end
    end)
    gui.Destroying:Connect(function()
        stopped=true
        for _,connection in ipairs(connections) do connection:Disconnect() end
        if hiddenMode and not pickerOpen() and view and type(view.show)=="function" then
            local mode=hiddenMode hiddenMode=nil
            local ok,open=pcall(view.isOpen,mode)
            if ok and not open then pcall(view.show,mode) end
        end
    end)
end

do
    local stopped,looping=false,false
    local readyAt,retryAt=0,0
    local attempting=false
    local connections,watched={},{}
    local inFlight
    local generation=0
    local previous=false
    local lastVisualAt=-math.huge
    local function show(message) if alive then manager.ui.yamatoStatus.Text=message end end
    local function returnHome()
        local trip=inFlight inFlight=nil
        if not trip then return end
        pcall(function()
            local root=trip.character:FindFirstChild("HumanoidRootPart")
            if player.Character==trip.character and root and trip.target.Parent and (root.Position-trip.target.Position).Magnitude<=20 then trip.character:PivotTo(trip.home) end
        end)
    end
    local function tick()
        if stopped or not alive or not manager.autoYamato or attempting then return end
        local now=os.clock()
        if now<readyAt then show("Yamato cooldown: "..math.ceil(readyAt-now).."s") return end
        if now<retryAt then return end
        local lobby=workspace:FindFirstChild("NewLobby")
        local guests=lobby and lobby:FindFirstChild("OldLobbyGuests")
        local vergil=guests and guests:FindFirstChild("VergilYamato")
        local sword=vergil and vergil:FindFirstChild("Yamato")
        local prompt=sword and sword:FindFirstChildWhichIsA("ProximityPrompt",true)
        if not prompt or prompt.Enabled==false then show("Waiting for Yamato to become available.") return end
        local target=prompt.Parent
        if not target or not target:IsA("BasePart") then show("Yamato pickup part unavailable.") return end
        if type(fireproximityprompt)~="function" then show("Auto Claim needs executor proximity-prompt support.") return end
        local character=player.Character
        local root=character and character:FindFirstChild("HumanoidRootPart")
        if not character or not root then show("Waiting for your character.") return end
        attempting=true retryAt=now+15
        local token=generation
        task.spawn(function()
            local ok,problem=pcall(function()
                inFlight={character=character,home=character:GetPivot(),target=target}
                local point=target.Position
                manager.moveToPoint({point.X,point.Y,point.Z},target)
                task.wait(.35)
                if stopped or not alive or not manager.autoYamato or token~=generation or player.Character~=character or not prompt.Parent or prompt.Enabled==false then return end
                local distance=(root.Position-target.Position).Magnitude
                if distance>(tonumber(prompt.MaxActivationDistance) or 10) then show("Yamato is out of pickup range; retrying later.") return end
                show("Claim requested. Waiting for server confirmation.")
                fireproximityprompt(prompt)
                task.wait(.4)
            end)
            returnHome() attempting=false
            if not ok then show("Yamato claim failed; retry in 15s: "..tostring(problem)) end
        end)
    end
    local function pulse()
        if stopped or not alive or not manager.autoYamato then looping=false return end
        local ok,problem=pcall(tick)
        if not ok then show("Yamato error: "..tostring(problem)) retryAt=os.clock()+15 end
        task.delay(1,pulse)
    end
    function manager.refreshYamato()
        if previous~=manager.autoYamato then generation=generation+1 previous=manager.autoYamato end
        local on=manager.autoYamato
        manager.ui.yamatoToggle:SetAttribute("ToggleState",on)
        manager.ui.yamatoToggle.BackgroundColor3=on and C.accent or C.line
        manager.ui.yamatoState.Text=on and "ON" or "OFF" manager.ui.yamatoState.TextColor3=on and C.accent or C.muted
        manager.ui.yamatoThumb.Position=UDim2.fromOffset(on and 23 or 3,3) manager.ui.yamatoThumb.BackgroundColor3=C.panel
        if not on then show("Off.") return end
        if type(task.delay)~="function" then show("Task scheduler unavailable.") return end
        if not looping then looping=true show("Watching for Yamato...") task.delay(1,pulse) end
    end
    local function watch(remote)
        if watched[remote] or not remote:IsA("RemoteEvent") then return end
        if remote.Name=="YamatoVisual" then
            watched[remote]=true
            connections[#connections+1]=remote.OnClientEvent:Connect(function(visible,seconds)
                if stopped or not alive then return end
                lastVisualAt=os.clock()
                if visible==false then readyAt=os.clock()+math.max(1,tonumber(seconds) or 300)
                elseif visible==true then readyAt=0 retryAt=0 end
            end)
        elseif remote.Name=="YamatoPickup" then
            watched[remote]=true
            connections[#connections+1]=remote.OnClientEvent:Connect(function(success,message)
                if stopped or not alive then return end
                if success==true then
                    if lastVisualAt<os.clock()-1 or readyAt<=os.clock() then readyAt=os.clock()+300 end
                    if manager.autoYamato then show("Yamato claim confirmed: "..tostring(message or "collected")) end
                elseif manager.autoYamato then retryAt=os.clock()+15 show("Yamato not claimed: "..tostring(message or "retrying later")) end
            end)
        end
    end
    for _,name in ipairs({"YamatoVisual","YamatoPickup"}) do local remote=RS:FindFirstChild(name) if remote then watch(remote) end end
    connections[#connections+1]=RS.DescendantAdded:Connect(watch)
    gui.Destroying:Connect(function()
        stopped=true generation=generation+1
        for _,connection in ipairs(connections) do connection:Disconnect() end
        returnHome()
    end)
end

-- A gateway is a short-lived Workspace.ActiveGateway child. Use its live entrance,
-- not fixed lobby coordinates: posters and floor doors can spawn in different spots.
do
    local stopped=false
    local active=workspace:FindFirstChild("ActiveGateway")
    local seen=setmetatable({},{__mode="k"})
    local lastAttempt=setmetatable({},{__mode="k"})
    local failed=setmetatable({},{__mode="k"})
    local attemptNumber=setmetatable({},{__mode="k"})
    local joining=false
    local listeners={}
    local names={Hallownest=true,InfinityCastle=true,Pizzaplex=true,DoubleDungeon=true,Hell=true}
    local function current()
        active=workspace:FindFirstChild("ActiveGateway") or active
        if not active or not active.Parent then return nil end
        for _,gate in ipairs(active:GetChildren()) do
            if names[gate.Name] and (manager.gatewayChoice=="Any" or manager.gatewayChoice==gate.Name) then return gate end
        end
        return nil
    end
    local function show(value)
        if alive and manager.ui.gatewayStatus then manager.ui.gatewayStatus.Text=value end
    end
    function manager.refreshGateway()
        local on=manager.autoGateway
        manager.ui.gatewayToggle:SetAttribute("ToggleState",on)
        manager.ui.gatewayToggle.BackgroundColor3=on and C.accent or C.line
        manager.ui.gatewayThumb.Position=UDim2.fromOffset(on and 23 or 3,3)
        manager.ui.gatewayThumb.BackgroundColor3=C.panel
        manager.ui.gatewaySelector.Text=manager.gatewayChoice
        local gate=current()
        local ready,why=manager.gatewayFloorReady()
        if gate and on and not ready then show(gate.Name.." | "..why)
        elseif gate then show("Active: "..gate.Name..(on and " | Auto Join on" or " | Join Now to enter"))
        else show("No selected gateway is active"..(on and "; watching for spawn." or ".")) end
    end
    function manager.chooseGateway()
        local choices={{Id="Any",Label="Any gateway"}}
        for _,name in ipairs({"Hallownest","InfinityCastle","Pizzaplex","DoubleDungeon","Hell"}) do
            choices[#choices+1]={Id=name,Label=name}
        end
        manager.openChoice("Gateway",choices,manager.gatewayChoice,function(name)
            if name~="Any" and not names[name] then return end
            manager.gatewayChoice=name manager.refreshGateway() remember()
        end,manager.ui.gatewaySelector,"GatewayOption_")
    end
    local function sendWebhook(gate)
        local url=manager.gatewayWebhook
        if type(url)~="string" or not (url:match("^https://discord%.com/api/webhooks/%d+/[%w_%-]+$") or url:match("^https://discordapp%.com/api/webhooks/%d+/[%w_%-]+$")) then
            if url~="" then show("Gateway spawned; webhook URL is invalid.") end
            return
        end
        local http=type(request)=="function" and request or type(http_request)=="function" and http_request
        if not http then show("Gateway spawned; executor HTTP request unavailable.") return end
        local name=gate.Name
        task.spawn(function()
            local payload={content="@everyone 🚪 **"..name.."** gateway spawned in Zenith.\nPlace: "..tostring(game.PlaceId).." | Job: `"..tostring(game.JobId).."`",allowed_mentions={parse={"everyone"}}}
            local ok,response=pcall(http,{Url=url,Method="POST",Headers={["Content-Type"]="application/json"},Body=HttpService:JSONEncode(payload)})
            if not ok then show("Gateway spawned; webhook request failed.")
            elseif type(response)=="table" and response.StatusCode and (response.StatusCode<200 or response.StatusCode>=300) then show("Gateway spawned; webhook HTTP "..tostring(response.StatusCode)..".") end
        end)
    end
    local completed=setmetatable({},{__mode="k"})
    local visitedGate
    manager.gateQueued=function()
        if not manager.autoGateway or player:GetAttribute("InGateway") or not manager.gatewayFloorReady() then return false end
        if manager.canYieldRaid and not manager.canYieldRaid() then return false end
        local g=current()
        return g~=nil and not completed[g] and (failed[g] or 0)<3
    end
    manager.markGateDone=function(gate)
        if gate then completed[gate]=true end
        show("Gateway visit finished.")
    end
    local function join(gate,manual)
        if not manual and completed[gate] then return end
        if joining or stopped or not alive then return end
        if not gate or not gate.Parent then show("No selected gateway is active.") return end
        if player:GetAttribute("InGateway") then show("Already inside a gateway.") return end
        local char=player.Character
        local root=char and char:FindFirstChild("HumanoidRootPart")
        if not root then show("Character is not ready.") return end
        if not manual and (not manager.autoGateway or current()~=gate) then return end

        if not manual then
            local ready,why=manager.gatewayFloorReady()
            if not ready then show(gate.Name.." | "..why) return end
        end
        if not manager.pauseRaidForGate then return end
        local allowed,reason=manager.pauseRaidForGate(gate,char,manual)
        if not allowed then show(reason) return end
        manager.enteringGate=true
        visitedGate=gate
        joining=true lastAttempt[gate]=os.clock()
        task.spawn(function()
            local ok,err=pcall(function()
                local function valid()
                    return alive and not stopped and player.Character==char and root.Parent
                        and gate.Parent and gate.Parent==workspace:FindFirstChild("ActiveGateway")
                        and not player:GetAttribute("InGateway")
                        and (manual or (manager.autoGateway and manager.gatewayFloorReady() and current()==gate))
                end
                local deadline=os.clock()+18
                while player:GetAttribute("OnFishingIsland") or (manager.fishingTravelBusy and manager.fishingTravelBusy()) do
                    if not valid() then return end
                    assert(os.clock()<deadline,"Fishing Island return timed out")
                    show("Returning from Fishing Island to lobby...")
                    if manager.leaveFishingForGateway then manager.leaveFishingForGateway() end
                    task.wait(.25)
                end
                if not valid() then return end
                local lobby=Vector3.new(-29997,46,30889)
                local ray=RaycastParams.new()
                ray.FilterType=Enum.RaycastFilterType.Exclude
                ray.FilterDescendantsInstances={char,gate}
                ray.RespectCanCollide=true
                local function land()
                    root.AssemblyLinearVelocity=Vector3.zero
                    root.AssemblyAngularVelocity=Vector3.zero
                    char:PivotTo(CFrame.new(lobby))
                end
                show("Returning to lobby for "..gate.Name.."...")
                if (root.Position-lobby).Magnitude>85 then land() end
                deadline=os.clock()+12
                local stable
                repeat
                    task.wait(.15)
                    if not valid() then return end
                    local p=root.Position
                    local ground=workspace:Raycast(p+Vector3.new(0,1,0),Vector3.new(0,-12,0),ray)
                    if (p-lobby).Magnitude>100 or p.Y<33 or p.Y>70 then
                        stable=nil land()
                    elseif ground and ground.Material~=Enum.Material.Water then
                        stable=stable or os.clock()
                        if os.clock()-stable>=.6 then break end
                    else stable=nil end
                    assert(os.clock()<deadline,"lobby terrain did not load")
                until false
                show("Lobby ready. Waiting for "..gate.Name.." entrance...")
                local function scanEntrance()
                    local candidates={}
                    if gate.Name=="Pizzaplex" then
                        for _,model in ipairs(gate:GetChildren()) do
                            if model.Name:match("^Poster") then
                                local prompt=model:FindFirstChildWhichIsA("ProximityPrompt",true)
                                local part=prompt and prompt.Parent
                                if part and part:IsA("BasePart") and prompt.Enabled~=false then candidates[#candidates+1]={part=part,prompt=prompt,score=10} end
                            end
                        end
                    elseif gate.Name=="Hell" then
                        local shadow=gate:FindFirstChild("Shadow",true)
                        local part=shadow and (shadow:IsA("BasePart") and shadow or shadow:FindFirstChildWhichIsA("BasePart",true))
                        if part then candidates[1]={part=part,shadow=true,score=10} end
                    else
                        local entrance=gate:FindFirstChild("Entrance",true)
                        local sources={}
                        if entrance then sources[1]=entrance end
                        if gate.Name=="InfinityCastle" then
                            for _,child in ipairs(gate:GetChildren()) do if child.Name:lower():find("door",1,true) then sources[#sources+1]=child end end
                        end
                        if #sources==0 then sources[1]=gate end
                        for _,source in ipairs(sources) do
                            if source:GetAttribute("Open")==false or source:GetAttribute("Closed")==true then continue end
                            if source~=gate and source:IsA("Model") and source:FindFirstChildWhichIsA("BasePart",true) then
                                local cf,size=source:GetBoundingBox()
                                candidates[#candidates+1]={part=source,score=1,cf=cf,size=size}
                            end
                            if source:IsA("BasePart") then candidates[#candidates+1]={part=source,score=2} end
                            for _,part in ipairs(source:GetDescendants()) do
                                if part:IsA("BasePart") then
                                    local name=part.Name:lower()
                                    local score=(name:find("trigger",1,true) or name:find("hitbox",1,true) or name:find("touch",1,true)) and 10 or 0
                                    if score==0 and (name:find("portal",1,true) or name:find("core",1,true) or name:find("door",1,true)) then score=5 end
                                    if part:FindFirstChildOfClass("TouchTransmitter") then score=15 end
                                    if name=="entrance" then score=math.max(score,6) end
                                    if score>0 and part.CanTouch then candidates[#candidates+1]={part=part,score=score} end
                                end
                            end
                        end
                    end
                    for i=#candidates,1,-1 do
                        local c=candidates[i]
                        if ((c.cf or c.part.CFrame).Position-lobby).Magnitude>3000 then table.remove(candidates,i) end
                    end
                    return candidates
                end
                local candidates
                deadline=os.clock()+15
                repeat
                    if not valid() then return end
                    candidates=scanEntrance()
                    if #candidates>0 then break end
                    task.wait(.35)
                until os.clock()>=deadline
                if not valid() then return end
                assert(#candidates>0,"entrance not loaded in lobby")
                table.sort(candidates,function(a,b)
                    if a.score~=b.score then return a.score>b.score end
                    return (a.cf or a.part.CFrame).Position.Y<(b.cf or b.part.CFrame).Position.Y
                end)
                attemptNumber[gate]=(attemptNumber[gate] or 0)+1
                local best=1
                while best<#candidates and candidates[best+1].score==candidates[1].score do best=best+1 end
                local target=candidates[(attemptNumber[gate]-1)%math.min(best,3)+1]
                assert(gate.Parent and target.part.Parent,"gateway expired")
                if target.prompt then
                    assert(type(fireproximityprompt)=="function","executor prompt support unavailable")
                    manager.moveToPoint({target.part.Position.X,target.part.Position.Y,target.part.Position.Z},target.part)
                    task.wait(.25)
                    if not valid() then return end
                    assert(gate.Parent and target.prompt.Parent,"gateway expired")
                    fireproximityprompt(target.prompt)
                elseif target.shadow then
                    -- Hell pulls players up after standing in the ground shadow.
                    char:PivotTo(CFrame.new(target.part.Position+Vector3.new(0,3,0)))
                else
                    local part=target.part
                    local hum=assert(char:FindFirstChildOfClass("Humanoid"),"character unavailable")
                    local cf,size=target.cf or part.CFrame,target.size or part.Size
                    local floorDoor=gate.Name=="InfinityCastle"
                    local axes={{cf.RightVector,size.X},{cf.LookVector,size.Z},{cf.UpVector,size.Y}}
                    table.sort(axes,function(a,b)
                        return (a[2]+1000*math.abs(a[1].Y))<(b[2]+1000*math.abs(b[1].Y))
                    end)
                    local attempt=attemptNumber[gate]
                    local axis=axes[attempt%3==0 and 2 or 1]
                    local dir=Vector3.new(axis[1].X,0,axis[1].Z).Unit
                    if attempt%2==0 then dir=-dir end
                    local center=cf.Position
                    local offset=math.clamp(axis[2]/2+4,6,16)
                    local from=center-dir*offset
                    local params=RaycastParams.new()
                    params.FilterType=Enum.RaycastFilterType.Exclude
                    params.FilterDescendantsInstances={char,gate}
                    params.RespectCanCollide=true
                    local ground=workspace:Raycast(from+Vector3.new(0,5,0),Vector3.new(0,-math.max(18,size.Y+10),0),params)
                    local height=math.max(3,hum.HipHeight+root.Size.Y/2)
                    local y=(ground and ground.Position.Y or center.Y-(floorDoor and 0 or size.Y/2))+height
                    from=Vector3.new(from.X,y,from.Z)
                    local goal=Vector3.new(center.X,y,center.Z)+dir*(floorDoor and 0 or offset)
                    local function live()
                        return alive and not stopped and gate.Parent and (part==gate or part:IsDescendantOf(gate))
                            and player.Character==char and hum.Health>0 and not player:GetAttribute("InGateway")
                            and (manual or (manager.autoGateway and manager.gatewayFloorReady() and current()==gate))
                    end
                    if not live() then return end
                    char:PivotTo(CFrame.lookAt(from,goal))
                    root.AssemblyLinearVelocity=Vector3.zero
                    show("Walking into "..gate.Name.." ("..attempt..").")
                    for step=1,24 do
                        if not live() then break end
                        if step%4==1 then hum:MoveTo(goal) end
                        local delta=goal-root.Position
                        if Vector3.new(delta.X,0,delta.Z).Magnitude<1.5 or root.Position.Y<y-6 then break end
                        task.wait(.1)
                    end
                    if player.Character==char and root.Parent and not player:GetAttribute("InGateway") then hum:MoveTo(root.Position) end
                end
                for _=1,16 do
                    if player:GetAttribute("InGateway") then break end
                    if stopped or not alive or not gate.Parent or player.Character~=char or (not manual and not manager.gatewayFloorReady()) then break end
                    task.wait(.25)
                end
                if player:GetAttribute("InGateway") then failed[gate]=0 show("Joined "..gate.Name..".")
                elseif not manual and not manager.gatewayFloorReady() then manager.refreshGateway()
                else
                    failed[gate]=(failed[gate] or 0)+1
                    show("Entry not confirmed ("..failed[gate].."/3). "..(failed[gate]>=3 and "Auto Join paused for this gate; use JOIN NOW to retry." or "Retrying in 8s."))
                end
            end)
            if not ok then
                failed[gate]=(failed[gate] or 0)+1
                show("Join failed ("..failed[gate].."/3): "..tostring(err))
            end
            local trip=manager.raidTrip
            if trip and trip.gate==gate then
                if player:GetAttribute("InGateway") then trip.inside=true end
                trip.doneTrying=manual or not manager.gatewayFloorReady() or (failed[gate] or 0)>=3
                trip.waitUntil=os.clock()+1
            end
            joining=false manager.enteringGate=false
        end)
    end
    manager.joinGateway=function() local gate=current() if gate then failed[gate]=0 end join(gate,true) end
    local function spawn(gate)
        if stopped or not names[gate.Name] or seen[gate] then return end
        seen[gate]=true
        sendWebhook(gate)
        manager.refreshGateway()
        if manager.autoGateway and (manager.gatewayChoice=="Any" or manager.gatewayChoice==gate.Name) then
            task.delay(.5,function() if not stopped and gate.Parent then join(gate) end end)
        end
    end
    local function attach(folder)
        if not folder or folder.Name~="ActiveGateway" then return end
        active=folder
        listeners[#listeners+1]=folder.ChildAdded:Connect(spawn)
        listeners[#listeners+1]=folder.ChildRemoved:Connect(function() manager.refreshGateway() end)
        for _,gate in ipairs(folder:GetChildren()) do spawn(gate) end
        manager.refreshGateway()
    end
    if workspace.ChildAdded then listeners[#listeners+1]=workspace.ChildAdded:Connect(attach) end
    if active then attach(active) end
    listeners[#listeners+1]=player:GetAttributeChangedSignal("InGateway"):Connect(function()
        if not player:GetAttribute("InGateway") and visitedGate then
            completed[visitedGate]=true visitedGate=nil
        end
        if player:GetAttribute("InGateway") then
            if manager.raidTrip then manager.raidTrip.inside=true end
            show("Joined gateway.")
        end
    end)
    local function pulse()
        if stopped or not alive then return end
        local gate=current()
        if gate and not completed[gate] and manager.autoGateway and not player:GetAttribute("InGateway") and not joining and (failed[gate] or 0)<3 and os.clock()-(lastAttempt[gate] or -math.huge)>=8 then join(gate) end
        task.delay(2,pulse)
    end
    if type(task.delay)=="function" then task.delay(2,pulse) end
    gui.Destroying:Connect(function()
        stopped=true
        for _,connection in ipairs(listeners) do connection:Disconnect() end
    end)
end

do
    -- WeatherUI receives WeatherSync(Active, Name, TimeRemaining). Only a new
    -- selected active name sends an alert; countdown refreshes stay silent.
    manager.weatherCatalog={"Rain","Snow","Sandstorm","Infinite Tsukuyomi","Brainstorm","Eclipse","Midnight","Acid Rain","Bloom","Ash Fall","Nightmare","Psychic Storm","Urban Legend","Containment Breach","Novel","Manga","Great Cataclysm","Apotheosis","Grand Order"}
    local allowed={}
    for _,name in ipairs(manager.weatherCatalog) do allowed[name]=true end
    local currentName=player:GetAttribute("CurrentWeather")
    local lastName=type(currentName)=="string" and currentName~="Clear" and currentName or nil
    local stopped=false
    function manager.refreshWeather()
        local count=0
        for _,name in ipairs(manager.weatherCatalog) do if manager.weatherSelected[name] then count=count+1 end end
        manager.ui.weatherSelector.Text=count==0 and "None" or (count.." selected")
        manager.ui.weatherStatus.Text="Current: "..(lastName or "Clear").." | "..count.." alert"..(count==1 and "" or "s").." selected."
    end
    function manager.chooseWeather()
        local choices={}
        for _,name in ipairs(manager.weatherCatalog) do choices[#choices+1]={Id=name,Label=name} end
        manager.openChoice("Weather alerts",choices,function() return manager.weatherSelected end,function(values)
            local picked={}
            for _,name in ipairs(values) do if allowed[name] then picked[name]=true end end
            manager.weatherSelected=picked manager.refreshWeather() remember()
        end,manager.ui.weatherSelector,"WeatherOption_",true)
    end
    local function alert(name,packet)
        local url=manager.gatewayWebhook
        if type(url)~="string" or not (url:match("^https://discord%.com/api/webhooks/%d+/[%w_%-]+$") or url:match("^https://discordapp%.com/api/webhooks/%d+/[%w_%-]+$")) then
            manager.ui.weatherStatus.Text="Weather matched; add a valid Discord webhook URL."
            return
        end
        local http=type(request)=="function" and request or type(http_request)=="function" and http_request
        if not http then manager.ui.weatherStatus.Text="Weather matched; executor HTTP request unavailable." return end
        task.spawn(function()
            local bonus=tonumber(packet.LuckMultiplier)
            local detail=bonus and bonus>1 and (" | x"..tostring(bonus).." Luck") or ""
            local payload={content="@everyone 🌦️ **"..name.."** weather started in Zenith"..detail..".\nPlace: "..tostring(game.PlaceId).." | Job: `"..tostring(game.JobId).."`",allowed_mentions={parse={"everyone"}}}
            local ok,response=pcall(http,{Url=url,Method="POST",Headers={["Content-Type"]="application/json"},Body=HttpService:JSONEncode(payload)})
            if stopped or not alive then return end
            if not ok then manager.ui.weatherStatus.Text="Weather alert request failed."
            elseif type(response)=="table" and response.StatusCode and (response.StatusCode<200 or response.StatusCode>=300) then manager.ui.weatherStatus.Text="Weather alert HTTP "..tostring(response.StatusCode).."." end
        end)
    end
    local remote=RS:FindFirstChild("WeatherSync")
    local connection
    if remote and remote:IsA("RemoteEvent") then
        connection=remote.OnClientEvent:Connect(function(packet)
            if stopped or not alive or type(packet)~="table" then return end
            local name=packet.Active and type(packet.Name)=="string" and packet.Name~="Clear" and packet.Name or nil
            if name~=lastName then
                lastName=name
                manager.refreshWeather()
                if name and allowed[name] and manager.weatherSelected[name] then alert(name,packet) end
            end
        end)
    end
    manager.refreshWeather()
    gui.Destroying:Connect(function() stopped=true if connection then connection:Disconnect() end end)
end

do
    manager.weatherPotion={enabled=false,count=1,floor=500,stop={}}
    local stopped=false
    local connections={}
    local pending,lastUse,stockBefore=nil,-math.huge,nil
    local retryAt,failures,reason=0,0,""
    local function backoff(now,message)
        failures=math.min(3,failures+1)
        retryAt=now+30*2^(failures-1)
        reason=message
        pending=nil manager.weatherPotionPending=false
    end
    local useItem=RS:FindFirstChild("UseItem")
    local weather=RS:FindFirstChild("WeatherSync")
    local currentWeather=player:GetAttribute("CurrentWeather")
    local inventory
    local function stock()
        local raw=player:GetAttribute("BackpackData")
        if not raw or raw=="" then return nil end
        local ok,data=pcall(function() return HttpService:JSONDecode(raw) end)
        if not ok or type(data)~="table" then return nil end
        return math.max(0,math.floor(tonumber(data["Weather Potion"]) or 0))
    end
    panelLabel(weatherPane,"AUTO WEATHER POTION")
    local row=panelRow(weatherPane,44)
    text(row,"Auto Weather Potion",UDim2.fromOffset(10,0),UDim2.new(1,-130,1,0),13)
    local toggle=button(row,"OFF",UDim2.new(1,-110,0,6),UDim2.fromOffset(100,32)) toggle.Name="AutoWeatherPotionToggle"
    local countRow=panelRow(weatherPane,44)
    text(countRow,"Potions per use",UDim2.fromOffset(10,0),UDim2.new(1,-155,1,0),13)
    local countBox=field(countRow,"WeatherPotionCount","1",UDim2.new(1,-144,0,6),UDim2.fromOffset(134,32))
    local floorRow=panelRow(weatherPane,44)
    text(floorRow,"Start at floor (all towers)",UDim2.fromOffset(10,0),UDim2.new(1,-155,1,0),13)
    local floorBox=field(floorRow,"WeatherPotionFloor","500",UDim2.new(1,-144,0,6),UDim2.fromOffset(134,32))
    local floorReadout=text(panelRow(weatherPane,44),"Waiting for tower floor",UDim2.fromOffset(10,0),UDim2.new(1,-20,1,0),12)
    floorReadout.Name="InfiniteFloorStatus"
    local function refreshFloorReadout()
        local mode=manager.lastTowerMode
        local run=mode and manager.towerRuns and manager.towerRuns[mode]
        if not run or not run.floor then
            floorReadout.Text="Waiting for tower floor"
            return nil,nil
        end
        floorReadout.Text=mode.." | Floor "..run.floor.." | "..(run.running and "Running" or "Paused")
        return mode,run.running and run.floor or nil
    end
    local stopRow=panelRow(weatherPane,44)
    text(stopRow,"Stop on weather",UDim2.fromOffset(10,0),UDim2.new(1,-180,1,0),13)
    local stopButton=button(stopRow,"None",UDim2.new(1,-164,0,6),UDim2.fromOffset(154,32)) stopButton.Name="WeatherPotionStopSelector"
    dropdownChevron(stopButton)
    local statusLabel=text(panelRow(weatherPane,64),"Off. Select stop weather before enabling.",UDim2.fromOffset(10,0),UDim2.new(1,-20,1,0),12)
    statusLabel.Name="WeatherPotionStatus"
    panelLabel(weatherPane,"Pauses on selected weather. Resumes when it changes and the floor is ready.")
    local function validInteger(value,fallback,minimum,maximum)
        local number=tonumber(value)
        if not number or number~=number or number==math.huge or number==-math.huge then return fallback end
        return math.clamp(math.floor(number),minimum,maximum)
    end
    function manager.exportWeatherPotion()
        local options=manager.weatherPotion
        local selected={} for name,on in pairs(options.stop) do if on then selected[name]=true end end
        return {enabled=options.enabled,count=options.count,floor=options.floor,stop=selected}
    end
    function manager.restoreWeatherPotion(raw)
        raw=type(raw)=="table" and raw or {}
        local selected={}
        if type(raw.stop)=="table" then
            for _,name in ipairs(manager.weatherCatalog or {}) do if raw.stop[name]==true then selected[name]=true end end
        end
        manager.weatherPotion={enabled=raw.enabled==true,count=validInteger(raw.count,1,1,10000),floor=validInteger(raw.floor,500,1,1000000),stop=selected}
        manager.refreshWeatherPotion()
    end
    function manager.refreshWeatherPotion()
        local options=manager.weatherPotion
        toggle.Text=options.enabled and "ON" or "OFF" toggle:SetAttribute("ToggleState",options.enabled)
        toggle.BackgroundColor3=options.enabled and C.selected or C.field
        countBox.Text=tostring(options.count) floorBox.Text=tostring(options.floor)
        local count=0 for _,selected in pairs(options.stop) do if selected then count=count+1 end end
        stopButton.Text=count==0 and "None" or count.." selected"
    end
    countBox.FocusLost:Connect(function()
        manager.weatherPotion.count=validInteger(countBox.Text,manager.weatherPotion.count,1,10000)
        manager.refreshWeatherPotion() remember()
    end)
    floorBox.FocusLost:Connect(function()
        manager.weatherPotion.floor=validInteger(floorBox.Text,manager.weatherPotion.floor,1,1000000)
        manager.refreshWeatherPotion() remember()
    end)
    toggle.Activated:Connect(function()
        local options=manager.weatherPotion
        options.enabled=not options.enabled
        manager.refreshWeatherPotion() remember()
    end)
    stopButton.Activated:Connect(function()
        local choices={}
        for _,name in ipairs(manager.weatherCatalog or {}) do choices[#choices+1]={Id=name,Label=name} end
        manager.openChoice("Stop on weather",choices,function() return manager.weatherPotion.stop end,function(values)
            local selected={} for _,name in ipairs(values) do selected[name]=true end
            manager.weatherPotion.stop=selected manager.refreshWeatherPotion() remember()
        end,stopButton,"WeatherPotionStopOption_",true)
    end)
    local function stopOnTarget()
        local options=manager.weatherPotion
        if options.enabled and currentWeather and options.stop[currentWeather] then
            statusLabel.Text="Holding "..currentWeather..". Auto resumes when weather changes."
            return true
        end
        return false
    end
    if weather and weather:IsA("RemoteEvent") then
        connections[#connections+1]=weather.OnClientEvent:Connect(function(packet)
            if type(packet)~="table" then return end
            currentWeather=packet.Active and packet.Name or "Clear"
            if pending then pending.weather=true end
            stopOnTarget()
        end)
    end
    connections[#connections+1]=player:GetAttributeChangedSignal("CurrentWeather"):Connect(function()
        currentWeather=player:GetAttribute("CurrentWeather")
        if pending then pending.weather=true end
        stopOnTarget()
    end)
    local function tick()
        local options=manager.weatherPotion
        local mode,currentFloor=refreshFloorReadout()
        local now=os.clock()
        if pending and now-lastUse>=2 then
            local remaining=stock()
            local spent=remaining and remaining<stockBefore
            if spent and (pending.weather or now-lastUse>=10) then
                if not pending.weather then
                    currentWeather=player:GetAttribute("CurrentWeather") or currentWeather
                    retryAt=now+5 reason="Stock updated. Waiting for weather."
                end
                pending=nil failures=0
            elseif now-lastUse>=15 then
                backoff(now,"Stock change unconfirmed.")
            end
        end
        manager.weatherPotionPending=pending~=nil
        if not options.enabled then statusLabel.Text="Off." return end
        if stopOnTarget() then return end
        if manager.infiniteEnding then statusLabel.Text="Waiting for tower end." return end
        if pending then statusLabel.Text="Waiting for inventory and weather updates..." return end
        if not next(options.stop) then statusLabel.Text="Select at least one stop weather." return end
        if not currentFloor then statusLabel.Text="Waiting for an active tower run." return end
        if currentFloor<options.floor then statusLabel.Text=mode.." floor "..currentFloor.." / "..options.floor..". Waiting." return end
        if now<retryAt then
            statusLabel.Text=reason.." Rechecking in "..math.ceil(retryAt-now).."s."
            return
        end
        if now-lastUse<3 then return end
        if not currentWeather then statusLabel.Text="Waiting for weather data." return end
        useItem=RS:FindFirstChild("UseItem")
        if not useItem or not useItem:IsA("RemoteEvent") then statusLabel.Text="Waiting for UseItem." return end
        inventory=stock()
        if not inventory then statusLabel.Text="Waiting for inventory data." return end
        if inventory==0 then statusLabel.Text="No Weather Potions left. Waiting for stock." return end
        local count=math.min(options.count,inventory)
        pending={weather=false} manager.weatherPotionPending=true stockBefore=inventory lastUse=now
        statusLabel.Text="Using "..count.." Weather Potion(s) on "..mode.." floor "..currentFloor.."."
        local ok=pcall(function() useItem:FireServer("Weather Potion",count) end)
        if not ok then backoff(now,"Potion request failed.") end
    end
    local function pulse()
        if stopped or not alive then return end
        local ok,err=pcall(tick)
        if not ok then
            backoff(os.clock(),"Potion check interrupted.")
            statusLabel.Text="Potion check interrupted. Retrying."
            warn("[Zenith Weather]",err)
        end
        task.delay(.5,pulse)
    end
    manager.refreshWeatherPotion()
    if type(task.delay)=="function" then task.delay(.5,pulse) end
    gui.Destroying:Connect(function() stopped=true for _,connection in ipairs(connections) do connection:Disconnect() end end)
end


do
    local remote=RS:FindFirstChild("TowerDialog")
    local update=RS:FindFirstChild("TowerBattle")
    manager.towerRuns={
        Infinite={mode="Infinite",id=0,floor=nil,running=false},
        Ascension={mode="Ascension",id=0,floor=nil,running=false},
        Christmas={mode="Christmas",id=0,floor=nil,running=false},
    }
    local observedMode=nil
    local observedFloor={Infinite=nil,Ascension=nil,Christmas=nil}
    local heading=panelLabel(infinitePane,"TOWER CONTROLS") heading.LayoutOrder=-100
    local statusLabel=text(panelRow(infinitePane,44),"Waiting for tower state.",UDim2.fromOffset(10,0),UDim2.new(1,-20,1,0),12)
    statusLabel.Name="TowerControlStatus" statusLabel.Parent.LayoutOrder=-100
    local command
    local function normalizeTowerMode(value)
        if type(value)~="string" then return nil end
        local lower=value:lower()
        if lower:find("christmas",1,true) or lower:find("xmas",1,true) then return "Christmas" end
        if lower:find("ascension",1,true) then return "Ascension" end
        if lower:find("infinite",1,true) then return "Infinite" end
        return nil
    end
    local function christmasReady()
        local ok,mods=pcall(function() return HttpService:JSONDecode(player:GetAttribute("ChristmasModifiers") or "[]") end)
        return ok and type(mods)=="table" and next(mods)~=nil
    end
    manager.autoTower={restart=true,autoStart=false,startMode="Infinite"}
    local autoHeading=panelLabel(infinitePane,"AUTO TOWER") autoHeading.LayoutOrder=-120
    local autoRestartRow=panelRow(infinitePane,44) autoRestartRow.LayoutOrder=-119
    text(autoRestartRow,"Auto Restart ended mode",UDim2.fromOffset(10,0),UDim2.new(1,-130,1,0),13)
    local autoRestartToggle=button(autoRestartRow,"ON",UDim2.new(1,-110,0,6),UDim2.fromOffset(100,32))
    autoRestartToggle.Name="AutoTowerRestartToggle"
    local autoStartRow=panelRow(infinitePane,44) autoStartRow.LayoutOrder=-118
    text(autoStartRow,"Auto Start tower",UDim2.fromOffset(10,0),UDim2.new(1,-130,1,0),13)
    local autoStartToggle=button(autoStartRow,"OFF",UDim2.new(1,-110,0,6),UDim2.fromOffset(100,32))
    autoStartToggle.Name="AutoTowerStartToggle"
    local autoModeRow=panelRow(infinitePane,44) autoModeRow.LayoutOrder=-117
    text(autoModeRow,"Auto Start mode",UDim2.fromOffset(10,0),UDim2.new(1,-155,1,0),13)
    local autoModeButton=button(autoModeRow,"Infinite",UDim2.new(1,-164,0,6),UDim2.fromOffset(154,32))
    autoModeButton.Name="AutoTowerStartMode" dropdownChevron(autoModeButton)
    local autoStatus=text(panelRow(infinitePane,44),"Auto restart: ON",UDim2.fromOffset(10,0),UDim2.new(1,-20,1,0),12)
    autoStatus.Name="AutoTowerStatus" autoStatus.Parent.LayoutOrder=-116
    autoStatus.TextWrapped=true
    local restartDue={}
    local autoRequestAt={}
    local autoRequestKind={}
    local AUTO_RETRY=6
    local function clearAutoRequest(mode)
        autoRequestAt[mode]=nil
        autoRequestKind[mode]=nil
    end
    local function anyTowerActive()
        for name,state in pairs(manager.towerRuns) do
            if state.running or state.paused then return name end
        end
        return nil
    end
    local function queueTowerRestart(mode)
        if not manager.autoTower.restart then return end
        -- Duplicate terminal packets must not keep resetting the restart deadline.
        restartDue[mode]=restartDue[mode] or os.clock()+3
    end
    local function requestTowerStart(mode)
        remote=RS:FindFirstChild("TowerDialog")
        if not remote or not remote:IsA("RemoteEvent") then return false,"TowerDialog unavailable." end
        if mode=="Christmas" and not christmasReady() then return false,"Choose a modifier at the Grinch first." end
        observedMode=mode
        local ok,err=pcall(function() remote:FireServer("start",mode) end)
        if not ok then return false,"Request failed: "..tostring(err) end
        return true
    end
    command=function(action,mode)
        local run=manager.towerRuns[mode]
        if not run then return end
        if action=="start" then
            local ok,msg=requestTowerStart(mode)
            if ok then
                run.paused=false restartDue[mode]=nil clearAutoRequest(mode)
                -- Reserve the acknowledgement window against the auto-start loop.
                autoRequestAt[mode]=os.clock() autoRequestKind[mode]="manual"
            end
            statusLabel.Text=ok and "Start / resume requested: "..mode or tostring(msg)
        else
            if manager.lastTowerMode~=mode or not run.running then
                statusLabel.Text="No active "..mode.." run confirmed. Waiting for its tower update." return
            end
            local ok,err=pcall(function() remote:FireServer("pause") end)
            if ok then run.paused=true restartDue[mode]=nil clearAutoRequest(mode) end
            statusLabel.Text=ok and "Pause requested: "..mode or "Request failed: "..tostring(err)
        end
    end
    local function autoEligible(mode,kind)
        if kind=="manual" then return os.clock()-(autoRequestAt[mode] or 0)<AUTO_RETRY end
        if kind=="restart" then return manager.autoTower.restart end
        return manager.autoTower.autoStart and manager.autoTower.startMode==mode
    end
    function manager.refreshAutoTower()
        local opt=manager.autoTower
        autoRestartToggle.Text=opt.restart and "ON" or "OFF"
        autoRestartToggle:SetAttribute("ToggleState",opt.restart==true)
        autoRestartToggle.BackgroundColor3=opt.restart and C.selected or C.field
        autoStartToggle.Text=opt.autoStart and "ON" or "OFF"
        autoStartToggle:SetAttribute("ToggleState",opt.autoStart==true)
        autoStartToggle.BackgroundColor3=opt.autoStart and C.selected or C.field
        autoModeButton.Text=opt.startMode
        autoModeRow.Visible=opt.autoStart
        autoStatus.Text="Auto restart: "..(opt.restart and "ON" or "OFF").." | Auto start: "..(opt.autoStart and opt.startMode or "OFF")
    end
    function manager.exportAutoTower()
        local opt=manager.autoTower
        return {restart=opt.restart==true,autoStart=opt.autoStart==true,startMode=opt.startMode}
    end
    function manager.restoreAutoTower(raw)
        raw=type(raw)=="table" and raw or {}
        local mode=normalizeTowerMode(raw.startMode)
        if mode~="Infinite" and mode~="Ascension" and mode~="Christmas" then mode="Infinite" end
        manager.autoTower={restart=raw.restart~=false,autoStart=raw.autoStart==true,startMode=mode}
        for _,m in ipairs({"Infinite","Ascension","Christmas"}) do
            -- Restoring preferences must not discard an already-ended run.
            if not manager.autoTower.restart then
                restartDue[m]=nil
                if autoRequestKind[m]=="restart" then clearAutoRequest(m) end
            end
            if autoRequestKind[m]=="start" and (not manager.autoTower.autoStart or mode~=m) then clearAutoRequest(m) end
        end
        manager.refreshAutoTower()
    end
    autoRestartToggle.Activated:Connect(function()
        local opt=manager.autoTower
        opt.restart=not opt.restart
        if not opt.restart then
            for _,m in ipairs({"Infinite","Ascension","Christmas"}) do
                restartDue[m]=nil
                if autoRequestKind[m]=="restart" then clearAutoRequest(m) end
            end
        end
        manager.refreshAutoTower() remember()
    end)
    autoStartToggle.Activated:Connect(function()
        local opt=manager.autoTower
        opt.autoStart=not opt.autoStart
        if not opt.autoStart then
            for _,m in ipairs({"Infinite","Ascension","Christmas"}) do
                if autoRequestKind[m]=="start" then clearAutoRequest(m) end
            end
        end
        manager.refreshAutoTower() remember()
    end)
    autoModeButton.Activated:Connect(function()
        if not manager.openChoice then return end
        local choices={
            {Id="Infinite",Label="Infinite Tower"},
            {Id="Ascension",Label="Ascension Tower"},
            {Id="Christmas",Label="Christmas Tower"},
        }
        manager.openChoice("Auto Start tower mode",choices,manager.autoTower.startMode,function(value)
            local mode=normalizeTowerMode(value)
            if mode~="Infinite" and mode~="Ascension" and mode~="Christmas" then return end
            for _,m in ipairs({"Infinite","Ascension","Christmas"}) do
                if autoRequestKind[m]=="start" then clearAutoRequest(m) end
            end
            manager.autoTower.startMode=mode
            manager.refreshAutoTower() remember()
        end,autoModeButton,"AutoTowerModeOption_")
    end)
    manager.refreshAutoTower()
    for index,mode in ipairs({"Infinite","Ascension","Christmas"}) do
        local selectedMode=mode
        local row=panelRow(infinitePane,44) row.LayoutOrder=-100+index
        local startButton=button(row,"Start "..mode,UDim2.fromOffset(6,6),UDim2.new(.5,-9,0,32))
        local pauseButton=button(row,"Pause "..mode,UDim2.new(.5,3,0,6),UDim2.new(.5,-9,0,32))
        startButton.Name="Start"..mode.."Button" pauseButton.Name="Pause"..mode.."Button"
        startButton.Activated:Connect(function() command("start",selectedMode) end)
        pauseButton.Activated:Connect(function() command("pause",selectedMode) end)
    end
    local connection
    if update and update:IsA("RemoteEvent") then
        connection=update.OnClientEvent:Connect(function(packet)
            if not alive or type(packet)~="table" or packet.BT or packet.Trial or packet.FightNum then return end
            local mode=normalizeTowerMode(packet.Mode)
            if packet.Mode~=nil and not mode then return end
            if not mode then
                -- Native TowerUI starts in Infinite mode. A requested mode takes
                -- precedence when its first reply omits Mode.
                mode=observedMode or manager.lastTowerMode or normalizeTowerMode(player:GetAttribute("LastTowerMode")) or "Infinite"
            end
            if not mode then return end
            observedMode=mode
            local run=manager.towerRuns[mode]
            if type(packet.Floor)=="number" then run.updated=os.clock() observedFloor[mode]=packet.Floor end
            local phase=type(packet.Phase)=="string" and packet.Phase:lower() or ""
            if phase=="lost" or phase=="giveup" or phase=="paused" or phase=="fled" or phase=="ended" then
                run.running=false
                run.paused=phase=="paused"
                if not run.paused then run.floor=nil end
                if run.paused then
                    restartDue[mode]=nil clearAutoRequest(mode)
                else
                    queueTowerRestart(mode)
                end
            elseif type(packet.Floor)=="number" then
                if not run.floor or packet.Floor<run.floor then run.id=run.id+1 end
                run.floor=packet.Floor run.running=true run.paused=false
            elseif phase=="running" or phase=="resumed" or phase=="active" or phase=="started" then
                run.running=true run.paused=false
            end
            if run.running then
                restartDue[mode]=nil clearAutoRequest(mode)
            end
            if run.running and (type(packet.Floor)=="number" or phase=="resumed" or phase=="running") then
                manager.lastTowerMode=mode
            elseif manager.lastTowerMode==mode and not run.running then
                manager.lastTowerMode=nil
                for key,state in pairs(manager.towerRuns) do
                    if state.running and (not manager.lastTowerMode or (state.updated or 0)>(manager.towerRuns[manager.lastTowerMode].updated or 0)) then manager.lastTowerMode=key end
                end
            end
            statusLabel.Text=mode.." | Floor "..tostring(observedFloor[mode] or "?").." | "..(phase~="" and phase or ((run and run.running) and "Running" or "Waiting"))
        end)
    end
    local function autoTowerPulse()
        if not alive then return end
        local opt=manager.autoTower
        local now=os.clock()
        for mode,state in pairs(manager.towerRuns) do
            if state.running or state.paused then
                restartDue[mode]=nil
                clearAutoRequest(mode)
            end
        end
        for mode,kind in pairs(autoRequestKind) do
            if not autoEligible(mode,kind) then clearAutoRequest(mode) end
        end
        for mode,kind in pairs(autoRequestKind) do
            if kind=="manual" then autoStatus.Text="Waiting for "..mode.." start confirmation." return end
        end
        local acted=false
        for _,mode in ipairs({"Infinite","Ascension","Christmas"}) do
            local state=manager.towerRuns[mode]
            if state.paused then
                restartDue[mode]=nil clearAutoRequest(mode)
            else
                local due=restartDue[mode]
                local requestAt=autoRequestKind[mode]=="restart" and autoRequestAt[mode] or nil
                local ready=(due and now>=due) or (requestAt and now-requestAt>=AUTO_RETRY and not state.running)
                if opt.restart and ready and not state.running and not anyTowerActive() then
                    restartDue[mode]=now+AUTO_RETRY
                    local ok,msg=requestTowerStart(mode)
                    autoRequestAt[mode]=now
                    autoRequestKind[mode]="restart"
                    autoStatus.Text=ok and ("Restarting "..mode.." tower.") or (msg.." Retrying "..mode.." in "..AUTO_RETRY.."s.")
                    acted=true
                    break
                end
            end
        end
        -- An ended mode always has priority over Auto Start's selected mode,
        -- including the settle time and retries before confirmation.
        local restarting=next(restartDue)~=nil
        if not acted and not restarting and opt.autoStart then
            local mode=opt.startMode
            local state=manager.towerRuns[mode]
            local requestAt=autoRequestAt[mode]
            if not state.running and not state.paused and not anyTowerActive() then
                if not requestAt or now-requestAt>=AUTO_RETRY then
                    local ok,msg=requestTowerStart(mode)
                    autoRequestAt[mode]=now
                    autoRequestKind[mode]="start"
                    autoStatus.Text=ok and ("Auto starting "..mode.." tower.") or (msg.." Retrying "..mode.." in "..AUTO_RETRY.."s.")
                end
            end
        end
        local active=anyTowerActive()
        local waiting
        for _,mode in ipairs({"Infinite","Ascension","Christmas"}) do
            if restartDue[mode] then waiting=mode break end
        end
        if active then
            autoStatus.Text="Tower "..active.." | Auto restart "..(opt.restart and "ON" or "OFF").." | Auto start "..(opt.autoStart and opt.startMode or "OFF")
        elseif waiting and not autoRequestAt[waiting] then
            autoStatus.Text="Restarting "..waiting.." in "..math.max(0,math.ceil(restartDue[waiting]-now)).."s."
        end
    end
    local function autoTowerLoop()
        if not alive then return end
        local ok,err=pcall(autoTowerPulse)
        if not ok then autoStatus.Text="Tower check interrupted; retrying." warn("[Zenith tower] ",err) end
        task.delay(.5,autoTowerLoop)
    end
    task.delay(.5,autoTowerLoop)
    gui.Destroying:Connect(function() if connection then connection:Disconnect() end end)
end

do
    -- This history intentionally starts fresh on script load; old cached runs are not reused.
    local tower=RS:FindFirstChild("TowerBattle")
    local modes={"Infinite","Ascension","Christmas"}
    local active={Infinite=nil,Ascension=nil,Christmas=nil}
    local history={Infinite={},Ascension={},Christmas={}}
    manager.towerRunHistory=history
    local rows={}
    local function formatTime(seconds)
        seconds=math.max(0,math.floor(seconds))
        local hours=math.floor(seconds/3600)
        local minutes=math.floor(seconds/60)%60
        local secs=seconds%60
        return hours>0 and string.format("%d:%02d:%02d",hours,minutes,secs) or string.format("%d:%02d",math.floor(seconds/60),secs)
    end
    local function elapsed(run,now)
        return run.elapsed+(run.startedAt and (now-run.startedAt) or 0)
    end
    local function cardCount(packet)
        for _,key in ipairs({"TotalCards","CardCount","CardsAdded","GeneratedCards"}) do
            local n=tonumber(packet[key])
            if n and n>=0 then return math.floor(n) end
        end
        if type(packet.Cards)=="table" then
            local n=0
            for _,card in pairs(packet.Cards) do n=n+(type(card)=="table" and tonumber(card.Count) or 1) end
            return n
        end
        return nil
    end
    local function refresh()
        local now=os.clock()
        for _,mode in ipairs(modes) do
            local run=active[mode]
            if run then
                rows[mode].current.Text=mode.." | Floor "..tostring(run.floor).." | "..(run.startedAt and "Running" or "Paused").." | "..formatTime(elapsed(run,now)).." | "..(run.cards~=nil and tostring(run.cards).." cards" or "cards pending")
            else
                rows[mode].current.Text=mode.." | No active run"
            end
            local lines={}
            for index,entry in ipairs(history[mode]) do
                lines[#lines+1]=string.format("%d. F%s · %s  ·  %s cards",index,tostring(entry.floor),formatTime(entry.seconds),entry.cards~=nil and tostring(entry.cards) or "?")
            end
            rows[mode].recent.Text=#lines>0 and table.concat(lines,"\n") or "No completed runs this session."
        end
    end
    for index,mode in ipairs(modes) do
        local order=-96+(index-1)*3
        local heading=panelLabel(infinitePane,mode.." | LAST 5 RUNS") heading.LayoutOrder=order
        local current=text(panelRow(infinitePane,38),mode.." | No active run",UDim2.fromOffset(10,0),UDim2.new(1,-20,1,0),12)
        current.Parent.LayoutOrder=order+1
        local recent=text(panelRow(infinitePane,116),"No completed runs this session.",UDim2.fromOffset(10,8),UDim2.new(1,-20,1,-16),12)
        recent.Parent.LayoutOrder=order+2
        rows[mode]={current=current,recent=recent}
    end
    local function normalizeMode(value)
        if type(value)~="string" then return nil end
        local lower=value:lower()
        if lower:find("christmas",1,true) or lower:find("xmas",1,true) then return "Christmas" end
        if lower:find("ascension",1,true) then return "Ascension" end
        if lower=="infinite" or lower=="infinitetower" or lower=="infinite tower" then return "Infinite" end
        return nil
    end
    local function observe(packet)
        if not alive or type(packet)~="table" or packet.BT or packet.Trial or packet.FightNum then return end
        local mode=normalizeMode(packet.Mode)
        if packet.Mode~=nil and not mode then return end
        if not mode then
            for _,key in ipairs(modes) do
                if active[key] then
                    if mode then return end
                    mode=key
                end
            end

        end
        if not mode then return end
        local run=active[mode]
        local phase=type(packet.Phase)=="string" and packet.Phase:lower() or ""
        local cards=cardCount(packet)
        if run and cards~=nil then run.cards=cards end
        if phase=="paused" then
            if run and run.startedAt then run.elapsed=elapsed(run,os.clock()) run.startedAt=nil end
        elseif phase=="lost" or phase=="giveup" or phase=="fled" or phase=="ended" then
            if run then
                run.elapsed=elapsed(run,os.clock())
                table.insert(history[mode],1,{floor=run.floor,seconds=run.elapsed,cards=run.cards})
                while #history[mode]>5 do table.remove(history[mode]) end
                active[mode]=nil
            end
        elseif type(packet.Floor)=="number" then
            if not run or (run.floor and packet.Floor<run.floor) then
                run={elapsed=0,startedAt=os.clock(),floor=packet.Floor,cards=cards}
                active[mode]=run
            else
                run.floor=packet.Floor
                if not run.startedAt then run.startedAt=os.clock() end
            end
        elseif run and (phase=="running" or phase=="resumed" or phase=="results") and not run.startedAt then
            run.startedAt=os.clock()
        end
        refresh()
    end
    local watched={}
    local function watchRemote(remote)
        if not remote:IsA("RemoteEvent") or watched[remote] then return end
        local name=remote.Name:lower()
        if name~="towerbattle" and not name:find("tower",1,true) and not name:find("generation",1,true) and not name:find("card",1,true) then return end
        watched[remote]=remote.OnClientEvent:Connect(observe)
    end
    for _,child in ipairs(RS:GetDescendants()) do watchRemote(child) end
    local added=RS.DescendantAdded:Connect(watchRemote)
    local function pulse()
        if not alive then return end
        refresh()
        task.delay(1,pulse)
    end
    task.delay(1,pulse)
    gui.Destroying:Connect(function()
        added:Disconnect()
        for _,connection in pairs(watched) do connection:Disconnect() end
    end)
end

do
    manager.autoEndInfinite={enabled=false,mode="Floor",floor=500,minimumFloor=500,potions={},weather={Eclipse=true}}
    local stopped,busyEnd=false,false
    local settleTime=3
    local usage={}
    local function inventory()
        local ok,result=pcall(function() return HttpService:JSONDecode(player:GetAttribute("BackpackData")) end)
        return ok and type(result)=="table" and result or nil
    end
    local endConnections={}
    local dialog=RS:FindFirstChild("TowerDialog")
    local weatherEvent=RS:FindFirstChild("WeatherSync")
    local currentWeather=player:GetAttribute("CurrentWeather")
    local function integer(value,fallback,minimum,maximum)
        local n=tonumber(value)
        if not n or n~=n or n==math.huge or n==-math.huge then return fallback end
        return math.clamp(math.floor(n),minimum,maximum)
    end
    panelLabel(infinitePane,"AUTO END INFINITE / ASCENSION")
    local row=panelRow(infinitePane,44)
    text(row,"Auto End (all towers)",UDim2.fromOffset(10,0),UDim2.new(1,-200,1,0),13)
    local toggle=button(row,"OFF",UDim2.new(1,-110,0,6),UDim2.fromOffset(100,32)) toggle.Name="AutoEndInfiniteToggle"
    local modeRow=panelRow(infinitePane,44)
    text(modeRow,"End condition",UDim2.fromOffset(10,0),UDim2.new(1,-155,1,0),13)
    local modeButton=button(modeRow,"Floor",UDim2.new(1,-164,0,6),UDim2.fromOffset(154,32)) modeButton.Name="AutoEndModeSelector" dropdownChevron(modeButton)
    local floorRow=panelRow(infinitePane,44)
    local floorLabel=text(floorRow,"End at floor",UDim2.fromOffset(10,0),UDim2.new(1,-155,1,0),13)
    local floorBox=field(floorRow,"AutoEndInfiniteFloor","500",UDim2.new(1,-144,0,6),UDim2.fromOffset(134,32))
    local weatherRow=panelRow(infinitePane,44)
    text(weatherRow,"End on weather (multi)",UDim2.fromOffset(10,0),UDim2.new(1,-155,1,0),13)
    local weatherButton=button(weatherRow,"Select weather",UDim2.new(1,-164,0,6),UDim2.fromOffset(154,32)) weatherButton.Name="AutoEndWeatherSelector" dropdownChevron(weatherButton)
    local potionRow=panelRow(infinitePane,44)
    text(potionRow,"Potions before ending",UDim2.fromOffset(10,0),UDim2.new(1,-185,1,0),13)
    local selector=button(potionRow,"None",UDim2.new(1,-164,0,6),UDim2.fromOffset(154,32)) selector.Name="AutoEndPotionSelector" dropdownChevron(selector)
    local rows={}
    local function potionNames()
        local set={}
        for _,name in ipairs({"Tier 1 Luck Potion","Tier 2 Luck Potion","Tier 3 Luck Potion","Tier 1 Speed Potion","Tier 2 Speed Potion","Tier 3 Speed Potion","Radiance Potion","Chaos Potion","Boss Potion","Weather Potion","Wheel Luck Potion","Six-Tails Luck Potion"}) do set[name]=true end
        for name in pairs(inventory() or {}) do if type(name)=="string" and (name:find("Potion",1,true) or name:find("Elixir",1,true)) then set[name]=true end end
        for name in pairs(manager.autoEndInfinite.potions) do set[name]=true end
        local list={} for name in pairs(set) do list[#list+1]=name end table.sort(list) return list
    end
    local statusLabel=text(panelRow(infinitePane,64),"Off. Choose Floor or Weather as the end condition.",UDim2.fromOffset(10,0),UDim2.new(1,-20,1,0),12)
    statusLabel.Name="AutoEndInfiniteStatus" statusLabel.Parent.LayoutOrder=1000000
    function manager.refreshAutoEndInfinite()
        local options=manager.autoEndInfinite
        toggle.Text=options.enabled and "ON" or "OFF" toggle:SetAttribute("ToggleState",options.enabled)
        toggle.BackgroundColor3=options.enabled and C.selected or C.field
        local count=0
        for name,amount in pairs(options.potions) do
            count=count+1
            if not rows[name] then
                local item=panelRow(infinitePane,44)
                text(item,name,UDim2.fromOffset(10,0),UDim2.new(1,-155,1,0),12)
                local box=field(item,"AutoEndAmount_"..name,tostring(amount),UDim2.new(1,-144,0,6),UDim2.fromOffset(134,32))
                box.FocusLost:Connect(function()
                    if busyEnd then box.Text=tostring(manager.autoEndInfinite.potions[name] or 1) return end
                    if manager.autoEndInfinite.potions[name] then manager.autoEndInfinite.potions[name]=integer(box.Text,1,1,10000) end
                    manager.refreshAutoEndInfinite() remember()
                end)
                rows[name]={frame=item,box=box}
            end
            rows[name].box.Text=tostring(amount)
        end
        for name,item in pairs(rows) do item.frame.Visible=options.potions[name]~=nil end
        selector.Text=count==0 and "None" or count.." selected"
        floorBox.Text=tostring(options.mode=="Weather" and options.minimumFloor or options.floor)
        options.mode=options.mode=="Weather" and "Weather" or "Floor"
        modeButton.Text=options.mode
        floorLabel.Text=options.mode=="Weather" and "Minimum floor" or "End at floor"
        weatherRow.Visible=options.mode=="Weather"
        weatherRow.Size=UDim2.new(1,-2,0,options.mode=="Weather" and 44 or 0)
        local selected={}
        for _,name in ipairs(manager.weatherCatalog or {}) do
            if type(options.weather)=="table" and options.weather[name] then selected[#selected+1]=name end
        end
        weatherButton.Text=#selected==0 and "Select weather" or (#selected==1 and selected[1] or tostring(#selected).." selected")
    end
    function manager.exportAutoEndInfinite()
        local options=manager.autoEndInfinite
        local weather={}
        for name,enabled in pairs(options.weather) do if enabled then weather[name]=true end end
        local potions=table.clone(options.potions)
        return {potions=potions,enabled=options.enabled,mode=options.mode,floor=options.floor,minimumFloor=options.minimumFloor,weather=weather}
    end
    function manager.restoreAutoEndInfinite(raw)
        raw=type(raw)=="table" and raw or {}
        local validWeather={}
        for _,name in ipairs(manager.weatherCatalog or {}) do validWeather[name]=true end
        local weather={}
        if type(raw.weather)=="string" and validWeather[raw.weather] then
            weather[raw.weather]=true
        elseif type(raw.weather)=="table" then
            for name,enabled in pairs(raw.weather) do
                if enabled==true and validWeather[name] then weather[name]=true end
            end
        end
        if raw.weather==nil and validWeather.Eclipse then weather.Eclipse=true end
        local potions={}
        if type(raw.potions)=="table" then for name,count in pairs(raw.potions) do
            if type(name)=="string" and #name<100 and (name:find("Potion",1,true) or name:find("Elixir",1,true)) then potions[name]=integer(count,1,1,10000) end
        end end
        local legacyFloor=integer(raw.floor,500,1,1000000)
        manager.autoEndInfinite={enabled=raw.enabled==true,mode=raw.mode=="Weather" and "Weather" or "Floor",floor=legacyFloor,potions=potions,minimumFloor=integer(raw.minimumFloor,legacyFloor,1,1000000),weather=weather}
        manager.refreshAutoEndInfinite()
    end
    toggle.Activated:Connect(function() manager.autoEndInfinite.enabled=not manager.autoEndInfinite.enabled manager.refreshAutoEndInfinite() remember() end)
    floorBox.FocusLost:Connect(function()
        if not busyEnd then
            local options=manager.autoEndInfinite
            if options.mode=="Weather" then options.minimumFloor=integer(floorBox.Text,options.minimumFloor,1,1000000)
            else options.floor=integer(floorBox.Text,options.floor,1,1000000) end
        end
        manager.refreshAutoEndInfinite() remember()
    end)
    modeButton.Activated:Connect(function()
        if busyEnd then return end
        manager.openChoice("End condition",{{Id="Floor",Label="Floor"},{Id="Weather",Label="Weather"}},manager.autoEndInfinite.mode,function(value)
            manager.autoEndInfinite.mode=value
            manager.refreshAutoEndInfinite() remember()
        end,modeButton,"AutoEndModeOption_")
    end)
    weatherButton.Activated:Connect(function()
        if busyEnd then return end
        local choices={}
        for _,name in ipairs(manager.weatherCatalog or {}) do choices[#choices+1]={Id=name,Label=name} end
        manager.openChoice("End on weather",choices,function() return manager.autoEndInfinite.weather end,function(values)
            local selected={}
            for _,name in ipairs(values) do selected[name]=true end
            manager.autoEndInfinite.weather=selected
            manager.refreshAutoEndInfinite() remember()
        end,weatherButton,"AutoEndWeatherOption_",true)
    end)
    selector.Activated:Connect(function()
        if busyEnd then statusLabel.Text="Wait for the current end sequence before changing potions." return end
        local choices={} for _,name in ipairs(potionNames()) do choices[#choices+1]={Id=name,Label=name} end
        manager.openChoice("Potions before ending",choices,function()
            local selected={} for name in pairs(manager.autoEndInfinite.potions) do selected[name]=true end return selected
        end,function(values)
            if busyEnd then return end
            local selected={} for _,name in ipairs(values) do selected[name]=manager.autoEndInfinite.potions[name] or 1 end
            manager.autoEndInfinite.potions=selected manager.refreshAutoEndInfinite() remember()
        end,selector,"AutoEndPotionOption_",true)
    end)
    local function valid(run)
        local current=manager.towerRuns and manager.towerRuns[run.mode]
        return alive and not stopped and manager.autoEndInfinite.enabled and current and current.running and current.id==run.id and current.mode==run.mode
    end
    local function requestEnd(run)
        local options=manager.autoEndInfinite
        local record=usage[run.mode]
        if not record or record.id~=run.id then
            record={id=run.id,used={}}
            usage[run.mode]=record
        end
        if record.sentAt then
            local state=manager.towerRuns[run.mode]
            if record.attempts>=3 and os.clock()-record.sentAt>=5 then
                statusLabel.Text="End unconfirmed after 3 requests. Check "..run.mode.." manually." return
            end
            if not state.updated or state.updated<=record.sentAt or os.clock()-record.sentAt<5 then
                statusLabel.Text="Waiting for "..run.mode.." to end (attempt "..record.attempts..")."
                return
            end
        end
        if record.retryAt and os.clock()<record.retryAt then statusLabel.Text=record.message return end
        local function ready()
            if not valid(run) or manager.lastTowerMode~=run.mode or manager.autoEndInfinite~=options then return false end
            if record.committed then return true end
            local floor=manager.towerRuns[run.mode].floor
            if options.mode=="Weather" then
                return floor>=options.minimumFloor and currentWeather and options.weather[currentWeather]==true
            end
            return floor>=options.floor
        end
        busyEnd=true manager.infiniteEnding=true
        task.spawn(function()
            local ok,err=pcall(function()
                assert(dialog and dialog:IsA("RemoteEvent"),"TowerDialog unavailable")
                if not ready() then return end
                local plan={}
                for name,count in pairs(record.plan or options.potions) do
                    local remaining=count-(record.used[name] or 0)
                    if remaining>0 then plan[#plan+1]={name=name,count=remaining} end
                end
                table.sort(plan,function(a,b) return a.name<b.name end)
                local useItem=RS:FindFirstChild("UseItem")
                if #plan>0 then
                    assert(useItem and useItem:IsA("RemoteEvent"),"UseItem unavailable")
                    local bag=assert(inventory(),"Waiting for inventory.")
                    for _,item in ipairs(plan) do
                        assert((tonumber(bag[item.name]) or 0)>=item.count,"Waiting for "..item.count.." x "..item.name)
                    end
                end
                for _,item in ipairs(plan) do
                    if not ready() then return end
                    local before=tonumber((inventory() or {})[item.name]) or 0
                    assert(before>=item.count,"Not enough "..item.name)
                    statusLabel.Text="Using "..item.count.." x "..item.name.." before ending "..run.mode
                    useItem:FireServer(item.name,item.count)
                    record.committed=true
                    record.plan=record.plan or table.clone(options.potions)
                    record.used[item.name]=(record.used[item.name] or 0)+item.count
                    record.settleUntil=os.clock()+settleTime
                    local confirmed=false
                    for _=1,24 do
                        task.wait(.25)
                        if not ready() then return end
                        local bag=inventory()
                        if bag and (tonumber(bag[item.name]) or 0)<=before-item.count then
                            confirmed=true
                            record.settleUntil=os.clock()+settleTime
                            break
                        end
                    end
                    if not confirmed then
                        record.uncertain=true
                        record.settleUntil=os.clock()+settleTime
                    end
                    task.wait(.5)
                end
                while record.settleUntil and os.clock()<record.settleUntil do
                    if not ready() then return end
                    statusLabel.Text=(record.uncertain and "Inventory unconfirmed. " or "Potions used. ").."Ending "..run.mode.." in "..math.ceil(record.settleUntil-os.clock()).."s."
                    task.wait(.15)
                end
                if not ready() then return end
                dialog:FireServer("giveup")
                record.committed=true record.plan=record.plan or {}
                record.sentAt=os.clock()
                record.attempts=(record.attempts or 0)+1
                statusLabel.Text="End requested for "..run.mode.." at floor "..run.floor.."."
            end)
            if not ok then
                record.message=tostring(err) record.retryAt=os.clock()+3
                statusLabel.Text=record.message
            end
            busyEnd=false manager.infiniteEnding=false
        end)
    end
    local function pulse()
        if stopped or not alive then return end
        local options=manager.autoEndInfinite
        if options.enabled and not busyEnd then
            local activeCount=0
            for _,mode in ipairs({"Infinite","Ascension","Christmas"}) do
                local state=manager.towerRuns and manager.towerRuns[mode]
                if state and state.running and type(state.floor)=="number" then
                    activeCount=activeCount+1
                    local run={id=state.id,mode=mode,floor=state.floor}
                    local threshold=options.mode=="Weather" and options.minimumFloor or options.floor
                    local record=usage[mode]
                    local committed=record and record.id==state.id and record.committed
                    if manager.lastTowerMode==mode and (committed or (state.floor>=threshold
                        and (options.mode~="Weather" or (currentWeather and options.weather[currentWeather]==true))
                        and not manager.weatherPotionPending)) then
                        requestEnd(run)
                        task.delay(.5,pulse) return
                    end
                end
            end
            if not busyEnd then
                if activeCount==0 then statusLabel.Text="Waiting for an active tower run."
                elseif options.mode=="Weather" and not next(options.weather) then statusLabel.Text="Select at least one weather."
                elseif options.mode=="Weather" and (not currentWeather or not options.weather[currentWeather]) then statusLabel.Text="Floor ready. Waiting for selected weather (current: "..tostring(currentWeather or "Unknown")..")."
                elseif manager.weatherPotionPending then statusLabel.Text="Waiting for the pending Weather Potion before ending Infinite."
                else
                    local first
                    for _,mode in ipairs({"Infinite","Ascension","Christmas"}) do
                        local state=manager.towerRuns and manager.towerRuns[mode]
                        local threshold=options.mode=="Weather" and options.minimumFloor or options.floor
                        if state and state.running and type(state.floor)=="number" and state.floor<threshold then first=mode.." floor "..state.floor.." / "..(options.mode=="Weather" and "minimum " or "target ")..threshold.."." break end
                    end
                    statusLabel.Text=first or "Watching the active tower."
                end
            end
        end
        task.delay(.5,pulse)
    end
    if weatherEvent and weatherEvent:IsA("RemoteEvent") then
        endConnections[#endConnections+1]=weatherEvent.OnClientEvent:Connect(function(packet)
            if type(packet)=="table" then currentWeather=packet.Active and packet.Name or "Clear" end
        end)
    end
    endConnections[#endConnections+1]=player:GetAttributeChangedSignal("CurrentWeather"):Connect(function()
        currentWeather=player:GetAttribute("CurrentWeather")
    end)
    manager.refreshAutoEndInfinite()
    if type(task.delay)=="function" then task.delay(.5,pulse) end
    gui.Destroying:Connect(function()
        stopped=true manager.infiniteEnding=false
        for _,connection in ipairs(endConnections) do connection:Disconnect() end
    end)
end

do
    manager.autoRaid={enabled=false,hideUI=false,raid="Mahoraga",difficulty="Normal"}
    local event=RS:FindFirstChild("RaidEvent")
    local ok,data=pcall(function() return require(RS:FindFirstChild("RaidData")) end)
    data=ok and type(data)=="table" and data or {Raids={}}
    local party,finished,walking=nil,false,false
    local jumpBoost=nil
    local function restoreJump()
        local saved=jumpBoost jumpBoost=nil
        if saved and saved.humanoid.Parent then
            pcall(function()
                if math.abs(saved.humanoid[saved.property]-saved.boosted)<.001 then saved.humanoid[saved.property]=saved.original end
            end)
        end
    end
    local function boostJump(humanoid)
        restoreJump()
        local property=humanoid.UseJumpPower==false and "JumpHeight" or "JumpPower"
        local original=humanoid[property]
        if type(original)~="number" or original<=0 then return end
        local boosted=original*1.2
        jumpBoost={humanoid=humanoid,property=property,original=original,boosted=boosted}
        humanoid[property]=boosted
    end
    local dashForce=nil
    local lastDash,lastJump=-math.huge,-math.huge
    local function stopDash()
        if dashForce then dashForce:Destroy() dashForce=nil end
    end
    local raidStartedAt=nil
    local history={} -- session-only, capped at five; never restore stale run cache
    local cleared={}
    local stopped=false
    local generation,lastRequest=0,-math.huge
    local visited=setmetatable({},{__mode="k"})
    local function raidSpec()
        for _,spec in ipairs(data.Raids or {}) do if spec.Id==manager.autoRaid.raid then return spec end end
    end
    panelLabel(raidPane,"AUTO RAID")
    local row=panelRow(raidPane,44)
    text(row,"Auto Start / Walk Raid",UDim2.fromOffset(10,0),UDim2.new(1,-130,1,0),13)
    local toggle=button(row,"OFF",UDim2.new(1,-110,0,6),UDim2.fromOffset(100,32)) toggle.Name="AutoRaidToggle"
    local hideRow=panelRow(raidPane,44)
    text(hideRow,"Hide Raid UI",UDim2.fromOffset(10,0),UDim2.new(1,-130,1,0),13)
    local hide=button(hideRow,"OFF",UDim2.new(1,-110,0,6),UDim2.fromOffset(100,32))
    hide.Name="HideRaidUIToggle"
    local watchedUI,uiLinks={},{}
    local lastInput=-math.huge
    uiLinks[1]=UIS.InputBegan:Connect(function(input)
        local kind=input.UserInputType
        if kind==Enum.UserInputType.MouseButton1 or kind==Enum.UserInputType.Touch
            or kind==Enum.UserInputType.Keyboard or kind==Enum.UserInputType.Gamepad1 then lastInput=os.clock() end
    end)
    local function syncRaid(screen,record)
        if not screen.Parent or record.guild then return end
        if manager.autoRaid.hideUI then
            if screen.Enabled then record.restore=true screen.Enabled=false end
        elseif record.restore then
            record.restore=false screen.Enabled=true
        end
    end
    local function watchUI(screen)
        if not screen:IsA("ScreenGui") or watchedUI[screen] then return end
        local guild=screen.Name=="GuildScreen"
        if not guild and screen.Name~="RaidGui" and screen.Name~="RaidBossGui" then return end
        local record={guild=guild}
        watchedUI[screen]=record
        local function changed()
            if stopped or not alive or not screen.Parent then return end
            if guild then
                if screen.Enabled and manager.autoRaid.enabled and player:GetAttribute("InRaid")==manager.autoRaid.raid
                    and os.clock()-lastInput>1.5 and not UIS:GetFocusedTextBox() then
                    screen.Enabled=false
                end
            else syncRaid(screen,record) end
        end
        record.link=screen:GetPropertyChangedSignal("Enabled"):Connect(changed)
        record.removed=screen.Destroying:Connect(function()
            record.link:Disconnect() watchedUI[screen]=nil
        end)
        if not guild then syncRaid(screen,record) end
    end
    uiLinks[2]=playerGui.ChildAdded:Connect(watchUI)
    for _,screen in ipairs(playerGui:GetChildren()) do watchUI(screen) end
    gui.Destroying:Connect(function()
        for _,link in ipairs(uiLinks) do link:Disconnect() end
        for screen,record in pairs(watchedUI) do
            record.link:Disconnect() record.removed:Disconnect()
            if record.restore and screen.Parent then screen.Enabled=true end
        end
    end)
    hide.Activated:Connect(function()
        manager.autoRaid.hideUI=not manager.autoRaid.hideUI
        manager.refreshAutoRaid() remember()
    end)
    local raidRow=panelRow(raidPane,44)
    text(raidRow,"Raid",UDim2.fromOffset(10,0),UDim2.new(1,-190,1,0),13)
    local raidButton=button(raidRow,"Divine General",UDim2.new(1,-174,0,6),UDim2.fromOffset(164,32)) raidButton.Name="AutoRaidSelector" dropdownChevron(raidButton)
    local diffRow=panelRow(raidPane,44)
    text(diffRow,"Difficulty",UDim2.fromOffset(10,0),UDim2.new(1,-190,1,0),13)
    local diffButton=button(diffRow,"Normal",UDim2.new(1,-174,0,6),UDim2.fromOffset(164,32)) diffButton.Name="AutoRaidDifficulty" dropdownChevron(diffButton)
    local statusLabel=text(panelRow(raidPane,64),"Map 1: walk only. Map 2: dash + jump.",UDim2.fromOffset(10,0),UDim2.new(1,-20,1,0),12) statusLabel.Name="AutoRaidStatus"
    manager.ui.raidEnergy=text(panelRow(raidPane,40),"Checking fishing energy...",UDim2.fromOffset(10,0),UDim2.new(1,-20,1,0),12)
    local runClock=text(panelRow(raidPane,40),"Run time: waiting for raid start",UDim2.fromOffset(10,0),UDim2.new(1,-20,1,0),12)
    runClock.Name="RaidRunTime"
    panelLabel(raidPane,"LAST 5 RAID RUNS")
    local historyLabel=text(panelRow(raidPane,130),"No completed runs in this session.",UDim2.fromOffset(10,0),UDim2.new(1,-20,1,0),12)
    historyLabel.Name="RaidRunHistory"
    local function duration(seconds)
        if not seconds then return "Start not tracked" end
        seconds=math.max(0,math.floor(seconds))
        return string.format("%02d:%02d",math.floor(seconds/60),seconds%60)
    end
    local function recordRun(packet)
        table.insert(history,1,{seconds=raidStartedAt and os.clock()-raidStartedAt or nil,raid=type(packet)=="table" and packet.Raid or manager.autoRaid.raid,difficulty=type(packet)=="table" and packet.Difficulty or manager.autoRaid.difficulty,won=type(packet)=="table" and packet.Won==true})
        while #history>5 do table.remove(history) end
        local lines={}
        for index,run in ipairs(history) do lines[#lines+1]=index..". "..tostring(run.raid).." / "..tostring(run.difficulty).." | "..duration(run.seconds).." | "..(run.won and "Clear" or "Ended") end
        historyLabel.Text=table.concat(lines,"\n")
        runClock.Text="Last run: "..duration(history[1].seconds)
        raidStartedAt=nil
    end
    manager.refreshAutoRaid=function()
        hide.Text=manager.autoRaid.hideUI and "ON" or "OFF"
        hide:SetAttribute("ToggleState",manager.autoRaid.hideUI)
        hide.BackgroundColor3=manager.autoRaid.hideUI and C.selected or C.field
        for screen,record in pairs(watchedUI) do syncRaid(screen,record) end
        local spec=raidSpec()
        toggle.Text=manager.autoRaid.enabled and "ON" or "OFF" toggle:SetAttribute("ToggleState",manager.autoRaid.enabled)
        toggle.BackgroundColor3=manager.autoRaid.enabled and C.selected or C.field
        raidButton.Text=spec and spec.Name or manager.autoRaid.raid diffButton.Text=manager.autoRaid.difficulty
    end
    manager.exportAutoRaid=function() local o=manager.autoRaid return {enabled=o.enabled,hideUI=o.hideUI,raid=o.raid,difficulty=o.difficulty} end
    manager.restoreAutoRaid=function(raw)
        raw=type(raw)=="table" and raw or {}
        manager.autoRaid.enabled=raw.enabled==true
        manager.autoRaid.hideUI=raw.hideUI==true
        for _,spec in ipairs(data.Raids or {}) do if spec.Id==raw.raid then manager.autoRaid.raid=raw.raid break end end
        manager.autoRaid.difficulty="Normal"
        local spec=raidSpec()
        for _,diff in ipairs(spec and spec.Difficulties or {}) do if diff.Id==raw.difficulty then manager.autoRaid.difficulty=diff.Id break end end
        manager.refreshAutoRaid()
    end
    local stall,recovery,nextReset=nil,nil,0
    local function stopMoving()
        stall=nil
        stopDash() restoreJump()
        generation=generation+1
        local char=player.Character local humanoid=char and char:FindFirstChildOfClass("Humanoid") local root=char and char:FindFirstChild("HumanoidRootPart")
        if walking and humanoid and root then humanoid:MoveTo(root.Position) end
    end
    function manager.pauseRaidForFishing()
        if manager.raidTrip then manager.raidTrip.fishing=true return true end
        local id=player:GetAttribute("InRaid")
        if not id then return true end
        if not manager.autoRaid.enabled or id~=manager.autoRaid.raid or finished then return false end
        local char=player.Character
        if not char then return false end
        local spec=raidSpec()
        local folder=spec and spec.Map and workspace:FindFirstChild(spec.Map.Folder or "")
        manager.raidTrip={raid=id,fishing=true,pivot=char:GetPivot(),run=folder and folder:FindFirstChild("Run"),doneTrying=true}
        stopMoving()
        return true
    end
    function manager.canYieldRaid()
        local id=player:GetAttribute("InRaid")
        return not finished and (not id or (manager.autoRaid.enabled and id==manager.autoRaid.raid))
    end
    function manager.pauseRaidForGate(gate,char,manual)
        local id=player:GetAttribute("InRaid")
        if finished then return false,"Finishing raid before gateway entry." end
        if id and (not manager.autoRaid.enabled or id~=manager.autoRaid.raid) then
            return false,"Manual or different raid active."
        end
        local trip=manager.raidTrip
        if trip and (trip.invalid or (trip.closed and not id) or (party and party.State=="lobby")) then
            manager.raidTrip=nil trip=nil
        end
        if trip then
            -- A new gate replaces only the visit, never the original raid checkpoint.
            trip.gate=gate trip.manual=manual trip.inside=false trip.exited=false
            trip.returning=false trip.tries=0 trip.waitUntil=nil trip.missingSince=nil
            trip.seenGate=false trip.doneTrying=false trip.retryDeadline=os.clock()+35
            stopMoving()
            return true
        end
        if not id then return true end
        local spec=raidSpec()
        local folder=spec and spec.Map and workspace:FindFirstChild(spec.Map.Folder or "")
        manager.raidTrip={gate=gate,raid=id,retryDeadline=os.clock()+35,pivot=char:GetPivot(),run=folder and folder:FindFirstChild("Run"),manual=manual}
        stopMoving()
        statusLabel.Text="Raid movement paused for "..gate.Name.."."
        return true
    end
    local function raidLocation(spec,root)
        local folder=spec and spec.Map and workspace:FindFirstChild(spec.Map.Folder or "")
        local run=folder and folder:FindFirstChild("Run")
        local closest,dist=nil,math.huge
        if run then
            for _,npc in ipairs(run:GetChildren()) do
                if npc:IsA("Model") then
                    local part=npc:FindFirstChild("HumanoidRootPart") or npc.PrimaryPart
                    if part then
                        local d=(part.Position-root.Position).Magnitude
                        if d<dist then closest=part dist=d end
                    end
                end
            end
        end
        return run,closest,dist
    end
    local function resumeTrip(trip)
        if not manager.autoRaid.enabled then manager.raidTrip=nil return end
        if not trip.inside and not trip.doneTrying and manager.autoGateway and manager.gatewayFloorReady() and trip.gate and trip.gate.Parent==workspace:FindFirstChild("ActiveGateway") and trip.gate.Parent and os.clock()<(trip.retryDeadline or 0)
            and (manager.gatewayChoice=="Any" or manager.gatewayChoice==trip.gate.Name) then
            statusLabel.Text="Raid paused. Waiting for gateway retry." return
        end
        local now=os.clock()
        if now<(trip.waitUntil or 0) then return end
        if trip.invalid or finished or manager.autoRaid.raid~=trip.raid or (party and party.Raid and party.Raid~=trip.raid)
            or (party and party.State=="lobby") then
            if finished or (trip.closed and not player:GetAttribute("InRaid")) or (party and party.State=="lobby") then
                manager.raidTrip=nil lastRequest=now
                statusLabel.Text="Previous raid finished. Resuming Auto Raid."
                return
            end
            manager.autoRaid.enabled=false manager.raidTrip=nil
            manager.refreshAutoRaid() remember()
            statusLabel.Text="Previous raid ended. Auto Raid stopped without starting another run."
            return
        end
        local char=player.Character
        local hum=char and char:FindFirstChildOfClass("Humanoid")
        local root=char and char:FindFirstChild("HumanoidRootPart")
        if not root or not hum or hum.Health<=0 then statusLabel.Text="Waiting for character to return." return end
        local id=player:GetAttribute("InRaid")
        local run,anchor,distance=raidLocation(raidSpec(),root)
        if trip.closed and not id then
            trip.closedSince=trip.closedSince or now
            if now-trip.closedSince>8 then trip.invalid=true end
            statusLabel.Text="Checking previous raid after gate exit." return
        end
        if (id and id~=trip.raid) or (not id and not (run and run==trip.run)) then
            statusLabel.Text="Waiting for "..trip.raid.." to sync. New runs blocked." return
        end
        if id==trip.raid and (distance<250 or (trip.pivot and (root.Position-trip.pivot.Position).Magnitude<18)) then
            manager.raidTrip=nil lastRequest=now
            manager.refreshGateway()
            statusLabel.Text="Back in "..trip.raid..". Resuming route." return
        end
        local dest=trip.pivot
        if anchor and (not dest or (trip.tries or 0)>=2) then dest=CFrame.new(anchor.Position+Vector3.new(0,3,5)) end
        if not dest then statusLabel.Text="Waiting for the previous raid map to load." return end
        trip.returning=true trip.tries=(trip.tries or 0)+1 trip.waitUntil=now+math.min(10,trip.tries*1.5)
        char:PivotTo(dest)
        root.AssemblyLinearVelocity=Vector3.zero
        hum:MoveTo(root.Position)
        statusLabel.Text="Returning to the previous "..trip.raid.." run."
    end
    toggle.Activated:Connect(function()
        manager.autoRaid.enabled=not manager.autoRaid.enabled
        if not manager.autoRaid.enabled then recovery=nil manager.raidTrip=nil stopMoving() end
        manager.refreshAutoRaid() remember()
    end)
    raidButton.Activated:Connect(function()
        local choices={} for _,spec in ipairs(data.Raids or {}) do choices[#choices+1]={Id=spec.Id,Label=spec.Name} end
        manager.openChoice("Raid",choices,manager.autoRaid.raid,function(value)
            if manager.raidTrip or player:GetAttribute("InRaid") then statusLabel.Text="Leave your current raid before changing raid." return end
            manager.autoRaid.raid=value manager.autoRaid.difficulty="Normal" party=nil finished=false stopMoving() manager.refreshAutoRaid() remember()
        end,raidButton,"AutoRaidOption_")
    end)
    diffButton.Activated:Connect(function()
        local choices={} local spec=raidSpec()
        for _,diff in ipairs(spec and spec.Difficulties or {}) do choices[#choices+1]={Id=diff.Id,Label=diff.Name or diff.Id} end
        manager.openChoice("Raid difficulty",choices,manager.autoRaid.difficulty,function(value)
            if player:GetAttribute("InRaid") then statusLabel.Text="Difficulty will apply to the next raid." end
            manager.autoRaid.difficulty=value manager.refreshAutoRaid() remember()
        end,diffButton,"AutoRaidDifficultyOption_")
    end)
    local connection
    if event and event:IsA("RemoteEvent") then
        connection=event.OnClientEvent:Connect(function(kind,packet)
            if not alive then return end
            if kind=="party" or kind=="started" then
                party=packet
                if type(party)=="table" and (party.State=="boss" or party.State=="cinematic") then stopMoving() end
                if type(party)=="table" and party.State=="lobby" then finished=false manager.raidTrip=nil end
                if kind=="started" then manager.raidTrip=nil end
                if kind=="started" then recovery=nil stall=nil nextReset=0 raidStartedAt=os.clock() finished=false cleared={} visited=setmetatable({},{__mode="k"}) generation=generation+1 end
            elseif kind=="stageCleared" and type(packet)=="table" then cleared[packet.Marker or ""]=true
            -- raidView is emitted every combat tick, including ordinary raid NPCs.
            -- Only authoritative party boss/cinematic states should stop the route.
            elseif kind=="result" then if manager.raidTrip then manager.raidTrip.invalid=true end if not finished then recordRun(packet) end finished=true stopMoving() lastRequest=os.clock()
            elseif kind=="closed" then
                if recovery then recovery.closed=true end
                if manager.raidTrip then manager.raidTrip.closed=true end
                party=nil finished=false raidStartedAt=nil stopMoving()
            elseif kind=="toast" and manager.autoRaid.enabled then statusLabel.Text=tostring(packet) end
        end)
    end
    local function valid(token,char)
        return not stopped and alive and manager.autoRaid.enabled and not manager.raidTrip and not manager.enteringGate and generation==token and player.Character==char and not finished and player:GetAttribute("InRaid")==manager.autoRaid.raid
    end
    local function targets(spec,root)
        local folder=workspace:FindFirstChild(spec.Map and spec.Map.Folder or "")
        local run=folder and folder:FindFirstChild("Run")
        if not run then return {} end
        local list={}
        local ranks={} for index,stage in ipairs(spec.Stages or {}) do ranks[stage.Marker]={rank=index,range=stage.Range or 30} end
        for _,obj in ipairs(run:GetChildren()) do
            if obj:IsA("Model") then
                local stage=ranks[obj:GetAttribute("Stage")]
                local targetRoot=obj:FindFirstChild("HumanoidRootPart") or obj.PrimaryPart
                local humanoid=obj:FindFirstChildOfClass("Humanoid")
                local isBoss=spec.Map and obj.Name==spec.Map.BossModel or obj.Name:lower():find("boss",1,true)
                if targetRoot and not cleared[obj:GetAttribute("Stage") or ""] and (stage or isBoss) and (not humanoid or humanoid.Health>0) and not visited[obj] then
                    list[#list+1]={model=obj,part=targetRoot,rank=stage and stage.rank or 100,range=stage and stage.range or 35,distance=(targetRoot.Position-root.Position).Magnitude}
                end
            end
        end
        table.sort(list,function(a,b) return a.rank==b.rank and a.distance<b.distance or a.rank<b.rank end)
        return list
    end
    -- Map 1 only. Keep the timer across short pathfinding retries.
    local function blockedRaid()
        return manager.raidTrip or manager.enteringGate or player:GetAttribute("InGateway")
            or (manager.gateQueued and manager.gateQueued())
            or (manager.fishingPriority and manager.fishingPriority())
            or cleared.Stage3 or finished or (party and (party.State=="boss" or party.State=="cinematic" or party.State=="lobby"))
    end
    local function checkStall(target,root,humanoid)
        local now=os.clock()
        if not stall or stall.target~=target.model or stall.root~=root or (root.Position-stall.origin).Magnitude>=4 then
            stall={target=target.model,root=root,origin=root.Position,since=now}
            return false
        end
        if now-stall.since<15 or now<nextReset or blockedRaid() then return false end
        local spec=raidSpec()
        local folder=spec and spec.Map and workspace:FindFirstChild(spec.Map.Folder)
        local run=folder and folder:FindFirstChild("Run")
        if not run or target.model.Parent~=run then stall=nil return false end
        local spawnPart=folder:FindFirstChild(spec.Map.Spawn or "MahoragaRaidSpawn",true)
        local pos=spawnPart and spawnPart:IsA("BasePart") and spawnPart.Position
        if not pos then
            local first=spec.Stages and spec.Stages[1]
            for _,npc in ipairs(run:GetChildren()) do
                if first and npc:GetAttribute("Stage")==first.Marker then
                    local part=npc:FindFirstChild("HumanoidRootPart")
                    if part then pos=part.Position break end
                end
            end
        end
        if not pos then pos=Vector3.new(5216.24,-364.15,-19164.52) end
        recovery={old=player.Character,run=run,dest=pos+Vector3.new(0,4,0),deadline=now+35,tries=0}
        nextReset=now+60
        stopMoving()
        statusLabel.Text="Stuck for 15s. Respawning for the same raid..."
        humanoid.Health=0
        return true
    end
    local function recoverRaid(now)
        local rec=recovery
        if not rec then return false end
        if not manager.autoRaid.enabled or manager.autoRaid.raid~="Mahoraga" or finished then recovery=nil return false end
        if now>=rec.deadline then
            recovery=nil manager.autoRaid.enabled=false manager.refreshAutoRaid() remember()
            statusLabel.Text="Raid return unconfirmed. Auto Raid paused."
            return true
        end
        local char=player.Character
        local hum=char and char:FindFirstChildOfClass("Humanoid")
        local root=char and char:FindFirstChild("HumanoidRootPart")
        if char==rec.old or not root or not hum or hum.Health<=0 then return true end
        if rec.closed or player:GetAttribute("InRaid")~="Mahoraga" or not rec.run.Parent then
            statusLabel.Text="Checking original raid. New runs blocked."
            return true
        end
        local run,_,distance=raidLocation(raidSpec(),root)
        if run~=rec.run then return true end
        if distance<180 or (root.Position-rec.dest).Magnitude<18 then
            recovery=nil lastRequest=now
            statusLabel.Text="Back in the same raid. Walking to next NPC."
            return true
        end
        if now>=(rec.nextTry or 0) and rec.tries<3 then
            rec.tries=rec.tries+1 rec.nextTry=now+3
            char:PivotTo(CFrame.new(rec.dest))
            root.AssemblyLinearVelocity=Vector3.zero
            hum:MoveTo(root.Position)
            statusLabel.Text="Returning to Divine General..."
        end
        return true
    end
    local function walk(target)
        local walkOnly=manager.autoRaid.raid=="Mahoraga"
        local char=player.Character local humanoid=char and char:FindFirstChildOfClass("Humanoid") local root=char and char:FindFirstChild("HumanoidRootPart")
        if not humanoid or not root or humanoid.Health<=0 then return end
        local token=generation walking=true
        task.spawn(function()
            local ok,err=pcall(function()
                if not walkOnly then boostJump(humanoid) end
                local function active()
                    return valid(token,char) and humanoid.Health>0 and root.Parent and target.model.Parent and target.part.Parent and not cleared[target.model:GetAttribute("Stage") or ""]
                end
                local function flatDistance(a,b)
                    local d=a-b return Vector3.new(d.X,0,d.Z).Magnitude
                end
                local arrivalRange=math.max(4,target.range-3)
                local function reached()
                    return (root.Position-target.part.Position).Magnitude<=arrivalRange
                end
                local function nearWaypoint(position)
                    return flatDistance(root.Position,position)<4 and math.abs(root.Position.Y-position.Y)<8
                end
                local params
                if RaycastParams then
                    params=RaycastParams.new() params.FilterType=Enum.RaycastFilterType.Exclude
                    params.FilterDescendantsInstances={char,target.model} params.RespectCanCollide=true
                end
                local function jumpNow()
                    local now=os.clock()
                    if humanoid.FloorMaterial~=Enum.Material.Air and now-lastJump>=1.1 then
                        humanoid.Jump=true
                        humanoid:ChangeState(Enum.HumanoidStateType.Jumping)
                        lastJump=now
                        return true
                    end
                    return false
                end
                local function hopTarget(position)
                    if not params then return nil end
                    local delta=position-root.Position
                    local flat=Vector3.new(delta.X,0,delta.Z)
                    if flat.Magnitude<8 then return nil end
                    local direction=flat.Unit
                    local distance=math.min(12,flat.Magnitude)
                    local feet=(humanoid.HipHeight or 2)+(root.Size and root.Size.Y/2 or 1)
                    local low=workspace:Raycast(root.Position-Vector3.new(0,feet-.5,0),direction*7,params)
                    local landing=workspace:Raycast(root.Position+direction*distance+Vector3.new(0,5,0),Vector3.new(0,-26,0),params)
                    if not landing or landing.Normal.Y<.55 then return nil end
                    local goal=landing.Position+Vector3.new(0,feet,0)
                    local drop=root.Position.Y-goal.Y
                    if drop>16 or drop< -3 or (not low and drop<3) then return nil end
                    local side=Vector3.new(-direction.Z,0,direction.X)*2
                    for _,offset in ipairs({Vector3.new(0,0,0),side,side*-1}) do
                        if workspace:Raycast(root.Position+offset+Vector3.new(0,3,0),direction*(distance+2),params) then return nil end
                    end
                    return goal
                end
                local function clearRoute(position)
                    if not params then return false end
                    local delta=position-root.Position
                    local flat=Vector3.new(delta.X,0,delta.Z)
                    if flat.Magnitude<1 or math.abs(delta.Y)>6 then return false end
                    local side=Vector3.new(-flat.Unit.Z,0,flat.Unit.X)*2
                    for _,offset in ipairs({Vector3.new(0,0,0),side,side*-1}) do
                        if workspace:Raycast(root.Position+offset,flat,params) then return false end
                    end
                    -- Do not steer/dash across a hole merely because the air is clear.
                    for step=1,math.ceil(flat.Magnitude/6) do
                        local distance=math.min(flat.Magnitude,step*6)
                        if not workspace:Raycast(root.Position+flat.Unit*distance+Vector3.new(0,3,0),Vector3.new(0,-12,0),params) then return false end
                    end
                    return true
                end
                local began=os.clock()
                local failures=0
                while active() and not reached() and os.clock()-began<120 do
                    local destination=target.part.Position
                    local delta=destination-root.Position
                    -- Bounded legs keep large maps within the pathfinder's useful range.
                    local goal=delta.Magnitude>160 and root.Position+delta.Unit*160 or destination
                    local points
                    statusLabel.Text="Moving to "..target.model.Name.." | "..math.floor(delta.Magnitude).." studs"
                    if walkOnly and checkStall(target,root,humanoid) then return end
                    local hop=not walkOnly and hopTarget(goal)
                    if hop then
                        points={{Position=hop,Action=Enum.PathWaypointAction.Jump}}
                    elseif clearRoute(goal) then
                        points={{Position=goal}}
                    else
                        local path=game:GetService("PathfindingService"):CreatePath({AgentRadius=2,AgentHeight=5,AgentCanJump=not walkOnly,WaypointSpacing=12})
                        local computed=false local pathOK=false
                        task.spawn(function() pathOK=pcall(function() path:ComputeAsync(root.Position,goal) end) computed=true end)
                        local deadline=os.clock()+2
                        while not computed and active() and os.clock()<deadline do task.wait(.05) end
                        if not active() then return end
                        if computed and pathOK and path.Status==Enum.PathStatus.Success then points=path:GetWaypoints() end
                        if not points or #points==0 then
                            -- Try a shorter, verified open leg when a distant endpoint has no navmesh.
                            local flat=Vector3.new(delta.X,0,delta.Z)
                            local short=flat.Magnitude>1 and root.Position+flat.Unit*math.min(32,flat.Magnitude) or goal
                            if clearRoute(short) then points={{Position=short}} else points={} end
                        end
                    end
                    local legStart=root.Position
                    for _,waypoint in ipairs(points) do
                        if not active() or reached() then break end
                        -- Path waypoint 1 is usually under the feet, not at root height.
                        if not nearWaypoint(waypoint.Position) then
                            local waypointStart=root.Position
                            local segment=waypoint.Position-waypointStart
                            local segmentFlat=Vector3.new(segment.X,0,segment.Z)
                            local waypointJumped=false
                            if not walkOnly and waypoint.Action==Enum.PathWaypointAction.Jump then waypointJumped=jumpNow() end
                            local function passedWaypoint()
                                local remaining=flatDistance(root.Position,waypoint.Position)
                                if remaining<4 then return true end
                                if segmentFlat.Magnitude<1 then return false end
                                local direction=segmentFlat.Unit
                                local offset=root.Position-waypointStart
                                local along=offset.X*direction.X+offset.Z*direction.Z
                                local across=math.abs(offset.X*direction.Z-offset.Z*direction.X)
                                return along>=segmentFlat.Magnitude-2 and across<6
                            end
                            local previousPosition=root.Position
                            local bestRemaining=flatDistance(root.Position,waypoint.Position)
                            local lastProgress=os.clock()
                            local deadline=os.clock()+8
                            local lastMove=-math.huge
                            repeat
                                if not active() or reached() then break end
                                local now=os.clock()
                                -- Do not steer back toward a landing point already crossed in the air.
                                if passedWaypoint() then
                                    stopDash()
                                    humanoid:MoveTo(root.Position)
                                    break
                                end
                                if now-lastMove>=.25 then humanoid:MoveTo(waypoint.Position) lastMove=now end
                                local remaining=flatDistance(root.Position,waypoint.Position)
                                if remaining<bestRemaining-1 then bestRemaining=remaining lastProgress=now end
                                if nearWaypoint(waypoint.Position) then break end
                                local travel=flatDistance(root.Position,waypoint.Position)
                                local levelTravel=math.abs(root.Position.Y-waypoint.Position.Y)<4 and travel>12
                                if not walkOnly and not waypointJumped and (hopTarget(waypoint.Position) or now-lastProgress>.65 or (levelTravel and now-lastJump>=1.4)) then
                                    waypointJumped=jumpNow() or waypointJumped
                                end
                                if now-lastProgress>1.5 or now>deadline then break end
                        local delta=waypoint.Position-root.Position
                        local flat=Vector3.new(delta.X,0,delta.Z)
                        -- Match the game's dash speed; shorten bursts near turns/NPCs.
                        if not walkOnly and params and flat.Magnitude>7 and delta.Y<5 and delta.Y> -18 and now-lastDash>=1.1 and not dashForce then
                            local params=RaycastParams.new()
                            params.FilterType=Enum.RaycastFilterType.Exclude
                            params.FilterDescendantsInstances={char}
                            params.RespectCanCollide=true
                            local direction=flat.Unit
                            local distance=math.min(25,flat.Magnitude-6,math.max(0,(root.Position-destination).Magnitude-arrivalRange))
                            local side=Vector3.new(-direction.Z,0,direction.X)*2
                            local clear=distance>3
                            for _,offset in ipairs({Vector3.new(0,0,0),side,side*-1}) do
                                if workspace:Raycast(root.Position+offset,direction*(distance+4),params) then clear=false break end
                            end
                            -- Airborne dash needs foot clearance and a nearby landing, not a flat navmesh.
                            local feet=(humanoid.HipHeight or 2)+(root.Size and root.Size.Y/2 or 1)
                            if humanoid.FloorMaterial==Enum.Material.Air and workspace:Raycast(root.Position-Vector3.new(0,feet-.5,0),direction*(distance+2),params) then clear=false end
                            local landing=workspace:Raycast(root.Position+direction*(distance+2)+Vector3.new(0,3,0),Vector3.new(0,-24,0),params)
                            if clear and landing and landing.Normal.Y>=.55 then
                                lastDash=now
                                local force=Instance.new("BodyVelocity")
                                force.Name="RaidDash"
                                force.Velocity=direction*100
                                force.MaxForce=Vector3.new(100000,0,100000)
                                force.P=100000
                                force.Parent=root dashForce=force
                                task.delay(distance/100,function()
                                    force:Destroy()
                                    if dashForce==force then dashForce=nil end
                                end)
                            end
                        end

                                task.wait(.05)
                            until nearWaypoint(waypoint.Position)
                            stopDash()
                            if passedWaypoint() and humanoid.FloorMaterial==Enum.Material.Air then
                                humanoid:MoveTo(root.Position)
                                local landingDeadline=os.clock()+2.5
                                while active() and humanoid.FloorMaterial==Enum.Material.Air and os.clock()<landingDeadline do task.wait(.05) end
                            end
                            if os.clock()-lastProgress>1.5 or os.clock()>deadline then break end
                        end
                    end
                    if flatDistance(root.Position,legStart)<2 then
                        failures=failures+1
                        statusLabel.Text="Replanning route to "..target.model.Name.." ("..failures..")"
                        task.wait(.3)
                        if failures>=3 then break end
                    else failures=0 end
                end
                stopDash()
                if active() and reached() then
                    stall=nil
                    visited[target.model]=true
                    humanoid:MoveTo(root.Position)
                    local prompt=target.model:FindFirstChildWhichIsA("ProximityPrompt",true)
                    if prompt and prompt.Enabled and type(fireproximityprompt)=="function"
                        and not (prompt.Name.." "..prompt.ActionText.." "..prompt.ObjectText):lower():find("guild",1,true)
                        and (root.Position-target.part.Position).Magnitude<=(prompt.MaxActivationDistance or 10) then fireproximityprompt(prompt) end
                    statusLabel.Text="Reached "..target.model.Name..". Next NPC in 1s."
                    task.wait(1)
                elseif active() then
                    humanoid:MoveTo(root.Position)
                    statusLabel.Text="Route unavailable. Retrying "..target.model.Name.."."
                    task.wait(.5)
                end
            end)
            stopDash() restoreJump()
            walking=false
            if not ok then statusLabel.Text="Raid movement error: "..tostring(err) end
        end)
    end
    local function pulse()
        if stopped or not alive then return end
        local gateId=player:GetAttribute("InGateway")
        local raidId=player:GetAttribute("InRaid")
        local now=os.clock()
        if gateId~=manager.lastGateId then
            manager.lastGateId=gateId manager.expiredGate=nil
            local trip=manager.raidTrip
            if trip and gateId then
                if trip.gate and trip.gate.Name~=gateId then manager.markGateDone(trip.gate) trip.gate=nil end
                trip.exited=false trip.returning=false trip.tries=0 trip.missingSince=nil trip.seenGate=false
            end
        end
        if gateId and manager.expiredGate~=gateId then
            local folder=workspace:FindFirstChild("ActiveGateway")
            local gate=folder and folder:FindFirstChild(tostring(gateId))
            local trip=manager.raidTrip
            if not trip and raidId and manager.autoRaid.enabled and raidId==manager.autoRaid.raid then
                stopMoving()
                local root=player.Character and player.Character:FindFirstChild("HumanoidRootPart")
                trip={raid=raidId,gate=gate,run=root and raidLocation(raidSpec(),root),inside=true}
                manager.raidTrip=trip
            end
            if trip then
                trip.inside=true trip.gate=gate or trip.gate
                if gate then trip.seenGate=true trip.missingSince=nil
                else trip.missingSince=trip.missingSince or now end
                if trip.missingSince and now-trip.missingSince>=(trip.seenGate and 5 or 15) then manager.expiredGate=gateId end
            end
            if manager.expiredGate~=gateId then
                local message="Inside "..tostring(gateId).."."
                if manager.ui.gatewayStatus.Text~=message then manager.ui.gatewayStatus.Text=message end
                statusLabel.Text=message.." Raid movement paused."
                task.delay(.25,pulse) return
            end
        end
        if manager.enteringGate then statusLabel.Text="Entering gateway." task.delay(.25,pulse) return end
        if not manager.autoRaid.enabled then statusLabel.Text="Auto Raid off." task.delay(.25,pulse) return end
        local trip=manager.raidTrip
        if trip and trip.inside and not trip.exited then
            trip.exited=true trip.waitUntil=now+1
            manager.markGateDone(trip.gate)
        end
        -- A pending gate cannot own movement until join() has taken the checkpoint.
        if finished then
            if now-lastRequest>4 and event then event:FireServer("return") lastRequest=now end
            statusLabel.Text="Finishing raid. Waiting for lobby."
            task.delay(.25,pulse) return
        end
        if manager.gateQueued and manager.gateQueued() and not trip then
            if walking then stopMoving() end
            statusLabel.Text="Waiting for gateway entry." task.delay(.25,pulse) return
        end
        if manager.fishingPriority and manager.fishingPriority() then
            if walking then stopMoving() end
            if finished and now-lastRequest>4 and event then event:FireServer("return") lastRequest=now end
            statusLabel.Text="Paused for Fishing." task.delay(.25,pulse) return
        end
        if manager.raidTrip then
            local ok,err=pcall(resumeTrip,manager.raidTrip)
            if not ok then statusLabel.Text="Raid return pending: "..tostring(err) end
            task.delay(.25,pulse) return
        end
        if recovery then
            local ok,waiting=pcall(recoverRaid,now)
            if not ok then statusLabel.Text="Retrying raid return..." end
            if not ok or waiting then task.delay(.25,pulse) return end
        end
        if raidStartedAt then runClock.Text="Run time: "..duration(os.clock()-raidStartedAt) end
        if manager.autoRaid.enabled and not walking then
            local spec=raidSpec() local now=os.clock()
            if not spec or not event then statusLabel.Text="Raid data/remotes unavailable."
            elseif finished then
                if now-lastRequest>4 then event:FireServer("return") lastRequest=now end
            elseif player:GetAttribute("InRaid") then
                if cleared.Stage3 and manager.autoRaid.raid=="Mahoraga" or party and (party.State=="boss" or party.State=="cinematic") then statusLabel.Text="Holding position after Megumi / raid boss. Waiting for result."
                elseif player:GetAttribute("InRaid")~=manager.autoRaid.raid then statusLabel.Text="Waiting until you leave the other raid."
                else
                    local char=player.Character local root=char and char:FindFirstChild("HumanoidRootPart")
                    local list=root and targets(spec,root) or {}
                    if not list[1] then stall=nil end
                    if list[1] then walk(list[1])
                    elseif now-lastRequest>8 then visited=setmetatable({},{__mode="k"}) lastRequest=now statusLabel.Text="Route visited. Checking for next stage / retry."
                    else statusLabel.Text="Waiting for raid NPCs / next stage." end
                end
            elseif now-lastRequest>=3 then
                if manager.silentActive and manager.silentActive() then
                    statusLabel.Text="Holding for the Silent Night event."
                    if party and party.Leader==player.UserId and party.State=="lobby" then event:FireServer("leave") party=nil end
                elseif not party then event:FireServer("create",manager.autoRaid.raid) statusLabel.Text="Creating raid lobby."
                elseif party.Leader~=player.UserId then statusLabel.Text="Waiting for your party leader."
                elseif party.Raid~=manager.autoRaid.raid then statusLabel.Text="Current party belongs to another raid. Leave it before switching."
                elseif party.State=="lobby" then
                    if party.Difficulty~=manager.autoRaid.difficulty then event:FireServer("difficulty",manager.autoRaid.difficulty) statusLabel.Text="Setting raid difficulty."
                    else event:FireServer("start") statusLabel.Text="Starting "..spec.Name.." / "..manager.autoRaid.difficulty end
                end
                lastRequest=now
            end
        end
        task.delay(.25,pulse)
    end
    manager.refreshAutoRaid()
    if type(task.delay)=="function" then task.delay(.25,pulse) end
    gui.Destroying:Connect(function() stopped=true stopMoving() if connection then connection:Disconnect() end end)
end

do
    local pane=manager.ui.guildPane
    local ok,data=pcall(function() return require(RS:FindFirstChild("GuildExpeditionData")) end)
    data=ok and type(data)=="table" and type(data.TIERS)=="table" and data or {TIERS={}}
    local options={enabled=false,tiers={},weather={}}
    local stopped=false
    local snapshot,receivedAt,lastPoll=nil,0,-math.huge
    local planned=nil
    local revision=0
    local weatherName=player:GetAttribute("CurrentWeather")
    local connections={}
    panelLabel(pane,"GUILD EXPEDITIONS")
    local row=panelRow(pane,44)
    text(row,"Auto Claim / Restart",UDim2.fromOffset(10,0),UDim2.new(1,-130,1,0),13)
    local toggle=button(row,"OFF",UDim2.new(1,-110,0,6),UDim2.fromOffset(100,32)) toggle.Name="AutoExpeditionToggle"
    local function dropdown(label,name)
        local r=panelRow(pane,44)
        text(r,label,UDim2.fromOffset(10,0),UDim2.new(1,-195,1,0),13)
        local b=button(r,"None",UDim2.new(1,-180,0,6),UDim2.fromOffset(170,32)) b.Name=name dropdownChevron(b) return b
    end
    local tiersButton=dropdown("Expeditions (choose 2)","ExpeditionSelector")
    local weatherButton=dropdown("Claim only in weather","ExpeditionWeatherSelector")
    local statusLabel=text(panelRow(pane,78),"Off. Choose 2 expeditions and allowed weather.",UDim2.fromOffset(10,0),UDim2.new(1,-20,1,0),12) statusLabel.Name="ExpeditionStatus"
    local runLabel=text(panelRow(pane,88),"Run status: waiting",UDim2.fromOffset(10,0),UDim2.new(1,-20,1,0),12) runLabel.Name="ExpeditionRuns"
    panelLabel(pane,"Waits for all current runs. Uses the lowest eligible free card. Closed runs are retried.")
    local function copy(values) local out={} for k,v in pairs(values) do if v then out[k]=true end end return out end
    local function count(values) local n=0 for _,v in pairs(values) do if v then n=n+1 end end return n end
    local function weatherChoices()
        local choices={{Id="Clear",Label="Clear"}}
        for _,name in ipairs(manager.weatherCatalog or {}) do choices[#choices+1]={Id=name,Label=name} end
        return choices
    end
    local function refresh()
        toggle.Text=options.enabled and "ON" or "OFF" toggle:SetAttribute("ToggleState",options.enabled)
        toggle.BackgroundColor3=options.enabled and C.selected or C.field
        tiersButton.Text=count(options.tiers).." selected" weatherButton.Text=count(options.weather).." selected"
    end
    manager.exportExpedition=function() return {enabled=options.enabled,tiers=copy(options.tiers),weather=copy(options.weather)} end
    manager.restoreExpedition=function(raw)
        raw=type(raw)=="table" and raw or {}
        options={enabled=raw.enabled==true,tiers={},weather={}}
        for index in ipairs(data.TIERS) do if type(raw.tiers)=="table" and raw.tiers[tostring(index)]==true then options.tiers[tostring(index)]=true end end
        for _,choice in ipairs(weatherChoices()) do if type(raw.weather)=="table" and raw.weather[choice.Id]==true then options.weather[choice.Id]=true end end
        planned=nil snapshot=nil revision=revision+1 refresh()
    end
    toggle.Activated:Connect(function() options.enabled=not options.enabled revision=revision+1 planned=nil snapshot=nil refresh() remember() end)
    tiersButton.Activated:Connect(function()
        local choices={} for index,tier in ipairs(data.TIERS) do choices[#choices+1]={Id=tostring(index),Label=tier.Numeral.." - "..tier.Name} end
        manager.openChoice("Choose 2 expeditions",choices,function() return options.tiers end,function(values)
            if #values>2 then statusLabel.Text="Choose at most 2 expeditions." return end
            options.tiers={} for _,id in ipairs(values) do options.tiers[id]=true end
            revision=revision+1 planned=nil refresh() remember()
        end,tiersButton,"ExpeditionOption_",true)
    end)
    weatherButton.Activated:Connect(function()
        manager.openChoice("Allowed claim weather",weatherChoices(),function() return options.weather end,function(values)
            options.weather={} for _,name in ipairs(values) do options.weather[name]=true end
            revision=revision+1 planned=nil refresh() remember()
        end,weatherButton,"ExpeditionWeatherOption_",true)
    end)
    local weatherRemote=RS:FindFirstChild("WeatherSync")
    if weatherRemote then connections[#connections+1]=weatherRemote.OnClientEvent:Connect(function(packet)
        if type(packet)=="table" then weatherName=packet.Active and packet.Name or "Clear" end
    end) end
    connections[#connections+1]=player:GetAttributeChangedSignal("CurrentWeather"):Connect(function() weatherName=player:GetAttribute("CurrentWeather") end)
    local function request(action,...)
        local folder=RS:FindFirstChild("GuildExpeditionRemotes") local remote=folder and folder:FindFirstChild("Request")
        if not remote or not remote:IsA("RemoteFunction") then return false,"Guild Expedition remote unavailable." end
        local token=revision
        local success,result=pcall(remote.InvokeServer,remote,action,...)
        if stopped or not alive or not options.enabled or token~=revision then return false,"Cancelled" end
        if not success or type(result)~="table" then return false,"Request failed. Retrying." end
        if result.ok~=true then return false,tostring(result.err or "Server rejected request.") end
        return true,result.data
    end
    local function step()
        if not options.enabled then statusLabel.Text="Off." return end
        if count(options.tiers)~=2 then statusLabel.Text="Choose exactly 2 expeditions." return end
        if count(options.weather)==0 then statusLabel.Text="Choose allowed weather before enabling claims." return end
        if not snapshot or os.clock()-lastPoll>=6 then
            local success,state=request("State") lastPoll=os.clock()
            if success and type(state)=="table" and type(state.Now)=="number" and type(state.Mine)=="table" then snapshot=state receivedAt=os.clock()
            else snapshot=nil statusLabel.Text=tostring(state) end
            return
        end
        if not snapshot.InGuild then statusLabel.Text="Join a guild first." return end
        local now=snapshot.Now+(os.clock()-receivedAt)
        local ready,active,mine,lines=0,0,{},{}
        for _,run in ipairs(snapshot.Mine) do
            mine[run.Tier]=true
            if type(run.EndsAt)~="number" then snapshot=nil return end
            local remaining=math.max(0,math.ceil(run.EndsAt-now))
            if remaining==0 then ready=ready+1 else active=active+1 end
            local tier=data.TIERS[run.Tier]
            lines[#lines+1]=(tier and tier.Name or tostring(run.Tier))..": "..(remaining==0 and "Ready" or string.format("%02d:%02d:%02d",math.floor(remaining/3600),math.floor(remaining/60)%60,remaining%60))
        end
        runLabel.Text=#lines>0 and table.concat(lines,"\n") or "No active expeditions."
        if ready>0 then
            planned=nil
            if active>0 or ready<2 then statusLabel.Text="Waiting for both runs to finish. No individual claims." return end
            if not weatherName or not options.weather[weatherName] then statusLabel.Text="Ready. Waiting for allowed weather (now: "..tostring(weatherName or "Unknown")..")." return end
            local success,message=request("Claim","all")
            snapshot=nil
            statusLabel.Text=success and "Claim sent. Confirming before restart." or tostring(message)
            return
        end
        if active>=math.min(2,data.MAX_ACTIVE or 2) then planned=nil statusLabel.Text="Both expeditions running." return end
        local waiting="Waiting for selected expeditions to open."
        for index in ipairs(data.TIERS) do
            if options.tiers[tostring(index)] and not mine[index] then
                local tier=snapshot.Tiers and snapshot.Tiers[index]
                local run=tier and tier.Run
                local closed=run and type(run.EndsAt)=="number" and run.EndsAt>now and run.EndsAt-now<(data.JOIN_CUTOFF or 14400)
                if not closed and tier and tier.Fit and (tonumber(tier.Fit.Count) or 0)>0 then
                    if planned and planned.tier==index then
                        local card=planned.card planned=nil
                        local success,message=request("Join",index,card.BaseName,card.BorderLevel,card.IsShiny==true)
                        snapshot=nil statusLabel.Text=success and "Run sent. Confirming server state." or tostring(message)
                    else
                        local success,cards=request("Cards",index)
                        if success and type(cards)=="table" then
                            local best
                            for _,card in ipairs(cards) do
                                if type(card.BaseName)=="string" and type(card.BorderLevel)=="number" and type(card.FinalN)=="number" and (tonumber(card.Free) or 1)>0 and (not best or card.FinalN<best.FinalN) then best=card end
                            end
                            planned=best and {tier=index,card=best} or nil
                            statusLabel.Text=best and "Preparing "..data.TIERS[index].Name.." with "..best.BaseName or "No free eligible card."
                        else statusLabel.Text=tostring(cards) end
                    end
                    return
                elseif not closed then waiting="No eligible free card for "..data.TIERS[index].Name.."." end
            end
        end
        planned=nil statusLabel.Text=waiting
    end
    local function pulse()
        if stopped or not alive then return end
        local success,err=pcall(step)
        if not success then snapshot=nil planned=nil statusLabel.Text="Expedition error: "..tostring(err) end
        if not stopped and alive then task.delay(2,pulse) end
    end
    refresh() if type(task.delay)=="function" then task.delay(2,pulse) end
    gui.Destroying:Connect(function() stopped=true revision=revision+1 for _,c in ipairs(connections) do c:Disconnect() end end)
end


for _,control in ipairs({manager.ui.BossMapSelector,manager.ui.bossTargets,manager.ui.themeSelector,manager.ui.scaleSelector,manager.ui.loadoutSelector,manager.ui.profileSelector,manager.ui.eggSelector,title}) do dropdownChevron(control) end
for _,row in pairs(manager.ui.bossRows) do dropdownChevron(row.choose) end
dropdownChevron(manager.ui.gatewaySelector)
dropdownChevron(manager.ui.weatherSelector)
do
    panelLabel(weatherPane,"RARE CARDS • ROLLS & TOWER")
    local row=panelRow(weatherPane,44)
    text(row,"Discord alerts (shared webhook)",UDim2.fromOffset(10,0),UDim2.new(1,-130,1,0),13)
    local toggle=button(row,"OFF",UDim2.new(1,-110,0,6),UDim2.fromOffset(100,32))
    local limit=panelRow(weatherPane,44)
    text(limit,"Minimum rarity 1 / N (K, M, B, T)",UDim2.fromOffset(10,0),UDim2.new(1,-170,1,0),13)
    local box=field(limit,"RareCardThreshold","100M",UDim2.new(1,-154,0,6),UDim2.fromOffset(144,32))
    local stats=text(panelRow(weatherPane,76),"",UDim2.fromOffset(10,0),UDim2.new(1,-20,1,0),13)
    local last=text(panelRow(weatherPane,54),"No rare cards this session.",UDim2.fromOffset(10,0),UDim2.new(1,-20,1,0),12)
    local status=text(panelRow(weatherPane,42),"",UDim2.fromOffset(10,0),UDim2.new(1,-20,1,0),12)
    local enabled,threshold=false,100000000
    local rolls,hits,towerHits,started=0,0,0,nil
    local links,queue={},{}
    local sending=false
    local recent={}
    local function key(c)
        return tostring(c.BaseName or c.Name).."|"..tostring(c.BorderLevel or 1).."|"..tostring(c.IsShiny==true).."|"..tostring(tonumber(c.FinalN))
    end
    local ok,styles=pcall(function() return require(RS:FindFirstChild("BorderStyles")) end)
    local names=ok and type(styles)=="table" and styles.Names or {}
    local function formatN(n) return string.format("%.0f",n) end
    local function refresh()
        toggle.Text=enabled and "ON" or "OFF"
        toggle:SetAttribute("ToggleState",enabled)
        toggle.BackgroundColor3=enabled and C.selected or C.field
        box.Text=formatN(threshold)
        status.Text=enabled and (manager.gatewayWebhook=="" and "Enter a webhook URL above." or "Alerts enabled.") or "Discord alerts off."
    end
    function manager.exportRare()
        return {enabled=enabled,threshold=threshold}
    end
    function manager.restoreRare(raw)
        raw=type(raw)=="table" and raw or {}
        enabled=raw.enabled==true
        local n=tonumber(raw.threshold) or 100000000
        if n<1 or n>1e18 or n~=n then n=100000000 end
        if threshold~=math.floor(n) then
            threshold=math.floor(n)
            rolls,hits,towerHits,started=0,0,0,nil
            last.Text="Waiting for a card at this threshold."
        end
        table.clear(queue)
        refresh()
    end
    toggle.Activated:Connect(function()
        enabled=not enabled
        if not enabled then table.clear(queue) end
        refresh() remember()
    end)
    box.FocusLost:Connect(function()
        local digits,suffix=box.Text:upper():gsub("[,%s]",""):match("^([%d%.]+)([KMBT]?)$")
        local n=tonumber(digits)
        if n then n=n*(({K=1e3,M=1e6,B=1e9,T=1e12})[suffix] or 1) end
        if not n or n<1 or n>1e18 then refresh() status.Text="Invalid threshold. Try 100M." return end
        manager.restoreRare({enabled=enabled,threshold=n}) remember()
    end)
    local function send(line)
        if not enabled then return end
        local url=manager.gatewayWebhook
        if not url:match("^https://discord%.com/api/webhooks/%d+/[%w_%-]+$") and not url:match("^https://discordapp%.com/api/webhooks/%d+/[%w_%-]+$") then status.Text="Check the shared webhook URL." return end
        local http=type(request)=="function" and request or type(http_request)=="function" and http_request or (type(syn)=="table" and syn.request)
        if type(http)~="function" then status.Text="HTTP requests unavailable." return end
        if #queue>=150 then status.Text="Alert queue full." return end
        queue[#queue+1]=line
        status.Text="Queued "..#queue.." rare card alert(s)."
        if sending then return end
        sending=true
        task.spawn(function()
            task.wait(1)
            while alive and enabled and #queue>0 and manager.gatewayWebhook==url do
                local body="**Zenith | "..player.Name.."**"
                while #queue>0 and #body+#queue[1]<1850 do body=body.."\n"..table.remove(queue,1) end
                local payload=HttpService:JSONEncode({content=body,allowed_mentions={parse={}}})
                for attempt=1,3 do
                    if not alive or not enabled or manager.gatewayWebhook~=url then break end
                    local success,res=pcall(http,{Url=url,Method="POST",Headers={["Content-Type"]="application/json"},Body=payload})
                    local code=success and type(res)=="table" and tonumber(res.StatusCode) or 0
                    if code>=200 and code<300 then
                        status.Text="Discord received alerts (HTTP "..code..") • "..os.date("%H:%M:%S")
                        break
                    end
                    status.Text="Discord failed (HTTP "..code..") • attempt "..attempt
                    if attempt==3 or (code>0 and code<500 and code~=429) then break end
                    local delay=attempt*2
                    if code==429 then
                        local decoded,data=pcall(function() return HttpService:JSONDecode(res.Body) end)
                        if decoded and type(data)=="table" then delay=math.clamp(tonumber(data.retry_after) or delay,1,60)+.5 end
                    end
                    task.wait(delay)
                end
                task.wait(2)
            end
            table.clear(queue) sending=false
        end)
    end
    local function card(c,source,weather,fallback)
        if not alive or type(c)~="table" then return end
        local n=tonumber(c.FinalN)
        if not n or n<1 then return end
        if n>=threshold then
            local now=os.clock()
            local id=key(c)
            local prev=recent[id]
            if prev and now-prev.time<60 and (fallback or prev.fallback) then
                if not fallback then prev.fallback=false end
                return
            end
            recent[id]={time=now,fallback=fallback}
            for k,v in pairs(recent) do if now-v.time>60 then recent[k]=nil end end
        end
        local count=source=="Roll" and 1 or math.max(1,tonumber(c.Count) or 1)
        if source=="Roll" then
            started=started or os.clock() rolls=rolls+1
            if n>=threshold then hits=hits+1 end
        elseif n>=threshold and source~="Record" and source~="Manual" then towerHits=towerHits+count end
        if n<threshold then return end
        local level=c.BorderLevel or 1
        local line=source.." | "..tostring(c.BaseName or c.Name or "Unknown").." x"..count.." | 1/"..formatN(n).." | "..tostring(names[level] or ("Border "..level)).." | "..(c.IsShiny and "Shiny" or "Normal").." | "..tostring(weather or player:GetAttribute("CurrentWeather") or "Unknown")
        last.Text=line
        send(line:sub(1,700))
    end
    local function watch(remote)
        if not remote:IsA("RemoteEvent") or links[remote] then return end
        if remote.Name=="RollCard" then
            links[remote]=remote.OnClientEvent:Connect(function(c,err) if not err then card(c,"Roll") end end)
        elseif remote.Name=="TowerGenerate" then
            links[remote]=remote.OnClientEvent:Connect(function(p)
                if type(p)~="table" or p.Phase~="results" or p.Replay or type(p.Cards)~="table" then return end
                local source=tostring(p.Mode or player:GetAttribute("LastTowerMode") or "Tower").." F"..tostring(p.Floor or "?")
                local matches={}
                for _,c in pairs(p.Cards) do
                    if type(c)=="table" and (tonumber(c.FinalN) or 0)>=threshold then matches[#matches+1]=c end
                end
                table.sort(matches,function(a,b) return tonumber(a.FinalN)>tonumber(b.FinalN) end)
                for _,c in ipairs(matches) do card(c,source,p.Weather) end
                if matches[1] then last.Text=source.." | Best: "..tostring(matches[1].BaseName or matches[1].Name).." | 1/"..formatN(tonumber(matches[1].FinalN)).." | "..#matches.." qualifying entries" end
            end)
        end
    end
    for _,v in ipairs(RS:GetChildren()) do watch(v) end
    local function readRecord(attr)
        local ok,c=pcall(function() return HttpService:JSONDecode(player:GetAttribute(attr)) end)
        if ok and type(c)=="table" then return c end
    end
    for _,attr in ipairs({"DailyRarestPull","RarestPull"}) do
        links[attr]=player:GetAttributeChangedSignal(attr):Connect(function()
            local c=readRecord(attr)
            if not c or not enabled then return end
            local weather=player:GetAttribute("CurrentWeather")
            task.delay(8,function()
                if alive and enabled then card(c,"Record",weather or "Unknown",true) end
            end)
        end)
    end
    for _,mode in ipairs({"Ascension","Infinite","Christmas"}) do
        local attr=mode=="Ascension" and "AscensionHistory" or mode=="Christmas" and "XmasTowerHistory" or "TowerHistory"
        links[attr]=player:GetAttributeChangedSignal(attr):Connect(function()
            if not enabled then return end
            local startedAt=os.time()
            task.delay(12,function()
                if not alive or not enabled then return end
                local remote=RS:FindFirstChild("TowerGenerations")
                if not remote then return end
                local ok,data=pcall(remote.InvokeServer,remote,"list",nil,mode)
                local entry=ok and type(data)=="table" and type(data.List)=="table" and data.List[1]
                if not alive or not enabled or type(entry)~="table" then return end
                local stamp=tonumber(entry.Time or entry.Timestamp)
                if stamp and math.abs(stamp-startedAt)<45 then
                    card(entry.Best,mode.." F"..tostring(entry.Floor or "?"),entry.Weather,true)
                end
            end)
        end)
    end
    local resend=button(panelRow(weatherPane,44),"Send daily best to Discord",UDim2.fromOffset(8,6),UDim2.new(1,-16,0,32))
    resend.Activated:Connect(function()
        if not enabled then status.Text="Enable Discord alerts first." return end
        local c=readRecord("DailyRarestPull")
        if not c or (tonumber(c.FinalN) or 0)<threshold then status.Text="No daily best above threshold." return end
        recent[key(c)]=nil
        card(c,"Manual",c.Weather or "Unknown")
    end)
    links.add=RS.ChildAdded:Connect(watch)
    gui.Destroying:Connect(function() for _,link in pairs(links) do link:Disconnect() end table.clear(queue) end)
    local function tickStats()
        if not alive then return end
        local counter=tonumber(player:GetAttribute("LuckRollCounter"))
        local progress=counter and ("Luck counter: "..counter.."/100") or "Luck counter unavailable"
        local estimate="Average interval needs 3 rare rolls."
        if hits>=3 then estimate=string.format("Session average: %.0f rolls per hit (~%.1f min)",rolls/hits,(os.clock()-started)/hits/60) end
        stats.Text=progress.." | Rolls: "..rolls.." | Hits: "..hits.." | Tower hits: "..towerHits.."\n"..estimate
        task.delay(1,tickStats)
    end
    refresh() tickStats()
end
-- Trait controls are session-only. Never include them in profiles or auto-save.
(function()
    local pane=manager.ui.fishingPane
    local options=manager.fishing
    local enabled,advance,info,progress,feedback
    local request=RS:FindFirstChild("FishingRemotes")
    request=request and request:FindFirstChild("Request")
    local ok,data=pcall(function() return require(RS.FishingData) end)
    local areas=ok and data.AREAS
    local upgrades={}
    for key,upgrade in pairs(ok and data.UPGRADES or {}) do
        if type(upgrade)=="table" then
            local item=table.clone(upgrade)
            item.Id=item.Id or (type(key)=="string" and key)
            if type(item.Id)=="string" then
                item.Name=item.Name or item.Id
                upgrades[#upgrades+1]=item
            end
        end
    end
    table.sort(upgrades,function(a,b) return a.Id<b.Id end)

    local vim=game:GetService("VirtualInputManager")
    local touchId=69412
    local held,hold,track,fish,zone,oldVisible,tx,ty
    local raisedUI,priorOrder
    local reelOrder=2147483646
    local lastX,lastFish,lastTime
    local nextCast,nextRead,nextUnlock=0,0,0
    local state,goal,reading
    local function restoreIdentity()
        if type(setthreadidentity)=="function" then setthreadidentity(8) end
    end
    local function callListener(fn,...)
        local success=pcall(fn,...)
        restoreIdentity()
        return success
    end
    local function fireHold(isDown)
        if hold and hold.Parent and typeof(getconnections)=="function" then
            local sig=isDown and hold.InputBegan or hold.InputEnded
            local fake={
                UserInputType=Enum.UserInputType.MouseButton1,
                UserInputState=isDown and Enum.UserInputState.Begin or Enum.UserInputState.End,
                Position=Vector3.new(tx or 0,ty or 0,0),
            }
            local okFire=false
            for _,c in ipairs(getconnections(sig)) do
                if callListener(c.Function,fake) then okFire=true end
            end
            if okFire then return true end
        end
        return false
    end
    local function release()
        if held then
            if not fireHold(false) then
                pcall(function() vim:SendTouchEvent(touchId,2,tx,ty) end)
                pcall(function() vim:SendMouseButtonEvent(tx,ty,0,false,game,0) end)
            end
            held=false
        end
    end
    local function reset()
        release()
        if raisedUI and raisedUI.Parent and raisedUI.DisplayOrder==reelOrder then raisedUI.DisplayOrder=priorOrder end
        raisedUI,priorOrder=nil,nil
        if hold and hold.Parent and oldVisible~=nil then hold.Visible=oldVisible end
        hold,track,fish,zone,oldVisible,lastTime=nil,nil,nil,nil,nil,nil
    end
    local function toggle(title,key)
        local row=panelRow(pane,46)
        text(row,title,UDim2.fromOffset(10,0),UDim2.new(1,-126,1,0),13)
        local b=button(row,"OFF",UDim2.new(1,-110,0,7),UDim2.fromOffset(100,32))
        b.Name="Fishing_"..key
        b.Activated:Connect(function()
            options[key]=not options[key]
            manager.refreshFishing() remember()
        end)
        return b
    end
    local function label(h,msg)
        local l=text(panelRow(pane,h),msg,UDim2.fromOffset(10,0),UDim2.new(1,-20,1,0),13)
        l.TextWrapped=true
        return l
    end
    panelLabel(pane,"Fishing Island")
    enabled=toggle("Auto Fishing","enabled")
    advance=toggle("Auto Unlock & Move to Next Pier","advance")
    local upgradeToggle=toggle("Auto Upgrade (spends Shells)","autoUpgrade")
    local upgradeSelector=button(panelRow(pane,44),"Choose upgrades",UDim2.fromOffset(6,6),UDim2.new(1,-12,0,32))
    upgradeSelector.Activated:Connect(function()
        local choices={}
        for _,u in ipairs(upgrades) do
            choices[#choices+1]={Id=u.Id,Label=u.Name}
        end
        manager.openChoice("Auto Upgrade",choices,function() return options.upgradeChoices end,function(values)
            options.upgradeChoices=manager.normalizeFishingUpgradeChoices(values)
            manager.refreshFishing()
            remember()
        end,upgradeSelector,"FishingUpgrade_",true)
    end)
    actions(pane,{{"RETURN LOBBY",function()
        if manager.returnFishingLobby then manager.returnFishingLobby() end
    end}})
    local keepToggle=toggle("Auto Keep Better Buff (OFF = Release)","keepFish")
    local rarityRow=panelRow(pane,46)
    text(rarityRow,"Keep rarities (multi)",UDim2.fromOffset(10,0),UDim2.new(1,-250,1,0),13)
    local rarityButton=button(rarityRow,"Mythic, Exotic",UDim2.new(1,-240,0,7),UDim2.fromOffset(230,32))
    rarityButton.Name="FishingKeepRaritySelector" dropdownChevron(rarityButton)
    rarityButton.Activated:Connect(function()
        local choices={}
        for _,name in ipairs(manager.fishingRarities) do choices[#choices+1]={Id=name,Label=name} end
        manager.openChoice("Keep fish rarities",choices,function() return options.keepRarities end,function(values)
            options.keepRarities=manager.normalizeFishingRarities(values)
            manager.refreshFishing() remember()
        end,rarityButton,"FishingKeepRarity_",true)
    end)
    label(42,"Only selected rarities can be kept. No selection = release all. Better-buff comparison still applies.")
    info=label(44,"Visit Nyaw to reach Fishing Island.")
    progress=label(50,"Waiting for fishing data.")
    feedback=label(52,"Off")
    label(54,"Auto travel via Nyaw. Gate > Fishing > Raid. Keep the HOLD button clear while reeling.")
    panelLabel(pane,"Island progress")
    local rows={}
    if areas then for i,area in ipairs(areas) do rows[i]=label(44,area.Name) end end
    panelLabel(pane,"Gear & Tank")
    local shellsLabel=label(36,"Shells: ? | Tank: ?")
    local rodRows={}
    if ok and data.RODS then
        for i,rod in ipairs(data.RODS) do rodRows[i]=label(34,rod.Name.." | "..tostring(rod.Price).." Shells") end
    end
    local upgRows={}
    if ok then
        for i,u in ipairs(upgrades) do upgRows[i]=label(34,u.Name) end
    end
    local baitRows={}
    if ok and data.BAITS then
        for i,b in ipairs(data.BAITS) do baitRows[i]=label(34,b.Name.." | "..tostring(b.Price).." Shells · "..tostring(b.Text or "")) end
    end
    manager.refreshFishing=function()
        options.upgradeChoices=manager.normalizeFishingUpgradeChoices(options.upgradeChoices)
        local selectedUpgrades={}
        for _,upgrade in ipairs(upgrades) do
            if options.upgradeChoices[upgrade.Id] then selectedUpgrades[#selectedUpgrades+1]=upgrade.Name end
        end
        upgradeSelector.Text=#selectedUpgrades>0 and table.concat(selectedUpgrades,", ") or "No upgrades selected"
        local names={}
        for _,name in ipairs(manager.fishingRarities) do
            if options.keepRarities[name] then names[#names+1]=name end
        end
        rarityButton.Text=#names>0 and table.concat(names,", ") or "None (release all)"
        for b,on in pairs({[enabled]=options.enabled,[advance]=options.advance,[keepToggle]=options.keepFish,[upgradeToggle]=options.autoUpgrade}) do
            b.Text=on and "ON" or "OFF"
            b.BackgroundColor3=on and C.selected or C.field
            b:SetAttribute("ToggleState",on)
        end
        if not options.enabled then reset() feedback.Text="Off" end
        if not options.advance or not options.enabled then goal=nil end
        nextRead=0
    end
    manager.refreshFishing()
    local function counts(s,i)
        local species=0
        local fishMap=type(s.Fish)=="table" and s.Fish or {}
        for _,item in ipairs(areas[i].Pool) do if fishMap[item.Id] then species=species+1 end end
        local areaMap=type(s.Areas)=="table" and s.Areas or {}
        return tonumber(areaMap[tostring(i)]) or 0,species
    end
    local function renderState(s)
        local i=tonumber(s.Area) or 1
        local top=1
        for k,area in ipairs(areas) do
            local n,m=counts(s,k)
            local unlockedMap=type(s.Unlocked)=="table" and s.Unlocked or {}
            local open=k==1 or unlockedMap[tostring(k)]==true
            if open then top=k end
            rows[k].Text=area.Name.." | "..(open and (m.."/"..#area.Pool.." species"..(n>0 and (" · "..n.." catches") or "")) or "Locked")
        end
        local n,m=counts(s,top)
        local nextArea=areas[top+1]
        local req=nextArea and nextArea.Unlock
        local ms=type(s.Milestone)=="table" and s.Milestone or {}
        local function reqMet(r)
            if not r then return false end
            if data.milestoneMet then
                local okMet,met=pcall(data.milestoneMet,ms,r)
                if okMet then return met==true end
            end
            for key,need in pairs(r) do
                local have=tonumber(ms[key]) or (key=="Shells" and tonumber(s.Shells) or 0)
                if have<need then return false end
            end
            return true
        end
        local function reqText(r)
            local order={"Fish","Rare","Epic","Legendary","Mythic","Exotic","Shells"}
            local parts={}
            for _,key in ipairs(order) do
                local need=r[key]
                if need then
                    local have=tonumber(ms[key]) or (key=="Shells" and tonumber(s.Shells) or 0)
                    parts[#parts+1]=key.." "..have.."/"..need
                end
            end
            return table.concat(parts," · ")
        end
        info.Text=(areas[i] or areas[top]).Name.." | Energy: "..tostring(player:GetAttribute("FishingEnergy") or "?").." | Total: "..tostring(s.Total or 0)
        progress.Text=req and (areas[top].Name.." → "..nextArea.Name.." | "..reqText(req)) or "All fishing areas unlocked."
        local upgs=type(s.Upgrades)=="table" and s.Upgrades or {}
        local tankMax=data.upgrade(upgs,"Tank")
        local tankCount=0 if type(s.Tank)=="table" then for _ in pairs(s.Tank) do tankCount=tankCount+1 end end
        shellsLabel.Text="Shells: "..tostring(s.Shells or 0).." | Tank: "..tankCount.."/"..tankMax.." (max "..tostring(data.TANK_MAX or 8)..")"
        local owned=type(s.Rods)=="table" and s.Rods or {}
        for k,rod in ipairs(data.RODS or {}) do
            if rodRows[k] then
                local st=(tonumber(s.Rod)==k and "EQUIPPED") or (owned[tostring(k)] and "Owned") or (tostring(rod.Price).." Shells")
                rodRows[k].Text=rod.Name.." | "..st
            end
        end
        for k,u in ipairs(upgrades) do
            if upgRows[k] then
                local lv=tonumber(upgs[u.Id]) or 0
                local pOk,price=pcall(function() return data.upgradePrice and data.upgradePrice(u,lv) end)
                local cost=(lv>=(u.Max or 0)) and "MAX" or ((pOk and price and tostring(price).." Shells") or (tostring(u.Price).." Shells"))
                upgRows[k].Text=u.Name.." ("..lv.."/"..tostring(u.Max or "?")..") | "..cost
            end
        end
        if not options.enabled or not options.advance or manager.enteringGate or player:GetAttribute("InGateway") then return end
        if i<top then goal=top elseif goal and goal<=i then goal=nil end
        if req and reqMet(req) and os.clock()>=nextUnlock then
            nextUnlock=os.clock()+15
            local r=request:InvokeServer("Unlock",top+1)
            if not alive then return end
            if r and r.ok then
                if options.enabled and options.advance then goal=top+1 end
                nextRead=0
            else feedback.Text=tostring(r and r.err or "Unlock failed") end
        end
    end
    local function readState()
        if reading or os.clock()<nextRead then return end
        reading=true nextRead=os.clock()+6
        task.spawn(function()
            local success,err=pcall(function()
                local r=request:InvokeServer("State")
                if not alive or not player:GetAttribute("OnFishingIsland") then return end
                if not r or not r.ok then error("State unavailable") end
                state=r.data renderState(state)
            end)
            reading=false
            if not success and alive then state=nil feedback.Text="Fishing data err: "..tostring(err):sub(1,90) end
        end)
    end
    local function locate(ui)
        if track and track.Parent and hold and hold.Parent then return true end
        for _,v in ipairs(ui:GetDescendants()) do
            if v:IsA("TextButton") and v.Text=="HOLD" then hold=v end
            if v:IsA("ImageLabel") and v.ZIndex==23 and v.Size.X.Offset==54 then
                for _,z in ipairs(v.Parent:GetChildren()) do
                    if z:IsA("Frame") and z.ZIndex==22 then fish=v zone=z track=v.Parent.Parent end
                end
            end
        end
        return hold and track
    end
    local function control()
        restoreIdentity()
        if not alive or not options.enabled or not track or not track.Parent or not track.Visible or not player:GetAttribute("OnFishingIsland") then
            if lastTime or raisedUI then reset() nextCast=os.clock()+2 nextRead=0 end
            return
        end
        if oldVisible==nil then
            oldVisible=hold.Visible
            raisedUI=hold:FindFirstAncestorWhichIsA("ScreenGui")
            if raisedUI then
                priorOrder=raisedUI.DisplayOrder
                raisedUI.DisplayOrder=math.max(priorOrder,reelOrder)
            end
        end
        hold.Visible=true
        local now=os.clock()
        local x=zone.Position.X.Scale+zone.Size.X.Scale/2
        local f=fish.Position.X.Scale
        local dt=math.max(.001,now-(lastTime or now))
        local speed=lastTime and (x-lastX)/dt or 0
        local drift=lastTime and (f-lastFish)/dt or 0
        lastTime,lastX,lastFish=now,x,f
        local want=f+math.clamp(drift,-.6,.6)*.12-x>speed*.17+speed*math.abs(speed)/5.2
        if not want then release() return end
        if held then return end
        local p=hold.AbsolutePosition+hold.AbsoluteSize*.5
        local inset=game:GetService("GuiService"):GetGuiInset()
        if not hold.Parent.IgnoreGuiInset then p=p+inset end
        tx,ty=p.X,p.Y
        if not fireHold(true) then
            pcall(function() vim:SendTouchEvent(touchId,0,tx,ty) end)
            pcall(function() vim:SendMouseButtonEvent(tx,ty,0,true,game,0) end)
        end
        held=true
    end
    local function moveToPier(root,index)
        if reading or not areas[index] then return end
        nextCast=os.clock()+4
        local result=request:InvokeServer("Travel",index)
        if not alive then return end
        state=nil nextRead=0
        if result and result.ok then
            feedback.Text="Travel requested: "..areas[index].Name
        else
            feedback.Text=tostring(type(result)=="table" and result.err or "Travel unconfirmed; checking state.")
        end
    end
    local params=RaycastParams.new()
    params.FilterType=Enum.RaycastFilterType.Include
    params.FilterDescendantsInstances={workspace.Terrain}
    local function faceWater(root)
        local look=root.CFrame.LookVector
        local base=math.atan2(look.X,look.Z)
        for j=0,11 do
            local angle=base+j*math.pi/6
            local dir=Vector3.new(math.sin(angle),0,math.cos(angle))
            for r=8,data.CAST_RANGE,2 do
                local v=root.Position+dir*r
                local hit=workspace:Raycast(Vector3.new(v.X,36,v.Z),Vector3.new(0,-12,0),params)
                if hit and hit.Material==Enum.Material.Water then
                    if j>0 then root.CFrame=CFrame.lookAt(root.Position,root.Position+dir) end
                    return true
                end
            end
        end
    end
    local energyLine=label(40,"Checking energy...") energyLine.Parent.LayoutOrder=-1
    local lastCheck,nextTravel,travel,pausedUntil,lastPier=0,0,nil,0,nil
    local travelFolder=RS:FindFirstChild("FishingTravel")
    local ask=travelFolder and travelFolder:FindFirstChild("Ask")
    local answer=travelFolder and travelFolder:FindFirstChild("Answer")
    manager.fishingTravelBusy=function() return travel~=nil end
    local function gateFirst()
        local id=player:GetAttribute("InGateway")
        return manager.enteringGate or (id and id~=manager.expiredGate) or (manager.gateQueued and manager.gateQueued())
    end
    local function wantsFish()
        if manager.festivalBusy and manager.festivalBusy() then return false end
        local id=player:GetAttribute("InRaid")
        if id and (not manager.autoRaid or not manager.autoRaid.enabled or manager.autoRaid.raid~=id) then return false end
        return options.enabled and areas and request and os.clock()>=pausedUntil and (tonumber(player:GetAttribute("FishingEnergy")) or 0)>0
    end
    manager.fishingPriority=function()
        return travel~=nil or wantsFish() or player:GetAttribute("OnFishingIsland")==true
    end
    local function displayEnergy()
        local energy=tonumber(player:GetAttribute("FishingEnergy"))
        local stamp=tonumber(player:GetAttribute("FishingEnergyNext"))
        local left=stamp and math.ceil(stamp-workspace:GetServerTimeNow())
        local msg="Fishing energy: "..tostring(energy or "?")
        if energy and energy>=(data.ENERGY_MAX or 160) then msg=msg.." | Full"
        elseif left and left>0 then
            msg=msg..string.format(" | +%d in %02d:%02d:%02d",data.ENERGY_REFILL or 40,math.floor(left/3600),math.floor(left/60)%60,left%60)
        elseif options.enabled and not player:GetAttribute("OnFishingIsland") and os.clock()-lastCheck>30 then
            lastCheck=os.clock()
            task.spawn(function() pcall(function() request:InvokeServer("State") end) end)
        end
        energyLine.Text=msg
        if manager.ui.raidEnergy then manager.ui.raidEnergy.Text=msg end
    end
    local travelConnection,boundAsk
    local function bindTravelRemotes()
        travelFolder=RS:FindFirstChild("FishingTravel")
        ask=travelFolder and travelFolder:FindFirstChild("Ask")
        answer=travelFolder and travelFolder:FindFirstChild("Answer")
        if not ask or not answer then return false end
        if boundAsk==ask then return true end
        if travelConnection then travelConnection:Disconnect() end
        boundAsk=ask
        travelConnection=ask.OnClientEvent:Connect(function(packet)
            local token=travel
            if not alive or not token or not token.prompted or token.sent or type(packet)~="table" or not packet.Dest then return end
            if token.toIsland and (gateFirst() or not wantsFish()) then return end
            if not token.toIsland and not player:GetAttribute("OnFishingIsland") then return end
            token.sent=true
            answer:FireServer(packet.Dest,true)
            local dialog=playerGui:FindFirstChild("FishingTravelUI")
            if dialog then dialog.Enabled=false end
        end)
        return true
    end
    gui.Destroying:Connect(function()
        if travelConnection then travelConnection:Disconnect() end
    end)
    bindTravelRemotes()
    local function waitForPier(char,root)
        local deadline=os.clock()+8
        repeat
            if not alive or player.Character~=char or not root.Parent then return false end
            if player:GetAttribute("InGateway") then return false end
            if player:GetAttribute("OnFishingIsland") then
                local result=request:InvokeServer("Travel",1)
                return not (type(result)=="table" and result.ok==false)
            end
            task.wait(.2)
        until os.clock()>=deadline
        return false
    end
    local function ferry(toIsland)
        if travel or os.clock()<nextTravel then return end
        local char=player.Character
        local root=char and char:FindFirstChild("HumanoidRootPart")
        if not root or not bindTravelRemotes() or type(fireproximityprompt)~="function" then
            feedback.Text="Fishing travel unavailable. Use Nyaw or the return post."
            if toIsland then pausedUntil=os.clock()+30 end
            return
        end
        local token={toIsland=toIsland}
        travel=token
        task.spawn(function()
            local ok,travelError=pcall(function()
                reset()
                if char:FindFirstChild("Fishing Rod") then
                    task.spawn(function() pcall(function() request:InvokeServer("Rod",false) end) end)
                end
                if not toIsland then
                    local result=request:InvokeServer("Travel",1)
                    if type(result)=="table" and result.ok==false then
                        error(result.err or "Cannot return to island 1")
                    end
                    task.wait(1)
                end
                local location=toIsland and Vector3.new(-30167.352,56.249,29704.572) or Vector3.new(-31340,45.899,25014)
                local deadline=os.clock()+15
                while os.clock()<deadline do
                    if not alive or player.Character~=char or travel~=token then return end
                    if (player:GetAttribute("OnFishingIsland")==true)==toIsland then
                        if toIsland then
                            feedback.Text="Waiting for the fishing pier to load..."
                            token.landed=waitForPier(char,root)
                        end
                        return
                    end
                    if toIsland and (gateFirst() or not wantsFish()) then return end
                    local host=workspace:FindFirstChild(toIsland and "FishingNyaw" or "FishingIsland",true)
                    if host and not toIsland then host=host:FindFirstChild("ReturnPost",true) end
                    local prompt=host and (host:FindFirstChild("FishingTravel",true) or host:FindFirstChildWhichIsA("ProximityPrompt",true))
                    if prompt and not prompt:IsA("ProximityPrompt") then
                        prompt=prompt:FindFirstChildWhichIsA("ProximityPrompt",true)
                    end
                    local part=prompt and prompt.Parent
                    local p=part and part:IsA("Attachment") and part.WorldPosition
                        or part and part:IsA("BasePart") and part.Position
                        or location
                    if not prompt then
                        feedback.Text="Waiting for fishing travel prompt to load..."
                        if (root.Position-p).Magnitude>12 then
                            manager.moveToPoint({p.X+4,p.Y-3,p.Z})
                        end
                    elseif prompt.Enabled then
                        local radius=math.max(.5,prompt.MaxActivationDistance*.75)
                        if (root.Position-p).Magnitude>radius then
                            local target=p+Vector3.new(math.min(2,radius*.5),0,0)
                            local ray=RaycastParams.new()
                            ray.FilterType=Enum.RaycastFilterType.Exclude
                            ray.FilterDescendantsInstances={char,host}
                            ray.RespectCanCollide=true
                            local ground=workspace:Raycast(target+Vector3.new(0,6,0),Vector3.new(0,-24,0),ray)
                            local hum=char:FindFirstChildOfClass("Humanoid")
                            if ground then
                                local grounded=Vector3.new(target.X,ground.Position.Y+(hum and hum.HipHeight or 2)+root.Size.Y/2,target.Z)
                                if (grounded-p).Magnitude<=radius then target=grounded end
                            end
                            root.AssemblyLinearVelocity=Vector3.zero
                            char:PivotTo(CFrame.new(target))
                        elseif not token.lastPrompt or os.clock()-token.lastPrompt>=3 then
                            token.lastPrompt=os.clock()
                            token.prompted=true
                            token.sent=false
                            feedback.Text=toIsland and "Confirming travel with Nyaw..." or "Confirming return to lobby..."
                            fireproximityprompt(prompt,prompt.HoldDuration+.1)
                        end
                    end
                    task.wait(.2)
                end
            end)
            if not alive then return end
            travel=nil nextTravel=os.clock()+2
            if ok and (player:GetAttribute("OnFishingIsland")==true)==toIsland then
                state=nil nextRead=0 nextCast=os.clock()+2
                if toIsland then
                    goal=lastPier lastPier=nil
                    if not token.landed then
                        options.enabled=false manager.refreshFishing() remember()
                        feedback.Text="Pier not loaded. Auto Fishing stopped to avoid repeated travel."
                    end
                end
            elseif not (toIsland and gateFirst()) then
                feedback.Text=not ok and ("Travel failed: "..tostring(travelError):sub(1,100)) or "Travel unconfirmed. Retrying shortly."
                if toIsland then pausedUntil=os.clock()+30 else nextTravel=os.clock()+5 end
            end
        end)
    end
    manager.returnFishingLobby=function()
        options.enabled=false
        reset()
        manager.refreshFishing()
        remember()
        ferry(false)
    end
    manager.leaveFishingForGateway=function()
        if not travel and player:GetAttribute("OnFishingIsland") then
            if state then lastPier=tonumber(state.Area) end
            ferry(false)
        end
    end
    local function route()
        displayEnergy()
        local on=player:GetAttribute("OnFishingIsland")==true
        local gate=gateFirst()
        local raid=manager.autoRaid and manager.autoRaid.enabled
        if travel then feedback.Text=travel.toIsland and "Travelling via Nyaw..." or "Returning to lobby..." return true end
        if gate then
            if on and not player:GetAttribute("InGateway") and not manager.enteringGate then
                if state then lastPier=tonumber(state.Area) end
                ferry(false)
            end
            reset() feedback.Text="Paused for gateway." return true
        end
        if not on and wantsFish() then
            if manager.pauseRaidForFishing and not manager.pauseRaidForFishing() then return true end
            ferry(true) return true
        end
        if on and raid and player:GetAttribute("FishingEnergy")~=nil and not wantsFish() and (not options.enabled or (track and track.Visible)~=true and not workspace:FindFirstChild("Bobber") and os.clock()>=nextCast) then
            if state then lastPier=tonumber(state.Area) end
            ferry(false) return true
        end
        return false
    end
    -- Invoke one signal's Lua callbacks before falling back to input. Real's
    -- firesignal returns successfully without dispatching anything.
    local function clickButton(btn)
        if not btn or not btn.Parent then return false end
        if typeof(getconnections)=="function" then
            for _,sig in ipairs({btn.Activated,btn.MouseButton1Click}) do
                local dispatched=false
                for _,c in ipairs(getconnections(sig)) do
                    if type(c.Function)=="function" and callListener(c.Function) then dispatched=true end
                end
                if dispatched then return true end
            end
        end
        local p=btn.AbsolutePosition+btn.AbsoluteSize*.5
        local sg=btn:FindFirstAncestorWhichIsA("ScreenGui")
        if not sg or not sg.IgnoreGuiInset then p=p+game:GetService("GuiService"):GetGuiInset() end
        local sent=pcall(function() vim:SendMouseButtonEvent(p.X,p.Y,0,true,game,0) end)
        task.delay(.05,function() pcall(function() vim:SendMouseButtonEvent(p.X,p.Y,0,false,game,0) end) end)
        return sent
    end
    local function buffScore(txt)
        local n=tonumber(txt:match("%+(%d+%.?%d*)"))
        if not n then return nil end
        return txt:find("%%") and n*20 or n
    end
    local function shouldKeepPopup(popup,keepBtn)
        if not options.keepFish or not state then return false end
        local upgs=type(state.Upgrades)=="table" and state.Upgrades or {}
        local tankMax=data.upgrade(upgs,"Tank")
        local tank=type(state.Tank)=="table" and state.Tank or {}
        local newScore,newRarity
        -- The catch card does not display its buff. Its Keep listener captures
        -- the actual pending fish and numeric size; ask FishingData to value it.
        if typeof(getconnections)=="function" and debug and type(debug.getupvalues)=="function" then
            for _,c in ipairs(getconnections(keepBtn.Activated)) do
                if type(c.Function)=="function" then
                    local okUp,values=pcall(debug.getupvalues,c.Function)
                    if okUp then
                        for _,pending in pairs(values) do
                            if type(pending)=="table" and type(pending.fish)=="table" and type(pending.size)=="number" then
                                newRarity=pending.fish.Rarity
                                local txt=data.buffText(pending.fish,pending.size)
                                newScore=txt and buffScore(txt) or 0
                            end
                        end
                    end
                end
            end
        end
        if not newRarity or options.keepRarities[newRarity]~=true then return false end
        for _,v in ipairs(popup:GetDescendants()) do
            if v:IsA("TextLabel") and v.Visible then
                local score=buffScore(v.Text)
                if score and (not newScore or score>newScore) then newScore=score end
            end
        end
        if not newScore then return false end
        local worst=math.huge
        for i=1,tankMax do
            local entry=tank[tostring(i)] or tank[i]
            if not entry then return true end
            local def=data.FISH[entry.Id]
            local txt=def and data.buffText(def,entry.Size)
            worst=math.min(worst,txt and buffScore(txt) or 0)
        end
        return newScore>worst
    end
    local function buttonLabel(btn)
        local function actionLabel(value)
            local t=(value or ""):lower():gsub("^%s+",""):gsub("%s+$","")
            if t=="release" or t=="keep" or t=="swap" or t=="place" then return t end
        end
        if btn:IsA("TextButton") then
            local t=actionLabel(btn.Text)
            if t then return t end
        end
        for _,sub in ipairs(btn:GetDescendants()) do
            -- Modal backdrops also contain these words. Only accept labels
            -- owned by this button, never labels inside a nested button.
            if sub:IsA("TextLabel") and sub:FindFirstAncestorWhichIsA("GuiButton")==btn then
                local t=actionLabel(sub.Text)
                if t then return t end
            end
        end
        return ""
    end
    local function isShown(obj)
        local cur=obj
        while cur do
            if cur:IsA("ScreenGui") then return cur.Enabled end
            if cur:IsA("GuiObject") and not cur.Visible then return false end
            cur=cur.Parent
        end
        return false
    end
    local function rowBuffScore(row)
        local score,fallbackSize=nil,nil
        for _,sub in ipairs(row:GetDescendants()) do
            if sub:IsA("TextLabel") and sub.Visible and (sub.Text or "")~="" then
                local txt=sub.Text
                local num=txt:match("%+(%d+%.?%d*)")
                if num then
                    local val=tonumber(num) or 0
                    if txt:find("%%",1,false) then val=val*20 end
                    if not score or val<score then score=val end
                end
                local sz=txt:match("(%d+%.?%d*)in")
                if sz then fallbackSize=tonumber(sz) or fallbackSize end
            end
        end
        return score or fallbackSize or math.huge
    end
    local justSwappedUntil=0
    local function handleSwapPopup()
        local ui=playerGui:FindFirstChild("FishingUI")
        if not ui or not ui.Enabled then return false end
        local bestBtn,bestScore=nil,math.huge
        for _,v in ipairs(ui:GetDescendants()) do
            if v:IsA("GuiButton") and v.Visible and isShown(v) and (buttonLabel(v)=="swap" or buttonLabel(v)=="place") then
                local score=buttonLabel(v)=="place" and -math.huge or (v.Parent and rowBuffScore(v.Parent) or math.huge)
                if not bestBtn or score<bestScore then
                    bestBtn,bestScore=v,score
                end
            end
        end
        if bestBtn and clickButton(bestBtn) then
            justSwappedUntil=os.clock()+10
            feedback.Text="Auto Placed/Swapped fish. Waiting to Release..."
            gui:SetAttribute("FishingSwaps",(gui:GetAttribute("FishingSwaps") or 0)+1)
            nextCast=os.clock()+1.5
            nextRead=0
            return true
        end
        return false
    end
    local function handleCatchPopup()
        if handleSwapPopup() then return true end
        local ui=playerGui:FindFirstChild("FishingUI")
        if not ui or not ui.Enabled then return false end
        local releaseBtn,keepBtn
        for _,v in ipairs(ui:GetDescendants()) do
            if v:IsA("GuiButton") and v.Visible and isShown(v) then
                local t=buttonLabel(v)
                if t=="release" then releaseBtn=v
                elseif t=="keep" then keepBtn=v end
            end
        end
        if releaseBtn and os.clock()<justSwappedUntil then
            if clickButton(releaseBtn) then
                justSwappedUntil=0
                feedback.Text="Auto Released swapped-out fish."
                gui:SetAttribute("FishingSwapReleases",(gui:GetAttribute("FishingSwapReleases") or 0)+1)
                nextCast=os.clock()+1.5
                nextRead=0
                return true
            end
        end
        if releaseBtn and keepBtn then
            local popup=releaseBtn.Parent
            local keep=shouldKeepPopup(popup,keepBtn)
            local target=keep and keepBtn or releaseBtn
            if clickButton(target) then
                feedback.Text=keep and "Auto Kept (better buff)." or "Auto Released fish."
                local metric=keep and "FishingKeeps" or "FishingReleases"
                gui:SetAttribute(metric,(gui:GetAttribute(metric) or 0)+1)
                nextCast=os.clock()+1.5
                nextRead=0
                return true
            end
        end
        return false
    end
    local nextUpgrade=0
    local function buyUpgrade()
        if not options.autoUpgrade or not state or reading or os.clock()<nextUpgrade then return false end
        nextUpgrade=os.clock()+5
        local levels=type(state.Upgrades)=="table" and state.Upgrades or {}
        for _,u in ipairs(upgrades) do
            local level=tonumber(levels[u.Id]) or 0
            if options.upgradeChoices[u.Id] and level<(tonumber(u.Max) or 0) then
                local priced,price=pcall(function() return data.upgradePrice(u,level) end)
                if priced and type(price)=="number" and price<=(tonumber(state.Shells) or 0) then
                    local result=request:InvokeServer("BuyUpgrade",u.Id)
                    state=nil nextRead=0
                    feedback.Text=type(result)=="table" and result.ok==false and tostring(result.err or "Upgrade failed") or "Checking upgrade: "..u.Name
                    return true
                end
            end
        end
        return false
    end
    local function pulse()
        restoreIdentity()
        if not request or not areas then feedback.Text="Fishing data unavailable." return end
        if route() then return end
        if not player:GetAttribute("OnFishingIsland") then
            state=nil goal=nil
            info.Text="Travel via Misc > NPCs > Fishing (Nyaw)."
            if options.enabled then feedback.Text="Waiting for Fishing Island." end
            return
        end
        if not options.enabled and not options.autoUpgrade and not pane.Visible then return end
        readState()
        if options.enabled and handleCatchPopup() then return end
        if not state then return end
        if not options.enabled then buyUpgrade() return end
        local ui=playerGui:FindFirstChild("FishingUI")
        local char=player.Character
        local root=char and char:FindFirstChild("HumanoidRootPart")
        if not root or not ui or not ui.Enabled or not locate(ui) then feedback.Text="Waiting for Fishing UI." return end
        if track.Visible then feedback.Text="Reeling in..." return end
        if workspace:FindFirstChild("Bobber") then feedback.Text="Waiting for a bite..." return end
        if os.clock()<nextCast or reading then return end
        if buyUpgrade() then return end
        if options.advance and goal then
            local current=tonumber(state.Area) or 1
            local aim=math.min(goal,current+1)
            if aim>current and state.Unlocked[tostring(aim)] then
                moveToPier(root,aim)
            elseif aim==current then
                goal=nil
            else
                nextRead=math.min(nextRead,os.clock()+2)
            end
            return
        end
        if (tonumber(player:GetAttribute("FishingEnergy")) or 0)<=0 then feedback.Text="Waiting for energy refill." return end
        local rod=char:FindFirstChild("Fishing Rod")
        if not rod then
            nextCast=os.clock()+3
            feedback.Text="Equipping Fishing Rod..."
            request:InvokeServer("Rod",true)
            return
        end
        if not faceWater(root) then
            if options.advance then moveToPier(root,tonumber(state.Area) or 1)
            else feedback.Text="Stand closer to the water or enable Auto Unlock & Move." end
            return
        end
        if not rod.Enabled then return end
        nextCast=os.clock()+4
        feedback.Text="Casting..."
        local dispatched=false
        if typeof(getconnections)=="function" then
            for _,c in ipairs(getconnections(rod.Activated)) do
                if type(c.Function)=="function" then
                    -- Reuse the game's forward-water cast mode. Normal activation
                    -- uses cursorPoint, which can aim at the menu or dry land.
                    if debug and type(debug.getupvalues)=="function" then
                        local okUp,upvalues=pcall(debug.getupvalues,c.Function)
                        if okUp then
                            for _,fn in pairs(upvalues) do
                                if type(fn)=="function" and debug.info(fn,"n")=="startCast" then
                                    dispatched=callListener(fn,true)
                                    if dispatched then break end
                                end
                            end
                        end
                    end
                    if not dispatched then dispatched=callListener(c.Function) end
                end
                if dispatched then break end
            end
        end
        if not dispatched then rod:Activate() end
    end
    local function fault(err)
        restoreIdentity()
        reset()
        options.enabled=false
        manager.refreshFishing()
        feedback.Text="Stopped: "..tostring(err):sub(1,110)
        remember()
    end
    local connection=game:GetService("RunService").RenderStepped:Connect(function()
        if not options.enabled then return end
        local success,err=pcall(control)
        if not success then fault(err) end
    end)
    gui.Destroying:Connect(function() connection:Disconnect() reset() end)
    task.spawn(function()
        while alive do
            task.wait(.55)
            if not alive then return end
            local success,err=pcall(pulse)
            if not success and alive then fault(err) end
        end
    end)
end)()

function manager.initTraits()
    local pane=manager.ui.traitPane
    local traits={"STR 1","DEF 1","Soul 1","Speed 1","Luck 1","STR 2","DEF 2","Soul 2","Speed 2","Luck 2","STR 3","DEF 3","Soul 3","Speed 3","Luck 3","Charge","Midas","Force","S Class","Divine Light","Monarch","Fallen Star","The Honored One","The Disgraced One","Void Shark"}
    local known,choices={},{}
    for _,name in ipairs(traits) do
        known[name]=true
        table.insert(choices,{Id=name,Label=name})
    end
    local normal,shards="Trait Crystal","Shattered Trait Crystal"
    local currency,selected,targets,limit=normal,nil,{},10
    local cards,owned={},{}
    local running,cancelled=false,false
    local function parseLimit(value,fallback)
        local n=tonumber(value)
        if not n or n~=n or n==math.huge or n==-math.huge then return fallback end
        n=math.floor(n)
        if n<1 then n=1 end
        return n
    end
    local get=RS:FindFirstChild("GetCards")
    local read=RS:FindFirstChild("GetCardTrait")
    local roll=RS:FindFirstChild("RollTrait")
    local resolve=RS:FindFirstChild("ResolvePendingTrait")
    local wallet=RS:FindFirstChild("GetTraitCurrency")
    panelLabel(pane,"AUTO ROLL TRAIT")
    local function pick(label,id)
        local row=panelRow(pane,44)
        text(row,label,UDim2.fromOffset(10,0),UDim2.new(.48,-12,1,0),13)
        local b=button(row,"Select",UDim2.new(.48,0,0,6),UDim2.new(.52,-10,0,32))
        b.Name=id dropdownChevron(b) return b
    end
    local cardButton=pick("Card (base name)","TraitCard")
    local traitButton=pick("Keep any selected trait","TraitTargets")
    local currencyButton=pick("Currency","TraitCurrency")
    local row=panelRow(pane,44)
    text(row,"Max crystals per start (no cap)",UDim2.fromOffset(10,0),UDim2.new(1,-140,1,0),13)
    local box=field(row,"TraitRollLimit","10",UDim2.new(1,-130,0,6),UDim2.fromOffset(120,32))
    local batch=false
    local mode=pick("Roll mode","TraitBatch")
    local refresh
    mode.Activated:Connect(function()
        if running then return end
        batch=not batch
        refresh()
    end)
    mode.Text="Single"
    local cost=text(panelRow(pane,44),"",UDim2.fromOffset(10,0),UDim2.new(1,-20,1,0),12)
    local action=panelRow(pane,46)
    local reload=button(action,"Refresh cards",UDim2.fromOffset(8,6),UDim2.new(.5,-12,0,34))
    local start=button(action,"Start",UDim2.new(.5,4,0,6),UDim2.new(.5,-12,0,34),C.accent)
    local status=text(panelRow(pane,64),"Choose a card and target traits. Session only.",UDim2.fromOffset(10,0),UDim2.new(1,-20,1,0),13)
    refresh=function()
        mode.Text=batch and "50x + singles" or "Single"
        cardButton.Text=selected or "Choose card"
        currencyButton.Text=currency
        local list={}
        for _,name in ipairs(traits) do if targets[name] then table.insert(list,name) end end
        traitButton.Text=#list==0 and "Choose traits" or (#list==1 and list[1] or #list.." selected")
        box.Text=tostring(limit)
        cost.Text=math.floor(limit/(currency==normal and 1 or 3)).." rolls max. "..(batch and "50x checks only the returned trait." or "Checks each trait.")
        start.Text=running and (cancelled and "Stopping..." or "Stop") or "Start"
    end
    local function requestCards()
        if running then return end
        if not get then status.Text="GetCards unavailable." return end
        status.Text="Loading cards..."
        get:FireServer()
    end
    if get then
        local link=get.OnClientEvent:Connect(function(data)
            if not alive or type(data)~="table" then return end
            local list,seen={},{}
            for _,c in ipairs(data) do
                local name=type(c)=="table" and c.BaseName
                if type(name)=="string" and not seen[name] and (tonumber(c.Count) or 1)>0 then
                    seen[name]=true table.insert(list,{Id=name,Label=name})
                end
            end
            table.sort(list,function(a,b) return a.Id<b.Id end)
            cards,owned=list,seen
            if status.Text=="Loading cards..." then status.Text=#cards.." cards available. Choose a card." end
        end)
        gui.Destroying:Connect(function() cancelled=true link:Disconnect() end)
    end
    reload.Activated:Connect(requestCards)
    cardButton.Activated:Connect(function()
        if running then return end
        if #cards==0 then requestCards() return end
        manager.openChoice("Choose card",cards,selected,function(name)
            if running then return end
            selected=name refresh()
            task.spawn(function()
                local ok,r=pcall(function() return read:InvokeServer(name) end)
                if alive and not running and selected==name then
                    status.Text=name.." | Current trait: "..(ok and type(r)=="table" and r.TraitName or "None / unavailable")
                end
            end)
        end,cardButton,"TraitCard_")
    end)
    traitButton.Activated:Connect(function()
        if running then return end
        manager.openChoice("Stop on any",choices,function() return targets end,function(values)
            if running then return end
            targets={} for _,v in ipairs(values) do targets[v]=true end refresh()
        end,traitButton,"TraitTarget_",true)
    end)
    currencyButton.Activated:Connect(function()
        if running then return end
        manager.openChoice("Currency",{{Id=normal,Label=normal.." (1)"},{Id=shards,Label=shards.." (3)"}},currency,function(v)
            if not running then currency=v refresh() end
        end,currencyButton,"TraitCost_")
    end)
    box.FocusLost:Connect(function()
        if not running then limit=parseLimit(box.Text,limit) end
        refresh()
    end)
    local function readTrait(name)
        local ok,data=pcall(function() return read:InvokeServer(name) end)
        if not ok then return false,"Could not read current trait." end
        if data~=nil and type(data)~="table" then return false,"Could not read current trait." end
        if type(data)=="table" and (data.Error or data.Success==false) then return false,"Could not read current trait." end
        return true,type(data)=="table" and data.TraitName or nil
    end
    local function readBalance()
        local ok,data=pcall(function() return wallet:InvokeServer() end)
        if not ok or type(data)~="table" then return nil end
        return tonumber(data[currency])
    end
    local function terminalRollError(message)
        local text=string.lower(tostring(message or ""))
        for _,word in ipairs({"not enough","insufficient","don't own","do not own","not owned","doesn't own","does not own","locked","invalid card","card not found","no such card"}) do
            if string.find(text,word,1,true) then return true end
        end
        return false
    end
    local function validBalance(after,balance,count,price)
        return after~=nil and after>=0 and after<balance and balance-after<=count*price
    end
    local function runAttempt(state)
        local name=selected
        local okRead,current=readTrait(name)
        if not okRead then return false,current end
        if current and targets[current] then return true,"Already has "..tostring(current).."." end
        local balance=readBalance()
        if not balance then return false,"Currency unavailable." end
        if state.balance and balance<state.balance then
            state.spent=state.spent+(state.balance-balance)
        end
        state.balance=balance
        local price=currency==normal and 1 or 3
        local last=state.last or "None"
        if limit-state.spent<price then return true,"Budget reached. Spent "..state.spent.."/"..limit.." | Last: "..last end
        if balance<price then return true,"Not enough "..currency..". Last: "..last end
        while limit-state.spent>=price do
            if cancelled or not alive then return true,"Stopped. Spent "..state.spent.." crystals." end
            if state.balance<price then return true,"Not enough "..currency..". Last: "..last end
            local count=batch and limit-state.spent>=50*price and state.balance>=50*price and 50 or 1
            status.Text=name.." | Spent "..state.spent.."/"..limit.." | Rolling x"..count
            local okRoll,result=pcall(function() return roll:InvokeServer(name,currency,count==50 and 50 or nil) end)
            if not okRoll then return false,"Roll request failed: "..tostring(result) end
            if type(result)~="table" or not result.Success then
                local message=type(result)=="table" and tostring(result.Message or "Roll rejected.") or "No roll confirmation."
                if terminalRollError(message) then return true,message end
                return false,message
            end
            local trait=result.TraitName
            if type(trait)~="string" or trait=="" then return false,"Missing trait result. Check the game." end
            last=trait
            state.last=trait
            local hit=targets[trait]==true
            local stopNow=hit or not known[trait] or cancelled or not alive
            if stopNow then state.keptTrait=trait end
            if result.NeedsConfirm then
                local okResolve=pcall(function() resolve:FireServer(name,stopNow) end)
                if not okResolve then
                    if stopNow then
                        state.keptTrait=nil
                        return true,"Stopped. Kept "..trait.." | Confirmation pending."
                    end
                    return false,"Could not resolve pending trait."
                end
            end
            local after=tonumber(result.Currency)
            if not validBalance(after,state.balance,count,price) then
                for check=1,9 do
                    if not alive then break end
                    if check>1 then task.wait(.15) end
                    local fresh=readBalance()
                    if fresh then after=fresh end
                    if validBalance(after,state.balance,count,price) then break end
                end
            end
            if not validBalance(after,state.balance,count,price) then
                if stopNow then
                    state.keptTrait=nil
                    return true,"Stopped. "..trait.." | Cost not verified. Spent "..state.spent.."/"..limit
                end
                return false,"Could not verify cost."
            end
            state.spent=state.spent+(state.balance-after)
            state.balance=after
            state.retries=0
            status.Text="Spent "..state.spent.."/"..limit.." | "..trait.." | "..after.." left"
            if stopNow then
                state.keptTrait=nil
                return true,"Stopped. "..status.Text
            end
            if limit-state.spent>=price then task.wait(.02) end
        end
        return true,"Budget reached. Spent "..state.spent.."/"..limit.." | Last: "..last
    end
    start.Activated:Connect(function()
        if running then cancelled=true refresh() return end
        if not selected or not owned[selected] then status.Text="Choose an owned card first." return end
        if not next(targets) then status.Text="Choose at least one target trait." return end
        if not (read and roll and resolve and wallet) then status.Text="Trait service unavailable." return end
        limit=parseLimit(box.Text,limit)
        if currency==shards and limit<3 then status.Text="Need 3 shards per roll." return end
        running=true cancelled=false refresh()
        task.spawn(function()
            local state={spent=0,balance=nil,last="None",retries=0}
            local message,done="Stopped.",false
            while alive and not cancelled do
                local ok,finished,reason=pcall(runAttempt,state)
                if not ok then
                    local err=finished
                    finished=false
                    reason="Unexpected interruption: "..tostring(err)
                end
                if state.keptTrait then
                    message="Stopped. Kept "..state.keptTrait.." | Spent "..state.spent.."/"..limit
                    done=true
                    break
                end
                if finished then
                    message=reason or "Stopped."
                    done=true
                    break
                end
                if not alive or cancelled then break end
                state.retries=state.retries+1
                local delay=math.min(1.5,.2*2^math.min(state.retries-1,3))
                status.Text=selected.." | Auto-restart "..state.retries.." in "..string.format("%.2f",delay).."s | "..tostring(reason)
                task.wait(delay)
            end
            if not done then message="Stopped. Spent "..state.spent.." crystals." end
            running=false
            if not alive then return end
            refresh()
            status.Text=message
            if get then get:FireServer() end
        end)
    end)
    manager.loadTraitCards=function() if #cards==0 then requestCards() end end
    refresh()
end
(function()
    local pane=manager.ui.eventsPane
    local options=manager.update2
    local busy=false
    local nextCheck=0
    local nextDraw,nextGift=0,0
    local info,gift={},{}
    local games={"Hanetsuki","Mochitsuki","Fukuwarai","Kingyo"}
    local gameInfo={}
    local function loadData(name)
        local module=RS:FindFirstChild(name)
        local ok,value=pcall(function() return module and require(module) end)
        return ok and type(value)=="table" and value or {}
    end
    local festival=loadData("FestivalData")
    local ragnarok=loadData("RagnarokBossData")
    local function available(method)
        if RS:GetAttribute("UPD2Hidden") or type(festival[method])~="function" then return false end
        local ok,value=pcall(festival[method])
        return ok and value==true
    end
    local function ask(name,action,arg)
        local port=RS:FindFirstChild(name)
        if not port or not port:IsA("RemoteFunction") then return {Msg=name.." unavailable."} end
        local ok,result=pcall(function() return port:InvokeServer(action,arg) end)
        return ok and type(result)=="table" and result or {Msg=name.." request failed."}
    end
    local function label(height,value)
        local row=panelRow(pane,height)
        local out=text(row,value,UDim2.fromOffset(10,5),UDim2.new(1,-20,1,-10),12)
        out.TextWrapped=true
        return out
    end
    local function decode(value)
        local ok,result=pcall(function() return HttpService:JSONDecode(value or "[]") end)
        return ok and type(result)=="table" and result or {}
    end
    local function timeLeft(stamp)
        local left=math.max(0,math.ceil((tonumber(stamp) or 0)-workspace:GetServerTimeNow()))
        return ("%dh %02dm"):format(math.floor(left/3600),math.floor(left/60)%60)
    end
    panelLabel(pane,"First Dawn / New Year")
    local state=label(44,"Checking event availability...")
    local shrine=label(44,"Omikuji: open Events or enable Auto Free Omikuji to refresh.")
    local giftLabel=label(38,"New Year gift: checking opening time...")
    local feedback=label(44,"Auto options start OFF. Free draws and free gift only.")
    local toggles={}
    local function toggle(caption,key)
        local row=panelRow(pane,44)
        text(row,caption,UDim2.fromOffset(10,5),UDim2.new(1,-100,1,-10),13)
        local b=button(row,"OFF",UDim2.new(1,-80,0,6),UDim2.fromOffset(70,32))
        b.Name="Events_"..key
        toggles[key]=b
        b.Activated:Connect(function()
            options[key]=not options[key]
            manager.refreshUpdate2() nextCheck=0 nextDraw=0 nextGift=0 remember()
        end)
    end
    function manager.refreshUpdate2()
        for key,b in pairs(toggles) do
            b.Text=options[key] and "ON" or "OFF"
            b:SetAttribute("ToggleState",options[key])
            b.TextColor3=options[key] and C.accent or C.muted
        end
    end
    function manager.importUpdate2(raw)
        options.autoOmikuji=type(raw)=="table" and raw.autoOmikuji==true
        options.autoGift=type(raw)=="table" and raw.autoGift==true
        nextCheck=0 nextDraw=0 nextGift=0 manager.refreshUpdate2()
    end
    toggle("Auto Free Omikuji (daily + S-rank bonus)","autoOmikuji")
    toggle("Auto Claim New Year Gift","autoGift")
    local function request(action,automatic)
        if busy then return end
        busy=true
        task.spawn(function()
            if action=="draw" then
                if available("isActive") then
                    info=ask("Omikuji","info")
                    if alive and (not automatic or options.autoOmikuji) and not info.Msg and (tonumber(info.Left) or 0)>0 then
                        local result=ask("Omikuji","draw")
                        if alive then feedback.Text=result.Msg or ("Omikuji: "..tostring(result.Fortune or "draw completed")) end
                        info=ask("Omikuji","info")
                    elseif alive and not automatic then feedback.Text=info.Msg or "No free draws left. Earn an S rank for the bonus draw." end
                elseif alive then feedback.Text="Festival draws are not active on this server." end
            elseif action=="gift" then
                if available("giftOpen") then
                    gift=ask("FestivalShop","gift")
                    if alive and (not automatic or options.autoGift) and gift.Claimed==false then
                        gift=ask("FestivalShop","claimGift")
                        if alive then feedback.Text=gift.Msg or (gift.Claimed and "New Year gift claimed." or "Gift not claimed.") end
                    end
                elseif alive then feedback.Text="New Year gift has not opened, or the event has ended." end
            else
                if available("isActive") then
                    info=ask("Omikuji","info")
                    for _,name in ipairs(games) do
                        if not alive then break end
                        gameInfo[name]=ask("FestivalGame","info",name)
                    end
                end
                if available("isLive") and alive then gift=ask("FestivalShop","gift") end
            end
            busy=false
            if action=="info" then nextCheck=os.clock()+60 end
            if action=="draw" then nextDraw=os.clock()+60 end
            if action=="gift" then nextGift=os.clock()+60 end
        end)
    end
    actions(pane,{{"Draw Free Omikuji",function() request("draw") end},{"Claim Free Gift",function() request("gift") end},{"Refresh",function() request("info") end}})
    panelLabel(pane,"Festival games")
    local gameStatus={}
    local visiting,batching=false,false
    local playGame={}
    manager.festivalBusy=function()
        local screen=playerGui:FindFirstChild("FestivalGameGui")
        return batching or visiting or (screen and screen.Enabled)
    end
    local auto,travel,active=false,false,nil
    local qualified,rankButtons,lastMenu={},{},{}

    local cancel=false
    local function stopped() return cancel end
    local function playNotes(f,name)
        local input=game:GetService("VirtualInputManager")
        local function tap(key)
            input:SendKeyEvent(true,key,false,game)
            input:SendKeyEvent(false,key,false,game)
        end
        local startedHand=false
        local lane,seen,started=2,{},false
        local deadline=os.clock()+450
        while alive and not stopped() and f.Enabled and os.clock()<deadline do
            game:GetService("RunService").Heartbeat:Wait()
            local target,best=nil,math.huge
            for _,v in ipairs(f:GetDescendants()) do
                if v:IsA("TextLabel") and v.Text=="Practice" and started then return end
                if v:IsA("Frame") and not seen[v] and v.Visible then
                    if name=="Hanetsuki" and v.ZIndex==6 and math.abs(v.Position.Y.Scale-.73)<.001 and v:FindFirstChildOfClass("UIStroke") then
                        local size=v.Size.X.Offset
                        if size>65 and size<best then target,best=v,size end
                    elseif name=="Mochitsuki" and v.ZIndex==9 and v.Size.X.Offset==38 and v.Position.Y.Offset==66 and not v:FindFirstChildOfClass("TextLabel") then
                        local x=v.Position.X.Offset
                        if x>370 and x<best then target,best=v,x end
                    end
                end
            end
            if target then
                started=true
                if name=="Hanetsuki" then
                    local x=target.Position.X.Scale
                    local hand=f:FindFirstChild("Hand",true)
                    if hand and not startedHand then
                        local hx=hand.Position.X.Scale
                        lane=hx<.4 and 1 or hx>.6 and 3 or 2
                        startedHand=true
                    end
                    local goal=x<.4 and 1 or x>.6 and 3 or 2
                    if goal~=lane then
                        tap(goal>lane and Enum.KeyCode.D or Enum.KeyCode.A)
                        lane=lane+(goal>lane and 1 or -1)
                    elseif best<=107 then seen[target]=true tap(Enum.KeyCode.Space) end
                elseif best<=404 then seen[target]=true tap(Enum.KeyCode.Space) end
            end
        end
    end
    local function playPointer(f,name)
        local vim=game:GetService("VirtualInputManager")
        local board=f:FindFirstChild(name,true)
        if not board then return end
        local function running() return alive and not cancel and f.Enabled and board:IsDescendantOf(f) end
        local function move(x,y)
            local pos=board.AbsolutePosition+game:GetService("GuiService"):GetGuiInset()+Vector2.new(x,y)*(board.AbsoluteSize.X/1120)
            vim:SendMouseMoveEvent(math.round(pos.X),math.round(pos.Y),game)
        end
        local deadline=os.clock()+75
        if name=="Fukuwarai" then
            local goals={}
            for _,v in ipairs(board:GetDescendants()) do
                if v:IsA("Frame") and v.ZIndex==5 and v.Size==UDim2.new() then
                    table.insert(goals,{v.Position.X.Offset,v.Position.Y.Offset,v.Rotation})
                end
            end
            local i=1
            while running() and os.clock()<deadline do
                task.wait(.03)
                local block
                for _,v in ipairs(board:GetChildren()) do
                    if v:IsA("Frame") and v.ZIndex==22 and v.Size==UDim2.new() then block=v break end
                end
                local goal=goals[i]
                if block and goal and running() then
                    local delta=(goal[3]-block.Rotation+180)%360-180
                    if math.abs(delta)>4 then
                        local key=delta>0 and Enum.KeyCode.E or Enum.KeyCode.Q
                        vim:SendKeyEvent(true,key,false,game)
                        task.wait(math.min(.5,math.abs(delta)/150))
                        vim:SendKeyEvent(false,key,false,game)
                    else
                        for j=1,5 do move(goal[1]+j%2,goal[2]) task.wait() end
                        if running() and block.Parent and math.abs(block.Position.X.Offset-goal[1])<6 and math.abs(block.Position.Y.Offset-goal[2])<6 then
                            for _,v in ipairs(board:GetDescendants()) do
                                if v:IsA("TextLabel") and v.Text=="Place" then
                                    local btn=v:FindFirstAncestorWhichIsA("TextButton")
                                    if btn then
                                        for _,c in ipairs(getconnections(btn.Activated)) do
                                            if c.Function then task.spawn(c.Function) break end
                                        end
                                    end
                                    break
                                end
                            end
                            task.wait(.6)
                            if not block.Parent then i=i+1 end
                        end
                    end
                end
            end
        else
            local started=os.clock()
            local used={}
            while running() and os.clock()<deadline do
                task.wait(.04)
                local fish,priority=nil,0
                for _,v in ipairs(board:GetChildren()) do
                    if v:IsA("Frame") and v.ZIndex==3 and (used[v] or 0)<2 then
                        local weight=({[170]=4,[200]=3,[180]=2,[150]=1})[v.Size.X.Offset]
                        local pic=v:FindFirstChildWhichIsA("ImageLabel",true)
                        if weight and weight>priority and pic and pic.ImageTransparency<.15 and (weight==4 or os.clock()-started>58) then
                            fish,priority=v,weight
                        end
                    end
                end
                if fish and running() then
                    used[fish]=(used[fish] or 0)+1
                    move(fish.Position.X.Offset,fish.Position.Y.Offset)
                    vim:SendKeyEvent(true,Enum.KeyCode.ButtonA,false,game)
                    local release=os.clock()+.38
                    repeat
                        task.wait()
                        if running() and fish.Parent then move(fish.Position.X.Offset,fish.Position.Y.Offset) end
                    until not running() or os.clock()>=release
                    vim:SendKeyEvent(false,Enum.KeyCode.ButtonA,false,game)
                    task.wait(.3)
                end
            end
        end
        task.wait(1)
    end
    local function round(f,name,ranked)
        local start,expected
        for _,node in ipairs(f:GetDescendants()) do
            if node:IsA("TextLabel") and node.Visible then
                local label=node.Text
                if label:lower():find(name:lower(),1,true) or lastMenu[name]==node then expected=true end
                if (not ranked and label=="Practice") or (ranked and (label:match("^Ranked run%s+%([1-9]%d* left%)$") or label:match("^Ranked again%s+%([1-9]%d* left%)$"))) then
                    start=node:FindFirstAncestorWhichIsA("TextButton")
                end
            end
        end
        if not expected or not start or not start.Visible or not f.Enabled then return false end
        if ranked and not qualified[name] then return false end
        for _,c in ipairs(getconnections(start.Activated)) do
            if type(c.Function)=="function" then
                if cancel or not alive then return false end
                feedback.Text=name..(ranked and " | Playing Ranked" or " | Playing Practice")
                task.spawn(c.Function)
                task.wait(.8)
                local waitUntil=os.clock()+8
                while ranked and alive and not cancel and f.Enabled and start:IsDescendantOf(f) and os.clock()<waitUntil do task.wait(.05) end
                if not alive or cancel then return true end
                if not f.Enabled or start:IsDescendantOf(f) then feedback.Text="Start not confirmed. Check the game menu." return true end
                if name=="Fukuwarai" or name=="Kingyo" then playPointer(f,name) else playNotes(f,name) end
                if cancel or not alive then return true end
                local grade,practice,finished
                local deadline=os.clock()+10
                repeat
                    task.wait(.15)
                    for _,v in ipairs(f:GetDescendants()) do
                        if v:IsA("TextLabel") and v.Text=="Practice" then lastMenu[name]=v finished=true break end
                    end
                until finished or not f.Enabled or cancel or not alive or os.clock()>deadline
                if not finished then return true end
                for _,v in ipairs(f:GetDescendants()) do
                    if v:IsA("TextLabel") then
                        if v.Text:find("Practice run",1,true) then practice=true end
                        if v.Text=="Fail" or v.Text:match("^[SABCD]$") then grade=v.Text end
                    end
                end
                if not ranked then qualified[name]=practice and grade=="S" end
                rankButtons[name].Text=qualified[name] and "Ranked" or "Need S"
                feedback.Text=name.." | "..(grade or "No result")..(qualified[name] and " | Ranked ready" or " | Practice S required")
                nextCheck=0
                return true
            end
        end
        return false
    end
    local function festivalQueue(io)
        for index,name in ipairs(games) do
            if io.stop() then return end
            local left=io.left(name)
            if left>0 then
                local attempt=0
                repeat
                    if io.stop() then return end
                    attempt=attempt+1
                    io.play(name,false,index,attempt)
                until io.passed(name)
                for run=1,math.min(left,3) do
                    if io.stop() then return end
                    local before=io.left(name)
                    if before==0 then break end
                    if before>left then error(name.." daily reset. Start again.",0) end
                    io.play(name,true,index,run)
                    if io.stop() then return end
                    left=io.left(name,before)
                    if left>=before then error(name.." ranked count unchanged. Check results.",0) end
                    if left==0 then break end
                end
                if io.stop() then return end
                io.close()
            end
        end
    end
    local batchRow=panelRow(pane,44)
    local all=button(batchRow,"Auto All 4",UDim2.fromOffset(6,6),UDim2.new(.5,-12,0,32))
    all.Name="FestivalAutoAll"
    local stopAll=button(batchRow,"Stop auto play",UDim2.new(.5,6,0,6),UDim2.new(.5,-12,0,32))
    local progress=label(38,"Practice to S, then play remaining Ranked runs for each game.")
    stopAll.Activated:Connect(function()
        cancel=true feedback.Text="Auto play stopped." progress.Text="Stopped. No more runs will start."
    end)
    local function interrupted() return not alive or cancel end
    local function leftFor(name,before)
        for retry=1,5 do
            if interrupted() then return 0 end
            local data=ask("FestivalGame","info",name)
            local left=tonumber(data.Left)
            if left and left>=0 and left<=3 and left%1==0 and (not before or left<before) then
                gameInfo[name]=data
                return left
            end
            task.wait(1)
        end
        error(name.." ranked count unconfirmed. Stopped.",0)
    end
    local function closeResult()
        local screen=playerGui:FindFirstChild("FestivalGameGui")
        if not screen or not screen.Enabled then return end
        local close=screen:FindFirstChildWhichIsA("ImageButton",true)
        if close then
            for _,c in ipairs(getconnections(close.Activated)) do
                if c.Function then task.spawn(c.Function) break end
            end
        end
        for i=1,30 do
            if interrupted() or not screen.Enabled then return end
            task.wait(.1)
        end
        error("Close the festival result before restarting.",0)
    end
    local function queuedRun(name,ranked,index,count)
        if interrupted() then return end
        if not available("isActive") then error("Festival closed.",0) end
        local previous=lastMenu[name]
        progress.Text=index.."/4  "..name.."  |  "..(ranked and "Ranked " or "Practice ")..count
        playGame[name](true,ranked,true)
        if interrupted() then return end
        if not lastMenu[name] or previous==lastMenu[name] then error(name.." result not confirmed. "..feedback.Text,0) end
        task.wait(.5)
    end
    all.Activated:Connect(function()
        if batching or visiting then return end
        local screen=playerGui:FindFirstChild("FestivalGameGui")
        if screen and screen.Enabled then
            local ready=false
            for _,v in ipairs(screen:GetDescendants()) do
                if v:IsA("TextLabel") and v.Visible and v.Text=="Practice" then ready=true break end
            end
            if not ready then progress.Text="Finish the current game before starting Auto All." return end
        end
        if auto or travel or active or boss.running or boss.active or player:GetAttribute("OnFishingIsland") or
            (manager.fishingTravelBusy and manager.fishingTravelBusy()) then
            progress.Text="Finish travel or battles and return to the lobby first." return
        end
        cancel=false batching=true all.Text="Running..."
        task.spawn(function()
            local ok,err=pcall(function()
                if interrupted() then return end
                closeResult()
                festivalQueue({stop=interrupted,left=leftFor,play=queuedRun,
                    passed=function(name) return qualified[name]==true end,close=closeResult})
            end)
            batching=false
            if alive then
                all.Text="Auto All 4"
                if not cancel then progress.Text=ok and "Done. All four games have no Ranked runs left." or tostring(err) end
            end
        end)
    end)
    local function startPractice(name,ranked)
        local deadline=os.clock()+8
        repeat
            task.wait(.12)
            if not alive or cancel then return end
            local screen=playerGui:FindFirstChild("FestivalGameGui")
            if screen and screen.Enabled and round(screen,name,ranked) then return end
        until os.clock()>=deadline
        feedback.Text="Open a fresh booth menu and check remaining runs."
    end
    for _,name in ipairs(games) do
        local row=panelRow(pane,46)
        gameStatus[name]=text(row,name,UDim2.fromOffset(10,5),UDim2.new(1,-273,1,-10),12)
        local practice=button(row,"Practice",UDim2.new(1,-175,0,7),UDim2.fromOffset(88,32))
        practice.Name="Practice_"..name
        local rank=button(row,"Need S",UDim2.new(1,-258,0,7),UDim2.fromOffset(77,32))
        rankButtons[name]=rank
        rank.Name="Ranked_"..name
        local visit=button(row,"Open",UDim2.new(1,-80,0,7),UDim2.fromOffset(70,32))
        visit.Name="Festival_"..name
        local function openGame(training,ranked,queued)
            if batching and not queued then return end
            if ranked and not qualified[name] then feedback.Text="Finish Practice at S first." return end
            if visiting then return end
            if not queued then cancel=false end
            if auto or travel or active then feedback.Text="Stop Ragnarok first." return end
            local native=playerGui:FindFirstChild("FestivalGameGui")
            if training and native and native.Enabled then
                visiting=true
                local ok,err=pcall(startPractice,name,ranked)
                visiting=false
                if not ok then feedback.Text=tostring(err) end
                return
            end
            if native and native.Enabled then feedback.Text="Close the current festival game first." return end
            if not available("isActive") then feedback.Text="Festival games are not active." return end
            if (manager.fishingPriority and manager.fishingPriority()) or player:GetAttribute("OnFishingIsland") or (boss and (boss.running or boss.active)) then
                feedback.Text="Stop Auto Fishing / Auto Boss and return to the lobby before visiting." return
            end
            local lobby=workspace:FindFirstChild("NewLobby")
            local host=lobby and lobby:FindFirstChild("Festival")
            for _,booth in ipairs(host and host:GetChildren() or {}) do
                local point=booth:FindFirstChild("PromptPoint")
                if booth:GetAttribute("Game")==name and point and point:IsA("BasePart") then
                    visiting=true
                    local ok,err=pcall(function()
                        local p=point.Position
                        manager.moveToPoint({p.X,p.Y,p.Z},booth)
                        task.wait(.45)
                        if not alive then return end
                        local root=player.Character and player.Character:FindFirstChild("HumanoidRootPart")
                        local prompt=point:FindFirstChild("PlayPrompt")
                        if not root or not prompt or not prompt.Enabled or (root.Position-p).Magnitude>prompt.MaxActivationDistance then
                            feedback.Text=name.." Play prompt out of reach or unavailable."
                            return
                        end
                        feedback.Text="At "..name..". Use Play at the booth."
                        if type(fireproximityprompt)=="function" then
                            fireproximityprompt(prompt)
                            if training then startPractice(name,ranked) return end
                            task.wait(.6)
                            if alive and native and native.Enabled then
                                feedback.Text=name.." opened. Choose Practice or Ranked in the game."
                            end
                        end
                    end)
                    visiting=false
                    if not ok and alive then feedback.Text=name..": "..tostring(err):sub(1,85) end
                    return
                end
            end
            feedback.Text="Booth not loaded. Visit the Festival in the lobby first."
        end
        playGame[name]=openGame
        visit.Activated:Connect(function() openGame(false) end)
        practice.Activated:Connect(function() openGame(true) end)
        rank.Activated:Connect(function() openGame(true,true) end)
    end
    panelLabel(pane,"Ragnarok")
    local bossStatus=label(64,"Waiting for server event state...")
    local trials=label(64,"Trials: waiting...")
    local report=label(48,"Auto Fight is off. Choose a target and difficulty.")
    local tier,mode="Easy","Minis + boss"
    local cooldown={}
    local function lineup()
        local name=RS:GetAttribute("RagnarokBoss")
        local data=ragnarok.BOSSES and ragnarok.BOSSES[name]
        local targets={}
        if data and (tonumber(RS:GetAttribute("RagnarokBossEnds")) or 0)>workspace:GetServerTimeNow() then
            if mode~="Boss only" then
                for _,mini in ipairs(data.Minis) do table.insert(targets,mini) end
            end
            if mode~="Minis only" then table.insert(targets,name) end
        end
        return targets
    end
    local function blocked()
        local festivalGui=playerGui:FindFirstChild("FestivalGameGui")
        return batching or visiting or manager.fishing.enabled or player:GetAttribute("OnFishingIsland") or boss.running or boss.active or
            (festivalGui and festivalGui.Enabled) or RS:GetAttribute("UPD2Hidden")
    end
    local function visit(name,fight)
        if travel or active or blocked() then report.Text="Busy. Finish other activities first." return end
        travel=true
        local currentBoss=RS:GetAttribute("RagnarokBoss")
        task.spawn(function()
            local ok,err=pcall(function()
                local function valid()
                    return alive and (not fight or auto) and not blocked() and RS:GetAttribute("RagnarokBoss")==currentBoss
                end
                local world=workspace:FindFirstChild("RagnarokWorld")
                local arena=world and world:FindFirstChild("Colosseum")
                local models=arena and arena:FindFirstChild("Bosses")
                local function find()
                    local model=models and models:FindFirstChild(name)
                    return model and model:FindFirstChild("RagnarokPrompt",true)
                end
                local prompt=find()
                if not prompt then
                    report.Text="Loading Ragnarok arena..."
                    player:RequestStreamAroundAsync(Vector3.new(-20000,406,20000),5)
                    prompt=find()
                end
                if not valid() then return end
                assert(prompt and prompt.Parent,"Boss not loaded. Enter Ragnarok through the lobby gate.")
                local p=prompt.Parent.Position
                manager.moveToPoint({p.X,p.Y-8,p.Z+8})
                task.wait(.65)
                if not valid() then return end
                local root=player.Character and player.Character:FindFirstChild("HumanoidRootPart")
                assert(root and (root.Position-p).Magnitude<=prompt.MaxActivationDistance,"Outside fight range")
                report.Text="At "..name
                if fight then
                    assert(prompt.Enabled,"Fight prompt unavailable")
                    active={name=name,phase="opening",deadline=os.clock()+8}
                    prompt:InputHoldBegin()
                    task.wait(prompt.HoldDuration+.15)
                    prompt:InputHoldEnd()
                end
            end)
            travel=false
            if not ok and alive then cooldown[name]=os.clock()+20 report.Text=tostring(err):sub(-100) end
        end)
    end
    local row=panelRow(pane,44)
    local function control(i,title)
        return button(row,title,UDim2.new(i/3,5,0,5),UDim2.new(1/3,-10,0,34))
    end
    local choose,level,run=control(0,mode),control(1,tier),control(2,"Auto Fight OFF")
    choose.Activated:Connect(function()
        if auto or travel then return end
        mode=mode=="Minis + boss" and "Boss only" or mode=="Boss only" and "Minis only" or "Minis + boss"
        choose.Text=mode
    end)
    level.Activated:Connect(function()
        if auto or travel then return end
        tier=({Easy="Normal",Normal="Hard",Hard="Extreme",Extreme="Easy"})[tier]
        level.Text=tier=="Normal" and "Medium" or tier
    end)
    run.Activated:Connect(function()
        auto=not auto
        if not auto and active and active.phase=="opening" then active=nil end
        run.Text=auto and "Auto Fight ON" or "Auto Fight OFF"
        report.Text=auto and "Checking boss rotation..." or "Stopped."
    end)
    actions(pane,{{"Teleport to main boss",function()
        local name=RS:GetAttribute("RagnarokBoss")
        if auto or not (ragnarok.BOSSES and ragnarok.BOSSES[name]) then report.Text="Stop Auto Fight and wait for an active boss." return end
        visit(name,false)
    end}})
    local connections={}
    local function listen(key,callback)
        local port=RS:FindFirstChild(key)
        if port then table.insert(connections,port.OnClientEvent:Connect(callback)) end
    end
    gui.Destroying:Connect(function()
        auto=false
        for _,c in ipairs(connections) do c:Disconnect() end
    end)
    listen("NPCCooldown",function(name,seconds)
        if type(name)=="string" and tonumber(seconds) then cooldown[name]=os.clock()+tonumber(seconds) end
    end)
    listen("FightUISync",function(packet)
        if not auto or not active or active.phase~="opening" or type(packet)~="table" or
            packet.Type~="ragnarok" or packet.Name~=active.name or blocked() then return end
        if not table.find(lineup(),active.name) or (cooldown[active.name] or 0)>os.clock() then active=nil return end
        active.phase="starting" active.deadline=os.clock()+10
        report.Text="Starting "..active.name.." / "..tier
        RS.StartBattle:FireServer(active.name,true,tier)
    end)
    listen("BattleUpdate",function(packet)
        if not active or type(packet)~="table" or packet.NPCName~=active.name then return end
        if packet.Phase=="ended" or packet.Phase=="error" then
            local name=active.name
            cooldown[name]=math.max(cooldown[name] or 0,os.clock()+(packet.Winner=="player" and (ragnarok.COOLDOWN or 120) or 15))
            report.Text=name.." / "..tostring(packet.Message or packet.Winner or packet.Phase)
            active=nil
        else
            active.phase="fighting" active.deadline=os.clock()+180
            report.Text="Fighting "..active.name
        end
    end)
    local function fightStep()
        if active and os.clock()>active.deadline then
            report.Text="No confirmation for "..active.name..". Auto Fight stopped."
            auto=false active=nil run.Text="Auto Fight OFF"
        end
        if not auto or travel or active then return end
        if blocked() then report.Text="Paused for other activities." return end
        local targets=lineup()
        local waitFor=math.huge
        for _,name in ipairs(targets) do
            local left=(cooldown[name] or 0)-os.clock()
            if left<=0 then visit(name,true) return end
            waitFor=math.min(waitFor,left)
        end
        report.Text=#targets==0 and "Waiting for Ragnarok." or ("Cooldown: "..math.ceil(waitFor).."s")
    end
    function manager.update2Step()
        if not alive then return end
        fightStep()
        local active=available("isActive")
        local live=available("isLive")
        state.Text=(active and "Festival active" or live and "Festival shop only" or "Festival closed / unavailable").." | Tickets: "..tostring(player:GetAttribute("FestivalTickets") or 0)
        if active and type(festival.EndsAt)=="number" then state.Text=state.Text.." | Ends in "..timeLeft(festival.EndsAt) end
        shrine.Text=info.Msg or ("Omikuji free draws: "..tostring(info.Left or "?").." | Great: "..string.format("%.1f%%",(tonumber(info.Chance) or 0)*100).." | Guuji: "..(info.Unlocked and "Unlocked" or "Locked"))
        giftLabel.Text=gift.Claimed and "New Year gift: claimed" or available("giftOpen") and "New Year gift: available" or ("New Year gift opens in "..timeLeft(festival.NYEGiftOpensAt))
        if not live then giftLabel.Text="New Year gift: event closed / unavailable" end
        for _,name in ipairs(games) do
            local item=gameInfo[name] or {}
            gameStatus[name].Text=name.." | Ranked left: "..tostring(item.Left or "?").." | Best: "..tostring(item.Best or "?")
        end
        local current=RS:GetAttribute("RagnarokBoss")
        local detail=type(ragnarok.BOSSES)=="table" and ragnarok.BOSSES[current]
        local bar=tonumber(ragnarok.BAR) or 1
        local damage=tonumber(RS:GetAttribute("RagnarokBarDamage")) or 0
        local minis=detail and type(detail.Minis)=="table" and table.concat(detail.Minis,", ") or "Waiting for boss"
        bossStatus.Text=(type(current)=="string" and current~="" and (current.." | Ends in "..timeLeft(RS:GetAttribute("RagnarokBossEnds"))) or ("Next: "..tostring(RS:GetAttribute("RagnarokNextBoss") or "?").." in "..timeLeft(RS:GetAttribute("RagnarokNextAt")))).."\nLuck bar: "..string.format("%.1f%%",math.clamp(damage/math.max(1,bar)*100,0,100)).." | Minis: "..minis
        local cleared={}
        for key,value in pairs(decode(player:GetAttribute("RagnarokTrialsDone"))) do cleared[type(key)=="number" and value or key]=value end
        local lines={}
        for _,item in ipairs(decode(RS:GetAttribute("RagnarokTrials"))) do
            if type(item)=="table" then lines[#lines+1]=tostring(item.Name or item.Spot or "Trial").." G"..tostring(item.Grade or "?")..(cleared[item.Name] and " [cleared]" or " [open]") end
        end
        trials.Text=#lines>0 and table.concat(lines," | ") or "No active trials. Watch for the boss at 50% and 25% HP."
        if not busy then
            if options.autoOmikuji and active and os.clock()>=nextDraw then
                -- Refresh eligibility on the server before every automatic free draw.
                request("draw",true)
            elseif options.autoGift and available("giftOpen") and not gift.Claimed and os.clock()>=nextGift then request("gift",true)
            elseif not batching and pane.Visible and window.Visible and os.clock()>=nextCheck then request("info") end
        end
    end
    manager.refreshUpdate2()
    task.spawn(function()
        while alive do
            local ok,err=pcall(manager.update2Step)
            if not ok and alive then feedback.Text="Event status error: "..tostring(err):sub(1,90) end
            task.wait(2)
        end
    end)
end)()
manager.initTraits()
manager.initialize()
manager.refreshServerServices()
manager.startAutoSave()
watchCamera()
applyAppearance()
