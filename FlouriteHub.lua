-- FlouriteHub Free [ BloxFruit ]

-- Game-dependent values. Source: public Blox Fruits scripts, NOT verified on the current build.
local CONFIG = {
    enemyFolder = "Enemies",          -- workspace.<name>
    busoMarker = "HasBuso",           -- child of the character while Buso is on
    kenTag = "Ken",                   -- CollectionService tag while Ken is on
    tweenSpeed = 250,                 -- studs/s, tune; lower it if the server pulls you back
    hoverHeight = 7,                  -- studs above the target; too high and melee misses
    attackDelay = 0.2,
    questFile = "FlouriteHub_quests.json",
}

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local HttpService = game:GetService("HttpService")
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local player = Players.LocalPlayer

local env = getgenv and getgenv() or _G
if env.FlouriteStop then env.FlouriteStop() end

-- On-screen stage label: if the script stops, the last stage and error stay visible
local statusGui = Instance.new("ScreenGui")
statusGui.ResetOnSpawn = false
statusGui.DisplayOrder = 999
pcall(function() statusGui.Parent = gethui and gethui() or player:WaitForChild("PlayerGui") end)
local status = Instance.new("TextLabel")
status.Size = UDim2.new(0.8, 0, 0, 60)
status.Position = UDim2.new(0.1, 0, 0, 10)
status.BackgroundColor3 = Color3.fromRGB(30, 30, 30)
status.TextColor3 = Color3.new(1, 1, 1)
status.TextWrapped = true
status.Text = "FlouriteHub: 1/3 đang tải Fluent..."
status.Parent = statusGui

local fetched, Fluent = pcall(function()
    return loadstring(game:HttpGet("https://github.com/dawid-scripts/Fluent/releases/latest/download/main.lua"))()
end)
if not fetched or not Fluent then
    status.Text = "Lỗi tải Fluent: " .. tostring(Fluent)
    return
end
status.Text = "FlouriteHub: 2/3 đang tạo menu..."
local alive = true
local state = { buso = false, ken = false, level = false, atNpc = false, boss = false, bossQuest = false, weapon = "Melee", bossName = nil }

local Remotes = ReplicatedStorage:WaitForChild("Remotes", 10)
local CommF = Remotes and Remotes:FindFirstChild("CommF_")
local CommE = Remotes and Remotes:FindFirstChild("CommE")

local function notify(text)
    Fluent:Notify({ Title = "FlouriteHub", Content = text, Duration = 5 })
end

-- Quest entries: { mob, quest, index, minLevel, pos = {x,y,z}, boss = bool }
local quests = {}
if isfile and readfile and isfile(CONFIG.questFile) then
    local ok, data = pcall(function() return HttpService:JSONDecode(readfile(CONFIG.questFile)) end)
    if ok and type(data) == "table" then quests = data end
end

