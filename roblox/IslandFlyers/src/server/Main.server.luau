-- Island Flyers: server game logic.
-- Builds the map, spawns planes and helicopters at the kiosks, hands flight
-- control to whoever is in the pilot seat, and scores rings and deliveries.

local CollectionService = game:GetService("CollectionService")
local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local VehicleBuilder = require(script.Parent.VehicleBuilder)
local WorldBuilder = require(script.Parent.WorldBuilder)

local RING_REWARD = 10
local RING_RESPAWN_SECONDS = 20
local DELIVERY_REWARD = 50
local DELIVERY_MAX_SPEED = 25
local DELIVERY_RADIUS = 20
local DELIVERY_HEIGHT = 14
local PAD_CLEAR_RADIUS = 34
local STAT_NAMES = { "Coins", "Rings", "Deliveries" }

local rewardEvent = Instance.new("RemoteEvent")
rewardEvent.Name = "IslandFlyersReward"
rewardEvent.Parent = ReplicatedStorage

local respawnEvent = Instance.new("RemoteEvent")
respawnEvent.Name = "IslandFlyersRespawn"
respawnEvent.Parent = ReplicatedStorage

local world = WorldBuilder.build()

local vehicleFolder = Instance.new("Folder")
vehicleFolder.Name = "Vehicles"
vehicleFolder.Parent = Workspace

local vehicles: { [Player]: Model } = {}

---------------------------------------------------------------------------
-- Saved stats

local store: DataStore? = nil
pcall(function()
	store = DataStoreService:GetDataStore("IslandFlyers_v1")
end)

local function statValue(player: Player, name: string): IntValue?
	local stats = player:FindFirstChild("leaderstats")
	local value = stats and stats:FindFirstChild(name)
	if value and value:IsA("IntValue") then
		return value
	end
	return nil
end

local function addStat(player: Player, name: string, amount: number)
	local value = statValue(player, name)
	if value then
		value.Value += amount
	end
end

local function savePlayer(player: Player)
	if not store or not player:GetAttribute("StatsLoaded") then
		return
	end
	local data = {}
	for _, name in STAT_NAMES do
		local value = statValue(player, name)
		data[name] = if value then value.Value else 0
	end
	local dataStore = store
	pcall(function()
		dataStore:SetAsync("player_" .. player.UserId, data)
	end)
end

local function onPlayerAdded(player: Player)
	local stats = Instance.new("Folder")
	stats.Name = "leaderstats"
	for _, name in STAT_NAMES do
		local value = Instance.new("IntValue")
		value.Name = name
		value.Parent = stats
	end
	stats.Parent = player

	if store then
		local dataStore = store
		local ok, data = pcall(function()
			return dataStore:GetAsync("player_" .. player.UserId)
		end)
		if ok then
			if type(data) == "table" then
				for _, name in STAT_NAMES do
					local value = statValue(player, name)
					if value and type(data[name]) == "number" then
						value.Value += data[name]
					end
				end
			end
			-- Only save back if loading worked, so a failed load never wipes progress.
			player:SetAttribute("StatsLoaded", true)
		end
	end
end

---------------------------------------------------------------------------
-- Vehicles

local function removeVehicle(player: Player)
	local model = vehicles[player]
	vehicles[player] = nil
	if model then
		model:Destroy()
	end
end

local function pilotSeat(model: Instance): VehicleSeat?
	local seat = model:FindFirstChild("PilotSeat")
	if seat and seat:IsA("VehicleSeat") then
		return seat
	end
	return nil
end

local function hookVehicle(model: Model)
	local root = model.PrimaryPart
	local seat = pilotSeat(model)
	if not root or not seat then
		return
	end
	local prompt = root:FindFirstChildOfClass("ProximityPrompt")

	seat:GetPropertyChangedSignal("Occupant"):Connect(function()
		local humanoid = seat.Occupant
		local pilot = humanoid and Players:GetPlayerFromCharacter(humanoid.Parent)
		model:SetAttribute("EngineOn", pilot ~= nil)
		if prompt then
			prompt.Enabled = humanoid == nil
		end
		-- The pilot's own client simulates the aircraft while they fly it.
		pcall(function()
			if pilot then
				root:SetNetworkOwner(pilot)
			else
				root:SetNetworkOwnershipAuto()
			end
		end)
	end)

	if prompt then
		prompt.Triggered:Connect(function(player)
			local character = player.Character
			local humanoid = character and character:FindFirstChildOfClass("Humanoid")
			if humanoid and humanoid.Health > 0 and not seat.Occupant then
				seat:Sit(humanoid)
			end
		end)
	end
end

local function spawnVehicle(player: Player, pad)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 or humanoid.SeatPart then
		return
	end

	-- Clear abandoned aircraft off the pad; leave it alone if someone is in one.
	for _, other in CollectionService:GetTagged(VehicleBuilder.VEHICLE_TAG) do
		if other:IsA("Model") and other.PrimaryPart and other:IsDescendantOf(Workspace) then
			if (other.PrimaryPart.Position - pad.position).Magnitude < PAD_CLEAR_RADIUS then
				local seat = pilotSeat(other)
				if seat and seat.Occupant then
					rewardEvent:FireClient(player, 0, "That pad is in use. Try another one.")
					return
				end
				other:Destroy()
			end
		end
	end

	removeVehicle(player)

	local model = VehicleBuilder.build(pad.kind, player.UserId)
	model:SetAttribute("OwnerUserId", player.UserId)
	local lift = VehicleBuilder.GROUND_OFFSET[pad.kind] + 0.6
	model:PivotTo(pad.spawnCFrame + Vector3.new(0, lift, 0))
	model.Parent = vehicleFolder
	hookVehicle(model)
	vehicles[player] = model

	task.delay(0.3, function()
		local seat = pilotSeat(model)
		if seat and model.Parent and humanoid.Health > 0 and not seat.Occupant and not humanoid.SeatPart then
			seat:Sit(humanoid)
		end
	end)
