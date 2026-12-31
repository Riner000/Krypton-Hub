-- FlouriteHub Free [ BloxFruit ] - Auto Capture hitId + Pure Remote Attack

local CONFIG = {
    enemyFolder = "Enemies",
    busoMarker = "HasBuso",
    kenTag = "Ken",
    tweenSpeed = 250,
    auraRadius = 40, bringRadius = 250,
    hoverHeight = 7,
    attackDelay = 0.1,
    questFile = "FlouriteHub_quests.json",
}

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local HttpService = game:GetService("HttpService")
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local player = Players.LocalPlayer

local env = getgenv and getgenv() or _G
if env.FlouriteStop then env.FlouriteStop() end

-- ============ STATUS GUI ============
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
status.Text = "FlouriteHub: 1/4 đang tải Fluent..."
status.Parent = statusGui

-- ============ FLUENT ============
local fetched, Fluent = pcall(function()
    return loadstring(game:HttpGet("https://github.com/dawid-scripts/Fluent/releases/latest/download/main.lua"))()
end)
if not fetched or not Fluent then
    status.Text = "Lỗi tải Fluent: " .. tostring(Fluent)
    return
end
status.Text = "FlouriteHub: 2/4 đang chuẩn bị remote..."

local alive = true
local state = { buso = false, ken = false, level = false, atNpc = false,
    boss = false, bossQuest = false, weapon = "Melee", bossName = nil }

local Remotes = ReplicatedStorage:WaitForChild("Remotes", 10)
local CommF = Remotes and Remotes:FindFirstChild("CommF_")
local CommE = Remotes and Remotes:FindFirstChild("CommE")

-- ============ REMOTE ATTACK SETUP ============
local Net = ReplicatedStorage:FindFirstChild("Modules")
Net = Net and Net:FindFirstChild("Net")
local RegisterAttack = Net and Net:FindFirstChild("RE/RegisterAttack")
local RegisterHit = Net and Net:FindFirstChild("RE/RegisterHit")

local realHitId = nil
local hitIdReady = false
local hitIdAttempts = 0

local function notify(text)
    pcall(function()
        Fluent:Notify({ Title = "FlouriteHub", Content = text, Duration = 5 })
    end)
end

-- Hook RegisterHit để bắt hitId thật (chạy TRƯỚC khi auto-trigger)
if RegisterHit then
    pcall(function()
        if hookmetamethod and getnamecallmethod then
            local oldNamecall
            oldNamecall = hookmetamethod(game, "__namecall", function(self, ...)
                if self == RegisterHit and getnamecallmethod() == "FireServer" then
                    local args = {...}
                    local id = args[4]
                    if id == nil then
                        for i = #args, 1, -1 do
                            local v = args[i]
                            if type(v) == "string" and #v < 64 then id = v break end
                            if type(v) == "number" then id = v break end
                        end
                    end
                    if id ~= nil and not hitIdReady then
                        realHitId = id
                        hitIdReady = true
                    end
                end
                return oldNamecall(self, ...)
            end)
        elseif hookfunction and RegisterHit.FireServer then
            local oldFire = RegisterHit.FireServer
            hookfunction(RegisterHit.FireServer, function(self, ...)
                local args = {...}
                local id = args[4]
                if id == nil then
                    for i = #args, 1, -1 do
                        local v = args[i]
                        if type(v) == "string" and #v < 64 then id = v break end
                        if type(v) == "number" then id = v break end
                    end
                end
                if id ~= nil and not hitIdReady then
                    realHitId = id
                    hitIdReady = true
                end
                return oldFire(self, ...)
            end)
        end
    end)
end

status.Text = "FlouriteHub: 3/4 đang đọc quest..."

-- ============ QUEST DATA ============
local quests = {}
if isfile and readfile and isfile(CONFIG.questFile) then
    local ok, data = pcall(function() return HttpService:JSONDecode(readfile(CONFIG.questFile)) end)
    if ok and type(data) == "table" then quests = data end
end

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

local function baseName(name) return (name:gsub(" %[.*$", "")) end

local function character()
    local c = player.Character
    local hum = c and c:FindFirstChildOfClass("Humanoid")
    local root = c and c:FindFirstChild("HumanoidRootPart")
    if hum and root and hum.Health > 0 then return c, hum, root end
end

local function farming() return state.level or state.boss end

-- ============ FOLLOWER ============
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

-- ============ NOCLIP ============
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

