--!strict
-- Writes the generated RaceUI. The HTML-first pipeline emits a shadow twin for
-- every label (PositionValueShadow, LapTextShadow, ...), so text is always set in
-- pairs; updating only the front label leaves the ink outline reading stale copy.
--
-- Nothing here decides what to show, it only renders values the client controller
-- passes in.

local GuiService = game:GetService("GuiService")

local DESIGN = Vector2.new(1920, 1080)

local HudBinder = {}
HudBinder.__index = HudBinder

export type HudBinder = typeof(setmetatable(
	{} :: {
		gui: ScreenGui,
		root: Frame,
		scale: UIScale,
		missing: { string },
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

	local self = setmetatable({ gui = gui, root = root, scale = scale, missing = {} }, HudBinder)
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
		fill.Size = UDim2.fromScale(math.clamp(fraction, 0, 1), 1)
	end
end

-- Public API ----------------------------------------------------------------

function HudBinder:setPlace(place: number, total: number)
	self:_setText("PositionValue", if place > 0 then `P{place}` else "P?")
	self:_setText("PositionOf", `OF {math.max(total, 1)} CARS`)
end

function HudBinder:setLap(lap: number, total: number)
	self:_setText("LapText", `LAP {math.clamp(lap, 1, total)}/{total}`)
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
end

function HudBinder:setWarning(visible: boolean)
	local banner = find(self.root, "WarningBanner")
	if banner and banner:IsA("GuiObject") then
		banner.Visible = visible
	end
end

function HudBinder:setVisible(visible: boolean)
	self.gui.Enabled = visible
end

return HudBinder
