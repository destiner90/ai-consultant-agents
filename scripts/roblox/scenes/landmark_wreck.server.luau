--!nonstrict
-- 쇼츠 시리즈 "Bob vs Landmarks": Bob이 유명 건축물(블록으로 직접 만든 모형)을 무기로 부순다.
-- ServerScriptService에 Script로 넣는다(roblox-director 에이전트). PARAMS 표는 roblox_shoot.py가 바꾼다.
-- 단계(workspace 속성 ShortPhase):
--   wait → intro → weapon → countdown → wave1 → wave2 → wave3 → result → outro → end
-- 시간은 모두 PARAMS 값대로 흘러간다: roblox_shoot.py가 같은 값으로 슬로모션 다시보기 구간을 계산한다.
local PARAMS = {--@PARAMS
	seed = 1, landmark = "eiffel", weapon = "meteor", episode = 1,
	bobAngle = 200, clockTime = 14.5,
	introSeconds = 3.5, weaponSeconds = 3, countdownSeconds = 3,
	waveSeconds = { 4, 4, 6 }, resultSeconds = 4, outroSeconds = 3,
	title = "Can Bob destroy the Eiffel Tower?",
	landmarkName = "EIFFEL TOWER", weaponName = "METEOR SHOWER",
}

-- 빠른 촬영: 스크립트는 한 번만 넣어 두고, 회차마다 ReplicatedStorage.ShortParams(JSON)만 바꾼다
do
	local v = game:GetService("ReplicatedStorage"):FindFirstChild("ShortParams")
	if v and v:IsA("StringValue") and v.Value ~= "" then
		local ok, data = pcall(function() return game:GetService("HttpService"):JSONDecode(v.Value) end)
		if ok and type(data) == "table" and type(data.params) == "table" then
			for k, val in data.params do PARAMS[k] = val end
		end
	end
end

local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local Lighting = game:GetService("Lighting")
local RunService = game:GetService("RunService")
local TextChatService = game:GetService("TextChatService")

-- 화면 군더더기 없애기: 플레이어 캐릭터·채팅창
Players.CharacterAutoLoads = false
for _, p in Players:GetPlayers() do
	if p.Character then p.Character:Destroy() end
end
pcall(function()
	local cw = TextChatService:FindFirstChildOfClass("ChatWindowConfiguration")
	if cw then cw.Enabled = false end
	local ci = TextChatService:FindFirstChildOfClass("ChatInputBarConfiguration")
	if ci then ci.Enabled = false end
end)

local rng = Random.new(PARAMS.seed)
local old = Workspace:FindFirstChild("ShortScene")
if old then old:Destroy() end
local scene = Instance.new("Folder")
scene.Name = "ShortScene"
scene.Parent = Workspace
local structure = Instance.new("Folder")
structure.Name = "Landmark"
structure.Parent = scene

local function setA(name: string, value: any)
	Workspace:SetAttribute(name, value)
end
setA("ShortPhase", "wait")
setA("ShortKicker", string.format("BOB vs LANDMARKS #%d", PARAMS.episode))
setA("ShortTitle", PARAMS.title)
setA("ShortWeapon", PARAMS.weaponName)
setA("ShortCount", "")
setA("ShortWave", "")
setA("ShortDestroyed", 0)
setA("ShortResult", "")
setA("ShortSub", "")
setA("ShortOutro", "Which landmark next? Comment below")
setA("ShortShake", 0)

-- 빛·하늘
Lighting.ClockTime = PARAMS.clockTime
Lighting.Brightness = 2.6
Lighting.OutdoorAmbient = Color3.fromRGB(140, 140, 150)
local atm = Lighting:FindFirstChildOfClass("Atmosphere") or Instance.new("Atmosphere")
atm.Density = 0.25
atm.Haze = 1
atm.Color = Color3.fromRGB(200, 215, 235)
atm.Parent = Lighting

-- 땅: 잔디 + 건물 아래 광장
local S_ = Enum.SurfaceType.Smooth
local function staticPart(size: Vector3, cf: CFrame, color: Color3, mat: Enum.Material, shape: Enum.PartType?)
	local p = Instance.new("Part")
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = mat
	p.Anchored = true
	p.TopSurface = S_
	p.BottomSurface = S_
	if shape then p.Shape = shape end
	p.Parent = scene
	return p
