--!nonstrict
-- "Bob vs Landmarks" 카메라·자막. StarterPlayer > StarterPlayerScripts에 LocalScript로 넣는다.
-- 녹화 화면은 가운데를 세로(9:16)로 잘라 쓰므로 글자는 가운데 세로 띠 안에만 둔다.
-- 시작(intro 전)과 끝(end)은 화면 전체가 검다: roblox_shoot.py가 이 검은 화면으로 앞뒤를 자른다.
local CAM = {--@CAMERA
	fov = 50, orbitDegPerSec = 8, startAngle = 30, heightFactor = 0.35,
}

do -- 빠른 촬영: 회차별 카메라 값 (서버 스크립트와 같은 ShortParams)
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

-- 화면 군더더기 끄기: Roblox 메뉴·채팅·플레이어 목록 등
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
task.spawn(function() -- 늦게 켜지는 항목(채팅창·알림) 대비: 처음 8초 동안 계속 끈다
	for _ = 1, 16 do
		hideCore()
		task.wait(0.5)
	end
end)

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

local labels = {}
local function label(name: string, y: number, h: number, maxSize: number, color: Color3, font: Enum.Font?): TextLabel
	local t = Instance.new("TextLabel")
	t.Name = name
	t.AnchorPoint = Vector2.new(0.5, 0.5)
	t.Position = UDim2.fromScale(0.5, y)
	t.BackgroundTransparency = 1
	t.Font = font or Enum.Font.GothamBlack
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
	t.Parent = gui
	labels[name] = { label = t, h = h }
	return t
end
local YELLOW, WHITE, RED = Color3.fromRGB(255, 225, 80), Color3.new(1, 1, 1), Color3.fromRGB(255, 90, 60)
local kicker = label("Kicker", 0.07, 0.045, 40, YELLOW)
local title = label("Title", 0.16, 0.12, 66, WHITE)
local weaponTop = label("WeaponTop", 0.2, 0.04, 36, WHITE)
local weapon = label("Weapon", 0.27, 0.09, 76, RED)
local count = label("Count", 0.45, 0.3, 220, WHITE)
local wave = label("Wave", 0.07, 0.05, 44, YELLOW)
local meter = label("Meter", 0.14, 0.07, 64, WHITE)
local result = label("Result", 0.6, 0.1, 86, RED)
local sub = label("Sub", 0.7, 0.06, 50, YELLOW)
local outro = label("Outro", 0.5, 0.14, 62, YELLOW)

local function layout()
	local vp = camera.ViewportSize
	local colW = vp.Y * 9 / 16
	for _, e in labels do
		e.label.Size = UDim2.fromOffset(colW * 0.9, vp.Y * e.h)
	end
end
layout()
camera:GetPropertyChangedSignal("ViewportSize"):Connect(layout)

local function show(t: TextLabel, on: boolean, secs: number?)
	TweenService:Create(t, TweenInfo.new(secs or 0.25), {
		TextTransparency = if on then 0 else 1,
		TextStrokeTransparency = if on then 0.05 else 1,
	}):Play()
