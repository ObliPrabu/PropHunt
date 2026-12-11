local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local player = Players.LocalPlayer

local gui = Instance.new("ScreenGui")
gui.Name = "PropHuntUI"
gui.ResetOnSpawn = false
gui.Parent = player:WaitForChild("PlayerGui")

local function make(class, props, parent)
	local o = Instance.new(class)
	for k, v in props do o[k] = v end
	o.Parent = parent
	return o
end
local function round(o, r)
	make("UICorner", { CornerRadius = UDim.new(0, r or 8) }, o)
	return o
end
local function label(name, pos, size, color, parent)
	local l = round(make("TextLabel", {
		Name = name, AnchorPoint = Vector2.new(0.5, 0), Position = pos, Size = size,
		BackgroundColor3 = color, BackgroundTransparency = 0.15, TextColor3 = Color3.new(1, 1, 1),
		Font = Enum.Font.FredokaOne, TextScaled = true, ZIndex = 5,
	}, parent or gui))
	make("UIPadding", { PaddingTop = UDim.new(0, 4), PaddingBottom = UDim.new(0, 4), PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8) }, l)
	return l
end
local function button(name, pos, size, color, text, parent)
	return round(make("TextButton", {
		Name = name, AnchorPoint = Vector2.new(0.5, 0.5), Position = pos, Size = size, BackgroundColor3 = color,
		TextColor3 = Color3.new(1, 1, 1), Font = Enum.Font.FredokaOne, TextSize = 22, TextWrapped = true, Text = text, ZIndex = 5,
	}, parent or gui), 12)
end

local blind = make("Frame", { Name = "Blind", Size = UDim2.fromScale(1, 2), Position = UDim2.fromScale(0, -0.5), BackgroundColor3 = Color3.fromRGB(25, 15, 45), Visible = false, ZIndex = 2 }, gui)
local status = label("Status", UDim2.new(0.5, 0, 0, 8), UDim2.new(0.6, 0, 0, 34), Color3.fromRGB(70, 50, 120))
local role = label("Role", UDim2.new(0.5, 0, 0, 48), UDim2.new(0.5, 0, 0, 28), Color3.fromRGB(40, 110, 170))
local toast = label("Toast", UDim2.new(0.5, 0, 0.7, 0), UDim2.new(0.7, 0, 0, 32), Color3.fromRGB(30, 30, 35))
toast.Visible = false

local lock = button("Lock", UDim2.new(1, -70, 0.45, 0), UDim2.fromOffset(110, 52), Color3.fromRGB(230, 140, 40), "LOCK")
lock.Visible = false

local context = RS:WaitForChild("HiderInput")
local action = context:WaitForChild("Lock")
make("InputBinding", { Name = "Button", UIButton = lock }, action)
action.Pressed:Connect(function()
	RS.LockEvent:FireServer()
end)

-- mode vote
local vote = round(make("Frame", { Name = "Vote", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(360, 170), BackgroundColor3 = Color3.fromRGB(45, 30, 80), Visible = false, ZIndex = 4 }, gui), 16)
label("Title", UDim2.new(0.5, 0, 0, 10), UDim2.new(0.9, 0, 0, 34), Color3.fromRGB(70, 50, 120), vote).Text = "Play with infection?"
local normalButton = button("Normal", UDim2.new(0.27, 0, 0.65, 0), UDim2.fromOffset(150, 80), Color3.fromRGB(40, 120, 200), "NORMAL", vote)
local infectButton = button("Infection", UDim2.new(0.73, 0, 0.65, 0), UDim2.fromOffset(150, 80), Color3.fromRGB(70, 160, 60), "INFECTION", vote)
local myVote
normalButton.Activated:Connect(function() myVote = "Normal" RS.VoteEvent:FireServer("Normal") end)
infectButton.Activated:Connect(function() myVote = "Infection" RS.VoteEvent:FireServer("Infection") end)

-- spinning wheel that picks the seeker
local wheel = make("Frame", { Name = "Wheel", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.55), Size = UDim2.fromOffset(280, 280), BackgroundColor3 = Color3.fromRGB(45, 30, 80), Visible = false, ZIndex = 4 }, gui)
round(wheel, 140)
make("UIStroke", { Thickness = 6, Color = Color3.fromRGB(255, 210, 60) }, wheel)
local arrow = make("Frame", { Name = "Arrow", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 5 }, wheel)
round(make("Frame", { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(12, 80), BackgroundColor3 = Color3.fromRGB(255, 80, 80), BorderSizePixel = 0, ZIndex = 5 }, arrow), 6)
local result = label("Result", UDim2.fromScale(0.5, 0.4), UDim2.fromOffset(150, 56), Color3.fromRGB(70, 50, 120), wheel)