-- Sea 1 defaults from github.com/guy5871/Unifrome.2007 (old script, NOT verified on the current build).
-- { mob, quest, index, minLevel, npc x,y,z, mob area x,y,z }
local NPC = {
    bandit = {1059.4,15.4,1550.4}, jungle = {-1598.1,35.6,153.4}, buggy = {-1141.1,4.1,3831.5},
    desert = {894.5,5.1,4392.4}, snow = {1389.7,88.2,-1298.9}, marine = {-5039.6,27.4,4324.7},
    sky = {-4839.5,716.4,-2619.4}, colosseum = {-1580.0,6.4,-2986.5}, magma = {-5313.4,11.0,8515.3},
    skyexp1 = {-4721.9,843.9,-1950.0}, shanda = {-7859.1,5544.2,-381.5}, skyexp2 = {-7906.8,5634.7,-1412.0},
    fountain = {5259.8,37.4,4050.0},
}
local DEFAULT_QUESTS = {
    {"Bandit","BanditQuest1",1,1,NPC.bandit,{1184.7,66.9,1513.3}},
    {"Monkey","JungleQuest",1,10,NPC.jungle,{-1606.4,35.3,171.1}},
    {"Gorilla","JungleQuest",2,15,NPC.jungle,{-1155.7,13.1,-546.7}},
    {"Pirate","BuggyQuest1",1,30,NPC.buggy,{-1157.1,47.3,3970.0}},
    {"Brute","BuggyQuest1",2,40,NPC.buggy,{-1136.0,86.0,4303.6}},
    {"Desert Bandit","DesertQuest",1,60,NPC.desert,{898.6,6.4,4407.6}},
    {"Desert Officer","DesertQuest",2,75,NPC.desert,{1537.9,14.5,4386.4}},
    {"Snow Bandit","SnowQuest",1,90,NPC.snow,{1379.7,87.3,-1354.9}},
    {"Snowman","SnowQuest",2,100,NPC.snow,{1296.3,105.8,-1586.8}},
    {"Chief Petty Officer","MarineQuest2",1,120,NPC.marine,{-4927.0,20.7,4254.3}},
    {"Sky Bandit","SkyQuest",1,150,NPC.sky,{-5035.4,278.1,-2845.1}},
    {"Dark Master","SkyQuest",2,175,NPC.sky,{-5252.2,388.7,-2273.1}},
    {"Toga Warrior","ColosseumQuest",1,225,NPC.colosseum,{-1951.6,7.3,-2795.9}},
    {"Gladiator","ColosseumQuest",2,275,NPC.colosseum,{-1361.2,7.4,-3206.2}},
    {"Military Soldier","MagmaQuest",1,300,NPC.magma,{-5425.2,10.3,8442.6}},
    {"Military Spy","MagmaQuest",2,330,NPC.magma,{-5808.0,82.8,8825.5}},
    {"God's Guard","SkyExp1Quest",1,450,NPC.skyexp1,{-4681.8,845.3,-1955.5}},
    {"Shanda","SkyExp1Quest",2,475,NPC.shanda,{-7656.3,5545.5,-531.2}},
    {"Royal Squad","SkyExp2Quest",1,525,NPC.skyexp2,{-7722.3,5610.9,-1441.6}},
    {"Royal Soldier","SkyExp2Quest",2,550,NPC.skyexp2,{-7825.0,5606.9,-1731.4}},
    {"Galley Pirate","FountainQuest",1,625,NPC.fountain,{5379.8,38.5,4033.6}},
    {"Galley Captain","FountainQuest",2,650,NPC.fountain,{5556.1,113.5,4819.1}},
}
local DEFAULT_BOSS_QUESTS = {
    {"The Gorilla King","JungleQuest",3,NPC.jungle}, {"Bobby","BuggyQuest1",3,NPC.buggy},
    {"Yeti","SnowQuest",3,NPC.snow}, {"Vice Admiral","MarineQuest2",2,NPC.marine},
    {"Magma Admiral","MagmaQuest",3,NPC.magma}, {"Wysper","SkyExp1Quest",3,NPC.shanda},
    {"Thunder God","SkyExp2Quest",3,NPC.skyexp2}, {"Cyborg","FountainQuest",3,NPC.fountain},
}
-- Live quest data from the game's own modules. The layout comes from public scripts
-- (ReplicatedStorage.Quests, ReplicatedStorage.GuideModule) and is NOT verified on the current build.
local function toVector(v)
    if typeof(v) == "Vector3" then return v end
    if typeof(v) == "CFrame" then return v.Position end
    if typeof(v) == "Instance" and v:IsA("BasePart") then return v.Position end
    if typeof(v) == "Instance" and v:IsA("Model") then return v:GetPivot().Position end
end

