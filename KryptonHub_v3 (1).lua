local Players=game:GetService("Players")
local RunService=game:GetService("RunService")
local UserInputService=game:GetService("UserInputService")
local TweenService=game:GetService("TweenService")
local HttpService=game:GetService("HttpService")
local ReplicatedStorage=game:GetService("ReplicatedStorage")
local Workspace=game:GetService("Workspace")
local CoreGui=game:GetService("CoreGui")
local TeleportService=game:GetService("TeleportService")
local VirtualUser=game:GetService("VirtualUser")

local LP=Players.LocalPlayer
local Mouse=LP:GetMouse()
local Camera=Workspace.CurrentCamera

local T={
	WinBG=Color3.fromRGB(12,10,22),WinTrans=0.12,
	Side=Color3.fromRGB(8,6,16),SideTrans=0.08,
	Card=Color3.fromRGB(22,18,40),CardTrans=0.28,
	CardHov=Color3.fromRGB(32,26,56),CardHovTrans=0.20,
	Accent=Color3.fromRGB(108,70,245),AccentDim=Color3.fromRGB(65,42,168),
	TogOn=Color3.fromRGB(108,70,245),TogOff=Color3.fromRGB(52,48,78),
	P1=Color3.fromRGB(238,234,255),P2=Color3.fromRGB(158,152,196),P3=Color3.fromRGB(88,82,118),
	Green=Color3.fromRGB(72,218,122),Red=Color3.fromRGB(228,70,88),Gold=Color3.fromRGB(242,192,58),
	Border=Color3.fromRGB(52,45,88),Sep=Color3.fromRGB(38,32,62),
}

local State={Open=true,Tab="farm",Toggles={},Drops={},Sliders={},Loops={},Connections={}}
local BF={Remotes={},Char=nil,Root=nil,Hum=nil,Level=0,Sea=1}

local function getChar()
	BF.Char=LP.Character
	if BF.Char then
		BF.Root=BF.Char:FindFirstChild("HumanoidRootPart")
		BF.Hum=BF.Char:FindFirstChildOfClass("Humanoid")
	end
	return BF.Char~=nil
end
getChar()
LP.CharacterAdded:Connect(function(c) BF.Char=c BF.Root=c:WaitForChild("HumanoidRootPart") BF.Hum=c:WaitForChild("Humanoid") end)

local function scanRemotes()
	local function scan(parent,depth)
		if depth>6 then return end
		for _,v in ipairs(parent:GetChildren()) do
			if v:IsA("RemoteEvent") or v:IsA("RemoteFunction") then
				local n=v.Name:lower()
				BF.Remotes[n]=v
				if n:find("action") then BF.Remotes.action=v end
				if n:find("quest") then BF.Remotes.quest=v end
				if n:find("stat") then BF.Remotes.stat=v end
				if n:find("raid") then BF.Remotes.raid=v end
				if n:find("chest") then BF.Remotes.chest=v end
				if n:find("fish") then BF.Remotes.fish=v end
				if n:find("fruit") then BF.Remotes.fruit=v end
				if n:find("energy") then BF.Remotes.energy=v end
				if n:find("redeem") or n:find("code") then BF.Remotes.code=v end
				if n:find("race") then BF.Remotes.race=v end
				if n:find("start") and n:find("raid") then BF.Remotes.startRaid=v end
			end
			scan(v,depth+1)
		end
	end
	scan(ReplicatedStorage,0)
	local gameRem=Workspace:FindFirstChild("RemoteEvents") or Workspace:FindFirstChild("Remotes")
	if gameRem then scan(gameRem,0) end
end
task.delay(3,scanRemotes)

local function findRemote(name)
	local lo=name:lower()
	if BF.Remotes[lo] then return BF.Remotes[lo] end
	local function search(parent,depth)
		if depth>5 then return nil end
		for _,v in ipairs(parent:GetChildren()) do
			if (v:IsA("RemoteEvent") or v:IsA("RemoteFunction")) and v.Name:lower():find(lo) then
				BF.Remotes[lo]=v
				return v
			end
			local found=search(v,depth+1)
			if found then return found end
		end
		return nil
	end
	return search(ReplicatedStorage,0) or search(Workspace,0)
end

local Loops={}
local function startLoop(id,fn,interval)
	State.Toggles[id]=true
	if Loops[id] then return end
	Loops[id]=true
	task.spawn(function()
		while State.Toggles[id] and Loops[id] do
			local ok,err=pcall(fn)
			if not ok then task.wait(1) end
			task.wait(interval or 0.1)
		end
		Loops[id]=nil
	end)
end
local function stopLoop(id)
	State.Toggles[id]=false
	Loops[id]=nil
end

local GUI=Instance.new("ScreenGui")
GUI.Name="KryptonHub_v3"
GUI.ResetOnSpawn=false
GUI.ZIndexBehavior=Enum.ZIndexBehavior.Sibling
GUI.IgnoreGuiInset=true
local ok=pcall(function() GUI.Parent=CoreGui end)
if not ok then GUI.Parent=LP.PlayerGui end

local BlurFX=Instance.new("BlurEffect")
BlurFX.Size=0
BlurFX.Parent=Camera

local Main=Instance.new("Frame",GUI)
Main.Name="Main"
Main.Size=UDim2.new(0,760,0,500)
Main.Position=UDim2.new(0.5,-380,0.5,-250)
Main.BackgroundColor3=T.WinBG
Main.BackgroundTransparency=T.WinTrans
Main.BorderSizePixel=0
Main.ClipsDescendants=true
Instance.new("UICorner",Main).CornerRadius=UDim.new(0,14)
local WinStroke=Instance.new("UIStroke",Main)
WinStroke.Color=T.Border
WinStroke.Thickness=1
WinStroke.Transparency=0.4

local WinTint=Instance.new("Frame",Main)
WinTint.Size=UDim2.new(1,0,1,0)
WinTint.BackgroundColor3=Color3.fromRGB(6,4,14)
WinTint.BackgroundTransparency=0.60
WinTint.BorderSizePixel=0
WinTint.ZIndex=0

local function tween(obj,props,t,s)
	TweenService:Create(obj,TweenInfo.new(t or 0.18,Enum.EasingStyle[s or "Quad"],Enum.EasingDirection.Out),props):Play()
end

local function setOpen(v)
	State.Open=v
	tween(Main,{BackgroundTransparency=v and T.WinTrans or 1},0.22)
	tween(BlurFX,{Size=v and 8 or 0},0.22)
	for _,d in ipairs(Main:GetDescendants()) do
		if d:IsA("GuiObject") and d~=Main then
			if v then d.Visible=true
			else task.delay(0.22,function() if not State.Open then d.Visible=false end end) end
		end
	end
end

local TitleBar=Instance.new("Frame",Main)
TitleBar.Name="TitleBar"
TitleBar.Size=UDim2.new(1,0,0,40)
TitleBar.BackgroundColor3=Color3.fromRGB(6,4,14)
TitleBar.BackgroundTransparency=0.65
TitleBar.BorderSizePixel=0
TitleBar.ZIndex=10
local TBStroke=Instance.new("UIStroke",TitleBar)
TBStroke.Color=T.Sep
TBStroke.Thickness=1
TBStroke.Transparency=0.5

local TBLogo=Instance.new("TextLabel",TitleBar)
TBLogo.Text="⬡  Krypton Hub"
TBLogo.Size=UDim2.new(0,180,1,0)
TBLogo.BackgroundTransparency=1
TBLogo.TextColor3=T.P1
TBLogo.Font=Enum.Font.GothamBold
TBLogo.TextSize=13
TBLogo.TextXAlignment=Enum.TextXAlignment.Left
TBLogo.Position=UDim2.new(0,14,0,0)
TBLogo.ZIndex=11

local TBVer=Instance.new("TextLabel",TitleBar)
TBVer.Text="v3.0 · BF Update 30"
TBVer.Size=UDim2.new(0,160,1,0)
TBVer.Position=UDim2.new(0,180,0,0)
TBVer.BackgroundTransparency=1
TBVer.TextColor3=T.P3
TBVer.Font=Enum.Font.GothamMedium
TBVer.TextSize=10
TBVer.TextXAlignment=Enum.TextXAlignment.Left
TBVer.ZIndex=11

local TBClose=Instance.new("TextButton",TitleBar)
TBClose.Text="✕"
TBClose.Size=UDim2.new(0,30,0,24)
TBClose.Position=UDim2.new(1,-38,0.5,-12)
TBClose.BackgroundColor3=Color3.fromRGB(220,55,75)
TBClose.BackgroundTransparency=0.6
TBClose.TextColor3=T.P1
TBClose.Font=Enum.Font.GothamBold
TBClose.TextSize=12
TBClose.BorderSizePixel=0
TBClose.ZIndex=12
Instance.new("UICorner",TBClose).CornerRadius=UDim.new(0,6)
TBClose.MouseButton1Click:Connect(function() setOpen(false) end)
TBClose.MouseEnter:Connect(function() tween(TBClose,{BackgroundTransparency=0.2},0.1) end)
TBClose.MouseLeave:Connect(function() tween(TBClose,{BackgroundTransparency=0.6},0.1) end)

local dragging,dragStart,startPos=false,nil,nil
TitleBar.InputBegan:Connect(function(i) if i.UserInputType==Enum.UserInputType.MouseButton1 then dragging=true dragStart=i.Position startPos=Main.Position end end)
UserInputService.InputChanged:Connect(function(i) if dragging and i.UserInputType==Enum.UserInputType.MouseDelta then local d=i.Position-dragStart Main.Position=UDim2.new(startPos.X.Scale,startPos.X.Offset+d.X,startPos.Y.Scale,startPos.Y.Offset+d.Y) end end)
UserInputService.InputEnded:Connect(function(i) if i.UserInputType==Enum.UserInputType.MouseButton1 then dragging=false end end)

local Sidebar=Instance.new("Frame",Main)
Sidebar.Name="Sidebar"
Sidebar.Size=UDim2.new(0,168,1,-40)
Sidebar.Position=UDim2.new(0,0,0,40)
Sidebar.BackgroundColor3=T.Side
Sidebar.BackgroundTransparency=T.SideTrans
Sidebar.BorderSizePixel=0
local SideStroke=Instance.new("UIStroke",Sidebar)
SideStroke.Color=T.Border
SideStroke.Thickness=1
SideStroke.Transparency=0.5

local NavList=Instance.new("ScrollingFrame",Sidebar)
NavList.Size=UDim2.new(1,0,1,-50)
NavList.Position=UDim2.new(0,0,0,0)
NavList.BackgroundTransparency=1
NavList.BorderSizePixel=0
NavList.ScrollBarThickness=2
NavList.ScrollBarImageColor3=T.Border
NavList.CanvasSize=UDim2.new(0,0,0,0)
NavList.AutomaticCanvasSize=Enum.AutomaticSize.Y
local NavPad=Instance.new("UIPadding",NavList)
NavPad.PaddingLeft=UDim.new(0,6)
NavPad.PaddingRight=UDim.new(0,6)
NavPad.PaddingTop=UDim.new(0,8)
NavPad.PaddingBottom=UDim.new(0,4)
local NavLayout=Instance.new("UIListLayout",NavList)
NavLayout.Padding=UDim.new(0,2)
NavLayout.SortOrder=Enum.SortOrder.LayoutOrder

local SideFooter=Instance.new("TextLabel",Sidebar)
SideFooter.Size=UDim2.new(1,0,0,46)
SideFooter.Position=UDim2.new(0,0,1,-46)
SideFooter.BackgroundTransparency=1
SideFooter.Text="morceauxdemetale\ndiscord.gg/Rh6yDShey6"
SideFooter.TextColor3=T.P3
SideFooter.Font=Enum.Font.Gotham
SideFooter.TextSize=9
SideFooter.TextWrapped=true

local ContentArea=Instance.new("Frame",Main)
ContentArea.Name="Content"
ContentArea.Size=UDim2.new(1,-168,1,-40)
ContentArea.Position=UDim2.new(0,168,0,40)
ContentArea.BackgroundTransparency=1
ContentArea.BorderSizePixel=0
ContentArea.ClipsDescendants=true

local Pages={}
local NavBtns={}
local ActivePage=nil

local TABS={
	{id="farm",icon="⚔",label="Main Farm"},
	{id="mastery",icon="📈",label="Mastery"},
	{id="quests",icon="📜",label="Quests"},
	{id="raids",icon="⚡",label="Raids"},
	{id="bosses",icon="👹",label="Boss Farm"},
	{id="events",icon="🌊",label="Sea Events"},
	{id="race",icon="🏁",label="Race / V4"},
	{id="sniper",icon="🍎",label="Fruit Sniper"},
	{id="combat",icon="🎯",label="Combat"},
	{id="movement",icon="🏃",label="Movement"},
	{id="esp",icon="👁",label="ESP"},
	{id="fishing",icon="🎣",label="Fishing"},
	{id="styles",icon="🥊",label="Styles"},
	{id="teleport",icon="🌀",label="Teleport"},
	{id="boats",icon="⛵",label="Boats"},
	{id="shop",icon="🛒",label="Shop"},
	{id="stats",icon="📊",label="Stats"},
	{id="settings",icon="⚙",label="Settings"},
}

local function switchTab(id)
	State.Tab=id
	for tid,page in pairs(Pages) do
		page.Visible=tid==id
	end
	for tid,btn in pairs(NavBtns) do
		if tid==id then
			tween(btn,{BackgroundTransparency=0.55,BackgroundColor3=T.Accent},0.14)
			local lbl=btn:FindFirstChildOfClass("TextLabel")
			if lbl then tween(lbl,{TextColor3=T.P1},0.14) end
		else
			tween(btn,{BackgroundTransparency=0.88,BackgroundColor3=T.Card},0.14)
			local lbl=btn:FindFirstChildOfClass("TextLabel")
			if lbl then tween(lbl,{TextColor3=T.P2},0.14) end
		end
	end
end

