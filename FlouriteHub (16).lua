local CONFIG = {
    enemyFolder = "Enemies",
    busoMarker = "HasBuso",
    kenAttribute = "KenActive",
    tweenSpeed = 220,
    holdZ = 1, holdX = 1, holdC = 1, holdV = 1, holdF = 0, -- seconds, used when holding is on
    skillCooldown = 10, flyUpHeight = 25, -- cooldown is a setting, the real ones are not read (uncalibrated)
    homeFile = "FlouriteHub_home.json",
    cruiseHeight = 150, -- height for long flights, above the sea and the destination (untuned)
    directRadius = 100, descendGap = 30, -- closer than this flies straight; higher than this comes down vertically
    bringRadius = 250,
    bringBlindRadius = 150, -- used when the executor cannot tell which mobs we own
    bringReach = 12, -- brought mobs this close to the main target are hit with it
    kenFill = Color3.fromRGB(0, 170, 185), kenFillTransparency = 0.45, -- Ken look on the character, by eye
    kenOutline = Color3.fromRGB(255, 255, 255),
    cameraLeash = 6, -- studs beyond the orbit radius before the camera goes back to the character
    masteryHealth = 25, -- switch to the mastery tool at this % of enemy HP
    skillGap = 0.8, skillHold = 0.1, -- seconds between skills, and how long a skill key is held
    skillRest = 1.5, -- back on the main weapon this long after a skill from another weapon (untuned)
    skills = { Melee = { "Z", "X", "C" }, Sword = { "Z", "X" }, Gun = { "Z", "X" },
        ["Blox Fruit"] = { "Z", "X", "C", "V", "F" } },
    multiRadius = 55, -- studs from the character; the range public scripts use, not measured here
    mobDeadzone = 2, -- studs a mob may wobble before the hover point follows it
    hoverHeight = 15,
    orbitRadius = 15, orbitSpeed = 3.75, -- circle around the mob: studs, radians per second
    orbitArrive = 8, -- the goal moves every frame, so "on the circle" needs slack at low FPS
    -- some mobs take no damage until the character has come up to them (untuned values)
    noDamageSeconds = 3, approachSeconds = 1.5, approachDistance = 4,
    interactRadius = 8, -- prompts this close to a mob count as its own
    interactTries = 2, skipSeconds = 60, -- after that many useless visits the mob is left alone for a while
    attackDelay = 0.125, -- 8 hits sent per second
    questFile = "FlouriteHub_quests.json",
    shipwrightRemote = nil, -- UNKNOWN: e.g. { "Name", "Arg" } from FlouriteHub_npc.txt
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
    boss = false, bossQuest = false, weapon = "Melee", bosses = {},
    multi = true, useSkill = false, holdSkill = false, flyRecharge = false,
    fruitM1 = true, portals = true, raceV3 = false, raceV4 = false, skillKinds = {}, skillKeys = { Z = true, X = true, C = true, V = true } }

local Remotes = ReplicatedStorage:WaitForChild("Remotes", 10)
local CommF = Remotes and Remotes:FindFirstChild("CommF_")
local CommE = Remotes and Remotes:FindFirstChild("CommE")

-- ============ REMOTE ATTACK SETUP ============
-- Remote names, argument layouts and the hitId formula come from public scripts, NOT verified on the current build.
local Modules = ReplicatedStorage:WaitForChild("Modules", 10)
local Net = Modules and Modules:WaitForChild("Net", 10)
local RegisterAttack = Net and Net:WaitForChild("RE/RegisterAttack", 10)
local RegisterHit = Net and Net:FindFirstChild("RE/RegisterHit") -- may be absent: the hidden remote replaces it

local function notify(text)
    pcall(function()
        Fluent:Notify({ Title = "FlouriteHub", Content = text, Duration = 5 })
    end)
end

--<hitid>
-- Same formula as public scripts: UserId chars 2-4 + hex chars 1-5 of the combat thread address. NOT verified on the current build.
local function computeHitId(send)
    local read = getupvalues or (debug and debug.getupvalues)
    if not send then return nil, "chưa tìm thấy SendHitsToServer" end
    if not read then return nil, "executor không có getupvalues" end
    local ok, upvalues = pcall(read, send)
    if not ok or type(upvalues) ~= "table" then return nil, "không đọc được upvalue" end
    local thread = upvalues[1]
    if type(thread) ~= "thread" then
        thread = nil
        for _, value in pairs(upvalues) do
            if type(value) == "thread" then
                if thread then return nil, "có nhiều thread trong upvalue" end
                thread = value
            end
        end
    end
    if not thread then return nil, "không có thread trong upvalue" end
    local userPart = tostring(player.UserId):sub(2, 4)
    local threadPart = tostring(thread):sub(11, 15)
    if #userPart ~= 3 or not threadPart:match("^%x%x%x%x%x$") then
        return nil, "định dạng lạ: " .. tostring(thread)
    end
    -- second variant seen in another script: the last 5 characters instead of the first 5 hex digits
    local tailPart = tostring(thread):sub(-5)
    local tail = tailPart:match("^%x%x%x%x%x$") and tailPart ~= threadPart and userPart .. tailPart or nil
    return userPart .. threadPart, nil, tail
end

local gcSend, gcNextScan = nil, 0
local function findSendHits()
    if getrenv then
        local ok, send = pcall(function() return getrenv()._G.SendHitsToServer end)
        if ok and type(send) == "function" then return send end
    end
    if getsenv then
        local scripts = player:FindFirstChild("PlayerScripts")
        for _, child in ipairs(scripts and scripts:GetChildren() or {}) do
            if child:IsA("LocalScript") then
                local ok, send = pcall(function() return getsenv(child)._G.SendHitsToServer end)
                if ok and type(send) == "function" then return send end
            end
        end
    end
    -- last resort: search live functions by name, at most every 30 s because it is slow
    local info = (debug and debug.getinfo) or getinfo
    if gcSend or not getgc or not info or os.clock() < gcNextScan then return gcSend end
    gcNextScan = os.clock() + 30
    pcall(function()
        for _, f in ipairs(getgc()) do
            if type(f) == "function" then
                local ok, data = pcall(info, f)
                if ok and data and data.name == "SendHitsToServer" and computeHitId(f) then
                    gcSend = f
                    break
                end
            end
        end
    end)
    return gcSend
end
--</hitid>

-- The game may create these after this script starts, so they are re-read while running
local sendHits, computedHitId, hitIdProblem, tailHitId
local function refreshSources()
    sendHits = findSendHits()
    computedHitId, hitIdProblem, tailHitId = computeHitId(sendHits)
end
refreshSources()

--<wrapped>
-- Captured on the live build: the hit goes through an unnamed nil-parented RemoteEvent as
-- (XOR("RE/RegisterHit", key), number, part, {}, nil, hitId). key was 4 in that capture.
local HIT_NAME = "RE/RegisterHit"
local function xorText(text, key)
    local out = {}
    for i = 1, #text do out[i] = string.char(bit32.bxor(string.byte(text, i), key)) end
    return table.concat(out)
end
local function hitNameKey(text)
    if type(text) ~= "string" or #text ~= #HIT_NAME then return nil end
    local key = bit32.bxor(string.byte(text, 1), string.byte(HIT_NAME, 1))
    if xorText(text, key) == HIT_NAME then return key end
end
-- Key rotation recalled from public scripts, NOT confirmed: used only after it predicts two different captured keys.
local function formulaKey(serverTime) return math.floor(serverTime / 10 % 10) + 1 end
local function noteKey(c, key, serverTime)
    if formulaKey(serverTime) ~= key then
        c.misses = c.misses + 1
    elseif not c.seen[key] then
        c.seen[key] = true
        c.matches = c.matches + 1
    end
end
local function formulaTrusted(c) return c.matches >= 2 and c.misses == 0 end
--</wrapped>

