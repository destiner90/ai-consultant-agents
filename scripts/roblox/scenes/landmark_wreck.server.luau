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
-- U = 크기 배율. 부품 크기는 거의 그대로 두고 건물만 키워서, 클수록 블록 수가 많아진다(배율 2.5면 2천~3천 개).
local U = PARAMS.scale or 2.5
local BUILDERS = {}

function BUILDERS.eiffel()
	local col = Color3.fromRGB(110, 88, 64)
	local M = Enum.Material.Metal
	local H = 120 * U
	local function w(y: number): number return U * (3 + 31 * (1 - y / H) ^ 2.2) end
	local step = 6
	local legT, ringT, braceT = 1.2 + 0.6 * U, 0.5 + 0.35 * U, 0.35 + 0.2 * U
	for y0 = 0, H - step, step do
		local y1 = y0 + step
		local a, b = w(y0), w(y1)
		local c0, c1 = {}, {}
		for _, s in { { 1, 1 }, { -1, 1 }, { -1, -1 }, { 1, -1 } } do
			table.insert(c0, Vector3.new(s[1] * a, y0, s[2] * a))
			table.insert(c1, Vector3.new(s[1] * b, y1, s[2] * b))
		end
		for i = 1, 4 do
			local j = i % 4 + 1
			beam(c0[i], c1[i], if y0 < H / 3 then legT * 1.3 else legT, col, M)
			beam(c1[i], c1[j], ringT, col, M)
			if y0 >= 12 * U then
				-- 면이 넓으면 격자를 더 촘촘하게 (철골 느낌)
				local panels = math.clamp(math.floor(2 * a / 14), 1, 5)
				for k = 0, panels - 1 do
					local u0, u1 = k / panels, (k + 1) / panels
					local p00, p01 = c0[i]:Lerp(c0[j], u0), c0[i]:Lerp(c0[j], u1)
					local p10, p11 = c1[i]:Lerp(c1[j], u0), c1[i]:Lerp(c1[j], u1)
					beam(p00, p11, braceT, col, M)
					beam(p01, p10, braceT, col, M)
				end
			end
		end
	end
	for i = 0, 3 do -- 1층 아치
		local th = i * math.pi / 2
		local f = Vector3.new(math.cos(th), 0, math.sin(th))
		local side = Vector3.new(-f.Z, 0, f.X)
		local d = w(6 * U)
		local prev: Vector3? = nil
		for k = 0, 12 do
			local u = k / 12
			local p = f * d + side * ((u - 0.5) * 2 * d * 0.9) + Vector3.new(0, 6 * U + 8 * U * math.sin(u * math.pi), 0)
			if prev then beam(prev, p, legT, col, M) end
			prev = p
		end
	end
	for _, lv in { 40, 78 } do -- 전망대 바닥
		local y = lv * U
		local half = w(y) + 2 * U
		local n = math.max(2, math.floor(2 * half / 6))
		local cell = 2 * half / n
		for ix = 0, n - 1 do
			for iz = 0, n - 1 do
				block(Vector3.new(cell, 1.6, cell), CFrame.new(-half + cell * (ix + 0.5), y, -half + cell * (iz + 0.5)), col, M)
			end
		end
	end
	block(Vector3.new(7 * U, 6 * U, 7 * U), CFrame.new(0, H + 3 * U, 0), col, M)
	vcyl(Vector3.new(0, H + 12 * U, 0), 12 * U, 1 * U, col, M)
end

local function ringTier(R: number, y0: number, rows: number, rowH: number, thick: number, color: Color3, mat: Enum.Material, bw: number)
	local n = math.max(8, math.floor(2 * math.pi * R / bw))
	for row = 0, rows - 1 do
		for i = 0, n - 1 do
			local th = (i + (row % 2) * 0.5) / n * math.pi * 2
			ringBlock(R, th, y0 + rowH / 2 + row * rowH, Vector3.new(2 * math.pi * R / n * 1.03, rowH, thick), color, mat)
		end
	end
	return n
end