end
staticPart(Vector3.new(1200, 2, 1200), CFrame.new(0, -1, 0), Color3.fromRGB(86, 142, 64), Enum.Material.Grass)

-- 부서지는 부품 만들기 도우미
local parts: { BasePart } = {}
local origin: { [BasePart]: Vector3 } = {}
local function block(size: Vector3, cf: CFrame, color: Color3, mat: Enum.Material?, shape: Enum.PartType?): BasePart
	local p = Instance.new("Part")
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = mat or Enum.Material.SmoothPlastic
	p.Anchored = true
	p.TopSurface = S_
	p.BottomSurface = S_
	if shape then p.Shape = shape end
	p.Parent = structure
	table.insert(parts, p)
	origin[p] = p.Position
	return p
end
local function beam(a: Vector3, b: Vector3, thick: number, color: Color3, mat: Enum.Material?): BasePart
	local mid = (a + b) / 2
	local dir = b - a
	local up = if math.abs(dir.Unit.Y) > 0.95 then Vector3.xAxis else Vector3.yAxis
	return block(Vector3.new(thick, thick, dir.Magnitude), CFrame.lookAt(mid, b, up), color, mat)
end
local function vcyl(pos: Vector3, height: number, diameter: number, color: Color3, mat: Enum.Material?): BasePart
	return block(Vector3.new(height, diameter, diameter), CFrame.new(pos) * CFrame.Angles(0, 0, math.pi / 2), color, mat, Enum.PartType.Cylinder)
end
local function ringBlock(r: number, theta: number, y: number, size: Vector3, color: Color3, mat: Enum.Material?, rz: number?): BasePart
	local rr = rz or r
	local pos = Vector3.new(math.cos(theta) * r, y, math.sin(theta) * rr)
	return block(size, CFrame.lookAt(pos, Vector3.new(0, y, 0)), color, mat)
end

-- ===== 건축물 (모두 오래된 공공 건축물을 블록으로 단순화한 모형) =====
local BUILDERS = {}

function BUILDERS.eiffel()
	local col = Color3.fromRGB(110, 88, 64)
	local M = Enum.Material.Metal
	local function w(y: number): number return 3 + 31 * (1 - y / 120) ^ 2.2 end
	local step = 6
	for y0 = 0, 114, step do
		local y1 = y0 + step
		local a, b = w(y0), w(y1)
		local corners0, corners1 = {}, {}
		for _, s in { { 1, 1 }, { -1, 1 }, { -1, -1 }, { 1, -1 } } do
			table.insert(corners0, Vector3.new(s[1] * a, y0, s[2] * a))
			table.insert(corners1, Vector3.new(s[1] * b, y1, s[2] * b))
		end
		for i = 1, 4 do
			local j = i % 4 + 1
			beam(corners0[i], corners1[i], if y0 < 40 then 2.6 else 1.8, col, M) -- 다리
			beam(corners1[i], corners1[j], 1.1, col, M) -- 가로대
			if y0 >= 12 then -- 아래쪽은 아치처럼 비워 둔다
				beam(corners0[i], corners1[j], 0.7, col, M)
				beam(corners0[j], corners1[i], 0.7, col, M)
			end
		end
	end
	-- 아치 (1층 네 면)
	for i = 0, 3 do
		local th = i * math.pi / 2
		local f = Vector3.new(math.cos(th), 0, math.sin(th))
		local side = Vector3.new(-f.Z, 0, f.X)
		local d = w(6)
		local prev: Vector3? = nil
		for k = 0, 6 do
			local u = k / 6
			local p = f * d + side * ((u - 0.5) * 2 * d * 0.9) + Vector3.new(0, 6 + 8 * math.sin(u * math.pi), 0)
			if prev then beam(prev, p, 1.2, col, M) end
			prev = p
		end
	end
	-- 전망대 바닥 2곳
	for _, lv in { { 40, 4 }, { 78, 3 } } do
		local y, n = lv[1], lv[2]
		local half = w(y) + 2
		local cell = 2 * half / n
		for ix = 0, n - 1 do
			for iz = 0, n - 1 do
				block(Vector3.new(cell, 1.6, cell), CFrame.new(-half + cell * (ix + 0.5), y, -half + cell * (iz + 0.5)), col, M)
			end
		end
	end
	block(Vector3.new(7, 6, 7), CFrame.new(0, 123, 0), col, M)
	vcyl(Vector3.new(0, 132, 0), 12, 1, col, M)
end

