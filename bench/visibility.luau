-- Looks for signs that are off while the player could see them. Run on the client during a playtest, with
-- Featherframe started by the game. Every frame, after the module, each sign whose centre projects onto the screen,
-- faces the camera and is larger than 3 pixels must be enabled.
-- Signs the game itself keeps off are skipped: they stay off with the camera right in front of them.
local JUMPS, PANS = 220, 6
local RunService = game:GetService("RunService")
local camera = workspace.CurrentCamera
local random = Random.new(41)
local pose = camera.CFrame
local signs, checks, wrong, off, frames = {}, 0, {}, 0, 0
for _, gui in workspace:QueryDescendants("SurfaceGui") do
	local part = gui.Adornee or gui.Parent
	if part and part:IsA("BasePart") then
		table.insert(signs, { gui = gui, part = part })
	end
end
local function face(s)
	local n = Vector3.FromNormalId(s.gui.Face)
	return s.part.CFrame:PointToWorldSpace(n * s.part.Size / 2), s.part.CFrame:VectorToWorldSpace(n)
end
RunService:BindToRenderStep("CheckCamera", 1900, function()
	camera.CameraType = Enum.CameraType.Scriptable
	camera.CFrame = pose
end)
for i = #signs, 1, -1 do
	if not signs[i].gui.Enabled then
		local center, normal = face(signs[i])
		pose = CFrame.lookAt(center + normal * 6 + Vector3.new(0, 0.1, 0), center)
		RunService.Heartbeat:Wait()
		RunService.Heartbeat:Wait()
		if not signs[i].gui.Enabled then
			table.remove(signs, i)
		end
	end
end
RunService:BindToRenderStep("CheckSigns", 200000, function()
	frames += 1
	local focal = camera.ViewportSize.Y / (2 * math.tan(math.rad(camera.FieldOfView / 2)))
	for _, s in signs do
		if not s.gui.Enabled then
			off += 1
		end
		if not s.part:IsDescendantOf(workspace) then
			continue
		end
		local center, normal = face(s)
		if (camera.CFrame.Position - center):Dot(normal) <= 0 then
			continue
		end
		local at, onScreen = camera:WorldToViewportPoint(center)
		if onScreen and at.Z > 0 and s.part.Size.Magnitude * focal / at.Z > 3 then
			checks += 1
			if not s.gui.Enabled then
				wrong[s.gui] = (wrong[s.gui] or 0) + 1
			end
		end
	end
end)
local function near(): Vector3
	return signs[random:NextInteger(1, #signs)].part.Position
end
for i = 1, JUMPS do
	local at = near()
	pose = CFrame.lookAt(at + random:NextUnitVector() * random:NextNumber(5, 250), at + random:NextUnitVector() * random:NextNumber(0, 40))
	RunService.RenderStepped:Wait()
	if i % 4 == 0 then
		task.wait(0.12)
	end
end
for _ = 1, PANS do -- creep, below the module's resting-camera threshold per frame
	local at = near()
	local from = CFrame.lookAt(at + random:NextUnitVector() * random:NextNumber(20, 120), at) * CFrame.Angles(0, 1.2, 0)
	local drift, step, angle = random:NextUnitVector() * 0.03, random:NextNumber(0.002, 0.012), 0
	pose = from
	task.wait(1.6)
	local clock = os.clock()
	while os.clock() - clock < 6 do
		angle -= step
		from += drift
		pose = from * CFrame.Angles(0, angle, 0)
		RunService.RenderStepped:Wait()
	end
end
RunService:UnbindFromRenderStep("CheckCamera")
RunService:UnbindFromRenderStep("CheckSigns")
camera.CameraType = Enum.CameraType.Custom
local total = 0
for gui, count in wrong do
	total += count
	warn(("off while visible %d times: %s"):format(count, gui:GetFullName()))
end
-- a low number of signs off means the module was not running and the result says nothing
local summary = ("%d signs, %d frames, %.0f off on average, %d checks, %d wrong"):format(#signs, frames, off / math.max(frames, 1), checks, total)
print(summary)
return summary
