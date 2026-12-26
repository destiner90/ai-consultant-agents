--!nonstrict
-- 쇼츠 시리즈 "Marble Race League": 색깔 구슬 8개가 블록 도시를 가로지르는 코스를 진짜 물리로 달린다.
-- ServerScriptService에 Script로 넣는다(roblox-director 에이전트). 회차 값은 ReplicatedStorage.ShortParams(JSON).
-- 단계(workspace 속성 ShortPhase): wait → intro → pick → countdown → race → finish → result → outro → end
-- 결과는 출력창에 "SHORT_RESULT {json}" 한 줄로 찍는다 → roblox_shoot.py가 Studio 로그에서 읽어 순위표에 쓴다.
local PARAMS = {--@PARAMS
	seed = 1, race = 1, shot = "", city = "NEW YORK", clockTime = 17.2,
	introSeconds = 3.5, pickSeconds = 3, countdownSeconds = 3, raceMaxSeconds = 34, finishWait = 6,
	resultSeconds = 5, outroSeconds = 2.5,
	title = "Pick your marble! Race 1: New York",
	standings = {},
}

do -- 회차 값: 스크립트는 한 번만 넣어 두고 ShortParams(JSON)만 바꾼다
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
local HttpService = game:GetService("HttpService")
local TextChatService = game:GetService("TextChatService")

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
local trackFolder = Instance.new("Folder")
trackFolder.Name = "Track"
trackFolder.Parent = scene
local cityFolder = Instance.new("Folder")
cityFolder.Name = "City"
cityFolder.Parent = scene
local marbleFolder = Instance.new("Folder")
marbleFolder.Name = "Marbles"
marbleFolder.Parent = scene

local function setA(name: string, value: any)
	Workspace:SetAttribute(name, value)
end
for _, n in { "ShortOrder", "ShortLeader", "ShortWinner", "ShortSub", "ShortTable", "ShortCount" } do setA(n, nil) end
setA("ShortPhase", "wait")
setA("ShortKicker", string.format("RACE %d · %s", PARAMS.race, PARAMS.city))
setA("ShortTitle", PARAMS.title)

-- ===== 빛 =====
Lighting.ClockTime = PARAMS.clockTime
Lighting.GlobalShadows = true
Lighting.Brightness = 2.6
Lighting.EnvironmentDiffuseScale = 1
Lighting.EnvironmentSpecularScale = 1
for _, c in Lighting:GetChildren() do
	if c:IsA("Atmosphere") or c:IsA("BloomEffect") or c:IsA("ColorCorrectionEffect") or c:IsA("SunRaysEffect") or c:IsA("Sky") then c:Destroy() end
end
local atm = Instance.new("Atmosphere")
atm.Density = 0.28
atm.Haze = 1.2
atm.Color = Color3.fromRGB(255, 220, 190)
atm.Decay = Color3.fromRGB(120, 140, 190)
atm.Parent = Lighting
local bloom = Instance.new("BloomEffect")
bloom.Intensity = 0.6
bloom.Size = 30
bloom.Threshold = 1.6
bloom.Parent = Lighting
local cc = Instance.new("ColorCorrectionEffect")
cc.Saturation = 0.18
cc.Contrast = 0.06
cc.Parent = Lighting
local rays = Instance.new("SunRaysEffect")
rays.Intensity = 0.05
rays.Parent = Lighting

local function block(size: Vector3, cf: CFrame, color: Color3, mat: Enum.Material?, parent: Instance?, shape: Enum.PartType?): BasePart
	local p = Instance.new("Part")
	p.Anchored = true
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = mat or Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	if shape then p.Shape = shape end
	p.Parent = parent or trackFolder
	return p
end

-- ===== 코스 =====
-- 출발 → 고층 빌딩을 감고 내려오는 나선(3층) → 도심 계단식 코스(점프·핀 구간) → 결승선. 시드마다 길이·순서가 달라진다.
local TW = 16 -- 트랙 폭 (구슬 지름 2.6)
local FLOOR = Color3.fromRGB(255, 138, 36)
local FLOOR2 = Color3.fromRGB(255, 196, 40)
local WALL = Color3.fromRGB(170, 220, 255)
local cur = Vector3.new(0, 0, 0)
local yaw = 0
local pts = { cur }
local function dirOf(y: number): Vector3 return Vector3.new(math.cos(y), 0, math.sin(y)) end

