local TweenService = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local player = game:GetService("Players").LocalPlayer
local mouse = player:GetMouse()
local button = script.Parent

local sound = Instance.new("Sound")
sound.SoundId = "rbxassetid://6324790483"
sound.Parent = button

local interactions = ReplicatedStorage:FindFirstChild("UIInteractionsPluginModule")
	or ReplicatedStorage:FindFirstChild("UIInteractionsModule")
local animationModule = interactions and interactions:FindFirstChild("ButtonAnimationModule")
local Animation = animationModule and require(animationModule)

local hoverSize = tonumber(script:WaitForChild("HoverSize").Value) or 1.05
local tweenTime = tonumber(script:WaitForChild("TweenTime").Value) or 0.15
if hoverSize ~= hoverSize then hoverSize = 1.05 end
if tweenTime ~= tweenTime or tweenTime == math.huge then tweenTime = 0.15 end
hoverSize = math.clamp(hoverSize, 1, 1.05)
tweenTime = math.max(0, tweenTime)

local tweenInfo = TweenInfo.new(tweenTime, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
local baseSize = button.Size
local mouseOver = false
local isHover = false
local destroyed = false
local sizeTween
local completedConnection
local connections = {}

local function setStroke(hovered)
	local stroke = button:FindFirstChild("UIStroke")
	local default = stroke and stroke:FindFirstChild("Default")
	local afford = stroke and stroke:FindFirstChild("Afford")
	if default then default.Enabled = not hovered end
	if afford then afford.Enabled = hovered end
end

local function makeHoverSize(size)
	return UDim2.new(
		UDim.new(size.X.Scale * hoverSize, size.X.Offset * hoverSize),
		UDim.new(size.Y.Scale * hoverSize, size.Y.Offset * hoverSize)
	)
end

local function refresh()
	if destroyed then return end
	local hovered = button.Visible == true and (mouseOver or button:GetAttribute("AbilityHotbarHeld") == true)
	if hovered == isHover then return end
	-- Mouse and keyboard share one state. Switching input sources must not
	-- capture the already-enlarged size or restart the sound/tween.
	if hovered and not sizeTween then baseSize = button.Size end
	isHover = hovered
	if completedConnection then completedConnection:Disconnect(); completedConnection = nil end
	if sizeTween then sizeTween:Cancel() end
	local current = TweenService:Create(button, tweenInfo, {Size = if hovered then makeHoverSize(baseSize) else baseSize})
	sizeTween = current
	completedConnection = current.Completed:Connect(function()
		if sizeTween == current then
			sizeTween = nil
			completedConnection:Disconnect(); completedConnection = nil
		end
	end)
	setStroke(hovered)
	current:Play()
	if hovered then
		sound:Play()
	else
		if Animation then Animation(button, mouse.X, mouse.Y) end
		button.ClipsDescendants = false
	end
end

local function connect(signal, callback)
	table.insert(connections, signal:Connect(callback))
end

local function cleanup()
	if destroyed then return end
	destroyed = true
	local resetSize = isHover or sizeTween ~= nil
	for _, connection in connections do connection:Disconnect() end
	table.clear(connections)
	if completedConnection then completedConnection:Disconnect(); completedConnection = nil end
	if sizeTween then sizeTween:Cancel(); sizeTween = nil end
	if resetSize then button.Size = baseSize end
	setStroke(false)
	if sound.Parent then sound:Destroy() end
end

connect(button.MouseEnter, function() mouseOver = true; refresh() end)
connect(button.MouseLeave, function() mouseOver = false; refresh() end)
connect(button:GetAttributeChangedSignal("AbilityHotbarHeld"), refresh)
connect(button:GetPropertyChangedSignal("Visible"), function()
	if not button.Visible then mouseOver = false end
	refresh()
end)
connect(button.Destroying, cleanup)
connect(script.Destroying, cleanup)
refresh()
