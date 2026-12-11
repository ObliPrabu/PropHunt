-- Prop Hunt round manager
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local Debris = game:GetService("Debris")

local HIDE_TIME, HUNT_TIME, BREAK_TIME, VOTE_TIME = 45, 300, 10, 10
local SWAP_COOLDOWN, SHOT_RANGE, SEEKER_SPEED = 3, 70, 24
local TAG_COOLDOWN, TAG_RANGE, WRONG_COST = 0.6, 100, 10

local props = workspace:WaitForChild("Props")
local marks = workspace:WaitForChild("Marks")
Players.RespawnTime = 3

local phase = "Waiting"
local seekers = {} -- player -> true
local hiders = {} -- player -> true while not caught
local votes = {} -- player -> "Normal" / "Infection"
local infection = false
local endReason -- set by an admin: "seekers", "hiders" or "none"
local timeLeft = 0
local nextSeeker -- UserId an admin picked for the next round

local function toast(player, text)
	if player then RS.Toast:FireClient(player, text) else RS.Toast:FireAllClients(text) end
end

local function setPhase(name, seconds)
	phase = name
	RS:SetAttribute("Phase", name)
	RS:SetAttribute("TimeLeft", seconds or 0)
end

local function count(set)
	local n = 0
	for p in set do
		if p.Parent then n += 1 else set[p] = nil end
	end
	return n
end

local function countHiders()
	local n = count(hiders)
	RS:SetAttribute("HidersLeft", n)
	return n
end

local function aliveCharacter(player)
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if hum and root and hum.Health > 0 then return char, hum, root end
	return nil
end

local function disguise(player, prop)
	local char, hum, root = aliveCharacter(player)
	if not char then return end
	local old = char:FindFirstChild("Disguise")
	if old then old:Destroy() end
	root.Anchored = player:GetAttribute("AdminFrozen") == true
	player:SetAttribute("Locked", false)
	for _, d in char:GetDescendants() do
		if d:IsA("BasePart") or d:IsA("Decal") then d.Transparency = 1 end
	end
	hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	hum.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff

	local copy = prop:Clone()
	copy.Name = "Disguise"
	local cf, size = copy:GetBoundingBox()
	local legs = if hum.RigType == Enum.HumanoidRigType.R15 then hum.HipHeight + root.Size.Y / 2 else 3
	local bottom = Vector3.new(root.Position.X, root.Position.Y - legs + 0.05, root.Position.Z)
	copy:PivotTo(copy:GetPivot() + (bottom + Vector3.new(0, size.Y / 2, 0) - cf.Position))
	for _, p in copy:GetDescendants() do
		if p:IsA("BasePart") then
			p.CanCollide = false
			p.CanTouch = false
			p.Massless = true
			local weld = Instance.new("WeldConstraint")
			weld.Part0 = root
			weld.Part1 = p
			weld.Parent = p
			p.Anchored = false
		end
	end
	copy.Parent = char
	player:SetAttribute("Disguised", true)
	toast(player, "You are a " .. prop.Name .. "! Press LOCK to hold still")
end

-- guns are built from parts: a handle and a few pieces welded to it
local GUNS = {
	PropGun = { body = Color3.fromRGB(250, 150, 40), tip = Color3.fromRGB(60, 220, 255), hint = "Shoot an object to turn into it" },
	TagBlaster = { body = Color3.fromRGB(200, 45, 45), tip = Color3.fromRGB(255, 90, 60), hint = "Shoot the hiders" },
}

