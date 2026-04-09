-- 位置：ServerScriptService -> DataManager
local DataStoreService = game:GetService("DataStoreService")
local coinDataStore = DataStoreService:GetDataStore("PlayerCoinData_V2") -- 修改版本号
local Players = game:GetService("Players")
local ServerStorage = game:GetService("ServerStorage")

-- 【数据重置开关】
-- 如果你想清空所有人的数据，把这里改为 true。正常玩改为 false。
local CLEAR_DATA_FOR_ALL = false

-- 给生成的硬币定位
local landingArea = game.Workspace:WaitForChild("LandingArea")
local coinTemplate = ServerStorage:WaitForChild("MainCoin")

-- 生成硬币的函数（复用逻辑）
local function spawnPhysicalCoin()
	local newCoin = coinTemplate:Clone()
	local randomAngle = math.rad(math.random(0, 360))
	local randomDist = math.random(0, 6)
	local spawnPos = Vector3.new(
		landingArea.Position.X + math.cos(randomAngle) * randomDist,
		landingArea.Position.Y + 5,
		landingArea.Position.Z + math.sin(randomAngle) * randomDist
	)
	newCoin:PivotTo(CFrame.new(spawnPos))
	newCoin.Parent = game.Workspace

	-- 确保取消锚定，使其可以掉落
	for _, p in pairs(newCoin:GetDescendants()) do
		if p:IsA("BasePart") then p.Anchored = false end
	end
end

local function setupPlayerData(player)
	-- 创建 leaderstats
	local leaderstats = Instance.new("Folder")
	leaderstats.Name = "leaderstats"
	leaderstats.Parent = player

	local coins = Instance.new("IntValue")
	coins.Name = "Coins"
	coins.Parent = leaderstats

	local boughtCount = Instance.new("IntValue")
	boughtCount.Name = "BoughtCoins"
	boughtCount.Parent = player

	-- 读取或重置逻辑
	local success, data = pcall(function()
		return coinDataStore:GetAsync(tostring(player.UserId))
	end)

	-- 如果开启了清理模式，或者新玩家没数据
	if CLEAR_DATA_FOR_ALL or not (success and data) then
		coins.Value = 0
		boughtCount.Value = 0
		print("数据已初始化/清空 - 玩家: " .. player.Name)
	else
		-- 加载旧数据
		coins.Value = data.Coins or 0
		boughtCount.Value = data.BoughtCoins or 0
		print("已加载数据: Coins=" .. coins.Value .. " Bought=" .. boughtCount.Value)
	end

	-- 【核心增强：场景保存逻辑】
	-- 如果玩家之前买过硬币，在他进场时，我们要把这些硬币“变”出来
	if boughtCount.Value > 0 then
		print("正在为玩家恢复 " .. boughtCount.Value .. " 个硬币...")
		for i = 1, boughtCount.Value do
			spawnPhysicalCoin()
			task.wait(0.1) -- 稍微等待一下，防止瞬间生成太多引起卡顿
		end
	end
end

-- 启动
Players.PlayerAdded:Connect(setupPlayerData)
for _, player in pairs(Players:GetPlayers()) do
	setupPlayerData(player)
end

-- 保存
Players.PlayerRemoving:Connect(function(player)
	pcall(function()
		coinDataStore:SetAsync(tostring(player.UserId), {
			Coins = player.leaderstats.Coins.Value,
			BoughtCoins = player.BoughtCoins.Value
		})
	end)
end)