if not game:IsLoaded() then game.Loaded:Wait() end

local Players    = game:GetService("Players")
local RS         = game:GetService("RunService")
local UIS        = game:GetService("UserInputService")
local CoreGui    = game:GetService("CoreGui")
local GuiSvc     = game:GetService("GuiService")
local TweenSvc   = game:GetService("TweenService")

local lp = Players.LocalPlayer
if not lp then Players:GetPropertyChangedSignal("LocalPlayer"):Wait(); lp = Players.LocalPlayer end
local lpgui; pcall(function() lpgui = lp:WaitForChild("PlayerGui", 15) end)
local Cam    = workspace.CurrentCamera
local _inset = GuiSvc:GetGuiInset()

local GE = (getgenv and getgenv()) or _G
local function ep(n) return rawget(GE, n) end

local gethui           = gethui           or ep("gethui")
local syn              = syn              or ep("syn")
local mousemoverel     = mousemoverel     or ep("mousemoverel")
local mouse1press      = mouse1press      or ep("mouse1press")
local mouse1release    = mouse1release    or ep("mouse1release")
local mouse1click      = mouse1click      or ep("mouse1click")
local identifyexecutor = identifyexecutor or ep("identifyexecutor")
local Drawing          = Drawing          or ep("Drawing")

local USE_DRW = false
if Drawing then pcall(function()
    local t = Drawing.new("Line"); t:Remove(); USE_DRW = true
end) end

local CFG = {
    AimOn         = false,
    AimFOV        = 150,
    AimRange      = 600,
    AimPart       = "Head",
    AimTarget     = "FOV",
    AimKey        = "MB2",
    AimK          = 0.07,
    AimLockK      = 0.025,
    AimPredMs     = 65,
    AimLockOnFire = true,
    ShowFOV       = true,
    VisCheck      = true,
    TrigOn        = false,
    TrigFOV       = 20,
    TrigDelay     = 0.08,
    TrigKey       = "MB2",
    ESPOn         = true,
    ESPRange      = 700,
    BoxESP        = true,
    NameESP       = true,
    DistESP       = true,
    HealthESP     = true,
    LineESP       = true,
    HighlightESP  = false,
    ESPColor      = Color3.fromRGB(255, 55, 55),
    SpeedOn       = false,
    SpeedX        = 1.6,
    InfJump       = false,
    NoClip        = false,
    FPSBoost      = false,
}

local function w2s(pos)
    local v, ok = Cam:WorldToViewportPoint(pos)
    return Vector2.new(v.X, v.Y), v.Z > 0, v.Z
end
local function viewCenter()
    local v = Cam.ViewportSize; return Vector2.new(v.X / 2, v.Y / 2)
end
local function mousePosVP()
    return UIS:GetMouseLocation() - _inset
end
local function getRoot(c) return c and c:FindFirstChild("HumanoidRootPart") end
local function getHum(c)  return c and c:FindFirstChildOfClass("Humanoid") end
local function getVel(ch)
    local r = getRoot(ch); return r and r.AssemblyLinearVelocity or Vector3.zero
end
local function alive(p)
    local ch = p.Character; local h = getHum(ch)
    return ch and h and h.Health > 0
end
local function isEnemy(p)
    if p == lp then return false end
    if not lp.Team or not p.Team then return true end
    return lp.Team ~= p.Team
end
local function isVisible(part)
    if not CFG.VisCheck then return true end
    local origin = Cam.CFrame.Position
    local dir    = part.Position - origin
    local params = RaycastParams.new()
    params.FilterType = Enum.RaycastFilterType.Exclude
    local ignore = {lp.Character}
    for _, p in ipairs(Players:GetPlayers()) do
        if p.Character then table.insert(ignore, p.Character) end
    end
    params.FilterDescendantsInstances = ignore
    return workspace:Raycast(origin, dir, params) == nil
end
local function aimPart(ch)
    return ch:FindFirstChild(CFG.AimPart)
        or ch:FindFirstChild("Head")
        or ch:FindFirstChild("UpperTorso")
        or ch:FindFirstChild("Torso")
        or getRoot(ch)
end

do
    local function del(p)
        if not p then return end
        local o = p:FindFirstChild("KryptonESP")
        if o then o:Destroy() end
    end
    del(CoreGui)
    local ok, hui = pcall(function() return gethui and gethui() end)
    if ok and hui then del(hui) end
    del(lpgui)
end

local ESPSG = Instance.new("ScreenGui")
ESPSG.Name           = "KryptonESP"
ESPSG.ResetOnSpawn   = false
ESPSG.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
ESPSG.IgnoreGuiInset = true
ESPSG.DisplayOrder   = 10

local function attachESPSG()
    if pcall(function() ESPSG.Parent = CoreGui end) and ESPSG.Parent then return end
    local ok2, hui2 = pcall(function() return gethui and gethui() end)
    if ok2 and hui2 and pcall(function() ESPSG.Parent = hui2 end) and ESPSG.Parent then return end
    if syn and syn.protect_gui then
        if pcall(function() syn.protect_gui(ESPSG); ESPSG.Parent = CoreGui end) and ESPSG.Parent then return end
    end
    pcall(function() ESPSG.Parent = lpgui end)