function BUILDERS.pisa()
	local marble = Color3.fromRGB(236, 232, 222)
	local M = Enum.Material.Marble
	local tilt = CFrame.Angles(0, 0, math.rad(-4.5)) -- 바닥을 축으로 기울인다
	local function place(p: BasePart)
		p.CFrame = tilt * p.CFrame
		origin[p] = p.Position
	end
	local R, tierH = 10, 7
	for tier = 0, 7 do
		local y0 = tier * tierH
		local n = 20
		for row = 0, 1 do
			for i = 0, n - 1 do
				local th = (i + row * 0.5) / n * math.pi * 2
				place(ringBlock(R, th, y0 + 1.75 + row * 3.5, Vector3.new(2 * math.pi * R / n * 1.04, 3.5, 3), marble, M))
			end
		end
		if tier > 0 then
			for i = 0, 15 do
				local th = i / 16 * math.pi * 2
				place(vcyl(Vector3.new(math.cos(th) * (R + 2.6), y0 + 3, math.sin(th) * (R + 2.6)), 5.4, 1.1, marble, M))
			end
		end
		for i = 0, 15 do -- 층마다 둘러진 발코니
			local th = i / 16 * math.pi * 2
			place(ringBlock(R + 1.8, th, y0 + tierH - 0.4, Vector3.new(2 * math.pi * (R + 1.8) / 16 * 1.05, 0.8, 4.4), marble, M))
		end
	end
	local y0 = 8 * tierH -- 종탑
	for row = 0, 1 do
		for i = 0, 13 do
			local th = (i + row * 0.5) / 14 * math.pi * 2
			place(ringBlock(7, th, y0 + 1.5 + row * 3, Vector3.new(2 * math.pi * 7 / 14 * 1.05, 3, 2.4), marble, M))
		end
	end
	place(vcyl(Vector3.new(0, y0 + 6.6, 0), 1.2, 15, marble, M))
end

function BUILDERS.bigben()
	local stone = Color3.fromRGB(198, 172, 122)
	local L = Enum.Material.Limestone
	local function layer(y: number, half: number, size: number, skipMiddle: boolean?)
		local n = math.floor(2 * half / size + 0.5)
		for i = 0, n - 1 do
			local t = -half + size * (i + 0.5)
			for _, pos in { Vector3.new(t, y, half - size / 2), Vector3.new(t, y, -half + size / 2) } do
				if not (skipMiddle and i > 0 and i < n - 1) then block(Vector3.new(size, 3.5, size), CFrame.new(pos), stone, L) end
			end
			if i > 0 and i < n - 1 then
				for _, pos in { Vector3.new(half - size / 2, y, t), Vector3.new(-half + size / 2, y, t) } do
					if not skipMiddle then block(Vector3.new(size, 3.5, size), CFrame.new(pos), stone, L) end
				end
			end
		end
	end
	for k = 0, 17 do layer(1.75 + k * 3.5, 8, 4) end
	for k = 18, 21 do layer(1.75 + k * 3.5, 9, 4.5) end -- 시계 칸(조금 넓다)
	for k = 22, 23 do layer(1.75 + k * 3.5, 8, 4, true) end -- 종루(기둥만)
	block(Vector3.new(17, 1.5, 17), CFrame.new(0, 24 * 3.5 + 0.75, 0), stone, L)
	-- 시계판 4개
	local clockY = 18 * 3.5 + 7
	for i = 0, 3 do
		local th = i * math.pi / 2
		local f = Vector3.new(math.cos(th), 0, math.sin(th))
		local c = f * 9.35 + Vector3.new(0, clockY, 0)
		block(Vector3.new(0.5, 12.5, 12.5), CFrame.lookAt(c, c + f) * CFrame.Angles(0, math.pi / 2, 0), Color3.fromRGB(212, 175, 55), Enum.Material.Metal, Enum.PartType.Cylinder)
		local face = c + f * 0.3
		block(Vector3.new(0.5, 11, 11), CFrame.lookAt(face, face + f) * CFrame.Angles(0, math.pi / 2, 0), Color3.fromRGB(250, 245, 225), Enum.Material.SmoothPlastic, Enum.PartType.Cylinder)
		local hand = face + f * 0.4
		block(Vector3.new(0.6, 4.5, 0.3), CFrame.lookAt(hand, hand + f) * CFrame.new(0, 2, 0), Color3.fromRGB(20, 20, 20))
		block(Vector3.new(0.6, 0.3, 3.2), CFrame.lookAt(hand, hand + f) * CFrame.new(1.5, 0, 0) * CFrame.Angles(0, math.pi / 2, 0), Color3.fromRGB(20, 20, 20))
	end
	-- 뾰족 지붕
	local roofY = 24 * 3.5 + 1.5
	for k = 0, 9 do
		local side = 15 - k * 1.4
		block(Vector3.new(side, 2.6, side), CFrame.new(0, roofY + 1.3 + k * 2.6, 0), Color3.fromRGB(58, 68, 82), Enum.Material.Slate)
	end
	vcyl(Vector3.new(0, roofY + 29, 0), 6, 1, Color3.fromRGB(212, 175, 55), Enum.Material.Metal)
