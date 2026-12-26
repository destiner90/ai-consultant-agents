--!nonstrict
-- "Marble Race League" 카메라·자막·실시간 순위표. StarterPlayer > StarterPlayerScripts에 LocalScript로 넣는다.
-- 녹화 화면은 가운데를 세로(9:16)로 잘라 쓰므로 글자·순위표는 가운데 세로 띠 안에만 둔다.
-- 시작(intro 전)과 끝(end)은 화면 전체가 검다: roblox_shoot.py가 이 검은 화면으로 앞뒤를 자른다.
local CAM = {--@CAMERA
	fov = 55, followBack = 24, followUp = 11, introHeight = 1.0, orbitDegPerSec = 10,
}

do -- 회차별 카메라 값 (서버 스크립트와 같은 ShortParams)
	local v = game:GetService("ReplicatedStorage"):FindFirstChild("ShortParams")
	if v and v:IsA("StringValue") and v.Value ~= "" then
		local ok, data = pcall(function() return game:GetService("HttpService"):JSONDecode(v.Value) end)
		if ok and type(data) == "table" and type(data.camera) == "table" then
			for k, val in data.camera do CAM[k] = val end
		end
	end
end

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local StarterGui = game:GetService("StarterGui")
local TextChatService = game:GetService("TextChatService")
local Workspace = game:GetService("Workspace")
local player = Players.LocalPlayer
local camera = Workspace.CurrentCamera

local function hideCore()
	pcall(function() StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.All, false) end)
	pcall(function() StarterGui:SetCore("TopbarEnabled", false) end)
	pcall(function()
		local cw = TextChatService:FindFirstChildOfClass("ChatWindowConfiguration")
		if cw then cw.Enabled = false end
		local ci = TextChatService:FindFirstChildOfClass("ChatInputBarConfiguration")
		if ci then ci.Enabled = false end
	end)
end
hideCore()
task.spawn(function()
	for _ = 1, 16 do
		hideCore()
		task.wait(0.5)
	end
end)

local COLORS = {
	RED = Color3.fromRGB(235, 52, 52), BLUE = Color3.fromRGB(40, 120, 255), YELLOW = Color3.fromRGB(255, 210, 40),
	GREEN = Color3.fromRGB(40, 200, 90), PURPLE = Color3.fromRGB(150, 70, 230), ORANGE = Color3.fromRGB(255, 130, 30),
	CYAN = Color3.fromRGB(40, 220, 230), WHITE = Color3.fromRGB(245, 245, 245),
}
local NAMES = { "RED", "BLUE", "YELLOW", "GREEN", "PURPLE", "ORANGE", "CYAN", "WHITE" }

local gui = Instance.new("ScreenGui")
gui.Name = "ShortGui"
gui.IgnoreGuiInset = true
gui.ResetOnSpawn = false
gui.DisplayOrder = 100
gui.Parent = player:WaitForChild("PlayerGui")

local black = Instance.new("Frame")
black.Size = UDim2.fromScale(1, 1)
black.BackgroundColor3 = Color3.new(0, 0, 0)
black.BorderSizePixel = 0
black.ZIndex = 10
black.Parent = gui

-- 가운데 9:16 띠
local column = Instance.new("Frame")
column.AnchorPoint = Vector2.new(0.5, 0)
column.Position = UDim2.fromScale(0.5, 0)
column.BackgroundTransparency = 1
column.Parent = gui

local labels = {}
local function label(name: string, y: number, h: number, maxSize: number, color: Color3): TextLabel
	local t = Instance.new("TextLabel")
	t.Name = name
	t.AnchorPoint = Vector2.new(0.5, 0.5)
	t.Position = UDim2.fromScale(0.5, y)
	t.Size = UDim2.fromScale(0.92, h)
	t.BackgroundTransparency = 1
	t.Font = Enum.Font.GothamBlack
	t.TextColor3 = color
	t.TextStrokeColor3 = Color3.new(0, 0, 0)
	t.TextWrapped = true
	t.TextScaled = true
	t.TextTransparency = 1
	t.TextStrokeTransparency = 1
	t.ZIndex = 5
	local c = Instance.new("UITextSizeConstraint")
	c.MaxTextSize = maxSize
	c.Parent = t
	t.Parent = column
	labels[name] = t
	return t
