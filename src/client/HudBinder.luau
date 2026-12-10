--!strict
-- Writes the generated RaceUI. The HTML-first pipeline emits a shadow twin for
-- every label (PositionValueShadow, LapTextShadow, ...), so text is always set in
-- pairs; updating only the front label leaves the ink outline reading stale copy.
--
-- Nothing here decides what to show, it only renders values the client controller
-- passes in.

local GuiService = game:GetService("GuiService")
local TweenService = game:GetService("TweenService")

local DESIGN = Vector2.new(1920, 1080)

-- Motion ---------------------------------------------------------------------
--
-- Bars glide instead of snapping and a changed lap or position punches its
-- label, so the HUD reads as reacting to the car rather than being repainted.
-- Every animated property has one live tween, keyed by element and slot, so a
-- second change cancels the first instead of stacking.

local BAR_GLIDE = TweenInfo.new(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local PUNCH = TweenInfo.new(0.34, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
local SLIDE = TweenInfo.new(0.24, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)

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

-- Scale a label up and let it settle back. The UIScale is created once and
-- reused, so a pulse allocates nothing after the first call.
local function punch(object: GuiObject, strength: number)
	local scale = object:FindFirstChild("PulseScale")
	if not scale or not scale:IsA("UIScale") then
		local created = Instance.new("UIScale")
		created.Name = "PulseScale"
		created.Parent = object
		scale = created
	end
	local uiScale = scale :: UIScale
	uiScale.Scale = strength
	tweenTo(uiScale, "pulse", PUNCH, { Scale = 1 })
end

local HudBinder = {}
HudBinder.__index = HudBinder

export type HudBinder = typeof(setmetatable(
	{} :: {
		gui: ScreenGui,
		root: Frame,
		scale: UIScale,
		missing: { string },
		lastLap: number,
		lastPlace: number,
		lastItem: string?,
	},
	HudBinder
))

local function find(root: Instance, name: string): Instance?
	return root:FindFirstChild(name, true)
end

function HudBinder.new(gui: ScreenGui): HudBinder
	local found = find(gui, "Root")
	assert(found and found:IsA("Frame"), "RaceUI has no Root frame; rebuild the HUD")
	local root = found :: Frame

	local existingScale = root:FindFirstChildOfClass("UIScale")
	local scale: UIScale
	if existingScale then
		scale = existingScale
	else
		local created = Instance.new("UIScale")
		created.Parent = root
		scale = created
	end

	-- The generated ScreenGui draws full-bleed, which puts the DRIVER chip under
	-- Roblox's top bar. Apply the inset exactly once, by hand in _fit: with
	-- IgnoreGuiInset left false, a client that honours it as well as ScreenInsets
	-- shifts the whole HUD down by the top bar again and the bottom cards fall off
	-- the screen, which is what the playtest report described.
	gui.ScreenInsets = Enum.ScreenInsets.None
	gui.IgnoreGuiInset = true

	local self = setmetatable({
		gui = gui,
		root = root,
		scale = scale,
		missing = {},
		lastLap = 0,
		lastPlace = 0,
		lastItem = nil,
	}, HudBinder)
	self:_fit()

	local camera = workspace.CurrentCamera
	if camera then
		camera:GetPropertyChangedSignal("ViewportSize"):Connect(function()
			self:_fit()
		end)
	end
	return self
end

-- Same rule as the design-time fit: scale the whole 1920x1080 root down to the
-- smaller axis, so the HUD keeps its proportions at any window size.
function HudBinder._fit(self: HudBinder)
	local camera = workspace.CurrentCamera
	local viewport = if camera then camera.ViewportSize else DESIGN
	-- ViewportSize includes the top bar; the screen area the HUD may use does not.
	local inset = GuiService:GetGuiInset()
	local available =
		Vector2.new(math.max(viewport.X - inset.X, 1), math.max(viewport.Y - inset.Y, 1))
	local factor = math.min(available.X / DESIGN.X, available.Y / DESIGN.Y)
	if factor <= 0 then
		return
	end
	-- The generated root is centre-anchored; pin it to the top-left so the inset is
	-- a plain offset and the HUD fills exactly the area below the top bar.
	self.scale.Scale = factor
	self.root.AnchorPoint = Vector2.new(0, 0)
	self.root.Position = UDim2.fromOffset(0, inset.Y)
	self.root.Size = UDim2.fromOffset(available.X / factor, available.Y / factor)
end

function HudBinder._setText(self: HudBinder, name: string, text: string)
	local wrote = false
	for _, candidate in { name, name .. "Shadow" } do
		local label = find(self.root, candidate)
		if label and label:IsA("TextLabel") then
			label.Text = text
			wrote = true
		end
	end
	if not wrote and not table.find(self.missing, name) then
		table.insert(self.missing, name)
	end
end

function HudBinder._setBar(self: HudBinder, name: string, fraction: number)
	local bar = find(self.root, name)
	if not bar or not bar:IsA("Frame") then
		return
	end
	local fill = bar:FindFirstChild("F")
	if fill and fill:IsA("Frame") then
		local clamped = math.clamp(fraction, 0, 1)
		local goal = UDim2.fromScale(clamped, 1)
		-- A short glide, not a snap: the bar is the only readout that changes
		-- every frame, so it is the one that looks worst when it jumps.
		tweenTo(fill, "fill", BAR_GLIDE, { Size = goal })
	end
end

-- Public API ----------------------------------------------------------------

function HudBinder:setPlace(place: number, total: number)
	self:_setText("PositionValue", if place > 0 then `P{place}` else "P?")
	self:_setText("PositionOf", `OF {math.max(total, 1)} CARS`)
	if place > 0 and place ~= self.lastPlace then
		self.lastPlace = place
		local label = find(self.root, "PositionValue")
		if label and label:IsA("TextLabel") then
			punch(label, if place == 1 then 1.5 else 1.3)
		end
	end
end

function HudBinder:setLap(lap: number, total: number)
	self:_setText("LapText", `LAP {math.clamp(lap, 1, total)}/{total}`)
	if lap ~= self.lastLap then
		self.lastLap = lap
		local label = find(self.root, "LapText")
		if label and label:IsA("TextLabel") then
			punch(label, 1.4)
		end
	end
end

function HudBinder:setLapProgress(fraction: number)
	self:_setBar("LapBar", fraction)
end

function HudBinder:setTime(seconds: number)
	local clamped = math.max(0, seconds)
	local minutes = math.floor(clamped / 60)
	self:_setText("RaceTime", string.format("%02d:%05.2f", minutes, clamped - minutes * 60))
end

function HudBinder:setIntegrity(percent: number)
	local clamped = math.clamp(percent, 0, 100)
	self:_setText("IntegrityText", string.format("INTEGRITY %d%%", math.floor(clamped + 0.5)))
	self:_setBar("IntegrityBar", clamped / 100)
end

function HudBinder:setSpeed(kmh: number)
	self:_setText("SpeedValue", tostring(math.floor(math.max(0, kmh) + 0.5)))
end

function HudBinder:setBoost(fraction: number, label: string)
	self:_setBar("BoostBar", fraction)
	self:_setText("BoostState", label)
end

-- nil clears the socket back to "NO ITEM"; a name shows the filled state.
function HudBinder:setItem(name: string?)
	local empty = find(self.root, "ItemIcon")
	local filled = find(self.root, "ItemFilled")
	if not empty or not filled then
		return
	end
	if not empty:IsA("GuiObject") or not filled:IsA("GuiObject") then
		return
	end
	local hasItem = name ~= nil
	empty.Visible = not hasItem
	filled.Visible = hasItem
	if name then
		self:_setText("ItemNameFilled", string.upper(name))
	end
	-- One pop when an item arrives, none while it sits in the socket.
	if name ~= self.lastItem then
		self.lastItem = name
		if hasItem then
			punch(filled, 1.45)
		else
			punch(empty, 1.15)
		end
	end
end

function HudBinder:setWarning(visible: boolean)
	local banner = find(self.root, "WarningBanner")
	if not banner or not banner:IsA("GuiObject") then
		return
	end
	local shown = banner:GetAttribute("Shown")
	local wasVisible = shown == true
	if visible == wasVisible then
		return
	end
	banner:SetAttribute("Shown", visible)
	local home = banner.Position
	if visible then
		banner.Visible = true
		banner.Position = home + UDim2.fromOffset(0, -18)
		tweenTo(banner, "slide", SLIDE, { Position = home })
	else
		local leaving =
			tweenTo(banner, "slide", SLIDE, { Position = home + UDim2.fromOffset(0, -18) })
		leaving.Completed:Once(function()
			if banner:GetAttribute("Shown") ~= true then
				banner.Visible = false
			end
		end)
	end
end

function HudBinder:setVisible(visible: boolean)
	self.gui.Enabled = visible
end

return HudBinder
