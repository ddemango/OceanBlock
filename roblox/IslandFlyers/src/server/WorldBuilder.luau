-- Builds the whole map from code when the server starts: the ocean, the
-- airfield island, the outer islands with their helipads, and the ring course.

local Lighting = game:GetService("Lighting")
local Workspace = game:GetService("Workspace")

local WorldBuilder = {}

local GROUND_Y = 6 -- top of every island's grass
local UP_RIGHT = CFrame.Angles(0, 0, math.rad(90)) -- stands a cylinder upright

local SAND = Color3.fromRGB(232, 213, 160)
local GRASS = Color3.fromRGB(96, 160, 84)
local ASPHALT = Color3.fromRGB(58, 60, 64)
local PAINT = Color3.fromRGB(240, 240, 235)
local ROCK = Color3.fromRGB(120, 116, 110)

type Options = {
	material: Enum.Material?,
	transparency: number?,
	shape: Enum.PartType?,
	collide: boolean?,
}

local function block(parent: Instance, name: string, size: Vector3, cframe: CFrame, color: Color3, options: Options?): Part
	local opts: Options = options or {}
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.Size = size
	part.CFrame = cframe
	part.Color = color
	part.Material = opts.material or Enum.Material.SmoothPlastic
	part.Transparency = opts.transparency or 0
	part.Shape = opts.shape or Enum.PartType.Block
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.CanCollide = opts.collide ~= false
	part.Parent = parent
	return part
end

-- An upright cylinder whose top face sits at `top`.
local function disc(
	parent: Instance,
	name: string,
	diameter: number,
	height: number,
	top: Vector3,
	color: Color3,
	options: Options?
): Part
	local opts: Options = options or {}
	opts.shape = Enum.PartType.Cylinder
	return block(
		parent,
		name,
		Vector3.new(height, diameter, diameter),
		CFrame.new(top - Vector3.new(0, height / 2, 0)) * UP_RIGHT,
		color,
		opts
	)
end

local function groundText(parent: Instance, text: string, size: number, position: Vector3, color: Color3)
	local plate = block(parent, "Marking", Vector3.new(size, 0.1, size), CFrame.new(position), color, {
		transparency = 1,
		collide = false,
	})
	plate.CanTouch = false
	plate.CanQuery = false
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Top
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 8
	gui.Parent = plate
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Text = text
	label.TextScaled = true
	label.Font = Enum.Font.GothamBold
	label.TextColor3 = color
	label.Parent = gui
end

local function floatingLabel(part: BasePart, text: string, height: number)
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromScale(16, 4)
	gui.StudsOffset = Vector3.new(0, height, 0)
	gui.MaxDistance = 600
	gui.AlwaysOnTop = false
	gui.Parent = part
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Text = text
	label.TextScaled = true
	label.Font = Enum.Font.GothamBold
	label.TextColor3 = Color3.new(1, 1, 1)
	label.TextStrokeTransparency = 0.3
	label.Parent = gui
end

local function helipad(parent: Instance, top: Vector3, diameter: number)
	disc(parent, "HelipadEdge", diameter + 4, 0.4, top - Vector3.new(0, 0.1, 0), PAINT)
	disc(parent, "Helipad", diameter, 0.5, top, ASPHALT)
	groundText(parent, "H", diameter * 0.6, top + Vector3.new(0, 0.1, 0), PAINT)
end

local function tree(parent: Instance, base: Vector3, height: number)
	disc(parent, "Trunk", 2.2, height, base + Vector3.new(0, height, 0), Color3.fromRGB(122, 92, 62), {
		material = Enum.Material.Wood,
	})
	block(
		parent,
		"Leaves",
		Vector3.new(height * 0.9, height * 0.9, height * 0.9),
		CFrame.new(base + Vector3.new(0, height + height * 0.25, 0)),
		Color3.fromRGB(58, 132, 66),
		{ shape = Enum.PartType.Ball, material = Enum.Material.Grass, collide = false }
	)
end

