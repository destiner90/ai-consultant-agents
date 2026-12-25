--!strict
-- 쇼츠 시리즈 "Bob's Block Lab": Bob(직접 만든 블록 캐릭터)이 무너지는 탑 옆에서 버틸 수 있을까?
-- ServerScriptService에 Script로 넣는다(roblox-director 에이전트가 넣음). PARAMS 줄은 roblox_shoot.py가 바꾼다.
-- 단계(workspace 속성 ShortPhase): "wait" → "intro" → "blast" → "result" → "outro" → "end"
local PARAMS = {--@PARAMS
	seed = 1, shape = "tower", width = 6, depth = 6, layers = 12,
	brick = Vector3.new(4, 2, 4), blasts = 1, radius = 14, pressure = 600000,
	introSeconds = 3, watchSeconds = 6, resultSeconds = 3, outroSeconds = 2,
	bobDistance = 6, bobAngle = 30, episode = 1,
	palette = { Color3.fromRGB(37, 125, 224), Color3.fromRGB(244, 114, 48), Color3.fromRGB(0, 184, 148) },
	title = "Can Bob survive a 432-block tower collapse?",
}

local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
Players.CharacterAutoLoads = false -- 플레이어 캐릭터는 화면에 나오지 않게 (Bob만 나온다)
for _, p in Players:GetPlayers() do
	if p.Character then p.Character:Destroy() end
end

local rng = Random.new(PARAMS.seed)
local old = Workspace:FindFirstChild("ShortScene")
if old then old:Destroy() end
local scene = Instance.new("Folder")
scene.Name = "ShortScene"
scene.Parent = Workspace

Workspace:SetAttribute("ShortPhase", "wait")
Workspace:SetAttribute("ShortKicker", string.format("EXPERIMENT #%d", PARAMS.episode))
Workspace:SetAttribute("ShortTitle", PARAMS.title)
Workspace:SetAttribute("ShortResult", "")
Workspace:SetAttribute("ShortSub", "")
Workspace:SetAttribute("ShortOutro", "Next experiment? Comment below")

-- 실험실 바닥 (밝은 격자 느낌)
local floor = Instance.new("Part")
floor.Name = "Floor"
floor.Anchored = true
floor.Size = Vector3.new(400, 2, 400)
floor.Position = Vector3.new(0, -1, 0)
floor.Color = Color3.fromRGB(52, 58, 70)
floor.Material = Enum.Material.SmoothPlastic
floor.Parent = scene

-- 탑 쌓기
local bricks: { BasePart } = {}
local brickSet: { [BasePart]: boolean } = {}
local start: { [BasePart]: Vector3 } = {}
local b = PARAMS.brick
local function layerSize(layer: number): (number, number)
	if PARAMS.shape == "pyramid" then
		local shrink = math.floor(layer / 2)
		return math.max(1, PARAMS.width - shrink), math.max(1, PARAMS.depth - shrink)
	elseif PARAMS.shape == "wall" then
		return PARAMS.width, 1
	end
	return PARAMS.width, PARAMS.depth
