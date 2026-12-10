--!strict
-- Lobby, map vote and car select, drawn in native GUI.
--
-- The in-race HUD comes from the HTML-first ui/ pipeline; this is a menu flow
-- that has to react to server state on the fly, so it is built here and styled to
-- match: cream cards, brown outlines, the same warm toy palette.
--
-- It renders state and sends requests. Every decision (who wins the vote, when
-- the race starts, who sits where) belongs to Lobby.server.luau.
--
-- Motion lives here too: cards overshoot in, views cross-fade, a selection lifts
-- its card, and the countdown punches one number at a time. Each animated
-- property has exactly one live tween, keyed by the element and a slot name, so a
-- new animation cancels the old one instead of stacking on it.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared") :: Folder
local Config = require(Shared:WaitForChild("Config") :: ModuleScript) :: any

local PHASE_ATTR = "GamePhase"
local ENDS_ATTR = "PhaseEndsAt"
local RACE_PHASE_ATTR = "RacePhase"
local COUNTDOWN_ATTR = "RaceCountdown"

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
local CARD_EDGE = Color3.fromRGB(198, 168, 132)
local CARD_FACE = Color3.fromRGB(255, 252, 244)
local CARD_PICKED = Color3.fromRGB(240, 252, 246)

-- Easing ---------------------------------------------------------------------