-- A kiosk with a prompt that spawns a vehicle on the pad next to it.
local function kiosk(parent: Instance, position: Vector3, kind: string): ProximityPrompt
	local post = block(
		parent,
		kind .. "Kiosk",
		Vector3.new(3, 5, 3),
		CFrame.new(position + Vector3.new(0, 2.5, 0)),
		if kind == "Plane" then Color3.fromRGB(214, 62, 62) else Color3.fromRGB(46, 134, 222),
		{ material = Enum.Material.Neon }
	)
	floatingLabel(post, if kind == "Plane" then "Spawn Plane" else "Spawn Helicopter", 5)
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Spawn"
	prompt.ObjectText = kind
	prompt.HoldDuration = 0.3
	prompt.MaxActivationDistance = 12
	prompt.RequiresLineOfSight = false
	prompt.Parent = post
	return prompt
end

local function buildSky()
	Lighting.ClockTime = 14
	Lighting.Brightness = 2.5
	Lighting.GlobalShadows = true
	Lighting.FogEnd = 100000

	local atmosphere = Instance.new("Atmosphere")
	atmosphere.Density = 0.28
	atmosphere.Offset = 0.2
	atmosphere.Haze = 1.2
	atmosphere.Color = Color3.fromRGB(200, 220, 240)
	atmosphere.Parent = Lighting

	local clouds = Instance.new("Clouds")
	clouds.Cover = 0.5
	clouds.Density = 0.6
	clouds.Parent = Workspace.Terrain
end

local function buildOcean(parent: Instance)
	for gx = -1, 1 do
		for gz = -1, 1 do
			local water = block(
				parent,
				"Ocean",
				Vector3.new(2048, 4, 2048),
				CFrame.new(gx * 2048, -2, gz * 2048),
				Color3.fromRGB(34, 120, 170)
			)
			water.Reflectance = 0.15
		end
	end
end

type Pad = { kind: string, position: Vector3, spawnCFrame: CFrame, prompt: ProximityPrompt }

local function buildAirfield(parent: Instance): { Pad }
	local pads: { Pad } = {}

	block(parent, "Beach", Vector3.new(1000, 8, 620), CFrame.new(0, 0, 0), SAND, { material = Enum.Material.Sand })
	block(parent, "Field", Vector3.new(920, 12, 540), CFrame.new(0, 0, 0), GRASS, { material = Enum.Material.Grass })

	-- Runway runs east along +X.
	local runwayZ = -130
	block(parent, "Runway", Vector3.new(500, 0.4, 60), CFrame.new(180, GROUND_Y + 0.1, runwayZ), ASPHALT)
	for x = -40, 400, 40 do
		block(parent, "CentreLine", Vector3.new(18, 0.1, 1.5), CFrame.new(x, GROUND_Y + 0.35, runwayZ), PAINT, {
			collide = false,
		})
	end
	block(parent, "Apron", Vector3.new(120, 0.4, 200), CFrame.new(-110, GROUND_Y + 0.1, runwayZ), ASPHALT)

	-- Plane pads on the apron, all facing down the runway.
	local facingEast = CFrame.Angles(0, math.rad(-90), 0)
	for _, z in { -70, -130, -190 } do
		local position = Vector3.new(-100, GROUND_Y + 0.3, z)
		block(parent, "PlanePad", Vector3.new(44, 0.1, 44), CFrame.new(position), Color3.fromRGB(214, 62, 62), {
			transparency = 0.6,
			collide = false,
		})
		table.insert(pads, {
			kind = "Plane",
			position = position,
			spawnCFrame = CFrame.new(position) * facingEast,
			prompt = kiosk(parent, Vector3.new(-140, GROUND_Y, z), "Plane"),
		})
	end

	-- Helipads on the grass south of the apron.
	for _, x in { -110, -40, 30 } do
		local position = Vector3.new(x, GROUND_Y + 0.5, 70)
		helipad(parent, position, 44)
		table.insert(pads, {
			kind = "Helicopter",
			position = position,
			spawnCFrame = CFrame.new(position) * facingEast,
			prompt = kiosk(parent, Vector3.new(x, GROUND_Y, 40), "Helicopter"),
		})
	end

	local spawn = Instance.new("SpawnLocation")
	spawn.Name = "Spawn"
	spawn.Anchored = true
	spawn.Neutral = true
	spawn.Size = Vector3.new(14, 1, 14)
	spawn.CFrame = CFrame.new(-150, GROUND_Y + 0.5, -10)
	spawn.Color = PAINT
	spawn.TopSurface = Enum.SurfaceType.Smooth
	spawn.Parent = parent

	-- Hangar and control tower, for looks.
	local hangarColor = Color3.fromRGB(176, 184, 192)
	block(parent, "HangarBack", Vector3.new(120, 40, 4), CFrame.new(190, GROUND_Y + 20, 172), hangarColor, {
		material = Enum.Material.Metal,
	})
	for _, x in { 132, 248 } do
		block(parent, "HangarSide", Vector3.new(4, 40, 80), CFrame.new(x, GROUND_Y + 20, 130), hangarColor, {
			material = Enum.Material.Metal,
		})
	end
	block(parent, "HangarRoof", Vector3.new(124, 4, 84), CFrame.new(190, GROUND_Y + 42, 132), Color3.fromRGB(214, 62, 62), {
		material = Enum.Material.Metal,
	})
	disc(parent, "Tower", 16, 70, Vector3.new(330, GROUND_Y + 70, 120), PAINT)
	disc(parent, "TowerCab", 28, 12, Vector3.new(330, GROUND_Y + 82, 120), Color3.fromRGB(120, 190, 230), {
		material = Enum.Material.Glass,
		transparency = 0.3,
	})

	local random = Random.new(7)
	for _ = 1, 26 do
		local x = random:NextNumber(-430, 430)
		local z = random:NextNumber(190, 250)
		if math.abs(x - 190) > 80 then
			tree(parent, Vector3.new(x, GROUND_Y, z), random:NextNumber(14, 24))
		end
	end

	return pads