end

function BUILDERS.pyramid()
	local sand = Color3.fromRGB(214, 180, 112)
	local cell, h = 6, 4.5
	for k = 0, 15 do
		local n = 16 - k
		local half = n * cell / 2
		for ix = 0, n - 1 do
			for iz = 0, n - 1 do
				local edge = ix == 0 or iz == 0 or ix == n - 1 or iz == n - 1
				if edge or n <= 2 then
					block(Vector3.new(cell, h, cell), CFrame.new(-half + cell * (ix + 0.5), h / 2 + k * h, -half + cell * (iz + 0.5)), sand, Enum.Material.Sandstone)
				end
			end
		end
	end
end

function BUILDERS.colosseum()
	local trav = Color3.fromRGB(206, 186, 150)
	local L = Enum.Material.Limestone
	local rx, rz, N = 52, 42, 40
	local function pt(i: number, y: number, k: number?): Vector3
		local th = i / N * math.pi * 2
		local s = k or 1
		return Vector3.new(math.cos(th) * rx * s, y, math.sin(th) * rz * s)
	end
	local function ruined(i: number): boolean -- 한쪽 바깥벽이 무너진 실제 모습처럼
		local th = i / N * math.pi * 2
		return th > math.pi * 0.2 and th < math.pi * 0.6
	end
	for tier = 0, 2 do
		local y0 = tier * 12
		for i = 0, N - 1 do
			if not (tier == 2 and ruined(i)) then
				local p = pt(i, y0 + 4.5)
				block(Vector3.new(3, 9, 4), CFrame.lookAt(p, Vector3.new(0, p.Y, 0)), trav, L) -- 기둥
				local a, b = pt(i, y0 + 10.5), pt(i + 1, y0 + 10.5)
				block(Vector3.new(4, 3, (b - a).Magnitude + 0.4), CFrame.lookAt((a + b) / 2, b), trav, L) -- 아치 윗부분
			end
		end
	end
	for i = 0, N - 1 do -- 꼭대기 벽
		if not ruined(i) then
			local a, b = pt(i, 40, 1), pt(i + 1, 40, 1)
			block(Vector3.new(3, 8, (b - a).Magnitude + 0.4), CFrame.lookAt((a + b) / 2, b), trav, L)
		end
	end
	for i = 0, N - 1 do -- 안쪽 관중석 벽
		local a, b = pt(i, 6, 0.78), pt(i + 1, 6, 0.78)
		block(Vector3.new(6, 12, (b - a).Magnitude + 0.4), CFrame.lookAt((a + b) / 2, b), Color3.fromRGB(190, 170, 136), L)
	end
end