-- ============ WEAPON ============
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

-- ============ ENEMY SEARCH ============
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

local function enemiesNear(point, radius, name)
    local list = {}
    local folder = workspace:FindFirstChild(CONFIG.enemyFolder)
    if not folder then return list end
    for _, m in ipairs(folder:GetChildren()) do
        local hum = m:FindFirstChildOfClass("Humanoid")
        local hrp = m:FindFirstChild("HumanoidRootPart")
        if hum and hrp and hum.Health > 0 and (hrp.Position - point).Magnitude <= radius
            and (not name or baseName(m.Name) == baseName(name)) then
            table.insert(list, m)
        end
    end
    return list
end

-- ============ REMOTE ATTACK ============
local MELEE_DELAY = { ["Normal"] = 0.4, ["Fast"] = 0.2, ["Super Fast"] = 0.1, ["Extremely Fast"] = 0.03 }
local meleeMode = "Fast"
local kills = 0
local function attackDelay()
    return state.weapon == "Melee" and MELEE_DELAY[meleeMode] or CONFIG.attackDelay
end
local noToolAt = 0

local function attackSingle(model)
    if not model then return false end
    local part = model:FindFirstChild("HumanoidRootPart") or model:FindFirstChild("Head")
    if not part then return false end
    if not (RegisterAttack and RegisterHit and realHitId) then return false end
    local ok = pcall(function()
        RegisterAttack:FireServer(0.01)
        RegisterHit:FireServer(part, {}, nil, realHitId)
    end)
    return ok
end

local function attackGroup(mobs)
    if not mobs or not mobs[1] then return false end
    if not (RegisterAttack and RegisterHit and realHitId) then return false end
    local hits, firstPart = {}, nil
    for _, m in ipairs(mobs) do
        local p = m:FindFirstChild("HumanoidRootPart") or m:FindFirstChild("Head")
        if p then
            table.insert(hits, {m, p})
            if not firstPart then firstPart = p end
        end
    end
    if not firstPart then return false end
    local ok = pcall(function()
        RegisterAttack:FireServer(0.01)
        RegisterHit:FireServer(firstPart, hits, nil, realHitId)
    end)
    return ok
end

local function autoTriggerFirstAttack()
    local _, hum, root = character()
    if not root then return false end

    -- Ưu tiên tool:Activate() - KHÔNG phải PE
    local tool = equip()
    if tool then
        local ok = pcall(function() tool:Activate() end)
        if ok then return true end
    end

    -- Melee: tap vùng nút đánh (góc phải dưới)
    local vim = game:GetService("VirtualInputManager")
    local screen = workspace.CurrentCamera.ViewportSize
    local positions = {
        Vector2.new(screen.X - 90, screen.Y - 90),   -- nút đánh mobile (phải dưới)
        Vector2.new(screen.X - 70, screen.Y - 70),   -- gần nút hơn
        Vector2.new(screen.X * 0.5, screen.Y * 0.6), -- giữa màn hình (PC)
    }
    for _, pos in ipairs(positions) do
        local ok = pcall(function()
            vim:SendTouchEvent(1, 0, pos.X, pos.Y)
            task.wait(0.08)
            vim:SendTouchEvent(1, 2, pos.X, pos.Y)
        end)
        if ok then
            task.wait(0.3)
            if hitIdReady then return true end
        end
    end
    return hitIdReady
end

-- Chạy vòng lặp auto-trigger ngay khi character sẵn sàng
task.spawn(function()
    while alive and not character() do task.wait(0.5) end
    task.wait(1) -- đợi thêm để backpack load xong
    if hitIdReady then return end

    notify("Đang tự đánh lần đầu để lấy hitId...")
    for attempt = 1, 20 do
        if not alive or hitIdReady then break end
        hitIdAttempts = attempt
        autoTriggerFirstAttack()
        task.wait(1.5)
    end

    if hitIdReady then
        notify("✔ Đã bắt được hitId: " .. tostring(realHitId) .. " - Sẵn sàng farm remote!")
    else
        notify("⚠ Chưa bắt được hitId sau 30s. Hãy đánh thường 1 lần bằng tay (hoặc đứng gần quái rồi bật Farm).")
    end
end)

