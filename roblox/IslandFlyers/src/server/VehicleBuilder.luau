-- Builds the plane and the helicopter out of plain parts.
-- Each vehicle is one welded assembly around a root part named "Body".
-- Forward is the root's LookVector (-Z).

local CollectionService = game:GetService("CollectionService")

local VehicleBuilder = {}

VehicleBuilder.VEHICLE_TAG = "IslandFlyersVehicle"
VehicleBuilder.SPINNER_TAG = "IslandFlyersSpinner"

-- Distance from the root's centre down to the bottom of the landing gear.
VehicleBuilder.GROUND_OFFSET = {
	Plane = 4.5,
	Helicopter = 4.7,
}

local SLIPPERY = PhysicalProperties.new(0.7, 0.08, 0, 100, 1)

type PartOptions = {
	material: Enum.Material?,
	transparency: number?,
	shape: Enum.PartType?,
	collide: boolean?,
	weld: boolean?,
	physical: PhysicalProperties?,
}

local function addPart(
	model: Model,
	root: BasePart?,
	name: string,
	size: Vector3,
	offset: CFrame,
	color: Color3,
	options: PartOptions?
): Part
	local opts: PartOptions = options or {}
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.CFrame = offset
	part.Color = color
	part.Material = opts.material or Enum.Material.SmoothPlastic
	part.Transparency = opts.transparency or 0
	part.Shape = opts.shape or Enum.PartType.Block
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.CanCollide = opts.collide ~= false
	part.Anchored = false
	part.Massless = root ~= nil
	if opts.physical then
		part.CustomPhysicalProperties = opts.physical
	end
	part.Parent = model
	if root and opts.weld ~= false then
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = root
		weld.Part1 = part
		weld.Parent = part
	end
	return part
end

-- A part the client spins for show (propellers and rotors).
local function addSpinner(
	model: Model,
	root: BasePart,
	name: string,
	size: Vector3,
	offset: CFrame,
	color: Color3,
	axis: string,
	speed: number
): Part
	local blade = addPart(model, root, name, size, offset, color, { collide = false, weld = false })
	blade.CanTouch = false
	blade.CanQuery = false
	local weld = Instance.new("Weld")
	weld.Name = name .. "Spin"
	weld.Part0 = root
	weld.Part1 = blade
	weld.C0 = offset
	weld:SetAttribute("Axis", axis)
	weld:SetAttribute("Speed", speed)
	weld.Parent = root
	CollectionService:AddTag(weld, VehicleBuilder.SPINNER_TAG)
	return blade
end

local function addSeat(model: Model, root: BasePart, offset: CFrame): VehicleSeat
	local seat = Instance.new("VehicleSeat")
	seat.Name = "PilotSeat"
	seat.Size = Vector3.new(2, 0.6, 2)
	seat.CFrame = offset
	seat.Color = Color3.fromRGB(40, 40, 45)
	seat.Material = Enum.Material.Fabric
	seat.TopSurface = Enum.SurfaceType.Smooth
	seat.BottomSurface = Enum.SurfaceType.Smooth
	seat.HeadsUpDisplay = false
	seat.MaxSpeed = 0
	seat.Torque = 0
	seat.TurnSpeed = 0
	seat.Massless = true
	seat.Parent = model
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = root
	weld.Part1 = seat
	weld.Parent = seat
	return seat
end

-- The constraints the pilot's client drives. They start disabled, so an
-- empty vehicle is just a loose object.
local function addFlightConstraints(root: BasePart)
	local centre = Instance.new("Attachment")
	centre.Name = "Centre"
	centre.Parent = root

	local drive = Instance.new("LinearVelocity")
	drive.Name = "Drive"
	drive.Attachment0 = centre
	drive.RelativeTo = Enum.ActuatorRelativeTo.World
	drive.VelocityConstraintMode = Enum.VelocityConstraintMode.Vector
	drive.ForceLimitMode = Enum.ForceLimitMode.PerAxis
	drive.MaxAxesForce = Vector3.zero
	drive.VectorVelocity = Vector3.zero
	drive.Enabled = false
	drive.Parent = root

	local steer = Instance.new("AlignOrientation")
	steer.Name = "Steer"
	steer.Mode = Enum.OrientationAlignmentMode.OneAttachment
	steer.Attachment0 = centre
	steer.MaxTorque = 1e9
	steer.Responsiveness = 25
	steer.Enabled = false
	steer.Parent = root