function BUILDERS.tajmahal()
	local white = Color3.fromRGB(242, 240, 234)
	local M = Enum.Material.Marble
	for ix = -1, 1 do -- 기단
		for iz = -1, 1 do block(Vector3.new(20, 3, 20), CFrame.new(ix * 20, 1.5, iz * 20), white, M) end
	end
	local half, size = 15, 5
	for k = 0, 3 do -- 본관 벽
		local y = 3 + 3 + k * 6
		for i = 0, 5 do
			local t = -half + size * (i + 0.5)
			local arch = (i == 2 or i == 3) and k < 3
			local c = if arch then Color3.fromRGB(214, 210, 200) else white
			block(Vector3.new(size, 6, size), CFrame.new(t, y, half - size / 2), c, M)
			block(Vector3.new(size, 6, size), CFrame.new(t, y, -half + size / 2), c, M)
			if i > 0 and i < 5 then
				block(Vector3.new(size, 6, size), CFrame.new(half - size / 2, y, t), c, M)
				block(Vector3.new(size, 6, size), CFrame.new(-half + size / 2, y, t), c, M)
			end
		end
	end
	block(Vector3.new(30, 1.5, 30), CFrame.new(0, 27.75, 0), white, M)
	for i = 0, 15 do -- 돔 받침
		ringBlock(9, i / 16 * math.pi * 2, 30.5, Vector3.new(3.8, 4, 2.5), white, M)
	end
	-- 양파 모양 돔
	local R = 9.5
	for k = 0, 9 do
		local t = k / 10
		local r = R * math.sqrt(math.max(0, 1 - t * t)) * (1 + 0.22 * math.sin(math.pi * t))
		local n = math.max(6, math.floor(2 * math.pi * r / 3 + 0.5))
		for i = 0, n - 1 do
			ringBlock(r, (i + k * 0.5) / n * math.pi * 2, 33.5 + k * 2.4, Vector3.new(2 * math.pi * r / n * 1.08, 2.5, 2.4), white, M)
		end
	end
	vcyl(Vector3.new(0, 59, 0), 6, 0.8, Color3.fromRGB(212, 175, 55), Enum.Material.Metal)
	-- 첨탑 4개 + 작은 돔 4개
	for _, s in { { 1, 1 }, { -1, 1 }, { -1, -1 }, { 1, -1 } } do
		local x, z = s[1] * 26, s[2] * 26
		for k = 0, 5 do vcyl(Vector3.new(x, 3 + 3 + k * 6, z), 6, 3.4, white, M) end
		for _, y in { 15, 27 } do vcyl(Vector3.new(x, y, z), 0.8, 5, white, M) end
		block(Vector3.new(4, 4, 4), CFrame.new(x, 40.5, z), white, M, Enum.PartType.Ball)
		block(Vector3.new(6, 6, 6), CFrame.new(s[1] * 11, 31, s[2] * 11), white, M, Enum.PartType.Ball)
	end
end

local build = BUILDERS[PARAMS.landmark] or BUILDERS.eiffel
build()

-- 크기 재기
local top, radius = 0, 0
for _, p in parts do
	top = math.max(top, p.Position.Y + p.Size.Magnitude / 2)
	radius = math.max(radius, Vector3.new(p.Position.X, 0, p.Position.Z).Magnitude)
end
local size = math.max(top, radius * 2)
staticPart(Vector3.new(1, radius * 2 + 30, radius * 2 + 30), CFrame.new(0, 0.05, 0) * CFrame.Angles(0, 0, math.pi / 2), Color3.fromRGB(170, 165, 155), Enum.Material.Concrete, Enum.PartType.Cylinder)

-- ===== Bob (오리지널 캐릭터, 이번 시리즈에서는 부수는 쪽이라 고정해 둔다) =====
local S = 3
local ang = math.rad(PARAMS.bobAngle)
local bobDir = Vector3.new(math.cos(ang), 0, math.sin(ang))
local bobBase = bobDir * (radius + 22 + size * 0.15)
local facing = CFrame.lookAt(bobBase, Vector3.new(0, 0, 0))
local bob = Instance.new("Model")
bob.Name = "Bob"
bob.Parent = scene
local bobParts: { [string]: BasePart } = {}
local bobRest: { [string]: CFrame } = {}
local function bobPart(name: string, sz: Vector3, offset: Vector3, color: Color3): BasePart
	local p = staticPart(sz * S, facing * CFrame.new(offset * S), color, Enum.Material.SmoothPlastic)
	p.Name = name
	p.Parent = bob
	bobParts[name] = p
	bobRest[name] = p.CFrame
	return p
