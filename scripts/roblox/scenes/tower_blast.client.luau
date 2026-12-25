--!strict
-- 쇼츠 장면 카메라·자막. StarterPlayer > StarterPlayerScripts에 LocalScript로 넣는다.
-- 녹화 화면은 나중에 가운데를 세로(9:16)로 잘라 쓰므로, 자막은 화면 가운데 세로 띠 안에만 둔다.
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

-- 화면 구성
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

local function label(name: string, yScale: number, textSize: number, color: Color3): TextLabel
	local t = Instance.new("TextLabel")
	t.Name = name
	t.AnchorPoint = Vector2.new(0.5, 0.5)
	t.Position = UDim2.fromScale(0.5, yScale)
	t.BackgroundTransparency = 1
	t.Font = Enum.Font.GothamBlack
	t.TextColor3 = color
	t.TextStrokeTransparency = 0.2
	t.TextWrapped = true
	t.TextScaled = true
	t.TextTransparency = 1
	t.TextStrokeColor3 = Color3.new(0, 0, 0)
	t.ZIndex = 5
	local c = Instance.new("UITextSizeConstraint")
	c.MaxTextSize = textSize
	c.Parent = t
	t.Parent = gui
	return t
end
local title = label("Title", 0.16, 64, Color3.new(1, 1, 1))
local result = label("Result", 0.64, 72, Color3.fromRGB(244, 114, 48))

local function layout()
	local vp = camera.ViewportSize
	local colW = vp.Y * 9 / 16 -- 나중에 잘라 낼 세로 띠의 폭
	title.Size = UDim2.fromOffset(colW * 0.9, vp.Y * 0.16)
	result.Size = UDim2.fromOffset(colW * 0.9, vp.Y * 0.14)
end
layout()
camera:GetPropertyChangedSignal("ViewportSize"):Connect(layout)

local function fade(obj: GuiObject, prop: string, to: number, secs: number)
	TweenService:Create(obj, TweenInfo.new(secs), { [prop] = to }):Play()
end

-- 카메라: 탑 주위를 천천히 돈다
camera.CameraType = Enum.CameraType.Scriptable
camera.FieldOfView = CAM.fov
local t0 = os.clock()
RunService.RenderStepped:Connect(function()
	local center = Workspace:GetAttribute("ShortCenter") :: Vector3?
	local h = (Workspace:GetAttribute("ShortHeight") :: number?) or 20
	if not center then return end
	local a = math.rad(CAM.startAngle + (os.clock() - t0) * CAM.orbitDegPerSec)
	local d = math.max(CAM.distance, h * 2.2)
	local eye = center + Vector3.new(math.cos(a) * d, h * CAM.heightFactor, math.sin(a) * d)
	camera.CFrame = CFrame.lookAt(eye, center)
end)

local function onPhase()
	local phase = Workspace:GetAttribute("ShortPhase")
	if phase == "intro" then
		title.Text = (Workspace:GetAttribute("ShortTitle") :: string?) or ""
		task.delay(0.8, function() -- 시작 표시용 검은 화면을 0.8초 유지
			fade(black, "BackgroundTransparency", 1, 0.25)
			fade(title, "TextTransparency", 0, 0.3)
		end)
	elseif phase == "blast" then
		fade(title, "TextTransparency", 0.35, 0.5)
	elseif phase == "result" then
		result.Text = (Workspace:GetAttribute("ShortResult") :: string?) or ""
		fade(result, "TextTransparency", 0, 0.25)
	elseif phase == "end" then
		black.BackgroundTransparency = 0 -- 끝 표시용 검은 화면
	end
end
Workspace:GetAttributeChangedSignal("ShortPhase"):Connect(onPhase)
onPhase()