local function wallPart(size: Vector3, cf: CFrame)
	local w = block(size, cf, WALL, Enum.Material.Glass)
	w.Transparency = 0.45
	return w
end

-- 곧은 구간 한 개. slope>0이면 내리막. 반환: 구간 좌표계 CFrame, 길이
local function seg(len: number, slope: number, width: number, wallL: number, wallR: number, color: Color3?): (CFrame, number)
	local d = dirOf(yaw)
	local a = cur
	local b = cur + d * len - Vector3.new(0, len * math.tan(math.rad(slope)), 0)
	local cf = CFrame.lookAt((a + b) / 2, b)
	local L = (b - a).Magnitude + 1.2
	block(Vector3.new(width, 2, L), cf * CFrame.new(0, -1, 0), color or FLOOR)
	if wallL > 0 then wallPart(Vector3.new(1, wallL + 2, L), cf * CFrame.new(-(width / 2 + 0.5), wallL / 2 - 1, 0)) end
	if wallR > 0 then wallPart(Vector3.new(1, wallR + 2, L), cf * CFrame.new(width / 2 + 0.5, wallR / 2 - 1, 0)) end
	cur = b
	table.insert(pts, b)
	return cf, (b - a).Magnitude
end

local function turn(deg: number, radius: number, slope: number, outerWall: number)
	local n = math.max(3, math.ceil(math.abs(deg) / 10))
	local step = math.rad(deg) / n
	local segLen = math.abs(radius * step)
	for _ = 1, n do
		yaw += step / 2
		if deg > 0 then seg(segLen, slope, TW, outerWall, 3) else seg(segLen, slope, TW, 3, outerWall) end
		yaw += step / 2
	end
end

local function between(p: Vector3, q: Vector3, h: number, thick: number)
	local mid = (p + q) / 2
	wallPart(Vector3.new(thick, h, (q - p).Magnitude + 0.6), CFrame.lookAt(mid, q) * CFrame.new(0, h / 2 - 1, 0))
end

-- 폭이 w0에서 w1로 줄어드는 깔때기 (바닥은 w0 폭, 벽은 비스듬히)
local function funnel(len: number, slope: number, w0: number, w1: number)
	local a = cur
	local cf = seg(len, slope, w0, 0, 0, FLOOR)
	local right = cf.RightVector
	local b = cur
	between(a + right * (w0 / 2 + 0.5), b + right * (w1 / 2 + 0.5), 6, 1)
	between(a - right * (w0 / 2 + 0.5), b - right * (w1 / 2 + 0.5), 6, 1)
end

local pegCount = 0
local function pegField(len: number, slope: number)
	local cf, L = seg(len, slope, TW, 3, 3, FLOOR2)
	local rows = math.floor(L / 5)
	for k = 0, rows - 1 do
		local z = -L / 2 + 3 + k * 5
		local xs = if k % 2 == 0 then { -4, 4 } else { 0 }
		for _, x in xs do
			local peg = block(Vector3.new(4, 1.5, 1.5), cf * CFrame.new(x, 1, z) * CFrame.Angles(0, 0, math.pi / 2),
				Color3.fromRGB(255, 70, 160), Enum.Material.Neon, nil, Enum.PartType.Cylinder)
			peg.Name = "Peg"
			pegCount += 1
		end
	end
end

local function jump()
	-- 오르막 점프대 → 아래쪽 넓은 착지대(높은 벽) → 깔때기로 다시 좁아짐
	seg(9, -12, TW, 3, 3, FLOOR2)
	local kickEnd = cur
	local d = dirOf(yaw)
	cur = kickEnd - d * 6 - Vector3.new(0, 9, 0)
	table.insert(pts, cur)
	seg(38, 5, 26, 10, 10, FLOOR2)
	funnel(14, 4, 26, TW)
end

-- 출발대: 넓고 거의 평평한 받침 + 출입문
local startCF = seg(16, 3, 26, 5, 5, Color3.fromRGB(245, 245, 245))
local gate = block(Vector3.new(26, 4, 1), startCF * CFrame.new(0, 1, -7.4), Color3.fromRGB(230, 40, 40), Enum.Material.Neon)
gate.Name = "Gate"
funnel(12, 4, 26, TW)

