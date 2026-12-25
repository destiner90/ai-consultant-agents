--!strict
-- "Bob's Block Lab" 카메라·자막. StarterPlayer > StarterPlayerScripts에 LocalScript로 넣는다.
-- 녹화 화면은 나중에 가운데를 세로(9:16)로 잘라 쓰므로, 글자는 화면 가운데 세로 띠 안에만 둔다.
-- 시작과 끝에 화면 전체를 검게 칠한다: roblox_shoot.py가 이 검은 화면을 찾아 앞뒤를 잘라 낸다.
local CAM = {--@CAMERA
	distance = 70, heightFactor = 0.75, orbitDegPerSec = 10, fov = 50, startAngle = 30,
}

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")
local player = Players.LocalPlayer
local camera = Workspace.CurrentCamera

local gui = Instance.new("ScreenGui")
gui.Name = "ShortGui"
gui.IgnoreGuiInset = true
gui.ResetOnSpawn = false
gui.Parent = player:WaitForChild("PlayerGui")

local black = Instance.new("Frame")
black.Size = UDim2.fromScale(1, 1)
black.BackgroundColor3 = Color3.new(0, 0, 0)
black.BorderSizePixel = 0
black.ZIndex = 10
black.Parent = gui

local labels: { [string]: { label: TextLabel, h: number } } = {}
local function label(name: string, yScale: number, hScale: number, maxSize: number, color: Color3): TextLabel
	local t = Instance.new("TextLabel")
	t.Name = name
	t.AnchorPoint = Vector2.new(0.5, 0.5)
	t.Position = UDim2.fromScale(0.5, yScale)
	t.BackgroundTransparency = 1
	t.Font = Enum.Font.GothamBlack
	t.TextColor3 = color
	t.TextStrokeColor3 = Color3.new(0, 0, 0)
	t.TextStrokeTransparency = 0.1
	t.TextWrapped = true
	t.TextScaled = true
	t.TextTransparency = 1
	t.TextStrokeTransparency = 1
	t.ZIndex = 5
	local c = Instance.new("UITextSizeConstraint")
	c.MaxTextSize = maxSize
	c.Parent = t
	t.Parent = gui
	labels[name] = { label = t, h = hScale }
	return t
end
local kicker = label("Kicker", 0.08, 0.05, 40, Color3.fromRGB(255, 230, 90))
local title = label("Title", 0.17, 0.13, 64, Color3.new(1, 1, 1))
local result = label("Result", 0.62, 0.1, 80, Color3.fromRGB(255, 120, 70))
local sub = label("Sub", 0.71, 0.05, 40, Color3.new(1, 1, 1))
local outro = label("Outro", 0.5, 0.12, 60, Color3.fromRGB(255, 230, 90))

local function layout()
	local vp = camera.ViewportSize
	local colW = vp.Y * 9 / 16 -- 나중에 잘라 낼 세로 띠의 폭
	for _, e in labels do
		e.label.Size = UDim2.fromOffset(colW * 0.9, vp.Y * e.h)
	end
end
layout()
camera:GetPropertyChangedSignal("ViewportSize"):Connect(layout)

local function show(t: TextLabel, on: boolean, secs: number)
	local v = if on then 0 else 1
	TweenService:Create(t, TweenInfo.new(secs), { TextTransparency = v, TextStrokeTransparency = if on then 0.1 else 1 }):Play()
end

-- 카메라: 탑과 Bob 주위를 천천히 돈다
camera.CameraType = Enum.CameraType.Scriptable
camera.FieldOfView = CAM.fov
local t0 = os.clock()
RunService.RenderStepped:Connect(function()
	local center = Workspace:GetAttribute("ShortCenter") :: Vector3?
	local h = (Workspace:GetAttribute("ShortHeight") :: number?) or 20
	local span = (Workspace:GetAttribute("ShortSpan") :: number?) or 30
	if not center then return end
	local a = math.rad(CAM.startAngle + (os.clock() - t0) * CAM.orbitDegPerSec)
	local d = math.max(CAM.distance, h * 2.0, span * 2.4)
	local eye = center + Vector3.new(math.cos(a) * d, h * CAM.heightFactor, math.sin(a) * d)
	camera.CFrame = CFrame.lookAt(eye, center)
end)

local function attr(name: string): string
	return (Workspace:GetAttribute(name) :: string?) or ""
end

local function onPhase()
	local phase = Workspace:GetAttribute("ShortPhase")
	if phase == "intro" then
		kicker.Text = attr("ShortKicker")
		title.Text = attr("ShortTitle")
		task.delay(0.8, function() -- 시작 표시용 검은 화면을 0.8초 유지
			TweenService:Create(black, TweenInfo.new(0.25), { BackgroundTransparency = 1 }):Play()
			show(kicker, true, 0.3)
			show(title, true, 0.3)
		end)
	elseif phase == "blast" then
		show(title, false, 0.4)
	elseif phase == "result" then
		result.Text = attr("ShortResult")
		sub.Text = attr("ShortSub")
		show(result, true, 0.2)
		show(sub, true, 0.3)
	elseif phase == "outro" then
		show(result, false, 0.2)
		show(sub, false, 0.2)
		show(kicker, false, 0.2)
		outro.Text = attr("ShortOutro")
		TweenService:Create(black, TweenInfo.new(0.3), { BackgroundTransparency = 0.45 }):Play()
		show(outro, true, 0.3)
	elseif phase == "end" then
		black.BackgroundTransparency = 0 -- 끝 표시용 검은 화면
	end
end
Workspace:GetAttributeChangedSignal("ShortPhase"):Connect(onPhase)
onPhase()