end
local YELLOW, WHITE = Color3.fromRGB(255, 225, 80), Color3.new(1, 1, 1)
local kicker = label("Kicker", 0.05, 0.04, 40, YELLOW)
local title = label("Title", 0.15, 0.12, 66, WHITE)
local big = label("Big", 0.42, 0.16, 140, WHITE)
local alert = label("Alert", 0.62, 0.07, 64, WHITE)
local winner = label("Winner", 0.2, 0.1, 96, WHITE)
local sub = label("Sub", 0.29, 0.05, 54, YELLOW)
local outro = label("Outro", 0.5, 0.14, 62, YELLOW)

-- 실시간 순위표 (왼쪽 위) / 시즌 순위표 (결과 화면)
local board = Instance.new("Frame")
board.Position = UDim2.fromScale(0.04, 0.1)
board.Size = UDim2.fromScale(0.36, 0.34)
board.BackgroundTransparency = 1
board.Visible = false
board.Parent = column
local rows = {}
for i, n in NAMES do
	local r = Instance.new("Frame")
	r.Size = UDim2.fromScale(1, 1 / 8.6)
	r.Position = UDim2.fromScale(0, (i - 1) / 8)
	r.BackgroundColor3 = Color3.new(0, 0, 0)
	r.BackgroundTransparency = 0.45
	r.BorderSizePixel = 0
	r.Parent = board
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.3, 0)
	corner.Parent = r
	local dot = Instance.new("Frame")
	dot.AnchorPoint = Vector2.new(0, 0.5)
	dot.Position = UDim2.fromScale(0.22, 0.5)
	dot.Size = UDim2.fromScale(0.14, 0.72)
	dot.SizeConstraint = Enum.SizeConstraint.RelativeYY
	dot.BackgroundColor3 = COLORS[n]
	dot.BorderSizePixel = 0
	dot.Parent = r
	local dc = Instance.new("UICorner")
	dc.CornerRadius = UDim.new(1, 0)
	dc.Parent = dot
	local pos = Instance.new("TextLabel")
	pos.Size = UDim2.fromScale(0.2, 1)
	pos.BackgroundTransparency = 1
	pos.Font = Enum.Font.GothamBlack
	pos.TextScaled = true
	pos.TextColor3 = WHITE
	pos.Text = tostring(i)
	pos.Parent = r
	local nm = Instance.new("TextLabel")
	nm.Position = UDim2.fromScale(0.42, 0.1)
	nm.Size = UDim2.fromScale(0.56, 0.8)
	nm.BackgroundTransparency = 1
	nm.Font = Enum.Font.GothamBold
	nm.TextScaled = true
	nm.TextXAlignment = Enum.TextXAlignment.Left
	nm.TextColor3 = COLORS[n]
	nm.TextStrokeTransparency = 0.3
	nm.Text = n
	nm.Parent = r
	rows[n] = { frame = r, pos = pos, name = nm, slot = i }
end