-- Capture what the game itself sends. Installed once per session, survives re-execution.
env.FlouriteCapture2 = env.FlouriteCapture2 or { seen = {}, matches = 0, misses = 0 }
local capture = env.FlouriteCapture2
capture.remote = RegisterHit
-- without checkcaller our own calls would be recorded as the game's
if RegisterAttack and checkcaller and not capture.installed then
    local wrap = newcclosure or function(f) return f end
    -- plain function calls only: a ':' call in here would overwrite getnamecallmethod()
    local serverTime = workspace.GetServerTimeNow
    local function record(self, name, number, _, id4, _, id6)
        if self == capture.remote then
            if type(id4) == "string" then capture.id = id4 end
            return
        end
        local key = hitNameKey(name)
        if key and type(number) == "number" and type(id6) == "string" then
            local now = serverTime(workspace)
            noteKey(capture, key, now)
            capture.id = id6
            capture.wrapped = { remote = self, name = name, number = number, id = id6, key = key, at = os.clock() }
        end
    end
    local hooked = false
    if hookmetamethod and getnamecallmethod then
        hooked = pcall(function()
            local original
            original = hookmetamethod(game, "__namecall", wrap(function(self, ...)
                if not checkcaller() and getnamecallmethod() == "FireServer" then record(self, ...) end
                return original(self, ...)
            end))
        end)
    end
    if hookfunction then
        -- covers calls made as remote.FireServer(remote, ...), which skip __namecall
        local ok = pcall(function()
            local original
            original = hookfunction(RegisterAttack.FireServer, wrap(function(self, ...)
                if not checkcaller() then record(self, ...) end
                return original(self, ...)
            end))
        end)
        hooked = hooked or ok
    end
    capture.installed = hooked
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
-- Sea 1 values from github.com/hovtrung20052008-bot/Bloxfruit (game_data.lua), NOT verified on the current build.
-- { mob, quest, index, level, NPC position, spawn position }
local DEFAULT_QUESTS = {
    {"Bandit","BanditQuest1",1,1,{1060,17,1547},{1145,17,1634}},
    {"Monkey","JungleQuest",1,10,{-1601,37,153},{-1448,67,11}},
    {"Gorilla","JungleQuest",2,15,{-1601,37,153},{-1142,40,-515}},
    {"Pirate","BuggyQuest1",1,30,{-1140,5,3829},{-1201,14,3915}},
    {"Brute","BuggyQuest1",2,40,{-1140,5,3829},{-1147,15,4305}},
    {"Desert Bandit","DesertQuest",1,60,{897,7,4388},{924,7,4481}},
    {"Desert Officer","DesertQuest",2,75,{897,7,4388},{1580,10,4366}},
    {"Snow Bandit","SnowQuest",1,90,{1386,87,-1298},{1354,106,-1392}},
    {"Snowman","SnowQuest",2,100,{1386,87,-1298},{1201,144,-1550}},
    {"Chief Petty Officer","MarineQuest2",1,120,{-5035,29,4324},{-4881,23,4273}},
    {"Sky Bandit","SkyQuest",1,150,{-4821,937,-1152},{-5157,281,-917}},
    {"Dark Master","SkyQuest",2,175,{-4821,937,-1152},{-5207,505,-348}},
    {"Prisoner","PrisonerQuest",1,190,{5308,2,474},{5098,1,474}},
    {"Dangerous Prisoner","PrisonerQuest",2,210,{5308,2,474},{5432,1,691}},
    {"Toga Warrior","ColosseumQuest",1,250,{-1576,8,-2985},{-1820,51,-2743}},
    {"Gladiator","ColosseumQuest",2,275,{-1576,8,-2985},{-1292,56,-3339}},
    {"Military Soldier","MagmaQuest",1,300,{-5316,12,8517},{-5411,11,8454}},
    {"Military Spy","MagmaQuest",2,325,{-5316,12,8517},{-5802,86,8828}},
    {"Fishman Warrior","FishmanQuest",1,375,{61123,19,1569},{60716,25,1285}},
    {"Fishman Commando","FishmanQuest",2,400,{61123,19,1569},{61873,25,1464}},
    {"God's Guard","SkyExp1Quest",1,450,{-4309,1086,-556},{-4235,1089,-267}},
    {"Shanda","SkyExp1Quest",2,475,{-5949,5468,2087},{-6040,5468,1734}},
    {"Royal Squad","SkyExp2Quest",1,525,{-7034,5590,1353},{-6690,5551,1318}},
    {"Royal Soldier","SkyExp2Quest",2,550,{-7034,5590,1353},{-7176,5541,947}},
    {"Galley Pirate","FountainQuest",1,625,{5255,39,4050},{5551,78,3930}},
    {"Galley Captain","FountainQuest",2,650,{5255,39,4050},{5441,78,4950}},
}
local DEFAULT_BOSS_QUESTS = {
    {"The Gorilla King","JungleQuest",3,NPC.jungle}, {"Bobby","BuggyQuest1",3,NPC.buggy},
    {"Yeti","SnowQuest",3,NPC.snow}, {"Vice Admiral","MarineQuest2",2,NPC.marine},
    {"Magma General","MagmaQuest",3,NPC.magma}, {"Sky Warlord","SkyExp1Quest",3,NPC.shanda},
    {"Lightning God","SkyExp2Quest",3,NPC.skyexp2}, {"Cyborg","FountainQuest",3,NPC.fountain},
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
                if mob and not pos then
                    for _, d in ipairs(DEFAULT_QUESTS) do
                        if d[1] == mob then pos = Vector3.new(d[5][1], d[5][2], d[5][3]) end
                    end
                end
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

local function farming() return state.level or state.boss or state.extra or state.home end

-- ============ UNDERWATER CITY PORTAL ============
-- The city sits far out on X and is reached through the whirlpool. Part names and fallback
-- positions come from a public script (hovtrung20052008-bot/Bloxfruit), not verified here.
local UNDERWATER_X = 50000
--<portal>
local function portalNeeded(fromX, toX)
    if toX > UNDERWATER_X and fromX < UNDERWATER_X then return "Entrance" end
    if toX < UNDERWATER_X and fromX > UNDERWATER_X then return "Exit" end
end
--</portal>
local PORTAL_FALLBACK = { Entrance = Vector3.new(4050, -2, -1814), Exit = Vector3.new(61170, -2, 1953) }
local function portalTarget(side)
    local map = workspace:FindFirstChild("Map")
    local spawns = map and map:FindFirstChild("TeleportSpawn")
    local part = spawns and spawns:FindFirstChild(side)
    if part and not part:IsA("BasePart") then
        local touch = part:FindFirstChildWhichIsA("TouchTransmitter", true)
        part = touch and touch.Parent
    end
    if part and part:IsA("BasePart") then return part.Position, part end
    return PORTAL_FALLBACK[side]
end

-- "requestEntrance" teleport points (Sea 1 only). They match between a public script and the
-- user's screenshots of another one; Exit is from the public script alone. Not measured in game.
-- 85211729168715 (Sea 1) and 100117331123089 (Sea 3) come from github.com/vez2/nevahub, not measured here.
local IN_SEA1 = game.PlaceId == 2753915549 or game.PlaceId == 85211729168715 or game.PlaceId == 127888232241302
local ENTRANCE_REQUEST = {
    Entrance = Vector3.new(61163.85, 11.68, 1819.78), Exit = Vector3.new(3864.69, 6.74, -1926.21),
    SkyUp = Vector3.new(-7894.62, 5547.14, -380.29), SkyDown = Vector3.new(-4607.82, 872.54, -1667.56),
}
--<sky>
local UPPER_SKY_Y = 4000
local function skyNeeded(fromY, toY)
    if toY > UPPER_SKY_Y and fromY < UPPER_SKY_Y then return "SkyUp" end
    if toY < UPPER_SKY_Y and fromY > UPPER_SKY_Y then return "SkyDown" end
end
--</sky>
-- Sea 2 and Sea 3 points, from the user's screenshot of another script (marked unmeasured there).
-- All but the -6508 one also appear in github.com/ntcong01012000-sudo/y. Not measured in game.
local SEA_ENTRANCES = {
    [79091703265657] = { Vector3.new(923.21, 126.98, 32852.83), Vector3.new(-6508.56, 89.03, -132.84) },
    [7449423635] = { Vector3.new(-12471.17, 374.94, -7551.68), Vector3.new(-5072.08, 314.54, -3151.11),
        Vector3.new(5643.45, 1013.09, -340.51) },
}
SEA_ENTRANCES[4442272183] = SEA_ENTRANCES[79091703265657]
SEA_ENTRANCES[100117331123089] = SEA_ENTRANCES[7449423635]
local ENTRANCE_GAIN = 2000 -- studs a portal must save over flying straight
--<entrance>
local function bestEntrance(list, from, to, gain)
    local best, bestLeft = nil, (from - to).Magnitude - gain
    for _, point in ipairs(list or {}) do
        local left = (point - to).Magnitude
        if left < bestLeft then best, bestLeft = point, left end
    end
    return best
end
--</entrance>
local requestedAt, portalSince = 0, nil
local function requestPoint(point)
    if not CommF or os.clock() - requestedAt < 5 then return end
    requestedAt = os.clock()
    task.spawn(pcall, function() CommF:InvokeServer("requestEntrance", point) end)
end
local function requestEntrance(side)
    if IN_SEA1 then requestPoint(ENTRANCE_REQUEST[side]) end
end

--<flight>
-- Where to head this frame. Straight lines between two low points skim the sea and cut through lava,
-- so long trips go up, across, and only then down.
local function flightPoint(from, to, cruise, directRadius, descendGap)
    local flat = Vector3.new(to.X - from.X, 0, to.Z - from.Z).Magnitude
    if flat <= directRadius then
        if flat > 5 and from.Y - to.Y > descendGap then return Vector3.new(to.X, from.Y, to.Z) end
        return to
    end
    local height = math.max(from.Y, to.Y, 0)
    local wanted = math.max(to.Y, 0) + cruise
    if height < wanted - 1 then return Vector3.new(from.X, wanted, from.Z) end
    return Vector3.new(to.X, from.Y, to.Z)
end
--</flight>

-- ============ FOLLOWER ============
local goalFn
local camFocus -- centre of the circle while fighting; nil = follow the character
local camPart, savedModes
local camCenter, camBlend = nil, 0
local onDefeat -- assigned once the toggles exist
local flightLook -- horizontal facing locked for the whole flight so the character never turns
local faceAt -- set while walking up to a mob: face this point instead
local follower = RunService.Heartbeat:Connect(function(dt)
    if not farming() then goalFn, flightLook = nil, nil return end
    local _, _, root = character()
    if not root then
        local c = player.Character
        local hum = c and c:FindFirstChildOfClass("Humanoid")
        if hum and hum.Health <= 0 and onDefeat then onDefeat() end
        return
    end
    if not goalFn then return end
    local goal = goalFn()
    if not goal then return end
    if not flightLook then
        local look = root.CFrame.LookVector
        local flat = Vector3.new(look.X, 0, look.Z)
        flightLook = flat.Magnitude > 0.1 and flat.Unit or Vector3.new(0, 0, -1)
    end
    local target = goal.Position
    local side = portalNeeded(root.Position.X, target.X)
    if side then
        local position, part = portalTarget(side)
        target = position
        if (root.Position - position).Magnitude < 6 then
            -- the whirlpool comes first; ask the server only if touching it does nothing
            portalSince = portalSince or os.clock()
            if os.clock() - portalSince > 5 then requestEntrance(side) end
            -- dip in and out of the whirlpool so the touch registers
            target = position + Vector3.new(0, math.sin(os.clock() * 6) * 4, 0)
            if part and firetouchinterest then
                firetouchinterest(root, part, 0)
                firetouchinterest(root, part, 1)
            end
        end
    end
    if not side then
        portalSince = nil
        local sky = state.portals and IN_SEA1 and skyNeeded(root.Position.Y, target.Y)
        if sky then requestEntrance(sky) end -- flying straight there continues meanwhile
        local point = state.portals and bestEntrance(SEA_ENTRANCES[game.PlaceId], root.Position, target, ENTRANCE_GAIN)
        if point then requestPoint(point) end
    end
    -- the underwater city has no open sky above it, so flights inside it stay direct
    local point = target
    if not (root.Position.X > UNDERWATER_X and target.X > UNDERWATER_X) then
        point = flightPoint(root.Position, target, CONFIG.cruiseHeight, CONFIG.directRadius, CONFIG.descendGap)
    end
    local delta = point - root.Position
    local step = CONFIG.tweenSpeed * dt
    local pos = delta.Magnitude <= step and point or root.Position + delta.Unit * step
    local look = flightLook
    if faceAt then
        local to = Vector3.new(faceAt.X - pos.X, 0, faceAt.Z - pos.Z)
        if to.Magnitude > 0.1 then look = to.Unit end
    end
    root.CFrame = CFrame.lookAt(pos, pos + look)
    root.AssemblyLinearVelocity = Vector3.zero
    root.AssemblyAngularVelocity = Vector3.zero
end)

local function arrived(goal, slack)
    local _, _, root = character()
    return root ~= nil and goal ~= nil and (root.Position - goal.Position).Magnitude < (slack or 3)
end

local beat = os.clock() -- last sign of life from the farm loop
local function moveTo(cf, stillWanted)
    local mine = function() return cf end
    goalFn, camFocus, faceAt = mine, nil, nil
    while alive and stillWanted() and goalFn == mine and character() do
        beat = os.clock()
        if arrived(cf) then return true end
        RunService.Heartbeat:Wait()
    end
    return false
end

-- ============ NOCLIP ============
local holding, hover = false, nil
local savedOcclusion
local function release()
    if not holding then return end
    holding = false
    local c = player.Character
    local root = c and c:FindFirstChild("HumanoidRootPart")
    local hum = c and c:FindFirstChildOfClass("Humanoid")
    if root then root.CanCollide = true end
    if hum then hum.AutoRotate = true end
    if hover then hover:Destroy() hover = nil end
    local camera = workspace.CurrentCamera
    if camera and hum then camera.CameraSubject = hum end
    if camPart then camPart:Destroy() camPart = nil end
    camFocus, camCenter, camBlend = nil, nil, 0
    if savedModes then
        pcall(function()
            player.DevTouchCameraMovementMode = savedModes[1]
            player.DevComputerCameraMovementMode = savedModes[2]
        end)
        savedModes = nil
    end
    if savedOcclusion then
        pcall(function() player.DevCameraOcclusionMode = savedOcclusion end)
        savedOcclusion = nil
    end
end
local stepped = RunService.Stepped:Connect(function()
    if not farming() then release() return end
    local c, hum, root = character()
    if not c then return end
    if not holding then
        holding = true
        -- the Follow mode (default on touch) swings the camera round as the character moves
        pcall(function()
            savedModes = { player.DevTouchCameraMovementMode, player.DevComputerCameraMovementMode }
            player.DevTouchCameraMovementMode = Enum.DevTouchCameraMovementMode.Classic
            player.DevComputerCameraMovementMode = Enum.DevComputerCameraMovementMode.Classic
        end)
        -- the default Zoom mode yanks the camera in and out while flying through terrain
        pcall(function()
            savedOcclusion = player.DevCameraOcclusionMode
            player.DevCameraOcclusionMode = Enum.DevCameraOcclusionMode.Invisicam
        end)
    end
    hum.AutoRotate = false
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
end)

--<camera>
-- The camera is always derived from the character. The orbit centre only steadies the view while the
-- character really is next to it, so a stale or distant target can never pull the camera away.
local function cameraStep(body, focus, center, blend, leash, dt)
    if focus and (focus - body).Magnitude <= leash then
        center, blend = focus, math.min(1, blend + dt * 4)
    elseif center and (center - body).Magnitude <= leash then
        blend = math.max(0, blend - dt * 4)
    else
        center, blend = nil, 0
    end
    return center and body:Lerp(center, blend) or body, center, blend
end
--</camera>

local cameraLink = RunService.RenderStepped:Connect(function(dt)
    if not holding then return end
    local _, _, root = character()
    local camera = workspace.CurrentCamera
    if not root or not camera then return end
    local target
    target, camCenter, camBlend = cameraStep(root.Position, camFocus, camCenter, camBlend,
        CONFIG.orbitRadius + CONFIG.cameraLeash, dt)
    target = target + Vector3.new(0, 1.5, 0)
    if not camPart or not camPart.Parent then
        camPart = Instance.new("Part")
        camPart.Anchored, camPart.CanCollide, camPart.Transparency = true, false, 1
        camPart.CanQuery, camPart.CanTouch = false, false
        camPart.Size = Vector3.new(1, 1, 1)
        camPart.Position = target
        camPart.Parent = workspace
    end
    camPart.Position = target
    if camera.CameraSubject ~= camPart then camera.CameraSubject = camPart end
end)

-- ============ WEAPON ============
local function equip()
    local c, hum = character()
    local wanted = state.override or state.weapon
    if not c or not wanted then return end
    local held = c:FindFirstChildOfClass("Tool")
    if held and held.ToolTip == wanted then return held end
    for _, tool in ipairs(player.Backpack:GetChildren()) do
        if tool:IsA("Tool") and tool.ToolTip == wanted then
            hum:EquipTool(tool)
            local event = tool:FindFirstChild("EquipEvent")
            if event then event:FireServer(true) end
            return tool
        end
    end
end

-- ============ ENEMY SEARCH ============
--<spots>
local function mobKey(name)
    return (string.lower(name):gsub("%s*%[.*$", ""):match("^%s*(.-)%s*$"))
end

local lastSeen = {} -- mobKey -> position where a living one was last found
local skipped = setmetatable({}, { __mode = "k" }) -- model -> time until which it is left alone

-- Candidate places to fly to when no mob is loaded around the character.
-- workspace._WorldOrigin.EnemySpawns comes from public scripts, NOT verified on the current build.
local function mobSpots(q)
    local key, spots = mobKey(q.mob), {}
    local function add(pos)
        if not pos then return end
        for _, other in ipairs(spots) do
            if (other - pos).Magnitude < 30 then return end
        end
        table.insert(spots, pos)
    end
    add(lastSeen[key])
    local origin = workspace:FindFirstChild("_WorldOrigin")
    local spawns = origin and origin:FindFirstChild("EnemySpawns")
    for _, container in ipairs({ spawns, ReplicatedStorage }) do
        for _, m in ipairs(container:GetChildren()) do
            if mobKey(m.Name) == key then
                local part = m:IsA("Model") and m:FindFirstChild("HumanoidRootPart")
                add(toVector(part or m))
            end
        end
    end
    local area = q.area
    for _, d in ipairs(DEFAULT_QUESTS) do
        if not area and mobKey(d[1]) == key then area = d[6] end
    end
    if area then add(Vector3.new(area[1], area[2], area[3])) end
    return spots
end

--</spots>

local function findEnemy(name)
    local folder = workspace:FindFirstChild(CONFIG.enemyFolder)
    local _, _, root = character()
    if not folder or not root then return end
    local best, bestDist = nil, math.huge
    for _, m in ipairs(folder:GetChildren()) do
        local hum = m:FindFirstChildOfClass("Humanoid")
        local hrp = m:FindFirstChild("HumanoidRootPart")
        if mobKey(m.Name) == mobKey(name) and hum and hrp and hum.Health > 0
            and os.clock() >= (skipped[m] or 0) then
            local d = (hrp.Position - root.Position).Magnitude
            if d < bestDist then best, bestDist = m, d end
        end
    end
    if best then lastSeen[mobKey(name)] = best.HumanoidRootPart.Position end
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
            and os.clock() >= (skipped[m] or 0)
            and (not name or mobKey(m.Name) == mobKey(name)) then
            table.insert(list, m)
        end
    end
    return list
end

-- ============ MULTI-METHOD ATTACK ============
local kills = 0
local noToolAt = 0


local METHODS = { "send", "wrapped", "captured", "computed", "tail", "bare" }
local METHOD_LABELS = { send = "SendHitsToServer", wrapped = "Remote ẩn", computed = "hitId tính toán",
    tail = "hitId tính toán (đuôi)", captured = "hitId bắt được", bare = "Không hitId" }

local function usable(name)
    local weapon = state.override or state.weapon
    if weapon ~= "Melee" and weapon ~= "Sword" then return false end
    if not RegisterAttack then return false end
    if name == "wrapped" then return capture.wrapped ~= nil end
    if name ~= "send" and not RegisterHit then return false end
    if name == "send" then return sendHits ~= nil end
    if name == "computed" then return computedHitId ~= nil end
    if name == "captured" then return capture.id ~= nil end
    if name == "tail" then return tailHitId ~= nil end
    return true
end

--<selector>
-- A remote call never errors when the server ignores it, so only the target's HP proves a method works.
local TRIAL_SECONDS, SETTLE_SECONDS, STALE_SECONDS = 2, 0.5, 4
local selector = { index = 0, locked = false, since = 0, lastDamage = 0, seen = -100, health = 0 }
local function pickMethod(s, canUse, model, health, now)
    if now - s.seen > 1 then s.since, s.lastDamage = now, now end -- pause: do not count it
    if s.name and s.model == model and health < s.health and now - s.since >= SETTLE_SECONDS then
        s.locked, s.lastDamage = true, now
    end
    s.seen, s.model, s.health = now, model, health
    local drop = not s.name or not canUse(s.name)
    if s.locked then
        drop = drop or now - s.lastDamage > STALE_SECONDS
    else
        drop = drop or now - s.since >= TRIAL_SECONDS
    end
    if drop then
        s.name, s.locked = nil, false
        for _ = 1, #METHODS do
            s.index = s.index % #METHODS + 1
            if canUse(METHODS[s.index]) then
                s.name, s.since, s.lastDamage = METHODS[s.index], now, now
                break
            end
        end
    end
    return s.name
end
--</selector>

local attackError, noMethodAt, errorShownAt = nil, 0, 0
-- targets: enemy models, the first one is the primary target
local function attack(targets)
    local hits, firstPart, firstModel = {}, nil, nil
    for _, m in ipairs(targets) do
        -- the captured hits target limbs
        local p = m:FindFirstChild("LeftLowerArm") or m:FindFirstChild("LeftLowerLeg")
            or m:FindFirstChild("Head") or m:FindFirstChild("HumanoidRootPart")
        if p then
            table.insert(hits, { m, p })
            if not firstPart then firstPart, firstModel = p, m end
        end
    end
    local hum = firstModel and firstModel:FindFirstChildOfClass("Humanoid")
    if not hum then return false end

    -- the other methods are only a fallback for when SendHitsToServer cannot be found
    local method = usable("send") and "send" or pickMethod(selector, usable, firstModel, hum.Health, os.clock())
    if not method then
        if os.clock() - noMethodAt > 10 then
            noMethodAt = os.clock()
            notify("Chưa đánh được: không tìm thấy SendHitsToServer, hoặc vũ khí không phải Melee/Sword")
        end
        return false
    end

    local ok, err = pcall(function()
        RegisterAttack:FireServer(0.5, 1) -- arguments as captured from the game
        if method == "send" then
            sendHits(firstPart, hits)
        elseif method == "wrapped" then
            local w = capture.wrapped
            local name = w.name
            if formulaTrusted(capture) then name = xorText(HIT_NAME, formulaKey(workspace:GetServerTimeNow())) end
            local extra = {}
            for i = 2, #hits do extra[#extra + 1] = hits[i] end
            w.remote:FireServer(name, w.number, firstPart, extra, nil, w.id)
        elseif method == "computed" then
            RegisterHit:FireServer(firstPart, hits, nil, computedHitId)
        elseif method == "tail" then
            RegisterHit:FireServer(firstPart, hits, nil, tailHitId)
        elseif method == "captured" then
            RegisterHit:FireServer(firstPart, hits, nil, capture.id)
        else
            RegisterHit:FireServer(firstPart, #targets > 1 and hits or {})
        end
    end)
    attackError = not ok and (METHOD_LABELS[method] .. ": " .. tostring(err)) or nil
    return ok
end

-- ============ BASIC ATTACK AND SKILLS ============
-- Fruit and gun calls come from public scripts, not measured here. Tool:Activate() is the fallback.
local function basicAttack(held, kind, models)
    local parts = {}
    for _, m in ipairs(models) do
        local p = m:FindFirstChild("HumanoidRootPart")
        if p then table.insert(parts, p) end
    end
    local _, _, root = character()
    if not parts[1] or not root then return false end
    local aim = parts[1].Position
    env.FlouriteAim = aim
    local ok, err = pcall(function()
        if kind == "Gun" then
            local own = held.Name == "Skull Guitar" and held:FindFirstChild("RemoteEvent")
            local shoot = Net and Net:FindFirstChild("RE/ShootGunEvent")
            if own then
                own:FireServer("TAP", aim)
            elseif shoot then
                shoot:FireServer(aim, parts)
            else
                held:Activate()
            end
        else
            local click = held:FindFirstChild("LeftClickRemote")
            if click then
                click:FireServer((aim - root.Position).Unit, 1, true)
                click:FireServer(false)
            else
                held:Activate()
            end
        end
    end)
    attackError = not ok and (kind .. ": " .. tostring(err)) or nil
    return ok
end

--<recharge>
-- true when every chosen skill of every weapon in hand was pressed within the cooldown
local function recharging(pressed, kinds, keys, skills, now, cooldown)
    local any = false
    for kind in pairs(kinds) do
        for _, key in ipairs(skills[kind] or {}) do
            if keys[key] then
                local at = pressed[kind .. key]
                if not at or now - at >= cooldown then return false end
                any = true
            end
        end
    end
    return any
end
--</recharge>
local skillAt, skillIndex, pressedSkills = 0, {}, {}
-- there is no common skill remote, so skills go through the game's own keys
local function useSkill(kind)
    local keys = {}
    for _, key in ipairs(CONFIG.skills[kind] or {}) do
        if state.skillKeys[key] then table.insert(keys, key) end
    end
    if not keys[1] or os.clock() < skillAt then return end
    if game:GetService("UserInputService"):GetFocusedTextBox() then return end
    skillIndex[kind] = (skillIndex[kind] or 0) % #keys + 1
    local name = keys[skillIndex[kind]]
    local hold = state.holdSkill and CONFIG["hold" .. name] or CONFIG.skillHold
    skillAt = os.clock() + math.max(CONFIG.skillGap, hold + 0.3)
    pressedSkills[kind .. name] = os.clock()
    local key = Enum.KeyCode[name]
    local ok, err = pcall(function()
        local input = game:GetService("VirtualInputManager")
        input:SendKeyEvent(true, key, false, game)
        -- scheduled separately: cancelling the farm thread must not leave the key held
        task.delay(hold, function() input:SendKeyEvent(false, key, false, game) end)
    end)
    if not ok then attackError = "Không bấm được chiêu: " .. tostring(err) end
    return hold
end

--<cast>
-- Which weapon is casting right now (nil = fight with the main one). The chosen weapons take turns and
-- stay equipped for the whole cast, because swapping tools would cancel the skill.
local SKILL_ORDER = { "Melee", "Sword", "Gun", "Blox Fruit" }
local function castStep(cast, now, chosen, main)
    if cast.kind and now >= cast.untilAt then cast.kind = nil end
    if not cast.kind and now >= (cast.nextAt or 0) then
        for _ = 1, #SKILL_ORDER do
            cast.index = (cast.index or 0) % #SKILL_ORDER + 1
            local kind = SKILL_ORDER[cast.index]
            if chosen[kind] then
                cast.kind, cast.pressed = kind, false
                cast.pressAt, cast.untilAt = now + 0.2, now + 0.2 + CONFIG.skillGap
                cast.nextAt = cast.untilAt + (kind == main and 0 or CONFIG.skillRest)
                break
            end
        end
    end
    return cast.kind
end
--</cast>

-- ============ BRING ============
-- Runs every frame: a mob moved only once per attack walks back before the next hit lands.
local bringTarget, gatherPoint -- the main target model and the spot the others are pulled to
local brought = {} -- model -> { hum, walk, jump }

local function releaseBrought()
    for _, saved in pairs(brought) do
        pcall(function()
            if saved.hum.Health > 0 then saved.hum.WalkSpeed, saved.hum.JumpPower = saved.walk, saved.jump end
        end)
    end
    brought = {}
end

local function hold(model, part, hum, point)
    if not brought[model] then brought[model] = { hum = hum, walk = hum.WalkSpeed, jump = hum.JumpPower } end
    hum.WalkSpeed, hum.JumpPower = 0, 0
    for _, p in ipairs(model:GetDescendants()) do
        if p:IsA("BasePart") then p.CanCollide = false end
    end
    part.CFrame = CFrame.new(point)
    part.AssemblyLinearVelocity = Vector3.zero
    part.AssemblyAngularVelocity = Vector3.zero
end

local function bringStep()
    if not state.bring or not farming() then
        gatherPoint = nil
        if next(brought) then releaseBrought() end
        return
    end
    local primary = bringTarget
    local root = primary and primary:FindFirstChild("HumanoidRootPart")
    if not root or not character() then return end
    -- widely used in public scripts; some executors ignore it
    if sethiddenproperty then pcall(sethiddenproperty, player, "SimulationRadius", math.huge) end
    if not gatherPoint or (root.Position - gatherPoint).Magnitude > 6 then gatherPoint = root.Position end
    local radius = isnetworkowner and CONFIG.bringRadius or math.min(CONFIG.bringRadius, CONFIG.bringBlindRadius)
    for _, m in ipairs(enemiesNear(gatherPoint, radius, primary.Name)) do
        local part = m:FindFirstChild("HumanoidRootPart")
        local hum = m:FindFirstChildOfClass("Humanoid")
        -- moving a mob we do not own only moves our copy of it, and hits on that copy are lost
        if not isnetworkowner or isnetworkowner(part) then hold(m, part, hum, gatherPoint) end
    end
    for m in pairs(brought) do
        if not m.Parent then brought[m] = nil end
    end
end
local bringLink = RunService.Heartbeat:Connect(function()
    local ok, err = pcall(bringStep)
    if not ok then warn("FlouriteHub bring: " .. tostring(err)) end
end)

-- ============ KILL LOOP ============
local function attackList(model)
    local list = { model }
    local root = model:FindFirstChild("HumanoidRootPart")
    if not root then return list end
    local _, _, body = character()
    local centre, radius
    if state.multi and body then
        centre, radius = body.Position, CONFIG.multiRadius
    elseif state.bring then
        centre, radius = root.Position, CONFIG.bringReach
    else
        return list
    end
    for _, m in ipairs(enemiesNear(centre, radius, model.Name)) do
        if m ~= model then table.insert(list, m) end
    end
    return list
end

-- Some mobs only take damage after being confronted (Update 30 wikis: the three "special" prisoners,
-- "Confront prisoner before attacking"). What exactly has to be triggered is NOT known for this build,
-- so every prompt or click detector on or right next to the mob is tried.
local function triggersOf(model, nearby)
    local found, seen = {}, {}
    local function add(object)
        for _, d in ipairs(object:GetDescendants()) do
            if not seen[d] and ((d:IsA("ProximityPrompt") and d.Enabled) or d:IsA("ClickDetector")) then
                seen[d] = true
                table.insert(found, d)
            end
        end
    end
    add(model)
    local root = nearby and model:FindFirstChild("HumanoidRootPart")
    if root then
        local own = player.Character
        pcall(function()
            for _, part in ipairs(workspace:GetPartBoundsInRadius(root.Position, CONFIG.interactRadius)) do
                if not (own and part:IsDescendantOf(own)) then add(part) end
            end
        end)
    end
    return found
end

local function interact(model)
    for _, d in ipairs(triggersOf(model, true)) do
        if d:IsA("ProximityPrompt") and fireproximityprompt then pcall(fireproximityprompt, d) end
        if d:IsA("ClickDetector") and fireclickdetector then pcall(fireclickdetector, d) end
    end
end

-- written when a mob is given up on, so the real trigger can be identified
local function dumpMob(model)
    if not writefile then return end
    pcall(function()
        local lines = { "mob: " .. model:GetFullName() }
        for key, value in pairs(model:GetAttributes()) do table.insert(lines, "attribute " .. key .. " = " .. tostring(value)) end
        for _, d in ipairs(model:GetDescendants()) do
            if not d:IsA("BasePart") and #lines < 300 then
                table.insert(lines, d.ClassName .. " " .. d:GetFullName())
            end
        end
        for _, d in ipairs(triggersOf(model, true)) do
            table.insert(lines, "trigger " .. d.ClassName .. " " .. d:GetFullName()
                .. (d:IsA("ProximityPrompt") and (" action=" .. d.ActionText .. " object=" .. d.ObjectText) or ""))
        end
        local gui = player:FindFirstChild("PlayerGui")
        for _, d in ipairs(gui and gui:GetDescendants() or {}) do
            if (d:IsA("TextLabel") or d:IsA("TextButton")) and d.Visible and d.Text ~= "" and #lines < 700 then
                table.insert(lines, "screen " .. d:GetFullName() .. " = " .. d.Text)
            end
        end
        writefile("FlouriteHub_interact.txt", table.concat(lines, "\n"))
    end)
end

local cast = {} -- skill turn, kept across mobs
local function kind_is_m1_off(kind) return kind == "Blox Fruit" and not state.fruitM1 end
local damageSeen = false -- some hit of this session has taken health off a mob

-- returns how many of the mobs that were attacked died
local function kill(model, stillWanted, strike)
    local hum = model:FindFirstChildOfClass("Humanoid")
    local hrp = model:FindFirstChild("HumanoidRootPart")
    if not hum or not hrp then return 0 end
    -- the game parks far mobs in ReplicatedStorage; chasing a parked one leads the character astray
    local home = model.Parent
    local anchor
    local closeUntil, progressAt, lastTotal = 0, nil, math.huge
    local resting = false -- up high, waiting for skills
    local function goal()
        if hrp.Parent ~= model or model.Parent ~= home then return end
        local p = hrp.Position
        if os.clock() < closeUntil then
            local _, _, root = character()
            local away = root and Vector3.new(root.Position.X - p.X, 0, root.Position.Z - p.Z)
            away = away and away.Magnitude > 0.1 and away.Unit or Vector3.new(1, 0, 0)
            camFocus, faceAt = p, p
            return CFrame.new(p + away * CONFIG.approachDistance)
        end
        faceAt = nil
        if not anchor then
            anchor = p
        elseif (p - anchor).Magnitude > CONFIG.mobDeadzone then
            anchor = p + (anchor - p).Unit * CONFIG.mobDeadzone
        end
        local center = anchor + Vector3.new(0, CONFIG.hoverHeight + (resting and CONFIG.flyUpHeight or 0), 0)
        camFocus = center
        local angle = os.clock() * CONFIG.orbitSpeed
        return CFrame.new(center + Vector3.new(math.cos(angle), 0, math.sin(angle)) * CONFIG.orbitRadius)
    end
    goalFn, bringTarget, gatherPoint = goal, model, nil
    local struck = { [hum] = true }
    local nextHit = os.clock()
    local visits, interactedAt, hitSent = 0, 0, false
    -- a mob that carries its own prompt is confronted before the first hit
    if triggersOf(model, false)[1] then closeUntil = nextHit + CONFIG.approachSeconds end
    local function hitOnce()
        if strike then
            strike(model)
            struck[hum], hitSent = true, true
        else
            local casting = state.useSkill and castStep(cast, os.clock(), state.skillKinds, state.weapon) or nil
            state.override = casting
            local held = equip()
            if not held and casting then
                -- no such weapon in the bag: drop the cast and go on with the main one
                cast.kind, casting, state.override = nil, nil, nil
                held = equip()
            end
            if not held then
                if os.clock() - noToolAt > 10 then
                    noToolAt = os.clock()
                    notify("Không có vũ khí loại " .. tostring(state.weapon) .. " trong túi")
                end
                return
            end
            if kind_is_m1_off(casting or state.weapon) and not casting then return end
            if casting then
                env.FlouriteAim = hrp.Position
                if not cast.pressed and os.clock() >= cast.pressAt then
                    cast.pressed = true
                    local hold = useSkill(casting)
                    if hold and os.clock() + hold + 0.3 > cast.untilAt then
                        cast.nextAt = cast.nextAt + (os.clock() + hold + 0.3 - cast.untilAt)
                        cast.untilAt = os.clock() + hold + 0.3
                    end
                end
            end
            local kind = casting or state.weapon
            local targets = attackList(model)
            local sent
            if kind == "Melee" or kind == "Sword" then
                sent = attack(targets)
            elseif not kind_is_m1_off(kind) then
                sent = basicAttack(held, kind, targets)
            end
            if sent then
                hitSent = true
                for _, m in ipairs(targets) do
                    local h = m:FindFirstChildOfClass("Humanoid")
                    if h then struck[h] = true end
                end
            end
            if attackError and os.clock() - errorShownAt > 10 then
                errorShownAt = os.clock()
                notify("Lỗi đánh: " .. attackError)
            end
        end
    end
    while alive and stillWanted() and character() and model.Parent == home and hum.Health > 0 do
        resting = false
        if state.flyRecharge and state.useSkill and not strike and not cast.kind then
            local carried = {}
            local body = character()
            for kind, on in pairs(state.skillKinds) do
                for _, bag in ipairs({ body, player.Backpack }) do
                    for _, tool in ipairs(on and bag and bag:GetChildren() or {}) do
                        if tool:IsA("Tool") and tool.ToolTip == kind then carried[kind] = true end
                    end
                end
            end
            resting = recharging(pressedSkills, carried, state.skillKeys, CONFIG.skills, os.clock(), CONFIG.skillCooldown)
        end
        local spot = goal()
        if resting then
            progressAt = nil -- not hitting from up here, so this is no sign of an untouchable mob
        elseif os.clock() < closeUntil then
            -- next to the mob: trigger it and hit it at the same time
            if arrived(spot, CONFIG.approachDistance) then
                if os.clock() - interactedAt > 0.5 then
                    interactedAt = os.clock()
                    interact(model)
                end
                hitOnce()
            end
        elseif arrived(spot, CONFIG.orbitArrive) then
            local total, now = hum.Health, os.clock()
            if total < lastTotal and lastTotal < math.huge then
                progressAt, visits, damageSeen = now, 0, true
            elseif not progressAt then
                progressAt = now
            elseif now - progressAt >= CONFIG.noDamageSeconds then
                progressAt = nil
                -- give a mob up only if hits are sent, and they work on others or another one is there to try
                if visits >= CONFIG.interactTries and hitSent
                    and (damageSeen or #enemiesNear(hrp.Position, 500, model.Name) > 1) then
                    skipped[model] = now + CONFIG.skipSeconds
                    dumpMob(model)
                    notify("Bỏ qua " .. model.Name .. ": đánh không mất máu. Đã ghi FlouriteHub_interact.txt")
                    break
                end
                visits = visits + 1
                closeUntil = now + CONFIG.approachSeconds
            end
            lastTotal = total
            hitOnce()
        end
        beat = os.clock()
        nextHit = math.max(nextHit + CONFIG.attackDelay, beat - CONFIG.attackDelay)
        task.wait(math.max(0, nextHit - beat))
    end
    if goalFn == goal then goalFn, camFocus, faceAt = nil, nil, nil end
    bringTarget = nil
    if not strike then state.override, env.FlouriteAim = nil, nil end
    local dead = 0
    for h in pairs(struck) do
        if h.Health <= 0 then dead = dead + 1 end
    end
    return dead
end

-- ============ QUEST ============
-- HUDRoot path comes from public scripts (not verified here); Main.Quest is the older window.
local function questWindow()
    local gui = player:FindFirstChild("PlayerGui")
    if not gui then return end
    local node = gui
    for _, name in ipairs({ "HUDRoot", "Root", "HUD", "CoreSafeArea", "QuestWindow" }) do
        node = node and node:FindFirstChild(name)
    end
    if node and node:IsA("GuiObject") then return node end
    local main = gui:FindFirstChild("Main")
    return main and main:FindFirstChild("Quest")
end

local function questActive()
    local window = questWindow()
    if window then return window.Visible end
end

--<questmatch>
local function mobStem(name)
    local stem = string.lower(name):gsub("%s*%[.*$", ""):gsub("^the ", "")
    if stem:sub(-3) == "man" then return stem:sub(1, -3) end -- Snowman / Snowmen
    if stem:sub(-1) == "y" then return stem:sub(1, -2) end -- Spy / Spies
    return stem
end

-- the longest mob name found in the text, so "Desert Bandits" is not read as "Bandit"
local function questMob(text, names)
    text = string.lower(text)
    local best, bestLength = nil, 0
    for _, name in ipairs(names) do
        local stem = mobStem(name)
        if #stem > bestLength and text:find(stem, 1, true) then best, bestLength = name, #stem end
    end
    return best
end
--</questmatch>

local function questText(window)
    local parts = {}
    for _, d in ipairs(window:GetDescendants()) do
        if d:IsA("TextLabel") or d:IsA("TextButton") then
            local node = d
            while node and node ~= window and (not node:IsA("GuiObject") or node.Visible) do node = node.Parent end
            if node == window then table.insert(parts, d.Text) end
        end
    end
    return table.concat(parts, " ")
end

local accepted, acceptedAt = nil, 0
local triedQuest, triedAt = nil, 0 -- stops the NPC <-> boss ping-pong when the quest is refused

-- true only while the quest of this entry is really the one on screen
local function questHeld(entry)
    local window = questWindow()
    if window then
        if not window.Visible then return false end
        local names = {}
        for _, q in ipairs(quests) do table.insert(names, q.mob) end
        table.insert(names, entry.mob)
        local shown = questMob(questText(window), names)
        if shown then return mobStem(shown) == mobStem(entry.mob) end
        return accepted == entry
    end
    return accepted == entry and kills < (entry.count or 8)
end

local function acceptQuest(entry, stillWanted)
    if not CommF then return end
    if questHeld(entry) then
        if accepted ~= entry then accepted, kills = entry, 0 end
        return
    end
    if accepted == entry and os.clock() - acceptedAt < 3 then return end -- window still updating
    if state.atNpc then
        if not entry.pos then return end
        if not moveTo(CFrame.new(entry.pos[1], entry.pos[2], entry.pos[3]), stillWanted) then return end
        task.wait(0.5)
    end
    -- "AbandonQuest" comes from public scripts, not verified on the current build
    if questActive() == true then pcall(function() CommF:InvokeServer("AbandonQuest") end) end
    local ok = pcall(function() CommF:InvokeServer("StartQuest", entry.quest, entry.index) end)
    if ok then accepted, kills, acceptedAt = entry, 0, os.clock() end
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

-- A boss far from the character is parked in ReplicatedStorage instead of the enemy folder.
local function farBoss(name)
    for _, m in ipairs(ReplicatedStorage:GetChildren()) do
        if m:IsA("Model") and baseName(m.Name) == name then
            local part = m:FindFirstChild("HumanoidRootPart")
            local hum = m:FindFirstChildOfClass("Humanoid")
            if part and (not hum or hum.Health > 0) then return part end
        end
    end
end

local ignored = {} -- boss name -> time until which its far entry is skipped

-- The nearest selected boss that is loaded, else the first selected one parked far away.
local function pickBoss()
    if not state.boss or state.inRaid then return end
    local names = {}
    for name in pairs(state.bosses) do table.insert(names, name) end
    table.sort(names)
    local _, _, root = character()
    local best, bestDistance = nil, math.huge
    for _, name in ipairs(names) do
        local model = findEnemy(name)
        local part = model and model:FindFirstChild("HumanoidRootPart")
        if part and root then
            local distance = (part.Position - root.Position).Magnitude
            if distance < bestDistance then best, bestDistance = name, distance end
        end
    end
    if best then return best end
    for _, name in ipairs(names) do
        if os.clock() >= (ignored[name] or 0) and farBoss(name) then return name end
    end
end

-- ============ HOME SPAWN ============
-- "SetSpawnPoint" and Data.SpawnPoint come from public scripts; the _WorldOrigin.PlayerSpawns folder is
-- recalled from them too. None of this is verified on the current build.
local function spawnFolder()
    local origin = workspace:FindFirstChild("_WorldOrigin")
    local spawns = origin and origin:FindFirstChild("PlayerSpawns")
    return spawns and player.Team and spawns:FindFirstChild(player.Team.Name)
end

local function currentSpawn()
    local data = player:FindFirstChild("Data")
    local value = data and data:FindFirstChild("SpawnPoint")
    return value and value.Value
end

local function setHome()
    local name = state.home
    local folder = spawnFolder()
    local spot = folder and folder:FindFirstChild(name)
    local position = spot and toVector(spot)
    if not position or not CommF then
        notify("Không tìm thấy Home: " .. tostring(name))
        state.home = nil
        return
    end
    if moveTo(CFrame.new(position), function() return state.home == name end) then
        task.wait(0.5)
        local ok, reply = pcall(function() return CommF:InvokeServer("SetSpawnPoint") end)
        task.wait(1)
        if currentSpawn() == name then
            notify("Đã đặt Home: " .. name)
        else
            notify("Đã gửi SetSpawnPoint, game đang ghi: " .. tostring(currentSpawn() or (ok and reply) or reply))
        end
        state.home = nil
    end
end

-- ============ MAIN FARM LOOP (KHÔNG CHỜ HITID) ============
local function farmLoop()
    local warned = 0
    local spotIndex, spotMob = 1, nil
    local function warnOnce(text)
        if os.clock() - warned > 10 then warned = os.clock() notify(text) end
    end
    while alive do
        beat = os.clock()
        local ok, err = pcall(function()
            if state.home then setHome() return end
            local name = pickBoss()
            if name then
                local bossWanted = function() return state.boss and state.bosses[name] == true end
                if state.bossQuest then
                    local q = bossQuestFor(name)
                    if not q then
                        warnOnce("Chưa lưu quest cho boss này")
                    elseif not questHeld(q)
                        and (triedQuest ~= q or os.clock() - triedAt > 60) then
                        acceptQuest(q, bossWanted)
                        if accepted == q then triedQuest, triedAt = q, os.clock() end
                    end
                end
                local boss = findEnemy(name)
                if boss then
                    kill(boss, bossWanted)
                    local hum = boss:FindFirstChildOfClass("Humanoid")
                    if hum and hum.Health <= 0 and accepted and accepted == bossQuestFor(name) then accepted, triedQuest = nil, nil end
                else
                    local part = farBoss(name)
                    if not part then return end
                    local away = function() return bossWanted() and not findEnemy(name) end
                    if moveTo(CFrame.new(part.Position + Vector3.new(0, CONFIG.hoverHeight, 0)), away) then
                        local deadline = os.clock() + 5
                        while alive and away() and os.clock() < deadline do task.wait(0.2) end
                        if away() then
                            ignored[name] = os.clock() + 60
                            warnOnce("Tới nơi nhưng boss không xuất hiện: " .. name)
                        end
                    end
                end
            elseif state.extra and state.extraStep() then
                return
            elseif state.level then
                local q = bestQuest()
                if not q then warnOnce("Không có quest phù hợp hoặc không đọc được Level") return end
                local wanted = function() return state.level and not state.home and not pickBoss() end
                acceptQuest(q, wanted)
                if not questHeld(q) then
                    if os.clock() - acceptedAt > 3 then warnOnce("Chưa nhận được quest " .. q.mob) end
                    return
                end
                -- stop as soon as the quest is gone or was swapped by hand
                local fighting = function() return wanted() and questHeld(q) end
                local mob = findEnemy(q.mob)
                if mob then
                    local dead = kill(mob, fighting)
                    if accepted == q then kills = kills + dead end
                else
                    if spotMob ~= q.mob then spotIndex, spotMob = 1, q.mob end
                    local spots = mobSpots(q)
                    if #spots == 0 then
                        warnOnce("Không biết bãi của " .. q.mob)
                        return
                    end
                    if spotIndex > #spots then spotIndex = 1 end
                    local searching = function() return fighting() and not findEnemy(q.mob) end
                    if moveTo(CFrame.new(spots[spotIndex] + Vector3.new(0, CONFIG.hoverHeight, 0)), searching) then
                        -- give the server time to spawn/stream mobs before trying the next spot
                        local deadline = os.clock() + 4
                        while alive and searching() and os.clock() < deadline do task.wait(0.2) end
                        if searching() then spotIndex = spotIndex + 1 end
                    end
                end
            elseif state.boss and next(state.bosses) then
                warnOnce("Chưa boss nào đã chọn xuất hiện")
            end
        end)
        if not ok then warnOnce(tostring(err)) end
        task.wait(0.3)
    end
end

-- A call made while the character dies may never return and would freeze the farm with its
-- toggle still on, so the old thread is cancelled and a new one started for each character.
local farmThread
local function stopFarmLoop()
    if farmThread then pcall(task.cancel, farmThread) farmThread = nil end
    goalFn, camFocus, bringTarget, faceAt = nil, nil, nil, nil
    state.override, env.FlouriteAim = nil, nil
end
local function startFarmLoop()
    stopFarmLoop()
    beat = os.clock()
    farmThread = task.spawn(farmLoop)
end
startFarmLoop()
task.spawn(function()
    while alive do
        task.wait(5)
        if farming() and character() and os.clock() - beat > 20 then startFarmLoop() end
    end
end)

task.spawn(function()
    while alive do
        local c = character()
        if c and state.buso and CommF and not c:FindFirstChild(CONFIG.busoMarker) then
            pcall(function() CommF:InvokeServer("Buso") end)
        end
        task.wait(2)
    end
end)

-- ============ KEN ============
local shadeKen -- also used by stop()
do
-- The Ken remote does not draw anything on this client, so the look is drawn on the character here.
--<ken>
local kenSent -- character this script switched Ken on for
local kenShade

-- Attribute name taken from public scripts (on the player or the character), not measured on this build.
local function kenOn(c) return (player:GetAttribute(CONFIG.kenAttribute) or c:GetAttribute(CONFIG.kenAttribute)) and true or false end

function shadeKen(on)
    local c = on and character()
    if kenShade and (not c or kenShade.Parent ~= c) then
        kenShade:Destroy()
        kenShade = nil
    end
    if c and not kenShade then
        kenShade = Instance.new("Highlight")
        kenShade.Name = "FlouriteKen"
        kenShade.FillColor, kenShade.FillTransparency = CONFIG.kenFill, CONFIG.kenFillTransparency
        kenShade.OutlineColor, kenShade.OutlineTransparency = CONFIG.kenOutline, 0
        kenShade.DepthMode = Enum.HighlightDepthMode.Occluded
        kenShade.Adornee = c
        kenShade.Parent = c
    end
end

local function kenStep()
    local c = character()
    if not c then shadeKen(false) return end
    if state.ken then
        if not kenOn(c) and CommE then
            if kenTried == c and kenWarned ~= c then
                kenWarned = c
                notify("Ken: đã gửi remote nhưng chưa thấy KenActive")
            end
            kenTried, kenSent = c, c
            pcall(function() CommE:FireServer("Ken", true) end)
        end
    else
        kenTried, kenWarned = nil, nil
        if kenSent == c and CommE then
            kenSent = nil
            pcall(function() CommE:FireServer("Ken", false) end)
        end
    end
    shadeKen(alive and state.ken and kenOn(c))
end
--</ken>

task.spawn(function()
    while alive do
        local ok, err = pcall(kenStep)
        if not ok then warn("FlouriteHub ken: " .. tostring(err)) end
        task.wait(2)
    end
    shadeKen(false)
end)
end

-- ============ BOSS LIST ============
local BOSSES = {
    [1] = { "The Gorilla King", "Bobby", "The Saw", "Yeti", "Mob Leader", "Vice Admiral", "Saber Expert", "Warden",
        "Magma General", "Fishman Lord", "Sky Warlord", "Lightning God", "Cyborg", "Ice Admiral", "Greybeard" },
    [2] = { "Diamond", "Jeremy", "Fajita", "Don Swan", "Smoke Admiral", "Awakened Ice Admiral", "Tide Keeper",
        "Cursed Captain", "Darkbeard", "Order" },
    [3] = { "Stone", "Hydra Leader", "Kilo Admiral", "Captain Elephant", "Beautiful Pirate", "Longma", "Cake Queen" },
}
local SEA_BY_PLACE = { [2753915549] = 1, [85211729168715] = 1, [127888232241302] = 1,
    [4442272183] = 2, [79091703265657] = 2, [7449423635] = 3, [100117331123089] = 3 }

--<bosses>
-- A boss counts as present when a living model is in Enemies or is parked in ReplicatedStorage (far away).
local function liveBossNames(containers, sea)
    local order = {}
    for s, names in ipairs(BOSSES) do
        if not sea or s == sea then
            for _, name in ipairs(names) do table.insert(order, name) end
        end
    end
    local rank = {}
    for i, name in ipairs(order) do rank[name] = i end

    local seen, list = {}, {}
    for _, container in ipairs(containers) do
        for _, m in ipairs(container:GetChildren()) do
            local name = baseName(m.Name)
            local tagged = m.Name:find("[Boss]", 1, true) or m.Name:find("[Raid Boss]", 1, true)
            if not seen[name] and (rank[name] or tagged) and m:IsA("Model") and m:FindFirstChild("HumanoidRootPart") then
                local hum = m:FindFirstChildOfClass("Humanoid")
                if not hum or hum.Health > 0 then
                    seen[name] = true
                    table.insert(list, name)
                end
            end
        end
    end
    table.sort(list, function(a, b)
        local ra, rb = rank[a] or math.huge, rank[b] or math.huge
        if ra ~= rb then return ra < rb end
        return a < b
    end)
    return list
end
--</bosses>

-- ============ UI ============
local screen = workspace.CurrentCamera.ViewportSize
local Window = Fluent:CreateWindow({
    Title = "FlouriteHub Free [  BloxFruit ]",
    SubTitle = "",
    TabWidth = 120,
    Size = UDim2.fromOffset(
        math.min(520, math.max(420, screen.X - 40)),
        math.min(340, math.max(260, screen.Y - 60))),
    Acrylic = false,
    Theme = "Dark",
    MinimizeKey = Enum.KeyCode.LeftControl,
})

do
-- The "-" button and the minimize key fold the window down to its title bar instead of hiding it.
local collapsed, fullSize, barSize, hidden = false, nil, nil, {}
local function setCollapsed(value)
    local root = Window.Root
    if value == collapsed or not root then return end
    if value then
        fullSize = root.Size
        barSize = UDim2.fromOffset(root.AbsoluteSize.X, Window.TitleBar.Frame.AbsoluteSize.Y)
        collapsed, hidden = true, {}
        for _, child in ipairs(root:GetChildren()) do
            if child:IsA("GuiObject") and child.Visible and child ~= Window.TitleBar.Frame
                and child ~= Window.AcrylicPaint.Frame then
                child.Visible = false
                table.insert(hidden, child)
            end
        end
        root.Size = barSize
    else
        collapsed = false
        for _, child in ipairs(hidden) do child.Visible = true end
        root.Size = fullSize
    end
end
Window.Minimize = function() setCollapsed(not collapsed) end
local fluentMaximize, fluentDialog = Window.Maximize, Window.Dialog
Window.Maximize = function(value, ...)
    if value then setCollapsed(false) end
    return fluentMaximize(value, ...)
end
Window.Dialog = function(self, ...) -- the close dialog needs the full window
    setCollapsed(false)
    return fluentDialog(self, ...)
end
-- dragging a maximized window resizes it through Fluent's spring
Window.Root:GetPropertyChangedSignal("Size"):Connect(function()
    if collapsed and Window.Root.Size ~= barSize then Window.Root.Size = barSize end
end)
end

local Main = Window:AddTab({ Title = "Main", Icon = "user" })
local Settings = Window:AddTab({ Title = "Farm Settings", Icon = "wrench" })
local Farm = Window:AddTab({ Title = "Farm", Icon = "swords" })

local function toggle(tab, id, title, key)
    tab:AddToggle(id, { Title = title, Default = false }):OnChanged(function(v)
        state[key] = v
        if not v and key == "level" then accepted = nil end
    end)
end

-- SendHitsToServer may appear or be replaced after this script starts
task.spawn(function()
    while alive do
        task.wait(3)
        refreshSources()
    end
end)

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
Settings:AddToggle("Multi", { Title = "Đánh nhiều quái cùng lúc", Default = true })
    :OnChanged(function(v) state.multi = v end)

Settings:AddSection("Skill Settings")
toggle(Settings, "UseSkill", "Auto Dùng Skill", "useSkill")
Settings:AddDropdown("SkillKinds", { Title = "Vũ khí dùng skill (chọn nhiều)", Values = { "Melee", "Sword", "Gun", "Blox Fruit" },
    Multi = true, Default = {} }):OnChanged(function(v) state.skillKinds = v end)
Settings:AddDropdown("SkillKeys", { Title = "Phím skill", Values = { "Z", "X", "C", "V", "F" },
    Multi = true, Default = { "Z", "X", "C", "V" } }):OnChanged(function(v) state.skillKeys = v end)

-- Fluent only starts a drag on its 14 px dot and the page scrolls instead on touch,
-- so a larger invisible handle is put over the track.
local UserInputService = game:GetService("UserInputService")
local connections = {}
local function findSliderTrack(title)
    for _, label in ipairs(Fluent.GUI and Fluent.GUI:GetDescendants() or {}) do
        if label:IsA("TextLabel") and label.Text == title then
            local node = label.Parent
            for _ = 1, 3 do
                if not node then break end
                for _, d in ipairs(node:GetDescendants()) do
                    if d:IsA("ImageLabel") and d.Image:find("12266946128", 1, true) then return d.Parent end
                end
                node = node.Parent
            end
        end
    end
end

local function sliderSetting(id, title, key, min, max, tab, rounding)
    local slider = (tab or Settings):AddSlider(id, { Title = title, Default = CONFIG[key], Min = min, Max = max, Rounding = rounding or 0 })
    slider:OnChanged(function(v) CONFIG[key] = tonumber(v) or CONFIG[key] end)
    local track = findSliderTrack(title)
    if not track then
        notify("Không gắn được vùng kéo cho: " .. title)
        return
    end
    local handle = Instance.new("TextButton")
    handle.Text = ""
    handle.BackgroundTransparency = 1
    handle.AutoButtonColor = false
    handle.AnchorPoint = Vector2.new(0.5, 0.5)
    handle.Position = UDim2.fromScale(0.5, 0.5)
    handle.Size = UDim2.new(1, 30, 0, 34)
    handle.ZIndex = 20
    handle.Parent = track

    local dragging, page
    local function apply(input)
        if track.AbsoluteSize.X <= 0 then return end
        local f = math.clamp((input.Position.X - track.AbsolutePosition.X) / track.AbsoluteSize.X, 0, 1)
        slider:SetValue(min + (max - min) * f)
    end
    table.insert(connections, handle.InputBegan:Connect(function(input)
        if input.UserInputType ~= Enum.UserInputType.Touch and input.UserInputType ~= Enum.UserInputType.MouseButton1 then return end
        dragging = input
        page = track:FindFirstAncestorWhichIsA("ScrollingFrame")
        if page then page.ScrollingEnabled = false end
        apply(input)
    end))
    table.insert(connections, UserInputService.InputChanged:Connect(function(input)
        if not dragging then return end
        if input == dragging or (dragging.UserInputType == Enum.UserInputType.MouseButton1
            and input.UserInputType == Enum.UserInputType.MouseMovement) then
            apply(input)
        end
    end))
    table.insert(connections, UserInputService.InputEnded:Connect(function(input)
        if dragging and (input == dragging or input.UserInputType == Enum.UserInputType.MouseButton1) then
            dragging = nil
            if page then page.ScrollingEnabled = true end
        end
    end))
end

-- SendHitsToServer found through getgc can belong to the dead character, so look it up again
table.insert(connections, player.CharacterAdded:Connect(function(newCharacter)
    stopFarmLoop()
    gcSend, gcNextScan, sendHits, triedQuest = nil, 0, nil, nil
    task.wait(3)
    if not alive or player.Character ~= newCharacter then return end
    pcall(refreshSources)
    startFarmLoop()
end))

sliderSetting("Height", "Độ cao đánh quái", "hoverHeight", 0, 50)
sliderSetting("Speed", "Tốc độ bay", "tweenSpeed", 50, 500)
sliderSetting("Cruise", "Độ cao bay đường xa", "cruiseHeight", 50, 400)
numberSetting("Bring", "Tầm Bring", "bringRadius", { 100, 150, 250, 350 })

do
local function switch(id, title, key)
    Settings:AddToggle(id, { Title = title, Default = state[key] == true }):OnChanged(function(v) state[key] = v end)
end
Settings:AddSection("Farm Options")
switch("BringMob", "Bring Mob", "bring")
switch("FruitM1", "Đánh M1 Trái", "fruitM1")

Settings:AddSection("Giữ skill")
switch("HoldSkill", "Giữ phím skill", "holdSkill")
for _, key in ipairs({ "Z", "X", "C", "V", "F" }) do
    sliderSetting("Hold" .. key, "Giữ " .. key .. " (giây)", "hold" .. key, 0, 5, Settings, 1)
end
switch("FlyRecharge", "Bay lên khi skill đang hồi", "flyRecharge")
sliderSetting("Cooldown", "Thời gian hồi skill (giây)", "skillCooldown", 2, 30)

Settings:AddSection("Race Ability")
switch("RaceV3", "Auto bật Race V3", "raceV3")
switch("RaceV4", "Auto bật Race V4", "raceV4")

Settings:AddSection("Di chuyển")
switch("Portals", "Dùng cổng dịch chuyển đảo", "portals")

Settings:AddSection("Giao diện game")
Settings:AddToggle("HideNotify", { Title = "Ẩn chữ thông báo của game", Default = false }):OnChanged(function(v)
    local gui = player:FindFirstChild("PlayerGui")
    local notices = gui and gui:FindFirstChild("Notifications")
    if notices then notices.Enabled = not v elseif v then notify("Không thấy PlayerGui.Notifications") end
end)

-- one list per sea: the game only loads the spawns of the sea you are in
local sea = SEA_BY_PLACE[game.PlaceId]
local homes = {}
if isfile and readfile and isfile(CONFIG.homeFile) then
    local ok, data = pcall(function() return HttpService:JSONDecode(readfile(CONFIG.homeFile)) end)
    if ok and type(data) == "table" then homes = data end
end
-- mỗi Sea một dropdown. Game chỉ tải Home của Sea đang đứng, nên danh sách được lưu lại
-- để Sea khác vẫn chọn trước được (cần từng vào Sea đó một lần).
Settings:AddSection("Home Spawn (Sea hiện tại: " .. tostring(sea or "?") .. ")")
local function save()
    if writefile then pcall(function() writefile(CONFIG.homeFile, HttpService:JSONEncode(homes)) end) end
end
local lists = {}
for i = 1, 3 do
    local key = tostring(i)
    lists[i] = Settings:AddDropdown("Home" .. key, { Title = "Sea " .. key .. " Home Spawn",
        Values = homes["list" .. key] or {}, Multi = false })
    lists[i]:OnChanged(function(v)
        if not v then return end
        homes[key] = v
        save()
    end)
    if homes[key] and table.find(homes["list" .. key] or {}, homes[key]) then lists[i]:SetValue(homes[key]) end
end
local function fill()
    if not lists[sea] then return 0 end
    local folder, names, seen = spawnFolder(), {}, {}
    for _, spot in ipairs(folder and folder:GetChildren() or {}) do
        if not seen[spot.Name] then
            seen[spot.Name] = true
            table.insert(names, spot.Name)
        end
    end
    if #names == 0 then return 0 end
    table.sort(names)
    homes["list" .. tostring(sea)] = names
    save()
    lists[sea]:SetValues(names)
    local saved = homes[tostring(sea)]
    if saved and seen[saved] then lists[sea]:SetValue(saved) end
    return #names
end
Settings:AddButton({ Title = "Bay tới và đặt Home", Callback = function()
    local chosen = homes[tostring(sea)]
    if chosen then state.home = chosen else notify("Chưa chọn Home cho Sea này") end
end })
Settings:AddButton({ Title = "Tải lại danh sách Home", Callback = function()
    if fill() == 0 then notify("Không đọc được danh sách Home") end
end })
switch("AutoHome", "Tự đặt Home đã chọn", "autoHome")
fill()
-- đặt lại nếu Home trong game khác Home đã chọn, tối đa 1 lần mỗi phút
task.spawn(function()
    local triedHome = -60
    while alive do
        task.wait(3)
        local chosen = homes[tostring(sea)]
        if state.autoHome and chosen and not state.home and character()
            and currentSpawn() ~= chosen and os.clock() - triedHome >= 60 then
            triedHome = os.clock()
            state.home = chosen
        end
    end
end)
end

-- Race abilities: V3 is the "ActivateAbility" remote, V4 is the Y key once RaceEnergy is full
-- (both as used by github.com/ntcong01012000-sudo/y, not measured here)
task.spawn(function()
    while alive do
        local c = character()
        if c and farming() then
            if state.raceV3 and CommE then pcall(function() CommE:FireServer("ActivateAbility") end) end
            local energy, transformed = c:FindFirstChild("RaceEnergy"), c:FindFirstChild("RaceTransformed")
            if state.raceV4 and energy and energy.Value >= 1 and transformed and not transformed.Value then
                pcall(function()
                    local input = game:GetService("VirtualInputManager")
                    input:SendKeyEvent(true, Enum.KeyCode.Y, false, game)
                    task.wait(0.1)
                    input:SendKeyEvent(false, Enum.KeyCode.Y, false, game)
                end)
            end
        end
        task.wait(3)
    end
end)
-- ============ FARM TAB ============
Farm:AddSection("Farm")
toggle(Farm, "Level", "Auto LevelUp", "level")
toggle(Farm, "AtNpc", "Accept Quest at NPC", "atNpc")
Farm:AddSection("Boss")
local bossDropdown = Farm:AddDropdown("Boss", { Title = "Select Boss (chọn nhiều)", Values = {}, Multi = true, Default = {} })
local bossInfo = Farm:AddParagraph({ Title = "Boss", Content = "..." })
local syncingBosses = false
bossDropdown:OnChanged(function(v)
    if syncingBosses or type(v) ~= "table" then return end
    local picked = {}
    for name, on in pairs(v) do
        if on then picked[name] = true end
    end
    state.bosses = picked
end)
task.spawn(function()
    local shown
    while alive do
        local containers = { ReplicatedStorage }
        local folder = workspace:FindFirstChild(CONFIG.enemyFolder)
        if folder then table.insert(containers, 1, folder) end
        local names = liveBossNames(containers, SEA_BY_PLACE[game.PlaceId])
        local present = {}
        for _, name in ipairs(names) do present[name] = true end
        -- selected bosses stay listed while dead, so they can still be unticked
        local waiting = {}
        for name in pairs(state.bosses) do
            if not present[name] then table.insert(waiting, name) end
        end
        table.sort(waiting)
        local values = table.clone(names)
        for _, name in ipairs(waiting) do table.insert(values, name) end
        local key = table.concat(values, "\n")
        if key ~= shown then
            syncingBosses = true
            local ok, err = pcall(function()
                bossDropdown:SetValues(values)
                bossDropdown:SetValue(table.clone(state.bosses))
            end)
            syncingBosses = false
            if ok then shown = key else warn("FlouriteHub boss list: " .. tostring(err)) end
        end
        pcall(function()
            local lines = { "Đang có: " .. #names .. " boss" }
            for _, name in ipairs(values) do
                if state.bosses[name] then
                    table.insert(lines, name .. (present[name] and " (đang có)" or " (chờ hồi sinh)"))
                end
            end
            if not next(state.bosses) then table.insert(lines, "Đã chọn: chưa chọn") end
            bossInfo:SetDesc(table.concat(lines, "\n"))
        end)
        task.wait(2)
    end
end)
toggle(Farm, "BossFarm", "Auto Farm Boss", "boss")
toggle(Farm, "BossQuest", "Auto Accept Boss Quest", "bossQuest")

-- Toggles stay on: flight is cut while dead and the farm loops carry on after the respawn.
onDefeat = function()
    goalFn, flightLook, camFocus, faceAt = nil, nil, nil, nil
    release()
end

-- ============ MAIN TAB ============
local serverInfo = Main:AddParagraph({ Title = "Server Stats", Content = "..." })
local localInfo = Main:AddParagraph({ Title = "Local Stats", Content = "..." })
local seaInfo = {}
for i = 1, 3 do
    seaInfo[i] = Main:AddSection("Sea " .. i):AddParagraph({ Title = "Trạng thái", Content = "..." })
end
local info = Main:AddParagraph({ Title = "Thông tin", Content = "..." })

local function dataValue(...)
    local node = player:FindFirstChild("Data")
    for _, name in ipairs({ ... }) do
        node = node and node:FindFirstChild(name)
    end
    if node and node:IsA("ValueBase") then return node.Value end
end

local STATS = { ["Melee"] = "Melee", ["Defense"] = "Defense", ["Sword"] = "Sword", ["Gun"] = "Gun", ["Blox Fruit"] = "Demon Fruit" }
local STAT_ORDER = { "Melee", "Defense", "Sword", "Gun", "Blox Fruit" }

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

do
-- ============ SERVER AND LOCAL STATS ============
--<format>
local function formatAge(seconds)
    seconds = math.max(0, math.floor(seconds))
    return string.format("%dw %dd %dh %dm %ds", math.floor(seconds / 604800), math.floor(seconds / 86400) % 7,
        math.floor(seconds / 3600) % 24, math.floor(seconds / 60) % 60, seconds % 60)
end

-- Moon texture ids from github.com/HuGon9z/hunterXscript.V2; index 5 is the full moon.
local MOON_IDS = { "9709135895", "9709139597", "9709143733", "9709149052", "9709149431", "9709149680",
    "9709150086", "9709150401" }
local function moonText(textureId)
    local id = tostring(textureId):match("(%d+)$")
    for index, known in ipairs(MOON_IDS) do
        if id == known then
            if index == 5 then return "Full Moon (5/8)" end
            return (index == 4 and "Đêm sau Full Moon" or "Chưa Full Moon") .. " (" .. index .. "/8)"
        end
    end
end
--</format>

-- The remotes and object names below come from public scripts, NOT verified on the current build.
-- Queries only: none of these argument lists buys or spends anything in those scripts.
local replies, asking, askedAt = {}, {}, {}
local function ask(key, ...)
    if CommF and not asking[key] and os.clock() - (askedAt[key] or -math.huge) >= 15 then
        asking[key], askedAt[key] = true, os.clock()
        task.spawn(function(...)
            local ok, reply = pcall(CommF.InvokeServer, CommF, ...)
            if ok then replies[key] = reply else replies[key] = nil end
            asking[key] = nil
        end, ...)
    end
    return replies[key]
end

local function islandText(mapName, locationName)
    local map = workspace:FindFirstChild("Map")
    local origin = workspace:FindFirstChild("_WorldOrigin")
    local locations = origin and origin:FindFirstChild("Locations")
    if not map and not locations then return "?" end
    local found = (map and map:FindFirstChild(mapName)) or (locations and locations:FindFirstChild(locationName))
    return found and "Có" or "Không thấy"
end

local function moonStatus()
    local lighting = game:GetService("Lighting")
    for _, sky in ipairs(lighting:GetChildren()) do
        if sky:IsA("Sky") then
            local text = moonText(sky.MoonTextureId)
            if text then return text end
        end
    end
    return "?"
end

local function cakePrinceText(bosses)
    for _, name in ipairs(bosses) do
        if name == "Cake Prince" or name == "Dough King" then return name .. " đã xuất hiện" end
    end
    local reply = ask("cake", "CakePrinceSpawner")
    if type(reply) ~= "string" then return "?" end
    local left = reply:match("%d+")
    return left and ("còn " .. left .. " quái") or reply
end

--<serverrow>
-- Reads the game's own server browser row, e.g. "Bad Angel #3427" and
-- "Khu Vực: Singapore, North West - Người chơi: 7/12 - Tiền Truy Nã: 1,275,534".
local function parseServerRow(texts)
    local row = {}
    for _, text in ipairs(texts) do
        local plain = text:gsub("<[^>]->", "")
        row.name = row.name or plain:match("([^:\n]*#%d+)")
        row.region = row.region or plain:match(":%s*([^:]-)%s+%-%s")
        if plain:find(" - ", 1, true) then row.bounty = row.bounty or plain:match(":%s*([%d,%.]+)%s*$") end
    end
    if row.name then row.name = row.name:match("^%s*(.-)%s*$") end
    return row
end
--</serverrow>

local serverRow = {}

-- Layout taken from the user's FlouriteHub_server.txt (Sea 1, v31.0.3, 2027-01-01):
-- PlayerGui.ServerBrowser.Frame.FakeScroll.Inside holds the rows; each has Join (attribute Job = JobId),
-- TextLabel (region, players, bounty) and ServerName.TextBox (attribute TrueText = server name).
--<ownrow>
local function readOwnRow()
    local node = player:FindFirstChild("PlayerGui")
    for _, name in ipairs({ "ServerBrowser", "Frame", "FakeScroll", "Inside" }) do
        node = node and node:FindFirstChild(name)
    end
    if not node or game.JobId == "" then return end
    for _, row in ipairs(node:GetChildren()) do
        local join = row:FindFirstChild("Join")
        if join and join:GetAttribute("Job") == game.JobId then
            local info = row:FindFirstChild("TextLabel")
            local own = parseServerRow({ info and info.Text or "" })
            local label = row:FindFirstChild("ServerName")
            local box = label and label:FindFirstChild("TextBox")
            local name = box and box:GetAttribute("TrueText")
            if box and (name == nil or name == "") then name = box.Text end
            own.name = name ~= "" and name or nil
            return own
        end
    end
end
--</ownrow>

-- Fills the game's server list without showing it: the panel is moved off screen, its reload button is
-- pressed, and everything is put back. Labels are the Vietnamese ones on screen plus English guesses.
--<hiddenlist>
local TITLES = { ["Tìm Kiếm Máy Chủ"] = true, ["Server Browser"] = true }
local RELOADS = { ["Tải lại"] = true, ["Refresh"] = true, ["Reload"] = true }

local function findBrowser()
    local gui = player:FindFirstChild("PlayerGui")
    if not gui then return end
    for _, title in ipairs(gui:GetDescendants()) do
        if title:IsA("TextLabel") and TITLES[title.Text] then
            local panel = title.Parent
            while panel and panel:IsA("GuiObject") do
                for _, d in ipairs(panel:GetDescendants()) do
                    if (d:IsA("TextButton") or d:IsA("TextLabel")) and RELOADS[d.Text] then
                        local button = d:IsA("GuiButton") and d or d:FindFirstAncestorWhichIsA("GuiButton")
                        if button then return panel, button end
                    end
                end
                panel = panel.Parent
            end
        end
    end
end

-- Executors differ in which of the two really runs the game's handler, so the attempts alternate.
local presses = 0
local function press(button)
    presses = presses + 1
    local events = { "MouseButton1Click", "Activated", "MouseButton1Down" }
    if firesignal and (not getconnections or presses % 2 == 0) then
        for _, event in ipairs(events) do firesignal(button[event]) end
        return true
    end
    if not getconnections then return false, "executor không có getconnections/firesignal" end
    for _, event in ipairs(events) do
        local list = getconnections(button[event])
        if #list > 0 then
            for _, connection in ipairs(list) do connection:Fire() end
            return true
        end
    end
    return false, "nút Tải lại không có connection"
end

local listProblem -- why the last hidden load failed

-- true once the own row has been read
local function loadHidden()
    local panel, button = findBrowser()
    if not panel then
        listProblem = "bảng chưa có trong PlayerGui (hoặc tên tiêu đề khác)"
        return false
    end
    local changed, shown, node = {}, true, panel
    local function set(object, property, value)
        table.insert(changed, { object, property, object[property], value })
        object[property] = value
    end
    while node and node:IsA("GuiObject") do
        if not node.Visible then shown = false end
        node = node.Parent
    end
    if node and node:IsA("ScreenGui") and not node.Enabled then shown = false end
    if not shown then -- an already open list is left where the player put it
        set(panel, "Position", UDim2.fromScale(5, 5))
        local up = panel
        while up and up:IsA("GuiObject") do
            if not up.Visible then set(up, "Visible", true) end
            up = up.Parent
        end
        if up and up:IsA("ScreenGui") and not up.Enabled then set(up, "Enabled", true) end
    end
    local found = false
    local ok, err = pcall(function()
        local pressed, why = true, nil
        if not shown then pressed, why = press(button) end
        listProblem = not pressed and why or "đã tải ngầm nhưng không thấy dòng máy chủ của bạn"
        local deadline = os.clock() + 8
        repeat
            task.wait(0.5)
            local row = readOwnRow()
            if row then
                for key, value in pairs(row) do serverRow[key] = value end
                found = true
            end
        until found or os.clock() > deadline or not alive
    end)
    for i = #changed, 1, -1 do
        local object, property, old, new = table.unpack(changed[i])
        if object[property] == new then object[property] = old end
    end
    if not ok then
        listProblem = tostring(err)
        warn("FlouriteHub server list: " .. listProblem)
    end
    return found
end
--</hiddenlist>

local function writeServerDump()
    if not writefile then
        notify("Executor không có writefile")
        return
    end
    local ok, err = pcall(function()
        local lines = { "problem: " .. tostring(listProblem), "JobId: " .. game.JobId }
        for _, object in ipairs({ workspace, ReplicatedStorage, player }) do
            for key, value in pairs(object:GetAttributes()) do
                table.insert(lines, "attribute " .. object.Name .. "." .. key .. " = " .. tostring(value))
            end
        end
        local data = player:FindFirstChild("Data")
        local race = data and data:FindFirstChild("Race")
        if race then
            table.insert(lines, "Data.Race = " .. tostring(dataValue("Race")))
            for _, d in ipairs(race:GetDescendants()) do
                table.insert(lines, "Data.Race child " .. d.Name .. " " .. d.ClassName
                    .. (d:IsA("ValueBase") and (" = " .. tostring(d.Value)) or ""))
            end
        end
        local panel = findBrowser()
        local source = panel or player:FindFirstChild("PlayerGui")
        table.insert(lines, panel and "panel texts:" or "no panel, all PlayerGui texts:")
        for _, d in ipairs(source and source:GetDescendants() or {}) do
            if (d:IsA("TextLabel") or d:IsA("TextButton") or d:IsA("TextBox")) and d.Text ~= "" and #lines < 600 then
                table.insert(lines, d:GetFullName() .. " = " .. d.Text)
            end
            for key, value in pairs(d:GetAttributes()) do
                if #lines < 900 then table.insert(lines, d:GetFullName() .. " @" .. key .. " = " .. tostring(value)) end
            end
        end
        writefile("FlouriteHub_server.txt", table.concat(lines, "\n"))
        notify("Đã ghi FlouriteHub_server.txt trong thư mục workspace của executor")
    end)
    if not ok then warn("FlouriteHub server dump: " .. tostring(err)) end
end

task.spawn(function()
    local attempts = 0
    task.wait(5)
    while alive do
        pcall(loadHidden)
        if not serverRow.name then
            attempts = attempts + 1
            if attempts == 5 then writeServerDump() end
        end
        task.wait((serverRow.name or attempts >= 5) and 60 or 5)
    end
end)

-- open the game's server list first, so the file holds the real rows
Main:AddButton({ Title = "Ghi file chẩn đoán server", Callback = function() task.spawn(writeServerDump) end })

-- The browser remote (public hop scripts) returns { [jobId] = { Count, Region, ... } } per page.
-- One failed or empty page no longer ends the scan.
task.spawn(function()
    while alive do
        local ok, row = pcall(readOwnRow)
        if ok and row then
            for key, value in pairs(row) do serverRow[key] = value end
        end
        task.wait(serverRow.name and 10 or 2)
    end
end)

-- Quest-giver replies of -2 meaning "already done" are recalled from public scripts, NOT verified.
local function raceText()
    local race = dataValue("Race")
    if race == nil then return "?" end
    -- V4 tier: Data.Race.C (read this way by github.com/ntcong01012000-sudo/y), not measured here
    local tier = tonumber(dataValue("Race", "C"))
    local suffix = tier and (" - Tier " .. tier) or " - Tier: game chưa có giá trị"
    local c = player.Character
    if c and c:FindFirstChild("RaceTransformed") then return tostring(race) .. " V4" .. suffix end
    local v3, v2 = ask("race3", "Wenlocktoad", "1"), ask("race2", "Alchemist", "1")
    local level = tonumber(dataValue("Level"))
    local version
    if v3 == -2 then version = " V3"
    elseif v2 == -2 then version = " V2"
    elseif type(v2) == "number" or (level and level < 850) then version = " V1"
    else version = " V? (game trả lời: " .. tostring(v2) .. ")" end
    return tostring(race) .. version .. suffix
end

local function swordDealer()
    for _, root in ipairs({ workspace, ReplicatedStorage }) do
        local npcs = root:FindFirstChild("NPCs")
        if npcs and (npcs:FindFirstChild("Legendary Sword Dealer ") or npcs:FindFirstChild("Legendary Sword Dealer")) then
            return "Có NPC bán"
        end
    end
    return "Không thấy"
end

-- the sum over the players here, shown when the game's own server row cannot be read
local function playersBounty()
    local sum, found = 0, false
    for _, other in ipairs(Players:GetPlayers()) do
        local stats = other:FindFirstChild("leaderstats")
        local value = stats and stats:FindFirstChild("Bounty/Honor")
        if value and tonumber(value.Value) then sum, found = sum + tonumber(value.Value), true end
    end
    return found and (sum .. " (tự cộng từ người trong server)")
end

local function statsText()
    local sea = SEA_BY_PLACE[game.PlaceId]
    local containers = { ReplicatedStorage }
    local folder = workspace:FindFirstChild(CONFIG.enemyFolder)
    if folder then table.insert(containers, folder) end
    local bosses = liveBossNames(containers, sea)
    local vision = player:FindFirstChild("VisionRadius")

    local missing = "? (" .. (listProblem or "đang tải") .. ")"
    local server = {
        show("ServerName", serverRow.name or missing),
        show("Region", serverRow.region or missing),
        show("Player", #Players:GetPlayers() .. "/" .. Players.MaxPlayers),
        show("Bounty", serverRow.bounty or playersBounty() or missing),
        show("ServerID", game.JobId ~= "" and game.JobId or nil),
        show("PlaceID", game.PlaceId),
        show("Playtime", formatAge(time())),
        show("ServerAge", "? (chưa tìm được nguồn)"), -- DistributedGameTime was wrong in game
        show("Sea", sea),
    }
    local mine = {
        show("Ken Level (tầm nhìn)", vision and vision.Value),
        show("Moon Stats", moonStatus()),
        show("Race Tier", raceText()),
    }

    local function block(number, lines)
        if sea and sea ~= number then return "Sang Sea " .. number .. " mới xem được" end
        return table.concat(lines(), "\n")
    end
    local function bossLine(name)
        return show(name, table.find(bosses, name) and "Có" or "Không thấy")
    end
    local seas = {
        block(1, function() return { bossLine("Saber Expert"), bossLine("Greybeard") } end),
        block(2, function()
            return { show("Legendary Sword", swordDealer()), bossLine("Darkbeard"), bossLine("Cursed Captain") }
        end),
        block(3, function()
            local indra = false
            for _, name in ipairs(bosses) do
                if name:sub(1, 9) == "rip_indra" then indra = true end
            end
            local spy = ask("spy", "InfoLeviathan", "1")
            local lever = ask("lever", "CheckTempleDoor")
            return {
                show("Mirage Island", islandText("MysticIsland", "Mirage Island")),
                show("Kitsune Island", islandText("KitsuneIsland", "Kitsune Island")),
                show("Frozen Dimension", islandText("FrozenDimension", "Frozen Dimension")),
                show("Prehistoric Island", islandText("PrehistoricIsland", "Prehistoric Island")),
                show("Cake Prince", cakePrinceText(bosses)),
                show("Elite Progress", ask("elite", "EliteHunter", "Progress")),
                show("Rip_Indra", indra and "Có" or "Không thấy"),
                show("Spy Status", spy),
                show("Pull Lever", lever == nil and "?" or (lever ~= false and lever ~= 0 and "Đã gạt" or "Chưa gạt")),
            }
        end),
    }
    return table.concat(server, "\n"), table.concat(mine, "\n"), seas
end

task.spawn(function()
    while alive do
        local ok, err = pcall(function()
            local server, mine, seas = statsText()
            serverInfo:SetDesc(server)
            localInfo:SetDesc(mine)
            for i = 1, 3 do seaInfo[i]:SetDesc(seas[i]) end
        end)
        if not ok then warn("FlouriteHub stats: " .. tostring(err)) end
        task.wait(1)
    end
end)
end

-- ============ EXTRA FARMS AND ISLAND STATUS ============
-- Mob names, positions and remote arguments below are from github.com/ntcong01012000-sudo/y,
-- NOT verified on the current build. Quest ids come from the game's own quest modules.
--<extras>
local function setupExtras()
    local SEA = SEA_BY_PLACE[game.PlaceId]
    local function v3(x, y, z) return Vector3.new(x, y, z) end

    local DATA = {
        core = v3(448.47, 199.36, -441.39),
        castle = v3(-5539.31, 313.80, -2972.37),
        raidMobs = { "Galley Pirate", "Galley Captain", "Raider", "Mercenary", "Vampire", "Zombie", "Snow Trooper",
            "Winter Warrior", "Lab Subordinate", "Horned Warrior", "Magma Ninja", "Lava Pirate", "Ship Deckhand",
            "Ship Engineer", "Ship Steward", "Ship Officer", "Arctic Warrior", "Snow Lurker", "Sea Soldier", "Water Fighter" },
        bone = { mobs = { "Reborn Skeleton", "Living Zombie", "Demonic Soul", "Posessed Mummy" },
            spots = { v3(-8763.72, 165.72, 6159.86), v3(-10144.13, 138.63, 5838.09), v3(-9505.87, 172.10, 6158.99),
                v3(-9582.02, 6.25, 6205.48) } },
        cake = { mobs = { "Cookie Crafter", "Cake Guard", "Baking Staff", "Head Baker" },
            spots = { v3(-2374.14, 37.80, -12125.31), v3(-1598.31, 43.77, -12244.58), v3(-1887.81, 77.62, -12998.35),
                v3(-2216.19, 82.88, -12869.29) } },
        cocoa = { mobs = { "Cocoa Warrior", "Chocolate Bar Battler" }, spots = { v3(402.72, 81.06, -12259.54) } },
        hallowAltar = v3(-8932.32, 146.83, 6062.55),
        mirror = v3(-2151.82, 149.32, -12404.91),
        mirrorArena = v3(-1990.67, 4533, -14973.67),
        mirrorWait = v3(-1943.68, 251.51, -12337.88),
        redDoor = v3(-2681.98, 64.39, -12853.74),
        elites = { "Diablo", "Deandre", "Urban" },
    }

    local function material(name, x, y, z, ...) return { name = name, mobs = { ... }, spots = { v3(x, y, z) } } end
    local MATERIALS = ({
        [1] = {
            material("Angel Wings", -4698, 845, -1912, "Shanda", "Royal Squad", "Royal Soldier"),
            material("Leather + Scrap Metal", -1145, 15, 4350, "Brute", "Pirate"),
            material("Magma Ore", -5815, 84, 8820, "Military Soldier", "Military Spy"),
            material("Fish Tail", 61123, 19, 1569, "Fishman Warrior", "Fishman Commando"),
        },
        [2] = {
            material("Leather + Scrap Metal", -2010.51, 73, -3326.62, "Marine Captain"),
            material("Magma Ore", -5428, 78, -5959, "Magma Ninja", "Lava Pirate"),
            material("Ectoplasm", 911.36, 125.96, 33159.54, "Ship Deckhand", "Ship Engineer", "Ship Steward", "Ship Officer"),
            material("Mystic Droplet", -3385, 239, -10542, "Water Fighter"),
            material("Radioactive Material", 295, 73, -56, "Factory Staff"),
            material("Vampire Fang", -6033, 7, -1317, "Vampire"),
        },
        [3] = {
            material("Scrap Metal", -11975.79, 331.77, -10620.03, "Jungle Pirate", "Forest Pirate"),
            material("Fish Tail", -10993, 332, -8940, "Fishman Raider", "Fishman Captain"),
            material("Conjured Cocoa", 620.63, 78.94, -12581.37, "Chocolate Bar Battler", "Cocoa Warrior"),
            material("Dragon Scale", 6594, 383, 139, "Dragon Crew Archer", "Dragon Crew Warrior"),
            material("Gunpowder", -84.86, 85.62, 6132.01, "Pistol Billionaire"),
            material("Mini Tusk", -13545, 470, -6917, "Mythological Pirate"),
            material("Demonic Wisp", -9495.68, 453.59, 5977.35, "Demonic Soul"),
        },
    })[SEA] or {}

    local warnedAt = {}
    local function warnOnce(text)
        if os.clock() - (warnedAt[text] or -math.huge) > 20 then
            warnedAt[text] = os.clock()
            notify(text)
        end
    end

    -- ---- server queries, never blocking the caller ----
    local replies, busy, askedAt = {}, {}, {}
    local function ask(key, every, ...)
        if CommF and not busy[key] and os.clock() - (askedAt[key] or -math.huge) >= every then
            busy[key], askedAt[key] = true, os.clock()
            task.spawn(function(...)
                local ok, reply = pcall(CommF.InvokeServer, CommF, ...)
                if ok then replies[key] = reply end
                busy[key] = false
            end, ...)
        end
        return replies[key]
    end
    local function boneCount()
        local n = ask("bones", 5, "Bones", "Check")
        return tonumber(n)
    end
    local function materialCount(name)
        local inventory = ask("inventory", 15, "getInventory")
        if type(inventory) ~= "table" then return end
        for _, item in pairs(inventory) do
            if type(item) == "table" and item.Type == "Material" and item.Name == name then return item.Count end
        end
        return 0
    end
    local function tool(name)
        local c = player.Character
        return (c and c:FindFirstChild(name)) or player.Backpack:FindFirstChild(name)
    end

    -- ---- movement and targets ----
    local function on(key) return function() return state[key] == true end end

    local function alivePart(model)
        local part = model:IsA("Model") and model:FindFirstChild("HumanoidRootPart")
        local hum = part and model:FindFirstChildOfClass("Humanoid")
        if part and (not hum or hum.Health > 0) then return part end
    end

    -- a loaded mob first, else the position of one parked in ReplicatedStorage
    local function findAny(names)
        local _, _, root = character()
        if not root then return end
        local best, bestDistance = nil, math.huge
        for _, name in ipairs(names) do
            local model = findEnemy(name)
            if model then
                local d = (model.HumanoidRootPart.Position - root.Position).Magnitude
                if d < bestDistance then best, bestDistance = model, d end
            end
        end
        if best then return best end
        for _, name in ipairs(names) do
            local part = farBoss(name)
            if part then return nil, part end
        end
    end

    local function fly(position, wanted)
        return moveTo(CFrame.new(position + Vector3.new(0, CONFIG.hoverHeight, 0)), wanted)
    end

    -- true when there was something to do
    local function hunt(names, wanted, strike)
        local model, parked = findAny(names)
        if model then
            return true, kill(model, wanted, strike)
        elseif parked then
            fly(parked.Position, function() return wanted() and not findAny(names) end)
            task.wait(1)
            return true, 0
        end
        return false, 0
    end

    local function questFor(mobs)
        local level, best = playerLevel(), nil
        for _, q in ipairs(quests) do
            for _, mob in ipairs(mobs) do
                if not q.boss and mobKey(q.mob) == mobKey(mob) and level and q.minLevel <= level
                    and (not best or q.minLevel > best.minLevel) then best = q end
            end
        end
        return best
    end

    -- farm a fixed set of mobs, visiting their spots in turn while none are loaded
    local spotIndex = {}
    local function farmGroup(group, wanted, withQuest, strike)
        local mobs, q = group.mobs, nil
        if withQuest then
            q = group.quest or questFor(group.mobs)
            if q then
                acceptQuest(q, wanted)
                if not questHeld(q) then return true end
                mobs = { q.mob }
            else
                warnOnce("Không có quest phù hợp cho nhóm quái này, farm không quest")
            end
        end
        -- only loaded mobs: a stale parked copy would hold the character in one place, the spots cover the rest
        local model = findAny(mobs)
        if model then
            local dead = kill(model, wanted, strike)
            if q and accepted == q then kills = kills + dead end
        elseif #group.spots > 0 then
            local id = table.concat(group.mobs, "|")
            local i = (spotIndex[id] or 0) % #group.spots + 1
            spotIndex[id] = i
            local idle = function() return wanted() and not (findAny(mobs)) end
            if fly(group.spots[i], idle) then
                local deadline = os.clock() + 3
                while alive and idle() and os.clock() < deadline do task.wait(0.2) end
            end
        end
        return true
    end

    -- Cake Prince and Dough King are fought behind the Big Mirror
    local function mirrorBoss(name, wanted)
        local model, parked = findAny({ name })
        if not model and not parked then return false end
        local map = workspace:FindFirstChild("Map")
        local loaf = map and map:FindFirstChild("CakeLoaf")
        local mirror = loaf and loaf:FindFirstChild("BigMirror")
        local other = mirror and mirror:FindFirstChild("Other")
        local _, _, root = character()
        if root and other and other.Transparency == 0 and (root.Position - DATA.mirrorArena).Magnitude >= 2000 then
            moveTo(CFrame.new(DATA.mirror), wanted)
            task.wait(1)
        elseif model then
            kill(model, wanted)
        else
            fly(parked.Position, wanted)
        end
        return true
    end

    -- ---- one step per feature, false = nothing to do so the next one gets a turn ----
    local steps = {}
    local function step(key, sea, run)
        table.insert(steps, { key = key, sea = sea, run = run })
    end

    step("pirateRaid", 3, function(wanted)
        local names = {}
        local folder = workspace:FindFirstChild(CONFIG.enemyFolder)
        for _, container in ipairs({ folder, ReplicatedStorage }) do
            for _, m in ipairs(container:GetChildren()) do
                local name = baseName(m.Name)
                local part = table.find(DATA.raidMobs, name) and alivePart(m)
                if part and (part.Position - DATA.castle).Magnitude <= 1500 then
                    if container == folder then
                        kill(m, wanted)
                        return true
                    end
                    table.insert(names, part)
                end
            end
        end
        if not names[1] then return false end
        fly(names[1].Position, wanted)
        task.wait(1)
        return true
    end)

    step("factory", 2, function(wanted)
        local found = hunt({ "Core" }, wanted)
        return found
    end)

    step("ripIndra", 3, function(wanted)
        local names = {}
        local folder = workspace:FindFirstChild(CONFIG.enemyFolder)
        for _, container in ipairs({ folder, ReplicatedStorage }) do
            for _, m in ipairs(container:GetChildren()) do
                if m.Name:sub(1, 9) == "rip_indra" then table.insert(names, baseName(m.Name)) end
            end
        end
        if not names[1] then return false end
        local found = hunt(names, wanted)
        return found
    end)

    step("soulReaper", 3, function(wanted)
        if hunt({ "Soul Reaper" }, wanted) then return true end
        local essence = tool("Hallow Essence")
        if not essence then return false end
        if moveTo(CFrame.new(DATA.hallowAltar), wanted) then
            local _, hum = character()
            if hum and essence.Parent == player.Backpack then hum:EquipTool(essence) end
            task.wait(2)
        end
        return true
    end)

    step("tradeSweet", 3, function()
        if tool("Sweet Chalice") or not tool("God's Chalice") then return false end
        local cocoa = materialCount("Conjured Cocoa")
        if not cocoa then return false end
        if cocoa < 10 then
            warnOnce("Cần 10 Conjured Cocoa để đổi, đang có " .. cocoa)
            return false
        end
        ask("sweetChalice", 10, "SweetChaliceNpc")
        askedAt.inventory = nil
        task.wait(2)
        return true
    end)

    step("doughKing", 3, function(wanted) return mirrorBoss("Dough King", wanted) end)

    local eliteAt = -math.huge
    local function huntElite(wanted)
        local model, parked = findAny(DATA.elites)
        if not model and not parked then return false end
        local window = questWindow()
        local held = false
        if window and window.Visible then
            local text = questText(window)
            for _, name in ipairs(DATA.elites) do
                if text:find(name, 1, true) then held = true end
            end
        end
        if not held and CommF and os.clock() - eliteAt > 10 then
            eliteAt = os.clock()
            accepted = nil
            if window and window.Visible then pcall(CommF.InvokeServer, CommF, "AbandonQuest") end
            pcall(CommF.InvokeServer, CommF, "EliteHunter")
        end
        hunt(DATA.elites, wanted)
        return true
    end
    step("elite", 3, huntElite)

    step("doughFully", 3, function(wanted)
        if mirrorBoss("Dough King", wanted) then return true end
        if tool("Red Key") then
            if CommF then
                pcall(CommF.InvokeServer, CommF, "CakeScientist", "Check")
                pcall(CommF.InvokeServer, CommF, "RaidsNpc", "Check")
            end
            if moveTo(CFrame.new(DATA.redDoor), wanted) then
                local key, _, _ = tool("Red Key")
                local _, hum = character()
                if hum and key and key.Parent == player.Backpack then hum:EquipTool(key) end
                task.wait(2)
            end
            return true
        end
        if tool("Sweet Chalice") then
            ask("doughSpawn", 10, "CakePrinceSpawner", true)
            return farmGroup(DATA.cake, wanted, state.cakeQuest)
        end
        local cocoa = materialCount("Conjured Cocoa")
        if cocoa == nil then
            warnOnce("Đang đọc túi đồ...")
            return true
        end
        if tool("God's Chalice") then
            if cocoa >= 10 then
                ask("sweetChalice", 10, "SweetChaliceNpc")
                askedAt.inventory = nil
                task.wait(2)
                return true
            end
            return farmGroup(DATA.cocoa, wanted, false)
        end
        if cocoa < 10 then return farmGroup(DATA.cocoa, wanted, false) end
        if huntElite(wanted) then return true end -- elites can drop God's Chalice
        return farmGroup(DATA.cake, wanted, state.cakeQuest)
    end)

    step("cakeIsland", 3, function(wanted)
        if mirrorBoss("Cake Prince", wanted) then return true end
        return farmGroup(DATA.cake, wanted, state.cakeQuest)
    end)

    step("bone", 3, function(wanted) return farmGroup(DATA.bone, wanted, state.boneQuest) end)

    step("material", nil, function(wanted)
        for _, group in ipairs(MATERIALS) do
            if group.name == state.materialName then return farmGroup(group, wanted, false) end
        end
        warnOnce("Chọn nguyên liệu trước")
        return false
    end)

    -- ---- mastery: wear the mob down with melee/sword, finish with the chosen tool ----
    -- Skills aim where the player points. While finishing, the Vector3 a tool sends through its own
    -- "RemoteEvent" is swapped for the target (behaviour taken from a public script).
    if hookmetamethod and getnamecallmethod and checkcaller and not env.FlouriteAimHooked then
        local wrap = newcclosure or function(f) return f end
        env.FlouriteAimHooked = pcall(function()
            local original
            original = hookmetamethod(game, "__namecall", wrap(function(self, ...)
                -- no ':' calls in here, they would overwrite getnamecallmethod()
                local aim = env.FlouriteAim
                if aim and not checkcaller() and getnamecallmethod() == "FireServer" and typeof((...)) == "Vector3"
                    and self.Name == "RemoteEvent" and self.Parent and self.Parent.ClassName == "Tool" then
                    return original(self, aim, select(2, ...))
                end
                return original(self, ...)
            end))
        end)
    end

    -- normal hit where the weapon has one (not every fruit does), then the next skill
    local function finish(model, kind)
        local held = equip()
        if not held then
            warnOnce("Không có vũ khí loại " .. kind .. " trong túi")
            return
        end
        if not kind_is_m1_off(kind) then basicAttack(held, kind, { model }) end
        useSkill(kind)
    end

    local function masteryStrike(model)
        local kind = state.masteryTool or "Blox Fruit"
        local healthy = {}
        for _, m in ipairs(attackList(model)) do
            local h = m:FindFirstChildOfClass("Humanoid")
            if h and h.MaxHealth > 0 and h.Health / h.MaxHealth * 100 > CONFIG.masteryHealth then
                table.insert(healthy, m)
            end
        end
        if healthy[1] then
            state.override = (state.weapon == "Sword") and "Sword" or "Melee"
            env.FlouriteAim = nil
            if equip() then attack(healthy) end
        else
            state.override = kind
            if kind == "Gun" or kind == "Blox Fruit" then
                finish(model, kind)
            elseif equip() then
                attack({ model })
            end
        end
    end

    step("mastery", nil, function(wanted)
        local kind = state.masteryType or "Level"
        local group
        if kind == "Level" then
            local q = bestQuest() -- read every step, so a level up moves on to the next area
            if not q then warnOnce("Không đọc được quest theo level") return false end
            local spots = mobSpots(q)
            if not spots[1] and not findEnemy(q.mob) then warnOnce("Không biết bãi của " .. q.mob) return false end
            group = { mobs = { q.mob }, spots = spots, quest = q }
        else
            if SEA ~= 3 then warnOnce("Mastery " .. kind .. " chỉ có ở Sea 3") return false end
            group = kind == "Bone" and DATA.bone or DATA.cake
            if kind == "Cake" and state.cakeIsland and mirrorBoss("Cake Prince", wanted) then return true end
        end
        local ok, result = pcall(farmGroup, group, wanted, state.masteryQuest, masteryStrike)
        state.override, env.FlouriteAim = nil, nil
        if not ok then error(result, 0) end
        return result
    end)

    -- mastery goes ahead of Cake Island and Bone, otherwise it never gets a turn while they are on
    local masteryEntry = table.remove(steps)
    for i, entry in ipairs(steps) do
        if entry.key == "cakeIsland" then table.insert(steps, i, masteryEntry) break end
    end

    local visited = {}
    local function collectChest(wanted)
        local _, _, root = character()
        if not root then return false end
        local best, bestDistance = nil, math.huge
        for _, chest in ipairs(CollectionService:GetTagged("_ChestTagged")) do
            if chest:IsDescendantOf(workspace) and not chest:GetAttribute("IsDisabled")
                and os.clock() >= (visited[chest] or 0) then
                local d = (chest:GetPivot().Position - root.Position).Magnitude
                if d < bestDistance then best, bestDistance = chest, d end
            end
        end
        if not best then return false end
        if moveTo(CFrame.new(best:GetPivot().Position), wanted) then
            local _, _, body = character()
            if body and firetouchinterest and best:IsA("BasePart") then
                firetouchinterest(body, best, 0)
                firetouchinterest(body, best, 1)
            end
            task.wait(0.4)
            visited[best] = os.clock() + 60
        end
        return true
    end

    -- đường dẫn bệ triệu hồi lấy theo script công khai, chưa kiểm chứng
    step("darkbeard", 2, function(wanted)
        if hunt({ "Darkbeard" }, wanted) then return true end
        local fist = tool("Fist of Darkness")
        if not fist then return false end
        local map = workspace:FindFirstChild("Map")
        local arena = map and map:FindFirstChild("DarkbeardArena")
        local summoner = arena and arena:FindFirstChild("Summoner")
        local altar = summoner and summoner:FindFirstChild("Detection")
        if not altar then
            warnOnce("Không thấy bệ triệu hồi Darkbeard, hãy tới Dark Arena")
            return false
        end
        if moveTo(CFrame.new(altar.Position), wanted) then
            local _, hum, root = character()
            if hum and fist.Parent == player.Backpack then hum:EquipTool(fist) end
            if root and firetouchinterest then
                firetouchinterest(root, altar, 0)
                firetouchinterest(root, altar, 1)
            end
            task.wait(2)
        end
        return true
    end)

    step("darkChest", 2, function(wanted)
        if tool("Fist of Darkness") or findAny({ "Darkbeard" }) then return false end
        return collectChest(wanted)
    end)

    step("chest", nil, collectChest)

    -- ---- quest (tên remote theo script công khai, chưa kiểm chứng) ----
    local function questMobs(mob, wanted)
        local spots = {}
        for _, q in ipairs(quests) do
            if not q.boss and mobKey(q.mob) == mobKey(mob) then spots = mobSpots(q) break end
        end
        return farmGroup({ mobs = { mob }, spots = spots }, wanted, false)
    end
    local startedAt = {}
    local function lineQuest(id, seaNumber, remote, who, questName, mob, boss)
        step(id, seaNumber, function(wanted)
            local progress = tonumber(ask(id, 5, remote, who))
            if progress == 0 then
                local window = questWindow()
                if not (window and window.Visible) and os.clock() - (startedAt[id] or -60) >= 10 then
                    startedAt[id], accepted = os.clock(), nil
                    pcall(CommF.InvokeServer, CommF, "StartQuest", questName, 1)
                end
                return questMobs(mob, wanted)
            elseif progress == 1 then
                if not hunt({ boss }, wanted) then warnOnce("Đang chờ " .. boss .. " xuất hiện") return false end
                return true
            elseif progress then
                warnOnce("Bước tiếp theo của quest này phải tự làm tay")
            end
            return false
        end)
    end
    lineQuest("bartilo", 2, "BartiloQuestProgress", "Bartilo", "BartiloQuest", "Swan Pirate", "Jeremy")
    lineQuest("citizen", 3, "CitizenQuestProgress", "Citizen", "CitizenQuest", "Forest Pirate", "Captain Elephant")

    local hakiBosses = { "Stone", "Hydra Leader", "Island Empress", "Kilo Admiral", "Captain Elephant", "Beautiful Pirate" }
    step("rainbow", 3, function(wanted)
        local window = questWindow()
        if window and window.Visible then
            local text = questText(window)
            for _, name in ipairs(hakiBosses) do
                if text:find(name, 1, true) then
                    if not hunt({ name }, wanted) then warnOnce("Đang chờ " .. name) return false end
                    return true
                end
            end
        end
        if CommF and os.clock() - (startedAt.rainbow or -60) >= 15 then
            startedAt.rainbow, accepted = os.clock(), nil
            pcall(CommF.InvokeServer, CommF, "HornedMan", "Bet")
        end
        return false
    end)

    -- đứng cạnh quái cho nó đánh để tăng EXP Ken; máu thấp thì bay lên hồi
    step("kenFarm", nil, function(wanted)
        local q = bestQuest()
        local _, hum, root = character()
        if not q or not hum or not root then return false end
        if hum.Health < hum.MaxHealth * 0.4 then
            fly(root.Position + Vector3.new(0, 100, 0), wanted)
            task.wait(3)
            return true
        end
        local mob = findEnemy(q.mob)
        if not mob then return questMobs(q.mob, wanted) end
        moveTo(mob.HumanoidRootPart.CFrame * CFrame.new(0, 0, 4), wanted)
        task.wait(0.5)
        return true
    end)

    -- position of an NPC, enemy spawn or island as the running game has it; the fallback constant is
    -- only for what the client has not loaded (Sea 1 constants predate the Update 30 rework)
    local function livePos(name, fallback)
        for _, root in ipairs({ workspace, ReplicatedStorage }) do
            local npcs = root:FindFirstChild("NPCs")
            local npc = npcs and npcs:FindFirstChild(name)
            if npc then return npc:GetPivot().Position end
        end
        local origin = workspace:FindFirstChild("_WorldOrigin")
        for _, folder in ipairs({ "EnemySpawns", "Locations" }) do
            local list = origin and origin:FindFirstChild(folder)
            for _, part in ipairs(list and list:GetChildren() or {}) do
                if part:IsA("BasePart") and part.Name:gsub("%s*%[.*$", "") == name then return part.Position end
            end
        end
        return fallback
    end

    -- ---- weapons, berries, Sea 2 ----
    -- Remote arguments, map object names and positions: github.com/AntonioJhony1313/TonToinHub,
    -- NOT verified on the current build. Item names are recalled from the game, not measured.
    do
        local ITEM = { saber = "Saber", pole = "Pole (1st Form)", saw = "Shark Saw" }
        local SPOT = {
            jungle = v3(-1598.09, 35.55, 153.38), desert = v3(894.49, 5.14, 4392.43),
            saberExpert = v3(-1458.90, 29.89, -50.63), mobLeader = v3(-2844.73, 7.42, 5356.67),
            relic = v3(-1404.92, 29.98, 3.81), thunderGod = v3(-7994.98, 5761.03, -2088.65),
            theSaw = v3(-784.90, 72.43, 1603.58), iceDoor = v3(1347.71, 37.38, -1325.65),
        }

        local function path(root, ...)
            for _, name in ipairs({ ... }) do root = root and root:FindFirstChild(name) end
            return root
        end
        local function call(...)
            if not CommF then return false end
            return pcall(CommF.InvokeServer, CommF, ...)
        end
        -- true / false, nil while the inventory has not been read yet
        local function owned(name)
            if tool(name) then return true end
            local inventory = ask("inventory", 15, "getInventory")
            if type(inventory) ~= "table" then return nil end
            for _, item in pairs(inventory) do
                if type(item) == "table" and item.Name == name then return true end
            end
            return false
        end
        local function equipItem(name)
            local _, hum = character()
            local item = tool(name)
            if hum and item and item.Parent == player.Backpack then hum:EquipTool(item) task.wait(0.3) end
            return tool(name)
        end
        local function touch(part, with)
            local _, _, root = character()
            with = with or root
            if firetouchinterest and with and part and part:IsA("BasePart") then
                firetouchinterest(with, part, 0)
                task.wait(0.1)
                firetouchinterest(with, part, 1)
            end
        end
        local function go(position, wanted) return moveTo(CFrame.new(position), wanted) end
        local function level(need, what)
            local have = playerLevel()
            if have and have >= need then return true end
            warnOnce(what .. " cần level " .. need)
            return false
        end
        -- fight a boss; when it is not up, optionally wait at its spawn
        local function bossAt(name, position, wanted, wait)
            if hunt({ name }, wanted) then return true end
            warnOnce("Đang chờ " .. name .. " xuất hiện")
            if not wait then return false end
            fly(position, function() return wanted() and not findAny({ name }) end)
            task.wait(1)
            return true
        end

        -- the torch has no known position on this build, so it is looked up by name
        local function findTorch(jungle)
            for _, d in ipairs(jungle:GetDescendants()) do
                if d.Name == "Torch" then
                    if d:IsA("BasePart") and d:FindFirstChildOfClass("TouchTransmitter") then return d end
                    local t = d:FindFirstChildWhichIsA("TouchTransmitter", true)
                    if t and t.Parent:IsA("BasePart") then return t.Parent end
                end
            end
        end
        local function dumpTouch(file, root)
            if not writefile then return end
            local lines = {}
            for _, d in ipairs(root:GetDescendants()) do
                if d:IsA("TouchTransmitter") or d:IsA("ProximityPrompt") or d:IsA("ClickDetector") then
                    local pos = d.Parent:IsA("BasePart") and tostring(d.Parent.Position) or "?"
                    table.insert(lines, d.ClassName .. " " .. d.Parent:GetFullName() .. " @ " .. pos)
                end
            end
            pcall(writefile, file, table.concat(lines, "\n"))
        end

        local function saberStep(wanted)
            local have = owned(ITEM.saber)
            if have == nil then return false end
            if have then warnOnce("Đã có Saber") return false end
            if not level(200, "Saber") then return false end

            local jungle = path(workspace, "Map", "Jungle")
            local final = path(jungle, "Final", "Part")
            local door = path(jungle, "QuestPlates", "Door")
            if not final or not door then
                warnOnce("Chưa thấy Map.Jungle (Final/QuestPlates); nếu đã đứng ở Jungle, bấm Xuất toạ độ")
                go(livePos("Jungle", SPOT.jungle), wanted)
                task.wait(2)
                return true
            end
            if final.Transparency ~= 0 then
                return bossAt("Saber Expert", livePos("Saber Expert", SPOT.saberExpert), wanted, true)
            end
            if door.Transparency == 0 then
                for i = 1, 5 do
                    local button = path(jungle, "QuestPlates", "Plate" .. i, "Button")
                    if not button then warnOnce("Không thấy Plate" .. i) return true end
                    if not go(button.Position, wanted) then return true end
                    touch(button)
                    task.wait(0.5)
                end
                task.wait(1)
                return true
            end

            local burn = path(workspace, "Map", "Desert", "Burn")
            local curtain = path(burn, "Part")
            if not curtain then
                warnOnce("Chưa thấy Map.Desert.Burn; nếu đã đứng ở Desert, bấm Xuất toạ độ")
                go(livePos("Desert", SPOT.desert), wanted)
                task.wait(2)
                return true
            end
            if curtain.Transparency == 0 then
                if not tool("Torch") then
                    local torch = findTorch(jungle)
                    if not torch then
                        dumpTouch("FlouriteHub_saber.txt", jungle)
                        warnOnce("Không tìm thấy Torch, đã ghi FlouriteHub_saber.txt")
                        go(livePos("Jungle", SPOT.jungle), wanted)
                        task.wait(3)
                        return true
                    end
                    if go(torch.Position, wanted) then touch(torch) task.wait(1) end
                    return true
                end
                local item = equipItem("Torch")
                local fire = path(burn, "Fire")
                if go(curtain.Position, wanted) and item and fire then
                    touch(fire, item:FindFirstChild("Handle"))
                    task.wait(1)
                end
                return true
            end

            local ok, sick = call("ProQuestProgress", "SickMan")
            if not ok then return false end
            if sick ~= 0 then
                call("ProQuestProgress", "GetCup")
                task.wait(0.5)
                local cup = equipItem("Cup")
                if cup then
                    call("ProQuestProgress", "FillCup", cup)
                    task.wait(0.5)
                    call("ProQuestProgress", "SickMan")
                end
                task.wait(1)
                return true
            end
            local asked, son = call("ProQuestProgress", "RichSon")
            if not asked then return false end
            if son == 0 then
                return bossAt("Mob Leader", livePos("Mob Leader", SPOT.mobLeader), wanted, true)
            elseif son == 1 then
                call("ProQuestProgress", "RichSon")
                task.wait(0.5)
                if equipItem("Relic") and go(final.Position, wanted) then
                    touch(final)
                    call("ProQuestProgress", "PlaceRelic")
                end
            end
            task.wait(1)
            return true
        end
        step("saber", 1, saberStep)

        local function dropStep(item, boss, spot, label)
            return function(wanted)
                local have = owned(item)
                if have == nil then return false end
                if have then warnOnce("Đã có " .. label) return false end
                local names = type(boss) == "table" and boss or { boss }
                local model, parked = findAny(names)
                if not model and not parked then
                    warnOnce("Đang chờ " .. names[1] .. " xuất hiện")
                    return false
                end
                local _, dead = hunt(names, wanted)
                if dead and dead > 0 then askedAt.inventory = nil replies.inventory = nil end
                return true
            end
        end
        step("pole", 1, dropStep(ITEM.pole, { "Lightning God", "Thunder God" }, SPOT.thunderGod, "Pole v1"))
        step("saw", 1, dropStep(ITEM.saw, "The Saw", SPOT.theSaw, "Shark Saw"))

        step("sea2", 1, function(wanted)
            if not level(700, "Sea 2") then return false end
            local door = path(workspace, "Map", "Ice", "Door")
            if not door then
                warnOnce("Chưa thấy Map.Ice.Door; nếu đã đứng ở Frozen Village, bấm Xuất toạ độ")
                go(livePos("Frozen Village", SPOT.iceDoor), wanted)
                task.wait(2)
                return true
            end
            if door.CanCollide and door.Transparency == 0 then
                call("DressrosaQuestProgress", "Detective")
                task.wait(0.5)
                if not (equipItem("Key") or equipItem("Special Key")) then
                    warnOnce("Chưa nhận được Key từ Detective")
                    task.wait(3)
                    return true
                end
                if go(door.Position, wanted) then touch(door) task.wait(1) end
                return true
            end
            if hunt({ "Ice Admiral" }, wanted) then return true end
            -- no boss up: report to the detective, then travel; works only if he is already beaten
            call("DressrosaQuestProgress", "Detective")
            task.wait(0.5)
            call("TravelDressrosa")
            warnOnce("Đang chờ Ice Admiral hoặc chuyển Sea")
            task.wait(3)
            return true
        end)

        -- bushes are tagged "BerryBush"; a bush with berries carries their names as attributes
        local skipBush = {}
        local function hasBerry(bush)
            for _, value in pairs(bush:GetAttributes()) do
                if type(value) == "string" and value ~= "" then return true end
            end
            return false
        end
        step("berry", nil, function(wanted)
            local _, _, root = character()
            if not root then return false end
            local best, bestHolder, bestDistance = nil, nil, math.huge
            for _, bush in ipairs(CollectionService:GetTagged("BerryBush")) do
                local holder = bush.Parent and bush.Parent:IsA("PVInstance") and bush.Parent or bush
                if bush:IsDescendantOf(workspace) and holder:IsA("PVInstance") and hasBerry(bush)
                    and os.clock() >= (skipBush[bush] or 0) then
                    local d = (holder:GetPivot().Position - root.Position).Magnitude
                    if d < bestDistance then best, bestHolder, bestDistance = bush, holder, d end
                end
            end
            if not best then
                warnOnce("Không có bụi berry nào đang tải quanh đây")
                return false
            end
            if not go(bestHolder:GetPivot().Position, wanted) then return true end
            task.wait(0.5)
            local prompts = 0
            for _, d in ipairs(bestHolder:GetDescendants()) do
                if wanted() and d:IsA("ProximityPrompt") and d.Enabled and fireproximityprompt then
                    local part = d.Parent
                    if part:IsA("Attachment") then part = part.Parent end
                    if part:IsA("BasePart") then go(part.Position, wanted) end
                    pcall(fireproximityprompt, d)
                    prompts = prompts + 1
                    task.wait(0.5)
                end
            end
            if prompts == 0 then
                dumpTouch("FlouriteHub_berry.txt", bestHolder)
                warnOnce("Bụi berry không có ProximityPrompt, đã ghi FlouriteHub_berry.txt")
            end
            -- a bush that keeps its berries must not hold the character forever
            if prompts == 0 or hasBerry(best) then skipBush[best] = os.clock() + 60 end
            return true
        end)
    end

    -- called by the farm loop; earlier entries win
    state.extraStep = function()
        for _, entry in ipairs(steps) do
            if state[entry.key] then
                if entry.sea and entry.sea ~= SEA then
                    warnOnce("Tính năng " .. entry.key .. " chỉ có ở Sea " .. entry.sea)
                elseif entry.run(on(entry.key)) then
                    return true
                end
            end
        end
        return false
    end

    -- ---- UI ----
    local function refresh()
        local any = false
        for _, entry in ipairs(steps) do
            if state[entry.key] and (not entry.sea or entry.sea == SEA) then any = true end
        end
        state.extra = any
    end
    local function switch(id, title, key)
        Farm:AddToggle(id, { Title = title, Default = false }):OnChanged(function(v)
            state[key] = v
            refresh()
        end)
    end
    local function paragraph(title) return Farm:AddParagraph({ Title = title, Content = "..." }) end

    -- ---- tab Quest ----
    local Quest = Window:AddTab({ Title = "Quest", Icon = "scroll" })
    local function questSwitch(id, title, key)
        Quest:AddToggle(id, { Title = title, Default = false }):OnChanged(function(v)
            state[key] = v
            refresh()
        end)
    end
    Quest:AddSection("Vũ khí (Sea 1)")
    questSwitch("Saber", "Auto Unlock Saber", "saber")
    questSwitch("PoleV1", "Auto Pole v1", "pole")
    questSwitch("SawSword", "Auto Saw Sword", "saw")

    Quest:AddSection("Berries")
    questSwitch("Berry", "Auto Harvest Berries", "berry")

    Quest:AddSection("Sea")
    questSwitch("Sea2", "Auto Sea 2", "sea2")

    Quest:AddSection("Bartilo Quest")
    questSwitch("Bartilo", "Auto Bartilo Quest", "bartilo")
    Quest:AddSection("Citizen Quest")
    questSwitch("Citizen", "Auto Citizen Quest", "citizen")
    Quest:AddSection("Horned Man Quest")
    questSwitch("Rainbow", "Auto Horned Man Quest (Rainbow Haki)", "rainbow")

    Quest:AddSection("Ken")
    questSwitch("KenFarm", "Auto Farm Ken", "kenFarm")
    local kenRun = 0
    Quest:AddToggle("KenV2", { Title = "Auto Upgrade Ken V2 (tốn 5M Beli)", Default = false }):OnChanged(function(v)
        kenRun = kenRun + 1
        local mine = kenRun
        if not v then return end
        task.spawn(function()
            while alive and kenRun == mine do
                if CommF then
                    pcall(CommF.InvokeServer, CommF, "KenTalk2", "Start")
                    task.wait(1)
                    if kenRun == mine then pcall(CommF.InvokeServer, CommF, "KenTalk2", "Buy") end
                end
                task.wait(60)
            end
        end)
    end)

    -- ---- Raid, Law, Hungry Man, Shipwright ----
    -- own function: a fresh register frame, the outer ones are close to Luau's limit
    ;(function()
        -- Chip names, remotes and Law objects: public scripts (github.com/AntonioJhony1313/TonToinHub,
        -- github.com/aumondepzaicuto/aumonzaidep). The Sea 3 raid button, "Awakener" and the raid timer
        -- paths are recalled. NONE of this is verified on the current build.
        -- The game's own chip list is preferred (module path recalled, not verified). The fallback predates
        -- the String -> Spider rename; Rumble is left out because its raid was removed.
        local CHIPS = { "Flame", "Ice", "Quake", "Light", "Dark", "String", "Magma",
            "Human: Buddha", "Sand", "Bird: Phoenix", "Dough" }
        local CHIPS_FROM_GAME = false
        do
            local module = ReplicatedStorage:FindFirstChild("Raids")
            local ok, data = pcall(function() return module and require(module) end)
            local found = {}
            if ok and type(data) == "table" then
                for _, group in ipairs({ "raids", "advancedRaids" }) do
                    for _, name in pairs(type(data[group]) == "table" and data[group] or {}) do
                        if type(name) == "string" then table.insert(found, name) end
                    end
                end
            end
            if #found > 0 then CHIPS, CHIPS_FROM_GAME = found, true end
        end
        local RENAMED = { Spider = "String" } -- fruit name -> older chip name
        local BY_FRUIT = "Theo trái đang ăn"
        local CHEAP = 1000000 -- a fruit is only traded when its dealer price is below this
        local RAID_CHIP, LAW_CHIP = "Special Microchip", "Microchip"
        local POS = {
            sea2Button = v3(-6438.74, 250.65, -4501.51), order = v3(-6217.20, 28.05, -5053.14),
            citizen = v3(-12443.87, 332.40, -7675.49),
        }
        state.raidChip = BY_FRUIT
        if not CHIPS_FROM_GAME then warn("FlouriteHub: không đọc được danh sách chip của game, dùng danh sách dự phòng") end

        local function call(...)
            if not CommF then return false end
            return pcall(CommF.InvokeServer, CommF, ...)
        end
        local function path(root, ...)
            for _, name in ipairs({ ... }) do root = root and root:FindFirstChild(name) end
            return root
        end

        -- ---- raid state ----
        local function timerShown()
            local main = path(player, "PlayerGui", "Main")
            for _, node in ipairs({ path(main, "Timer") or false, path(main, "TopHUDList", "RaidTimer") or false }) do
                if node and node.Visible then return true end
            end
            return false
        end
        -- highest numbered "Island N" close enough to belong to this raid
        local function raidIsland()
            local _, _, root = character()
            local locations = path(workspace, "_WorldOrigin", "Locations")
            if not root or not locations then return end
            for i = 5, 1, -1 do
                for _, part in ipairs(locations:GetChildren()) do
                    if part.Name == "Island " .. i and (part.Position - root.Position).Magnitude <= 4500 then
                        return part, i
                    end
                end
            end
        end
        local function inRaid() return timerShown() or raidIsland() ~= nil end

        -- ---- fruits ----
        local prices
        local function fruitPrices()
            if prices then return prices end
            local ok, list = call("GetFruits")
            if not ok or type(list) ~= "table" then return end
            local map = {}
            for _, fruit in pairs(list) do
                if type(fruit) == "table" and fruit.Name and tonumber(fruit.Price) then map[fruit.Name] = tonumber(fruit.Price) end
            end
            if next(map) then prices = map end
            return prices
        end
        -- physical fruits only: the eaten fruit tool has no "EatRemote"
        local function heldFruits()
            local found = {}
            for _, bag in ipairs({ player.Character or false, player.Backpack }) do
                for _, item in ipairs(bag and bag:GetChildren() or {}) do
                    if item:IsA("Tool") and item:FindFirstChild("EatRemote", true) then
                        table.insert(found, { tool = item, name = item:GetAttribute("OriginalName") or item.Name })
                    end
                end
            end
            return found
        end
        local function cheapest(list, map, skip)
            local best, bestPrice
            for _, fruit in ipairs(list) do
                local price = map[fruit.name]
                if price and price < CHEAP and not (skip and skip[fruit.name]) and (not bestPrice or price < bestPrice) then
                    best, bestPrice = fruit, price
                end
            end
            return best, bestPrice
        end

        local function chipName()
            if state.raidChip ~= BY_FRUIT then return state.raidChip end
            local data = path(player, "Data", "DevilFruit")
            local eaten = data and tostring(data.Value) or ""
            for _, chip in ipairs(CHIPS) do
                local key = chip:gsub("^.-: ", "")
                if eaten:find(key, 1, true) then return chip end
            end
            for new, old in pairs(RENAMED) do
                if eaten:find(new, 1, true) and table.find(CHIPS, old) then return old end
            end
        end

        -- ---- buying the raid chip ----
        local nextBuy, asking, declined = 0, nil, {}
        local function buyWith(chip, fruit)
            local _, hum = character()
            if fruit then
                if not hum or not fruit.tool.Parent then return end
                if fruit.tool.Parent == player.Backpack then hum:EquipTool(fruit.tool) task.wait(0.5) end
            end
            local ok, reply = call("RaidsNpc", "Select", chip)
            task.wait(1)
            if tool(RAID_CHIP) then
                state.boughtChip = chip
                local paid = "bằng Beli"
                if fruit and not fruit.tool.Parent then paid = "bằng " .. fruit.name
                elseif fruit then paid = "(trái " .. fruit.name .. " vẫn còn)" end
                notify("Đã mua chip " .. chip .. " " .. paid)
            else
                nextBuy = os.clock() + 60
                notify("Chưa mua được chip " .. chip .. ": " .. tostring(ok and reply or "lỗi gọi remote"))
            end
        end
        local function loadAndBuy(chip, stored)
            call("LoadFruit", stored.name)
            task.wait(1)
            for _, fruit in ipairs(heldFruits()) do
                if fruit.name == stored.name then buyWith(chip, fruit) return end
            end
            nextBuy = os.clock() + 60
            notify("Không lấy được " .. stored.name .. " ra khỏi kho")
        end

        local function buyStep()
            if not state.autoBuyChip or os.clock() < nextBuy then return end
            if state.doughRaid or state.phoenixRaid then return end -- those buy their own chip
            if asking and os.clock() - asking < 120 then return end
            if SEA ~= 2 and SEA ~= 3 then warnOnce("Chip raid chỉ mua được ở Sea 2 hoặc 3") return end
            if not character() or tool(RAID_CHIP) or inRaid() then return end
            local level = playerLevel()
            if not level or level < 1100 then warnOnce("Mua chip cần level 1100") return end
            local chip = chipName()
            if not chip then warnOnce("Không xác định được chip theo trái đang ăn, hãy chọn chip") return end
            local map = fruitPrices()
            if not map then warnOnce("Chưa đọc được giá trái, chưa mua chip") return end
            nextBuy = os.clock() + 10

            local held = heldFruits()
            if #held > 0 then
                local fruit = cheapest(held, map)
                -- the server picks the payment itself, so nothing is bought while only a dear fruit is carried
                if fruit then buyWith(chip, fruit)
                else warnOnce("Đang cầm trái từ 1M trở lên hoặc không rõ giá, hãy cất trái rồi mới mua chip") end
                return
            end

            local ok, inventory = call("getInventoryFruits")
            if not ok or type(inventory) ~= "table" then warnOnce("Không đọc được kho trái") return end
            local stored = {}
            for _, fruit in pairs(inventory) do
                if type(fruit) == "table" and fruit.Name then table.insert(stored, { name = fruit.Name }) end
            end
            local fruit, price = cheapest(stored, map, not state.cheapFruit and declined or nil)
            if not fruit then buyWith(chip) return end
            if state.cheapFruit then loadAndBuy(chip, fruit) return end

            asking = os.clock()
            local shown = pcall(function()
                Window:Dialog({
                    Title = "Mua chip " .. chip,
                    Content = "Dùng trái " .. fruit.name .. " (giá " .. price .. " Beli) để mua chip?",
                    Buttons = {
                        { Title = "Dùng", Callback = function()
                            asking = nil
                            if state.autoBuyChip then task.spawn(loadAndBuy, chip, fruit) end
                        end },
                        { Title = "Không", Callback = function() asking, declined[fruit.name] = nil, true end },
                    },
                })
            end)
            if not shown then asking = nil warnOnce("Không mở được hộp xác nhận") end
        end

        -- ---- Law chip ----
        local nextLaw = 0
        local function lawBuyStep()
            if not state.lawBuy or os.clock() < nextLaw then return end
            if SEA ~= 2 then warnOnce("Law chỉ có ở Sea 2") return end
            if not character() or tool(LAW_CHIP) or findAny({ "Order" }) or inRaid() then return end
            nextLaw = os.clock() + 15
            local ok, reply = call("BlackbeardReward", "Microchip", "2")
            task.wait(1)
            if not tool(LAW_CHIP) then
                nextLaw = os.clock() + 60
                notify("Chưa mua được chip Law (cần Fragment): " .. tostring(ok and reply or "lỗi gọi remote"))
            end
        end

        -- ---- farm steps ----
        local function press(detector, wanted, fallback)
            local part = detector and detector.Parent
            local goal = part and part:IsA("BasePart") and part.Position or fallback
            if not goal or not moveTo(CFrame.new(goal), wanted) then return false end
            if not detector or not fireclickdetector then
                warnOnce(detector and "Executor không có fireclickdetector" or "Không thấy nút gọi raid")
                task.wait(3)
                return false
            end
            local _, hum = character()
            if hum then hum:UnequipTools() end
            task.wait(0.3)
            fireclickdetector(detector)
            return true
        end

        local startedRaid = -math.huge
        local function raidStep(wanted)
            if SEA ~= 2 and SEA ~= 3 then warnOnce("Raid chỉ có ở Sea 2 hoặc 3") return false end
            local island = raidIsland()
            if island or timerShown() then
                local _, _, root = character()
                if not root then return true end
                local near = enemiesNear(root.Position, 1000)
                if not near[1] and island then near = enemiesNear(island.Position, 1000) end
                local best, bestDistance = nil, math.huge
                for _, m in ipairs(near) do
                    local d = (m.HumanoidRootPart.Position - root.Position).Magnitude
                    if d < bestDistance then best, bestDistance = m, d end
                end
                if best then
                    kill(best, wanted)
                elseif island then
                    moveTo(CFrame.new(island.Position + Vector3.new(0, 60, 0)), wanted)
                    task.wait(0.5)
                end
                return true
            end
            if not tool(RAID_CHIP) then return false end
            if os.clock() - startedRaid < 25 then return true end -- waiting for the teleport
            local map = path(workspace, "Map")
            local base = path(map, SEA == 2 and "CircleIsland" or "Boat Castle")
            local detector = path(base, "RaidSummon2", "Button", "Main", "ClickDetector")
            local fallback = SEA == 2 and POS.sea2Button or DATA.castle
            if press(detector, wanted, fallback) then startedRaid = os.clock() end
            return true
        end

        local startedLaw = -math.huge
        local function lawStep(wanted)
            if hunt({ "Order" }, wanted) then return true end
            if not tool(LAW_CHIP) then return false end
            if os.clock() - startedLaw < 20 then return true end
            local detector = path(workspace, "Map", "CircleIsland", "RaidSummon", "Button", "Main", "ClickDetector")
            if press(detector, wanted, POS.order) then startedLaw = os.clock() end
            return true
        end

        local nextTalk, nextFruit = 0, 0
        local function hungryStep(wanted)
            local level = playerLevel()
            if not level or level < 1800 then warnOnce("Hungry Man cần level 1800") return false end
            if tool("Fruit Bowl") then
                if os.clock() < nextTalk then return false end
                -- fallback position from a public script
                if moveTo(CFrame.new(livePos("Hungry Man", v3(-10919, 624, -10268))), wanted) then
                    nextTalk = os.clock() + 60
                    call("KenTalk2", "Start")
                    task.wait(1)
                    local ok, reply = call("KenTalk2", "Buy")
                    notify("Hungry Man trả lời: " .. tostring(ok and reply or "lỗi gọi remote"))
                end
                return true
            end
            local missing
            for _, name in ipairs({ "Apple", "Banana", "Pineapple" }) do
                if not tool(name) then missing = name break end
            end
            if not missing then
                if moveTo(CFrame.new(livePos("Citizen", POS.citizen)), wanted) then
                    call("CitizenQuestProgress", "Citizen")
                    task.wait(2)
                end
                return true
            end
            local progress = tonumber(ask("hungry", 5, "CitizenQuestProgress", "Citizen"))
            if progress ~= 3 then
                if progress then warnOnce("Làm xong Citizen Quest (có Musketeer Hat) trước") end
                return false
            end
            if os.clock() < nextFruit then return false end
            local item = workspace:FindFirstChild(missing, true)
            local part = item and (item:IsA("BasePart") and item or item:FindFirstChildWhichIsA("BasePart", true))
            if not part then
                nextFruit = os.clock() + 5
                warnOnce("Chưa thấy " .. missing .. " trên map")
                return false
            end
            if moveTo(CFrame.new(part.Position), wanted) then
                local _, _, root = character()
                if root and firetouchinterest then
                    firetouchinterest(root, part, 0)
                    firetouchinterest(root, part, 1)
                end
                task.wait(1)
                nextFruit = os.clock() + 2
            end
            return true
        end

        -- The Shipwright Teacher's remote is not known: take the quest by hand, or fill
        -- CONFIG.shipwrightRemote with the arguments written by the NPC logger below.
        local sharks, accepted = 0, false
        local function shipwrightStep(wanted)
            if sharks >= 20 then warnOnce("Đã giết đủ 20 Shark, quay lại Shipwright Teacher") return false end
            if not accepted and CONFIG.shipwrightRemote then
                accepted = call(table.unpack(CONFIG.shipwrightRemote))
            end
            local found, dead = hunt({ "Shark" }, wanted)
            if not found then warnOnce("Chưa có Shark quanh đây, hãy lái thuyền ra biển") return false end
            sharks = sharks + (dead or 0)
            return true
        end

        step("hungry", 3, hungryStep)
        step("shipwright", 3, shipwrightStep)
        step("law", 2, lawStep)
        step("raid", nil, raidStep)
        -- a running raid goes ahead of everything else
        table.insert(steps, 1, table.remove(steps))

        -- Dough and Phoenix are advanced raids: the chip costs Fragments (or a fruit of 1M and up, which is
        -- never used here). Unlock remotes and positions are from TonToinHub, NOT verified on this build.
        POS.sickScientist = v3(-2812.77, 254.80, -12595.56)
        local nextAdvanced = 0
        local function unlockPhoenix(wanted, eaten)
            if SEA ~= 3 then warnOnce("Mở raid Phoenix (Sick Scientist) phải ở Sea 3") return end
            local fruit = tool(eaten)
            local mastery = fruit and fruit:FindFirstChild("Level")
            if mastery and mastery.Value < 400 then warnOnce("Mở raid Phoenix cần mastery 400") return end
            if moveTo(CFrame.new(livePos("Sick Scientist", POS.sickScientist)), wanted) then
                call("SickScientist", "Check")
                call("SickScientist", "Heal")
                task.wait(1)
            end
        end
        local function unlockDough(wanted)
            if SEA ~= 3 or not tool("Red Key") then
                warnOnce("Mở raid Dough cần Red Key (Sea 3): bật Auto Farm Dough King Fully trước")
                return
            end
            if moveTo(CFrame.new(DATA.redDoor), wanted) then
                local _, hum = character()
                local key = tool("Red Key")
                if hum and key and key.Parent == player.Backpack then hum:EquipTool(key) end
                task.wait(1)
                call("CakeScientist", "Check")
                call("RaidsNpc", "Check")
                task.wait(1)
            end
        end
        local function advancedStep(chip, fruitKey, unlock)
            return function(wanted)
                if SEA ~= 2 and SEA ~= 3 then warnOnce("Raid chỉ có ở Sea 2 hoặc 3") return false end
                if inRaid() then return raidStep(wanted) end
                local data = path(player, "Data", "DevilFruit")
                local eaten = data and tostring(data.Value) or ""
                if not eaten:find(fruitKey, 1, true) then warnOnce("Raid " .. chip .. ": bạn chưa ăn trái " .. fruitKey) return false end
                local level = playerLevel()
                if not level or level < 1100 then warnOnce("Raid cần level 1100") return false end
                if tool(RAID_CHIP) then
                    -- the chip item does not say which raid it opens, only what this script bought is known
                    if state.boughtChip and state.boughtChip ~= chip then
                        warnOnce("Chip đang cầm là " .. state.boughtChip .. ", không phải " .. chip)
                        return false
                    end
                    return raidStep(wanted)
                end
                if os.clock() < nextAdvanced then return false end
                if #heldFruits() > 0 then warnOnce("Hãy cất trái đang mang trước khi mua chip " .. chip) return false end
                nextAdvanced = os.clock() + 60
                local ok, reply = call("RaidsNpc", "Select", chip)
                task.wait(1)
                if tool(RAID_CHIP) then
                    state.boughtChip, nextAdvanced = chip, os.clock() + 10
                    notify("Đã mua chip " .. chip)
                else
                    notify("Chưa mua được chip " .. chip .. ": " .. tostring(ok and reply or "lỗi gọi remote"))
                    unlock(wanted, eaten)
                end
                return true
            end
        end

        step("doughRaid", nil, advancedStep("Dough", "Dough", unlockDough))
        table.insert(steps, 1, table.remove(steps))
        step("phoenixRaid", nil, advancedStep("Bird: Phoenix", "Phoenix", unlockPhoenix))
        table.insert(steps, 1, table.remove(steps))

        -- ---- buying and awakening run without the farm toggles ----
        local wasInRaid, died = false, false
        task.spawn(function()
            while alive do
                local ok, err = pcall(function()
                    buyStep()
                    lawBuyStep()
                    local now = inRaid()
                    state.inRaid = now and (state.raid or state.doughRaid or state.phoenixRaid) or false
                    if now then state.boughtChip = nil end
                    if now then
                        local c = player.Character
                        local hum = c and c:FindFirstChildOfClass("Humanoid")
                        if hum and hum.Health <= 0 then died = true end
                    elseif wasInRaid then
                        if state.awaken and not died then
                            task.wait(5)
                            call("Awakener", "Check")
                            local sent, reply = call("Awakener", "Awaken")
                            notify("Thức tỉnh: " .. tostring(sent and reply or "lỗi gọi remote"))
                        end
                        died = false
                    end
                    wasInRaid = now
                end)
                if not ok then warn("FlouriteHub raid: " .. tostring(err)) end
                task.wait(1)
            end
        end)

        -- writes what the game itself sends to the server, to learn an NPC's remote
        local function logRemotes()
            if env.FlouriteNpcHooked then return true end
            if not (hookmetamethod and getnamecallmethod and checkcaller and writefile) then return false end
            local wrap = newcclosure or function(f) return f end
            env.FlouriteNpcLines = {}
            env.FlouriteNpcHooked = pcall(function()
                local original
                original = hookmetamethod(game, "__namecall", wrap(function(self, ...)
                    if env.FlouriteNpcLog and not checkcaller() and getnamecallmethod() == "InvokeServer" then
                        local lines = env.FlouriteNpcLines
                        if #lines < 500 then
                            local parts = { tostring(self) }
                            for i = 1, select("#", ...) do parts[#parts + 1] = tostring((select(i, ...))) end
                            lines[#lines + 1] = table.concat(parts, " | ")
                        end
                    end
                    return original(self, ...)
                end))
            end)
            return env.FlouriteNpcHooked
        end
        task.spawn(function()
            local written = 0
            while alive do
                local lines = env.FlouriteNpcLines
                if env.FlouriteNpcLog and lines and #lines ~= written then
                    written = #lines
                    pcall(writefile, "FlouriteHub_npc.txt", table.concat(lines, "\n"))
                end
                task.wait(2)
            end
            env.FlouriteNpcLog = false
        end)

        -- writes what this server actually has, so constants and object names can be checked
        local function exportPositions()
            if not writefile then notify("Executor không có writefile") return end
            local lines = { "PlaceId " .. tostring(game.PlaceId) .. " Sea " .. tostring(SEA) }
            local function fmt(v) return string.format("%.1f, %.1f, %.1f", v.X, v.Y, v.Z) end
            local function add(title, folder)
                table.insert(lines, "== " .. title)
                for _, child in ipairs(folder and folder:GetChildren() or {}) do
                    local ok, pos = pcall(function() return child:IsA("BasePart") and child.Position or child:GetPivot().Position end)
                    if ok then table.insert(lines, child.Name .. " | " .. fmt(pos)) end
                end
            end
            local origin = path(workspace, "_WorldOrigin")
            add("Locations", path(origin, "Locations"))
            add("EnemySpawns", path(origin, "EnemySpawns"))
            add("NPCs", path(workspace, "NPCs"))
            add("NPCs (chưa tải)", path(ReplicatedStorage, "NPCs"))
            add("Map", path(workspace, "Map"))
            table.insert(lines, "== Đối tượng script cần")
            for _, want in ipairs({ "Jungle.Final.Part", "Jungle.QuestPlates.Door", "Jungle.QuestPlates.Plate1.Button",
                "Desert.Burn.Part", "Desert.Burn.Fire", "Ice.Door", "CircleIsland.RaidSummon",
                "CircleIsland.RaidSummon2", "Boat Castle.RaidSummon2" }) do
                local node = path(workspace, "Map")
                for name in want:gmatch("[^%.]+") do node = node and node:FindFirstChild(name) end
                local where = ""
                if node then
                    local ok, pos = pcall(function() return node:IsA("BasePart") and node.Position or node:GetPivot().Position end)
                    if ok then where = " | " .. fmt(pos) end
                end
                table.insert(lines, want .. (node and " | có" or " | KHÔNG THẤY") .. where)
            end
            local file = "FlouriteHub_positions_sea" .. tostring(SEA) .. ".txt"
            local ok = pcall(writefile, file, table.concat(lines, "\n"))
            notify(ok and ("Đã ghi " .. file) or "Không ghi được file toạ độ")
        end

        -- ---- UI ----
        local function addSwitch(tab, id, title, key)
            tab:AddToggle(id, { Title = title, Default = false }):OnChanged(function(v)
                state[key] = v
                if key == "cheapFruit" then declined = {} end
                if key == "autoBuyChip" then nextBuy, asking, declined = 0, nil, {} end
                if key == "shipwright" and v then sharks, accepted = 0, false end
                refresh()
            end)
        end

        Quest:AddSection("Hungry Man Quest")
        addSwitch(Quest, "Hungry", "Auto Hungry Man Quest (Ken V2, tốn 5M Beli)", "hungry")
        Quest:AddSection("Shipwright Quest")
        addSwitch(Quest, "Shipwright", "Auto Shipwright Quest (giết 20 Shark)", "shipwright")
        Quest:AddToggle("NpcLog", { Title = "Ghi remote khi nói chuyện NPC", Default = false }):OnChanged(function(v)
            if v and not logRemotes() then notify("Executor không hỗ trợ ghi remote") return end
            env.FlouriteNpcLog = v
        end)

        Quest:AddButton({ Title = "Xuất toạ độ thật ra file", Callback = exportPositions })
        local Raid = Window:AddTab({ Title = "Raid", Icon = "flame" })
        Raid:AddSection("Raid")
        local choices = { BY_FRUIT }
        for _, chip in ipairs(CHIPS) do table.insert(choices, chip) end
        Raid:AddDropdown("RaidChip", { Title = "Select Raid Chip", Values = choices, Multi = false, Default = 1 })
            :OnChanged(function(v) state.raidChip, asking, declined = v, nil, {} end)
        addSwitch(Raid, "AutoBuyChip", "Auto Buy Chip", "autoBuyChip")
        addSwitch(Raid, "AutoRaid", "Auto Farm Raid", "raid")
        addSwitch(Raid, "CheapFruit", "Use Cheap Fruit (dưới 1M, lấy từ kho)", "cheapFruit")
        addSwitch(Raid, "Awaken", "Auto Awakening (tốn Fragment)", "awaken")
        Raid:AddSection("Advanced Raid")
        addSwitch(Raid, "DoughRaid", "Auto Raid Dough (chip tốn Fragment)", "doughRaid")
        addSwitch(Raid, "PhoenixRaid", "Auto Raid Phoenix (chip tốn Fragment)", "phoenixRaid")
        Raid:AddSection("Law")
        addSwitch(Raid, "Law", "Auto Kill Law", "law")
        addSwitch(Raid, "LawBuy", "Auto Buy Microchip (tốn Fragment mỗi lần)", "lawBuy")
    end)()

    Quest:AddSection("Fighting Styles (tự mua khi đủ điều kiện)")
    for _, style in ipairs({
        { "Superhuman", "BuySuperhuman" }, { "Death Step", "BuyDeathStep" },
        { "Sharkman Karate", "BuySharkmanKarate" }, { "Electric Claw", "BuyElectricClaw" },
        { "Dragon Talon", "BuyDragonTalon" }, { "Godhuman", "BuyGodhuman" },
    }) do
        local name, remote = style[1], style[2]
        local run = 0
        Quest:AddToggle("Get" .. remote, { Title = "Auto Get " .. name, Default = false }):OnChanged(function(v)
            run = run + 1
            local mine = run
            if not v then return end
            task.spawn(function()
                while alive and run == mine do
                    if tool(name) then notify("Đã có " .. name) return end
                    if CommF then pcall(CommF.InvokeServer, CommF, remote) end
                    task.wait(30)
                end
            end)
        end)
    end


    Farm:AddSection("Sự kiện")
    switch("Factory", "Auto Farm Factory", "factory")
    switch("PirateRaid", "Auto Pirate Raid", "pirateRaid")

    Farm:AddSection("Bone")
    local boneInfo = paragraph("Bone")
    switch("Bone", "Auto Farm Bone", "bone")
    switch("SoulReaper", "Auto Kill Soul Reaper", "soulReaper")
    switch("RandomBone", "Auto Random Bone", "randomBone")
    switch("BoneQuest", "Accept Quest Farm Bone", "boneQuest")

    Farm:AddSection("Cake Prince")
    local cakeInfo = paragraph("Cake Prince")
    switch("CakeIsland", "Auto Farm All Cake Island", "cakeIsland")
    switch("SpawnCake", "Spawn Cake Prince", "spawnCake")
    switch("TradeSweet", "Auto Trade Sweet Chalice", "tradeSweet")
    switch("DoughKing", "Auto Farm Dough King", "doughKing")
    switch("DoughFully", "Auto Farm Dough King Fully", "doughFully")
    switch("CakeQuest", "Accept Quest", "cakeQuest")

    Farm:AddSection("Chest")
    switch("Chest", "Auto Chest", "chest")

    Farm:AddSection("Darkbeard")
    switch("Darkbeard", "Auto Farm Darkbeard", "darkbeard")
    switch("DarkChest", "Find Chest Farm Darkbeard", "darkChest")

    Farm:AddSection("Elite Hunter")
    local eliteInfo = paragraph("Elite Hunter")
    switch("Elite", "Auto Farm Elite", "elite")

    Farm:AddSection("Rip_Indra")
    switch("RipIndra", "Auto Farm Rip_indra", "ripIndra")

    Farm:AddSection("Material")
    local names = {}
    for _, group in ipairs(MATERIALS) do table.insert(names, group.name) end
    Farm:AddDropdown("MaterialName", { Title = "Danh sách nguyên liệu", Values = names, Multi = false })
        :OnChanged(function(v) state.materialName = v end)
    switch("Material", "Auto Farm Material", "material")

    Farm:AddSection("Mastery")
    sliderSetting("MasteryHealth", "Máu kẻ địch (%)", "masteryHealth", 1, 100, Farm)
    Farm:AddDropdown("MasteryTool", { Title = "Chọn Công Cụ", Values = { "Gun", "Sword", "Blox Fruit", "Melee" },
        Multi = false, Default = 3 }):OnChanged(function(v) state.masteryTool = v end)
    Farm:AddDropdown("MasteryType", { Title = "Chọn loại", Values = { "Bone", "Cake", "Level" }, Multi = false,
        Default = 3 }):OnChanged(function(v) state.masteryType = v end)
    switch("MasteryQuest", "Accept Quest", "masteryQuest")
    switch("Mastery", "Auto Farm Mastery", "mastery")

    -- ---- status text and the remote-only switches ----
    task.spawn(function()
        local rolledAt, spawnedAt = 0, 0
        while alive do
            local ok, err = pcall(function()
                if SEA ~= 3 then
                    boneInfo:SetDesc("chỉ có ở Sea 3")
                    cakeInfo:SetDesc("chỉ có ở Sea 3")
                    eliteInfo:SetDesc("chỉ có ở Sea 3")
                    return
                end
                local bones = boneCount()
                boneInfo:SetDesc("you have: " .. (bones and tostring(bones) or "?") .. " Bone")

                local reply = ask("cake", 10, "CakePrinceSpawner")
                local left = type(reply) == "string" and tonumber(reply:match("%d+"))
                local prince = findAny({ "Cake Prince" })
                cakeInfo:SetDesc("Cake Princes Killed: " .. (left and (500 - left) or "?") .. "/500"
                    .. (prince and " (boss đã xuất hiện)" or ""))

                local progress = ask("eliteProgress", 15, "EliteHunter", "Progress")
                local model, parked = findAny(DATA.elites)
                eliteInfo:SetDesc("Elite Status: " .. ((model or parked) and "đang có" or "chưa có")
                    .. " [ Killed: " .. (progress ~= nil and tostring(progress) or "?") .. " ]")

                if state.randomBone and bones and bones >= 50 and CommF and os.clock() - rolledAt > 5 then
                    rolledAt = os.clock()
                    askedAt.bones = nil
                    task.spawn(pcall, CommF.InvokeServer, CommF, "Bones", "Buy", 1, 1)
                end
                if state.spawnCake and CommF and os.clock() - spawnedAt > 15 then
                    spawnedAt = os.clock()
                    task.spawn(pcall, CommF.InvokeServer, CommF, "CakePrinceSpawner", true)
                end
            end)
            if not ok then warn("FlouriteHub extras: " .. tostring(err)) end
            task.wait(1)
        end
    end)
end
setupExtras()
--</extras>

-- ============ AUTO STATS TAB ============
local StatsTab = Window:AddTab({ Title = "Auto Chỉ số", Icon = "bar-chart" })
local chosen, perStep, autoStats = {}, 1, false
StatsTab:AddDropdown("Stats", { Title = "Select Stats", Values = STAT_ORDER, Multi = true, Default = {} })
    :OnChanged(function(v) chosen = v end)
StatsTab:AddInput("PerStep", { Title = "Total Stats", Default = "1", Numeric = true,
    Callback = function(v) perStep = math.max(1, math.floor(tonumber(v) or 1)) end })
StatsTab:AddToggle("AutoStats", { Title = "Auto Chỉ số", Default = false }):OnChanged(function(v) autoStats = v end)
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

-- ============ LOGO AND FLOATING BUTTON ============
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

local iconProblem
local function loadIcon()
    if ICON_ASSET then return ICON_ASSET end
    local asset = getcustomasset or getsynasset
    if not asset then iconProblem = "executor không có getcustomasset" return nil end
    if not writefile then iconProblem = "executor không có writefile" return nil end
    local step = "ghi file"
    local ok, result = pcall(function()
        writefile("FlouriteHub_icon96.png", decode64(ICON_B64))
        step = "getcustomasset"
        return asset("FlouriteHub_icon96.png")
    end)
    if ok and type(result) == "string" and result ~= "" then return result end
    iconProblem = step .. " lỗi: " .. tostring(result)
    warn("FlouriteHub icon: " .. iconProblem)
end

local icon = loadIcon()

-- The title bar lays its labels out in a row, so the logo gets its own slot in front of the title
-- instead of being drawn over padding spaces.
local function addTitleLogo()
    if not Fluent.GUI then return false end
    for _, label in ipairs(Fluent.GUI:GetDescendants()) do
        if label:IsA("TextLabel") and label.Text:find("FlouriteHub Free", 1, true) then
            local slot = Instance.new("Frame")
            slot.BackgroundTransparency = 1
            slot.Size = UDim2.new(0, 24, 1, 0)
            slot.LayoutOrder = label.LayoutOrder - 1
            local image = Instance.new("ImageLabel")
            image.BackgroundTransparency = 1
            image.Size = UDim2.fromOffset(24, 24) -- the art is 3:2, so it shows as 24 x 16
            image.AnchorPoint = Vector2.new(0, 0.5)
            image.Position = UDim2.fromScale(0, 0.5)
            image.ScaleType = Enum.ScaleType.Fit
            image.Image = icon
            image.Parent = slot
            slot.Parent = label.Parent
            return true
        end
    end
    return false
end

if not icon then
    notify("Không nạp được logo: " .. tostring(iconProblem))
elseif not addTitleLogo() then
    notify("Nạp được logo nhưng không tìm thấy tiêu đề của Fluent để gắn")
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
    if pressedAt and (button.AbsolutePosition - pressedAt).Magnitude > 8 then return end
    local visible = (not Fluent.GUI or Fluent.GUI.Enabled) and (not Window.Root or Window.Root.Visible)
    setMenu(not visible)
end)

-- ============ STOP ============
local function stop()
    if not alive then return end
    alive = false
    state.level, state.boss, state.extra, state.home = false, false, false, nil
    env.FlouriteAim = nil
    stepped:Disconnect()
    follower:Disconnect()
    cameraLink:Disconnect()
    bringLink:Disconnect()
    releaseBrought()
    shadeKen(false)
    release()
    for _, connection in ipairs(connections) do connection:Disconnect() end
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

    local SEA1 = IN_SEA1
    for _, d in ipairs(useOld and SEA1 and DEFAULT_QUESTS or {}) do
        table.insert(quests, { mob = d[1], quest = d[2], index = d[3], minLevel = d[4], pos = d[5], area = d[6], boss = false, default = true })
    end
    for _, d in ipairs(useOld and SEA1 and DEFAULT_BOSS_QUESTS or {}) do
        table.insert(quests, { mob = d[1], quest = d[2], index = d[3], minLevel = 0, pos = d[4], boss = true, default = true })
    end
end)