--!strict
-- Lobby, map vote and car select, drawn in native GUI.
--
-- The in-race HUD comes from the HTML-first ui/ pipeline; this is a menu flow
-- that has to react to server state on the fly, so it is built here and styled to
-- match: cream cards, brown outlines, the same warm toy palette.
--
-- It renders state and sends requests. Every decision (who wins the vote, when
-- the race starts, who sits where) belongs to Lobby.server.luau.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared") :: Folder
local Config = require(Shared:WaitForChild("Config") :: ModuleScript) :: any

local PHASE_ATTR = "GamePhase"
local ENDS_ATTR = "PhaseEndsAt"

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local remotes = ReplicatedStorage:WaitForChild("Remotes")
local action = remotes:WaitForChild("LobbyAction") :: RemoteEvent

local CREAM = Color3.fromRGB(252, 244, 224)
local CAR_CHIPS = {
	Color3.fromRGB(232, 106, 96),
	Color3.fromRGB(58, 162, 154),
	Color3.fromRGB(250, 190, 80),
}
local BROWN = Color3.fromRGB(92, 62, 42)
local GOLD = Color3.fromRGB(250, 206, 96)
local TEAL = Color3.fromRGB(58, 162, 154)
local CORAL = Color3.fromRGB(232, 106, 96)

local existing = playerGui:FindFirstChild("LobbyUI")
if existing then
	existing:Destroy()
end

local gui = Instance.new("ScreenGui")
gui.Name = "LobbyUI"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.DisplayOrder = 20
gui.Parent = playerGui

local function round(object: GuiObject, radius: number)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, radius)
	corner.Parent = object
end

local function outline(object: GuiObject, color: Color3, thickness: number)
	local stroke = Instance.new("UIStroke")
	stroke.Color = color
	stroke.Thickness = thickness
	stroke.Parent = object
end

local function text(
	parent: Instance,
	label: string,
	size: UDim2,
	textSize: number,
	color: Color3
): TextLabel
	local created = Instance.new("TextLabel")
	created.BackgroundTransparency = 1
	created.Size = size
	created.Font = Enum.Font.FredokaOne
	created.Text = label
	created.TextSize = textSize
	created.TextColor3 = color
	created.TextWrapped = true
	created.Parent = parent
	return created
end

-- Backdrop ----------------------------------------------------------------

local backdrop = Instance.new("Frame")
backdrop.Name = "Backdrop"
backdrop.Size = UDim2.fromScale(1, 1)
backdrop.BackgroundColor3 = Color3.fromRGB(26, 20, 26)
backdrop.BackgroundTransparency = 0.45
backdrop.BorderSizePixel = 0
backdrop.Parent = gui

local panel = Instance.new("Frame")
panel.Name = "Panel"
panel.AnchorPoint = Vector2.new(0.5, 0.5)
panel.Position = UDim2.fromScale(0.5, 0.5)
panel.Size = UDim2.fromOffset(760, 468)
panel.BackgroundColor3 = CREAM
panel.BorderSizePixel = 0
panel.Parent = backdrop
round(panel, 26)
outline(panel, BROWN, 5)

local header = Instance.new("Frame")
header.Name = "Header"
header.Size = UDim2.new(1, 0, 0, 92)
header.BackgroundColor3 = TEAL
header.BorderSizePixel = 0
header.Parent = panel
round(header, 22)
outline(header, BROWN, 5)
text(header, "BEDROOM GRAND PRIX", UDim2.new(1, 0, 0, 56), 44, CREAM).Position =
	UDim2.fromOffset(0, 8)
local subtitle = text(header, "", UDim2.new(1, 0, 0, 30), 20, Color3.fromRGB(226, 244, 226))
subtitle.Position = UDim2.fromOffset(0, 58)

local content = Instance.new("Frame")
content.Name = "Content"
content.Position = UDim2.fromOffset(24, 112)
content.Size = UDim2.new(1, -48, 1, -140)
content.BackgroundTransparency = 1
content.Parent = panel

local footer = Instance.new("Frame")
footer.Name = "Footer"
footer.AnchorPoint = Vector2.new(0.5, 1)
footer.Position = UDim2.new(0.5, 0, 1, -18)
footer.Size = UDim2.new(1, -48, 0, 64)
footer.BackgroundTransparency = 1
footer.Parent = panel

local timerLabel = text(footer, "", UDim2.new(0, 220, 1, 0), 22, BROWN)
timerLabel.TextXAlignment = Enum.TextXAlignment.Left