local function giveGun(player, kind)
	local char, hum = aliveCharacter(player)
	local backpack = player:FindFirstChildOfClass("Backpack")
	if not char or not backpack then return end
	local look = GUNS[kind]
	local tool = Instance.new("Tool")
	tool.Name = kind
	tool.CanBeDropped = false
	tool.ToolTip = look.hint
	local handle = Instance.new("Part")
	handle.Name = "Handle"
	handle.Size = Vector3.new(0.4, 1.1, 0.5)
	handle.Color = Color3.fromRGB(45, 45, 55)
	handle.CanCollide = false
	handle.Massless = true
	handle.Parent = tool
	for _, d in {
		{ Vector3.new(0.7, 0.7, 1.8), look.body, Enum.Material.SmoothPlastic, Vector3.new(0, 0.75, -0.5) },
		{ Vector3.new(0.45, 0.45, 0.8), look.tip, Enum.Material.Neon, Vector3.new(0, 0.75, -1.8) },
		{ Vector3.new(0.8, 0.3, 0.5), Color3.fromRGB(150, 80, 220), Enum.Material.SmoothPlastic, Vector3.new(0, 1.25, -0.2) },
	} do
		local p = Instance.new("Part")
		p.Size = d[1]
		p.Color = d[2]
		p.Material = d[3]
		p.CanCollide = false
		p.Massless = true
		p.CFrame = handle.CFrame * CFrame.new(d[4])
		p.Parent = tool
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = handle
		weld.Part1 = p
		weld.Parent = p
	end
	tool.Parent = backpack
	hum:EquipTool(tool)
end

local function beam(from, to, color)
	local b = Instance.new("Part")
	b.Anchored = true
	b.CanCollide = false
	b.CanQuery = false
	b.Material = Enum.Material.Neon
	b.Color = color
	b.Size = Vector3.new(0.3, 0.3, (to - from).Magnitude)
	b.CFrame = CFrame.lookAt((from + to) / 2, to)
	b.Parent = workspace
	Debris:AddItem(b, 0.15)
end