RS.SpinEvent.OnClientEvent:Connect(function(names, chosen, userId)
	for _, c in wheel:GetChildren() do
		if c.Name == "Name" then c:Destroy() end
	end
	local labels = {}
	for i, name in names do
		local a = (i - 1) / #names * math.pi * 2
		local l = label("Name", UDim2.new(0.5 + math.sin(a) * 0.37, 0, 0.5 - math.cos(a) * 0.37, -13), UDim2.fromOffset(86, 26), Color3.fromRGB(40, 110, 170), wheel)
		l.ZIndex = 6
		l.Text = name
		labels[i] = l
	end
	result.Text = "Who seeks?"
	arrow.Rotation = 0
	wheel.Visible = true
	local goal = 360 * 6 + (chosen - 1) / #names * 360
	local spin = TweenService:Create(arrow, TweenInfo.new(4.5, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), { Rotation = goal })
	spin:Play()
	spin.Completed:Wait()
	labels[chosen].BackgroundColor3 = Color3.fromRGB(220, 60, 60)
	result.Text = userId == player.UserId and "YOU SEEK!" or "YOU HIDE!"
	task.wait(1.8)
	wheel.Visible = false
end)

-- guns: shoot whatever you point or tap at
local mouse = player:GetMouse()
local function watchTool(tool)
	if (tool.Name ~= "PropGun" and tool.Name ~= "TagBlaster") or tool:GetAttribute("Hooked") then return end
	tool:SetAttribute("Hooked", true)
	tool.Activated:Connect(function()
		mouse.TargetFilter = player.Character
		if not mouse.Target then return end
		if tool.Name == "PropGun" then
			RS.ShootEvent:FireServer(mouse.Target)
		else
			RS.TagEvent:FireServer(mouse.Hit.Position)
		end
	end)
end
local function watchContainer(container)
	container.ChildAdded:Connect(watchTool)
	for _, c in container:GetChildren() do watchTool(c) end
end
local function onCharacter(char)
	watchContainer(char)
	watchContainer(player:WaitForChild("Backpack"))
end
player.CharacterAdded:Connect(onCharacter)
if player.Character then task.spawn(onCharacter, player.Character) end

local toastId = 0
RS.Toast.OnClientEvent:Connect(function(text)
	toastId += 1
	local mine = toastId
	toast.Text = text
	toast.Visible = true
	task.delay(3, function()
		if mine == toastId then toast.Visible = false end
	end)
end)

local function refresh()
	local phase = RS:GetAttribute("Phase") or "Waiting"
	local t = RS:GetAttribute("TimeLeft") or 0
	local left = RS:GetAttribute("HidersLeft") or 0
	local mine = player:GetAttribute("Role")
	local infection = RS:GetAttribute("Mode") == "Infection"
	if phase == "Waiting" then
		status.Text = "Waiting for 2 players..."
	elseif phase == "Break" then
		status.Text = "Next round in " .. t
	elseif phase == "Vote" then
		status.Text = "Vote for the mode! " .. t
	elseif phase == "Spin" then
		status.Text = "Spinning for the seeker..."
	elseif phase == "Hide" then
		status.Text = (infection and "INFECTION - " or "") .. "Hide! " .. t
	else
		status.Text = string.format("%sHunt  %d:%02d  |  Hiders: %d", infection and "INFECTION  " or "", t // 60, t % 60, left)
	end

	vote.Visible = phase == "Vote"
	if phase ~= "Vote" then myVote = nil end
	normalButton.Text = "NORMAL\n" .. (RS:GetAttribute("VotesNormal") or 0) .. (myVote == "Normal" and " (you)" or "")
	infectButton.Text = "INFECTION\n" .. (RS:GetAttribute("VotesInfection") or 0) .. (myVote == "Infection" and " (you)" or "")

	local playing = phase == "Hide" or phase == "Hunt"
	if playing and mine == "Seeker" then
		role.Text = phase == "Hide" and "You are the SEEKER - no peeking!" or ("SEEKER  |  Health " .. (player:GetAttribute("SeekerHP") or 0) .. "  |  Shoot the fake objects")
	elseif playing and mine == "Hider" then
		local wait = math.ceil((player:GetAttribute("NextSwap") or 0) - workspace:GetServerTimeNow())
		if wait > 0 then
			role.Text = "Prop Gun recharging... " .. math.min(wait, 3)
		elseif player:GetAttribute("Disguised") then
			role.Text = "Stay hidden!  (shoot another object to switch)"
		else
			role.Text = "Shoot an object with your Prop Gun"
		end
	else
		role.Text = ""
	end
	role.Visible = role.Text ~= ""
	blind.Visible = phase == "Hide" and mine == "Seeker"

	local canLock = playing and mine == "Hider" and player:GetAttribute("Disguised") == true
	lock.Visible = canLock
	context.Enabled = canLock
	lock.Text = player:GetAttribute("Locked") and "UNLOCK" or "LOCK"
end
while true do
	refresh()
	task.wait(0.2)
end