end

local function addPilotPrompt(root: BasePart)
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "PilotPrompt"
	prompt.ActionText = "Pilot"
	prompt.ObjectText = "Aircraft"
	prompt.KeyboardKeyCode = Enum.KeyCode.F
	prompt.MaxActivationDistance = 18
	prompt.RequiresLineOfSight = false
	prompt.Parent = root
end

local function finish(model: Model, root: BasePart, kind: string)
	addFlightConstraints(root)
	addPilotPrompt(root)
	model.PrimaryPart = root
	model:SetAttribute("VehicleType", kind)
	model:SetAttribute("EngineOn", false)
	CollectionService:AddTag(model, VehicleBuilder.VEHICLE_TAG)
end

local function buildPlane(accent: Color3): Model
	local white = Color3.fromRGB(240, 240, 235)
	local dark = Color3.fromRGB(45, 45, 50)

	local model = Instance.new("Model")
	model.Name = "Plane"

	local root = addPart(model, nil, "Body", Vector3.new(4, 4, 20), CFrame.new(), white)

	addPart(model, root, "Nose", Vector3.new(3.4, 3.4, 3), CFrame.new(0, 0, -11.5), accent)
	addPart(model, root, "Stripe", Vector3.new(4.1, 1, 20.1), CFrame.new(0, 0.4, 0), accent, { collide = false })
	addPart(model, root, "Wing", Vector3.new(36, 0.6, 6), CFrame.new(0, -0.8, -1.5), white)
	addPart(model, root, "WingTipL", Vector3.new(3, 0.7, 6.1), CFrame.new(-16.6, -0.8, -1.5), accent, { collide = false })
	addPart(model, root, "WingTipR", Vector3.new(3, 0.7, 6.1), CFrame.new(16.6, -0.8, -1.5), accent, { collide = false })
	addPart(model, root, "Tailplane", Vector3.new(12, 0.4, 3.5), CFrame.new(0, 0.8, 8.4), white)
	addPart(model, root, "Fin", Vector3.new(0.5, 5, 4), CFrame.new(0, 4.4, 8), accent)
	addPart(
		model,
		root,
		"Windshield",
		Vector3.new(3.6, 2.2, 0.3),
		CFrame.new(0, 3, -3.6) * CFrame.Angles(math.rad(-25), 0, 0),
		Color3.fromRGB(170, 220, 255),
		{ material = Enum.Material.Glass, transparency = 0.5, collide = false }
	)

	addSpinner(model, root, "Propeller", Vector3.new(0.9, 10, 0.3), CFrame.new(0, 0, -13.3), dark, "Z", 28)
	addPart(model, root, "Hub", Vector3.new(1.2, 1.2, 1.2), CFrame.new(0, 0, -13.3), dark, {
		shape = Enum.PartType.Ball,
		collide = false,
	})

	local wheelSize = Vector3.new(2, 2, 2)
	for _, spot in { Vector3.new(0, -3.5, -7), Vector3.new(-5, -3.5, 1.5), Vector3.new(5, -3.5, 1.5) } do
		addPart(model, root, "Wheel", wheelSize, CFrame.new(spot), dark, {
			shape = Enum.PartType.Ball,
			physical = SLIPPERY,
		})
		addPart(
			model,
			root,
			"Strut",
			Vector3.new(0.4, 1.8, 0.4),
			CFrame.new(spot + Vector3.new(0, 1.3, 0)),
			Color3.fromRGB(150, 150, 155),
			{ collide = false }
		)
	end

	addSeat(model, root, CFrame.new(0, 2.3, -0.5))
	finish(model, root, "Plane")
	return model