local function pickMark(name)
	local spots = {}
	for _, m in marks:GetChildren() do
		if m.Name == name then table.insert(spots, m) end
	end
	return spots[math.random(#spots)].Position
end

local function moveTo(player, cframe)
	local char = aliveCharacter(player)
	if not char then return end
	task.spawn(function()
		pcall(player.RequestStreamAroundAsync, player, cframe.Position)
	end)
	char:PivotTo(cframe)
end

local function armSeeker(player)
	local _, hum = aliveCharacter(player)
	if not hum then return end
	hum.WalkSpeed = player:GetAttribute("AdminSpeed") and 40 or SEEKER_SPEED
	giveGun(player, "TagBlaster")
end

local function makeSeeker(player)
	seekers[player] = true
	player:SetAttribute("Role", "Seeker")
	player:SetAttribute("SeekerHP", 100)
end

local function caught(player)
	local _, _, root = aliveCharacter(player)
	local spot = root and root.CFrame
	hiders[player] = nil
	countHiders()
	if infection then
		toast(nil, player.DisplayName .. " was infected!")
		makeSeeker(player)
		task.spawn(function()
			player:LoadCharacter()
			task.wait(0.3)
			if not seekers[player] or phase ~= "Hunt" then return end
			if spot then moveTo(player, spot) end
			armSeeker(player)
		end)
	else
		toast(nil, player.DisplayName .. " was found!")
		player:SetAttribute("Role", "")
		task.spawn(player.LoadCharacter, player)
	end
end

RS.ShootEvent.OnServerEvent:Connect(function(player, target)
	if typeof(target) ~= "Instance" or not target:IsDescendantOf(props) then return end
	if not hiders[player] or (phase ~= "Hide" and phase ~= "Hunt") then return end
	local char, _, root = aliveCharacter(player)
	if not char then return end
	local now = workspace:GetServerTimeNow()
	if not player:GetAttribute("NoCooldown") and now < (player:GetAttribute("NextSwap") or 0) then return end
	local prop = target
	while prop.Parent ~= props do prop = prop.Parent end
	local goal = prop:GetBoundingBox().Position
	if (goal - root.Position).Magnitude > SHOT_RANGE then
		toast(player, "Too far away - get closer")
		return
	end
	player:SetAttribute("NextSwap", player:GetAttribute("NoCooldown") and 0 or now + SWAP_COOLDOWN)
	if phase == "Hide" then beam(root.Position, goal, GUNS.PropGun.tip) end
	disguise(player, prop)
end)

-- the client only says where it aimed; the server does its own raycast
local lastTag = {}
RS.TagEvent.OnServerEvent:Connect(function(player, aim)
	if typeof(aim) ~= "Vector3" or aim ~= aim then return end
	if not seekers[player] or phase ~= "Hunt" then return end
	local char, _, root = aliveCharacter(player)
	if not char or not char:FindFirstChild("TagBlaster") then return end
	if not player:GetAttribute("NoCooldown") and os.clock() - (lastTag[player] or 0) < TAG_COOLDOWN then return end
	lastTag[player] = os.clock()
	local head = char:FindFirstChild("Head") or root
	local offset = aim - head.Position
	if offset.Magnitude < 0.1 or offset.Magnitude > TAG_RANGE then return end
	local ignore = RaycastParams.new()
	ignore.FilterType = Enum.RaycastFilterType.Exclude
	ignore.FilterDescendantsInstances = { char }
	local hit = workspace:Raycast(head.Position, offset.Unit * (offset.Magnitude + 2), ignore)
	beam(head.Position, hit and hit.Position or aim, GUNS.TagBlaster.tip)
	if not hit then return end
	for hider in hiders do
		if hider.Character and hit.Instance:IsDescendantOf(hider.Character) then
			if hider:GetAttribute("AdminGod") then
				toast(player, "That one can't be caught!")
			else
				caught(hider)
			end
			return
		end
	end
	if hit.Instance:IsDescendantOf(props) then
		local prop = hit.Instance
		while prop.Parent ~= props do prop = prop.Parent end
		if player:GetAttribute("AdminGod") then
			toast(player, "Just a " .. prop.Name .. "...")
			return
		end
		local hp = math.max((player:GetAttribute("SeekerHP") or 0) - WRONG_COST, 0)
		player:SetAttribute("SeekerHP", hp)
		toast(player, "Just a " .. prop.Name .. "... -" .. WRONG_COST .. " health")
		if hp == 0 then
			seekers[player] = nil
			player:SetAttribute("Role", "")
			toast(nil, player.DisplayName .. " ran out of health!")
			task.spawn(player.LoadCharacter, player)
		end
	end
end)

local function onCharacter(player, char)
	player:SetAttribute("Disguised", false)
	player:SetAttribute("Locked", false)
	local hum = char:WaitForChild("Humanoid")
	hum.Died:Connect(function()
		if phase ~= "Hide" and phase ~= "Hunt" then return end
		if hiders[player] or seekers[player] then
			hiders[player] = nil
			seekers[player] = nil
			player:SetAttribute("Role", "")
			countHiders()
		end
	end)
end

local function onPlayer(player)
	local stats = Instance.new("Folder")
	stats.Name = "leaderstats"
	local wins = Instance.new("IntValue")
	wins.Name = "Wins"
	wins.Parent = stats
	stats.Parent = player
	player:SetAttribute("Role", "")
	player.CharacterAdded:Connect(function(char) onCharacter(player, char) end)
	if player.Character then task.spawn(onCharacter, player, player.Character) end
end
Players.PlayerAdded:Connect(onPlayer)
for _, p in Players:GetPlayers() do task.spawn(onPlayer, p) end

Players.PlayerRemoving:Connect(function(player)
	hiders[player] = nil
	seekers[player] = nil
	votes[player] = nil
	lastTag[player] = nil
end)

RS.LockEvent.OnServerEvent:Connect(function(player)
	local char, _, root = aliveCharacter(player)
	if not char or not hiders[player] or not player:GetAttribute("Disguised") or player:GetAttribute("AdminFrozen") then return end
	local locked = not player:GetAttribute("Locked")
	root.Anchored = locked
	player:SetAttribute("Locked", locked)
end)

local function tally()
	local normal, infect = 0, 0
	for _, v in votes do
		if v == "Infection" then infect += 1 else normal += 1 end
	end
	RS:SetAttribute("VotesNormal", normal)
	RS:SetAttribute("VotesInfection", infect)
	return normal, infect
end

RS.VoteEvent.OnServerEvent:Connect(function(player, choice)
	if phase ~= "Vote" or (choice ~= "Normal" and choice ~= "Infection") then return end
	votes[player] = choice
	tally()
end)

local function needed()
	return workspace:GetAttribute("DebugMin") or 2
end

local function countdown(name, seconds, shouldStop)
	timeLeft = seconds
	while timeLeft > 0 do
		setPhase(name, timeLeft)
		task.wait(1)
		if shouldStop and shouldStop() then return false end
		if not RS:GetAttribute("TimerFrozen") then timeLeft -= 1 end
	end
	return true
end

local function tooFew()
	return #Players:GetPlayers() < needed()
end

game:GetService("ServerStorage"):WaitForChild("AdminCommand").Event:Connect(function(command, arg)
	local playing = phase == "Hide" or phase == "Hunt"
	if command == "addTime" then
		timeLeft += arg
		RS:SetAttribute("TimeLeft", timeLeft)
	elseif command == "skip" then
		timeLeft = 0
	elseif command == "end" and playing then
		endReason = arg
	elseif command == "nextSeeker" then
		nextSeeker = arg
	end
end)

local function playRound()
	table.clear(seekers)
	table.clear(hiders)
	table.clear(votes)
	endReason = nil

	-- ask everyone which mode to play (a tie or no votes means normal)
	tally()
	if not countdown("Vote", workspace:GetAttribute("DebugVoteTime") or VOTE_TIME, tooFew) then return end
	local normal, infect = tally()
	infection = infect > normal
	RS:SetAttribute("Mode", infection and "Infection" or "Normal")

	local list = Players:GetPlayers()
	if #list == 0 then return end
	-- test hooks: DebugRole = "Hider" or "Seeker" for testing alone
	local debugRole = workspace:GetAttribute("DebugRole")
	local chosen = math.random(#list)
	local picked = nextSeeker and Players:GetPlayerByUserId(nextSeeker)
	nextSeeker = nil
	if picked then chosen = table.find(list, picked) or chosen end
	local seeker = list[chosen]
	if debugRole ~= "Hider" then
		local names = {}
		for i, p in list do names[i] = p.DisplayName end
		setPhase("Spin")
		RS.SpinEvent:FireAllClients(names, chosen, seeker.UserId)
		task.wait(6.5)
		if not seeker.Parent then return end
		makeSeeker(seeker)
	end

	for _, p in Players:GetPlayers() do
		if debugRole == "Hider" or p ~= seeker then
			hiders[p] = true
			p:SetAttribute("Role", "Hider")
			p:SetAttribute("NextSwap", 0)
			moveTo(p, CFrame.new(pickMark("HiderSpawn") + Vector3.new(math.random(-3, 3), 0, math.random(-3, 3))))
			giveGun(p, "PropGun")
		end
	end
	countHiders()

	local function over()
		if endReason then return true end
		if countHiders() == 0 and debugRole ~= "Seeker" then return true end
		if count(seekers) == 0 and debugRole ~= "Hider" then return true end
		return false
	end

	if countdown("Hide", workspace:GetAttribute("DebugHideTime") or HIDE_TIME, over) then
		setPhase("Hunt", HUNT_TIME)
		for p in seekers do
			moveTo(p, CFrame.new(pickMark("SeekerStart")))
			armSeeker(p)
		end
		toast(nil, infection and "The infection is spreading!" or "The seeker is coming!")
		countdown("Hunt", HUNT_TIME, over)
	end

	local winners, message = {}, nil
	if endReason == "none" then
		message = "An admin ended the round"
	elseif endReason == "seekers" or (not endReason and countHiders() == 0) then
		for p in seekers do table.insert(winners, p) end
		message = infection and "Everyone got infected - seekers win!" or "The seeker wins!"
	else
		for p in hiders do table.insert(winners, p) end
		message = "The hiders survived - hiders win!"
	end
	for _, p in winners do
		p.leaderstats.Wins.Value += 1
	end
	toast(nil, message)

	setPhase("Break")
	table.clear(seekers)
	table.clear(hiders)
	for _, p in Players:GetPlayers() do
		p:SetAttribute("Role", "")
		task.spawn(p.LoadCharacter, p)
	end
end

while true do
	if tooFew() then
		setPhase("Waiting")
		task.wait(1)
	elseif countdown("Break", workspace:GetAttribute("DebugBreakTime") or BREAK_TIME, tooFew) then
		playRound()
		task.wait(3)
	end
end