end
attachESPSG()

local Layer
if not USE_DRW then
    Layer = Instance.new("Frame")
    Layer.Size               = UDim2.new(1, 0, 1, 0)
    Layer.BackgroundTransparency = 1
    Layer.BorderSizePixel    = 0
    Layer.ZIndex             = 1
    Layer.Active             = false
    Layer.Parent             = ESPSG
end

local function newLine()
    if USE_DRW then
        local d = Drawing.new("Line")
        d.Thickness = 1; d.Visible = false; d.ZIndex = 2
        d.Color = Color3.new(1, 0, 0)
        return { _d = d }
    else
        local f = Instance.new("Frame")
        f.AnchorPoint    = Vector2.new(0, 0.5)
        f.BorderSizePixel = 0
        f.ZIndex         = 2
        f.Active         = false
        f.Visible        = false
        f.Parent         = Layer
        return { _f = f }
    end
end

local function setLine(obj, p1, p2, col, thick)
    local dx  = p2.X - p1.X
    local dy  = p2.Y - p1.Y
    local len = math.sqrt(dx * dx + dy * dy)
    if len < 0.5 then
        if obj._d then obj._d.Visible = false elseif obj._f then obj._f.Visible = false end
        return
    end
    if obj._d then
        obj._d.From      = p1
        obj._d.To        = p2
        obj._d.Color     = col or Color3.new(1, 0, 0)
        obj._d.Thickness = thick or 1
        obj._d.Visible   = true
    elseif obj._f then
        local f = obj._f
        f.Position        = UDim2.new(0, p1.X, 0, p1.Y)
        f.Size            = UDim2.new(0, len, 0, thick or 1)
        f.Rotation        = math.deg(math.atan2(dy, dx))
        f.BackgroundColor3 = col or Color3.new(1, 0, 0)
        f.Visible         = true
    end
end

local function hideLine(obj)
    if obj._d then obj._d.Visible = false
    elseif obj._f then obj._f.Visible = false end
end

local function removeLine(obj)
    if obj._d then pcall(function() obj._d:Remove() end)
    elseif obj._f then pcall(function() if obj._f.Parent then obj._f:Destroy() end end) end
end

local pool = {}

local function calcBox(ch)
    local h = getHum(ch); if not h then return nil end
    local r = getRoot(ch); if not r then return nil end
    local head = ch:FindFirstChild("Head")
    local topW = head and head.Position or r.Position + Vector3.new(0, 2.5, 0)
    local botW = r.Position - Vector3.new(0, h.HipHeight + 0.1, 0)
    local topS, okT = w2s(topW)
    local botS, okB = w2s(botW)
    if not okT or not okB then return nil end
    if topS.Y >= botS.Y - 2 then return nil end
    local ht = botS.Y - topS.Y
    local wd = ht * 0.44
    local mx = (topS.X + botS.X) * 0.5
    return mx - wd / 2, topS.Y, mx + wd / 2, botS.Y
end

local function newEntry(player)
    local e = {}
    e.box    = { newLine(), newLine(), newLine(), newLine() }
    e.hBg    = newLine()
    e.hFg    = newLine()
    e.tracer = newLine()

    local bb = Instance.new("BillboardGui")
    bb.Name           = "KBB_" .. player.Name
    bb.AlwaysOnTop    = true
    bb.Size           = UDim2.new(0, 110, 0, 34)
    bb.StudsOffset    = Vector3.new(0, 3.2, 0)
    bb.ResetOnSpawn   = false
    bb.Enabled        = false

    local nl = Instance.new("TextLabel")
    nl.Size                  = UDim2.new(1, 0, 0.55, 0)
    nl.BackgroundTransparency = 1
    nl.Font                  = Enum.Font.GothamBold
    nl.TextSize              = 12
    nl.TextColor3            = Color3.new(1, 1, 1)
    nl.TextStrokeTransparency = 0.2
    nl.TextXAlignment        = Enum.TextXAlignment.Center
    nl.Parent                = bb

    local dl = Instance.new("TextLabel")
    dl.Size                  = UDim2.new(1, 0, 0.45, 0)
    dl.Position              = UDim2.new(0, 0, 0.55, 0)
    dl.BackgroundTransparency = 1
    dl.Font                  = Enum.Font.Gotham
    dl.TextSize              = 10
    dl.TextColor3            = Color3.fromRGB(215, 180, 180)
    dl.TextXAlignment        = Enum.TextXAlignment.Center
    dl.Parent                = bb

    e.bb   = bb
    e.namL = nl
    e.dstL = dl

    local hl = Instance.new("Highlight")
    hl.FillColor         = CFG.ESPColor
    hl.OutlineColor      = CFG.ESPColor
    hl.FillTransparency  = 0.55
    hl.OutlineTransparency = 0
    hl.Enabled           = false
    e.hl = hl

    pool[player] = e
    return e