-- ============ KILL LOOP ============
local function kill(model, stillWanted)
    local hum = model:FindFirstChildOfClass("Humanoid")
    local hrp = model:FindFirstChild("HumanoidRootPart")
    if not hum or not hrp then return end
    local function goal()
        if not hrp.Parent then return end
        local above = hrp.Position + Vector3.new(0, CONFIG.hoverHeight, 0)
        local _, _, root = character()
        local look = root and Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z)
        if look and look.Magnitude > 0.1 then return CFrame.lookAt(above, above + look) end
        return CFrame.new(above)
    end
    goalFn = goal
    while alive and stillWanted() and character() and model.Parent and hum.Health > 0 do
        if state.bring then
            for _, m in ipairs(enemiesNear(hrp.Position, CONFIG.bringRadius, model.Name)) do
                local part = m:FindFirstChild("HumanoidRootPart")
                if m ~= model and part and (not isnetworkowner or isnetworkowner(part)) then
                    part.CFrame = hrp.CFrame
                    part.CanCollide = false
                    part.AssemblyLinearVelocity = Vector3.zero
                end
            end
        end
        if arrived(goal()) then
            local tool = equip()
            if tool then
                if hitIdReady then attackSingle(model) end
            elseif os.clock() - noToolAt > 10 then
                noToolAt = os.clock()
                notify("Không có vũ khí loại " .. tostring(state.weapon) .. " trong túi")
            end
        end
        task.wait(attackDelay())
    end
    if hum.Health <= 0 then kills = kills + 1 end
    if goalFn == goal then goalFn = nil end
end

-- ============ QUEST ============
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
        if not q.boss and q.minLevel <= level and (not best or q.minLevel > best.minLevel) then best = q end
    end
    return best
end

local function bossQuestFor(name)
    for _, q in ipairs(quests) do
        if q.boss and baseName(q.mob) == baseName(name) then return q end
    end
end