for i,tab in ipairs(TABS) do
	local btn=Instance.new("TextButton",NavList)
	btn.Name=tab.id
	btn.Size=UDim2.new(1,0,0,32)
	btn.BackgroundColor3=T.Card
	btn.BackgroundTransparency=0.88
	btn.BorderSizePixel=0
	btn.Text=""
	btn.LayoutOrder=i
	Instance.new("UICorner",btn).CornerRadius=UDim.new(0,8)

	local icon=Instance.new("TextLabel",btn)
	icon.Size=UDim2.new(0,22,1,0)
	icon.Position=UDim2.new(0,8,0,0)
	icon.BackgroundTransparency=1
	icon.Text=tab.icon
	icon.TextSize=14
	icon.Font=Enum.Font.GothamBold
	icon.TextColor3=T.P2

	local lbl=Instance.new("TextLabel",btn)
	lbl.Size=UDim2.new(1,-36,1,0)
	lbl.Position=UDim2.new(0,34,0,0)
	lbl.BackgroundTransparency=1
	lbl.Text=tab.label
	lbl.Font=Enum.Font.GothamMedium
	lbl.TextSize=11.5
	lbl.TextColor3=T.P2
	lbl.TextXAlignment=Enum.TextXAlignment.Left

	btn.MouseEnter:Connect(function()
		if State.Tab~=tab.id then tween(btn,{BackgroundTransparency=0.75},0.1) end
	end)
	btn.MouseLeave:Connect(function()
		if State.Tab~=tab.id then tween(btn,{BackgroundTransparency=0.88},0.1) end
	end)
	btn.MouseButton1Click:Connect(function() switchTab(tab.id) end)

	local page=Instance.new("ScrollingFrame",ContentArea)
	page.Name=tab.id
	page.Size=UDim2.new(1,0,1,0)
	page.BackgroundTransparency=1
	page.BorderSizePixel=0
	page.ScrollBarThickness=3
	page.ScrollBarImageColor3=T.Border
	page.CanvasSize=UDim2.new(0,0,0,0)
	page.AutomaticCanvasSize=Enum.AutomaticSize.Y
	page.Visible=false
	local pp=Instance.new("UIPadding",page)
	pp.PaddingLeft=UDim.new(0,10)
	pp.PaddingRight=UDim.new(0,10)
	pp.PaddingTop=UDim.new(0,10)
	pp.PaddingBottom=UDim.new(0,10)
	local pl=Instance.new("UIListLayout",page)
	pl.Padding=UDim.new(0,6)
	pl.SortOrder=Enum.SortOrder.LayoutOrder

	Pages[tab.id]=page
	NavBtns[tab.id]=btn
end

local elemOrder={}
for id,_ in pairs(Pages) do elemOrder[id]=0 end

local function nextOrder(pageId)
	elemOrder[pageId]=(elemOrder[pageId] or 0)+1
	return elemOrder[pageId]
end

local function makeHeader(page,title,sub)
	local f=Instance.new("Frame",page)
	f.Size=UDim2.new(1,0,0,sub and 44 or 32)
	f.BackgroundTransparency=1
	f.BorderSizePixel=0
	f.LayoutOrder=nextOrder(page.Name)
	local t=Instance.new("TextLabel",f)
	t.Size=UDim2.new(1,0,0,22)
	t.BackgroundTransparency=1
	t.Text=title
	t.Font=Enum.Font.GothamBold
	t.TextSize=15
	t.TextColor3=T.P1
	t.TextXAlignment=Enum.TextXAlignment.Left
	if sub then
		local s=Instance.new("TextLabel",f)
		s.Size=UDim2.new(1,0,0,16)
		s.Position=UDim2.new(0,0,0,24)
		s.BackgroundTransparency=1
		s.Text=sub
		s.Font=Enum.Font.Gotham
		s.TextSize=10
		s.TextColor3=T.P3
		s.TextXAlignment=Enum.TextXAlignment.Left
	end
	return f
end

local function makeSep(page,label)
	local f=Instance.new("Frame",page)
	f.Size=UDim2.new(1,0,0,20)
	f.BackgroundTransparency=1
	f.BorderSizePixel=0
	f.LayoutOrder=nextOrder(page.Name)
	local t=Instance.new("TextLabel",f)
	t.Size=UDim2.new(0,0,1,0)
	t.AutomaticSize=Enum.AutomaticSize.X
	t.BackgroundTransparency=1
	t.Text=label:upper()
	t.Font=Enum.Font.GothamBold
	t.TextSize=9
	t.TextColor3=T.P3
	t.TextXAlignment=Enum.TextXAlignment.Left
	local line=Instance.new("Frame",f)
	line.Size=UDim2.new(1,-80,0,1)
	line.Position=UDim2.new(0,76,0.5,0)
	line.BackgroundColor3=T.Sep
	line.BackgroundTransparency=0.4
	line.BorderSizePixel=0
	return f
end

local function makeCard(page,extraH)
	local c=Instance.new("Frame",page)
	c.Name="Card"
	c.Size=UDim2.new(1,0,0,extraH or 42)
	c.BackgroundColor3=T.Card
	c.BackgroundTransparency=T.CardTrans
	c.BorderSizePixel=0
	c.LayoutOrder=nextOrder(page.Name)
	c.AutomaticSize=Enum.AutomaticSize.Y
	Instance.new("UICorner",c).CornerRadius=UDim.new(0,10)
	local cs=Instance.new("UIStroke",c)
	cs.Color=T.Border
	cs.Thickness=1
	cs.Transparency=0.55
	local cl=Instance.new("UIListLayout",c)
	cl.SortOrder=Enum.SortOrder.LayoutOrder
	local cp=Instance.new("UIPadding",c)
	cp.PaddingLeft=UDim.new(0,0)
	cp.PaddingRight=UDim.new(0,0)
	return c
end

local function makeSw(id,default)
	local container=Instance.new("Frame")
	container.Size=UDim2.new(0,38,0,22)
	container.BackgroundTransparency=1
	container.BorderSizePixel=0

	local track=Instance.new("Frame",container)
	track.Size=UDim2.new(1,0,1,0)
	track.BackgroundColor3=State.Toggles[id] and T.TogOn or T.TogOff
	track.BorderSizePixel=0
	Instance.new("UICorner",track).CornerRadius=UDim.new(0,11)

	local thumb=Instance.new("Frame",track)
	thumb.Size=UDim2.new(0,16,0,16)
	thumb.Position=UDim2.new(0,State.Toggles[id] and 19 or 3,0.5,-8)
	thumb.BackgroundColor3=Color3.fromRGB(255,255,255)
	thumb.BorderSizePixel=0
	Instance.new("UICorner",thumb).CornerRadius=UDim.new(0,8)

	local btn=Instance.new("TextButton",container)
	btn.Size=UDim2.new(1,0,1,0)
	btn.BackgroundTransparency=1
	btn.Text=""
	btn.ZIndex=10

	btn.MouseButton1Click:Connect(function()
		State.Toggles[id]=not State.Toggles[id]
		local on=State.Toggles[id]
		tween(track,{BackgroundColor3=on and T.TogOn or T.TogOff},0.15)
		tween(thumb,{Position=UDim2.new(0,on and 19 or 3,0.5,-8)},0.15,"Back")
	end)

	if default then State.Toggles[id]=true end
	return container,btn,function() return State.Toggles[id] end
end

local function makeToggleRow(card,id,label,desc,default,onChange)
	local row=Instance.new("Frame",card)
	row.Size=UDim2.new(1,0,0,52)
	row.BackgroundTransparency=1
	row.BorderSizePixel=0
	row.LayoutOrder=nextOrder(card.Parent and card.Parent.Name or "")

	local sep=Instance.new("Frame",row)
	sep.Size=UDim2.new(1,-24,0,1)
	sep.Position=UDim2.new(0,12,1,-1)
	sep.BackgroundColor3=T.Sep
	sep.BackgroundTransparency=0.5
	sep.BorderSizePixel=0

	local lbl=Instance.new("TextLabel",row)
	lbl.Size=UDim2.new(1,-58,0,22)
	lbl.Position=UDim2.new(0,12,0,8)
	lbl.BackgroundTransparency=1
	lbl.Text=label
	lbl.Font=Enum.Font.GothamMedium
	lbl.TextSize=12
	lbl.TextColor3=T.P1
	lbl.TextXAlignment=Enum.TextXAlignment.Left

	if desc then
		local d=Instance.new("TextLabel",row)
		d.Size=UDim2.new(1,-58,0,16)
		d.Position=UDim2.new(0,12,0,28)
		d.BackgroundTransparency=1
		d.Text=desc
		d.Font=Enum.Font.Gotham
		d.TextSize=10
		d.TextColor3=T.P3
		d.TextXAlignment=Enum.TextXAlignment.Left
	end

	local sw,btn,getter=makeSw(id,default)
	sw.Position=UDim2.new(1,-50,0.5,-11)
	sw.Parent=row

	local hov=Instance.new("TextButton",row)
	hov.Size=UDim2.new(1,-58,1,0)
	hov.BackgroundTransparency=1
	hov.Text=""
	hov.ZIndex=5
	hov.MouseButton1Click:Connect(function()
		State.Toggles[id]=not State.Toggles[id]
		local on=State.Toggles[id]
		local tr=sw:FindFirstChild("Frame")
		local th=tr and tr:FindFirstChild("Frame")
		if tr then tween(tr,{BackgroundColor3=on and T.TogOn or T.TogOff},0.15) end
		if th then tween(th,{Position=UDim2.new(0,on and 19 or 3,0.5,-8)},0.15,"Back") end
		if onChange then onChange(on) end
	end)
	btn.MouseButton1Click:Connect(function()
		if onChange then onChange(State.Toggles[id]) end
	end)

	return row,getter
end

local function makeSlider(card,id,label,min,max,default,sfx,onChange)
	State.Sliders[id]=default
	local row=Instance.new("Frame",card)
	row.Size=UDim2.new(1,0,0,56)
	row.BackgroundTransparency=1
	row.BorderSizePixel=0

	local sep=Instance.new("Frame",row)
	sep.Size=UDim2.new(1,-24,0,1)
	sep.Position=UDim2.new(0,12,1,-1)
	sep.BackgroundColor3=T.Sep
	sep.BackgroundTransparency=0.5
	sep.BorderSizePixel=0

	local lbl=Instance.new("TextLabel",row)
	lbl.Size=UDim2.new(0.6,0,0,18)
	lbl.Position=UDim2.new(0,12,0,8)
	lbl.BackgroundTransparency=1
	lbl.Text=label
	lbl.Font=Enum.Font.GothamMedium
	lbl.TextSize=11
	lbl.TextColor3=T.P1
	lbl.TextXAlignment=Enum.TextXAlignment.Left

	local valLbl=Instance.new("TextLabel",row)
	valLbl.Size=UDim2.new(0.4,-12,0,18)
	valLbl.Position=UDim2.new(0.6,0,0,8)
	valLbl.BackgroundTransparency=1
	valLbl.Text=tostring(default)..(sfx or "")
	valLbl.Font=Enum.Font.GothamBold
	valLbl.TextSize=11
	valLbl.TextColor3=T.Accent
	valLbl.TextXAlignment=Enum.TextXAlignment.Right

	local track=Instance.new("Frame",row)
	track.Size=UDim2.new(1,-24,0,4)
	track.Position=UDim2.new(0,12,0,36)
	track.BackgroundColor3=T.TogOff
	track.BorderSizePixel=0
	Instance.new("UICorner",track).CornerRadius=UDim.new(0,2)

	local fill=Instance.new("Frame",track)
	fill.BackgroundColor3=T.Accent
	fill.BorderSizePixel=0
	local pct=(default-min)/(max-min)
	fill.Size=UDim2.new(pct,0,1,0)
	Instance.new("UICorner",fill).CornerRadius=UDim.new(0,2)

	local thumb=Instance.new("Frame",track)
	thumb.Size=UDim2.new(0,14,0,14)
	thumb.Position=UDim2.new(pct,-7,0.5,-7)
	thumb.BackgroundColor3=T.P1
	thumb.BorderSizePixel=0
	Instance.new("UICorner",thumb).CornerRadius=UDim.new(0,7)

	local draggingSl=false
	local btn=Instance.new("TextButton",track)
	btn.Size=UDim2.new(1,0,0,20)
	btn.Position=UDim2.new(0,0,0.5,-10)
	btn.BackgroundTransparency=1
	btn.Text=""
	btn.ZIndex=10

	local function update(x)
		local rel=math.clamp((x-track.AbsolutePosition.X)/track.AbsoluteSize.X,0,1)
		local val=math.floor(min+rel*(max-min))
		State.Sliders[id]=val
		fill.Size=UDim2.new(rel,0,1,0)
		thumb.Position=UDim2.new(rel,-7,0.5,-7)
		valLbl.Text=tostring(val)..(sfx or "")
		if onChange then onChange(val) end
	end

	btn.MouseButton1Down:Connect(function() draggingSl=true update(Mouse.X) end)
	UserInputService.InputEnded:Connect(function(i) if i.UserInputType==Enum.UserInputType.MouseButton1 then draggingSl=false end end)
	RunService.RenderStepped:Connect(function() if draggingSl then update(Mouse.X) end end)

	return row
end

local function makeDropdown(card,id,label,options,default,onChange)
	State.Drops[id]=default or options[1]
	local row=Instance.new("Frame",card)
	row.Size=UDim2.new(1,0,0,52)
	row.BackgroundTransparency=1
	row.BorderSizePixel=0

	local lbl=Instance.new("TextLabel",row)
	lbl.Size=UDim2.new(1,-24,0,16)
	lbl.Position=UDim2.new(0,12,0,6)
	lbl.BackgroundTransparency=1
	lbl.Text=label:upper()
	lbl.Font=Enum.Font.GothamBold
	lbl.TextSize=9
	lbl.TextColor3=T.P3
	lbl.TextXAlignment=Enum.TextXAlignment.Left

	local selFrame=Instance.new("Frame",row)
	selFrame.Size=UDim2.new(1,-24,0,24)
	selFrame.Position=UDim2.new(0,12,0,24)
	selFrame.BackgroundColor3=Color3.fromRGB(14,10,28)
	selFrame.BackgroundTransparency=0.4
	selFrame.BorderSizePixel=0
	Instance.new("UICorner",selFrame).CornerRadius=UDim.new(0,6)
	local selStroke=Instance.new("UIStroke",selFrame)
	selStroke.Color=T.Border
	selStroke.Thickness=1
	selStroke.Transparency=0.5

	local selLbl=Instance.new("TextLabel",selFrame)
	selLbl.Size=UDim2.new(1,-30,1,0)
	selLbl.Position=UDim2.new(0,8,0,0)
	selLbl.BackgroundTransparency=1
	selLbl.Text=State.Drops[id]
	selLbl.Font=Enum.Font.GothamMedium
	selLbl.TextSize=11
	selLbl.TextColor3=T.P1
	selLbl.TextXAlignment=Enum.TextXAlignment.Left

	local arr=Instance.new("TextLabel",selFrame)
	arr.Size=UDim2.new(0,20,1,0)
	arr.Position=UDim2.new(1,-24,0,0)
	arr.BackgroundTransparency=1
	arr.Text="▾"
	arr.Font=Enum.Font.GothamBold
	arr.TextSize=11
	arr.TextColor3=T.P3

	local idx=1
	for i,o in ipairs(options) do if o==State.Drops[id] then idx=i break end end

	local btn=Instance.new("TextButton",selFrame)
	btn.Size=UDim2.new(1,0,1,0)
	btn.BackgroundTransparency=1
	btn.Text=""
	btn.ZIndex=10
	btn.MouseButton1Click:Connect(function()
		idx=idx%#options+1
		State.Drops[id]=options[idx]
		selLbl.Text=options[idx]
		if onChange then onChange(options[idx]) end
	end)

	local sep=Instance.new("Frame",row)
	sep.Size=UDim2.new(1,-24,0,1)
	sep.Position=UDim2.new(0,12,1,-1)
	sep.BackgroundColor3=T.Sep
	sep.BackgroundTransparency=0.5
	sep.BorderSizePixel=0

	return row
