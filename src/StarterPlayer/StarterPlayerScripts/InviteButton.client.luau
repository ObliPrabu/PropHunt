-- opens Roblox's own "invite friends" window
local Players = game:GetService("Players")
local SocialService = game:GetService("SocialService")
local player = Players.LocalPlayer

local gui = Instance.new("ScreenGui")
gui.Name = "InviteUI"
gui.ResetOnSpawn = false
gui.DisplayOrder = 2
gui.Parent = player:WaitForChild("PlayerGui")

local button = Instance.new("TextButton")
button.Name = "Invite"
button.AnchorPoint = Vector2.new(0, 0.5)
button.Position = UDim2.new(0, 10, 0.45, 0)
button.Size = UDim2.fromOffset(100, 44)
button.BackgroundColor3 = Color3.fromRGB(50, 170, 90)
button.TextColor3 = Color3.new(1, 1, 1)
button.Font = Enum.Font.FredokaOne
button.TextSize = 20
button.TextWrapped = true
button.Text = "INVITE"
button.Parent = gui
local corner = Instance.new("UICorner")
corner.CornerRadius = UDim.new(0, 12)
corner.Parent = button

local busy = false
button.Activated:Connect(function()
	if busy then return end
	busy = true
	local ok, can = pcall(SocialService.CanSendGameInviteAsync, SocialService, player)
	local shown = ok and can and pcall(SocialService.PromptGameInvite, SocialService, player)
	if not shown then
		button.Text = "Can't invite now"
		task.wait(2)
		button.Text = "INVITE"
	end
	busy = false
end)