end

local function getEntry(p) return pool[p] or newEntry(p) end

local function hideEntry(p)
    local e = pool[p]; if not e then return end
    pcall(function()
        for _, l in ipairs(e.box) do hideLine(l) end
        hideLine(e.hBg); hideLine(e.hFg); hideLine(e.tracer)
        e.bb.Enabled = false; e.hl.Enabled = false
    end)
end

local function cleanEntry(p)
    local e = pool[p]; if not e then return end
    pcall(function()
        for _, l in ipairs(e.box) do removeLine(l) end
        removeLine(e.hBg); removeLine(e.hFg); removeLine(e.tracer)
        if e.bb.Parent then e.bb:Destroy() end
        if e.hl.Parent then e.hl:Destroy() end
    end)
    pool[p] = nil
end

local function attachEntry(p, e)
    local ch = p.Character; if not ch then return end
    local head = ch:FindFirstChild("Head") or getRoot(ch)
    if head and e.bb.Parent ~= head then e.bb.Parent = head end
    e.hl.Adornee = ch
    if e.hl.Parent ~= ch then e.hl.Parent = ch end
end

local function drawBox(e, x0, y0, x1, y1, col)
    setLine(e.box[1], Vector2.new(x0, y0), Vector2.new(x1, y0), col, 1)
    setLine(e.box[2], Vector2.new(x0, y1), Vector2.new(x1, y1), col, 1)
    setLine(e.box[3], Vector2.new(x0, y0), Vector2.new(x0, y1), col, 1)
    setLine(e.box[4], Vector2.new(x1, y0), Vector2.new(x1, y1), col, 1)
end

local function drawHealth(e, x0, y0, x1, y1, pct)
    local bx  = x0 - 4
    local H   = math.max(y1 - y0, 2)
    local hH  = math.max(H * math.clamp(pct, 0, 1), 1)
    local hcol = pct > 0.6 and Color3.fromRGB(80, 255, 80)
        or pct > 0.3 and Color3.fromRGB(255, 220, 0)
        or Color3.fromRGB(255, 50, 50)
    setLine(e.hBg, Vector2.new(bx, y0), Vector2.new(bx, y1),       Color3.new(0, 0, 0), 3)
    setLine(e.hFg, Vector2.new(bx, y1), Vector2.new(bx, y1 - hH),  hcol,                2)
end

local function makeCircle(col, thick)
    if USE_DRW then
        local ok, c = pcall(function() return Drawing.new("Circle") end)
        if ok then
            c.Color    = col
            c.Thickness = thick or 1.5
            c.Filled   = false
            c.Visible  = false
            c.NumSides = 64
            return c
        end
    end
    local f = Instance.new("Frame")
    f.AnchorPoint        = Vector2.new(0.5, 0.5)
    f.BackgroundTransparency = 1
    f.BorderSizePixel    = 0
    f.ZIndex             = 5
    f.Active             = false
    f.Parent             = ESPSG
    Instance.new("UICorner", f).CornerRadius = UDim.new(1, 0)
    local s = Instance.new("UIStroke")
    s.Color     = col
    s.Thickness = thick or 1.5
    s.Parent    = f
    return f
end

local FovCircle  = makeCircle(Color3.fromRGB(220, 32, 32), 1.5)
local TrigCircle = makeCircle(Color3.fromRGB(255, 180, 0), 1.0)

local function setCircle(c, px, show)
    local vc = viewCenter()
    if c.Radius then
        c.Radius   = px
        c.Position = vc
        c.Visible  = show
    else
        c.Size     = UDim2.new(0, px * 2, 0, px * 2)
        c.Position = UDim2.new(0, vc.X - px, 0, vc.Y - px + _inset.Y)
        c.Visible  = show
    end
end

local function refreshCircles()
    setCircle(FovCircle,  CFG.AimFOV,  CFG.ShowFOV and CFG.AimOn)
    setCircle(TrigCircle, CFG.TrigFOV, CFG.TrigOn)
end

local AIM    = { target = nil, locked = false, firing = false }
local _trigCD = false

local function isFiring()
    return UIS:IsMouseButtonPressed(Enum.UserInputType.MouseButton1)
end
local function shouldAim()
    if CFG.AimKey == "Always" then return true end
    if CFG.AimKey == "MB2"    then return UIS:IsMouseButtonPressed(Enum.UserInputType.MouseButton2) end
    if CFG.AimKey == "MB1"    then return isFiring() end
    return false
end
local function shouldTrig()
    if not CFG.TrigOn then return false end
    if CFG.TrigKey == "MB2" then return UIS:IsMouseButtonPressed(Enum.UserInputType.MouseButton2) end
    if CFG.TrigKey == "MB1" then return isFiring() end
    return true
end