local tableFrame = Instance.new("Frame")
tableFrame.AnchorPoint = Vector2.new(0.5, 0)
tableFrame.Position = UDim2.fromScale(0.5, 0.4)
tableFrame.Size = UDim2.fromScale(0.78, 0.36)
tableFrame.BackgroundColor3 = Color3.new(0, 0, 0)
tableFrame.BackgroundTransparency = 0.35
tableFrame.Visible = false
tableFrame.Parent = column
local tc = Instance.new("UICorner")
tc.CornerRadius = UDim.new(0.06, 0)
tc.Parent = tableFrame
local tHead = Instance.new("TextLabel")
tHead.Size = UDim2.fromScale(1, 0.18)
tHead.BackgroundTransparency = 1
tHead.Font = Enum.Font.GothamBlack
tHead.TextScaled = true
tHead.TextColor3 = YELLOW
tHead.Text = "SEASON TABLE"
tHead.Parent = tableFrame
local tRows = {}
for i = 1, 5 do
	local l = Instance.new("TextLabel")
	l.Position = UDim2.fromScale(0.08, 0.2 + (i - 1) * 0.155)
	l.Size = UDim2.fromScale(0.84, 0.14)
	l.BackgroundTransparency = 1
	l.Font = Enum.Font.GothamBold
	l.TextScaled = true
	l.TextXAlignment = Enum.TextXAlignment.Left
	l.TextStrokeTransparency = 0.3
	l.Parent = tableFrame
	tRows[i] = l
end

local function layout()
	local vp = camera.ViewportSize
	column.Size = UDim2.fromOffset(vp.Y * 9 / 16, vp.Y)
end
layout()
camera:GetPropertyChangedSignal("ViewportSize"):Connect(layout)

local function show(t: TextLabel, on: boolean, secs: number?)
	TweenService:Create(t, TweenInfo.new(secs or 0.25), {
		TextTransparency = if on then 0 else 1,
		TextStrokeTransparency = if on then 0.05 else 1,
	}):Play()
