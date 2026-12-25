--!strict
-- 쇼츠 장면: 블록 탑 vs 폭발. ServerScriptService에 Script로 넣는다(roblox-director 에이전트가 넣음).
-- 아래 PARAMS 줄은 scripts/roblox_shoot.py가 실제 값으로 바꾼다.
-- 진행 단계는 workspace의 "ShortPhase" 속성으로 클라이언트(카메라·자막)에 알린다:
--   "wait" → "intro" → "blast" → "result" → "end"
local PARAMS = {--@PARAMS
	seed = 1, shape = "tower", width = 6, depth = 6, layers = 12,
	brick = Vector3.new(4, 2, 4), blasts = 1, radius = 14, pressure = 600000,
	introSeconds = 3, watchSeconds = 6, resultSeconds = 3,
	palette = { Color3.fromRGB(37, 125, 224), Color3.fromRGB(244, 114, 48), Color3.fromRGB(0, 184, 148) },
	title = "Can 432 blocks survive one blast?",
}

local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
Players.CharacterAutoLoads = false -- 캐릭터가 화면에 나오지 않게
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
Workspace:SetAttribute("ShortTitle", PARAMS.title)
Workspace:SetAttribute("ShortResult", "")

-- 바닥
local floor = Instance.new("Part")
floor.Name = "Floor"
floor.Anchored = true
floor.Size = Vector3.new(400, 2, 400)
floor.Position = Vector3.new(0, -1, 0)
floor.Color = Color3.fromRGB(40, 44, 52)
floor.Material = Enum.Material.SmoothPlastic
floor.Parent = scene

-- 블록 쌓기
local bricks: { BasePart } = {}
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
			start[p] = p.Position
		end
	end
end
local height = PARAMS.layers * b.Y
Workspace:SetAttribute("ShortCenter", Vector3.new(0, height / 2, 0))
Workspace:SetAttribute("ShortHeight", height)
Workspace:SetAttribute("ShortCount", #bricks)

-- 플레이어(녹화용 클라이언트)가 들어올 때까지 기다린다
while #Players:GetPlayers() == 0 do task.wait(0.2) end
task.wait(1.5) -- 클라이언트 카메라 스크립트가 준비될 시간

for _, p in bricks do p.Anchored = false end
Workspace:SetAttribute("ShortPhase", "intro")
task.wait(PARAMS.introSeconds)

Workspace:SetAttribute("ShortPhase", "blast")
for i = 1, PARAMS.blasts do
	local e = Instance.new("Explosion")
	local angle = rng:NextNumber(0, math.pi * 2)
	local r = rng:NextNumber(0, math.max(b.X, PARAMS.width * b.X * 0.25))
	e.Position = Vector3.new(math.cos(angle) * r, rng:NextNumber(1, height * 0.4), math.sin(angle) * r)
	e.BlastRadius = PARAMS.radius
	e.BlastPressure = PARAMS.pressure
	e.DestroyJointRadiusPercent = 0
	e.Parent = scene
	task.wait(0.35)
end
task.wait(PARAMS.watchSeconds)

-- 결과: 처음 자리에서 2스터드 넘게 움직이지 않은 블록 = 살아남음
local survived = 0
for _, p in bricks do
	if p.Parent and (p.Position - start[p]).Magnitude < 2 then survived += 1 end
end
local pct = math.floor(survived / #bricks * 100 + 0.5)
Workspace:SetAttribute("ShortResult", string.format("%d / %d survived (%d%%)", survived, #bricks, pct))
print(string.format("SHORT_RESULT survived=%d total=%d pct=%d", survived, #bricks, pct))
Workspace:SetAttribute("ShortPhase", "result")
task.wait(PARAMS.resultSeconds)
Workspace:SetAttribute("ShortPhase", "end")