-- 나선: 같은 방향(오른쪽)으로 180도씩 돌며 내려온다
local straightLen = rng:NextInteger(70, 90)
local levels = 3
local pegLevel = rng:NextInteger(1, levels)
for lv = 1, levels do
	if lv == pegLevel then
		seg(straightLen * 0.3, 4.5, TW, 3, 3)
		pegField(straightLen * 0.45, 5)
		seg(straightLen * 0.25, 4.5, TW, 3, 3)
	else
		seg(straightLen, 4.5, TW, 3, 3)
	end
	if lv < levels then turn(180, 13, 3, 6) end
end
local spiralEndX = cur.X

-- 도심 계단식 코스: 항상 동쪽(+X)으로 나아가서 코스가 서로 겹치지 않는다
seg(40, 3.5, TW, 3, 3)
local legs = rng:NextInteger(3, 4)
local jumpLeg = rng:NextInteger(1, legs)
local sideSign = if rng:NextNumber() < 0.5 then 1 else -1
for k = 1, legs do
	local s = if k % 2 == 1 then sideSign else -sideSign
	turn(90 * s, 12, 3, 4)
	seg(rng:NextInteger(30, 55), 3.5, TW, 3, 3)
	turn(-90 * s, 12, 3, 4)
	if k == jumpLeg then
		seg(20, 3.5, TW, 3, 3)
		jump()
	else
		seg(rng:NextInteger(40, 70), 3.5, TW, 3, 3)
	end
end
-- 결승 직선 + 결승선 + 멈춤 구역
seg(60, 3, TW, 3, 3)
local finishPos = cur
local finishDir = dirOf(yaw)
local finishIndex = #pts
seg(26, 0.5, TW + 6, 5, 5, Color3.fromRGB(245, 245, 245))
local stopCF = CFrame.lookAt(cur, cur + finishDir)
wallPart(Vector3.new(TW + 8, 7, 1), stopCF * CFrame.new(0, 2.5, -0.5))

-- 전체를 들어 올려 결승 구역이 땅 위 6스터드에 오게 한다
local lift = 6 - finishPos.Y
for _, p in trackFolder:GetChildren() do
	if p:IsA("BasePart") then p.CFrame = p.CFrame + Vector3.new(0, lift, 0) end
end
for i, p in pts do pts[i] = p + Vector3.new(0, lift, 0) end
finishPos += Vector3.new(0, lift, 0)
startCF = startCF + Vector3.new(0, lift, 0)
local startTop = startCF.Position

-- 결승선 체크무늬 + 문
local fcf = CFrame.lookAt(finishPos, finishPos + finishDir)
for i = 0, 7 do
	block(Vector3.new(TW / 8, 0.2, 2), fcf * CFrame.new(-TW / 2 + TW / 16 + i * TW / 8, 0.1, 0),
		if i % 2 == 0 then Color3.new(1, 1, 1) else Color3.new(0.05, 0.05, 0.05))
end
for _, sx in { -1, 1 } do
	block(Vector3.new(2, 22, 2), fcf * CFrame.new(sx * (TW / 2 + 3), 10, 0), Color3.fromRGB(220, 40, 50), Enum.Material.Metal)
end
for i = 0, 11 do
	block(Vector3.new((TW + 8) / 12, 2, 1), fcf * CFrame.new(-(TW + 8) / 2 + (TW + 8) / 24 + i * (TW + 8) / 12, 20, 0),
		if i % 2 == 0 then Color3.new(1, 1, 1) else Color3.new(0.05, 0.05, 0.05))
end

-- 지지 기둥 (공중 트랙이 떠 보이지 않게)
local dense = {}
for i = 1, #pts - 1 do
	local a, b = pts[i], pts[i + 1]
	local n = math.max(1, math.floor((b - a).Magnitude / 6))
	for k = 0, n - 1 do table.insert(dense, a:Lerp(b, k / n)) end