end

for _, pad in world.pads do
	pad.prompt.Triggered:Connect(function(player)
		spawnVehicle(player, pad)
	end)
end

-- Who is flying the aircraft that this part belongs to?
local function pilotFromHit(hit: BasePart): (Player?, Model?)
	local model = hit:FindFirstAncestorWhichIsA("Model")
	while model do
		if CollectionService:HasTag(model, VehicleBuilder.VEHICLE_TAG) then
			local seat = pilotSeat(model)
			local humanoid = seat and seat.Occupant
			if humanoid then
				return Players:GetPlayerFromCharacter(humanoid.Parent), model
			end
			return nil, nil
		end
		local player = Players:GetPlayerFromCharacter(model)
		if player then
			local humanoid = model:FindFirstChildOfClass("Humanoid")
			local seat = humanoid and humanoid.SeatPart
			local vehicle = seat and seat.Parent
			if vehicle and vehicle:IsA("Model") and CollectionService:HasTag(vehicle, VehicleBuilder.VEHICLE_TAG) then
				return player, vehicle
			end
			return nil, nil
		end
		model = model:FindFirstAncestorWhichIsA("Model")
	end
	return nil, nil
end

---------------------------------------------------------------------------
-- Rings

local function setRingActive(ring, active: boolean)
	ring.active = active
	for _, part in ring.parts do
		part.Transparency = if active then 0 else 0.85
	end
end

for _, ring in world.rings do
	ring.trigger.Touched:Connect(function(hit)
		if not ring.active then
			return
		end
		local player = pilotFromHit(hit)
		if not player then
			return
		end
		setRingActive(ring, false)
		addStat(player, "Coins", RING_REWARD)
		addStat(player, "Rings", 1)
		rewardEvent:FireClient(player, RING_REWARD, "Ring!")
		task.delay(RING_RESPAWN_SECONDS, setRingActive, ring, true)
	end)
end

---------------------------------------------------------------------------
-- Helicopter deliveries: land on the pad with the green beacon.

local random = Random.new()
local targetIndex = 0

local function chooseTarget()
	local nextIndex = targetIndex
	while nextIndex == targetIndex do
		nextIndex = random:NextInteger(1, #world.landings)
	end
	targetIndex = nextIndex
	for index, landing in world.landings do
		landing.beacon.Transparency = if index == targetIndex then 0.55 else 1
	end
	local target = world.landings[targetIndex]
	Workspace:SetAttribute("DeliveryName", target.name)
	Workspace:SetAttribute("DeliveryPosition", target.position)
end

-- A helicopter counts as delivered once it is low over the target pad and
-- has slowed right down.
local function checkDelivery()
	local target = world.landings[targetIndex]
	for _, vehicle in CollectionService:GetTagged(VehicleBuilder.VEHICLE_TAG) do
		if not vehicle:IsA("Model") or vehicle:GetAttribute("VehicleType") ~= "Helicopter" then
			continue
		end
		local root = vehicle.PrimaryPart
		local seat = pilotSeat(vehicle)
		local humanoid = seat and seat.Occupant
		local player = humanoid and Players:GetPlayerFromCharacter(humanoid.Parent)
		if not root or not player then
			continue
		end
		local offset = root.Position - target.position
		local sideways = Vector3.new(offset.X, 0, offset.Z).Magnitude
		local slow = root.AssemblyLinearVelocity.Magnitude < DELIVERY_MAX_SPEED
		if sideways < DELIVERY_RADIUS and offset.Y > 0 and offset.Y < DELIVERY_HEIGHT and slow then
			addStat(player, "Coins", DELIVERY_REWARD)
			addStat(player, "Deliveries", 1)
			rewardEvent:FireClient(player, DELIVERY_REWARD, "Delivered to " .. target.name .. "!")
			chooseTarget()
			return
		end
	end
end

chooseTarget()

task.spawn(function()
	while true do
		task.wait(0.4)
		checkDelivery()
	end
end)

---------------------------------------------------------------------------
-- Players

local lastRespawn: { [Player]: number } = {}

respawnEvent.OnServerEvent:Connect(function(player)
	local now = os.clock()
	if now - (lastRespawn[player] or 0) < 3 then
		return
	end
	lastRespawn[player] = now
	removeVehicle(player)
	player:LoadCharacter()
end)

Players.PlayerAdded:Connect(onPlayerAdded)
for _, player in Players:GetPlayers() do
	task.spawn(onPlayerAdded, player)
end

Players.PlayerRemoving:Connect(function(player)
	removeVehicle(player)
	lastRespawn[player] = nil
	savePlayer(player)
end)

game:BindToClose(function()
	for _, player in Players:GetPlayers() do
		savePlayer(player)
	end
end)