local function loadGameQuests()
    local questModule = ReplicatedStorage:WaitForChild("Quests", 10)
    local guideModule = ReplicatedStorage:WaitForChild("GuideModule", 10)
    if not questModule or not guideModule then return 0 end
    local all, guide = require(questModule), require(guideModule)

    local npcByLevel = {}
    for key, npc in pairs(guide.Data.NPCList) do
        local pos = toVector(npc.Position) or toVector(key)
        if pos and type(npc.Levels) == "table" then
            for _, level in pairs(npc.Levels) do npcByLevel[level] = pos end
        end
    end

    local saved = {}
    for _, q in ipairs(quests) do saved[q.mob] = true end
    local marine = player.Team ~= nil and player.Team.Name == "Marines"
    local added = 0
    for questName, list in pairs(all) do
        if type(list) == "table" and questName ~= "CitizenQuest" and questName ~= "BartiloQuest" then
            for index, q in pairs(list) do
                local mob, count
                if type(q) == "table" and type(q.LevelReq) == "number" and type(q.Task) == "table" then
                    mob, count = next(q.Task)
                end
                local pos = mob and npcByLevel[q.LevelReq]
                local wrongTeam = (mob == "Trainee" and not marine) or (mob == "Bandit" and marine)
                if pos and not saved[mob] and not wrongTeam then
                    table.insert(quests, { mob = mob, quest = questName, index = index, minLevel = q.LevelReq,
                        pos = { pos.X, pos.Y, pos.Z }, boss = count == 1, default = true })
                    added = added + 1
                end
            end
        end
    end
    return added
end

-- Some builds append " [Lv. N]" to enemy names
local function baseName(name) return (name:gsub(" %[.*$", "")) end

local function character()
    local c = player.Character
    local hum = c and c:FindFirstChildOfClass("Humanoid")
    local root = c and c:FindFirstChild("HumanoidRootPart")
    if hum and root and hum.Health > 0 then return c, hum, root end
end

-- Frame-stepped movement: one continuous motion, no tween to cancel and restart
local function moveTo(cf, stillWanted)
    while alive and stillWanted() do
        local dt = RunService.Heartbeat:Wait()
        local _, _, root = character()
        if not root then return false end
        local delta = cf.Position - root.Position
        local step = CONFIG.tweenSpeed * dt
        if delta.Magnitude <= step then
            root.CFrame = cf
            return true
        end
        root.CFrame = CFrame.new(root.Position + delta.Unit * step)
    end
    return false
end

local function farming() return state.level or state.boss end

-- Noclip and no falling while farming
local holding, hover = false, nil
local stepped = RunService.Stepped:Connect(function()
    local c, _, root = character()
    if not c then return end
    if farming() then
        holding = true
        for _, p in ipairs(c:GetDescendants()) do
            if p:IsA("BasePart") then p.CanCollide = false end
        end
        if not hover or hover.Parent ~= root then
            if hover then hover:Destroy() end
            hover = Instance.new("BodyVelocity")
            hover.MaxForce = Vector3.new(1e9, 1e9, 1e9)
            hover.Velocity = Vector3.zero
            hover.Parent = root
        end
        root.AssemblyLinearVelocity = Vector3.zero
    elseif holding then
        holding = false
        root.CanCollide = true
        if hover then hover:Destroy() hover = nil end
    end
end)

local function equip()
    local c, hum = character()
    if not c or not state.weapon then return end
    local held = c:FindFirstChildOfClass("Tool")
    if held and held.ToolTip == state.weapon then return held end
    for _, tool in ipairs(player.Backpack:GetChildren()) do
        if tool:IsA("Tool") and tool.ToolTip == state.weapon then
            hum:EquipTool(tool)
            return tool
        end
    end
end

local function findEnemy(name)
    local folder = workspace:FindFirstChild(CONFIG.enemyFolder)
    local _, _, root = character()
    if not folder or not root then return end
    local best, bestDist = nil, math.huge
    for _, m in ipairs(folder:GetChildren()) do
        local hum = m:FindFirstChildOfClass("Humanoid")
        local hrp = m:FindFirstChild("HumanoidRootPart")
        if baseName(m.Name) == baseName(name) and hum and hrp and hum.Health > 0 then
            local d = (hrp.Position - root.Position).Magnitude
            if d < bestDist then best, bestDist = m, d end
        end
    end
    return best