end
local function pop(t: TextLabel)
	local s = t:FindFirstChildOfClass("UIScale") or Instance.new("UIScale")
	s.Parent = t
	s.Scale = 1.6
	TweenService:Create(s, TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
end
local function attr(n: string): any
	return Workspace:GetAttribute(n)
end

-- ===== 카메라 =====
camera.CameraType = Enum.CameraType.Scriptable
camera.FieldOfView = CAM.fov
local mode = "none"
local modeT0 = os.clock()
local shakeUntil = 0
local function frameDist(h: number, r: number): number
	-- 세로 화면에서 건물 전체(높이 h, 반지름 r)가 들어오는 거리
	local fit = math.max(h * 1.15, r * 1.8)
	return fit / (2 * math.tan(math.rad(CAM.fov) / 2))
end
RunService.RenderStepped:Connect(function()
	local center: Vector3? = attr("ShortCenter")
	if not center then return end
	local h = attr("ShortHeight") or 60
	local r = attr("ShortRadius") or 30
	local bob: Vector3 = attr("ShortBob") or Vector3.new(80, 0, 0)
	local dir: Vector3 = attr("ShortBobDir") or Vector3.xAxis
	local headPos: Vector3 = attr("ShortBobHead") or bob + Vector3.new(0, 14, 0)
	local t = os.clock() - modeT0
	local eye, look
	if mode == "bob" then -- Bob 얼굴 쪽에서 올려다보기, 뒤로 건물
		local side = Vector3.new(-dir.Z, 0, dir.X)
		eye = headPos - dir * (20 - t * 1) + side * 5 + Vector3.new(0, -1.5, 0)
		look = headPos - Vector3.new(0, 2, 0) -- Bob은 화면 아래쪽, 위쪽엔 무기 이름
	elseif mode == "attack" then -- Bob 어깨 너머로 건물
		local bobDist = Vector3.new(bob.X - center.X, 0, bob.Z - center.Z).Magnitude
		local need = h * 1.1 / (2 * math.tan(math.rad(CAM.fov) / 2)) -- 건물 높이가 화면에 들어오는 거리
		local back = math.max(25, need - bobDist)
		eye = bob + dir * back + Vector3.new(0, 8 + h * 0.15, 0) + Vector3.new(-dir.Z, 0, dir.X) * math.sin(t * 0.4) * 5
		look = center
	elseif mode == "worm" and attr("ShortWorm") then -- 시작: 관광객 사이 바닥에서 거대한 건물을 올려다본다
		local w: Vector3 = attr("ShortWorm")
		eye = w + Vector3.new(0, t * 1.5, 0)
		look = Vector3.new(center.X, h * (0.55 + t * 0.08), center.Z)
		if t > 1.8 then mode = "orbit"; modeT0 = os.clock() end
	else -- intro / result: 건물 주위를 돈다
		local a = math.rad(CAM.startAngle + (os.clock()) * CAM.orbitDegPerSec)
		local d = frameDist(h, r)
		eye = center + Vector3.new(math.cos(a) * d, h * CAM.heightFactor, math.sin(a) * d)
		look = center
	end
	local cf = CFrame.lookAt(eye, look)
	if os.clock() < shakeUntil then
		local k = (shakeUntil - os.clock()) * 2.5
		cf = cf * CFrame.new(math.random() * k - k / 2, math.random() * k - k / 2, 0)
	end
	camera.CFrame = cf
end)
Workspace:GetAttributeChangedSignal("ShortShake"):Connect(function()
	shakeUntil = os.clock() + 0.45
end)
local function setMode(m: string)
	mode = m
	modeT0 = os.clock()
end

-- ===== 단계별 화면 =====
Workspace:GetAttributeChangedSignal("ShortCount"):Connect(function()
	local c = attr("ShortCount") or ""
	count.Text = c
	if c ~= "" then
		show(count, true, 0.05)
		pop(count)
	else
		show(count, false, 0.1)
	end
end)
Workspace:GetAttributeChangedSignal("ShortDestroyed"):Connect(function()
	meter.Text = string.format("DESTROYED %d%%", attr("ShortDestroyed") or 0)
end)

local function onPhase()
	local phase = attr("ShortPhase")
	if phase == "intro" then
		hideCore()
		setMode("worm")
		kicker.Text = attr("ShortKicker") or ""
		title.Text = attr("ShortTitle") or ""
		black.BackgroundTransparency = 1 -- 검은 화면이 끝나는 순간 = 영상 시작
		show(kicker, true)
		show(title, true)
		pop(title)
	elseif phase == "weapon" then
		setMode("bob")
		show(title, false, 0.2)
		weaponTop.Text = "BOB'S WEAPON"
		weapon.Text = attr("ShortWeapon") or ""
		show(weaponTop, true)
		show(weapon, true)
		pop(weapon)
	elseif phase == "countdown" then
		setMode("attack")
		show(weaponTop, false, 0.2)
		show(weapon, false, 0.2)
		show(kicker, false, 0.2)
	elseif phase == "wave1" or phase == "wave2" or phase == "wave3" then
		wave.Text = attr("ShortWave") or ""
		meter.Text = string.format("DESTROYED %d%%", attr("ShortDestroyed") or 0)
		show(wave, true, 0.1)
		pop(wave)
		show(meter, true, 0.2)
	elseif phase == "result" then
		setMode("orbit")
		show(wave, false, 0.2)
		show(meter, false, 0.2)
		result.Text = attr("ShortResult") or ""
		sub.Text = attr("ShortSub") or ""
		show(result, true, 0.15)
		pop(result)
		task.delay(0.5, function()
			show(sub, true, 0.2)
			pop(sub)
		end)
	elseif phase == "outro" then
		show(result, false, 0.2)
		show(sub, false, 0.2)
		outro.Text = attr("ShortOutro") or ""
		TweenService:Create(black, TweenInfo.new(0.3), { BackgroundTransparency = 0.45 }):Play()
		show(outro, true, 0.3)
	elseif phase == "end" then
		black.BackgroundTransparency = 0
	end
end
Workspace:GetAttributeChangedSignal("ShortPhase"):Connect(onPhase)
onPhase()