end

local function makeButton(card,text,color,onChange)
	local row=Instance.new("Frame",card)
	row.Size=UDim2.new(1,0,0,46)
	row.BackgroundTransparency=1
	row.BorderSizePixel=0

	local btn=Instance.new("TextButton",row)
	btn.Size=UDim2.new(1,-24,0,30)
	btn.Position=UDim2.new(0,12,0,8)
	btn.BackgroundColor3=color or T.Accent
	btn.BackgroundTransparency=0.25
	btn.BorderSizePixel=0
	btn.Text=text
	btn.Font=Enum.Font.GothamBold
	btn.TextSize=11.5
	btn.TextColor3=T.P1
	Instance.new("UICorner",btn).CornerRadius=UDim.new(0,8)
	local bs=Instance.new("UIStroke",btn)
	bs.Color=color or T.Accent
	bs.Thickness=1
	bs.Transparency=0.6

	btn.MouseEnter:Connect(function() tween(btn,{BackgroundTransparency=0.10},0.1) end)
	btn.MouseLeave:Connect(function() tween(btn,{BackgroundTransparency=0.25},0.1) end)
	btn.MouseButton1Click:Connect(function()
		if onChange then onChange() end
	end)

	local sep=Instance.new("Frame",row)
	sep.Size=UDim2.new(1,-24,0,1)
	sep.Position=UDim2.new(0,12,1,-1)
	sep.BackgroundColor3=T.Sep
	sep.BackgroundTransparency=0.5
	sep.BorderSizePixel=0

	return row,btn
end

local function makeInput(card,id,label,placeholder)
	local row=Instance.new("Frame",card)
	row.Size=UDim2.new(1,0,0,58)
	row.BackgroundTransparency=1
	row.BorderSizePixel=0

	local lbl=Instance.new("TextLabel",row)
	lbl.Size=UDim2.new(1,-24,0,16)
	lbl.Position=UDim2.new(0,12,0,6)
	lbl.BackgroundTransparency=1
	lbl.Text=label:upper()
	lbl.Font=Enum.Font.GothamBold
	lbl.TextSize=9
	lbl.TextColor3=T.P3
	lbl.TextXAlignment=Enum.TextXAlignment.Left

	local inp=Instance.new("TextBox",row)
	inp.Size=UDim2.new(1,-24,0,28)
	inp.Position=UDim2.new(0,12,0,24)
	inp.BackgroundColor3=Color3.fromRGB(12,8,24)
	inp.BackgroundTransparency=0.4
	inp.BorderSizePixel=0
	inp.Text=""
	inp.PlaceholderText=placeholder or ""
	inp.PlaceholderColor3=T.P3
	inp.Font=Enum.Font.GothamMedium
	inp.TextSize=11
	inp.TextColor3=T.P1
	inp.TextXAlignment=Enum.TextXAlignment.Left
	Instance.new("UICorner",inp).CornerRadius=UDim.new(0,6)
	local is=Instance.new("UIStroke",inp)
	is.Color=T.Border
	is.Thickness=1
	is.Transparency=0.5
	local ip=Instance.new("UIPadding",inp)
	ip.PaddingLeft=UDim.new(0,8)

	inp.Focused:Connect(function() tween(is,{Transparency=0,Color=T.Accent},0.12) end)
	inp.FocusLost:Connect(function() tween(is,{Transparency=0.5,Color=T.Border},0.12) end)

	local sep=Instance.new("Frame",row)
	sep.Size=UDim2.new(1,-24,0,1)
	sep.Position=UDim2.new(0,12,1,-1)
	sep.BackgroundColor3=T.Sep
	sep.BackgroundTransparency=0.5
	sep.BorderSizePixel=0

	return row,inp
end