end

local function kill(model, stillWanted)
    local hum = model:FindFirstChildOfClass("Humanoid")
    local hrp = model:FindFirstChild("HumanoidRootPart")
    while alive and stillWanted() and character() and hum and hrp and model.Parent and hum.Health > 0 do
        local goal = CFrame.new(hrp.Position + Vector3.new(0, CONFIG.hoverHeight, 0))
        if moveTo(goal, stillWanted) then
            local tool = equip()
            if tool then
                tool:Activate()
                pcall(function()
                    local vu = game:GetService("VirtualUser")
                    vu:CaptureController()
                    vu:Button1Down(Vector2.new(1280, 672))
                    task.wait()
                    vu:Button1Up(Vector2.new(1280, 672))
                end)
            end
        end
        task.wait(CONFIG.attackDelay)
    end
end

-- nil = the quest GUI was not found (path unverified)
local function questActive()
    local gui = player:FindFirstChild("PlayerGui")
    local main = gui and gui:FindFirstChild("Main")
    local quest = main and main:FindFirstChild("Quest")
    if quest then return quest.Visible end
end

local accepted
local function acceptQuest(entry, stillWanted)
    if not CommF then return end
    local active = questActive()
    if active == true and accepted == entry then return end
    if active == nil and accepted == entry then return end
    if state.atNpc then
        if not entry.pos then return end
        if not moveTo(CFrame.new(entry.pos[1], entry.pos[2], entry.pos[3]), stillWanted) then return end
        task.wait(0.5)
    end
    local ok = pcall(function() CommF:InvokeServer("StartQuest", entry.quest, entry.index) end)
    if ok then accepted = entry end
end

local function playerLevel()
    local data = player:FindFirstChild("Data")
    local level = data and data:FindFirstChild("Level")
    return level and level.Value
end

-- Level 1-9 starter quest per team (positions from public scripts, not verified in-game)
local STARTERS = {
    Pirates = { mob = "Bandit", quest = "BanditQuest1", index = 1, minLevel = 0,
        pos = { 1059.4, 15.4, 1550.4 }, area = { 1184.7, 66.9, 1513.3 } },
    Marines = { mob = "Trainee", quest = "MarineQuest", index = 1, minLevel = 0,
        pos = { -2709.7, 24.5, 2104.2 } },
}

local function bestQuest()
    local level = playerLevel()
    if not level then return end
    local starter = player.Team and STARTERS[player.Team.Name]
    if starter and level < 10 then
        for _, q in ipairs(quests) do
            if not q.default and not q.boss and q.mob == starter.mob then return q end
        end
        return starter
    end
    local best
    for _, q in ipairs(quests) do
        -- saved entries come first in the list, so they win ties
        if not q.boss and q.minLevel <= level and (not best or q.minLevel > best.minLevel) then best = q end
    end
    return best
end

local function bossQuestFor(name)
    for _, q in ipairs(quests) do
        if q.boss and baseName(q.mob) == baseName(name) then return q end
    end
end