local function selectTarget()
    if CFG.AimLockOnFire and isFiring() and AIM.target and alive(AIM.target) then
        return AIM.target
    end
    local best, bestScore = nil, math.huge
    local cPos = Cam.CFrame.Position
    for _, p in ipairs(Players:GetPlayers()) do
        if isEnemy(p) and alive(p) then
            local ch   = p.Character
            local part = aimPart(ch); if not part then continue end
            local pred = part.Position + getVel(ch) * (CFG.AimPredMs / 1000)
            local sp, onScr = w2s(pred)
            if onScr then
                local dist    = (part.Position - cPos).Magnitude
                if dist <= CFG.AimRange then
                    local fovD = (sp - mousePosVP()).Magnitude
                    if fovD <= CFG.AimFOV then
                        local score =
                            CFG.AimTarget == "FOV"     and fovD or
                            CFG.AimTarget == "LowHP"   and (getHum(ch) and getHum(ch).Health or 1e9) or
                            CFG.AimTarget == "Visible" and (isVisible(part) and fovD or 1e9) or
                            dist
                        if score < bestScore then bestScore = score; best = p end
                    end
                end
            end
        end
    end
    return best
end

local function aimStep(dt)
    if shouldTrig() and not _trigCD then
        for _, p in ipairs(Players:GetPlayers()) do
            if isEnemy(p) and alive(p) then
                local ch   = p.Character
                local part = aimPart(ch); if not part then continue end
                local sp, onScr = w2s(part.Position)
                if onScr and (sp - mousePosVP()).Magnitude <= CFG.TrigFOV then
                    _trigCD = true
                    task.delay(CFG.TrigDelay, function()
                        if mouse1press then
                            mouse1press()
                            task.wait(0.06)
                            if mouse1release then mouse1release() end
                        elseif mouse1click then
                            mouse1click()
                        end
                        task.wait(0.05)
                        _trigCD = false
                    end)
                    break
                end
            end
        end
    end

    if not CFG.AimOn or not shouldAim() then
        AIM.target = nil; AIM.locked = false; AIM.firing = false; return
    end

    local tgt = selectTarget()
    if not (CFG.AimLockOnFire and isFiring() and AIM.target and alive(AIM.target)) then
        AIM.target = tgt
    end
    tgt = AIM.target; if not tgt then AIM.locked = false; return end

    local ch   = tgt.Character; if not ch then AIM.target = nil; return end
    local part = aimPart(ch);   if not part then return end
    local pred = part.Position + getVel(ch) * (CFG.AimPredMs / 1000)
    local sp, onScr = w2s(pred)
    if not onScr then AIM.target = nil; return end

    local ctr   = mousePosVP()
    local delta = sp - ctr
    local distPx = delta.Magnitude
    if distPx < 0.8 then AIM.locked = true; return end
    AIM.locked = false

    local K     = (CFG.AimLockOnFire and isFiring()) and CFG.AimLockK or CFG.AimK
    local alpha = math.clamp(1 - K / (dt + K), 0, 0.98)
    local mx    = delta.X * alpha
    local my    = delta.Y * alpha
    local mag   = math.sqrt(mx * mx + my * my)
    local cap   = math.min(distPx * 0.7, 80)
    if mag > cap then local s = cap / mag; mx = mx * s; my = my * s end
    if mousemoverel and mag > 0.15 then mousemoverel(mx, my) end
end

local ugs; pcall(function() ugs = UserSettings():GetService("UserGameSettings") end)
local function applyGfx()
    if not ugs then return end
    pcall(function()
        ugs.SavedQualityLevel = CFG.FPSBoost
            and Enum.SavedQualitySetting.QualityLevel1
            or  Enum.SavedQualitySetting.Automatic
    end)
end

local BASE_WS, BASE_JP = 16, 50
local noClipConn

local function applySpeed()
    local ch = lp.Character; local h = getHum(ch); if not h then return end
    h.WalkSpeed = CFG.SpeedOn and BASE_WS * CFG.SpeedX or BASE_WS
    h.JumpPower = CFG.InfJump and 999 or BASE_JP
end

local function applyNoClip()
    if noClipConn then noClipConn:Disconnect(); noClipConn = nil end
    if not CFG.NoClip then
        local ch = lp.Character; if not ch then return end
        for _, p in ipairs(ch:GetDescendants()) do
            if p:IsA("BasePart") then p.CanCollide = true end
        end
        return
    end
    noClipConn = RS.Stepped:Connect(function()
        local ch = lp.Character; if not ch then return end
        for _, p in ipairs(ch:GetDescendants()) do
            if p:IsA("BasePart") then p.CanCollide = false end
        end
    end)
end

lp.CharacterAdded:Connect(function() task.wait(0.6); applySpeed(); applyNoClip() end)

local function bindCharacter(p)
    if p == lp then return end
    p.CharacterAdded:Connect(function()
        task.wait(0.15)
        if pool[p] then cleanEntry(p) end
    end)
end
for _, p in ipairs(Players:GetPlayers()) do bindCharacter(p) end
Players.PlayerAdded:Connect(bindCharacter)
Players.PlayerRemoving:Connect(cleanEntry)