function BUILDERS.pisa()
	local marble = Color3.fromRGB(236, 232, 222)
	local M = Enum.Material.Marble
	local first = #parts + 1
	local R, tierH = 10 * U, 7 * U
	local rowH = tierH / math.max(2, math.floor(tierH / 3.5))
	local rows = math.floor(tierH / rowH + 0.5)
	for tier = 0, 7 do
		local y0 = tier * tierH
		ringTier(R, y0, rows - (if tier > 0 then 1 else 0), rowH, 3, marble, M, 4)
		if tier > 0 then
			local nc = math.floor(2 * math.pi * (R + 2.6 * U) / 4.5)
			for i = 0, nc - 1 do
				local th = i / nc * math.pi * 2
				vcyl(Vector3.new(math.cos(th) * (R + 2.6 * U), y0 + tierH * 0.42, math.sin(th) * (R + 2.6 * U)), tierH * 0.78, 1.2, marble, M)
			end
		end
		ringTier(R + 1.8 * U, y0 + tierH - 0.8, 1, 0.8, 4.4 * U, marble, M, 4.5) -- 발코니
	end
	ringTier(7 * U, 8 * tierH, math.floor(6 * U / 3), 3, 2.4, marble, M, 4) -- 종탑
	vcyl(Vector3.new(0, 8 * tierH + 6 * U + 0.6, 0), 1.2, 15 * U, marble, M)
	local tilt = CFrame.Angles(0, 0, math.rad(-4.5))
	for i = first, #parts do
		local p = parts[i]
		p.CFrame = tilt * p.CFrame
		origin[p] = p.Position
	end
end

function BUILDERS.bigben()
	local stone = Color3.fromRGB(198, 172, 122)
	local L = Enum.Material.Limestone
	local function layer(y: number, half: number, size: number, pillarsOnly: boolean?)
		local n = math.max(2, math.floor(2 * half / size + 0.5))
		local s = 2 * half / n
		for i = 0, n - 1 do
			local t = -half + s * (i + 0.5)
			local edge = i == 0 or i == n - 1
			local keep = not pillarsOnly or edge or i % 3 == 0
			if keep then
				block(Vector3.new(s, 3.5, s), CFrame.new(t, y, half - s / 2), stone, L)
				block(Vector3.new(s, 3.5, s), CFrame.new(t, y, -half + s / 2), stone, L)
			end
			if not edge and keep then
				block(Vector3.new(s, 3.5, s), CFrame.new(half - s / 2, y, t), stone, L)
				block(Vector3.new(s, 3.5, s), CFrame.new(-half + s / 2, y, t), stone, L)
			end
		end
	end
	local body = math.floor(63 * U / 3.5)
	local clockN = math.floor(14 * U / 3.5)
	local bell = math.floor(7 * U / 3.5)
	for k = 0, body - 1 do layer(1.75 + k * 3.5, 8 * U, 4) end
	for k = body, body + clockN - 1 do layer(1.75 + k * 3.5, 9 * U, 4) end
	for k = body + clockN, body + clockN + bell - 1 do layer(1.75 + k * 3.5, 8 * U, 4, true) end
	local topY = (body + clockN + bell) * 3.5
	block(Vector3.new(17 * U, 1.5, 17 * U), CFrame.new(0, topY + 0.75, 0), stone, L)
	local clockY = body * 3.5 + clockN * 1.75
	for i = 0, 3 do
		local th = i * math.pi / 2
		local f = Vector3.new(math.cos(th), 0, math.sin(th))
		local c = f * (9 * U + 0.35)
		c = c + Vector3.new(0, clockY, 0)
		block(Vector3.new(0.5, 12.5 * U, 12.5 * U), CFrame.lookAt(c, c + f) * CFrame.Angles(0, math.pi / 2, 0), Color3.fromRGB(212, 175, 55), Enum.Material.Metal, Enum.PartType.Cylinder)
		local face = c + f * 0.3
		block(Vector3.new(0.5, 11 * U, 11 * U), CFrame.lookAt(face, face + f) * CFrame.Angles(0, math.pi / 2, 0), Color3.fromRGB(250, 245, 225), Enum.Material.SmoothPlastic, Enum.PartType.Cylinder)
		local hand = face + f * 0.4
		block(Vector3.new(0.6 * U, 4.5 * U, 0.3), CFrame.lookAt(hand, hand + f) * CFrame.new(0, 2 * U, 0), Color3.fromRGB(20, 20, 20))
		block(Vector3.new(0.6 * U, 0.3, 3.2 * U), CFrame.lookAt(hand, hand + f) * CFrame.new(1.5 * U, 0, 0) * CFrame.Angles(0, math.pi / 2, 0), Color3.fromRGB(20, 20, 20))
	end
	local roofY = topY + 1.5
	local steps = math.floor(10 * U)
	for k = 0, steps - 1 do
		local side = (15 - k * 1.4 / U) * U
		block(Vector3.new(side, 2.6, side), CFrame.new(0, roofY + 1.3 + k * 2.6, 0), Color3.fromRGB(58, 68, 82), Enum.Material.Slate)
	end
	vcyl(Vector3.new(0, roofY + steps * 2.6 + 3 * U, 0), 6 * U, 1 * U, Color3.fromRGB(212, 175, 55), Enum.Material.Metal)