end
for layer = 0, PARAMS.layers - 1 do
	local w, d = layerSize(layer)
	for x = 0, w - 1 do
		for z = 0, d - 1 do
			local p = Instance.new("Part")
			p.Size = b
			p.Anchored = true
			p.TopSurface = Enum.SurfaceType.Smooth
			p.BottomSurface = Enum.SurfaceType.Smooth
			p.Material = Enum.Material.SmoothPlastic
			p.Color = PARAMS.palette[rng:NextInteger(1, #PARAMS.palette)]
			p.Position = Vector3.new((x - (w - 1) / 2) * b.X, b.Y / 2 + layer * b.Y, (z - (d - 1) / 2) * b.Z)
			p.Parent = scene
			table.insert(bricks, p)
			brickSet[p] = true
			start[p] = p.Position
		end
	end
end
local height = PARAMS.layers * b.Y

-- Bob 만들기: 블록 부품 6개 + 얼굴. 처음엔 용접(뻣뻣하게 서 있음), 맞으면 용접을 풀어 래그돌이 된다.
local S = 2 -- 크기 배율
local ang = math.rad(PARAMS.bobAngle)
local w0, d0 = layerSize(0)
local hx, hz = w0 * b.X / 2, d0 * b.Z / 2
-- 이 방향에서 탑 바닥 가장자리까지 거리 (사각형이라 모서리 쪽은 더 멀다)
local c, s = math.abs(math.cos(ang)), math.abs(math.sin(ang))
local half = math.min(if c > 1e-3 then hx / c else math.huge, if s > 1e-3 then hz / s else math.huge)
local bobBase = Vector3.new(math.cos(ang), 0, math.sin(ang)) * (half + PARAMS.bobDistance + 1.2 * S)
local facing = CFrame.lookAt(bobBase, bobBase * 2) -- 탑 반대쪽(바깥)을 본다
local bob = Instance.new("Model")
bob.Name = "Bob"
bob.Parent = scene
local function bobPart(name: string, size: Vector3, offset: Vector3, color: Color3): BasePart
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size * S
	p.CFrame = facing * CFrame.new(offset * S)
	p.Color = color
	p.Material = Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Anchored = true
	p.Parent = bob
	return p
end
local skin = Color3.fromRGB(255, 196, 120)
local coat = Color3.fromRGB(245, 245, 245)
local pants = Color3.fromRGB(45, 52, 74)
local torso = bobPart("Torso", Vector3.new(2, 2, 1), Vector3.new(0, 3, 0), coat)
local head = bobPart("Head", Vector3.new(1.6, 1.6, 1.6), Vector3.new(0, 4.8, 0), skin)
local limbs = {
	bobPart("LeftArm", Vector3.new(1, 2, 1), Vector3.new(-1.5, 3, 0), coat),
	bobPart("RightArm", Vector3.new(1, 2, 1), Vector3.new(1.5, 3, 0), coat),
	bobPart("LeftLeg", Vector3.new(1, 2, 1), Vector3.new(-0.5, 1, 0), pants),
	bobPart("RightLeg", Vector3.new(1, 2, 1), Vector3.new(0.5, 1, 0), pants),
	head,
}
bob.PrimaryPart = torso

-- 얼굴: 앞면에 눈 2개 + 입 (그림 파일 없이 GUI 상자로)
local face = Instance.new("SurfaceGui")
face.Face = Enum.NormalId.Front
face.CanvasSize = Vector2.new(100, 100)
face.Parent = head
local function dot(x: number, y: number, w: number, h: number)
	local f = Instance.new("Frame")
	f.BackgroundColor3 = Color3.fromRGB(30, 30, 30)
	f.BorderSizePixel = 0
	f.Position = UDim2.fromScale(x, y)
	f.Size = UDim2.fromScale(w, h)
	f.Parent = face
end
dot(0.25, 0.3, 0.14, 0.2)
dot(0.61, 0.3, 0.14, 0.2)
dot(0.3, 0.68, 0.4, 0.08)
-- 보안경(실험실 느낌)
local goggles = Instance.new("Frame")
goggles.BackgroundColor3 = Color3.fromRGB(80, 200, 255)
goggles.BackgroundTransparency = 0.55
goggles.BorderSizePixel = 0
goggles.Position = UDim2.fromScale(0.15, 0.24)
goggles.Size = UDim2.fromScale(0.7, 0.32)
goggles.Parent = face

-- 이름표
local tag = Instance.new("BillboardGui")
tag.Size = UDim2.fromOffset(160, 40)
tag.StudsOffset = Vector3.new(0, 2.2 * S, 0)
tag.AlwaysOnTop = true
tag.Parent = head
local tagText = Instance.new("TextLabel")
tagText.Size = UDim2.fromScale(1, 1)
tagText.BackgroundTransparency = 1
tagText.Font = Enum.Font.GothamBlack
tagText.Text = "BOB"
tagText.TextScaled = true
tagText.TextColor3 = Color3.fromRGB(255, 230, 90)
tagText.TextStrokeTransparency = 0
tagText.Parent = tag

-- 관절: 용접(서 있을 때) + 볼 소켓(래그돌일 때)
local welds: { WeldConstraint } = {}
local function joint(limb: BasePart, pivotOffset: Vector3)
	local w = Instance.new("WeldConstraint")
	w.Part0 = torso
	w.Part1 = limb
	w.Parent = torso
	table.insert(welds, w)
	local pivot = facing * CFrame.new(pivotOffset * S)
	local a0 = Instance.new("Attachment")
	a0.CFrame = torso.CFrame:ToObjectSpace(pivot)
	a0.Parent = torso
	local a1 = Instance.new("Attachment")
	a1.CFrame = limb.CFrame:ToObjectSpace(pivot)
	a1.Parent = limb
	local bs = Instance.new("BallSocketConstraint")
	bs.Attachment0 = a0
	bs.Attachment1 = a1
	bs.LimitsEnabled = true
	bs.UpperAngle = 70
	bs.Parent = torso
end
joint(limbs[1], Vector3.new(-1.5, 3.8, 0))
joint(limbs[2], Vector3.new(1.5, 3.8, 0))
joint(limbs[3], Vector3.new(-0.5, 2, 0))
joint(limbs[4], Vector3.new(0.5, 2, 0))
joint(head, Vector3.new(0, 4, 0))

local knocked: string? = nil -- nil = 아직 서 있음, "blast" = 폭발에 날아감, "crushed" = 블록에 맞음
local function ragdoll(cause: string)
	if knocked then return end
	knocked = cause
	for _, w in welds do w.Enabled = false end
	print("BOB_HIT " .. cause)
end
for _, part in bob:GetChildren() do
	if part:IsA("BasePart") then
		part.Touched:Connect(function(hit: BasePart)
			if brickSet[hit] and hit.AssemblyLinearVelocity.Magnitude > 14 then ragdoll("crushed") end
		end)
	end
end

-- 카메라: 탑과 Bob이 함께 보이도록 둘의 가운데를 돈다
local center = Vector3.new(bobBase.X * 0.35, height * 0.45, bobBase.Z * 0.35)
Workspace:SetAttribute("ShortCenter", center)
Workspace:SetAttribute("ShortHeight", height)
Workspace:SetAttribute("ShortSpan", (bobBase.Magnitude + half))

-- 녹화용 클라이언트가 들어올 때까지 기다린다
while #Players:GetPlayers() == 0 do task.wait(0.2) end
task.wait(1.5)

for _, p in bricks do p.Anchored = false end
for _, p in bob:GetChildren() do
	if p:IsA("BasePart") then p.Anchored = false end
end
Workspace:SetAttribute("ShortPhase", "intro")
task.wait(PARAMS.introSeconds)

Workspace:SetAttribute("ShortPhase", "blast")
for _ = 1, PARAMS.blasts do
	local e = Instance.new("Explosion")
	local a = rng:NextNumber(0, math.pi * 2)
	local r = rng:NextNumber(0, math.max(b.X, PARAMS.width * b.X * 0.25))
	e.Position = Vector3.new(math.cos(a) * r, rng:NextNumber(1, height * 0.4), math.sin(a) * r)
	e.BlastRadius = PARAMS.radius
	e.BlastPressure = PARAMS.pressure
	e.DestroyJointRadiusPercent = 0
	e.Hit:Connect(function(part: BasePart)
		if part:IsDescendantOf(bob) then ragdoll("blast") end
	end)
	e.Parent = scene
	task.wait(0.35)
end
task.wait(PARAMS.watchSeconds)

-- 결과
if not knocked and torso.CFrame.UpVector.Y < 0.6 then knocked = "crushed" end -- 맞지 않았어도 쓰러졌으면 실패
local standing = 0
for _, p in bricks do
	if p.Parent and (p.Position - start[p]).Magnitude < 2 then standing += 1 end
end
local resultText = if not knocked then "BOB SURVIVED ✅"
	elseif knocked == "blast" then "BOB GOT BLASTED 💥"
	else "BOB GOT CRUSHED 💀"
Workspace:SetAttribute("ShortResult", resultText)
Workspace:SetAttribute("ShortSub", string.format("%d / %d blocks still standing", standing, #bricks))
print(string.format("SHORT_RESULT bob=%s standing=%d total=%d", knocked or "survived", standing, #bricks))
Workspace:SetAttribute("ShortPhase", "result")
task.wait(PARAMS.resultSeconds)
Workspace:SetAttribute("ShortPhase", "outro")
task.wait(PARAMS.outroSeconds)
Workspace:SetAttribute("ShortPhase", "end")