local Maru
do
    local env = getgenv and getgenv() or _G
    Maru = env.MaruUIV2
    if not Maru then
        local src
        if type(readfile) == "function" and type(isfile) == "function" and isfile("MaruUIV2_Fixed__1_.lua") then
            src = readfile("MaruUIV2_Fixed__1_.lua")
        end
        if src then
            local ok, res = pcall(loadstring(src))
            if ok then Maru = env.MaruUIV2 end
        end
    end
end

assert(Maru, "[KryptonHub] MaruUIV2 chua duoc load!")

Maru:AddWords({
    Aimbot                     = { VI = "Nhắm Tự Động",             TH = "เอมบอท"            },
    Triggerbot                 = { VI = "Tự Động Bắn",              TH = "ทริกเกอร์บอท"       },
    Visual                     = { VI = "Hiển Thị ESP",             TH = "วิชวล"              },
    Misc                       = { VI = "Khác",                      TH = "อื่นๆ"              },
    ["Aimbot Enabled"]         = { VI = "Bật Aimbot",               TH = "เปิดเอมบอท"         },
    ["Show FOV Circle"]        = { VI = "Hiện vòng FOV",            TH = "แสดงวง FOV"         },
    ["Raycast Check"]          = { VI = "Kiểm tra tầm nhìn",        TH = "ตรวจ Raycast"       },
    ["FOV Radius"]             = { VI = "Bán kính FOV",             TH = "รัศมี FOV"          },
    ["Aim Range"]              = { VI = "Tầm bắn (studs)",          TH = "ระยะโจมตี"          },
    ["Smooth"]                 = { VI = "Smooth",                    TH = "ความนุ่มนวล"        },
    ["Smooth on Fire"]         = { VI = "Smooth khi bắn",           TH = "ล็อคเป้าเมื่อยิง"   },
    ["Prediction"]             = { VI = "Dự đoán (ms)",             TH = "การทำนาย (ms)"      },
    ["Activation"]             = { VI = "Kích hoạt khi",            TH = "เปิดใช้เมื่อ"       },
    ["Priority"]               = { VI = "Ưu tiên mục tiêu",        TH = "ลำดับความสำคัญ"     },
    ["Aim At"]                 = { VI = "Nhắm vào bộ phận",        TH = "เล็งที่"            },
    ["Lock on Fire"]           = { VI = "Ghim mục tiêu khi bắn",   TH = "ล็อคเป้าเมื่อยิง"   },
    ["Triggerbot Enabled"]     = { VI = "Bật Triggerbot",           TH = "เปิดทริกเกอร์บอท"  },
    ["Trigger FOV"]            = { VI = "FOV trigger (px)",         TH = "FOV ทริกเกอร์"      },
    ["Trigger Delay"]          = { VI = "Delay trước khi bắn",     TH = "หน่วงเวลาก่อนยิง"  },
    ["Trigger Key"]            = { VI = "Phím kích hoạt",           TH = "ปุ่มกระตุ้น"        },
    ["Trigger Note"]           = { VI = "Vòng vàng = vùng tự bắn", TH = "วงเหลือง = พื้นที่ยิง" },
    ["ESP Enabled"]            = { VI = "Bật ESP",                  TH = "เปิด ESP"           },
    ["ESP Types"]              = { VI = "Loại ESP",                 TH = "ประเภท ESP"         },
    ["Box 2D"]                 = { VI = "Hộp 2D",                   TH = "กรอบ 2D"            },
    ["Name ESP"]               = { VI = "Tên nhân vật",             TH = "ชื่อผู้เล่น"        },
    ["Distance ESP"]           = { VI = "Khoảng cách",              TH = "ระยะห่าง"           },
    ["Health Bar"]             = { VI = "Thanh máu",                 TH = "แถบพลังชีวิต"      },
    ["Tracer Line"]            = { VI = "Đường kẻ tracer",          TH = "เส้นติดตาม"         },
    ["Chams"]                  = { VI = "Highlight Chams",           TH = "ไฮไลต์"            },
    ["ESP Range"]              = { VI = "Tầm ESP (studs)",          TH = "ระยะ ESP"           },
    ["ESP Color"]              = { VI = "Màu ESP",                   TH = "สี ESP"             },
    ["FPS Boost"]              = { VI = "Tăng FPS",                 TH = "เพิ่ม FPS"          },
    ["Speed Hack"]             = { VI = "Hack tốc độ",              TH = "แฮ็กความเร็ว"       },
    ["Speed Multiplier"]       = { VI = "Hệ số tốc độ",            TH = "ตัวคูณความเร็ว"     },
    ["Infinite Jump"]          = { VI = "Nhảy vô hạn",              TH = "กระโดดไม่จำกัด"    },
    ["No Clip"]                = { VI = "Xuyên tường",              TH = "เดินลอดกำแพง"       },
    ["Hold Right Mouse"]       = { VI = "Giữ chuột phải (MB2)",    TH = "กดเมาส์ขวา"         },
    ["Hold Left Mouse"]        = { VI = "Giữ chuột trái (MB1)",    TH = "กดเมาส์ซ้าย"        },
    Always                     = { VI = "Luôn luôn",                TH = "ตลอดเวลา"           },
    ["Nearest to Cursor"]      = { VI = "Gần tâm ngắm nhất",       TH = "ใกล้เคอร์เซอร์"     },
    Nearest                    = { VI = "Gần nhất",                 TH = "ใกล้ที่สุด"         },
    ["Lowest HP"]              = { VI = "Thấp HP nhất",             TH = "เลือดน้อยสุด"       },
    ["Visible Only"]           = { VI = "Thấy được (Raycast)",     TH = "มองเห็นได้"          },
    Head                       = { VI = "Đầu (Head)",               TH = "หัว"                },
    ["Body (Root)"]            = { VI = "Thân (Root)",              TH = "ลำตัว"              },
    Chest                      = { VI = "Ngực (Chest)",             TH = "หน้าอก"             },
    Red                        = { VI = "Đỏ",                       TH = "แดง"                },
    White                      = { VI = "Trắng",                    TH = "ขาว"                },
    Yellow                     = { VI = "Vàng",                     TH = "เหลือง"             },
    Lime                       = { VI = "Xanh lá",                  TH = "เขียว"              },
    Purple                     = { VI = "Tím",                      TH = "ม่วง"               },
    Cyan                       = { VI = "Xanh lơ",                  TH = "ฟ้าอมเขียว"         },
})

