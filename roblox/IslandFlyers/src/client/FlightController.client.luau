-- Island Flyers: flight controls and HUD.
-- While you sit in a pilot seat, this script flies the aircraft by steering two
-- constraints on its root part (a LinearVelocity and an AlignOrientation).
--
-- Controls (same for both aircraft):
--   Plane       W/S throttle, A/D turn, E climb, Q dive
--   Helicopter  W/S forward/back, A/D turn, E up, Q down
-- On phones the thumbstick replaces WASD and two on-screen buttons replace E/Q.
-- Jump leaves the seat.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local SPINNER_TAG = "IslandFlyersSpinner"

local PLANE = {
	maxSpeed = 190,
	takeoffSpeed = 60,
	acceleration = 45,
	braking = 35,
	throttleRate = 0.6, -- throttle change per second while W/S is held
	turnRate = math.rad(55),
	maxPitch = math.rad(40),
	pitchRate = math.rad(70),
	bank = math.rad(40),
	rollRate = math.rad(90),
	force = 300, -- acceleration the engine can deliver, in studs/s^2
}

local HELI = {
	forwardSpeed = 95,
	reverseSpeed = 40,
	climbSpeed = 48,
	acceleration = 70,
	climbAcceleration = 110,
	turnRate = math.rad(85),
	tilt = math.rad(16),
	bank = math.rad(12),
	rollRate = math.rad(45),
	force = 500,
}

local player = Players.LocalPlayer
local rewardEvent = ReplicatedStorage:WaitForChild("IslandFlyersReward") :: RemoteEvent
local respawnEvent = ReplicatedStorage:WaitForChild("IslandFlyersRespawn") :: RemoteEvent

---------------------------------------------------------------------------
-- HUD

local gui = Instance.new("ScreenGui")
gui.Name = "IslandFlyersHud"
gui.ResetOnSpawn = false
gui.Parent = player:WaitForChild("PlayerGui")

local function label(name: string, size: UDim2, position: UDim2, anchor: Vector2): TextLabel
	local text = Instance.new("TextLabel")
	text.Name = name
	text.Size = size
	text.Position = position
	text.AnchorPoint = anchor
	text.BackgroundColor3 = Color3.fromRGB(16, 24, 36)
	text.BackgroundTransparency = 0.35
	text.TextColor3 = Color3.new(1, 1, 1)
	text.Font = Enum.Font.GothamBold
	text.TextScaled = true
	text.Text = ""
	text.Parent = gui
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 8)
	corner.Parent = text
	local padding = Instance.new("UIPadding")
	padding.PaddingLeft = UDim.new(0, 10)
	padding.PaddingRight = UDim.new(0, 10)
	padding.PaddingTop = UDim.new(0, 5)
	padding.PaddingBottom = UDim.new(0, 5)
	padding.Parent = text
	return text
end

local function button(name: string, text: string, size: UDim2, position: UDim2, anchor: Vector2): TextButton
	local control = Instance.new("TextButton")
	control.Name = name
	control.Size = size
	control.Position = position
	control.AnchorPoint = anchor
	control.BackgroundColor3 = Color3.fromRGB(16, 24, 36)
	control.BackgroundTransparency = 0.3
	control.TextColor3 = Color3.new(1, 1, 1)
	control.Font = Enum.Font.GothamBold
	control.TextScaled = true
	control.Text = text
	control.AutoButtonColor = true
	control.Parent = gui
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 10)
	corner.Parent = control
	return control
end

local missionLabel = label("Mission", UDim2.new(0, 420, 0, 34), UDim2.new(0.5, 0, 0, 8), Vector2.new(0.5, 0))
local gaugeLabel = label("Gauges", UDim2.new(0, 420, 0, 38), UDim2.new(0.5, 0, 1, -62), Vector2.new(0.5, 1))
local hintLabel = label("Hint", UDim2.new(0, 520, 0, 30), UDim2.new(0.5, 0, 1, -22), Vector2.new(0.5, 1))
local toastLabel = label("Toast", UDim2.new(0, 360, 0, 44), UDim2.new(0.5, 0, 0.22, 0), Vector2.new(0.5, 0.5))
toastLabel.BackgroundTransparency = 1
toastLabel.TextColor3 = Color3.fromRGB(255, 220, 80)
toastLabel.TextStrokeTransparency = 0.2
toastLabel.Visible = false