-- ============ MAIN FARM LOOP ============
task.spawn(function()
    local warned = 0
    local function warnOnce(text)
        if os.clock() - warned > 10 then warned = os.clock() notify(text) end
    end
    while alive do
        local ok, err = pcall(function()
            if not hitIdReady then return end -- chưa có hitId thì chưa farm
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

-- ============ MOB AURA ============
task.spawn(function()
    while alive do
        if state.aura and not farming() and hitIdReady then
            local _, _, root = character()
            local mobs = root and enemiesNear(root.Position, CONFIG.auraRadius)
            if mobs and mobs[1] then
                local tool = equip()
                if tool then attackGroup(mobs) end
            end
        end
        task.wait(math.max(attackDelay(), 0.05))
    end
end)

-- ============ BOSS LIST ============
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

-- ============ UI ============
local screen = workspace.CurrentCamera.ViewportSize
local Window = Fluent:CreateWindow({
    Title = "FlouriteHub Free [  BloxFruit ]",
    SubTitle = "Auto Capture hitId + Remote Attack",
    TabWidth = 120,
    Size = UDim2.fromOffset(
        math.min(520, math.max(420, screen.X - 40)),
        math.min(340, math.max(260, screen.Y - 60))),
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
        if not v then accepted = nil end
    end)
end

Settings:AddSection("Remote Attack")
local remoteStatus = Settings:AddParagraph({ Title = "Trạng thái hitId", Content = "Đang chờ tự đánh lần đầu..." })

Settings:AddSection("Weapon Settings")
Settings:AddDropdown("Weapon", { Title = "Select Weapon", Values = { "Melee", "Sword", "Gun", "Blox Fruit" }, Multi = false, Default = 1 })
    :OnChanged(function(v) state.weapon = v end)

Settings:AddSection("Character Settings")
toggle(Settings, "Buso", "Auto Use Buso", "buso")
toggle(Settings, "Ken", "Auto Use Ken", "ken")

Settings:AddSection("Combat Settings")
local function numberSetting(id, title, key, values)
    local labels = {}
    for i, v in ipairs(values) do labels[i] = tostring(v) end
    Settings:AddDropdown(id, { Title = title, Values = labels, Multi = false, Default = table.find(values, CONFIG[key]) })
        :OnChanged(function(v) CONFIG[key] = tonumber(v) or CONFIG[key] end)
end
numberSetting("Height", "Độ cao", "hoverHeight", { 0, 3, 5, 7, 10, 15, 20, 25, 30, 40, 50 })
numberSetting("Speed", "Tốc độ bay", "tweenSpeed", { 50, 100, 150, 200, 250, 300, 350 })
numberSetting("Aura", "Tầm Aura", "auraRadius", { 20, 30, 40, 50, 60 })
numberSetting("Bring", "Tầm Bring", "bringRadius", { 100, 150, 250, 350 })
Settings:AddDropdown("MeleeMode", { Title = "Tốc độ đánh", Values = { "Normal", "Fast", "Super Fast", "Extremely Fast" }, Multi = false, Default = 2 })
    :OnChanged(function(v) meleeMode = v end)

Settings:AddButton({ Title = "Ép tự đánh lại (tìm hitId)", Callback = function()
    if hitIdReady then
        notify("Đã có hitId rồi: " .. tostring(realHitId))
        return
    end
    autoTriggerFirstAttack()
end })

-- Cập nhật trạng thái hitId liên tục
task.spawn(function()
    while alive do
        local msg
        if hitIdReady then
            msg = "✔ Đã bắt được hitId: " .. tostring(realHitId) .. "\nRemote attack sẵn sàng!"
        else
            msg = "⏳ Đang chờ bắt hitId (lần thử " .. hitIdAttempts .. ")\nScript sẽ tự đánh để lấy hitId..."
        end
        pcall(function() remoteStatus:SetDesc(msg) end)
        task.wait(1)
    end
end)

-- ============ FARM TAB ============
Farm:AddSection("Farm")
toggle(Farm, "Level", "Auto LevelUp", "level")
toggle(Farm, "AtNpc", "Accept Quest at NPC", "atNpc")
toggle(Farm, "Bring", "Bring Mob", "bring")
toggle(Farm, "Aura", "Mob Aura", "aura")
Farm:AddSection("Boss")
Farm:AddDropdown("Boss", { Title = "Select Boss", Values = bossNames(), Multi = false })
    :OnChanged(function(v) state.bossName = v end)
toggle(Farm, "BossFarm", "Auto Farm Boss", "boss")
toggle(Farm, "BossQuest", "Auto Accept Boss Quest", "bossQuest")

-- ============ QUEST DATA TAB ============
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

-- ============ PLAYER TAB ============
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

-- ============ AUTO STATS TAB ============
local StatsTab = Window:AddTab({ Title = "Auto Stats", Icon = "bar-chart" })
local chosen, perStep, autoStats = {}, 1, false
StatsTab:AddDropdown("Stats", { Title = "Select Stats", Values = STAT_ORDER, Multi = true, Default = {} })
    :OnChanged(function(v) chosen = v end)
StatsTab:AddInput("PerStep", { Title = "Total Stats", Default = "1", Numeric = true,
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

-- ============ FLOATING BUTTON ============
local gui = Instance.new("ScreenGui")
gui.Name = "FlouriteToggle"
gui.ResetOnSpawn = false
gui.Parent = gethui and gethui() or player:WaitForChild("PlayerGui")
local button = Instance.new("TextButton")
button.Size = UDim2.fromOffset(48, 48)
button.Position = UDim2.new(0, 10, 0.4, 0)
button.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
button.Text = "FL"
button.TextSize = 20
button.TextColor3 = Color3.fromRGB(96, 205, 255)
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
    if pressedAt and (button.AbsolutePosition - pressedAt).Magnitude > 8 then return end
    local visible = (not Fluent.GUI or Fluent.GUI.Enabled) and (not Window.Root or Window.Root.Visible)
    setMenu(not visible)
end)

-- ============ STOP ============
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
status.Text = "FlouriteHub: 4/4 sẵn sàng!"
task.delay(3, function() statusGui:Destroy() end)

-- Load quest data cuối cùng
task.spawn(function()
    local loaded, gameCount = pcall(loadGameQuests)
    if not loaded then warn("FlouriteHub quest modules: " .. tostring(gameCount)) end
    local useOld = not loaded or gameCount == 0
    notify(useOld and "Không đọc được quest từ game, dùng dữ liệu cũ" or ("Đọc được " .. gameCount .. " quest từ game"))

    local SEA1 = game.PlaceId == 2753915549
    for _, d in ipairs(useOld and SEA1 and DEFAULT_QUESTS or {}) do
        table.insert(quests, { mob = d[1], quest = d[2], index = d[3], minLevel = d[4], pos = d[5], area = d[6], boss = false, default = true })
    end
    for _, d in ipairs(useOld and SEA1 and DEFAULT_BOSS_QUESTS or {}) do
        table.insert(quests, { mob = d[1], quest = d[2], index = d[3], minLevel = 0, pos = d[4], boss = true, default = true })
    end
end)