end

function BUILDERS.pyramid()
	local sand = Color3.fromRGB(214, 180, 112)
	local sand2 = Color3.fromRGB(196, 162, 98)
	local cell, h = 6, 4.5
	local base = math.floor(16 * U)
	for k = 0, base - 1 do
		local n = base - k
		local half = n * cell / 2
		for ix = 0, n - 1 do
			for iz = 0, n - 1 do
				local edge = ix == 0 or iz == 0 or ix == n - 1 or iz == n - 1
				if edge or n <= 2 then
					block(Vector3.new(cell, h, cell), CFrame.new(-half + cell * (ix + 0.5), h / 2 + k * h, -half + cell * (iz + 0.5)),
						if (ix + iz + k) % 3 == 0 then sand2 else sand, Enum.Material.Sandstone)
				end
			end
		end
	end
end

function BUILDERS.colosseum()
	local trav = Color3.fromRGB(206, 186, 150)
	local L = Enum.Material.Limestone
	local rx, rz = 52 * U, 42 * U
	local N = math.floor(2 * math.pi * math.sqrt((rx * rx + rz * rz) / 2) / 6)
	local tierH = 12 * U
	local function pt(i: number, y: number, k: number?): Vector3
		local th = i / N * math.pi * 2
		local s = k or 1
		return Vector3.new(math.cos(th) * rx * s, y, math.sin(th) * rz * s)
	end
	local function ruined(i: number): boolean
		local th = i / N * math.pi * 2
		return th > math.pi * 0.2 and th < math.pi * 0.6
	end
	local pillarH = tierH * 0.75
	local stack = math.max(1, math.floor(pillarH / 4))
	for tier = 0, 2 do
		local y0 = tier * tierH
		for i = 0, N - 1 do
			if not (tier == 2 and ruined(i)) then
				for s = 0, stack - 1 do
					local p = pt(i, y0 + pillarH / stack * (s + 0.5))
					block(Vector3.new(3, pillarH / stack, 4), CFrame.lookAt(p, Vector3.new(0, p.Y, 0)), trav, L)
				end
				local a, b = pt(i, y0 + pillarH + (tierH - pillarH) / 2), pt(i + 1, y0 + pillarH + (tierH - pillarH) / 2)
				block(Vector3.new(4, tierH - pillarH, (b - a).Magnitude + 0.4), CFrame.lookAt((a + b) / 2, b), trav, L)
			end
		end
	end
	for row = 0, math.max(0, math.floor(8 * U / 4) - 1) do -- 꼭대기 벽
		for i = 0, N - 1 do
			if not ruined(i) then
				local y = 3 * tierH + 2 + row * 4
				local a, b = pt(i, y), pt(i + 1, y)
				block(Vector3.new(3, 4, (b - a).Magnitude + 0.4), CFrame.lookAt((a + b) / 2, b), trav, L)
			end
		end
	end
	for row = 0, math.floor(12 * U / 4) - 1 do -- 안쪽 관중석 벽
		for i = 0, N - 1, 2 do
			local y = 2 + row * 4
			local a, b = pt(i, y, 0.78), pt(i + 2, y, 0.78)
			block(Vector3.new(6, 4, (b - a).Magnitude + 0.4), CFrame.lookAt((a + b) / 2, b), Color3.fromRGB(190, 170, 136), L)
		end
	end