end

type IslandDef = { name: string, x: number, z: number, radius: number, hill: number, seed: number }

local ISLANDS: { IslandDef } = {
	{ name = "Coral Cay", x = 1150, z = -520, radius = 180, hill = 70, seed = 1 },
	{ name = "Palm Atoll", x = -900, z = -1250, radius = 150, hill = 40, seed = 2 },
	{ name = "Volcano Rock", x = 320, z = 1500, radius = 230, hill = 130, seed = 3 },
	{ name = "Lighthouse Point", x = -1500, z = 600, radius = 140, hill = 50, seed = 4 },
	{ name = "Twin Palms", x = 1900, z = 900, radius = 200, hill = 90, seed = 5 },
	{ name = "Far Reef", x = -420, z = -2200, radius = 160, hill = 60, seed = 6 },
}

type Landing = { name: string, position: Vector3, beacon: BasePart }

local function landingZone(parent: Instance, name: string, top: Vector3): Landing
	helipad(parent, top, 44)
	local beacon = disc(parent, "Beacon", 7, 700, top + Vector3.new(0, 700, 0), Color3.fromRGB(80, 255, 140), {
		material = Enum.Material.Neon,
		transparency = 1,
		collide = false,
	})
	beacon.CanTouch = false
	beacon.CanQuery = false
	beacon.CastShadow = false
	return { name = name, position = top, beacon = beacon }
end

local function buildIslands(parent: Instance): { Landing }
	local landings: { Landing } = {}

	for _, def in ISLANDS do
		local folder = Instance.new("Folder")
		folder.Name = def.name
		folder.Parent = parent

		local centre = Vector3.new(def.x, 0, def.z)
		disc(folder, "Beach", def.radius * 2, 10, centre + Vector3.new(0, 4, 0), SAND, { material = Enum.Material.Sand })
		disc(folder, "Field", def.radius * 1.7, 10, centre + Vector3.new(0, GROUND_Y, 0), GRASS, {
			material = Enum.Material.Grass,
		})

		-- A dome of rock on the north half of the island.
		local hillOffset = Vector3.new(0, 0, -def.radius * 0.35)
		block(
			folder,
			"Hill",
			Vector3.new(def.hill * 2, def.hill * 2, def.hill * 2),
			CFrame.new(centre + hillOffset + Vector3.new(0, GROUND_Y - def.hill * 0.35, 0)),
			ROCK,
			{ shape = Enum.PartType.Ball, material = Enum.Material.Slate }
		)

		local random = Random.new(def.seed)
		for _ = 1, 10 do
			local angle = random:NextNumber(0, math.pi) -- south half only
			local distance = random:NextNumber(def.radius * 0.55, def.radius * 0.78)
			local spot = centre + Vector3.new(math.cos(angle) * distance, GROUND_Y, math.sin(angle) * distance)
			tree(folder, spot, random:NextNumber(14, 26))
		end

		local padTop = centre + Vector3.new(0, GROUND_Y + 0.5, def.radius * 0.3)
		table.insert(landings, landingZone(folder, def.name, padTop))
	end

	-- One pad high up on a rock pillar.
	local perch = Instance.new("Folder")
	perch.Name = "Cloud Perch"
	perch.Parent = parent
	disc(perch, "Pillar", 36, 320, Vector3.new(820, 300, 640), ROCK, { material = Enum.Material.Slate })
	disc(perch, "Platform", 90, 6, Vector3.new(820, 304, 640), ROCK, { material = Enum.Material.Slate })
	table.insert(landings, landingZone(perch, "Cloud Perch", Vector3.new(820, 304.5, 640)))

	return landings