-- One farm loop, so boss and level farm never fight over movement
task.spawn(function()
    local warned = 0
    local function warnOnce(text)
        if os.clock() - warned > 10 then warned = os.clock() notify(text) end
    end
    while alive do
        local ok, err = pcall(function()
            local bossWanted = function() return state.boss end
            local boss = state.boss and state.bossName and findEnemy(state.bossName)
            if boss then
                local q = bossQuestFor(state.bossName)
                if state.bossQuest then
                    if q then acceptQuest(q, bossWanted) else warnOnce("Chưa lưu quest cho boss này") end
                end
                kill(boss, bossWanted)
            elseif state.level then
                local q = bestQuest()
                if not q then warnOnce("Không có quest phù hợp hoặc không đọc được Level") return end
                local wanted = function() return state.level and not (state.boss and state.bossName and findEnemy(state.bossName)) end
                acceptQuest(q, wanted)
                local mob = findEnemy(q.mob)
                if mob then
                    kill(mob, wanted)
                else
                    local a = q.area
                    local copy = ReplicatedStorage:FindFirstChild(q.mob)
                    local hrp = copy and copy:FindFirstChild("HumanoidRootPart")
                    local spot = a and Vector3.new(a[1], a[2], a[3]) or (hrp and hrp.Position)
                    if spot then moveTo(CFrame.new(spot + Vector3.new(0, CONFIG.hoverHeight, 0)), wanted) end
                    warnOnce("Đang chờ quái: " .. q.mob)
                end
            end
        end)
        if not ok then warnOnce(tostring(err)) end
        task.wait(0.3)
    end
end)

task.spawn(function()
    while alive do
        local c = character()
        if c then
            if state.buso and CommF and not c:FindFirstChild(CONFIG.busoMarker) then
                pcall(function() CommF:InvokeServer("Buso") end)
            end
            if state.ken and CommE and not CollectionService:HasTag(c, CONFIG.kenTag) then
                pcall(function() CommE:FireServer("Ken", true) end)
            end
        end
        task.wait(2)
    end
end)

local function enemyNames()
    local seen, list = {}, {}
    for _, folder in ipairs({ ReplicatedStorage, workspace:FindFirstChild(CONFIG.enemyFolder) }) do
        for _, m in ipairs(folder:GetChildren()) do
            if m:IsA("Model") and m:FindFirstChildOfClass("Humanoid") and not seen[m.Name] then
                seen[m.Name] = true
                table.insert(list, m.Name)
            end
        end
    end
    table.sort(list)
    return list
end

-- UI
local Window = Fluent:CreateWindow({
    Title = "FlouriteHub Free [  BloxFruit ]",
    SubTitle = "",
    TabWidth = 130,
    Size = UDim2.fromOffset(500, 320),
    Acrylic = false,
    Theme = "Dark",
    MinimizeKey = Enum.KeyCode.LeftControl,
})

local Settings = Window:AddTab({ Title = "Farm Settings", Icon = "wrench" })
local Farm = Window:AddTab({ Title = "Farm", Icon = "swords" })
local Record = Window:AddTab({ Title = "Quest Data", Icon = "save" })

local function toggle(tab, id, title, key)
    tab:AddToggle(id, { Title = title, Default = false }):OnChanged(function(v)
        state[key] = v
        if not v then
            accepted = nil
        end
    end)
end

Settings:AddSection("Weapon Settings")
Settings:AddDropdown("Weapon", { Title = "Select Weapon", Values = { "Melee", "Sword", "Gun", "Blox Fruit" }, Multi = false, Default = 1 })
    :OnChanged(function(v) state.weapon = v end)
Settings:AddSection("Character Settings")
toggle(Settings, "Buso", "Auto Use Buso", "buso")
toggle(Settings, "Ken", "Auto Use Ken", "ken")

Farm:AddSection("Farm")
toggle(Farm, "Level", "Auto LevelUp", "level")
toggle(Farm, "AtNpc", "Accept Quest at NPC", "atNpc")
Farm:AddSection("Boss")
local bossDrop = Farm:AddDropdown("Boss", { Title = "Select Boss", Values = enemyNames(), Multi = false })
bossDrop:OnChanged(function(v) state.bossName = v end)
Farm:AddButton({ Title = "Refresh Boss List", Callback = function() bossDrop:SetValues(enemyNames()) end })
toggle(Farm, "BossFarm", "Auto Farm Boss", "boss")
toggle(Farm, "BossQuest", "Auto Accept Boss Quest", "bossQuest")

local form = {}
local function input(id, title)
    Record:AddInput(id, { Title = title, Default = "", Callback = function(v) form[id] = v end })