end
table.insert(dense, pts[#pts])
local lastPillar = -1e9
local along = 0
for i = 2, #dense do
	along += (dense[i] - dense[i - 1]).Magnitude
	local p = dense[i]
	if along - lastPillar > 34 and p.X > spiralEndX + 20 and p.Y > 6 then
		lastPillar = along
		block(Vector3.new(1.6, p.Y - 2, 1.6), CFrame.new(p.X, (p.Y - 2) / 2, p.Z), Color3.fromRGB(120, 125, 135), Enum.Material.Metal)
	end
end

-- ===== 도시 =====
local CITY = {
	["NEW YORK"] = { Color3.fromRGB(196, 160, 120), Color3.fromRGB(150, 150, 160), Color3.fromRGB(110, 120, 140), Color3.fromRGB(220, 210, 190) },
	["TOKYO"] = { Color3.fromRGB(230, 230, 235), Color3.fromRGB(120, 130, 150), Color3.fromRGB(250, 90, 120), Color3.fromRGB(80, 90, 110) },
	["PARIS"] = { Color3.fromRGB(235, 220, 190), Color3.fromRGB(210, 195, 165), Color3.fromRGB(120, 130, 150), Color3.fromRGB(240, 235, 220) },
	["LONDON"] = { Color3.fromRGB(170, 110, 90), Color3.fromRGB(200, 190, 175), Color3.fromRGB(90, 95, 110), Color3.fromRGB(150, 70, 60) },
	["DUBAI"] = { Color3.fromRGB(220, 200, 160), Color3.fromRGB(180, 200, 220), Color3.fromRGB(240, 240, 245), Color3.fromRGB(150, 170, 190) },
}
local pal = CITY[PARAMS.city] or CITY["NEW YORK"]
local GLASS = Color3.fromRGB(120, 170, 220)
block(Vector3.new(1600, 2, 1600), CFrame.new(0, -1, 0), Color3.fromRGB(70, 72, 78), Enum.Material.Asphalt, cityFolder)

local minX, maxX, minZ, maxZ = math.huge, -math.huge, math.huge, -math.huge
for _, p in dense do
	minX, maxX = math.min(minX, p.X), math.max(maxX, p.X)
	minZ, maxZ = math.min(minZ, p.Z), math.max(maxZ, p.Z)
end
local center = Vector3.new((minX + maxX) / 2, 0, (minZ + maxZ) / 2)
local span = math.max(maxX - minX, maxZ - minZ)

local function nearTrack(x: number, z: number, r: number): boolean
	for i = 1, #dense, 2 do
		local p = dense[i]
		if math.abs(p.X - x) < r and math.abs(p.Z - z) < r then return true end
	end
	return false
end

-- 출발 빌딩: 나선이 바깥 벽을 감고 내려온다
local towerH = startTop.Y - 1
local tw = math.max(30, spiralEndX - 10)
local tower = block(Vector3.new(tw, towerH, 22), CFrame.new(spiralEndX / 2, towerH / 2, -(TW / 2 + 12)), pal[3], Enum.Material.Concrete, cityFolder)
tower.Name = "StartTower"
for y = 8, towerH - 4, 9 do
	block(Vector3.new(tw + 0.4, 3, 22.4), CFrame.new(spiralEndX / 2, y, -(TW / 2 + 12)), GLASS, Enum.Material.Glass, cityFolder)
end

local CELL = 46
local placed = 0
for gx = -14, 14 do
	for gz = -14, 14 do
		local x, z = center.X + gx * CELL, center.Z + gz * CELL
		local dist = Vector3.new(x - center.X, 0, z - center.Z).Magnitude
		if dist < span * 0.6 + 380 and not nearTrack(x, z, 30) and placed < 220 then
			if rng:NextNumber() < 0.12 then
				block(Vector3.new(CELL - 10, 0.4, CELL - 10), CFrame.new(x, 0.2, z), Color3.fromRGB(70, 150, 70), Enum.Material.Grass, cityFolder)
				for _ = 1, 3 do
					local tx, tz = x + rng:NextNumber(-12, 12), z + rng:NextNumber(-12, 12)
					block(Vector3.new(1, 5, 1), CFrame.new(tx, 2.5, tz), Color3.fromRGB(110, 80, 50), Enum.Material.Wood, cityFolder)
					block(Vector3.one * 6, CFrame.new(tx, 6.5, tz), Color3.fromRGB(60, 140, 60), Enum.Material.Grass, cityFolder, Enum.PartType.Ball)
				end
			else
				placed += 1
				local w, d = rng:NextInteger(24, 34), rng:NextInteger(24, 34)
				local near = math.clamp(1 - dist / (span * 0.6 + 380), 0, 1)
				local h = rng:NextInteger(30, 70) + near * rng:NextInteger(40, 140)
				local col = pal[rng:NextInteger(1, #pal)]
				local mat = if rng:NextNumber() < 0.5 then Enum.Material.Concrete else Enum.Material.SmoothPlastic
				block(Vector3.new(w, h, d), CFrame.new(x, h / 2, z), col, mat, cityFolder)
				local glassy = rng:NextNumber() < 0.6
				local band = if glassy then 3.2 else 1.2
				for y = 7, h - 4, rng:NextInteger(7, 10) do
					block(Vector3.new(w + 0.4, band, d + 0.4), CFrame.new(x, y, z), if glassy then GLASS else col:Lerp(Color3.new(0, 0, 0), 0.3),
						if glassy then Enum.Material.Glass else Enum.Material.SmoothPlastic, cityFolder)
				end
				if rng:NextNumber() < 0.25 then -- 옥상 물탱크 / 첨탑
					block(Vector3.new(4, 6, 4), CFrame.new(x + w * 0.2, h + 3, z - d * 0.2), Color3.fromRGB(120, 90, 60), Enum.Material.Wood, cityFolder, Enum.PartType.Cylinder)
				end
			end
		end
	end
end
-- 도로 위 노란 택시
for _ = 1, 30 do
	local x, z = center.X + rng:NextNumber(-span, span), center.Z + rng:NextNumber(-span, span)
	if not nearTrack(x, z, 14) then
		local cf = CFrame.new(x, 1.3, z) * CFrame.Angles(0, rng:NextInteger(0, 3) * math.pi / 2, 0)
		block(Vector3.new(4, 1.6, 8), cf, Color3.fromRGB(255, 200, 30), Enum.Material.SmoothPlastic, cityFolder)
		block(Vector3.new(3.6, 1.2, 4), cf * CFrame.new(0, 1.4, 0.4), Color3.fromRGB(40, 50, 60), Enum.Material.Glass, cityFolder)
	end
end
-- 결승선 관중 (울타리 뒤)
local shirts = { Color3.fromRGB(230, 70, 70), Color3.fromRGB(60, 130, 230), Color3.fromRGB(250, 200, 60),
	Color3.fromRGB(80, 190, 110), Color3.fromRGB(240, 240, 240), Color3.fromRGB(170, 90, 200) }
local fright = fcf.RightVector
local people = {}
for _, sx in { -1, 1 } do
	for k = 0, 22 do
		local base = Vector3.new(finishPos.X, 0, finishPos.Z) + fright * sx * (TW / 2 + 9 + rng:NextNumber(0, 6)) + finishDir * (k * 2.2 - 30)
		local body = block(Vector3.new(1.3, 2.6, 0.8), CFrame.lookAt(base + Vector3.new(0, 1.3, 0), Vector3.new(finishPos.X, 1.3, finishPos.Z)), shirts[rng:NextInteger(1, #shirts)], nil, cityFolder)
		local hd = block(Vector3.new(0.9, 0.9, 0.9), CFrame.new(base + Vector3.new(0, 3.05, 0)), Color3.fromRGB(255, 205, 150), nil, cityFolder)
		table.insert(people, { body, hd, base })
	end
end

-- ===== 구슬 =====
local MARBLES = {
	{ "RED", Color3.fromRGB(235, 52, 52) }, { "BLUE", Color3.fromRGB(40, 120, 255) },
	{ "YELLOW", Color3.fromRGB(255, 210, 40) }, { "GREEN", Color3.fromRGB(40, 200, 90) },
	{ "PURPLE", Color3.fromRGB(150, 70, 230) }, { "ORANGE", Color3.fromRGB(255, 130, 30) },
	{ "CYAN", Color3.fromRGB(40, 220, 230) }, { "WHITE", Color3.fromRGB(245, 245, 245) },
}
local lanes = {}
for i = 1, #MARBLES do lanes[i] = i end
for i = #lanes, 2, -1 do -- 출발 위치는 시드로 섞는다 (공정하게)
	local j = rng:NextInteger(1, i)
	lanes[i], lanes[j] = lanes[j], lanes[i]
end
local marbles = {}
for i, m in MARBLES do
	local slot = lanes[i] - 1
	local x = -7.5 + (slot % 4) * 5
	local z = 1.5 + math.floor(slot / 4) * 4.2
	local p = Instance.new("Part")
	p.Name = m[1]
	p.Shape = Enum.PartType.Ball
	p.Size = Vector3.one * 2.6
	p.Color = m[2]
	p.Material = Enum.Material.Glass
	p.Reflectance = 0.15
	p.Transparency = 0.08
	p.CustomPhysicalProperties = PhysicalProperties.new(2.4, 0.22, 0.25, 1, 1)
	p.Anchored = true
	p.CFrame = startCF * CFrame.new(x, 1.3, z)
	p:SetAttribute("Color", m[2])
	p.Parent = marbleFolder
	table.insert(marbles, { name = m[1], part = p, state = "racing", prog = 0, hint = 1, still = 0, time = nil })
end

local cum = { 0 }
for i = 2, #pts do cum[i] = cum[i - 1] + (pts[i] - pts[i - 1]).Magnitude end
local total = cum[finishIndex]
local function project(p: Vector3, hint: number): (number, number, number)
	local best, bi, bt = math.huge, hint, 0
	for i = math.max(1, hint - 3), math.min(#pts - 1, hint + 12) do
		local a, b = pts[i], pts[i + 1]
		local ab = b - a
		local t = math.clamp((p - a):Dot(ab) / math.max(ab:Dot(ab), 1e-6), 0, 1)
		local d = (a + ab * t - p).Magnitude
		if d < best then best, bi, bt = d, i, t end
	end
	return cum[bi] + bt * (cum[bi + 1] - cum[bi]), bi, best
end
local function tangent(i: number): Vector3
	local a, b = pts[math.clamp(i, 1, #pts - 1)], pts[math.clamp(i + 1, 2, #pts)]
	local d = b - a
	return if d.Magnitude > 0.01 then d.Unit else Vector3.xAxis
end

-- 카메라용 정보
setA("ShortStart", startTop)
setA("ShortStartDir", dirOf(0))
setA("ShortFinish", finishPos)
setA("ShortFinishDir", finishDir)
setA("ShortCourseCenter", Vector3.new(center.X, (startTop.Y + finishPos.Y) / 2, center.Z))
setA("ShortCourseSpan", span)
print(string.format("SHORT_COURSE length=%d points=%d pegs=%d parts=%d", math.floor(total), #pts, pegCount, #trackFolder:GetChildren() + #cityFolder:GetChildren()))

-- ===== 진행 =====
while #Players:GetPlayers() == 0 do task.wait(0.2) end
task.wait(1.5) -- 녹화용 카메라가 준비될 시간 (화면은 검다)

local introAt = os.clock()
setA("ShortPhase", "intro")
task.wait(PARAMS.introSeconds)
setA("ShortPhase", "pick")
task.wait(PARAMS.pickSeconds)
setA("ShortPhase", "countdown")
for i = 3, 1, -1 do
	setA("ShortCount", tostring(i))
	task.wait(PARAMS.countdownSeconds / 3)
end
setA("ShortCount", "GO!")
gate:Destroy()
local raceStart = os.clock()
for _, m in marbles do
	m.part.Anchored = false
	pcall(function() m.part:SetNetworkOwner(nil) end)
	m.part.AssemblyLinearVelocity = dirOf(0) * rng:NextNumber(4, 8) + startCF.RightVector * rng:NextNumber(-1.5, 1.5)
end
setA("ShortPhase", "race")
task.delay(0.8, function() setA("ShortCount", nil) end)

local VMAX = 42
local hb = RunService.Heartbeat:Connect(function()
	for _, m in marbles do
		if m.state ~= "out" then
			local v = m.part.AssemblyLinearVelocity
			if v.Magnitude > VMAX then m.part.AssemblyLinearVelocity = v.Unit * VMAX end
		end
	end
end)

local function standings(): { any }
	local list = table.clone(marbles)
	local rank = { finished = 0, racing = 1, out = 2 }
	table.sort(list, function(a, b)
		if a.state ~= b.state then return rank[a.state] < rank[b.state] end
		if a.state == "finished" then return a.time < b.time end
		return a.prog > b.prog
	end)
	return list
end

local firstFinish: number? = nil
local winnerAt: number? = nil
local lastTick = os.clock()
while true do
	task.wait(0.1)
	local now = os.clock()
	local dt = now - lastTick
	lastTick = now
	for _, m in marbles do
		if m.state == "racing" then
			local p = m.part.Position
			local prog, idx, off = project(p, m.hint)
			m.hint = idx
			m.prog = math.max(m.prog, prog)
			if prog >= total - 1 then
				m.state = "finished"
				m.time = now - raceStart
				if not firstFinish then
					firstFinish = now
					winnerAt = now - introAt
					setA("ShortWinner", m.name)
					setA("ShortPhase", "finish")
				end
			elseif off > 22 or p.Y < 2 then
				m.state = "out"
				setA("ShortOut", m.name)
			else
				-- 멈춘 구슬은 코스 방향으로 살짝 민다 (끼임 방지)
				if m.part.AssemblyLinearVelocity.Magnitude < 2 then m.still += dt else m.still = 0 end
				if m.still > 1.2 then
					m.part.AssemblyLinearVelocity = tangent(idx) * 14 + Vector3.new(0, 4, 0)
					m.still = 0
				end
			end
		end
	end
	local st = standings()
	local names = {}
	for _, m in st do table.insert(names, m.name .. ":" .. m.state) end
	setA("ShortOrder", table.concat(names, ","))
	for _, m in st do
		if m.state == "racing" then setA("ShortLeader", m.name); break end
	end
	local racing = 0
	for _, m in marbles do if m.state == "racing" then racing += 1 end end
	if racing == 0 then break end
	if firstFinish and now - firstFinish > PARAMS.finishWait then break end
	if now - raceStart > PARAMS.raceMaxSeconds then break end
end
hb:Disconnect()

local final = standings()
local POINTS = { 10, 8, 6, 5, 4, 3, 2, 1 }
local order, out, times = {}, {}, {}
local season = {}
for _, s in PARAMS.standings do season[s.n] = s.p end
for i, m in final do
	table.insert(order, m.name)
	if m.state == "out" then table.insert(out, m.name) end
	times[m.name] = m.time
	season[m.name] = (season[m.name] or 0) + (if m.state == "out" then 0 else POINTS[i])
end
local winner = final[1]
local second = final[2]
local margin = if winner.time and second and second.time then second.time - winner.time else nil
setA("ShortWinner", winner.name)
setA("ShortSub", if margin and margin < 0.35 then "PHOTO FINISH!" elseif margin then string.format("WINS BY %.1fs", margin) else "WINNER!")
local rows = {}
for _, m in MARBLES do table.insert(rows, { m[1], season[m[1]] or 0 }) end
table.sort(rows, function(a, b) if a[2] ~= b[2] then return a[2] > b[2] end return a[1] < b[1] end)
local tbl = {}
for i = 1, math.min(5, #rows) do table.insert(tbl, rows[i][1] .. " " .. rows[i][2]) end
setA("ShortTable", table.concat(tbl, "|"))
local resultAt = os.clock() - introAt
print("SHORT_RESULT " .. HttpService:JSONEncode({
	shot = PARAMS.shot, race = PARAMS.race, order = order, out = out, times = times,
	winnerAt = winnerAt, resultAt = resultAt, raceSeconds = os.clock() - raceStart, length = math.floor(total),
}))
setA("ShortPhase", "result")
task.spawn(function() -- 관중이 폴짝폴짝
	local t0 = os.clock()
	while os.clock() - t0 < PARAMS.resultSeconds do
		local list, cfs = {}, {}
		for i, pr in people do
			local hop = Vector3.new(0, math.abs(math.sin((os.clock() - t0) * 8 + i)) * 0.8, 0)
			table.insert(list, pr[1]); table.insert(cfs, CFrame.lookAt(pr[3] + Vector3.new(0, 1.3, 0) + hop, Vector3.new(finishPos.X, 1.3, finishPos.Z) + hop))
			table.insert(list, pr[2]); table.insert(cfs, CFrame.new(pr[3] + Vector3.new(0, 3.05, 0) + hop))
		end
		Workspace:BulkMoveTo(list, cfs, Enum.BulkMoveMode.FireCFrameChanged)
		RunService.Heartbeat:Wait()
	end
end)
task.wait(PARAMS.resultSeconds)
setA("ShortPhase", "outro")
task.wait(PARAMS.outroSeconds)
setA("ShortPhase", "end")