end

type Ring = { trigger: BasePart, parts: { BasePart }, active: boolean }

local RING_RADIUS = 30
local RING_COLOR = Color3.fromRGB(255, 214, 64)

local function ring(parent: Instance, position: Vector3, direction: Vector3): Ring
	local folder = Instance.new("Folder")
	folder.Name = "Ring"
	folder.Parent = parent

	local frame = CFrame.lookAt(position, position + direction)
	local parts: { BasePart } = {}
	local segments = 16
	local length = 2 * RING_RADIUS * math.tan(math.pi / segments) + 0.4
	for i = 1, segments do
		local angle = (i / segments) * math.pi * 2
		local offset = Vector3.new(math.cos(angle) * RING_RADIUS, math.sin(angle) * RING_RADIUS, 0)
		local segment = block(
			folder,
			"Segment",
			Vector3.new(length, 2.4, 2.4),
			frame * CFrame.new(offset) * CFrame.Angles(0, 0, angle + math.pi / 2),
			RING_COLOR,
			{ material = Enum.Material.Neon, collide = false }
		)
		segment.CanTouch = false
		segment.CanQuery = false
		segment.CastShadow = false
		table.insert(parts, segment)
	end

	-- A thick invisible plug in the middle of the ring; flying through it scores.
	local trigger = block(
		folder,
		"RingTrigger",
		Vector3.new(14, RING_RADIUS * 2 - 4, RING_RADIUS * 2 - 4),
		frame * CFrame.Angles(0, math.rad(90), 0),
		RING_COLOR,
		{ shape = Enum.PartType.Cylinder, transparency = 1, collide = false }
	)
	trigger.CanQuery = false

	return { trigger = trigger, parts = parts, active = true }
end

local function buildRings(parent: Instance): { Ring }
	local rings: { Ring } = {}

	-- Three easy rings straight off the end of the runway.
	for i = 1, 3 do
		table.insert(rings, ring(parent, Vector3.new(500 + i * 170, 50 + i * 45, -130), Vector3.new(1, 0.2, 0).Unit))
	end

	-- A loop of rings around the airfield.
	local count = 24
	local function point(i: number): Vector3
		local angle = (i / count) * math.pi * 2
		local radius = 1000 + 300 * math.sin(angle * 3)
		local height = 230 + 130 * math.sin(angle * 2 + 1)
		return Vector3.new(math.cos(angle) * radius, height, math.sin(angle) * radius)
	end
	for i = 1, count do
		local here = point(i)
		local direction = (point(i + 0.05) - point(i - 0.05)).Unit
		table.insert(rings, ring(parent, here, direction))
	end

	return rings
end

function WorldBuilder.build()
	local map = Instance.new("Folder")
	map.Name = "Map"

	buildSky()
	buildOcean(map)
	local pads = buildAirfield(map)
	local landings = buildIslands(map)

	local ringFolder = Instance.new("Folder")
	ringFolder.Name = "Rings"
	ringFolder.Parent = map
	local rings = buildRings(ringFolder)

	map.Parent = Workspace

	return {
		pads = pads,
		landings = landings,
		rings = rings,
	}
end

return WorldBuilder