local respawnButton = button(
	"Respawn",
	"Back to airfield",
	UDim2.new(0, 150, 0, 30),
	UDim2.new(0.5, 0, 0, 48),
	Vector2.new(0.5, 0)
)

local upButton = button("Up", "UP", UDim2.new(0, 84, 0, 84), UDim2.new(1, -24, 1, -290), Vector2.new(1, 1))
local downButton = button("Down", "DOWN", UDim2.new(0, 84, 0, 84), UDim2.new(1, -24, 1, -196), Vector2.new(1, 1))
upButton.Visible = false
downButton.Visible = false

respawnButton.Activated:Connect(function()
	respawnEvent:FireServer()
end)

local toastToken = 0
local function toast(text: string)
	toastToken += 1
	local token = toastToken
	toastLabel.Text = text
	toastLabel.Visible = true
	task.delay(2.2, function()
		if token == toastToken then
			toastLabel.Visible = false
		end
	end)
end

rewardEvent.OnClientEvent:Connect(function(amount: number, text: string)
	if amount > 0 then
		toast(text .. "  +" .. amount .. " coins")
	else
		toast(text)
	end
end)

---------------------------------------------------------------------------
-- Input: climb and descend. Steering and throttle come from the VehicleSeat,
-- which already reads the keyboard, a gamepad stick and the phone thumbstick.

local upHeld = false
local downHeld = false

local UP_KEYS = { [Enum.KeyCode.E] = true, [Enum.KeyCode.ButtonR1] = true }
local DOWN_KEYS = { [Enum.KeyCode.Q] = true, [Enum.KeyCode.ButtonL1] = true }

UserInputService.InputBegan:Connect(function(input, processed)
	if processed then
		return
	end
	if UP_KEYS[input.KeyCode] then
		upHeld = true
	elseif DOWN_KEYS[input.KeyCode] then
		downHeld = true
	end
end)

UserInputService.InputEnded:Connect(function(input)
	if UP_KEYS[input.KeyCode] then
		upHeld = false
	elseif DOWN_KEYS[input.KeyCode] then
		downHeld = false
	end
end)

local function holdButton(control: TextButton, set: (boolean) -> ())
	control.InputBegan:Connect(function(input)
		if
			input.UserInputType == Enum.UserInputType.Touch
			or input.UserInputType == Enum.UserInputType.MouseButton1
		then
			set(true)
		end
	end)
	control.InputEnded:Connect(function(input)
		if
			input.UserInputType == Enum.UserInputType.Touch
			or input.UserInputType == Enum.UserInputType.MouseButton1
		then
			set(false)
		end
	end)
end

holdButton(upButton, function(held)
	upHeld = held
end)
holdButton(downButton, function(held)
	downHeld = held
end)

local function verticalInput(): number
	return (if upHeld then 1 else 0) - (if downHeld then 1 else 0)
end

---------------------------------------------------------------------------
-- Flying

local function approach(current: number, target: number, step: number): number
	if current < target then
		return math.min(current + step, target)
	end
	return math.max(current - step, target)
end

local function flatten(direction: Vector3): Vector3
	local flat = Vector3.new(direction.X, 0, direction.Z)
	if flat.Magnitude < 0.001 then
		return Vector3.new(0, 0, -1)
	end
	return flat.Unit
end

type Flight = {
	kind: string,
	seat: VehicleSeat,
	root: BasePart,
	drive: LinearVelocity,
	steer: AlignOrientation,
	heading: number,
	pitch: number,
	roll: number,
	speed: number,
	throttle: number,
	climb: number,
}

local flight: Flight? = nil

local function stopFlying()
	local current = flight
	flight = nil
	if current then
		current.drive.Enabled = false
		current.steer.Enabled = false
	end
	upHeld = false
	downHeld = false
	upButton.Visible = false
	downButton.Visible = false
end