local Win = Maru:CreateWindow({
    Title       = "Krypton Hub",
    SubTitle    = "Rivals Edition",
    Keybind     = Enum.KeyCode.Insert,
})

local AimTab  = Win:AddTab({ Title = "Aimbot",     Icon = "crosshair" })
local TrigTab = Win:AddTab({ Title = "Triggerbot", Icon = "zap"       })
local EspTab  = Win:AddTab({ Title = "Visual",     Icon = "eye"       })
local MiscTab = Win:AddTab({ Title = "Misc",       Icon = "wrench"    })

do
    local sec1 = AimTab:AddSection({ Title = "Aimbot Enabled" })
    sec1:AddToggle("KAimOn", {
        Title    = "Aimbot Enabled",
        Default  = CFG.AimOn,
        Callback = function(v) CFG.AimOn = v; refreshCircles() end,
    })
    sec1:AddToggle("KShowFOV", {
        Title    = "Show FOV Circle",
        Default  = CFG.ShowFOV,
        Callback = function(v) CFG.ShowFOV = v; refreshCircles() end,
    })
    sec1:AddToggle("KVisCheck", {
        Title       = "Raycast Check",
        Description = "Chỉ aim vào enemy đang thấy được",
        Default     = CFG.VisCheck,
        Callback    = function(v) CFG.VisCheck = v end,
    })

    local sec2 = AimTab:AddSection({ Title = "FOV Radius" })
    sec2:AddSlider("KAimFOV", {
        Title    = "FOV Radius",
        Min = 10, Max = 500, Default = CFG.AimFOV, Rounding = 0,
        Callback = function(v) CFG.AimFOV = v; refreshCircles() end,
    })
    sec2:AddSlider("KAimRange", {
        Title    = "Aim Range",
        Min = 50, Max = 1500, Default = CFG.AimRange, Rounding = 0, Suffix = " studs",
        Callback = function(v) CFG.AimRange = v end,
    })

    local sec3 = AimTab:AddSection({ Title = "Smooth" })
    sec3:AddSlider("KAimK", {
        Title    = "Smooth",
        Description = "1 = snap nhanh · 99 = mượt chậm",
        Min = 1, Max = 99, Default = math.round(CFG.AimK * 300), Rounding = 0,
        Callback = function(v) CFG.AimK = v / 300 end,
    })
    sec3:AddSlider("KAimLockK", {
        Title    = "Smooth on Fire",
        Description = "Smooth khi đang giữ MB1 (ghim chắc hơn)",
        Min = 1, Max = 50, Default = math.round(CFG.AimLockK * 300), Rounding = 0,
        Callback = function(v) CFG.AimLockK = v / 300 end,
    })
    sec3:AddSlider("KAimPred", {
        Title    = "Prediction",
        Min = 0, Max = 200, Default = CFG.AimPredMs, Rounding = 0, Suffix = " ms",
        Callback = function(v) CFG.AimPredMs = v end,
    })

    local sec4 = AimTab:AddSection({ Title = "Activation" })
    sec4:AddDropdown("KAimKey", {
        Title  = "Activation",
        Values = { "Hold Right Mouse", "Hold Left Mouse", "Always" },
        Default = "Hold Right Mouse",
        Callback = function(v)
            CFG.AimKey = v == "Hold Right Mouse" and "MB2"
                or v == "Hold Left Mouse" and "MB1" or "Always"
        end,
    })
    sec4:AddDropdown("KAimTarget", {
        Title  = "Priority",
        Values = { "Nearest to Cursor", "Nearest", "Lowest HP", "Visible Only" },
        Default = "Nearest to Cursor",
        Callback = function(v)
            CFG.AimTarget = v == "Nearest to Cursor" and "FOV"
                or v == "Nearest" and "Closest"
                or v == "Lowest HP" and "LowHP" or "Visible"
        end,
    })
    sec4:AddDropdown("KAimPart", {
        Title  = "Aim At",
        Values = { "Head", "Body (Root)", "Chest" },
        Default = "Head",
        Callback = function(v)
            CFG.AimPart = v == "Head" and "Head"
                or v == "Body (Root)" and "HumanoidRootPart" or "UpperTorso"
        end,
    })

    local sec5 = AimTab:AddSection({ Title = "Lock on Fire" })
    sec5:AddToggle("KAimLock", {
        Title       = "Lock on Fire",
        Description = "Ghim chắc mục tiêu khi đang giữ MB1 bắn",
        Default     = CFG.AimLockOnFire,
        Callback    = function(v) CFG.AimLockOnFire = v end,
    })
