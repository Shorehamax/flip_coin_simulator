-- 位置：Workspace.MainCoin.Heads -> CoinLogic
local headsPart = script.Parent
local tailsPart = headsPart.Parent:WaitForChild("Tails")
local coinModel = headsPart.Parent

local clickDetectorHeads = headsPart:WaitForChild("ClickDetector")
local clickDetectorTails = tailsPart:WaitForChild("ClickDetector")

-- 环境引用
local baseplate = workspace:WaitForChild("Baseplate")
local landingArea = workspace:WaitForChild("LandingArea")

-- 配置参数
local JUMP_FORCE = 60        -- 稍微加大了力度，以确保能顶开上方的重量
local SPIN_SPEED = 30       
local HORIZONTAL_SPREAD = 5 
local isFlipping = false

-- ==========================================
-- 核心：智能校准（贴地/堆叠/限位）
-- ==========================================
local function smartFinalize(part, isHeads)
	local targetTails = part.Parent:WaitForChild("Tails") -- 确保操作的是对应的正面和反面

	part.AssemblyLinearVelocity = Vector3.new(0, 0, 0)
	part.AssemblyAngularVelocity = Vector3.new(0, 0, 0)

	local raycastParams = RaycastParams.new()
	raycastParams.FilterDescendantsInstances = {part.Parent, landingArea} 
	raycastParams.FilterType = Enum.RaycastFilterType.Exclude

	local rayOrigin = part.Position + Vector3.new(0, 10, 0)
	local result = workspace:Raycast(rayOrigin, Vector3.new(0, -20, 0), raycastParams)

	if result then
		local finalY = result.Position.Y + 0.15 
		local areaPos = landingArea.Position
		local areaSize = landingArea.Size

		local minX = areaPos.X - (areaSize.X/2) + 0.5
		local maxX = areaPos.X + (areaSize.X/2) - 0.5
		local minZ = areaPos.Z - (areaSize.Z/2) + 0.5
		local maxZ = areaPos.Z + (areaSize.Z/2) - 0.5

		local finalX = math.clamp(part.Position.X, minX, maxX)
		local finalZ = math.clamp(part.Position.Z, minZ, maxZ)

		local currentRotY = part.Orientation.Y
		local finalRotZ = isHeads and 90 or -90

		local finalCFrame = CFrame.new(finalX, finalY, finalZ) * CFrame.Angles(0, math.rad(currentRotY), math.rad(finalRotZ))

		part.CFrame = finalCFrame
		targetTails.CFrame = finalCFrame
	end
end

-- ==========================================
-- 物理唤醒逻辑：让它能顶开上方的硬币
-- ==========================================
local function wakeAndPushNeighbors()
	-- 创建一个探测区域，检测硬币上方 3 个单位内的物体
	local overlapParams = OverlapParams.new()
	overlapParams.FilterDescendantsInstances = {coinModel}
	overlapParams.FilterType = Enum.RaycastFilterType.Exclude -- 排除自己

	-- 使用 GetPartBoundsInRadius 探测上方是否有其他硬币
	local hitParts = workspace:GetPartBoundsInRadius(headsPart.Position + Vector3.new(0, 1, 0), 2.5, overlapParams)

	for _, part in pairs(hitParts) do
		-- 如果探测到的是别的硬币零件
		if (part.Name == "Heads" or part.Name == "Tails") and part.Anchored == true then
			part.Anchored = false -- 立即解除锚定，使其能被“顶飞”

			-- 让被顶开的硬币在 2 秒后自动重新结算（防止它一直处于非锚定状态）
			task.spawn(function()
				task.wait(2)
				local otherHeads = part.Parent:FindFirstChild("Heads")
				if otherHeads then
					-- 简单的重置逻辑，确保被顶飞的硬币也能站稳
					local otherIsHeads = otherHeads.Orientation.Z > 0
					smartFinalize(otherHeads, otherIsHeads)
					otherHeads.Anchored = true
					otherHeads.Parent.Tails.Anchored = true
				end
			end)
		end
	end
end

-- 等待静止
local function waitUntilSettled()
	local timeout = 2.0
	local elapsed = 0
	while elapsed < timeout do
		if headsPart.AssemblyLinearVelocity.Magnitude < 0.2 then
			task.wait(0.1)
			break
		end
		task.wait(0.1)
		elapsed = elapsed + 0.1
	end
end

-- ==========================================
-- 抛硬币主流程
-- ==========================================
local function performFlip(player)
	if isFlipping then return end
	isFlipping = true

	-- 1. 物理激活
	headsPart.Anchored = false
	tailsPart.Anchored = false

	-- [关键修复]：起跳前解除上方一切障碍的锚定
	wakeAndPushNeighbors()
	task.wait(0.02) -- 极短延迟确保物理引擎响应状态切换

	-- 2. 赋予跳跃力
	local randomX = math.random(-HORIZONTAL_SPREAD, HORIZONTAL_SPREAD)
	local randomZ = math.random(-HORIZONTAL_SPREAD, HORIZONTAL_SPREAD)

	headsPart.AssemblyLinearVelocity = Vector3.new(randomX, JUMP_FORCE, randomZ)
	headsPart.AssemblyAngularVelocity = Vector3.new(
		math.random(-SPIN_SPEED, SPIN_SPEED),
		math.random(-5, 5),
		math.random(-SPIN_SPEED, SPIN_SPEED)
	)

	-- 3. 等待过程
	task.wait(0.5)
	waitUntilSettled()

	-- 4. 判定并校准
	local isHeads = (headsPart.Orientation.Z > 0) 
	smartFinalize(headsPart, isHeads)

	-- 5. 再次锁定
	headsPart.Anchored = true
	tailsPart.Anchored = true

	-- 6. 奖励反馈
	if isHeads and player then
		local leaderstats = player:FindFirstChild("leaderstats")
		if leaderstats and leaderstats:FindFirstChild("Coins") then
			leaderstats.Coins.Value = leaderstats.Coins.Value + 1
		end
		print("--- 结果：正面 ---")
	else
		print("--- 结果：反面 ---")
	end

	isFlipping = false
end

-- 绑定点击事件
clickDetectorHeads.MouseClick:Connect(performFlip)
clickDetectorTails.MouseClick:Connect(performFlip)