local function startFlying(seat: VehicleSeat)
	stopFlying()
	local model = seat.Parent
	if not model or not model:IsA("Model") then
		return
	end
	local kind = model:GetAttribute("VehicleType")
	local root = model.PrimaryPart
	if type(kind) ~= "string" or not root then
		return
	end
	local drive = root:FindFirstChild("Drive")
	local steer = root:FindFirstChild("Steer")
	if not drive or not drive:IsA("LinearVelocity") or not steer or not steer:IsA("AlignOrientation") then
		return
	end

	local _, heading, _ = root.CFrame:ToOrientation()
	local velocity = root.AssemblyLinearVelocity
	local forwardSpeed = math.max(velocity:Dot(flatten(root.CFrame.LookVector)), 0)

	local newFlight: Flight = {
		kind = kind,
		seat = seat,
		root = root,
		drive = drive,
		steer = steer,
		heading = heading,
		pitch = 0,
		roll = 0,
		speed = forwardSpeed,
		throttle = if kind == "Plane" then math.clamp(forwardSpeed / PLANE.maxSpeed, 0, 1) else 0,
		climb = 0,
	}

	-- Point the constraints at where the aircraft already is before turning them on.
	steer.CFrame = CFrame.fromOrientation(0, heading, 0)
	drive.VectorVelocity = Vector3.zero
	drive.MaxAxesForce = Vector3.zero
	steer.Enabled = true
	drive.Enabled = true

	flight = newFlight
	upButton.Visible = UserInputService.TouchEnabled
	downButton.Visible = UserInputService.TouchEnabled
end

local function flyPlane(state: Flight, dt: number)
	local seat = state.seat
	local root = state.root
	local mass = root.AssemblyMass

	state.throttle = math.clamp(state.throttle + seat.ThrottleFloat * PLANE.throttleRate * dt, 0, 1)
	local targetSpeed = state.throttle * PLANE.maxSpeed
	local rate = if targetSpeed > state.speed then PLANE.acceleration else PLANE.braking
	state.speed = approach(state.speed, targetSpeed, rate * dt)
	-- Hitting something bleeds speed instead of pushing through it.
	state.speed = math.min(state.speed, root.AssemblyLinearVelocity.Magnitude + 20)

	local flying = state.speed >= PLANE.takeoffSpeed
	local steerInput = seat.SteerFloat
	local authority = math.clamp(state.speed / 30, 0, 1)
	state.heading -= steerInput * PLANE.turnRate * authority * dt

	local pitchTarget = if flying then verticalInput() * PLANE.maxPitch else 0
	local rollTarget = if flying then -steerInput * PLANE.bank else 0
	state.pitch = approach(state.pitch, pitchTarget, PLANE.pitchRate * dt)
	state.roll = approach(state.roll, rollTarget, PLANE.rollRate * dt)

	local attitude = CFrame.fromOrientation(state.pitch, state.heading, state.roll)
	state.steer.CFrame = attitude

	local push = PLANE.force * mass
	if flying then
		-- Fast enough for the wings to carry it: go where the nose points.
		state.drive.MaxAxesForce = Vector3.new(push, push, push)
		state.drive.VectorVelocity = attitude.LookVector * state.speed
	else
		-- Too slow to fly: roll along the ground, or fall if it is in the air.
		state.drive.MaxAxesForce = Vector3.new(push, 0, push)
		state.drive.VectorVelocity = flatten(attitude.LookVector) * state.speed
	end
end

local function flyHelicopter(state: Flight, dt: number)
	local seat = state.seat
	local root = state.root
	local mass = root.AssemblyMass

	local steerInput = seat.SteerFloat
	state.heading -= steerInput * HELI.turnRate * dt

	local throttleInput = seat.ThrottleFloat
	local targetSpeed = throttleInput * (if throttleInput >= 0 then HELI.forwardSpeed else HELI.reverseSpeed)
	state.speed = approach(state.speed, targetSpeed, HELI.acceleration * dt)
	state.climb = approach(state.climb, verticalInput() * HELI.climbSpeed, HELI.climbAcceleration * dt)

	state.pitch = -(state.speed / HELI.forwardSpeed) * HELI.tilt
	state.roll = approach(state.roll, -steerInput * HELI.bank, HELI.rollRate * dt)
	state.steer.CFrame = CFrame.fromOrientation(state.pitch, state.heading, state.roll)

	local forward = CFrame.fromOrientation(0, state.heading, 0).LookVector
	local push = HELI.force * mass
	state.drive.MaxAxesForce = Vector3.new(push, push, push)
	state.drive.VectorVelocity = forward * state.speed + Vector3.new(0, state.climb, 0)