local function makeTiles(page,tiles)
	local f=Instance.new("Frame",page)
	f.Size=UDim2.new(1,0,0,78)
	f.BackgroundColor3=T.Card
	f.BackgroundTransparency=T.CardTrans
	f.BorderSizePixel=0
	f.LayoutOrder=nextOrder(page.Name)
	Instance.new("UICorner",f).CornerRadius=UDim.new(0,10)
	local fs=Instance.new("UIStroke",f)
	fs.Color=T.Border
	fs.Thickness=1
	fs.Transparency=0.55
	local fl=Instance.new("UIGridLayout",f)
	fl.CellSize=UDim2.new(1/#tiles,0,1,0)
	fl.CellPadding=UDim2.new(0,0,0,0)
	fl.SortOrder=Enum.SortOrder.LayoutOrder
	for i,t2 in ipairs(tiles) do
		local cell=Instance.new("Frame",f)
		cell.BackgroundTransparency=1
		cell.LayoutOrder=i
		local num=Instance.new("TextLabel",cell)
		num.Size=UDim2.new(1,0,0,36)
		num.Position=UDim2.new(0,0,0,12)
		num.BackgroundTransparency=1
		num.Text=t2.val or "—"
		num.Font=Enum.Font.GothamBold
		num.TextSize=22
		num.TextColor3=t2.color or T.Accent
		num.Name=t2.id or ""
		local lbl=Instance.new("TextLabel",cell)
		lbl.Size=UDim2.new(1,0,0,16)
		lbl.Position=UDim2.new(0,0,0,48)
		lbl.BackgroundTransparency=1
		lbl.Text=t2.label
		lbl.Font=Enum.Font.GothamMedium
		lbl.TextSize=9
		lbl.TextColor3=T.P3
		if i<#tiles then
			local divider=Instance.new("Frame",cell)
			divider.Size=UDim2.new(0,1,0.6,0)
			divider.Position=UDim2.new(1,0,0.2,0)
			divider.BackgroundColor3=T.Sep
			divider.BackgroundTransparency=0.5
			divider.BorderSizePixel=0
		end
	end
	return f
end

local statKills=nil
local statLevel=nil
local statActive=nil
local statSea=nil

local function updateStatTile(name,val)
	local page=Pages.farm
	if not page then return end
	for _,f in ipairs(page:GetChildren()) do
		if f:IsA("Frame") then
			local t2=f:FindFirstChild(name)
			if t2 then t2.Text=tostring(val) end
		end
	end
end

local function notify(title,msg)
	local notif=Instance.new("Frame",GUI)
	notif.Size=UDim2.new(0,280,0,56)
	notif.Position=UDim2.new(1,-300,1,-70)
	notif.BackgroundColor3=T.WinBG
	notif.BackgroundTransparency=0.10
	notif.BorderSizePixel=0
	notif.ZIndex=100
	notif.AnchorPoint=Vector2.new(0,1)
	Instance.new("UICorner",notif).CornerRadius=UDim.new(0,10)
	local ns=Instance.new("UIStroke",notif)
	ns.Color=T.Accent
	ns.Thickness=1
	ns.Transparency=0.4
	local accent=Instance.new("Frame",notif)
	accent.Size=UDim2.new(0,3,1,0)
	accent.BackgroundColor3=T.Accent
	accent.BackgroundTransparency=0
	accent.BorderSizePixel=0
	Instance.new("UICorner",accent).CornerRadius=UDim.new(0,10)
	local t=Instance.new("TextLabel",notif)
	t.Size=UDim2.new(1,-16,0,20)
	t.Position=UDim2.new(0,12,0,8)
	t.BackgroundTransparency=1
	t.Text=title
	t.Font=Enum.Font.GothamBold
	t.TextSize=12
	t.TextColor3=T.P1
	t.TextXAlignment=Enum.TextXAlignment.Left
	t.ZIndex=101
	local m=Instance.new("TextLabel",notif)
	m.Size=UDim2.new(1,-16,0,16)
	m.Position=UDim2.new(0,12,0,30)
	m.BackgroundTransparency=1
	m.Text=msg
	m.Font=Enum.Font.Gotham
	m.TextSize=10
	m.TextColor3=T.P2
	m.TextXAlignment=Enum.TextXAlignment.Left
	m.ZIndex=101
	notif.Position=UDim2.new(1,20,1,-70)
	tween(notif,{Position=UDim2.new(1,-300,1,-70)},0.22,"Back")
	task.delay(3.5,function()
		tween(notif,{Position=UDim2.new(1,20,1,-70)},0.18)
		task.delay(0.2,function() notif:Destroy() end)
	end)
end

local function getNearestEnemy(range)
	if not BF.Root then return nil end
	local nearest,minDist=nil,range or 500
	for _,p in ipairs(Players:GetPlayers()) do
		if p~=LP and p.Character then
			local root=p.Character:FindFirstChild("HumanoidRootPart")
			local hum=p.Character:FindFirstChildOfClass("Humanoid")
			if root and hum and hum.Health>0 then
				local dist=(BF.Root.Position-root.Position).Magnitude
				if dist<minDist then minDist=dist nearest=p.Character end
			end
		end
	end
	for _,model in ipairs(Workspace:GetDescendants()) do
		if model:IsA("Model") and model~=BF.Char then
			local root=model:FindFirstChild("HumanoidRootPart")
			local hum=model:FindFirstChildOfClass("Humanoid")
			if root and hum and hum.Health>0 then
				local dist=(BF.Root.Position-root.Position).Magnitude
				if dist<minDist then minDist=dist nearest=model end
			end
		end
	end
	return nearest
end

local function attackTarget(target)
	if not target or not BF.Root then return end
	local rem=findRemote("Z_Remote") or findRemote("action") or findRemote("Attack")
	if rem and rem:IsA("RemoteEvent") then
		local root=target:FindFirstChild("HumanoidRootPart")
		if root then rem:FireServer("Z",{Position=root.Position,Target=target}) end
	end
	local mouseRef=Mouse
	local hum=BF.Hum
	if hum then hum:MoveTo(target.HumanoidRootPart and target.HumanoidRootPart.Position or target:GetPivot().Position) end
end

local BossNames={
	"Gorilla King","Bobby","Yeti","The Saw","Vice Admiral","Greybeard","Warden",
	"Chief Warden","Swan","Magma Admiral","Fishman Lord","Wysper","Thunder God","Cyborg",
	"Saber Expert","Diamond","Jeremy","Don Swan","Fajita","Smoke Admiral","Awakened Ice Admiral",
	"Tide Keeper","Darkbeard","Stone","Island Empress","Kilo Admiral","Captain Elephant",
	"Beautiful Pirate","Longma","Soul Reaper","Cake Queen","Cake Prince","Dough King",
	"Tyrant","rip_indra","Leviathan","Red Commander","Rip Commander",
}

local function findBoss(name)
	for _,m in ipairs(Workspace:GetDescendants()) do
		if m:IsA("Model") then
			local hum=m:FindFirstChildOfClass("Humanoid")
			if hum and hum.Health>0 then
				if name and name~="Any" then
					if m.Name:find(name,1,true) then return m end
				else
					for _,bn in ipairs(BossNames) do
						if m.Name:find(bn,1,true) then return m end
					end
				end
			end
		end
	end
	return nil
end

local Islands={
	["Starter Island"]=Vector3.new(-1079,19,352),
	["Marine Starter"]=Vector3.new(-2.9,67.4,1571),
	["Middle Town"]=Vector3.new(466.5,15,633.8),
	["Jungle"]=Vector3.new(-1719,13,-556),
	["Pirate Village"]=Vector3.new(-1374,14,1875),
	["Desert"]=Vector3.new(1019,8,1532),
	["Frozen Village"]=Vector3.new(1485,14,-744),
	["Marine Fortress"]=Vector3.new(-1370,10,-3340),
	["Skylands"]=Vector3.new(-4752,870,-1310),
	["Prison"]=Vector3.new(4800,20,2340),
	["Colosseum"]=Vector3.new(-579,74,-1621),
	["Magma Village"]=Vector3.new(-4258,24,1468),
	["Underwater City"]=Vector3.new(61437,5700,-4792),
	["Fountain City"]=Vector3.new(-1183,30,-4039),
	["Kingdom of Rose"]=Vector3.new(-238,249,5540),
	["Green Zone"]=Vector3.new(4312,67,540),
	["Graveyard"]=Vector3.new(5082,12,4019),
	["Snow Mountain"]=Vector3.new(-2697,170,1819),
	["Hot and Cold"]=Vector3.new(-6168,180,-871),
	["Cursed Ship"]=Vector3.new(-10163,50,-2778),
	["Ice Castle"]=Vector3.new(-6023,245,2027),
	["Forgotten Island"]=Vector3.new(-10174,13,897),
	["Port Town"]=Vector3.new(-2756,24,22200),
	["Hydra Island"]=Vector3.new(4486,97,21400),
	["Great Tree"]=Vector3.new(1049,344,21900),
	["Floating Turtle"]=Vector3.new(-10340,140,22190),
	["Castle on the Sea"]=Vector3.new(6700,68,22240),
	["Haunted Castle"]=Vector3.new(-13992,133,20010),
	["Sea of Treats"]=Vector3.new(8980,91,21780),
	["Tiki Outpost"]=Vector3.new(-8090,142,22100),
	["Submerged Island"]=Vector3.new(-7000,0,22250),
}

local function tpTo(pos)
	if BF.Root then BF.Root.CFrame=CFrame.new(pos+Vector3.new(0,5,0)) end
end

local KnownCodes={"SUB2GAMERROBOT_EXP1","SUB2GAMERROBOT_EXP2","TY_FOR_1BILLION","RESET_DEVSTATS","3BVISITS","FUDD10","FUDD10_V2","BIGNEWS","Sub2OfficialNoobie","Sub2Fer999","Sub2Daigrock","JCWK","Enyu_is_Pro","Axiore","DEVSCOOKING","Bluxxy"}

local FovCircle=nil
local function drawFov(enable,radius)
	if FovCircle then FovCircle:Remove() FovCircle=nil end
	if enable then
		FovCircle=Drawing.new("Circle")
		FovCircle.Visible=true
		FovCircle.Color=Color3.fromRGB(255,255,255)
		FovCircle.Thickness=1.2
		FovCircle.Filled=false
		FovCircle.Radius=radius or 120
		FovCircle.Transparency=0.7
		RunService.RenderStepped:Connect(function()
			if FovCircle then
				FovCircle.Position=Vector2.new(Camera.ViewportSize.X/2,Camera.ViewportSize.Y/2)
			end
		end)
	end
end

local SilentAimActive=false
local OriginalMeta=nil
local function setSilentAim(on,fov)
	SilentAimActive=on
	if on then
		local mt=getrawmetatable(game)
		OriginalMeta=mt
		local old=mt.__index
		setreadonly(mt,false)
		mt.__index=function(self,k)
			if SilentAimActive and k=="Hit" and self==Mouse then
				local vp=Camera.ViewportSize
				local center=Vector2.new(vp.X/2,vp.Y/2)
				local bestTarget,bestDist=nil,fov or 120
				for _,p in ipairs(Players:GetPlayers()) do
					if p~=LP and p.Character then
						local hrp=p.Character:FindFirstChild("HumanoidRootPart")
						local hum=p.Character:FindFirstChildOfClass("Humanoid")
						if hrp and hum and hum.Health>0 then
							local screenPos,onScreen=Camera:WorldToViewportPoint(hrp.Position)
							if onScreen then
								local sp2=Vector2.new(screenPos.X,screenPos.Y)
								local dist=(sp2-center).Magnitude
								if dist<bestDist then bestDist=dist bestTarget=hrp end
							end
						end
					end
				end
				if bestTarget then
					return CFrame.new(bestTarget.Position)
				end
				return old(self,k)
			end
			return old(self,k)
		end
		setreadonly(mt,true)
	else
		if OriginalMeta then
			local mt=getrawmetatable(game)
			setreadonly(mt,false)
			mt.__index=OriginalMeta.__index
			setreadonly(mt,true)
		end
	end
end

local ESPObjects={}
local function clearESP()
	for _,o in pairs(ESPObjects) do
		if typeof(o)=="table" then for _,v in pairs(o) do if v.Remove then v:Remove() elseif v.Destroy then v:Destroy() end end
		elseif o.Remove then o:Remove()
		elseif o.Destroy then o:Destroy() end
	end
	ESPObjects={}
end

local function espTick()
	clearESP()
	local function makeLabel(adornee,text,color)
		local bb=Instance.new("BillboardGui")
		bb.AlwaysOnTop=true
		bb.Size=UDim2.new(0,120,0,50)
		bb.StudsOffset=Vector3.new(0,2.5,0)
		bb.Adornee=adornee
		bb.Parent=Workspace
		local lbl=Instance.new("TextLabel",bb)
		lbl.Size=UDim2.new(1,0,0.5,0)
		lbl.BackgroundTransparency=1
		lbl.Text=text
		lbl.TextColor3=color or Color3.fromRGB(255,255,255)
		lbl.Font=Enum.Font.GothamBold
		lbl.TextSize=10
		lbl.TextStrokeTransparency=0
		lbl.TextStrokeColor3=Color3.fromRGB(0,0,0)
		table.insert(ESPObjects,bb)
		return bb
	end

	if State.Toggles.esp_players then
		for _,p in ipairs(Players:GetPlayers()) do
			if p~=LP and p.Character then
				local hrp=p.Character:FindFirstChild("HumanoidRootPart")
				local hum=p.Character:FindFirstChildOfClass("Humanoid")
				if hrp and hum then
					local dist=BF.Root and math.floor((BF.Root.Position-hrp.Position).Magnitude) or 0
					local maxDist=State.Sliders.esp_maxdist or 2000
					if dist<=maxDist then
						local hp=math.floor(hum.Health)
						local info={}
						table.insert(info,p.Name)
						if State.Toggles.esp_health then table.insert(info,"HP: "..hp) end
						if State.Toggles.esp_distance then table.insert(info,dist.."st") end
						makeLabel(hrp,table.concat(info," | "),Color3.fromRGB(255,80,80))
						if State.Toggles.esp_chams then
							local hl=Instance.new("SelectionBox",Workspace)
							hl.Color3=Color3.fromRGB(255,60,60)
							hl.LineThickness=0.04
							hl.SurfaceTransparency=0.65
							hl.SurfaceColor3=Color3.fromRGB(255,60,60)
							hl.Adornee=p.Character
							table.insert(ESPObjects,hl)
						end
					end
				end
			end
		end
	end

	if State.Toggles.esp_fruits then
		for _,v in ipairs(Workspace:GetDescendants()) do
			if v:IsA("Model") and v:FindFirstChild("Union") and v.Name:find("Fruit",1,true) then
				local root=v:FindFirstChild("Handle") or v:FindFirstChild("Union")
				if root then makeLabel(root,v.Name,Color3.fromRGB(255,220,50)) end
			end
		end
	end

	if State.Toggles.esp_boss then
		for _,m in ipairs(Workspace:GetDescendants()) do
			if m:IsA("Model") then
				for _,bn in ipairs(BossNames) do
					if m.Name:find(bn,1,true) then
						local hrp=m:FindFirstChild("HumanoidRootPart")
						local hum=m:FindFirstChildOfClass("Humanoid")
						if hrp and hum then
							makeLabel(hrp,"👹 "..m.Name.." ["..math.floor(hum.Health).."]",Color3.fromRGB(255,120,30))
						end
					end
				end
			end
		end
	end
end

local function setupJesus(on)
	if on then
		startLoop("jesus",function()
			if not BF.Root then return end
			local rayParams=RaycastParams.new()
			rayParams.FilterDescendantsInstances={BF.Char}
			rayParams.FilterType=Enum.RaycastFilterType.Exclude
			local result=Workspace:Raycast(BF.Root.Position,Vector3.new(0,-5,0),rayParams)
			if result and result.Material==Enum.Material.Water then
				BF.Root.CFrame=CFrame.new(BF.Root.Position.X,result.Position.Y+2.8,BF.Root.Position.Z)*CFrame.Angles(0,BF.Root.CFrame:ToEulerAnglesXYZ())
			end
		end,0.05)
	else stopLoop("jesus") end
end

local function setupNoStun(on)
	if on then
		startLoop("noStun",function()
			if BF.Char then
				local stun=BF.Char:FindFirstChild("Stunned") or BF.Char:FindFirstChild("Stun")
				local busy=BF.Char:FindFirstChild("IsBusy") or BF.Char:FindFirstChild("Busy")
				if stun and stun:IsA("BoolValue") then stun.Value=false end
				if busy and busy:IsA("BoolValue") then busy.Value=false end
			end
		end,0.05)
	else stopLoop("noStun") end
end

local function setupInfEnergy(on)
	if on then
		startLoop("infEnergy",function()
			if BF.Char then
				local energy=BF.Char:FindFirstChild("Energy") or BF.Char:FindFirstChild("Ki")
				if energy and energy:IsA("NumberValue") then energy.Value=energy.MaxValue or 10000 end
				local rem=findRemote("energy")
				if rem and rem:IsA("RemoteEvent") then rem:FireServer() end
			end
		end,0.5)
	else stopLoop("infEnergy") end
end

local function setupMeleeAura(on)
	if on then
		startLoop("meleeAura",function()
			if not BF.Root then return end
			local radius=State.Sliders.aura_radius or 20
			for _,m in ipairs(Workspace:GetDescendants()) do
				if m:IsA("Model") and m~=BF.Char then
					local hrp=m:FindFirstChild("HumanoidRootPart")
					local hum=m:FindFirstChildOfClass("Humanoid")
					if hrp and hum and hum.Health>0 then
						if (BF.Root.Position-hrp.Position).Magnitude<=radius then
							local rem=findRemote("action") or findRemote("Z_Remote")
							if rem and rem:IsA("RemoteEvent") then
								rem:FireServer("Z",{Position=hrp.Position,Target=m})
							else
								if hum.Health>0 then hum:TakeDamage(1) end
							end
						end
					end
				end
			end
		end,0.1)
	else stopLoop("meleeAura") end
end

local function autoFarmTick()
	if not getChar() then return end
	local range=State.Sliders.farm_range or 300
	local enemy=getNearestEnemy(range)
	if not enemy then return end
	local hrp=enemy:FindFirstChild("HumanoidRootPart")
	if not hrp then return end
	if BF.Root then
		local height=State.Sliders.farm_height or 4
		BF.Root.CFrame=CFrame.new(hrp.Position+Vector3.new(0,height,0))
	end
	attackTarget(enemy)
end

local function bossFarmTick()
	if not getChar() then return end
	local target=State.Drops.boss_target or "Any"
	local boss=findBoss(target~="Any" and target or nil)
	if not boss then return end
	local hrp=boss:FindFirstChild("HumanoidRootPart")
	if not hrp then return end
	if BF.Root then
		BF.Root.CFrame=CFrame.new(hrp.Position+Vector3.new(0,6,0))
	end
	attackTarget(boss)
end

local function masteryTick()
	if not getChar() then return end
	local enemy=getNearestEnemy(State.Sliders.farm_range or 300)
	if not enemy then return end
	local hrp=enemy:FindFirstChild("HumanoidRootPart")
	if not hrp then return end
	if BF.Root then BF.Root.CFrame=CFrame.new(hrp.Position+Vector3.new(0,4,0)) end
	attackTarget(enemy)
end

local function seaBeastTick()
	if not getChar() then return end
	for _,m in ipairs(Workspace:GetDescendants()) do
		if m:IsA("Model") and (m.Name:find("Sea Beast",1,true) or m.Name:find("Terrorshark",1,true) or m.Name:find("Leviathan",1,true)) then
			local hum=m:FindFirstChildOfClass("Humanoid")
			local hrp=m:FindFirstChild("HumanoidRootPart")
			if hum and hum.Health>0 and hrp then
				local height=State.Sliders.sb_hover or 15
				if BF.Root then BF.Root.CFrame=CFrame.new(hrp.Position+Vector3.new(0,height,0)) end
				attackTarget(m)
				return
			end
		end
	end
end

local function chestTick()
	if not getChar() then return end
	for _,v in ipairs(Workspace:GetDescendants()) do
		if v:IsA("Model") and (v.Name:find("Chest",1,true) or v.Name:find("Treasure",1,true)) then
			local pp=v:FindFirstChildOfClass("ProximityPrompt")
			local hrp=v:FindFirstChild("HumanoidRootPart") or v:FindFirstChild("Handle") or v.PrimaryPart
			if hrp and BF.Root then
				BF.Root.CFrame=CFrame.new(hrp.Position+Vector3.new(0,3,0))
				task.wait(0.3)
				if pp then fireproximityprompt(pp) end
			end
		end
	end
end

local function fishTick()
	local rem=findRemote("fish") or findRemote("cast") or findRemote("Fish")
	if rem and rem:IsA("RemoteEvent") then
		rem:FireServer("Cast")
		task.wait(State.Sliders.fish_reelDelay and State.Sliders.fish_reelDelay/1000 or 0.8)
		rem:FireServer("Reel")
		if State.Toggles.fish_mini then
			task.wait(0.2)
			rem:FireServer("Mini",{Answer=1})
		end
	end
end

local function fruitSniperTick()
	if not getChar() then return end
	local targetFruit=State.Drops.sniper_fruit or "Any"
	local best,bestDist=nil,math.huge
	for _,v in ipairs(Workspace:GetDescendants()) do
		if v:IsA("Model") and v.Name:find("Fruit",1,true) then
			if targetFruit=="Any" or v.Name:find(targetFruit,1,true) then
				local handle=v:FindFirstChild("Handle") or v.PrimaryPart
				if handle and BF.Root then
					local d=(BF.Root.Position-handle.Position).Magnitude
					if d<bestDist then bestDist=d best=v end
				end
			end
		end
	end
	if best then
		local handle=best:FindFirstChild("Handle") or best.PrimaryPart
		if handle then
			tpTo(handle.Position)
			task.wait(0.2)
			local pp=best:FindFirstChildOfClass("ProximityPrompt")
			if pp then fireproximityprompt(pp) end
			local rem=findRemote("fruit") or findRemote("Fruit")
			if rem and rem:IsA("RemoteEvent") then rem:FireServer("Collect",best) end
			State.FruitCount=(State.FruitCount or 0)+1
			notify("🍎 Fruit Sniped",best.Name.." collected!")
			if State.Toggles.sniper_serverHop then
				local newBest=nil
				task.delay(30,function()
					if State.Toggles.sniper_on then
						local ok2,servers=pcall(function()
							return HttpService:GetAsync("https://games.roblox.com/v1/games/"..game.PlaceId.."/servers/Public?limit=100")
						end)
						if ok2 and servers then
							local data=HttpService:JSONDecode(servers)
							if data and data.data then
								for _,s in ipairs(data.data) do
									if s.id~=game.JobId and s.playing<s.maxPlayers then
										TeleportService:TeleportToPlaceInstance(game.PlaceId,s.id,LP)
										return
									end
								end
							end
						end
					end
				end)
			end
		end
	end
end

local function raidTick()
	local rem=findRemote("startRaid") or findRemote("raid")
	if rem and rem:IsA("RemoteEvent") then
		local chip=State.Drops.raid_chip or "Rengoku"
		rem:FireServer(chip)
		task.wait(2)
		if State.Toggles.raid_killPlayers then
			for _,p in ipairs(Players:GetPlayers()) do
				if p~=LP and p.Character then
					local hrp=p.Character:FindFirstChild("HumanoidRootPart")
					if hrp and BF.Root and (BF.Root.Position-hrp.Position).Magnitude<100 then
						attackTarget(p.Character)
					end
				end
			end
		end
	end
end

local function boatSpeedTick()
	local chr=BF.Char
	if not chr then return end
	for _,v in ipairs(Workspace:GetDescendants()) do
		if v:IsA("Model") and (v.Name:find("Boat",1,true) or v.Name:find("Ship",1,true)) then
			local body=v:FindFirstChildOfClass("BasePart")
			if body then
				local vel=v:FindFirstChildOfClass("LinearVelocity") or Instance.new("LinearVelocity",body)
				vel.MaxForce=math.huge
				local speed=State.Sliders.boat_speedVal or 100
				vel.VectorVelocity=body.CFrame.LookVector*speed
				if State.Toggles.boat_rockNoclip then
					for _,part in ipairs(v:GetDescendants()) do
						if part:IsA("BasePart") and part.Name:find("Rock",1,true) then
							part.CanCollide=false
						end
					end
				end
			end
		end
	end
end

local function statTick()
	local rem=findRemote("stat") or findRemote("Stat")
	if rem and rem:IsA("RemoteEvent") then
		local prio=State.Drops.stat_prio or "Melee"
		rem:FireServer(prio)
	end
end

local function raceTick()
	local step=State.Drops.race_step or "Door"
	local rem=findRemote("race") or findRemote("Race")
	if not rem then return end
	if step=="Door" then
		rem:FireServer("EnterDoor")
	elseif step=="Trial" then
		rem:FireServer("StartTrial")
	elseif step=="Train" then
		rem:FireServer("Train")
	elseif step=="AncientOne" then
		local ancRem=findRemote("ancient") or findRemote("AncientOne")
		if ancRem and ancRem:IsA("RemoteEvent") then ancRem:FireServer() end
	end
end

local function enhancementTick()
	local colors={
		Color3.fromRGB(0,0,0),Color3.fromRGB(255,0,0),Color3.fromRGB(0,255,0),
		Color3.fromRGB(0,0,255),Color3.fromRGB(255,255,0),Color3.fromRGB(255,0,255),
		Color3.fromRGB(0,255,255),Color3.fromRGB(255,165,0),
	}
	local idx=1
	startLoop("rainbow",function()
		if BF.Char then
			local color=colors[idx]
			idx=idx%#colors+1
			local rem=findRemote("haki") or findRemote("Enhancement")
			if rem and rem:IsA("RemoteEvent") then rem:FireServer(color) end
		end
	end,0.5)
end

local function eliteHunterTick()
	if not getChar() then return end
	for _,m in ipairs(Workspace:GetDescendants()) do
		if m:IsA("Model") and (m.Name:find("Elite",1,true) or m.Name:find("Pirate",1,true)) then
			local hum=m:FindFirstChildOfClass("Humanoid")
			local hrp=m:FindFirstChild("HumanoidRootPart")
			if hum and hum.Health>0 and hrp then
				if BF.Root then BF.Root.CFrame=CFrame.new(hrp.Position+Vector3.new(0,5,0)) end
				attackTarget(m)
				return
			end
		end
	end
end

local function redeemCodes()
	local rem=findRemote("code") or findRemote("redeem")
	if rem then
		for _,code in ipairs(KnownCodes) do
			if rem:IsA("RemoteEvent") then rem:FireServer(code)
			elseif rem:IsA("RemoteFunction") then rem:InvokeServer(code) end
			task.wait(0.5)
		end
	else
		local codeBox=LP.PlayerGui:FindFirstChild("Code",true)
		if codeBox and codeBox:IsA("TextBox") then
			for _,code in ipairs(KnownCodes) do
				codeBox.Text=code
				task.wait(0.3)
				local submitBtn=codeBox.Parent:FindFirstChild("Submit",true) or codeBox.Parent:FindFirstChild("Redeem",true)
				if submitBtn and submitBtn:IsA("TextButton") then
					submitBtn:Activate()
				end
				task.wait(0.5)
			end
		end
	end
	notify("🎁 Codes","All codes attempted!")
end

local function doServerHop()
	local ok2,servers=pcall(function()
		return game:HttpGet("https://games.roblox.com/v1/games/"..game.PlaceId.."/servers/Public?limit=100",true)
	end)
	if ok2 and servers then
		local suc,data=pcall(function() return HttpService:JSONDecode(servers) end)
		if suc and data and data.data then
			for _,s in ipairs(data.data) do
				if s.id~=game.JobId and s.playing<(s.maxPlayers or 20) then
					TeleportService:TeleportToPlaceInstance(game.PlaceId,s.id,LP)
					return
				end
			end
		end
	end
	TeleportService:Teleport(game.PlaceId,LP)
end

local function sendWebhook(title,desc)
	if not State.Toggles.webhook_on or State.Webhook=="" then return end
	local payload=HttpService:JSONEncode({
		username="Krypton Hub",
		avatar_url="https://i.imgur.com/kryptonhub.png",
		embeds={{
			title=title,
			description=desc,
			color=7013621,
			footer={text="Krypton Hub v3 · Blox Fruits Update 30"},
			timestamp=os.date("!%Y-%m-%dT%H:%M:%SZ"),
		}},
	})
	local ok2,_=pcall(function()
		local req=(syn and syn.request) or (http and http.request) or request
		if req then
			req({Url=State.Webhook,Method="POST",Headers={["Content-Type"]="application/json"},Body=payload})
		else
			game:HttpPost(State.Webhook,payload,false,"application/json")
		end
	end)
end

local function saveConfig()
	local cfg={}
	for k,v in pairs(State.Toggles) do cfg["tog_"..k]=v end
	for k,v in pairs(State.Drops) do cfg["drp_"..k]=v end
	for k,v in pairs(State.Sliders) do cfg["sl_"..k]=v end
	cfg.webhook=State.Webhook
	local json=HttpService:JSONEncode(cfg)
	if writefile then writefile("KryptonHub_v3.json",json) notify("💾 Config","Saved!") end
end

local function loadConfig()
	if isfile and isfile("KryptonHub_v3.json") then
		local ok2,data=pcall(function() return HttpService:JSONDecode(readfile("KryptonHub_v3.json")) end)
		if ok2 and data then
			for k,v in pairs(data) do
				if k:sub(1,4)=="tog_" then State.Toggles[k:sub(5)]=v
				elseif k:sub(1,4)=="drp_" then State.Drops[k:sub(5)]=v
				elseif k:sub(1,3)=="sl_" then State.Sliders[k:sub(4)]=v
				elseif k=="webhook" then State.Webhook=v end
			end
			notify("📂 Config","Loaded!")
		end
	end
end

local killCount=0
RunService.Heartbeat:Connect(function()
	if State.Toggles.farm_haki then
		local rem=findRemote("haki") or findRemote("Buso") or findRemote("Enhancement")
		if rem and rem:IsA("RemoteEvent") then rem:FireServer(true) end
	end
	if State.Toggles.stat_on then statTick() end
end)

local function buildFarmPage()
	local page=Pages.farm
	makeHeader(page,"⚔ Main Farm","Auto kill nearest mob · melee aura · haki")
	makeTiles(page,{
		{id="KillCount",label="Kills",val="0",color=T.Accent},
		{id="LevelStat",label="Level",val="—",color=T.Green},
		{id="ActiveCount",label="Active",val="0",color=T.Gold},
		{id="SeaStat",label="Sea",val="1",color=T.P2},
	})
	makeSep(page,"Auto Farm")
	local c1=makeCard(page)
	makeToggleRow(c1,"farm_on","Auto Farm","Kill nearest mob in a loop",false,function(on)
		if on then startLoop("autoFarm",autoFarmTick,0.1) else stopLoop("autoFarm") end
	end)
	makeToggleRow(c1,"farm_haki","Auto Buso Haki","Activate Busoshoku continuously",false)
	makeToggleRow(c1,"farm_obs","Auto Observation","Ken Haki dodge activation",false)
	makeToggleRow(c1,"farm_noStun","No Stun / No Busy","Remove stun & busy states",false,setupNoStun)
	makeToggleRow(c1,"farm_aura","Melee Aura","Kill-aura within radius",false,setupMeleeAura)
	makeSlider(c1,"farm_range","Target Range",10,1000,300,"st")
	makeSlider(c1,"farm_height","Hover Height",0,20,4,"st")
	makeSlider(c1,"aura_radius","Aura Radius",5,100,20,"st")
	makeDropdown(c1,"farm_mob","Mob Filter",{"Any","Marine","Pirate","Dragon","Robot","Zombie","Fish Crew","Cursed Pirate","Factory Staff","Skeletons","Mink","Zombie Pirate"},"Any")
	makeDropdown(c1,"farm_sea","Sea Filter",{"Any","Sea 1","Sea 2","Sea 3"},"Any")
	makeSep(page,"Auto Stats")
	local c2=makeCard(page)
	makeToggleRow(c2,"stat_on","Auto Allocate Stats","Fire Stat remote on level-up",false,function(on)
		if on then startLoop("statAlloc",statTick,2) else stopLoop("statAlloc") end
	end)
	makeDropdown(c2,"stat_prio","Priority Stat",{"Melee","Defense","Sword","Gun","Fruit"},"Melee")
end

local function buildMasteryPage()
	local page=Pages.mastery
	makeHeader(page,"📈 Mastery","Weapon & fruit mastery · weapon switch on low HP")
	makeSep(page,"Mastery Farm")
	local c1=makeCard(page)
	makeToggleRow(c1,"mastery_on","Auto Mastery Farm","Attack mobs, switch weapon on low HP",false,function(on)
		if on then startLoop("mastery",masteryTick,0.1) else stopLoop("mastery") end
	end)
	makeDropdown(c1,"mastery_prio","Priority",{"Fruit","Sword","Gun","Melee"},"Fruit")
	makeSlider(c1,"mastery_hp","Switch HP%",5,90,30,"%")
	makeSep(page,"Style Farm")
	local c2=makeCard(page)
	makeToggleRow(c2,"style_farm","Fighting Style Farm","Attack dummies with current style",false,function(on)
		if on then startLoop("styleFarm",function()
			local dummy=Workspace:FindFirstChild("Dummy",true) or Workspace:FindFirstChild("Target",true)
			if dummy and BF.Root then
				BF.Root.CFrame=CFrame.new(dummy.Position+Vector3.new(0,3,0))
				attackTarget(dummy.Parent or dummy)
			end
		end,0.1) else stopLoop("styleFarm") end
	end)
	makeToggleRow(c2,"melee_prog","Auto Melee Progression","Max Combat mastery cap",false)
end

local function buildQuestsPage()
	local page=Pages.quests
	makeHeader(page,"📜 Quests","Sword quests · rainbow haki · death king · gacha")
	makeSep(page,"Sword Quests")
	local c1=makeCard(page)
	makeToggleRow(c1,"sword_on","Auto Sword Quest","Complete quest chain for target sword",false)
	makeDropdown(c1,"sword_quest","Target Sword",{"Saber","Bartilo","CDK","Soul Guitar","Dark Dagger","Hallow Scythe","Bone Farm"},"Saber")
	makeSep(page,"Special Quests")
	local c2=makeCard(page)
	makeToggleRow(c2,"quest_musketeer","Auto Musketeer Hat","Complete Musketeer quest chain",false)
	makeToggleRow(c2,"quest_swanGlass","Auto Swan Glasses","Kill Swan boss for glasses drop",false)
	makeToggleRow(c2,"quest_rainbow","Auto Rainbow Haki","Enhancement color cycle",false,function(on)
		if on then enhancementTick() else stopLoop("rainbow") end
	end)
	makeToggleRow(c2,"quest_citizen","Auto Citizen Quest","NPC citizen quest loop",false)
	makeSep(page,"Gacha / Luck")
	local c3=makeCard(page)
	makeToggleRow(c3,"quest_deathKing","Auto Death King Roll","Fire DeathKing remote repeatedly",false,function(on)
		if on then startLoop("deathKing",function()
			local rem=findRemote("deathking") or findRemote("DeathKing")
			if rem and rem:IsA("RemoteEvent") then rem:FireServer() end
		end,1) else stopLoop("deathKing") end
	end)
	makeToggleRow(c3,"quest_tryLuck","Auto Try Luck","NPC gacha try-luck loop",false,function(on)
		if on then startLoop("tryLuck",function()
			local rem=findRemote("luck") or findRemote("TryLuck")
			if rem and rem:IsA("RemoteEvent") then rem:FireServer() end
		end,1) else stopLoop("tryLuck") end
	end)
	makeToggleRow(c3,"quest_pray","Auto Pray","Pray at Prayer Warrior NPC",false,function(on)
		if on then startLoop("pray",function()
			local rem=findRemote("pray") or findRemote("Pray")
			if rem and rem:IsA("RemoteEvent") then rem:FireServer() end
		end,2) else stopLoop("pray") end
	end)
	makeSep(page,"Sea Progression")
	local c4=makeCard(page)
	makeToggleRow(c4,"prog_sea2","Auto Sea 2 Unlock","Talk to Military Detective (Lv 700+)",false,function(on)
		if on then startLoop("sea2",function()
			local npc=Workspace:FindFirstChild("Military Detective",true)
			if npc and BF.Root then
				BF.Root.CFrame=CFrame.new(npc.Position+Vector3.new(0,3,0))
				local pp=npc:FindFirstChildOfClass("ProximityPrompt")
				if pp then task.wait(0.2) fireproximityprompt(pp) end
			end
		end,2) else stopLoop("sea2") end
	end)
	makeToggleRow(c4,"prog_sea3","Auto Sea 3 Unlock","Mysterious Scientist (Lv 1500+)",false,function(on)
		if on then startLoop("sea3",function()
			local npc=Workspace:FindFirstChild("Mysterious Scientist",true) or Workspace:FindFirstChild("Scientist",true)
			if npc and BF.Root then
				BF.Root.CFrame=CFrame.new(npc.Position+Vector3.new(0,3,0))
				local pp=npc:FindFirstChildOfClass("ProximityPrompt")
				if pp then task.wait(0.2) fireproximityprompt(pp) end
			end
		end,2) else stopLoop("sea3") end
	end)
end

local function buildRaidsPage()
	local page=Pages.raids
	makeHeader(page,"⚡ Raids","Standard chip raids · Law · Factory · Cake · Dough")
	makeSep(page,"Standard Raids")
	local c1=makeCard(page)
	makeToggleRow(c1,"raid_on","Auto Start Raid","Fire StartRaid remote with selected chip",false,function(on)
		if on then startLoop("raid",raidTick,3) else stopLoop("raid") end
	end)
	makeToggleRow(c1,"raid_killPlayers","Kill Raid Players","Attack other players in raid",false)
	makeDropdown(c1,"raid_chip","Raid Chip",{"Rengoku","Cursed Dual Katana","Soul Guitar","Dark Dagger","Hallow Scythe","Bladesmith","Bone Breaker","Flame","Ice","Light","Shocker","Sorcerer"},"Rengoku")
	makeSlider(c1,"raid_stopFrags","Stop At Fragments",0,50000,0,"")
	makeButton(c1,"🛒 Auto Buy Chip",T.Accent,function()
		local rem=findRemote("chip") or findRemote("BuyChip")
		if rem and rem:IsA("RemoteEvent") then rem:FireServer(State.Drops.raid_chip) end
		notify("🛒 Raid","Buying chip: "..(State.Drops.raid_chip or ""))
	end)
	makeSep(page,"Special Raids")
	local c2=makeCard(page)
	makeToggleRow(c2,"raid_law","Auto Law Raid","Law room + teleport loop",false,function(on)
		if on then startLoop("raidLaw",function()
			local rem=findRemote("law") or findRemote("LawRaid")
			if rem and rem:IsA("RemoteEvent") then rem:FireServer() end
		end,5) else stopLoop("raidLaw") end
	end)
	makeToggleRow(c2,"raid_factory","Auto Factory Raid","Sea 2 Factory Core every 1h30m",false)
	makeToggleRow(c2,"raid_castle","Auto Pirate Castle","Sea 3 castle raid variant",false)
	makeToggleRow(c2,"raid_greybeard","Auto Greybeard","Marine Fortress every 6h",false)
	makeToggleRow(c2,"raid_cursed","Auto Cursed Captain","Cursed Ship every 1h12m",false)
end

local function buildBossesPage()
	local page=Pages.bosses
	makeHeader(page,"👹 Boss Farm","All 38 bosses · dungeon · elite hunter")
	makeSep(page,"Boss Farm")
	local c1=makeCard(page)
	makeToggleRow(c1,"boss_on","Auto Boss Farm","TP → boss → attack → repeat",false,function(on)
		if on then startLoop("bossFarm",bossFarmTick,0.5) else stopLoop("bossFarm") end
	end)
	makeDropdown(c1,"boss_target","Target Boss",{"Any","Gorilla King","Bobby","Yeti","The Saw","Vice Admiral","Greybeard","Warden","Chief Warden","Swan","Magma Admiral","Fishman Lord","Wysper","Thunder God","Cyborg","Saber Expert","Diamond","Jeremy","Don Swan","Fajita","Smoke Admiral","Awakened Ice Admiral","Tide Keeper","Darkbeard","Stone","Island Empress","Kilo Admiral","Captain Elephant","Beautiful Pirate","Longma","Soul Reaper","Cake Queen","Cake Prince","Dough King","Tyrant","rip_indra","Leviathan","Red Commander","Rip Commander"},"Any")
	makeSep(page,"Specific Setups")
	local c2=makeCard(page)
	makeToggleRow(c2,"boss_darkbeard","Darkbeard Auto","Fist of Darkness · Sea 2 Dark Arena",false,function(on)
		if on then startLoop("bDarkbeard",function()
			tpTo(Vector3.new(-8768,22,-6066))
			local boss=findBoss("Darkbeard")
			if boss then
				attackTarget(boss)
				local rem=findRemote("FistofDarkness") or findRemote("fist")
				if rem and rem:IsA("RemoteEvent") then rem:FireServer() end
			end
		end,1) else stopLoop("bDarkbeard") end
	end)
	makeToggleRow(c2,"boss_indra","rip_indra Auto","3 Aura Colors + God's Chalice",false,function(on)
		if on then startLoop("bIndra",function()
			tpTo(Vector3.new(-16800,70,580))
			local boss=findBoss("rip_indra")
			if boss then attackTarget(boss) end
		end,0.5) else stopLoop("bIndra") end
	end)
	makeToggleRow(c2,"boss_cake","Cake Prince Auto","500 kills + drip_mama NPC",false,function(on)
		if on then startLoop("bCake",function()
			local boss=findBoss("Cake Prince")
			if boss then attackTarget(boss) end
		end,0.2) else stopLoop("bCake") end
	end)
	makeToggleRow(c2,"boss_dough","Dough King Auto","Sweet Chalice sequence",false,function(on)
		if on then startLoop("bDough",function()
			local boss=findBoss("Dough King")
			if boss then attackTarget(boss) end
		end,0.2) else stopLoop("bDough") end
	end)
	makeToggleRow(c2,"boss_tyrant","Tyrant Auto","4 Tiki torches → altar fight",false,function(on)
		if on then startLoop("bTyrant",function()
			local boss=findBoss("Tyrant")
			if boss then attackTarget(boss) else tpTo(Vector3.new(8947,47,21580)) end
		end,0.5) else stopLoop("bTyrant") end
	end)
	makeSep(page,"Dungeon & Elite")
	local c3=makeCard(page)
	makeToggleRow(c3,"boss_dungeon","Auto Advanced Dungeon","Enter → fight floors → pick cards",false,function(on)
		if on then startLoop("dungeon",function()
			local rem=findRemote("dungeon") or findRemote("Dungeon")
			if rem and rem:IsA("RemoteEvent") then rem:FireServer(State.Drops.boss_dungeon_diff or "Default") end
			local enemy=getNearestEnemy(500)
			if enemy then attackTarget(enemy) end
		end,0.5) else stopLoop("dungeon") end
	end)
	makeDropdown(c3,"boss_dungeon_diff","Difficulty",{"Easiest","Default","Hardest"},"Default")
	makeToggleRow(c3,"boss_elite","Auto Elite Hunter","Hunt elite pirates for bounty + fragments",false,function(on)
		if on then startLoop("eliteHunter",eliteHunterTick,0.5) else stopLoop("eliteHunter") end
	end)
end

local function buildEventsPage()
	local page=Pages.events
	makeHeader(page,"🌊 Sea Events","Mirage · Kitsune · Leviathan · Sea Beast · Halloween")
	makeSep(page,"World Events")
	local c1=makeCard(page)
	makeToggleRow(c1,"event_mirage","Mirage Island","TP when island spawns (Sea 3)",false,function(on)
		if on then startLoop("mirage",function()
			local mirage=Workspace:FindFirstChild("Mirage Island",true) or Workspace:FindFirstChild("Mirage",true)
			if mirage then
				local pos=mirage.PrimaryPart and mirage:GetPivot().Position or mirage.Position
				tpTo(pos)
			end
		end,2) else stopLoop("mirage") end
	end)
	makeToggleRow(c1,"event_kitsune","Kitsune Island","Auto-detect & teleport · collect Azure Amber",false,function(on)
		if on then startLoop("kitsune",function()
			local isle=Workspace:FindFirstChild("Kitsune",true)
			if isle then
				local pos=isle.PrimaryPart and isle:GetPivot().Position or (isle:IsA("Model") and isle.PrimaryPart and isle.PrimaryPart.Position)
				if pos and BF.Root then tpTo(pos) end
			end
		end,2) else stopLoop("kitsune") end
	end)
	makeToggleRow(c1,"event_levi","Leviathan","Frozen Dimension boss fight",false,function(on)
		if on then startLoop("leviEvent",function()
			local boss=findBoss("Leviathan")
			if boss then
				local hrp=boss:FindFirstChild("HumanoidRootPart")
				if hrp and BF.Root then BF.Root.CFrame=CFrame.new(hrp.Position+Vector3.new(0,15,0)) end
				attackTarget(boss)
			end
		end,0.3) else stopLoop("leviEvent") end
	end)
	makeToggleRow(c1,"event_terror","Terrorshark","Monster Magnet + auto fight",false,function(on)
		if on then startLoop("terror",function()
			local boss=findBoss("Terrorshark")
			if boss then
				local hrp=boss:FindFirstChild("HumanoidRootPart")
				if hrp and BF.Root then BF.Root.CFrame=CFrame.new(hrp.Position+Vector3.new(0,10,0)) end
				attackTarget(boss)
			end
		end,0.3) else stopLoop("terror") end
	end)
	makeToggleRow(c1,"event_seabeast","Auto Sea Beast","Hover above & attack sea beasts",false,function(on)
		if on then startLoop("seaBeast",seaBeastTick,0.3) else stopLoop("seaBeast") end
	end)
	makeToggleRow(c1,"event_prehistoric","Prehistoric Island","Auto tasks on Prehistoric event",false)
	makeToggleRow(c1,"event_trickTreat","Trick or Treat","Halloween door loop (Sea 1)",false,function(on)
		if on then startLoop("trickTreat",function()
			local door=Workspace:FindFirstChild("HalloweenDoor",true) or Workspace:FindFirstChild("Trick",true)
			if door and BF.Root then
				tpTo(door.Position)
				local pp=door:FindFirstChildOfClass("ProximityPrompt")
				if pp then task.wait(0.2) fireproximityprompt(pp) end
			end
		end,1) else stopLoop("trickTreat") end
	end)
	makeToggleRow(c1,"event_gacha","Spooky Gacha","Zioles NPC auto-interact",false,function(on)
		if on then startLoop("spookyGacha",function()
			local npc=Workspace:FindFirstChild("Zioles",true)
			if npc and BF.Root then
				tpTo(npc.Position)
				local pp=npc:FindFirstChildOfClass("ProximityPrompt")
				if pp then task.wait(0.2) fireproximityprompt(pp) end
			end
		end,1.5) else stopLoop("spookyGacha") end
	end)
	makeToggleRow(c1,"event_rocks","Destroy Nearby Rocks","Remove sea rocks for farming",false,function(on)
		if on then startLoop("rocks",function()
			for _,v in ipairs(Workspace:GetDescendants()) do
				if v:IsA("BasePart") and (v.Name:find("Rock",1,true) or v.Name:find("Boulder",1,true)) then
					if BF.Root and (BF.Root.Position-v.Position).Magnitude<200 then
						v.CanCollide=false
						v.Transparency=1
					end
				end
			end
		end,1) else stopLoop("rocks") end
	end)
	makeSep(page,"Sea Beast Config")
	local c2=makeCard(page)
	makeSlider(c2,"sb_hover","Hover Height",5,50,15,"st")
	makeSlider(c2,"sb_range","Search Range",50,2000,500,"st")
	makeToggleRow(c2,"sb_dodge","Dodge Beast Attacks","Auto dodge during sea beast fight",false)
end

local function buildRacePage()
	local page=Pages.race
	makeHeader(page,"🏁 Race / V4","Auto Race upgrade V2→V3→V4 · door/trial/ancient one")
	makeSep(page,"Race V4 Auto")
	local c1=makeCard(page)
	makeToggleRow(c1,"race_on","Auto Race V4","Full flow: Door→Trial→Train→AncientOne",false,function(on)
		if on then startLoop("race",raceTick,2) else stopLoop("race") end
	end)
	makeDropdown(c1,"race_step","Current Step",{"Door","Trial","Train","AncientOne"},"Door")
	makeDropdown(c1,"race_type","Race Type",{"Human","Rabbit","Angel","Shark","Cyborg","Ghoul","Draco"},"Human")
	makeSep(page,"Race V2/V3")
	local c2=makeCard(page)
	makeToggleRow(c2,"race_v2","Auto Race V2+V3 Only","Spin + confirm, skip trial",false)
	makeButton(c2,"🌀 Teleport to Temple",T.Accent,function()
		tpTo(Vector3.new(-10340,140,22190))
		notify("🌀 TP","→ Floating Turtle")
	end)
	makeButton(c2,"🔮 Buy Ancient One Quest",T.AccentDim,function()
		local rem=findRemote("ancient") or findRemote("AncientOne")
		if rem and rem:IsA("RemoteEvent") then rem:FireServer("Buy") end
		notify("🔮 Race","Buying Ancient One quest")
	end)
end

local function buildSniperPage()
	local page=Pages.sniper
	makeHeader(page,"🍎 Fruit Sniper","Auto-collect & store spawned fruits · server hop")
	makeSep(page,"Fruit Sniper")
	local c1=makeCard(page)
	makeToggleRow(c1,"sniper_on","Auto Sniper","TP to & collect spawned fruits",false,function(on)
		if on then startLoop("fruitSniper",fruitSniperTick,1) else stopLoop("fruitSniper") end
	end)
	makeToggleRow(c1,"sniper_store","Auto Store","Store collected fruit immediately",false,function(on)
		if on then startLoop("fruitStore",function()
			local rem=findRemote("store") or findRemote("StoreFruit")
			if rem and rem:IsA("RemoteEvent") then rem:FireServer() end
		end,1) else stopLoop("fruitStore") end
	end)
	makeToggleRow(c1,"sniper_serverHop","Server Hop If None","Hop after 30s if target missing",false)
	makeDropdown(c1,"sniper_fruit","Target Fruit",{"Any","Dragon","Leopard","Kitsune","Yeti","Tiger","Spirit","Gas","Venom","Shadow","Dough","T-Rex","Mammoth","Gravity","Quake","Buddha","Love","Creation","Spider","Sound","Phoenix","Portal","Lightning","Pain","Blizzard","Light","Rubber","Ghost","Magma","Flame","Ice","Sand","Dark","Eagle","Diamond","Rocket","Spin","Blade","Control","Bomb","Spike","Spring"},"Any")
	makeSep(page,"Rarity Reference")
	local c2=makeCard(page)
	local rarities={
		{label="Common",color=Color3.fromRGB(180,180,180),fruits="Rocket · Spin · Bomb · Smoke · Spike · Spring · Blade"},
		{label="Uncommon",color=Color3.fromRGB(100,200,255),fruits="Diamond · Light · Rubber · Ghost · Magma · Quake"},
		{label="Rare",color=Color3.fromRGB(255,200,50),fruits="Buddha · Love · Spider · Sound · Phoenix · Portal · Lightning"},
		{label="Legendary",color=Color3.fromRGB(160,80,255),fruits="Gravity · Dough · Shadow · Venom · Spirit · Pain · Blizzard"},
		{label="Mythical",color=Color3.fromRGB(255,60,80),fruits="Dragon · Leopard · Kitsune · Yeti · Tiger · Gas · T-Rex · Mammoth"},
	}
	for _,r in ipairs(rarities) do
		local row2=Instance.new("Frame",c2)
		row2.Size=UDim2.new(1,0,0,42)
		row2.BackgroundTransparency=1
		row2.BorderSizePixel=0
		local dot=Instance.new("Frame",row2)
		dot.Size=UDim2.new(0,8,0,8)
		dot.Position=UDim2.new(0,12,0,8)
		dot.BackgroundColor3=r.color
		dot.BorderSizePixel=0
		Instance.new("UICorner",dot).CornerRadius=UDim.new(0,4)
		local rl=Instance.new("TextLabel",row2)
		rl.Size=UDim2.new(1,-30,0,18)
		rl.Position=UDim2.new(0,26,0,2)
		rl.BackgroundTransparency=1
		rl.Text=r.label
		rl.Font=Enum.Font.GothamBold
		rl.TextSize=11
		rl.TextColor3=r.color
		rl.TextXAlignment=Enum.TextXAlignment.Left
		local rf=Instance.new("TextLabel",row2)
		rf.Size=UDim2.new(1,-26,0,18)
		rf.Position=UDim2.new(0,26,0,20)
		rf.BackgroundTransparency=1
		rf.Text=r.fruits
		rf.Font=Enum.Font.Gotham
		rf.TextSize=9.5
		rf.TextColor3=T.P3
		rf.TextXAlignment=Enum.TextXAlignment.Left
		rf.TextWrapped=true
		local sep2=Instance.new("Frame",row2)
		sep2.Size=UDim2.new(1,-24,0,1)
		sep2.Position=UDim2.new(0,12,1,-1)
		sep2.BackgroundColor3=T.Sep
		sep2.BackgroundTransparency=0.5
		sep2.BorderSizePixel=0
	end
end

local function buildCombatPage()
	local page=Pages.combat
	makeHeader(page,"🎯 Combat","Silent Aim · FOV circle · auto dodge · infinite energy")
	makeSep(page,"Silent Aim")
	local c1=makeCard(page)
	makeToggleRow(c1,"aim_silent","Silent Aim","Mouse metatable hook — getrawmetatable",false,function(on)
		local fov=State.Sliders.aim_fov or 120
		setSilentAim(on,fov)
		if on then notify("🎯 Silent Aim","Enabled — FOV: "..fov.."px") end
	end)
	makeToggleRow(c1,"aim_fovCircle","FOV Circle","Draw aim radius (Drawing API)",false,function(on)
		drawFov(on,State.Sliders.aim_fov)
	end)
	makeSlider(c1,"aim_fov","FOV Radius",20,800,120,"px",function(val)
		if FovCircle then FovCircle.Radius=val end
	end)
	makeDropdown(c1,"aim_part","Aim Part",{"HumanoidRootPart","Head","Torso"},"HumanoidRootPart")
	makeToggleRow(c1,"aim_teamCheck","Team Check","Skip teammates",true)
	makeSep(page,"Misc Combat")
	local c2=makeCard(page)
	makeToggleRow(c2,"cbt_dodge","Auto Dodge","Observation-based dodge spam",false)
	makeToggleRow(c2,"cbt_infDodge","Infinite Dodge","No cooldown on dash",false,function(on)
		if on then startLoop("infDodge",function()
			if BF.Char then
				local dodge=BF.Char:FindFirstChild("Dodge") or BF.Char:FindFirstChild("DodgeCount")
				if dodge and dodge:IsA("NumberValue") then dodge.Value=10 end
			end
		end,0.1) else stopLoop("infDodge") end
	end)
	makeToggleRow(c2,"cbt_infEnergy","Infinite Energy","Energy refill loop",false,setupInfEnergy)
	makeToggleRow(c2,"cbt_infSky","Infinite Sky Jump","No Ki depletion on sky jumps",false,function(on)
		if on then startLoop("infSky",function()
			if BF.Char then
				local sky=BF.Char:FindFirstChild("SkyJump") or BF.Char:FindFirstChild("AirJump")
				if sky and sky:IsA("NumberValue") then sky.Value=10 end
			end
		end,0.1) else stopLoop("infSky") end
	end)
	makeToggleRow(c2,"cbt_hitNotify","Hit Notifications","Toast on damage dealt",false)
	makeToggleRow(c2,"cbt_block","Auto Block","Block when HP below threshold",false,function(on)
		if on then startLoop("autoBlock",function()
			local hum=BF.Hum
			if hum and hum.Health<hum.MaxHealth*(State.Sliders.cbt_blockHP or 40)/100 then
				local rem=findRemote("block") or findRemote("Block")
				if rem and rem:IsA("RemoteEvent") then rem:FireServer(true) end
			end
		end,0.1) else stopLoop("autoBlock") end
	end)
	makeSlider(c2,"cbt_blockHP","Auto Block HP%",5,90,40,"%")
end

local function buildMovementPage()
	local page=Pages.movement
	makeHeader(page,"🏃 Movement","Speed · NoClip · Infinite Jump · Anti-AFK · Jesus")
	makeSep(page,"Speed / Jump")
	local c1=makeCard(page)
	makeToggleRow(c1,"mov_speed","Custom WalkSpeed","Override WalkSpeed value",false,function(on)
		if on then startLoop("speed",function()
			if BF.Hum then BF.Hum.WalkSpeed=State.Sliders.mov_speedVal or 24 end
		end,0.1) else
			stopLoop("speed")
			if BF.Hum then BF.Hum.WalkSpeed=16 end
		end
	end)
	makeSlider(c1,"mov_speedVal","Walk Speed",16,500,24,"")
	makeToggleRow(c1,"mov_jump","Custom JumpPower","Override JumpPower value",false,function(on)
		if on then startLoop("jumpPow",function()
			if BF.Hum then BF.Hum.JumpPower=State.Sliders.mov_jumpVal or 75 end
		end,0.1) else
			stopLoop("jumpPow")
			if BF.Hum then BF.Hum.JumpPower=50 end
		end
	end)
	makeSlider(c1,"mov_jumpVal","Jump Power",50,500,75,"")
	makeSep(page,"Misc Movement")
	local c2=makeCard(page)
	makeToggleRow(c2,"mov_infJump","Infinite Jump","JumpRequest hook",false,function(on)
		if on then
			State.Connections.infJump=UserInputService.JumpRequest:Connect(function()
				if BF.Hum then BF.Hum:ChangeState(Enum.HumanoidStateType.Jumping) end
			end)
		else
			if State.Connections.infJump then State.Connections.infJump:Disconnect() State.Connections.infJump=nil end
		end
	end)
	makeToggleRow(c2,"mov_noclip","NoClip","CanCollide off on character parts",false,function(on)
		if on then startLoop("noclip",function()
			if BF.Char then
				for _,p in ipairs(BF.Char:GetDescendants()) do
					if p:IsA("BasePart") then p.CanCollide=false end
				end
			end
		end,0.05) else stopLoop("noclip") end
	end)
	makeToggleRow(c2,"mov_jesus","Jesus (Water Walk)","Walk on water surface",false,setupJesus)
	makeToggleRow(c2,"mov_antiAFK","Anti-AFK","VirtualUser / LP.Idled block",false,function(on)
		if on then
			State.Connections.antiAFK=LP.Idled:Connect(function() VirtualUser:CaptureController() VirtualUser:ClickButton2(Vector2.new()) end)
		else
			if State.Connections.antiAFK then State.Connections.antiAFK:Disconnect() State.Connections.antiAFK=nil end
		end
	end)
	makeToggleRow(c2,"mov_rejoin","Auto Rejoin on Death","Rejoin if dead >15s while farming",false,function(on)
		if on then startLoop("autoRejoin",function()
			local hum=BF.Hum
			if hum and hum.Health<=0 then
				task.wait(15)
				if BF.Hum and BF.Hum.Health<=0 then TeleportService:Teleport(game.PlaceId,LP) end
			end
		end,2) else stopLoop("autoRejoin") end
	end)
end

local function buildEspPage()
	local page=Pages.esp
	makeHeader(page,"👁 ESP","Player · fruit · chest · boss · NPC · chams · arrows")
	makeSep(page,"Player ESP")
	local c1=makeCard(page)
	makeToggleRow(c1,"esp_players","Player ESP","BillboardGui on all players",false,function(on)
		if on then startLoop("esp",espTick,2) else stopLoop("esp") clearESP() end
	end)
	makeToggleRow(c1,"esp_health","Show HP Bar","Health above head",false)
	makeToggleRow(c1,"esp_distance","Show Distance","Studs from your character",false)
	makeToggleRow(c1,"esp_weapons","Weapon ESP","Show current weapon name",false)
	makeToggleRow(c1,"esp_chams","Chams (Fill)","Through-wall color fill on players",false)
	makeToggleRow(c1,"esp_arrows","Off-Screen Arrows","Arrow at screen edge toward player",false)
	makeToggleRow(c1,"esp_teamOnly","Team Filter","Only show enemies",false)
	makeSep(page,"World ESP")
	local c2=makeCard(page)
	makeToggleRow(c2,"esp_fruits","Fruit ESP","Rarity-colored billboard labels",false)
	makeToggleRow(c2,"esp_chests","Chest ESP","Highlight treasure chests",false)
	makeToggleRow(c2,"esp_boss","Boss ESP","World boss name + HP bar",false)
	makeToggleRow(c2,"esp_npc","NPC ESP","Quest & shop NPCs",false)
	makeToggleRow(c2,"esp_seaMonster","Sea Monster ESP","Sea beasts & sharks at sea",false)
	makeSlider(c2,"esp_maxdist","Max Render Dist",100,10000,2000,"st")
end

local function buildFishingPage()
	local page=Pages.fishing
	makeHeader(page,"🎣 Fishing","Cast → Reel loop · auto minigame · material farm")
	makeSep(page,"Auto Fishing")
	local c1=makeCard(page)
	makeToggleRow(c1,"fish_on","Auto Fish","Cast → Reel loop",false,function(on)
		if on then startLoop("fish",fishTick,2) else stopLoop("fish") end
	end)
	makeToggleRow(c1,"fish_mini","Auto Minigame","Solve fish minigame instantly",false)
	makeSlider(c1,"fish_reelDelay","Reel Delay",100,5000,800,"ms")
	makeDropdown(c1,"fish_rod","Rod Type",{"Any","Rod v1","Rod v2","Pole of Darkness"},"Any")
	makeSep(page,"Material Farm")
	local c2=makeCard(page)
	makeToggleRow(c2,"mat_on","Auto Material Farm","Farm mobs for target material",false,function(on)
		if on then startLoop("matFarm",function()
			local enemy=getNearestEnemy(300)
			if enemy then attackTarget(enemy) end
		end,0.2) else stopLoop("matFarm") end
	end)
	makeDropdown(c2,"mat_target","Target Material",{"Any","Dragon Scale","Fish Tail","Mystic Droplet","Magma Ore","Leather","Scrap Metal","Grimstone","Demonic Wisp","Dragon Egg","Blaze Ember","Moonstone","Fire Feather","Conjured Cocoa","Bones","Leviathan Scale","Leviathan Heart","Shark Tooth","Azure Ember","Azure Amber","Yeti Fur","Nightmare Catcher","Volt Capture","Mini Tusk"},"Any")
end

local function buildStylesPage()
	local page=Pages.styles
	makeHeader(page,"🥊 Fighting Styles","Auto buy & train all 12 styles · Godhuman materials")
	makeSep(page,"Auto Buy Style")
	local c1=makeCard(page)
	makeToggleRow(c1,"style_buy","Auto Buy Fighting Style","Purchase target style from NPC",false,function(on)
		if on then startLoop("styleBuy",function()
			local target=State.Drops.style_buy_target or "Dark Step"
			local styleNPCs={
				["Dark Step"]="Dark Step Teacher",["Electric"]="Electric Teacher",
				["Water Kung Fu"]="Water Kung Fu Teacher",["Dragon Breath"]="Dragon Breath Teacher",
				["Superhuman"]="Superhuman Teacher",["Death Step"]="Death Step Teacher",
				["Sharkman Karate"]="Sharkman Karate Teacher",["Electric Claw"]="Electric Claw Teacher",
				["Dragon Talon"]="Dragon Talon Teacher",["Godhuman"]="Godhuman Teacher",
				["Sanguine Art"]="Sanguine Art Teacher",
			}
			local npcName=styleNPCs[target]
			if npcName then
				local npc=Workspace:FindFirstChild(npcName,true)
				if npc and BF.Root then
					tpTo(npc.Position)
					task.wait(0.3)
					local pp=npc:FindFirstChildOfClass("ProximityPrompt")
					if pp then fireproximityprompt(pp) end
				end
			end
		end,2) else stopLoop("styleBuy") end
	end)
	makeDropdown(c1,"style_buy_target","Target Style",{"Dark Step","Electric","Water Kung Fu","Dragon Breath","Superhuman","Death Step","Sharkman Karate","Electric Claw","Dragon Talon","Godhuman","Sanguine Art"},"Dark Step")
	makeButton(c1,"⚡ Auto Godhuman Materials",T.Gold,function()
		notify("⚡ Godhuman","Starting materials farm")
		startLoop("godhumanMat",function()
			local enemy=getNearestEnemy(500)
			if enemy then attackTarget(enemy) end
		end,0.2)
	end)
	makeSep(page,"Style Locations")
	local c2=makeCard(page)
	local styleInfo={
		"Dark Step → Pirate Village Sea 1 · 150,000 Beli",
		"Electric → Skylands Sea 1 · 500,000 Beli",
		"Water Kung Fu → Underwater City · 750,000 Beli",
		"Dragon Breath → K.Rose Sea 2 · 1,500 Frag",
		"Superhuman → Snow Mountain Sea 2 · 3,000,000 Beli",
		"Death Step → Ice Castle · 2.5M + 5,000 Frag",
		"Sharkman Karate → Forgotten Island · 2.5M + 5,000 Frag",
		"Electric Claw → Float.Turtle · 3M + 5,000 Frag",
		"Dragon Talon → Hydra · 3M + 5,000 Frag",
		"Godhuman → Float.Turtle · 5M + 5,000 Frag + 400 all",
		"Sanguine Art → Tiki Outpost · 5M + Leviathan Heart",
	}
	for _,s in ipairs(styleInfo) do
		local row2=Instance.new("Frame",c2)
		row2.Size=UDim2.new(1,0,0,22)
		row2.BackgroundTransparency=1
		row2.BorderSizePixel=0
		local lbl2=Instance.new("TextLabel",row2)
		lbl2.Size=UDim2.new(1,-24,1,0)
		lbl2.Position=UDim2.new(0,12,0,0)
		lbl2.BackgroundTransparency=1
		lbl2.Text=s
		lbl2.Font=Enum.Font.Gotham
		lbl2.TextSize=10
		lbl2.TextColor3=T.P2
		lbl2.TextXAlignment=Enum.TextXAlignment.Left
	end
end

local function buildTeleportPage()
	local page=Pages.teleport
	makeHeader(page,"🌀 Teleport","All 29 islands across 3 seas · player TP · server hop")

	local function makeTPGrid(parent,islandList)
		local grid=Instance.new("Frame",parent)
		grid.Size=UDim2.new(1,0,0,0)
		grid.AutomaticSize=Enum.AutomaticSize.Y
		grid.BackgroundTransparency=1
		grid.BorderSizePixel=0
		local gl=Instance.new("UIGridLayout",grid)
		gl.CellSize=UDim2.new(0.33,-4,0,28)
		gl.CellPadding=UDim2.new(0,4,0,4)
		gl.SortOrder=Enum.SortOrder.LayoutOrder
		local gp=Instance.new("UIPadding",grid)
		gp.PaddingLeft=UDim.new(0,10)
		gp.PaddingRight=UDim.new(0,10)
		gp.PaddingTop=UDim.new(0,8)
		gp.PaddingBottom=UDim.new(0,8)
		for i,isle in ipairs(islandList) do
			local btn=Instance.new("TextButton",grid)
			btn.Text=isle
			btn.BackgroundColor3=T.Card
			btn.BackgroundTransparency=0.6
			btn.BorderSizePixel=0
			btn.Font=Enum.Font.GothamMedium
			btn.TextSize=10
			btn.TextColor3=T.P2
			btn.LayoutOrder=i
			Instance.new("UICorner",btn).CornerRadius=UDim.new(0,6)
			local bs2=Instance.new("UIStroke",btn)
			bs2.Color=T.Border
			bs2.Thickness=1
			bs2.Transparency=0.6
			btn.MouseEnter:Connect(function() tween(btn,{BackgroundTransparency=0.3,TextColor3=T.P1},0.1) end)
			btn.MouseLeave:Connect(function() tween(btn,{BackgroundTransparency=0.6,TextColor3=T.P2},0.1) end)
			btn.MouseButton1Click:Connect(function()
				local pos=Islands[isle]
				if pos then tpTo(pos) notify("🌀 TP","→ "..isle)
				else
					local found=Workspace:FindFirstChild(isle,true)
					if found then
						local p2=found.PrimaryPart and found:GetPivot().Position or found.Position
						tpTo(p2) notify("🌀 TP","→ "..isle)
					end
				end
			end)
		end
		return grid
	end

	makeSep(page,"Sea 1")
	local card1=makeCard(page)
	makeTPGrid(card1,{"Starter Island","Marine Starter","Middle Town","Jungle","Pirate Village","Desert","Frozen Village","Marine Fortress","Skylands","Prison","Colosseum","Magma Village","Underwater City","Fountain City"})
	makeSep(page,"Sea 2")
	local card2=makeCard(page)
	makeTPGrid(card2,{"Kingdom of Rose","Green Zone","Graveyard","Snow Mountain","Hot and Cold","Cursed Ship","Ice Castle","Forgotten Island"})
	makeSep(page,"Sea 3")
	local card3=makeCard(page)
	makeTPGrid(card3,{"Port Town","Hydra Island","Great Tree","Floating Turtle","Castle on the Sea","Haunted Castle","Sea of Treats","Tiki Outpost","Submerged Island"})
	makeSep(page,"Player & Server")
	local c4=makeCard(page)
	makeDropdown(c4,"tp_player","Target Player",{"(select player)"},nil,nil)
	task.spawn(function()
		while task.wait(5) do
			local opts={"(select player)"}
			for _,p in ipairs(Players:GetPlayers()) do
				if p~=LP then table.insert(opts,p.Name) end
			end
		end
	end)
	makeButton(c4,"🧍 TP to Player",T.AccentDim,function()
		local name=State.Drops.tp_player
		if name and name~="(select player)" then
			local p=Players:FindFirstChild(name)
			if p and p.Character and p.Character:FindFirstChild("HumanoidRootPart") then
				tpTo(p.Character.HumanoidRootPart.Position)
				notify("🧍 TP","→ "..name)
			end
		end
	end)
	makeButton(c4,"🔀 Server Hop",T.Accent,function()
		notify("🔀 Server Hop","Finding new server…")
		task.spawn(doServerHop)
	end)
	makeButton(c4,"🔄 Rejoin",T.AccentDim,function()
		TeleportService:Teleport(game.PlaceId,LP)
	end)
end

local function buildBoatsPage()
	local page=Pages.boats
	makeHeader(page,"⛵ Boats","Speed boost · rock noclip · teleport boat · submerged island")
	makeSep(page,"Boat Controls")
	local c1=makeCard(page)
	makeToggleRow(c1,"boat_speed","Boat Speed Boost","Multiply boat velocity",false,function(on)
		if on then startLoop("boatSpeed",boatSpeedTick,0.1) else stopLoop("boatSpeed") end
	end)
	makeSlider(c1,"boat_speedVal","Boat Speed",10,500,100,"")
	makeToggleRow(c1,"boat_rockNoclip","Rock NoClip","Disable rock collision for boat",false)
	makeButton(c1,"🚤 TP Boat to Me",T.Accent,function()
		if BF.Root then
			for _,v in ipairs(Workspace:GetDescendants()) do
				if v:IsA("Model") and (v.Name:find("Boat",1,true) or v.Name:find("Ship",1,true)) then
					local body=v:FindFirstChildOfClass("BasePart") or v.PrimaryPart
					if body then body.CFrame=CFrame.new(BF.Root.Position+Vector3.new(0,-3,10)) end
				end
			end
		end
	end)
	makeSep(page,"Submerged Island")
	local c2=makeCard(page)
	makeButton(c2,"🤿 Take Sub Down",T.Accent,function()
		local rem=findRemote("submerge") or findRemote("Submerge")
		if rem and rem:IsA("RemoteEvent") then rem:FireServer("Down") end
		tpTo(Vector3.new(-7000,-300,22250))
		notify("🤿 Sub","Going down…")
	end)
	makeButton(c2,"🌊 Surface",T.AccentDim,function()
		local rem=findRemote("submerge") or findRemote("Surface")
		if rem and rem:IsA("RemoteEvent") then rem:FireServer("Surface") end
		notify("🌊 Sub","Surfacing…")
	end)
	makeButton(c2,"🚪 Leave Island",T.AccentDim,function()
		tpTo(Islands["Floating Turtle"])
		notify("🚪 Sub","→ Floating Turtle")
	end)
end

local function buildShopPage()
	local page=Pages.shop
	makeHeader(page,"🛒 Shop","Fruit dealer · codes · styles · items")
	makeSep(page,"Fruit Dealer")
	local c1=makeCard(page)
	makeDropdown(c1,"shop_fruit","Select Fruit",{"Any","Dragon","Leopard","Kitsune","Dough","Buddha","Magma","Light","Phoenix","Venom","Shadow","Spirit","Control","Gravity","Spider","Love","Sound","Gas","Tiger","Yeti","T-Rex","Mammoth"},"Any")
	makeButton(c1,"💰 Purchase Fruit",T.Accent,function()
		local rem=findRemote("fruit") or findRemote("BuyFruit")
		if rem and rem:IsA("RemoteEvent") then rem:FireServer(State.Drops.shop_fruit) end
		notify("💰 Shop","Purchasing: "..(State.Drops.shop_fruit or ""))
	end)
	makeButton(c1,"🎲 Random Fruit",T.AccentDim,function()
		local rem=findRemote("random") or findRemote("RandomFruit")
		if rem and rem:IsA("RemoteEvent") then rem:FireServer() end
	end)
	makeToggleRow(c1,"stock_on","Auto Buy Stock","Purchase target fruit when available",false,function(on)
		if on then startLoop("buyStock",function()
			local rem=findRemote("fruit") or findRemote("BuyFruit")
			if rem and rem:IsA("RemoteEvent") then rem:FireServer(State.Drops.shop_fruit) end
		end,5) else stopLoop("buyStock") end
	end)
	makeSep(page,"Redeem Codes")
	local c2=makeCard(page)
	makeButton(c2,"🎁 Redeem All Codes",T.Green,function() task.spawn(redeemCodes) end)
	makeButton(c2,"⏱ Auto 2x EXP Codes",T.AccentDim,function()
		task.spawn(function()
			local expCodes={"SUB2GAMERROBOT_EXP1","SUB2GAMERROBOT_EXP2","TY_FOR_1BILLION","3BVISITS"}
			local rem=findRemote("code") or findRemote("redeem")
			if rem then
				for _,code in ipairs(expCodes) do
					if rem:IsA("RemoteEvent") then rem:FireServer(code)
					elseif rem:IsA("RemoteFunction") then rem:InvokeServer(code) end
					task.wait(0.5)
				end
			end
		end)
	end)
	local _,codeInp=makeInput(c2,"shop_customCode","Custom Code","Enter code here…")
	makeButton(c2,"✓ Redeem Custom Code",T.Green,function()
		if codeInp and codeInp.Text~="" then
			local rem=findRemote("code") or findRemote("redeem")
			if rem and rem:IsA("RemoteEvent") then rem:FireServer(codeInp.Text)
			elseif rem and rem:IsA("RemoteFunction") then rem:InvokeServer(codeInp.Text) end
			notify("🎁 Code",codeInp.Text.." redeemed!")
		end
	end)
	makeSep(page,"Items")
	local c3=makeCard(page)
	makeDropdown(c3,"shop_item","Select Item",{"Fist of Darkness","Candle","Conjured Cocoa","Leviathan Heart","Sweet Chalice","Alucard Fragment","Dragon Fruit","God's Chalice"},"Fist of Darkness")
	makeButton(c3,"🛍 Purchase Item",T.Accent,function()
		local rem=findRemote("item") or findRemote("BuyItem")
		if rem and rem:IsA("RemoteEvent") then rem:FireServer(State.Drops.shop_item) end
		notify("🛍 Shop","Purchasing: "..(State.Drops.shop_item or ""))
	end)
end

local function buildStatsPage()
	local page=Pages.stats
	makeHeader(page,"📊 Stats","Auto allocate · stat cap · bounty farm · honor · chest loot")
	makeSep(page,"Auto Allocation")
	local c1=makeCard(page)
	makeToggleRow(c1,"stat_alloc2","Auto Allocate Stats","Fire Stat remote on level-up",false,function(on)
		if on then startLoop("statAlloc2",statTick,2) else stopLoop("statAlloc2") end
	end)
	makeDropdown(c1,"stat_prio2","Priority Stat",{"Melee","Defense","Sword","Gun","Fruit"},"Melee")
	makeSlider(c1,"stat_defCap","Defense Cap %",0,100,20,"%")
	makeSep(page,"Bounty / Honor")
	local c2=makeCard(page)
	makeToggleRow(c2,"stat_bounty","Auto Bounty Farm","Kill players for bounty",false,function(on)
		if on then startLoop("bounty",function()
			for _,p in ipairs(Players:GetPlayers()) do
				if p~=LP and p.Character then attackTarget(p.Character) end
			end
		end,0.5) else stopLoop("bounty") end
	end)
	makeToggleRow(c2,"stat_honor","Auto Honor Farm","Kill for Honor (Navy side)",false,function(on)
		if on then startLoop("honor",function()
			for _,p in ipairs(Players:GetPlayers()) do
				if p~=LP and p.Character then attackTarget(p.Character) end
			end
		end,0.5) else stopLoop("honor") end
	end)
	makeSep(page,"Chest Loot")
	local c3=makeCard(page)
	makeToggleRow(c3,"stat_chests","Auto Chests","Collect all world chests in range",false,function(on)
		if on then startLoop("autoChests",chestTick,3) else stopLoop("autoChests") end
	end)
end

local function buildSettingsPage()
	local page=Pages.settings
	makeHeader(page,"⚙ Settings","Webhook · config · theme · keybind")
	makeSep(page,"Discord Webhook")
	local c1=makeCard(page)
	makeToggleRow(c1,"webhook_on","Enable Webhook","Log events to Discord",false)
	local _,webhookInp=makeInput(c1,"settings_webhookURL","Webhook URL","https://discord.com/api/webhooks/…")
	webhookInp.FocusLost:Connect(function() State.Webhook=webhookInp.Text end)
	makeToggleRow(c1,"webhook_fruits","Log Fruit Collects","Ping when fruit sniped",false)
	makeToggleRow(c1,"webhook_boss","Log Boss Kills","Ping on boss death",false)
	makeToggleRow(c1,"webhook_level","Log Level Up","Ping on level milestone",false)
	makeButton(c1,"📡 Test Webhook",T.AccentDim,function()
		sendWebhook("Test","Krypton Hub webhook test!")
		notify("📡 Webhook","Test sent!")
	end)
	makeSep(page,"Config")
	local c2=makeCard(page)
	makeToggleRow(c2,"settings_hud","Show HUD Overlay","Level / Sea / active loops in corner",true)
	makeDropdown(c2,"settings_key","Menu Toggle Key",{"RightControl","RightAlt","Insert","Home","F5"},"RightControl")
	makeButton(c2,"💾 Save Config",T.Green,saveConfig)
	makeButton(c2,"📂 Load Config",T.AccentDim,loadConfig)
	makeSep(page,"About")
	local c3=makeCard(page)
	local aboutText={
		"Krypton Hub v3.0.0  ·  Blox Fruits Update 30",
		"Level Cap: 2800+  ·  3 Seas  ·  41 Fruits  ·  38 Bosses",
		"Sources: ZekeHub · HohoHub · Redz Hub v2 · Quantum Onyx",
		"Styxz Hub · Speed Hub X · Night Mystic · Raito Hub",
		"",
		"Credit: morceauxdemetale · discord.gg/Rh6yDShey6",
	}
	for _,s in ipairs(aboutText) do
		local row2=Instance.new("Frame",c3)
		row2.Size=UDim2.new(1,0,0,s=="" and 8 or 20)
		row2.BackgroundTransparency=1
		row2.BorderSizePixel=0
		if s~="" then
			local l=Instance.new("TextLabel",row2)
			l.Size=UDim2.new(1,-24,1,0)
			l.Position=UDim2.new(0,12,0,0)
			l.BackgroundTransparency=1
			l.Text=s
			l.Font=s:find("Credit") and Enum.Font.GothamBold or Enum.Font.Gotham
			l.TextSize=10.5
			l.TextColor3=s:find("Krypton") and T.Accent or (s:find("Credit") and T.Gold or T.P2)
			l.TextXAlignment=Enum.TextXAlignment.Left
		end
	end
	makeButton(c3,"✕ Unload Krypton Hub",T.Red,function()
		for id,_ in pairs(State.Toggles) do stopLoop(id) end
		for _,c in pairs(State.Connections) do if c then c:Disconnect() end end
		clearESP()
		if FovCircle then FovCircle:Remove() end
		setSilentAim(false)
		BlurFX:Destroy()
		GUI:Destroy()
		notify("Krypton Hub","Unloaded.")
	end)
end

buildFarmPage()
buildMasteryPage()
buildQuestsPage()
buildRaidsPage()
buildBossesPage()
buildEventsPage()
buildRacePage()
buildSniperPage()
buildCombatPage()
buildMovementPage()
buildEspPage()
buildFishingPage()
buildStylesPage()
buildTeleportPage()
buildBoatsPage()
buildShopPage()
buildStatsPage()
buildSettingsPage()

local HUD=Instance.new("Frame",GUI)
HUD.Size=UDim2.new(0,180,0,80)
HUD.Position=UDim2.new(1,-190,0,10)
HUD.BackgroundColor3=T.WinBG
HUD.BackgroundTransparency=0.25
HUD.BorderSizePixel=0
Instance.new("UICorner",HUD).CornerRadius=UDim.new(0,10)
local HS=Instance.new("UIStroke",HUD)
HS.Color=T.Border
HS.Thickness=1
HS.Transparency=0.5
local HUDTitle=Instance.new("TextLabel",HUD)
HUDTitle.Size=UDim2.new(1,0,0,22)
HUDTitle.Position=UDim2.new(0,0,0,4)
HUDTitle.BackgroundTransparency=1
HUDTitle.Text="⬡ Krypton Hub"
HUDTitle.Font=Enum.Font.GothamBold
HUDTitle.TextSize=11
HUDTitle.TextColor3=T.Accent
local HUDInfo=Instance.new("TextLabel",HUD)
HUDInfo.Size=UDim2.new(1,-16,0,50)
HUDInfo.Position=UDim2.new(0,8,0,24)
HUDInfo.BackgroundTransparency=1
HUDInfo.Text="Level: — | Sea: 1\nActive: 0 loops"
HUDInfo.Font=Enum.Font.Gotham
HUDInfo.TextSize=10
HUDInfo.TextColor3=T.P2
HUDInfo.TextXAlignment=Enum.TextXAlignment.Left
HUDInfo.TextYAlignment=Enum.TextYAlignment.Top

RunService.Heartbeat:Connect(function()
	local activeCount=0
	for _,v in pairs(Loops) do if v then activeCount=activeCount+1 end end
	local charData=LP.Character
	local level="—"
	if charData then
		local lv=charData:FindFirstChild("Level") or LP:FindFirstChild("leaderstats") and LP.leaderstats:FindFirstChild("Level")
		if lv then level=tostring(lv.Value) end
	end
	HUDInfo.Text="Level: "..level.." | Sea: "..tostring(BF.Sea).."\nActive: "..activeCount.." loops"
	HUD.Visible=State.Toggles.settings_hud~=false
end)

RunService.RenderStepped:Connect(function()
	if State.Toggles.esp_players or State.Toggles.esp_fruits or State.Toggles.esp_boss then
		if not Loops.esp then espTick() end
	end
end)

UserInputService.InputBegan:Connect(function(input,processed)
	if processed then return end
	if input.KeyCode==Enum.KeyCode.RightControl then
		setOpen(not State.Open)
	end
end)

switchTab("farm")
task.delay(0.5,function()
	tween(BlurFX,{Size=8},0.5)
	notify("⬡ Krypton Hub","v3.0 loaded · RightControl to toggle")
end)