end

local function buildHelicopter(accent: Color3): Model
	local dark = Color3.fromRGB(45, 45, 50)
	local glass = Color3.fromRGB(170, 220, 255)

	local model = Instance.new("Model")
	model.Name = "Helicopter"

	-- The root is the engine block behind the cabin.
	local root = addPart(model, nil, "Body", Vector3.new(6, 6, 6), CFrame.new(), accent)

	addPart(model, root, "CabinFloor", Vector3.new(6, 0.6, 6), CFrame.new(0, -2.7, -6), dark)
	addPart(model, root, "CabinRoof", Vector3.new(6, 0.5, 6), CFrame.new(0, 2.75, -6), accent)
	addPart(model, root, "Canopy", Vector3.new(6, 5, 0.4), CFrame.new(0, 0, -9.2), glass, {
		material = Enum.Material.Glass,
		transparency = 0.55,
	})
	for _, x in { -2.85, 2.85 } do
		addPart(model, root, "SideGlass", Vector3.new(0.3, 2.6, 6), CFrame.new(x, 1.2, -6), glass, {
			material = Enum.Material.Glass,
			transparency = 0.6,
			collide = false,
		})
	end

	addPart(model, root, "TailBoom", Vector3.new(1.2, 1.2, 12), CFrame.new(0, 1.5, 9), accent)
	addPart(model, root, "TailFin", Vector3.new(0.4, 4.5, 2.6), CFrame.new(0, 3, 15), Color3.fromRGB(240, 240, 235))
	addSpinner(model, root, "TailRotor", Vector3.new(0.3, 5, 0.6), CFrame.new(0.8, 3, 15.4), dark, "X", 40)

	addPart(model, root, "Mast", Vector3.new(1, 1.8, 1), CFrame.new(0, 3.9, -1), dark, { collide = false })
	local blade = addSpinner(model, root, "MainRotor", Vector3.new(32, 0.3, 1.4), CFrame.new(0, 4.9, -1), dark, "Y", 22)
	local cross = addPart(model, nil, "MainRotorCross", Vector3.new(1.4, 0.3, 32), CFrame.new(0, 4.9, -1), dark, {
		collide = false,
	})
	cross.Massless = true
	cross.CanTouch = false
	cross.CanQuery = false
	local crossWeld = Instance.new("WeldConstraint")
	crossWeld.Part0 = blade
	crossWeld.Part1 = cross
	crossWeld.Parent = cross

	for _, x in { -3, 3 } do
		addPart(model, root, "Skid", Vector3.new(0.6, 0.6, 13), CFrame.new(x, -4.4, -3), dark, { physical = SLIPPERY })
		for _, z in { -6.5, 0.5 } do
			addPart(
				model,
				root,
				"SkidStrut",
				Vector3.new(0.4, 1.4, 0.4),
				CFrame.new(x, -3.6, z),
				Color3.fromRGB(150, 150, 155),
				{ collide = false }
			)
		end
	end

	addSeat(model, root, CFrame.new(0, -2.1, -5.5))
	finish(model, root, "Helicopter")
	return model
end

local ACCENTS = {
	Color3.fromRGB(214, 62, 62),
	Color3.fromRGB(46, 134, 222),
	Color3.fromRGB(245, 176, 35),
	Color3.fromRGB(39, 174, 96),
	Color3.fromRGB(155, 89, 182),
	Color3.fromRGB(230, 126, 34),
}

function VehicleBuilder.build(kind: string, seed: number?): Model
	local accent = ACCENTS[((seed or 0) % #ACCENTS) + 1]
	if kind == "Helicopter" then
		return buildHelicopter(accent)
	end
	return buildPlane(accent)
end

return VehicleBuilder
