-- FlouriteHub Free [ BloxFruit ]

-- Game-dependent values. Source: public Blox Fruits scripts, NOT verified on the current build.
local CONFIG = {
    enemyFolder = "Enemies",          -- workspace.<name>
    busoMarker = "HasBuso",           -- child of the character while Buso is on
    kenTag = "Ken",                   -- CollectionService tag while Ken is on
    tweenSpeed = 250,                 -- studs/s, tune; lower it if the server pulls you back
    hoverHeight = 7,                  -- studs above the target; too high and melee misses
    attackDelay = 0.1,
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
                    table.insert(quests, { mob = mob, quest = questName, index = index, minLevel = q.LevelReq, count = count,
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

local function farming() return state.level or state.boss end

-- One follower runs every frame; farm code only changes the goal
local goalFn
local follower = RunService.Heartbeat:Connect(function(dt)
    if not farming() then goalFn = nil return end
    local _, _, root = character()
    if not root or not goalFn then return end
    local goal = goalFn()
    if not goal then return end
    local delta = goal.Position - root.Position
    local step = CONFIG.tweenSpeed * dt
    local pos = delta.Magnitude <= step and goal.Position or root.Position + delta.Unit * step
    root.CFrame = CFrame.new(pos) * (goal - goal.Position)
    root.AssemblyLinearVelocity = Vector3.zero
end)

local function arrived(goal)
    local _, _, root = character()
    return root ~= nil and goal ~= nil and (root.Position - goal.Position).Magnitude < 3
end

local function moveTo(cf, stillWanted)
    local mine = function() return cf end
    goalFn = mine
    while alive and stillWanted() and goalFn == mine and character() do
        if arrived(cf) then return true end
        RunService.Heartbeat:Wait()
    end
    return false
end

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

local attackMethod = "Auto"
local METHODS = { "Activate", "VirtualUser", "Mouse (VIM)", "Touch (VIM)" }
local methodIndex, methodLocked, lastProgress = 1, false, 0
local MELEE_DELAY = { ["Normal"] = 0.4, ["Fast"] = 0.2, ["Super Fast"] = 0.1, ["Extremely Fast"] = 0.03 }
local meleeMode = "Fast"
local kills = 0
local function attackDelay()
    return state.weapon == "Melee" and MELEE_DELAY[meleeMode] or CONFIG.attackDelay
end
local noToolAt = 0
local function attack(tool)
    local method = attackMethod == "Auto" and METHODS[methodIndex] or attackMethod
    local hold = math.min(0.05, attackDelay() / 2)
    local view = workspace.CurrentCamera.ViewportSize
    local x, y = view.X / 2, view.Y / 2
    local ok, err = pcall(function()
        if method == "Mouse (VIM)" then
            local vim = game:GetService("VirtualInputManager")
            vim:SendMouseButtonEvent(x, y, 0, true, game, 0)
            task.wait(hold)
            vim:SendMouseButtonEvent(x, y, 0, false, game, 0)
        elseif method == "Touch (VIM)" then
            local vim = game:GetService("VirtualInputManager")
            vim:SendTouchEvent(1, 0, x, y)
            task.wait(hold)
            vim:SendTouchEvent(1, 2, x, y)
        elseif method == "VirtualUser" then
            local vu = game:GetService("VirtualUser")
            vu:CaptureController()
            vu:Button1Down(Vector2.new(x, y))
            task.wait(hold)
            vu:Button1Up(Vector2.new(x, y))
        else
            tool:Activate()
        end
    end)
    return ok, err
end

local function kill(model, stillWanted)
    local hum = model:FindFirstChildOfClass("Humanoid")
    local hrp = model:FindFirstChild("HumanoidRootPart")
    if not hum or not hrp then return end
    local function goal()
        if not hrp.Parent then return end
        local above = hrp.Position + Vector3.new(0, CONFIG.hoverHeight, 0)
        -- keep the current facing; a face-down root makes the Humanoid fight the position
        local _, _, root = character()
        local look = root and Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z)
        if look and look.Magnitude > 0.1 then return CFrame.lookAt(above, above + look) end
        return CFrame.new(above)
    end
    goalFn = goal
    local health = hum.Health
    lastProgress = os.clock()
    while alive and stillWanted() and character() and model.Parent and hum.Health > 0 do
        if arrived(goal()) then
            local tool = equip()
            if tool then
                attack(tool)
            elseif os.clock() - noToolAt > 10 then
                noToolAt = os.clock()
                notify("Không có vũ khí loại " .. tostring(state.weapon) .. " trong túi")
            end
            if attackMethod == "Auto" and not methodLocked then
                if hum.Health < health then
                    methodLocked = true
                    notify("Cách đánh có tác dụng: " .. METHODS[methodIndex])
                elseif os.clock() - lastProgress > 4 then
                    methodIndex = methodIndex % #METHODS + 1
                    lastProgress = os.clock()
                    notify("Chưa mất máu, thử: " .. METHODS[methodIndex])
                end
            end
        else
            lastProgress = os.clock()
        end
        task.wait(attackDelay())
    end
    if hum.Health <= 0 then kills = kills + 1 end
    if goalFn == goal then goalFn = nil end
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
    -- quest GUI not found: fall back to counting kills
    if active == nil and accepted == entry and kills < (entry.count or 8) then return end
    if state.atNpc then
        if not entry.pos then return end
        if not moveTo(CFrame.new(entry.pos[1], entry.pos[2], entry.pos[3]), stillWanted) then return end
        task.wait(0.5)
    end
    local ok = pcall(function() CommF:InvokeServer("StartQuest", entry.quest, entry.index) end)
    if ok then accepted, kills = entry, 0 end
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
            elseif state.boss and state.bossName and not state.level then
                local found
                for _, m in ipairs(ReplicatedStorage:GetChildren()) do
                    if baseName(m.Name) == state.bossName then found = m:FindFirstChild("HumanoidRootPart") end
                end
                if found then
                    moveTo(CFrame.new(found.Position + Vector3.new(0, CONFIG.hoverHeight, 0)), bossWanted)
                else
                    warnOnce("Boss chưa xuất hiện: " .. state.bossName)
                end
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

-- Boss names from the same old public script; bosses added by later updates are missing
local BOSSES = {
    [1] = { "The Gorilla King", "Bobby", "The Saw", "Yeti", "Mob Leader", "Vice Admiral", "Saber Expert", "Warden",
        "Chief Warden", "Swan", "Magma Admiral", "Fishman Lord", "Wysper", "Thunder God", "Cyborg" },
    [2] = { "Diamond", "Jeremy", "Fajita", "Don Swan", "Smoke Admiral", "Awakened Ice Admiral", "Tide Keeper",
        "Cursed Captain", "Darkbeard", "Order" },
    [3] = { "Stone", "Island Empress", "Kilo Admiral", "Captain Elephant", "Beautiful Pirate", "Longma", "Cake Queen" },
}
local SEA_BY_PLACE = { [2753915549] = 1, [4442272183] = 2, [7449423635] = 3 }

local function bossNames()
    local sea = SEA_BY_PLACE[game.PlaceId]
    if sea then return BOSSES[sea] end
    local list = {}
    for _, names in ipairs(BOSSES) do
        for _, name in ipairs(names) do table.insert(list, name) end
    end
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
Settings:AddSection("Combat Settings")
-- Slider plus a text box for each value: sliders are hard to drag on a small screen
local function numberSetting(id, title, key, min, max)
    local slider = Settings:AddSlider(id, { Title = title, Default = CONFIG[key], Min = min, Max = max, Rounding = 0,
        Callback = function(v) CONFIG[key] = tonumber(v) or CONFIG[key] end })
    Settings:AddInput(id .. "Box", { Title = "Nhập số: " .. title, Default = tostring(CONFIG[key]), Numeric = true, Finished = true,
        Callback = function(v)
            local n = tonumber(v)
            if n then slider:SetValue(math.clamp(n, min, max)) end
        end })
end
numberSetting("Height", "Độ cao trên đầu mob (studs)", "hoverHeight", 0, 60)
numberSetting("Speed", "Tốc độ bay (studs/giây)", "tweenSpeed", 50, 350)
Settings:AddDropdown("Attack", { Title = "Cách đánh", Values = { "Auto", "Activate", "VirtualUser", "Mouse (VIM)", "Touch (VIM)" }, Multi = false, Default = 1 })
    :OnChanged(function(v) attackMethod, methodLocked = v, false end)
Settings:AddDropdown("MeleeMode", { Title = "Tốc độ đánh Melee", Values = { "Normal", "Fast", "Super Fast", "Extremely Fast" }, Multi = false, Default = 2 })
    :OnChanged(function(v) meleeMode = v end)
Settings:AddButton({ Title = "Test đánh (đứng cạnh quái)", Callback = function()
    -- hide the menu so simulated clicks do not land on it, then bring it back
    if Fluent.GUI then Fluent.GUI.Enabled = false end
    task.wait(0.5)
    local tool = equip()
    local message = "Không tìm thấy vũ khí loại " .. tostring(state.weapon)
    if tool then
        message = "Đã thử đánh với " .. tool.Name
        for _ = 1, 5 do
            local ok, err = attack(tool)
            if not ok then message = "Lỗi: " .. tostring(err) break end
            task.wait(0.4)
        end
    end
    if Fluent.GUI then Fluent.GUI.Enabled = true end
    notify(message)
end })

Farm:AddSection("Farm")
toggle(Farm, "Level", "Auto LevelUp", "level")
toggle(Farm, "AtNpc", "Accept Quest at NPC", "atNpc")
Farm:AddSection("Boss")
Farm:AddDropdown("Boss", { Title = "Select Boss", Values = bossNames(), Multi = false })
    :OnChanged(function(v) state.bossName = v end)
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

-- Player info
local PlayerTab = Window:AddTab({ Title = "Player", Icon = "user" })
local info = PlayerTab:AddParagraph({ Title = "Thông tin", Content = "..." })

local function dataValue(...)
    local node = player:FindFirstChild("Data")
    for _, name in ipairs({ ... }) do
        node = node and node:FindFirstChild(name)
    end
    if node and node:IsA("ValueBase") then return node.Value end
end

local STATS = { ["Melee"] = "Melee", ["Máu"] = "Defense", ["Kiếm"] = "Sword", ["Súng"] = "Gun", ["Trái ác quỷ"] = "Demon Fruit" }
local STAT_ORDER = { "Melee", "Máu", "Kiếm", "Súng", "Trái ác quỷ" }

local function show(label, value) return label .. ": " .. (value == nil and "?" or tostring(value)) end

task.spawn(function()
    while alive do
        local lines = {
            show("Tên", player.DisplayName .. " (@" .. player.Name .. ")"),
            show("Phe", player.Team and player.Team.Name),
            show("Level", dataValue("Level")),
            show("Exp", dataValue("Exp")),
            show("Beli", dataValue("Beli")),
            show("Fragment", dataValue("Fragments")),
            show("Tộc", dataValue("Race")),
            show("Điểm chưa cộng", dataValue("Points")),
        }
        for _, label in ipairs(STAT_ORDER) do
            table.insert(lines, show(label, dataValue("Stats", STATS[label], "Level")))
        end
        pcall(function() info:SetDesc(table.concat(lines, "\n")) end)
        task.wait(1)
    end
end)

-- Auto stats. "AddPoint" is from memory of public scripts, not verified on the current build.
local StatsTab = Window:AddTab({ Title = "Auto Stats", Icon = "bar-chart" })
local chosen, perStep, autoStats = {}, 1, false
StatsTab:AddDropdown("Stats", { Title = "Select Stats", Values = STAT_ORDER, Multi = true, Default = {} })
    :OnChanged(function(v) chosen = v end)
StatsTab:AddInput("PerStep", { Title = "Total Stats (mỗi lần cộng, tối thiểu 1)", Default = "1", Numeric = true,
    Callback = function(v) perStep = math.max(1, math.floor(tonumber(v) or 1)) end })
StatsTab:AddToggle("AutoStats", { Title = "Auto Stats", Default = false }):OnChanged(function(v) autoStats = v end)
task.spawn(function()
    while alive do
        if autoStats and CommF then
            for _, label in ipairs(STAT_ORDER) do
                local points = dataValue("Points")
                if autoStats and chosen[label] and type(points) == "number" and points > 0 then
                    pcall(function() CommF:InvokeServer("AddPoint", STATS[label], math.min(perStep, points)) end)
                    task.wait(0.3)
                end
            end
        end
        task.wait(1)
    end
end)

-- Logo: uploaded asset id if set, else the embedded PNG written to disk, else a text button
local ICON_ASSET = nil -- e.g. "rbxassetid://..." after uploading FlouriteHub_icon.png to Roblox
local ICON_B64 = table.concat({
    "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",
})

local function decode64(data)
    local alphabet = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
    local value = {}
    for i = 1, 64 do value[alphabet:sub(i, i)] = i - 1 end
    local out, buffer, bits = {}, 0, 0
    for ch in data:gmatch("[A-Za-z0-9+/]") do
        buffer = buffer * 64 + value[ch]
        bits = bits + 6
        if bits >= 8 then
            bits = bits - 8
            local byte = math.floor(buffer / 2 ^ bits)
            table.insert(out, string.char(byte))
            buffer = buffer - byte * 2 ^ bits
        end
    end
    return table.concat(out)
end

local function loadIcon()
    if ICON_ASSET then return ICON_ASSET end
    local asset = getcustomasset or getsynasset
    if not asset or not writefile then return nil end
    local ok, result = pcall(function()
        writefile("FlouriteHub_icon96.png", decode64(ICON_B64))
        return asset("FlouriteHub_icon96.png")
    end)
    if ok then return result end
    warn("FlouriteHub icon: " .. tostring(result))
end

local icon = loadIcon()

-- Put the logo inside the title label, over some leading spaces
if icon and Fluent.GUI then
    for _, label in ipairs(Fluent.GUI:GetDescendants()) do
        if label:IsA("TextLabel") and label.Text:find("FlouriteHub Free", 1, true) then
            label.Text = "      " .. label.Text
            local image = Instance.new("ImageLabel")
            image.BackgroundTransparency = 1
            image.Size = UDim2.fromOffset(20, 20)
            image.AnchorPoint = Vector2.new(0, 0.5)
            image.Position = UDim2.new(0, 0, 0.5, 0)
            image.ZIndex = label.ZIndex + 1
            image.Image = icon
            image.Parent = label
            break
        end
    end
elseif not icon then
    notify("Executor không hỗ trợ getcustomasset nên không hiện logo")
end

-- Floating button for touch devices
local gui = Instance.new("ScreenGui")
gui.Name = "FlouriteToggle"
gui.ResetOnSpawn = false
gui.Parent = gethui and gethui() or player:WaitForChild("PlayerGui")
local button = Instance.new(icon and "ImageButton" or "TextButton")
button.Size = UDim2.fromOffset(48, 48)
button.Position = UDim2.new(0, 10, 0.4, 0)
button.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
if icon then
    button.Image = icon
else
    button.Text = "FL"
    button.TextSize = 20
    button.TextColor3 = Color3.fromRGB(96, 205, 255)
end
button.Active = true
button.Draggable = true
gui.DisplayOrder = 999
Instance.new("UICorner", button).CornerRadius = UDim.new(0, 12)
button.Parent = gui
local function setMenu(show)
    if Fluent.GUI then Fluent.GUI.Enabled = show end
    if show and Window.Root then
        Window.Root.Visible = true
        Window.Minimized = false
    end
end
local pressedAt
button.MouseButton1Down:Connect(function() pressedAt = button.AbsolutePosition end)
button.MouseButton1Click:Connect(function()
    -- ignore the click that ends a drag
    if pressedAt and (button.AbsolutePosition - pressedAt).Magnitude > 8 then return end
    local visible = (not Fluent.GUI or Fluent.GUI.Enabled) and (not Window.Root or Window.Root.Visible)
    setMenu(not visible)
end)

local function stop()
    if not alive then return end
    alive = false
    state.level, state.boss = false, false
    stepped:Disconnect()
    follower:Disconnect()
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