end
Record:AddParagraph({ Title = "Lưu quest", Content = "Lưu ở đây để ghi đè khi dữ liệu tự đọc sai. Đứng cạnh NPC, điền đủ 4 ô (bấm Enter nếu cần) rồi lưu." })
input("mob", "Tên quái/boss (đúng như trong game)")
input("quest", "Tên quest, ví dụ BanditQuest1")
input("index", "Số quest (1, 2, 3)")
input("minLevel", "Level tối thiểu")

local function save(isBoss)
    local _, _, root = character()
    local index, minLevel = tonumber(form.index), tonumber(form.minLevel)
    if not root or not index or not minLevel or (form.mob or "") == "" or (form.quest or "") == "" then
        notify("Thiếu hoặc sai dữ liệu")
        return
    end
    for i = #quests, 1, -1 do
        if quests[i].mob == form.mob and quests[i].boss == isBoss then table.remove(quests, i) end
    end
    local p = root.Position
    table.insert(quests, 1, { mob = form.mob, quest = form.quest, index = index, minLevel = minLevel, boss = isBoss, pos = { p.X, p.Y, p.Z } })
    accepted = nil
    if writefile then
        local mine = {}
        for _, q in ipairs(quests) do
            if not q.default then table.insert(mine, q) end
        end
        writefile(CONFIG.questFile, HttpService:JSONEncode(mine))
        notify("Đã lưu " .. form.mob)
    else
        notify("Executor không có writefile, chỉ giữ tạm")
    end
end
Record:AddButton({ Title = "Lưu quest thường", Callback = function() save(false) end })
Record:AddButton({ Title = "Lưu quest boss", Callback = function() save(true) end })

-- Floating button for touch devices
local gui = Instance.new("ScreenGui")
gui.Name = "FlouriteToggle"
gui.ResetOnSpawn = false
gui.Parent = gethui and gethui() or player:WaitForChild("PlayerGui")
local button = Instance.new("TextButton")
button.Size = UDim2.fromOffset(44, 44)
button.Position = UDim2.new(0, 10, 0.4, 0)
button.Text = "FH"
button.BackgroundColor3 = Color3.fromRGB(30, 30, 30)
button.TextColor3 = Color3.fromRGB(96, 205, 255)
button.Parent = gui
button.Activated:Connect(function() Window:Minimize() end)

local function stop()
    if not alive then return end
    alive = false
    state.level, state.boss = false, false
    stepped:Disconnect()
    if hover then hover:Destroy() end
    gui:Destroy()
    if not Fluent.Unloaded then Fluent:Destroy() end
end
env.FlouriteStop = stop
task.spawn(function()
    while alive and not Fluent.Unloaded do task.wait(1) end
    stop()
end)

Window:SelectTab(1)
status.Text = "FlouriteHub: 3/3 đang đọc quest..."
task.delay(8, function() statusGui:Destroy() end)

-- Runs last, so a slow or failing game module cannot keep the menu from opening
task.spawn(function()
    local loaded, gameCount = pcall(loadGameQuests)
    if not loaded then warn("FlouriteHub quest modules: " .. tostring(gameCount)) end
    local useOld = not loaded or gameCount == 0
    notify(useOld and "Không đọc được quest từ game, dùng dữ liệu cũ" or ("Đọc được " .. gameCount .. " quest từ game"))

    local SEA1 = game.PlaceId == 2753915549 -- from the same source
    for _, d in ipairs(useOld and SEA1 and DEFAULT_QUESTS or {}) do
        table.insert(quests, { mob = d[1], quest = d[2], index = d[3], minLevel = d[4], pos = d[5], area = d[6], boss = false, default = true })
    end
    for _, d in ipairs(useOld and SEA1 and DEFAULT_BOSS_QUESTS or {}) do
        table.insert(quests, { mob = d[1], quest = d[2], index = d[3], minLevel = 0, pos = d[4], boss = true, default = true })
    end
end)