end

function BUILDERS.tajmahal()
	local white = Color3.fromRGB(242, 240, 234)
	local shade = Color3.fromRGB(214, 210, 200)
	local M = Enum.Material.Marble
	local plinth = 60 * U
	local pn = math.floor(plinth / 10)
	for ix = 0, pn - 1 do
		for iz = 0, pn - 1 do
			local c = plinth / pn
			block(Vector3.new(c, 3, c), CFrame.new(-plinth / 2 + c * (ix + 0.5), 1.5, -plinth / 2 + c * (iz + 0.5)), white, M)
		end
	end
	local half, size, lh = 15 * U, 5, 6
	local layers = math.floor(24 * U / lh)
	local n = math.floor(2 * half / size)
	local s = 2 * half / n
	for k = 0, layers - 1 do
		local y = 3 + lh / 2 + k * lh
		for i = 0, n - 1 do
			local t = -half + s * (i + 0.5)
			local arch = math.abs(t) < half * 0.3 and k < layers * 0.75
			local c = if arch then shade else white
			block(Vector3.new(s, lh, s), CFrame.new(t, y, half - s / 2), c, M)
			block(Vector3.new(s, lh, s), CFrame.new(t, y, -half + s / 2), c, M)
			if i > 0 and i < n - 1 then
				block(Vector3.new(s, lh, s), CFrame.new(half - s / 2, y, t), c, M)
				block(Vector3.new(s, lh, s), CFrame.new(-half + s / 2, y, t), c, M)
			end
		end
	end
	local roof = 3 + layers * lh
	block(Vector3.new(2 * half, 1.5, 2 * half), CFrame.new(0, roof + 0.75, 0), white, M)
	ringTier(9 * U, roof + 1.5, math.floor(4 * U / 3), 3, 2.5, white, M, 4) -- 돔 받침
	local R = 9.5 * U
	local domeY = roof + 1.5 + math.floor(4 * U / 3) * 3
	local rings = math.floor(24 * U / 2.4)
	for k = 0, rings - 1 do
		local t = k / rings
		local r = R * math.sqrt(math.max(0, 1 - t * t)) * (1 + 0.22 * math.sin(math.pi * t))
		local cnt = math.max(6, math.floor(2 * math.pi * r / 3 + 0.5))
		for i = 0, cnt - 1 do
			ringBlock(r, (i + k * 0.5) / cnt * math.pi * 2, domeY + k * 2.4 + 1.2, Vector3.new(2 * math.pi * r / cnt * 1.08, 2.5, 2.4), white, M)
		end
	end
	vcyl(Vector3.new(0, domeY + rings * 2.4 + 3 * U, 0), 6 * U, 0.8 * U, Color3.fromRGB(212, 175, 55), Enum.Material.Metal)
	for _, sgn in { { 1, 1 }, { -1, 1 }, { -1, -1 }, { 1, -1 } } do
		local x, z = sgn[1] * 26 * U, sgn[2] * 26 * U
		local segs = math.floor(36 * U / 6)
		for k = 0, segs - 1 do vcyl(Vector3.new(x, 3 + 3 + k * 6, z), 6, 3.4 * U, white, M) end
		for _, y in { 0.35, 0.7 } do vcyl(Vector3.new(x, 3 + segs * 6 * y, z), 0.8, 5 * U, white, M) end
		block(Vector3.new(4, 4, 4) * U, CFrame.new(x, 3 + segs * 6 + 2 * U, z), white, M, Enum.PartType.Ball)
		block(Vector3.new(6, 6, 6) * U, CFrame.new(sgn[1] * 11 * U, roof + 3 * U, sgn[2] * 11 * U), white, M, Enum.PartType.Ball)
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
local S = 1.4 -- 건물에 비해 작게 (규모감)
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