end
local skin, coat, pants = Color3.fromRGB(255, 196, 120), Color3.fromRGB(245, 245, 245), Color3.fromRGB(45, 52, 74)
bobPart("Torso", Vector3.new(2, 2, 1), Vector3.new(0, 3, 0), coat)
local head = bobPart("Head", Vector3.new(1.6, 1.6, 1.6), Vector3.new(0, 4.8, 0), skin)
bobPart("LeftArm", Vector3.new(1, 2, 1), Vector3.new(-1.5, 3, 0), coat)
bobPart("RightArm", Vector3.new(1, 2, 1), Vector3.new(1.5, 3, 0), coat)
bobPart("LeftLeg", Vector3.new(1, 2, 1), Vector3.new(-0.5, 1, 0), pants)
bobPart("RightLeg", Vector3.new(1, 2, 1), Vector3.new(0.5, 1, 0), pants)
bob.PrimaryPart = bobParts.Torso
local function faceOn(normal: Enum.NormalId)
	local face = Instance.new("SurfaceGui")
	face.Face = normal
	face.CanvasSize = Vector2.new(100, 100)
	face.Parent = head
	local function dot(x: number, y: number, w: number, h: number, c: Color3, tr: number?)
		local f = Instance.new("Frame")
		f.BackgroundColor3 = c
		f.BackgroundTransparency = tr or 0
		f.BorderSizePixel = 0
		f.Position = UDim2.fromScale(x, y)
		f.Size = UDim2.fromScale(w, h)
		f.Parent = face
	end
	dot(0.25, 0.3, 0.14, 0.2, Color3.fromRGB(30, 30, 30))
	dot(0.61, 0.3, 0.14, 0.2, Color3.fromRGB(30, 30, 30))
	dot(0.3, 0.68, 0.4, 0.08, Color3.fromRGB(30, 30, 30))
	dot(0.15, 0.24, 0.7, 0.32, Color3.fromRGB(80, 200, 255), 0.55)
end
faceOn(Enum.NormalId.Front)
local tag = Instance.new("BillboardGui")
tag.Size = UDim2.fromOffset(180, 44)
tag.StudsOffset = Vector3.new(0, 1.6 * S, 0)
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

local function raiseArm(on: boolean)
	local rest = bobRest.RightArm
	local shoulder = rest * CFrame.new(0, 1 * S, 0)
	bobParts.RightArm.CFrame = if on then shoulder * CFrame.Angles(math.rad(150), 0, 0) * CFrame.new(0, -1 * S, 0) else rest
end
local function bobHop(times: number)
	for _ = 1, times do
		for _, dy in { 1.2, 2.2, 2.6, 2.2, 1.2, 0 } do
			for name, cf in bobRest do
				bobParts[name].CFrame = CFrame.new(0, dy * S / 3, 0) * cf
			end
			task.wait(0.04)
		end
	end
end

setA("ShortCenter", Vector3.new(0, top * 0.45, 0))
setA("ShortHeight", top)
setA("ShortRadius", radius)
setA("ShortBob", bobBase)
setA("ShortBobDir", bobDir)
setA("ShortBobHead", head.Position)

-- ===== 부수기 =====
local function sound(id: string, at: Vector3, vol: number)
	local holder = Instance.new("Part")
	holder.Anchored = true
	holder.CanCollide = false
	holder.Transparency = 1
	holder.Size = Vector3.one
	holder.Position = at
	holder.Parent = scene
	local s = Instance.new("Sound")
	s.SoundId = id
	s.Volume = vol
	s.RollOffMaxDistance = 2000
	s.Parent = holder
	s:Play()
	task.delay(4, function() holder:Destroy() end)
end

local function impact(pos: Vector3, r: number, power: number)
	local e = Instance.new("Explosion")
	e.Position = pos
	e.BlastRadius = r * 0.6
	e.BlastPressure = 0
	e.DestroyJointRadiusPercent = 0
	e.Parent = scene
	for _, p in parts do
		if p.Anchored then
			local d = p.Position - pos
			local horiz = Vector3.new(d.X, 0, d.Z).Magnitude
			local near = d.Magnitude < r
			if near or (d.Y > -1 and horiz < r * 0.55) then -- 맞은 곳 + 그 위가 무너진다
				p.Anchored = false
				if near then
					local push = (if d.Magnitude > 0.1 then d.Unit else Vector3.yAxis) * power * (1.2 - d.Magnitude / r)
					p.AssemblyLinearVelocity = push + Vector3.new(0, power * 0.35, 0)
					p.AssemblyAngularVelocity = Vector3.new(rng:NextNumber(-4, 4), rng:NextNumber(-4, 4), rng:NextNumber(-4, 4))
				end
			end
		end
	end
	setA("ShortShake", (Workspace:GetAttribute("ShortShake") or 0) + 1)
end

