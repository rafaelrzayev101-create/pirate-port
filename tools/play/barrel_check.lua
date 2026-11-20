--# selene: allow(global_usage) -- `shared` carries the check between MCP calls
-- Play check through Studio's MCP (execute_luau on the Client), stage 4
-- plan, S3: barrels before the docks. The runner (run_barrel_check.py)
-- calls one step a time (%STEP%):
--   "setup"   follow State_Sync into shared.ppBarrel (the profile, coin and
--             egg events), resync, report play seconds and ships at sea;
--   "state"   coins, coin events, egg events, play seconds, ships at sea;
--   "park"    the camera behind and above the own dock looking out to sea,
--             zoom pinned (the runner has the server put the character
--             there: a client's move of an anchored part doesn't reach it);
--   "away"    the same over a point 140 studs inland (for "too far");
--   "list"    every barrel: id, spot, screen point (as the mouse counts:
--             WorldToScreenPoint), on screen, hidden for
--             this client, the detector's distance, taken by;
--   "walk"    the character walks (Humanoid:MoveTo, jumping every 0.4 s)
--             to %X%, %Z% -- as a player runs with jump held; up to 9 s;
--   "aim"     the camera from behind the character at barrel %ID% (0: the
--             newest not taken), swung %YAW% degrees round it, zoom pinned;
--   "hover"   what the mouse is over now (Mouse.Target) and its barrel's
--             id, if it is part of one;
--   "restore" the character free again, the zoom back.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local remotes = ReplicatedStorage:WaitForChild("Remotes")
local devRemotes = ReplicatedStorage:WaitForChild("DevRemotes")
local player = Players.LocalPlayer
local step = "%STEP%"

local function ownPlotX(): number?
	for _, plot in workspace.Port.Plots:GetChildren() do
		if plot:GetAttribute("OwnerUserId") == player.UserId then
			local index = tonumber(string.match(plot.Name, "%d+$")) :: number
			return (index - 4.5) * 85
		end
	end
	return nil
end

local function atSea(data): number
	local count = 0
	local now = workspace:GetServerTimeNow()
	for _, ship in (data and data.ships) or {} do
		local voyage = ship.voyage
		if voyage ~= nil and now < voyage.departedAt + voyage.duration then
			count += 1
		end
	end
	return count
end

if step == "setup" then
	if shared.ppBarrel and shared.ppBarrel.connection then
		shared.ppBarrel.connection:Disconnect()
	end
	local pp = { data = nil, coinEvents = 0, lastCoins = 0, eggEvents = 0 }
	shared.ppBarrel = pp
	pp.connection = remotes:WaitForChild("State_Sync").OnClientEvent:Connect(function(payload)
		if payload.full or pp.data == nil then
			pp.data = {}
		end
		for key, value in payload.changed do
			pp.data[key] = value
		end
		for _, event in payload.events do
			if event.kind == "coins" then
				pp.coinEvents += 1
				pp.lastCoins = event.amount
			elseif event.kind == "egg_opened" or event.kind == "egg" then
				pp.eggEvents += 1
			end
		end
	end)
	devRemotes:WaitForChild("Dev_Resync"):FireServer()
	local deadline = os.clock() + 10
	while pp.data == nil or pp.data.stats == nil do
		if os.clock() > deadline then
			return "no profile"
		end
		task.wait(0.2)
	end
	return string.format(
		"ready play=%d atSea=%d plotX=%s",
		pp.data.stats.playSeconds,
		atSea(pp.data),
		tostring(ownPlotX())
	)
elseif step == "state" then
	local pp = shared.ppBarrel
	local data = pp.data
	return string.format(
		"coins=%.0f coinEvents=%d lastCoins=%.0f eggEvents=%d play=%d atSea=%d",
		data.coins + (data.coinRemainder or 0),
		pp.coinEvents,
		pp.lastCoins,
		pp.eggEvents,
		data.stats.playSeconds,
		atSea(data)
	)
elseif step == "park" or step == "away" then
	local x = ownPlotX() :: number
	shared.ppBarrelZoom = shared.ppBarrelZoom or { player.CameraMinZoomDistance, player.CameraMaxZoomDistance }
	local at = if step == "park" then Vector3.new(x, 4, 26) else Vector3.new(x, 4, 26 - 140)
	local camera = workspace.CurrentCamera
	local position = at + Vector3.new(0, 16, -20)
	local distance = (position - at).Magnitude
	player.CameraMaxZoomDistance = distance
	player.CameraMinZoomDistance = distance
	camera.CameraType = Enum.CameraType.Custom
	camera.CFrame = CFrame.lookAt(position, at + Vector3.new(0, 0, 10))
	return `{step} at {math.floor(at.X)}, {math.floor(at.Z)}`