-- ===== 규모감: 작은 관광객·나무 (건물과 함께 날아간다) =====
local props: { BasePart } = {}
local people: { { BasePart } } = {}
local function prop(sz: Vector3, cf: CFrame, color: Color3, mat: Enum.Material?, shape: Enum.PartType?): BasePart
	local p = staticPart(sz, cf, color, mat or Enum.Material.SmoothPlastic, shape)
	table.insert(props, p)
	return p
end
local shirts = { Color3.fromRGB(230, 70, 70), Color3.fromRGB(60, 130, 230), Color3.fromRGB(250, 200, 60),
	Color3.fromRGB(80, 190, 110), Color3.fromRGB(240, 240, 240), Color3.fromRGB(170, 90, 200) }
local crowd = math.floor(60 + radius * 0.4)
for _ = 1, crowd do
	local a = rng:NextNumber(0, math.pi * 2)
	local d = radius + rng:NextNumber(8, 45)
	local base = Vector3.new(math.cos(a) * d, 0, math.sin(a) * d)
	if (base - bobBase).Magnitude > 12 then
		local yaw = CFrame.Angles(0, rng:NextNumber(0, math.pi * 2), 0)
		local body = prop(Vector3.new(1.3, 2.6, 0.8), CFrame.new(base + Vector3.new(0, 1.3, 0)) * yaw, shirts[rng:NextInteger(1, #shirts)])
		local hd = prop(Vector3.new(0.9, 0.9, 0.9), CFrame.new(base + Vector3.new(0, 3.05, 0)) * yaw, Color3.fromRGB(255, 205, 150))
		table.insert(people, { body, hd })
	end
end
for i = 1, 40 do -- 나무
	local a = i / 40 * math.pi * 2 + rng:NextNumber(-0.05, 0.05)
	local d = radius + rng:NextNumber(55, 90)
	local base = Vector3.new(math.cos(a) * d, 0, math.sin(a) * d)
	if (base - bobBase).Magnitude > 15 then
		local h = rng:NextNumber(6, 10)
		prop(Vector3.new(h, 1.2, 1.2), CFrame.new(base + Vector3.new(0, h / 2, 0)) * CFrame.Angles(0, 0, math.pi / 2), Color3.fromRGB(110, 80, 50), Enum.Material.Wood, Enum.PartType.Cylinder)
		prop(Vector3.one * h * 0.8, CFrame.new(base + Vector3.new(0, h + h * 0.25, 0)), Color3.fromRGB(60, 140, 60), Enum.Material.Grass, Enum.PartType.Ball)
	end
end
-- 바닥에서 올려다보는 시작 장면 위치 (관광객 사이)
local wormA = ang + math.rad(35)
setA("ShortWorm", Vector3.new(math.cos(wormA), 0, math.sin(wormA)) * (radius + 14) + Vector3.new(0, 2.5, 0))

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
	for _, p in props do
		if p.Anchored then
			local d = p.Position - pos
			if Vector3.new(d.X, 0, d.Z).Magnitude < r * 1.15 then
				p.Anchored = false
				p.AssemblyLinearVelocity = (Vector3.new(d.X, 0, d.Z).Unit * 0.8 + Vector3.new(0, 0.9, 0)) * power * 0.6
				p.AssemblyAngularVelocity = Vector3.new(rng:NextNumber(-8, 8), rng:NextNumber(-8, 8), rng:NextNumber(-8, 8))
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
local WS = math.max(1, size / 120) -- 무기 크기 배율 (건물이 크면 무기도 크게)
local PW = math.sqrt(WS) -- 파편 속도 배율
local WEAPONS = {}
function WEAPONS.meteor(target: Vector3, k: number, r: number)
	local m = projectile(Vector3.one * (5 + k * 2.5) * WS, Color3.fromRGB(255, 120, 40), Enum.Material.Neon, Enum.PartType.Ball, true)
	local start = target + Vector3.new(rng:NextNumber(-50, 50), 150 + top * 0.5, rng:NextNumber(-50, 50))
	sound("rbxasset://sounds/Rocket whoosh 01.wav", start, 1.5)
	fly(m, function(t) return start:Lerp(target, t) end, 1.1)
	m:Destroy()
	impact(target, r, (70 + k * 25) * PW)
end
function WEAPONS.rocket(target: Vector3, k: number, r: number)
	raiseArm(true)
	local m = projectile(Vector3.new(1.4, 1.4, 4.5) * WS, Color3.fromRGB(220, 40, 40), Enum.Material.SmoothPlastic, nil, true)
	sound("rbxasset://sounds/Rocket shot.wav", bobHand, 2)
	local mid = (bobHand + target) / 2 + Vector3.new(0, 25 + top * 0.25, 0)
	fly(m, bezier(bobHand, mid, target), 1.0)
	m:Destroy()
	raiseArm(false)
	impact(target, r, (60 + k * 25) * PW)
end
function WEAPONS.wrecking(target: Vector3, k: number, r: number)
	local side = Vector3.new(-bobDir.Z, 0, bobDir.X)
	local ball = projectile(Vector3.one * (10 + k * 3) * WS, Color3.fromRGB(45, 45, 50), Enum.Material.Metal, Enum.PartType.Ball)
	local start = target + side * (radius + 60 * WS) + Vector3.new(0, 60 * WS, 0)
	local ctrl = target + side * (radius * 0.6 + 20) - Vector3.new(0, 15, 0)
	fly(ball, bezier(start, ctrl, target), 1.0)
	impact(target, r, (90 + k * 25) * PW)
	ball:Destroy()
end
function WEAPONS.tnt(target: Vector3, k: number, r: number)
	local t = projectile(Vector3.new(3.5, 3.5, 3.5) * WS, Color3.fromRGB(200, 30, 30), Enum.Material.SmoothPlastic)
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
	impact(target, r, (80 + k * 25) * PW)
end
function WEAPONS.bowling(target: Vector3, k: number, r: number)
	local d = (9 + k * 5) * WS
	local ball = projectile(Vector3.one * d, Color3.fromRGB(30, 30, 110), Enum.Material.Glass, Enum.PartType.Ball)
	local ground = Vector3.new(target.X, d / 2, target.Z)
	local start = bobBase + (ground - bobBase).Unit * 8 + Vector3.new(0, d / 2, 0)
	raiseArm(true)
	sound("rbxasset://sounds/Rocket whoosh 01.wav", start, 1)
	fly(ball, function(t) return start:Lerp(ground, t) end, 1.4)
	raiseArm(false)
	impact(ground, r, (85 + k * 25) * PW)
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
task.spawn(function() -- 관광객이 바깥으로 도망친다
	local t0 = os.clock()
	local starts = {}
	for i, pr in people do starts[i] = { pr[1].CFrame, pr[2].CFrame } end
	while os.clock() - t0 < PARAMS.countdownSeconds + 2 do
		local k = (os.clock() - t0) * 9
		local list, cfs = {}, {}
		for i, pr in people do
			if pr[1].Anchored then
				local flat = Vector3.new(pr[1].Position.X, 0, pr[1].Position.Z)
				local out = if flat.Magnitude > 0.1 then flat.Unit else Vector3.xAxis
				local hop = Vector3.new(0, math.abs(math.sin(k * 0.9 + i)) * 0.6, 0)
				table.insert(list, pr[1]); table.insert(cfs, CFrame.lookAt(starts[i][1].Position + out * k + hop, starts[i][1].Position + out * (k + 1) + hop))
				table.insert(list, pr[2]); table.insert(cfs, CFrame.new(starts[i][2].Position + out * k + hop))
			end
		end
		Workspace:BulkMoveTo(list, cfs, Enum.BulkMoveMode.FireCFrameChanged)
		RunService.Heartbeat:Wait()
	end
end)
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