end

do
    local sec1 = TrigTab:AddSection({ Title = "Triggerbot Enabled" })
    sec1:AddToggle("KTrigOn", {
        Title    = "Triggerbot Enabled",
        Default  = CFG.TrigOn,
        Callback = function(v) CFG.TrigOn = v; refreshCircles() end,
    })

    local sec2 = TrigTab:AddSection({ Title = "Trigger FOV" })
    sec2:AddSlider("KTrigFOV", {
        Title    = "Trigger FOV",
        Min = 1, Max = 150, Default = CFG.TrigFOV, Rounding = 0, Suffix = " px",
        Callback = function(v) CFG.TrigFOV = v; refreshCircles() end,
    })
    sec2:AddSlider("KTrigDelay", {
        Title    = "Trigger Delay",
        Min = 0, Max = 50, Default = math.round(CFG.TrigDelay * 100), Rounding = 0, Suffix = " ms",
        Callback = function(v) CFG.TrigDelay = v / 100 end,
    })

    local sec3 = TrigTab:AddSection({ Title = "Trigger Key" })
    sec3:AddDropdown("KTrigKey", {
        Title  = "Trigger Key",
        Values = { "Hold Right Mouse", "Hold Left Mouse", "Always" },
        Default = "Hold Right Mouse",
        Callback = function(v)
            CFG.TrigKey = v == "Hold Right Mouse" and "MB2"
                or v == "Hold Left Mouse" and "MB1" or "Always"
        end,
    })
    sec3:AddParagraph({
        Title   = "Trigger Note",
        Content = "Vòng vàng = vùng tự bắn. Aimbot không cần bật để dùng Triggerbot.",
        Icon    = "info",
    })
end

do
    local sec1 = EspTab:AddSection({ Title = "ESP Enabled" })
    sec1:AddToggle("KESPOn", {
        Title    = "ESP Enabled",
        Default  = CFG.ESPOn,
        Callback = function(v) CFG.ESPOn = v end,
    })

    local sec2 = EspTab:AddSection({ Title = "ESP Types" })
    sec2:AddToggle("KBoxESP", {
        Title = "Box 2D", Default = CFG.BoxESP,
        Callback = function(v) CFG.BoxESP = v end,
    })
    sec2:AddToggle("KNameESP", {
        Title = "Name ESP", Default = CFG.NameESP,
        Callback = function(v) CFG.NameESP = v end,
    })
    sec2:AddToggle("KDistESP", {
        Title = "Distance ESP", Default = CFG.DistESP,
        Callback = function(v) CFG.DistESP = v end,
    })
    sec2:AddToggle("KHpESP", {
        Title = "Health Bar", Default = CFG.HealthESP,
        Callback = function(v) CFG.HealthESP = v end,
    })
    sec2:AddToggle("KLineESP", {
        Title = "Tracer Line", Default = CFG.LineESP,
        Callback = function(v) CFG.LineESP = v end,
    })
    sec2:AddToggle("KHlESP", {
        Title       = "Chams",
        Description = "Highlight toàn thân enemy",
        Default     = CFG.HighlightESP,
        Callback    = function(v) CFG.HighlightESP = v end,
    })

    local sec3 = EspTab:AddSection({ Title = "ESP Range" })
    sec3:AddSlider("KESPRange", {
        Title    = "ESP Range",
        Min = 50, Max = 2000, Default = CFG.ESPRange, Rounding = 0, Suffix = " studs",
        Callback = function(v) CFG.ESPRange = v end,
    })

    local sec4 = EspTab:AddSection({ Title = "ESP Color" })
    sec4:AddDropdown("KESPColor", {
        Title  = "ESP Color",
        Values = { "Red", "White", "Yellow", "Lime", "Purple", "Cyan" },
        Default = "Red",
        Callback = function(v)
            local map = {
                Red    = Color3.fromRGB(255, 55, 55),
                White  = Color3.new(1, 1, 1),
                Yellow = Color3.fromRGB(255, 220, 0),
                Lime   = Color3.fromRGB(55, 220, 55),
                Purple = Color3.fromRGB(180, 55, 255),
                Cyan   = Color3.fromRGB(0, 200, 255),
            }
            CFG.ESPColor = map[v] or CFG.ESPColor
        end,
    })