local ENTER = TweenInfo.new(0.42, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
local FADE = TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local POP = TweenInfo.new(0.28, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
local SMOOTH = TweenInfo.new(0.3, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local PUNCH_IN = TweenInfo.new(0.42, Enum.EasingStyle.Back, Enum.EasingDirection.Out)

-- One tween per (element, slot). A second animation on the same slot cancels the
-- first, so hovering a card while it is still entering does not fight it.
local liveTweens: { [Instance]: { [string]: Tween } } = {}

local function tweenTo(
	object: Instance,
	slot: string,
	info: TweenInfo,
	goals: { [string]: any }
): Tween
	local bySlot = liveTweens[object]
	if not bySlot then
		bySlot = {}
		liveTweens[object] = bySlot
	end
	local previous = bySlot[slot]
	if previous then
		previous:Cancel()
	end
	local created = TweenService:Create(object, info, goals :: any)
	bySlot[slot] = created
	created:Play()
	return created
end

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

local function outline(object: GuiObject, color: Color3, thickness: number): UIStroke
	local stroke = Instance.new("UIStroke")
	stroke.Color = color
	stroke.Thickness = thickness
	stroke.Parent = object
	return stroke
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

-- A CanvasGroup fades and slides everything inside it as one object, which is
-- what makes a phase change read as a swap rather than a flicker.
local function canvas(parent: Instance, name: string): CanvasGroup
	local created = Instance.new("CanvasGroup")
	created.Name = name
	created.Size = UDim2.fromScale(1, 1)
	created.Position = UDim2.fromOffset(0, 0)
	created.BackgroundTransparency = 1
	created.GroupTransparency = 1
	created.Visible = false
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
do
	local playScale = Instance.new("UIScale")
	playScale.Name = "PopScale"
	playScale.Parent = playButton
	playButton.MouseEnter:Connect(function()
		tweenTo(playScale, "scale", POP, { Scale = 1.06 })
	end)
	playButton.MouseLeave:Connect(function()
		tweenTo(playScale, "scale", POP, { Scale = 1 })
	end)
	playButton.MouseButton1Down:Connect(function()
		tweenTo(playScale, "scale", FADE, { Scale = 0.96 })
	end)
	playButton.MouseButton1Click:Connect(function()
		tweenTo(playScale, "scale", POP, { Scale = 1.06 })
		action:FireServer("play")
	end)
end

-- Landing view -------------------------------------------------------------

local landing = canvas(content, "Landing")

local tagline = text(
	landing,
	"3 LAPS  •  DRIVER + GUNNER  •  ITEMS ON THE TRACK",
	UDim2.new(1, 0, 0, 34),
	22,
	BROWN
)
tagline.Position = UDim2.fromOffset(0, 0)

local steps = { "1  PRESS PLAY", "2  VOTE A MAP", "3  PICK YOUR CAR" }
local stepCards: { Frame } = {}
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
	table.insert(stepCards, card)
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

-- Cards --------------------------------------------------------------------

type Card = {
	frame: TextButton,
	stroke: UIStroke,
	scale: UIScale,
	title: TextLabel,
	body: TextLabel,
	badge: TextLabel,
	swatch: Frame,
	barFill: Frame?,
	stats: { { fill: Frame, target: number } },
	index: number,
	basePosition: UDim2,
	selected: boolean,
}

local function makeCard(parent: Instance, index: number, width: number, withStats: boolean): Card
	local frame = Instance.new("TextButton")
	frame.Name = `Card{index}`
	frame.Size = UDim2.fromOffset(width, 212)
	frame.Position = UDim2.fromOffset((index - 1) * (width + 18), 0)
	frame.BackgroundColor3 = CARD_FACE
	frame.BorderSizePixel = 0
	frame.Text = ""
	frame.AutoButtonColor = true
	frame.Parent = parent
	round(frame, 20)
	local stroke = outline(frame, CARD_EDGE, 4)

	local scale = Instance.new("UIScale")
	scale.Name = "CardScale"
	scale.Parent = frame

	-- A colour chip, so each map and car reads as a choice and not a paragraph.
	local swatch = Instance.new("Frame")
	swatch.Size = UDim2.new(1, -24, 0, 10)
	swatch.Position = UDim2.fromOffset(12, 10)
	swatch.BorderSizePixel = 0
	swatch.Parent = frame
	round(swatch, 5)

	local title = text(frame, "", UDim2.new(1, -20, 0, 56), 24, BROWN)
	title.Position = UDim2.fromOffset(10, 24)
	local bodyHeight = if withStats then 48 else 70
	local body = text(frame, "", UDim2.new(1, -24, 0, bodyHeight), 17, Color3.fromRGB(120, 94, 72))
	body.Font = Enum.Font.Gotham
	body.Position = UDim2.fromOffset(12, 78)
	-- Stats bars end at 164, so a card with them pushes its badge down; a card
	-- with a vote bar keeps the badge clear of the bar at the bottom edge.
	local badge = text(frame, "", UDim2.new(1, -24, 0, if withStats then 34 else 28), 22, CORAL)
	badge.Position = UDim2.fromOffset(12, if withStats then 168 else 152)

	local barFill: Frame? = nil
	if not withStats then
		local track = Instance.new("Frame")
		track.Size = UDim2.new(1, -24, 0, 8)
		track.Position = UDim2.new(0, 12, 1, -16)
		track.BackgroundColor3 = Color3.fromRGB(232, 222, 206)
		track.BorderSizePixel = 0
		track.Parent = frame
		round(track, 4)
		local fill = Instance.new("Frame")
		fill.Size = UDim2.fromScale(0, 1)
		fill.BackgroundColor3 = TEAL
		fill.BorderSizePixel = 0
		fill.Parent = track
		round(fill, 4)
		barFill = fill
	end

	local stats: { { fill: Frame, target: number } } = {}
	if withStats then
		for row = 1, 3 do
			local track = Instance.new("Frame")
			track.Size = UDim2.new(1, -24, 0, 7)
			track.Position = UDim2.fromOffset(12, 128 + (row - 1) * 12)
			track.BackgroundColor3 = Color3.fromRGB(234, 226, 212)
			track.BorderSizePixel = 0
			track.Parent = frame
			round(track, 3)
			local fill = Instance.new("Frame")
			fill.Size = UDim2.fromScale(0, 1)
			fill.BackgroundColor3 = CAR_CHIPS[row] or TEAL
			fill.BorderSizePixel = 0
			fill.Parent = track
			round(fill, 3)
			table.insert(stats, { fill = fill, target = 0 })
		end
	end

	return {
		frame = frame,
		stroke = stroke,
		scale = scale,
		title = title,
		body = body,
		badge = badge,
		swatch = swatch,
		barFill = barFill,
		stats = stats,
		index = index,
		basePosition = frame.Position,
		selected = false,
	}
end

local voteView = canvas(content, "VoteView")
local carView = canvas(content, "CarView")

local mapCards: { Card } = {}
local carCards: { Card } = {}
for index = 1, #Config.Maps do
	local card = makeCard(voteView, index, 220, false)
	mapCards[index] = card
	card.frame.MouseButton1Click:Connect(function()
		action:FireServer("vote", index)
	end)
end
for index = 1, #Config.Cars do
	local card = makeCard(carView, index, 220, true)
	carCards[index] = card
	card.frame.MouseButton1Click:Connect(function()
		action:FireServer("car", Config.Cars[index].id)
	end)
end

-- Hover and press, for every card in both views.
local function hookCardPointer(card: Card)
	local function resting(): number
		return if card.selected then 1.04 else 1
	end
	card.frame.MouseEnter:Connect(function()
		tweenTo(card.scale, "scale", POP, { Scale = resting() + 0.025 })
	end)
	card.frame.MouseLeave:Connect(function()
		tweenTo(card.scale, "scale", POP, { Scale = resting() })
	end)
	card.frame.MouseButton1Down:Connect(function()
		tweenTo(card.scale, "scale", FADE, { Scale = resting() - 0.04 })
	end)
	card.frame.MouseButton1Up:Connect(function()
		tweenTo(card.scale, "scale", POP, { Scale = resting() + 0.025 })
	end)
end
for _, card in mapCards do
	hookCardPointer(card)
end
for _, card in carCards do
	hookCardPointer(card)
end

-- Views --------------------------------------------------------------------

local views: { [string]: CanvasGroup } = {
	Lobby = landing,
	Vote = voteView,
	CarSelect = carView,
}
local currentView: string? = nil

local function revealCards(cards: { Card }, withStats: boolean)
	for position, card in cards do
		local delay = (position - 1) * 0.06
		card.scale.Scale = 0.82
		card.frame.Position = card.basePosition + UDim2.fromOffset(0, 26)
		if withStats then
			for _, stat in card.stats do
				stat.fill.Size = UDim2.fromScale(0, 1)
			end
		end
		task.delay(delay, function()
			tweenTo(card.scale, "scale", ENTER, { Scale = if card.selected then 1.04 else 1 })
			tweenTo(card.frame, "pos", ENTER, { Position = card.basePosition })
		end)
		if withStats then
			for row, stat in card.stats do
				task.delay(delay + 0.12 + row * 0.05, function()
					tweenTo(stat.fill, "fill", SMOOTH, { Size = UDim2.fromScale(stat.target, 1) })
				end)
			end
		end
	end
end

-- Returns true when the view actually changed, so entrances only replay on a
-- real phase change and not on every attribute tick.
local function showView(name: string): boolean
	if currentView == name then
		return false
	end
	for key, view in views do
		if key ~= name and view.Visible then
			tweenTo(view, "fade", FADE, { GroupTransparency = 1 })
			local targetKey = name
			task.delay(0.22, function()
				if currentView ~= key and targetKey ~= key then
					view.Visible = false
				end
			end)
		end
	end
	local target = views[name]
	target.Visible = true
	target.GroupTransparency = 1
	target.Position = UDim2.fromOffset(0, 16)
	tweenTo(target, "fade", FADE, { GroupTransparency = 0 })
	tweenTo(target, "pos", ENTER, { Position = UDim2.fromOffset(0, 0) })
	currentView = name
	return true
end

-- Rendering ---------------------------------------------------------------

local function numberAttr(instance: Instance, name: string, fallback: number): number
	local value = instance:GetAttribute(name)
	return if typeof(value) == "number" then value else fallback
end

local function applySelection(card: Card, selected: boolean)
	if card.selected == selected then
		return
	end
	card.selected = selected
	tweenTo(card.scale, "scale", POP, { Scale = if selected then 1.04 else 1 })
	tweenTo(card.stroke, "edge", FADE, {
		Color = if selected then TEAL else CARD_EDGE,
		Thickness = if selected then 6 else 4,
	})
	tweenTo(
		card.frame,
		"face",
		FADE,
		{ BackgroundColor3 = if selected then CARD_PICKED else CARD_FACE }
	)
end

local function renderMaps(fresh: boolean)
	local myVote = numberAttr(player, "Vote", 0)
	local counts: { number } = {}
	local highest = 1
	for index = 1, #Config.Maps do
		counts[index] = numberAttr(ReplicatedStorage, `VoteCount{index}`, 0)
		highest = math.max(highest, counts[index])
	end
	for index, card in mapCards do
		local map = Config.Maps[index]
		card.swatch.BackgroundColor3 = map.sky
		card.title.Text = map.name
		card.body.Text = map.blurb
		local mine = myVote == index
		applySelection(card, mine)
		local count = counts[index]
		card.badge.TextColor3 = if mine then TEAL else Color3.fromRGB(150, 126, 104)
		card.badge.Text = if mine then `YOUR VOTE  •  {count}` else `{count} VOTES`
		local fill = card.barFill
		if fill then
			local goal = UDim2.fromScale(math.clamp(count / highest, 0, 1), 1)
			if fresh then
				fill.Size = UDim2.fromScale(0, 1)
			end
			tweenTo(fill, "fill", SMOOTH, { Size = goal })
		end
	end
	if fresh then
		revealCards(mapCards, false)
	end
end

local function renderCars(fresh: boolean)
	local mine = player:GetAttribute("CarPreset")
	for index, card in carCards do
		local preset = Config.Cars[index]
		card.swatch.BackgroundColor3 = CAR_CHIPS[index] or TEAL
		card.title.Text = preset.name
		card.body.Text = preset.blurb
		local chosen = mine == preset.id
		applySelection(card, chosen)
		card.badge.TextColor3 = if chosen then TEAL else Color3.fromRGB(150, 126, 104)
		card.badge.Text = if chosen then "SELECTED" else "TAP TO PICK"
		local targets = {
			math.clamp(preset.maxSpeed / 1.2, 0, 1),
			math.clamp(preset.acceleration / 1.4, 0, 1),
			math.clamp(preset.grip / 1.3, 0, 1),
		}
		for row, stat in card.stats do
			stat.target = targets[row] or 0
		end
	end
	if fresh then
		revealCards(carCards, true)
	end
end

-- Countdown ----------------------------------------------------------------

local countLayer = Instance.new("Frame")
countLayer.Name = "CountdownLayer"
countLayer.Size = UDim2.fromScale(1, 1)
countLayer.BackgroundTransparency = 1
countLayer.Visible = false
countLayer.Parent = gui

local countLabel = text(countLayer, "", UDim2.fromScale(1, 1), 190, GOLD)
countLabel.TextXAlignment = Enum.TextXAlignment.Center
countLabel.TextYAlignment = Enum.TextYAlignment.Center
countLabel.Visible = false
local countScale = Instance.new("UIScale")
countScale.Name = "PunchScale"
countScale.Parent = countLabel

local function punchCountdown(label: string, color: Color3)
	countLabel.Text = label
	countLabel.TextColor3 = color
	countLabel.TextTransparency = 0
	countLabel.Visible = true
	countScale.Scale = 1.75
	tweenTo(countScale, "punch", PUNCH_IN, { Scale = 1 })
	tweenTo(
		countLabel,
		"fade",
		TweenInfo.new(0.75, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
		{ TextTransparency = 1 }
	)
end

local function renderCountdown()
	backdrop.Visible = false
	panel.Visible = false
	countLayer.Visible = true
	local second = numberAttr(ReplicatedStorage, COUNTDOWN_ATTR, 0)
	if second > 0 then
		punchCountdown(tostring(second), if second >= 3 then CORAL else GOLD)
	else
		punchCountdown("GO!", TEAL)
	end
end

-- Results ------------------------------------------------------------------

local resultsView = canvas(content, "ResultsView")
local resultsTitle = text(resultsView, "RACE RESULTS", UDim2.new(1, 0, 0, 46), 34, BROWN)
resultsTitle.Position = UDim2.fromOffset(0, 0)
local resultsRows: { Frame } = {}
for index = 1, 8 do
	local row = Instance.new("Frame")
	row.Name = `ResultRow{index}`
	row.Size = UDim2.new(1, 0, 0, 40)
	row.Position = UDim2.fromOffset(0, 52 + (index - 1) * 44)
	row.BackgroundColor3 = CARD_FACE
	row.BackgroundTransparency = 1
	row.BorderSizePixel = 0
	row.Parent = resultsView
	round(row, 12)
	local placeLabel = text(row, "", UDim2.fromOffset(52, 40), 22, CORAL)
	placeLabel.Position = UDim2.fromOffset(14, 0)
	placeLabel.TextXAlignment = Enum.TextXAlignment.Left
	local nameLabel = text(row, "", UDim2.fromOffset(300, 40), 20, BROWN)
	nameLabel.Font = Enum.Font.GothamBold
	nameLabel.Position = UDim2.fromOffset(70, 0)
	nameLabel.TextXAlignment = Enum.TextXAlignment.Left
	local detail = text(row, "", UDim2.new(1, -390, 0, 40), 18, Color3.fromRGB(140, 114, 92))
	detail.Position = UDim2.fromOffset(370, 0)
	detail.TextXAlignment = Enum.TextXAlignment.Left
	row.Visible = false
	table.insert(resultsRows, row)
end

type Standing = { place: number, name: string, label: string }

local function standings(): { Standing }
	local list: { Standing } = {}
	for _, other in Players:GetPlayers() do
		local place = numberAttr(other, "Place", 0)
		local finished = other:GetAttribute("Finished") == true
		local laps = numberAttr(other, "Lap", 1)
		table.insert(list, {
			place = if place > 0 then place else #Players:GetPlayers() + 1,
			name = other.DisplayName,
			label = if finished then "FINISHED" else `LAP {laps}/{Config.Laps}`,
		})
	end
	table.sort(list, function(a, b)
		if a.place ~= b.place then
			return a.place < b.place
		end
		return a.name < b.name
	end)
	return list
end

local function renderResults()
	local list = standings()
	for index, row in resultsRows do
		local entry = list[index]
		if entry then
			row.Visible = true
			row.BackgroundTransparency = 0.35
			row.Position = UDim2.fromOffset(0, 52 + (index - 1) * 44)
			local placeLabel = row:FindFirstChildWhichIsA("TextLabel") :: TextLabel?
			local labels: { TextLabel } = {}
			for _, child in row:GetChildren() do
				if child:IsA("TextLabel") then
					table.insert(labels, child)
				end
			end
			if placeLabel and labels[1] then
				labels[1].Text = if entry.place <= 3
					then `#{entry.place}`
					else tostring(entry.place)
			end
			if labels[2] then
				labels[2].Text = entry.name
			end
			if labels[3] then
				labels[3].Text = entry.label
			end
		else
			row.Visible = false
		end
	end
	local shown = math.min(#list, #resultsRows)
	for index = 1, shown do
		local row = resultsRows[index]
		local goalPosition = UDim2.fromOffset(0, 52 + (index - 1) * 44)
		row.Position = goalPosition + UDim2.fromOffset(0, 22)
		row.BackgroundTransparency = 1
		task.delay((index - 1) * 0.08, function()
			tweenTo(row, "in", ENTER, { Position = goalPosition })
			tweenTo(row, "face", FADE, { BackgroundTransparency = 0.35 })
		end)
	end
end

-- Phase rendering ----------------------------------------------------------

local resultsVisible = false

local function render()
	local phase = tostring(ReplicatedStorage:GetAttribute(PHASE_ATTR) or "Lobby")
	local racePhase = tostring(ReplicatedStorage:GetAttribute(RACE_PHASE_ATTR) or "")
	local counting = racePhase == "Countdown"
	local finished = racePhase == "Finished"
	local racing = phase == "Race" or phase == "Countdown" or phase == "Racing"

	gui.Enabled = (not racing) or counting or finished
	if not gui.Enabled then
		return
	end

	if counting then
		resultsVisible = false
		renderCountdown()
		return
	end

	if finished then
		countLabel.Visible = false
		countLayer.Visible = false
		backdrop.Visible = true
		backdrop.BackgroundTransparency = 0.6
		panel.Visible = true
		playButton.Visible = false
		landing.Visible = false
		voteView.Visible = false
		carView.Visible = false
		currentView = "Results"
		subtitle.Text = "Final standings"
		resultsView.Visible = true
		resultsView.GroupTransparency = 0
		resultsView.Position = UDim2.fromOffset(0, 0)
		if not resultsVisible then
			resultsVisible = true
			renderResults()
		end
		return
	end

	resultsVisible = false
	countLabel.Visible = false
	countLayer.Visible = false
	resultsView.Visible = false
	backdrop.Visible = true
	panel.Visible = true

	if phase == "Lobby" then
		backdrop.BackgroundTransparency = 0.55
		subtitle.Text = "A toy racetrack through a child's bedroom"
		playButton.Visible = true
		timerLabel.Text = ""
		if showView("Lobby") then
			for position, card in stepCards do
				card.Position = UDim2.fromOffset((position - 1) * 236, 48) + UDim2.fromOffset(0, 20)
				task.delay(0.05 + (position - 1) * 0.07, function()
					tweenTo(
						card,
						"in",
						ENTER,
						{ Position = UDim2.fromOffset((position - 1) * 236, 48) }
					)
				end)
			end
		end
		return
	end

	playButton.Visible = false
	if phase == "Vote" then
		backdrop.BackgroundTransparency = 0.45
		subtitle.Text = "Vote for tonight's lighting and layout"
		local fresh = showView("Vote")
		renderMaps(fresh)
	elseif phase == "CarSelect" then
		backdrop.BackgroundTransparency = 0.45
		subtitle.Text = "Pick your machine"
		local fresh = showView("CarSelect")
		renderCars(fresh)
	else
		backdrop.BackgroundTransparency = 0.6
		subtitle.Text = "Get ready"
		timerLabel.Text = ""
		showView("Lobby")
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
ReplicatedStorage:GetAttributeChangedSignal(RACE_PHASE_ATTR):Connect(render)
ReplicatedStorage:GetAttributeChangedSignal(COUNTDOWN_ATTR):Connect(render)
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