elseif step == "list" then
	local camera = workspace.CurrentCamera
	local root = player.Character:FindFirstChild("HumanoidRootPart") :: BasePart
	local lines = {}
	for _, model in workspace.Barrels:GetChildren() do
		if model:IsA("Model") then
			local pos = model:GetPivot().Position
			-- Screen points (the top bar left out), as the mouse counts them.
			local screen, on = camera:WorldToScreenPoint(pos)
			local part = model:FindFirstChildWhichIsA("BasePart")
			local detector = model:FindFirstChildOfClass("ClickDetector")
			table.insert(
				lines,
				string.format(
					"barrel id=%d look=%s x=%.1f z=%.1f screen=%d,%d on=%s hidden=%s detector=%d dist=%.0f taken=%s",
					model:GetAttribute("BarrelId") or -1,
					tostring(model:GetAttribute("Look")),
					pos.X,
					pos.Z,
					screen.X,
					screen.Y,
					tostring(on),
					tostring(part ~= nil and part.LocalTransparencyModifier == 1),
					detector and detector.MaxActivationDistance or -1,
					(root.Position - pos).Magnitude,
					tostring(model:GetAttribute("TakenBy"))
				)
			)
		end
	end
	return `count={#lines}\n` .. table.concat(lines, "\n")
elseif step == "walk" then
	local character = player.Character
	local humanoid = character:FindFirstChildOfClass("Humanoid") :: Humanoid
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart
	root.Anchored = false
	local target = Vector3.new(tonumber("%X%") :: number, root.Position.Y, tonumber("%Z%") :: number)
	local started = os.clock()
	local lastJump = 0
	humanoid:MoveTo(target)
	while os.clock() - started < 9 do
		local flat = Vector3.new(root.Position.X - target.X, 0, root.Position.Z - target.Z)
		if flat.Magnitude < 3 then
			break
		end
		if os.clock() - lastJump > 0.4 then
			humanoid.Jump = true
			lastJump = os.clock()
		end
		humanoid:MoveTo(target)
		task.wait(0.1)
	end
	return string.format("walked to %.0f, %.0f in %.1f s", root.Position.X, root.Position.Z, os.clock() - started)
elseif step == "aim" then
	local root = player.Character:FindFirstChild("HumanoidRootPart") :: BasePart
	-- %ID%: this barrel (0: the newest not taken).
	local wanted = tonumber("%ID%") or 0
	local newest = nil
	for _, model in workspace.Barrels:GetChildren() do
		if model:IsA("Model") and model:GetAttribute("TakenBy") == nil then
			local id = (model:GetAttribute("BarrelId") or 0) :: number
			if wanted > 0 then
				if id == wanted then
					newest = model
				end
			elseif newest == nil or id > (newest:GetAttribute("BarrelId") or 0) then
				newest = model
			end
		end
	end
	if newest == nil then
		return "no barrel"
	end
	shared.ppBarrelZoom = shared.ppBarrelZoom or { player.CameraMinZoomDistance, player.CameraMaxZoomDistance }
	local at = newest:GetPivot().Position
	local from = root.Position
	-- %YAW%: degrees to swing the camera round the barrel (a boat or a sign
	-- in the line of sight: the runner tries another side).
	local yaw = math.rad(tonumber("%YAW%") or 0)
	local back = CFrame.Angles(0, yaw, 0):VectorToWorldSpace((Vector3.new(from.X - at.X, 0, from.Z - at.Z)).Unit)
	-- Steep enough that the line of sight clears the docks' name signs (y 7-8)
	-- and the decks' ends between the character and the barrel.
	local position = from + back * 10 + Vector3.new(0, 40, 0)
	local distance = (position - (from + Vector3.new(0, 1.5, 0))).Magnitude
	player.CameraMaxZoomDistance = distance
	player.CameraMinZoomDistance = distance
	workspace.CurrentCamera.CFrame = CFrame.lookAt(position, at)
	return `aim at barrel {newest:GetAttribute("BarrelId")}`
elseif step == "hover" then
	local target = player:GetMouse().Target
	local barrelId = nil
	local node = target
	while node ~= nil and node ~= workspace do
		if node:GetAttribute("BarrelId") ~= nil then
			barrelId = node:GetAttribute("BarrelId")
			break
		end
		node = node.Parent
	end
	return `target={if target then target:GetFullName() else "nil"} barrel={barrelId or "none"}`
elseif step == "restore" then
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if root ~= nil then
		root.Anchored = false
	end
	if shared.ppBarrelZoom then
		player.CameraMinZoomDistance, player.CameraMaxZoomDistance = shared.ppBarrelZoom[1], shared.ppBarrelZoom[2]
		shared.ppBarrelZoom = nil
	end
	if shared.ppBarrel and shared.ppBarrel.connection then
		shared.ppBarrel.connection:Disconnect()
	end
	return "restored"
end
return "unknown step " .. step