end

RunService.Heartbeat:Connect(function(dt)
	local state = flight
	if not state then
		return
	end
	if not state.root.Parent or not state.seat.Parent then
		stopFlying()
		return
	end
	dt = math.min(dt, 0.1)
	if state.kind == "Plane" then
		flyPlane(state, dt)
	else
		flyHelicopter(state, dt)
	end
end)

local function watchCharacter(character: Model)
	local humanoid = character:WaitForChild("Humanoid") :: Humanoid
	humanoid.Seated:Connect(function(active, seat)
		if active and seat and seat:IsA("VehicleSeat") and seat.Name == "PilotSeat" then
			startFlying(seat)
		else
			stopFlying()
		end
	end)
	humanoid.Died:Connect(stopFlying)
end

player.CharacterAdded:Connect(watchCharacter)
player.CharacterRemoving:Connect(stopFlying)
if player.Character then
	task.spawn(watchCharacter, player.Character)
end

---------------------------------------------------------------------------
-- Spinning propellers and rotors (looks only, done on every client).

local baseC0: { [Weld]: CFrame } = setmetatable({}, { __mode = "k" }) :: any
local spinAngle = 0

RunService.RenderStepped:Connect(function(dt)
	spinAngle = (spinAngle + dt) % 1000
	for _, weld in CollectionService:GetTagged(SPINNER_TAG) do
		if not weld:IsA("Weld") then
			continue
		end
		local base = baseC0[weld]
		if not base then
			base = weld.C0
			baseC0[weld] = base
		end
		local model = weld:FindFirstAncestorOfClass("Model")
		if model and model:GetAttribute("EngineOn") then
			local angle = spinAngle * ((weld:GetAttribute("Speed") :: number?) or 20)
			local axis = weld:GetAttribute("Axis")
			if axis == "X" then
				weld.C0 = base * CFrame.Angles(angle, 0, 0)
			elseif axis == "Y" then
				weld.C0 = base * CFrame.Angles(0, angle, 0)
			else
				weld.C0 = base * CFrame.Angles(0, 0, angle)
			end
		end
	end
end)

---------------------------------------------------------------------------
-- HUD text

local function round(value: number): number
	return math.floor(value + 0.5)
end

local hudTimer = 0
RunService.Heartbeat:Connect(function(dt)
	hudTimer += dt
	if hudTimer < 0.1 then
		return
	end
	hudTimer = 0

	local character = player.Character
	local body = character and character.PrimaryPart
	local name = Workspace:GetAttribute("DeliveryName")
	local position = Workspace:GetAttribute("DeliveryPosition")
	if body and type(name) == "string" and typeof(position) == "Vector3" then
		local distance = round((position - body.Position).Magnitude)
		missionLabel.Text = "Helicopter delivery: " .. name .. "  (" .. distance .. " studs)"
	else
		missionLabel.Text = "Island Flyers"
	end

	local state = flight
	if not state then
		gaugeLabel.Visible = false
		hintLabel.Text = "Walk to a red or blue kiosk and spawn a plane or helicopter"
		return
	end

	local speed = round(state.root.AssemblyLinearVelocity.Magnitude)
	local altitude = math.max(round(state.root.Position.Y - 10), 0)
	gaugeLabel.Visible = true
	local touch = UserInputService.TouchEnabled
	if state.kind == "Plane" then
		gaugeLabel.Text = "SPEED " .. speed .. "   ALT " .. altitude .. "   THROTTLE " .. round(state.throttle * 100) .. "%"
		if state.speed < PLANE.takeoffSpeed then
			hintLabel.Text = if touch
				then "Push the stick forward to speed up, then hold UP to take off"
				else "Hold W to speed up, then E to take off.  A/D turn"
		else
			hintLabel.Text = if touch
				then "Stick: throttle and turn.  UP / DOWN: climb and dive.  Jump: get out"
				else "W/S throttle   A/D turn   E climb   Q dive   Space get out"
		end
	else
		gaugeLabel.Text = "SPEED " .. speed .. "   ALT " .. altitude
		hintLabel.Text = if touch
			then "Stick: fly and turn.  UP / DOWN: rise and sink.  Jump: get out"
			else "W/S forward/back   A/D turn   E up   Q down   Space get out"
	end
end)