-- Buttons -----------------------------------------------------------------

local function makeButton(parent: Instance, label: string, width: number): TextButton
	local button = Instance.new("TextButton")
	button.Size = UDim2.fromOffset(width, 64)
	button.BackgroundColor3 = GOLD
	button.BorderSizePixel = 0
	button.Font = Enum.Font.FredokaOne
	button.Text = label
	button.TextSize = 26
	button.TextColor3 = BROWN
	button.AutoButtonColor = true
	button.Parent = parent
	round(button, 18)
	outline(button, BROWN, 4)
	return button
end

local playButton = makeButton(footer, "PLAY", 260)
playButton.AnchorPoint = Vector2.new(1, 0.5)
playButton.Position = UDim2.fromScale(1, 0.5)
playButton.MouseButton1Click:Connect(function()
	action:FireServer("play")
end)

-- Lobby landing content: what the night is and how to drive it.
local landing = Instance.new("Frame")
landing.Name = "Landing"
landing.Size = UDim2.fromScale(1, 1)
landing.BackgroundTransparency = 1
landing.Parent = content

local tagline = text(
	landing,
	"3 LAPS  •  DRIVER + GUNNER  •  ITEMS ON THE TRACK",
	UDim2.new(1, 0, 0, 34),
	22,
	BROWN
)
tagline.Position = UDim2.fromOffset(0, 0)

local steps = { "1  PRESS PLAY", "2  VOTE A MAP", "3  PICK YOUR CAR" }
for index, label in steps do
	local card = Instance.new("Frame")
	card.Size = UDim2.fromOffset(220, 74)
	card.Position = UDim2.fromOffset((index - 1) * 236, 48)
	card.BackgroundColor3 = Color3.fromRGB(255, 252, 244)
	card.BorderSizePixel = 0
	card.Parent = landing
	round(card, 16)
	outline(card, Color3.fromRGB(214, 186, 150), 3)
	local stepLabel = text(card, label, UDim2.fromScale(1, 1), 20, BROWN)
	stepLabel.TextWrapped = false
end

local controls = text(
	landing,
	"W / S throttle  •  A / D steer  •  SHIFT drift  •  E item  •  R reset  •  V camera",
	UDim2.new(1, 0, 0, 30),
	18,
	Color3.fromRGB(132, 104, 80)
)
controls.Font = Enum.Font.Gotham
controls.Position = UDim2.fromOffset(0, 140)

-- Cards -------------------------------------------------------------------

type Card = {
	frame: TextButton,
	title: TextLabel,
	body: TextLabel,
	badge: TextLabel,
	swatch: Frame,
	index: number,
}

local function makeCard(parent: Instance, index: number, width: number): Card
	local frame = Instance.new("TextButton")
	frame.Name = `Card{index}`
	frame.Size = UDim2.fromOffset(width, 212)
	frame.Position = UDim2.fromOffset((index - 1) * (width + 18), 0)
	frame.BackgroundColor3 = Color3.fromRGB(255, 252, 244)
	frame.BorderSizePixel = 0
	frame.Text = ""
	frame.AutoButtonColor = true
	frame.Parent = parent
	round(frame, 20)
	outline(frame, Color3.fromRGB(198, 168, 132), 4)

	-- A colour chip, so each map and car reads as a choice and not a paragraph.
	local swatch = Instance.new("Frame")
	swatch.Size = UDim2.new(1, -24, 0, 10)
	swatch.Position = UDim2.fromOffset(12, 10)
	swatch.BorderSizePixel = 0
	swatch.Parent = frame
	round(swatch, 5)

	local title = text(frame, "", UDim2.new(1, -20, 0, 56), 24, BROWN)
	title.Position = UDim2.fromOffset(10, 24)
	local body = text(frame, "", UDim2.new(1, -24, 0, 90), 18, Color3.fromRGB(120, 94, 72))
	body.Font = Enum.Font.Gotham
	body.Position = UDim2.fromOffset(12, 78)
	local badge = text(frame, "", UDim2.new(1, -24, 0, 34), 22, CORAL)
	badge.Position = UDim2.fromOffset(12, 164)

	return {
		frame = frame,
		title = title,
		body = body,
		badge = badge,
		swatch = swatch,
		index = index,
	}
end

local mapCards: { Card } = {}
local carCards: { Card } = {}
for index = 1, #Config.Maps do
	local card = makeCard(content, index, 220)
	mapCards[index] = card
	card.frame.MouseButton1Click:Connect(function()
		action:FireServer("vote", index)
	end)