end

do
    local sec1 = MiscTab:AddSection({ Title = "FPS Boost" })
    sec1:AddToggle("KFPSBoost", {
        Title       = "FPS Boost",
        Description = "Đặt đồ họa thấp nhất để tăng FPS",
        Default     = CFG.FPSBoost,
        Callback    = function(v) CFG.FPSBoost = v; applyGfx() end,
    })

    local sec2 = MiscTab:AddSection({ Title = "Speed Hack" })
    sec2:AddToggle("KSpeedOn", {
        Title    = "Speed Hack",
        Default  = CFG.SpeedOn,
        Callback = function(v) CFG.SpeedOn = v; applySpeed() end,
    })
    sec2:AddSlider("KSpeedX", {
        Title    = "Speed Multiplier",
        Min = 10, Max = 80, Default = 16, Rounding = 0,
        Callback = function(v) CFG.SpeedX = v / 10; applySpeed() end,
    })

    local sec3 = MiscTab:AddSection({ Title = "Movement" })
    sec3:AddToggle("KInfJump", {
        Title    = "Infinite Jump",
        Default  = CFG.InfJump,
        Callback = function(v) CFG.InfJump = v; applySpeed() end,
    })
    sec3:AddToggle("KNoClip", {
        Title       = "No Clip",
        Description = "Xuyên qua tường và vật cản",
        Default     = CFG.NoClip,
        Callback    = function(v) CFG.NoClip = v; applyNoClip() end,
    })
end

Win:AddSettings({
    Configs = {
        Folder = "KryptonHub/Rivals",
    },
})

local fpsV, fpsN, fpsT = 60, 0, 0
RS.RenderStepped:Connect(function(dt)
    fpsN = fpsN + 1; fpsT = fpsT + dt
    if fpsT >= 0.5 then fpsV = math.round(fpsN / fpsT); fpsN = 0; fpsT = 0 end
end)

RS.RenderStepped:Connect(function(dt)
    Cam    = workspace.CurrentCamera or Cam
    _inset = GuiSvc:GetGuiInset()
    refreshCircles()
    aimStep(dt)

    if not CFG.ESPOn then
        for p in pairs(pool) do hideEntry(p) end
        return
    end

    local myChar = lp.Character
    local myRoot = myChar and getRoot(myChar)
    local lineFrom = Vector2.new(Cam.ViewportSize.X / 2, Cam.ViewportSize.Y)

    for _, player in ipairs(Players:GetPlayers()) do
        if isEnemy(player) then
            local ch = player.Character
            local r  = ch and getRoot(ch)
            local h  = ch and getHum(ch)

            if not ch or not r or not h or h.Health <= 0 then
                hideEntry(player)
            else
                local distV = myRoot and (r.Position - myRoot.Position).Magnitude or 9999

                if distV > CFG.ESPRange then
                    hideEntry(player)
                else
                    local e = getEntry(player)
                    attachEntry(player, e)

                    local showBB = CFG.NameESP or CFG.DistESP
                    e.bb.Enabled = showBB
                    if showBB then
                        e.namL.Text = CFG.NameESP and player.DisplayName or ""
                        e.dstL.Text = CFG.DistESP and "[" .. math.floor(distV) .. "m]" or ""
                    end

                    e.hl.Enabled      = CFG.HighlightESP
                    e.hl.FillColor    = CFG.ESPColor
                    e.hl.OutlineColor = CFG.ESPColor

                    local x0, y0, x1, y1 = calcBox(ch)
                    if x0 and CFG.BoxESP then
                        drawBox(e, x0, y0, x1, y1, CFG.ESPColor)
                        if CFG.HealthESP then
                            drawHealth(e, x0, y0, x1, y1,
                                math.clamp(h.Health / math.max(h.MaxHealth, 1), 0, 1))
                        else
                            hideLine(e.hBg); hideLine(e.hFg)
                        end
                    else
                        for _, l in ipairs(e.box) do hideLine(l) end
                        hideLine(e.hBg); hideLine(e.hFg)
                    end

                    if CFG.LineESP then
                        local sp, onScr = w2s(r.Position)
                        if onScr then
                            setLine(e.tracer, lineFrom, sp, CFG.ESPColor, 1)
                        else
                            hideLine(e.tracer)
                        end
                    else
                        hideLine(e.tracer)
                    end
                end
            end
        end
    end

    for p in pairs(pool) do if not p.Parent then cleanEntry(p) end end
end)

task.delay(1.5, function()
    Maru:Notify({
        Title    = "Krypton Hub",
        Content  = "Rivals Edition loaded! Insert = ẩn/hiện.",
        Duration = 5,
        Tone     = Color3.fromRGB(220, 32, 32),
    })
end)

refreshCircles()