local function pickTarget(yLo: number, yHi: number): Vector3
	local pool = {}
	for _, p in parts do
		if p.Anchored and p.Position.Y >= top * yLo and p.Position.Y <= top * yHi then table.insert(pool, p) end
	end
	if #pool == 0 then return Vector3.new(0, top * (yLo + yHi) / 2, 0) end
	return pool[rng:NextInteger(1, #pool)].Position
end

local function fly(obj: BasePart, path: (number) -> Vector3, dur: number)
	local t0 = os.clock()
	while true do
		local a = math.min(1, (os.clock() - t0) / dur)
		local p = path(a)
		local ahead = path(math.min(1, a + 0.02)) - p
		local flat = math.abs(ahead.Unit.Y) < 0.98
		obj.CFrame = if ahead.Magnitude > 1e-3 and flat then CFrame.lookAt(p, p + ahead) else CFrame.new(p)
		if a >= 1 then break end
		RunService.Heartbeat:Wait()
	end
end
local function bezier(a: Vector3, c: Vector3, b: Vector3): (number) -> Vector3
	return function(t: number)
		return a:Lerp(c, t):Lerp(c:Lerp(b, t), t)
	end
end
local function projectile(sz: Vector3, color: Color3, mat: Enum.Material, shape: Enum.PartType?, fire: boolean?): BasePart
	local p = staticPart(sz, CFrame.new(0, -50, 0), color, mat, shape)
	p.CanCollide = false
	if fire then
		local f = Instance.new("Fire")
		f.Size = sz.X * 1.4
		f.Heat = 12
		f.Parent = p
	end
	return p
end

local bobHand = bobBase + Vector3.new(0, 6 * S, 0)
local WEAPONS = {}
function WEAPONS.meteor(target: Vector3, k: number, r: number)
	local m = projectile(Vector3.one * (5 + k * 2.5), Color3.fromRGB(255, 120, 40), Enum.Material.Neon, Enum.PartType.Ball, true)
	local start = target + Vector3.new(rng:NextNumber(-50, 50), 150 + top * 0.5, rng:NextNumber(-50, 50))
	sound("rbxasset://sounds/Rocket whoosh 01.wav", start, 1.5)
	fly(m, function(t) return start:Lerp(target, t) end, 1.1)
	m:Destroy()
	impact(target, r, 70 + k * 25)
end
function WEAPONS.rocket(target: Vector3, k: number, r: number)
	raiseArm(true)
	local m = projectile(Vector3.new(1.4, 1.4, 4.5), Color3.fromRGB(220, 40, 40), Enum.Material.SmoothPlastic, nil, true)
	sound("rbxasset://sounds/Rocket shot.wav", bobHand, 2)
	local mid = (bobHand + target) / 2 + Vector3.new(0, 25 + top * 0.25, 0)
	fly(m, bezier(bobHand, mid, target), 1.0)
	m:Destroy()
	raiseArm(false)
	impact(target, r, 60 + k * 25)
end
function WEAPONS.wrecking(target: Vector3, k: number, r: number)
	local side = Vector3.new(-bobDir.Z, 0, bobDir.X)
	local ball = projectile(Vector3.one * (10 + k * 3), Color3.fromRGB(45, 45, 50), Enum.Material.Metal, Enum.PartType.Ball)
	local start = target + side * (radius + 60) + Vector3.new(0, 60, 0)
	local ctrl = target + side * (radius * 0.6 + 20) - Vector3.new(0, 15, 0)
	fly(ball, bezier(start, ctrl, target), 1.0)
	impact(target, r, 90 + k * 25)
	ball:Destroy()
end
function WEAPONS.tnt(target: Vector3, k: number, r: number)
	local t = projectile(Vector3.new(3.5, 3.5, 3.5), Color3.fromRGB(200, 30, 30), Enum.Material.SmoothPlastic)
	t.CFrame = CFrame.new(target)
	for _, nface in { Enum.NormalId.Front, Enum.NormalId.Back, Enum.NormalId.Left, Enum.NormalId.Right } do
		local g = Instance.new("SurfaceGui")
		g.Face = nface
		g.Parent = t
		local l = Instance.new("TextLabel")
		l.Size = UDim2.fromScale(1, 1)
		l.BackgroundTransparency = 1
		l.Text = "TNT"
		l.TextScaled = true
		l.Font = Enum.Font.GothamBlack
		l.TextColor3 = Color3.new(1, 1, 1)
		l.Parent = g
	end
	for _ = 1, 3 do
		sound("rbxasset://sounds/electronicpingshort.wav", target, 1)
		t.Color = Color3.fromRGB(255, 240, 240)
		task.wait(0.15)
		t.Color = Color3.fromRGB(200, 30, 30)
		task.wait(0.2)
	end
	t:Destroy()
	impact(target, r, 80 + k * 25)
end
function WEAPONS.bowling(target: Vector3, k: number, r: number)
	local d = 9 + k * 5
	local ball = projectile(Vector3.one * d, Color3.fromRGB(30, 30, 110), Enum.Material.Glass, Enum.PartType.Ball)
	local ground = Vector3.new(target.X, d / 2, target.Z)
	local start = bobBase + (ground - bobBase).Unit * 8 + Vector3.new(0, d / 2, 0)
	raiseArm(true)
	sound("rbxasset://sounds/Rocket whoosh 01.wav", start, 1)
	fly(ball, function(t) return start:Lerp(ground, t) end, 1.4)
	raiseArm(false)
	impact(ground, r, 85 + k * 25)
	ball:Destroy()
end
local weapon = WEAPONS[PARAMS.weapon] or WEAPONS.meteor

-- 공격 3번: 갈수록 세진다. 마지막(FINAL)은 아래쪽을 크게 친다.
local WAVES = {
	{ label = "ATTACK 1/3", hits = 2, lo = 0.45, hi = 0.85, r = 0.16 },
	{ label = "ATTACK 2/3", hits = 3, lo = 0.25, hi = 0.7, r = 0.2 },
	{ label = "FINAL BLAST", hits = 2, lo = 0.05, hi = 0.25, r = 0.5 },
}
if PARAMS.weapon == "bowling" then -- 볼링공은 바닥만 친다
	for _, w in WAVES do w.lo, w.hi = 0, 0.15 end
end

local function destroyedPct(): number
	local moved = 0
	for _, p in parts do
		if p.Parent and (p.Position - origin[p]).Magnitude > 3 then moved += 1 end
	end
	return math.floor(moved / #parts * 100 + 0.5)
end
local counting = false
task.spawn(function()
	while scene.Parent do
		if counting then setA("ShortDestroyed", destroyedPct()) end
		task.wait(0.2)
	end
end)

-- ===== 진행 =====
while #Players:GetPlayers() == 0 do task.wait(0.2) end
task.wait(1.5) -- 녹화용 클라이언트 카메라가 준비될 시간 (이 동안 화면은 검다)

setA("ShortPhase", "intro")
task.wait(PARAMS.introSeconds)
setA("ShortPhase", "weapon")
raiseArm(true)
task.wait(PARAMS.weaponSeconds)
raiseArm(false)
setA("ShortPhase", "countdown")
local cd = PARAMS.countdownSeconds
for i = 3, 1, -1 do
	setA("ShortCount", tostring(i))
	sound("rbxasset://sounds/electronicpingshort.wav", bobBase, 1.5)
	task.wait(cd / 3)
end
setA("ShortCount", "")
counting = true
for k, w in WAVES do
	setA("ShortPhase", "wave" .. k)
	setA("ShortWave", w.label)
	local waveStart = os.clock()
	local r = size * w.r
	if k == 3 then
		task.spawn(weapon, Vector3.new(0, top * 0.08, 0) + bobDir * radius * 0.2, k, r)
		task.delay(0.6, weapon, pickTarget(w.lo, w.hi + 0.3), k, r * 0.7)
	else
		for h = 1, w.hits do
			task.delay((h - 1) * 0.5, weapon, pickTarget(w.lo, w.hi), k, r)
		end
	end
	local remain = PARAMS.waveSeconds[k] - (os.clock() - waveStart)
	if remain > 0 then task.wait(remain) end
end

local pct = destroyedPct()
counting = false
setA("ShortDestroyed", pct)
local grade = if pct >= 90 then "S" elseif pct >= 75 then "A" elseif pct >= 55 then "B" elseif pct >= 35 then "C" else "D"
setA("ShortResult", string.format("%d%% DESTROYED", pct))
setA("ShortSub", string.format("BOB'S GRADE: %s", grade))
print(string.format("SHORT_RESULT landmark=%s weapon=%s destroyed=%d grade=%s parts=%d", PARAMS.landmark, PARAMS.weapon, pct, grade, #parts))
setA("ShortPhase", "result")
if pct >= 55 then task.spawn(bobHop, 3) end
task.wait(PARAMS.resultSeconds)
setA("ShortPhase", "outro")
task.wait(PARAMS.outroSeconds)
setA("ShortPhase", "end")