end
for index = 1, #Config.Cars do
	local card = makeCard(content, index, 220)
	carCards[index] = card
	card.frame.MouseButton1Click:Connect(function()
		action:FireServer("car", Config.Cars[index].id)
	end)
end

-- Rendering ---------------------------------------------------------------

local function numberAttr(instance: Instance, name: string, fallback: number): number
	local value = instance:GetAttribute(name)
	return if typeof(value) == "number" then value else fallback
end

local function renderMaps()
	local myVote = numberAttr(player, "Vote", 0)
	for index, card in mapCards do
		local map = Config.Maps[index]
		card.frame.Visible = true
		card.swatch.BackgroundColor3 = map.sky
		card.title.Text = map.name
		card.body.Text = map.blurb
		local count = numberAttr(ReplicatedStorage, `VoteCount{index}`, 0)
		local mine = myVote == index
		card.badge.TextColor3 = if mine then TEAL else Color3.fromRGB(150, 126, 104)
		card.badge.Text = if mine then `YOUR VOTE  •  {count}` else `{count} VOTES`
		card.frame.BackgroundColor3 = if mine
			then Color3.fromRGB(240, 252, 246)
			else Color3.fromRGB(255, 252, 244)
	end
	for _, card in carCards do
		card.frame.Visible = false
	end
end

local function renderCars()
	for _, card in mapCards do
		card.frame.Visible = false
	end
	local mine = player:GetAttribute("CarPreset")
	for index, card in carCards do
		local preset = Config.Cars[index]
		card.frame.Visible = true
		card.swatch.BackgroundColor3 = CAR_CHIPS[index] or TEAL
		card.title.Text = preset.name
		card.body.Text = preset.blurb
		local chosen = mine == preset.id
		card.badge.TextColor3 = if chosen then TEAL else Color3.fromRGB(150, 126, 104)
		card.badge.Text = if chosen then "SELECTED" else "TAP TO PICK"
		card.frame.BackgroundColor3 = if chosen
			then Color3.fromRGB(240, 252, 246)
			else Color3.fromRGB(255, 252, 244)
	end
end

local function render()
	local phase = tostring(ReplicatedStorage:GetAttribute(PHASE_ATTR) or "Lobby")
	local racing = phase == "Race" or phase == "Countdown" or phase == "Racing"
	gui.Enabled = not racing
	if racing then
		return
	end

	if phase == "Lobby" then
		backdrop.BackgroundTransparency = 0.55
		panel.Visible = true
		subtitle.Text = "A toy racetrack through a child's bedroom"
		for _, card in mapCards do
			card.frame.Visible = false
		end
		for _, card in carCards do
			card.frame.Visible = false
		end
		landing.Visible = true
		playButton.Visible = true
		timerLabel.Text = ""
		return
	end

	panel.Visible = true
	playButton.Visible = false
	landing.Visible = false

	if phase == "Vote" then
		backdrop.BackgroundTransparency = 0.45
		subtitle.Text = "Vote for tonight's lighting and layout"
		renderMaps()
	elseif phase == "CarSelect" then
		backdrop.BackgroundTransparency = 0.45
		subtitle.Text = "Pick your machine"
		renderCars()
	else
		backdrop.BackgroundTransparency = 0.6
		subtitle.Text = "Get ready"
		timerLabel.Text = ""
	end
end

local function refreshTimer()
	local endsAt = ReplicatedStorage:GetAttribute(ENDS_ATTR)
	if typeof(endsAt) ~= "number" or endsAt <= 0 then
		return
	end
	local remaining = math.max(0, endsAt - Workspace:GetServerTimeNow())
	if timerLabel.Visible then
		local voting = ReplicatedStorage:GetAttribute(PHASE_ATTR) == "Vote"
		timerLabel.Text = string.format(
			"%s %d",
			if voting then "VOTE CLOSES IN" else "STARTS IN",
			math.ceil(remaining)
		)
	end
end

render()
ReplicatedStorage:GetAttributeChangedSignal(PHASE_ATTR):Connect(render)
player:GetAttributeChangedSignal("Vote"):Connect(render)
player:GetAttributeChangedSignal("CarPreset"):Connect(render)
for index = 1, #Config.Maps do
	ReplicatedStorage:GetAttributeChangedSignal(`VoteCount{index}`):Connect(render)
end

local accumulated = 0
RunService.Heartbeat:Connect(function(delta)
	accumulated += delta
	if accumulated < 0.1 then
		return
	end
	accumulated = 0
	refreshTimer()
end)