end
local function pop(t: GuiObject)
	local s = t:FindFirstChildOfClass("UIScale") or Instance.new("UIScale")
	s.Parent = t
	s.Scale = 1.6
	TweenService:Create(s, TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
end
local function attr(n: string): any
	return Workspace:GetAttribute(n)
end

-- ===== 구슬 이름표·꼬리 =====
local marbles: { [string]: BasePart } = {}
local trails = {}
local function hookMarbles()
	local scene = Workspace:WaitForChild("ShortScene", 30)
	if not scene then return end
	local folder = scene:WaitForChild("Marbles", 30)
	if not folder then return end
	for _, n in NAMES do
		local p = folder:WaitForChild(n, 30)
		if p then
			marbles[n] = p
			local bb = Instance.new("BillboardGui")
			bb.Adornee = p
			bb.Size = UDim2.fromScale(5, 1.5)
			bb.StudsOffsetWorldSpace = Vector3.new(0, 2.6, 0)
			bb.LightInfluence = 0
			bb.MaxDistance = 140
			bb.Parent = gui
			local t = Instance.new("TextLabel")
			t.Size = UDim2.fromScale(1, 1)
			t.BackgroundTransparency = 1
			t.Font = Enum.Font.GothamBlack
			t.TextScaled = true
			t.TextColor3 = COLORS[n]
			t.TextStrokeTransparency = 0
			t.Text = n
			t.Parent = bb
			local holder = Instance.new("Part")
			holder.Anchored = true
			holder.CanCollide = false
			holder.CanQuery = false
			holder.CanTouch = false
			holder.Transparency = 1
			holder.Size = Vector3.one * 0.2
			holder.Parent = Workspace
			local a0 = Instance.new("Attachment")
			a0.Position = Vector3.new(0, 0.9, 0)
			a0.Parent = holder
			local a1 = Instance.new("Attachment")
			a1.Position = Vector3.new(0, -0.9, 0)
			a1.Parent = holder
			local tr = Instance.new("Trail")
			tr.Attachment0 = a0
			tr.Attachment1 = a1
			tr.Lifetime = 0.35
			tr.Color = ColorSequence.new(COLORS[n])
			tr.Transparency = NumberSequence.new(0.2, 1)
			tr.LightEmission = 0.6
			tr.FaceCamera = true
			tr.Parent = holder
			trails[n] = holder
		end
	end
end
task.spawn(hookMarbles)

-- ===== 카메라 =====
camera.CameraType = Enum.CameraType.Scriptable
camera.FieldOfView = CAM.fov
local mode = "none"
local modeT0 = os.clock()
local camEye: Vector3? = nil
local camLook: Vector3? = nil
local followDir = Vector3.xAxis
local lastLeaderPos: Vector3? = nil
local function setMode(m: string)
	mode = m
	modeT0 = os.clock()
end

RunService.RenderStepped:Connect(function(dt: number)
	for n, h in trails do
		local p = marbles[n]
		if p and p.Parent then h.CFrame = CFrame.new(p.Position) end
	end
	local start: Vector3? = attr("ShortStart")
	if not start then return end
	local sdir: Vector3 = attr("ShortStartDir") or Vector3.xAxis
	local fin: Vector3 = attr("ShortFinish") or start
	local fdir: Vector3 = attr("ShortFinishDir") or Vector3.xAxis
	local center: Vector3 = attr("ShortCourseCenter") or start
	local span: number = attr("ShortCourseSpan") or 300
	local t = os.clock() - modeT0
	local eye, look
	local snap = false
	local sside = Vector3.new(-sdir.Z, 0, sdir.X)
	if mode == "intro" then -- 도시 위에서 출발 빌딩 쪽으로 내려온다
		local k = math.clamp(t / 3.4, 0, 1)
		k = k * k * (3 - 2 * k)
		local high = center + Vector3.new(span * 0.35, span * 0.55 * CAM.introHeight, span * 0.45)
		local nearS = start + sdir * 30 + sside * 22 + Vector3.new(0, 14, 0)
		eye = high:Lerp(nearS, k)
		look = center:Lerp(start, k)
		snap = true
	elseif mode == "pick" or mode == "countdown" then -- 출발대 앞에서 구슬들을 본다
		local sway = if mode == "pick" then math.sin(t * 0.9) * 5 else 0
		eye = start + sdir * 13 + sside * sway + Vector3.new(0, 4.5, 0)
		look = start - sdir * 3 + Vector3.new(0, 0.5, 0)
		snap = true
	elseif mode == "race" then -- 선두 구슬 뒤를 따라간다
		local leader = marbles[attr("ShortLeader") or ""]
		if leader then
			local p = leader.Position
			if lastLeaderPos and dt > 0 then
				local d = Vector3.new(p.X - lastLeaderPos.X, 0, p.Z - lastLeaderPos.Z)
				if d.Magnitude > 0.05 and d.Magnitude < 8 then
					followDir = followDir:Lerp(d.Unit, 1 - math.exp(-dt * 2.5))
					if followDir.Magnitude > 0.01 then followDir = followDir.Unit end
				end
			end
			lastLeaderPos = p
			eye = p - followDir * CAM.followBack + Vector3.new(0, CAM.followUp, 0)
			look = p + followDir * 8
		end
	elseif mode == "finish" then -- 결승선 옆
		local fside = Vector3.new(-fdir.Z, 0, fdir.X)
		eye = fin + fside * 19 + fdir * 3 + Vector3.new(0, 6, 0)
		look = fin - fdir * 6
		snap = t < 0.05
	else -- result / outro: 결승선 주위를 돈다
		local a = math.rad(t * CAM.orbitDegPerSec)
		local fside = Vector3.new(-fdir.Z, 0, fdir.X)
		eye = fin + (fside * math.cos(a) + fdir * math.sin(a)) * 34 + Vector3.new(0, 16, 0)
		look = fin + fdir * 8
	end
	if not eye then return end
	if snap or not camEye then
		camEye, camLook = eye, look
	else
		local s = 1 - math.exp(-dt * 5)
		camEye = camEye:Lerp(eye, s)
		camLook = camLook:Lerp(look, s)
	end
	camera.CFrame = CFrame.lookAt(camEye, camLook)
end)

-- ===== 순위표 갱신 =====
local function refreshBoard()
	local s = attr("ShortOrder")
	if not s then return end
	local i = 0
	for item in string.gmatch(s, "[^,]+") do
		i += 1
		local n, st = string.match(item, "^(%a+):(%a+)$")
		local r = n and rows[n]
		if r then
			if r.slot ~= i then
				r.slot = i
				TweenService:Create(r.frame, TweenInfo.new(0.25), { Position = UDim2.fromScale(0, (i - 1) / 8) }):Play()
			end
			r.pos.Text = if st == "out" then "×" else tostring(i)
			r.frame.BackgroundTransparency = if st == "out" then 0.75 else 0.45
			r.name.TextTransparency = if st == "out" then 0.5 else 0
		end
	end
end
Workspace:GetAttributeChangedSignal("ShortOrder"):Connect(refreshBoard)
Workspace:GetAttributeChangedSignal("ShortOut"):Connect(function()
	local n = attr("ShortOut")
	if n and attr("ShortPhase") == "race" then
		alert.Text = n .. " IS OUT!"
		alert.TextColor3 = COLORS[n] or WHITE
		show(alert, true, 0.1)
		pop(alert)
		task.delay(1.6, function() show(alert, false) end)
	end
end)

local function onPhase()
	local phase = attr("ShortPhase") or "wait"
	if phase == "wait" then
		black.BackgroundTransparency = 0
		return
	end
	if phase == "intro" then
		hideCore()
		black.BackgroundTransparency = 1
		kicker.Text = attr("ShortKicker") or ""
		title.Text = attr("ShortTitle") or ""
		show(kicker, true)
		show(title, true)
		pop(title)
		setMode("intro")
	elseif phase == "pick" then
		show(title, false)
		big.Text = "PICK YOUR\nMARBLE!"
		big.TextColor3 = YELLOW
		show(big, true)
		pop(big)
		setMode("pick")
	elseif phase == "countdown" then
		setMode("countdown")
	elseif phase == "race" then
		board.Visible = true
		refreshBoard()
		setMode("race")
	elseif phase == "finish" then
		local w = attr("ShortWinner") or ""
		winner.Text = w .. " WINS!"
		winner.TextColor3 = COLORS[w] or WHITE
		show(winner, true)
		pop(winner)
		setMode("finish")
	elseif phase == "result" then
		board.Visible = false
		local w = attr("ShortWinner") or ""
		winner.Text = "WINNER: " .. w
		winner.TextColor3 = COLORS[w] or WHITE
		show(winner, true)
		sub.Text = attr("ShortSub") or ""
		show(sub, true)
		local list = string.split(attr("ShortTable") or "", "|")
		for i, l in tRows do
			local item = list[i]
			if item and item ~= "" then
				local n, pts = string.match(item, "^(%a+) (%d+)$")
				l.Text = string.format("%d.  %s   %s pts", i, n or item, pts or "")
				l.TextColor3 = COLORS[n or ""] or WHITE
			else
				l.Text = ""
			end
		end
		tableFrame.Visible = true
		pop(tableFrame)
		setMode("result")
	elseif phase == "outro" then
		tableFrame.Visible = false
		show(winner, false)
		show(sub, false)
		show(kicker, false)
		outro.Text = "Did your marble win?\nComment below!"
		show(outro, true, 0.3)
		black.BackgroundTransparency = 0.45
	elseif phase == "end" then
		black.BackgroundTransparency = 0
	end
end
Workspace:GetAttributeChangedSignal("ShortPhase"):Connect(onPhase)
Workspace:GetAttributeChangedSignal("ShortCount"):Connect(function()
	local c = attr("ShortCount")
	if c and c ~= "" then
		big.Text = c
		big.TextColor3 = if c == "GO!" then Color3.fromRGB(80, 255, 120) else WHITE
		show(big, true, 0.05)
		pop(big)
	else
		show(big, false)
	end
end)
onPhase()
