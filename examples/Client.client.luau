-- StarterPlayerScripts/Client: a complete setup.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Featherframe = require(ReplicatedStorage:WaitForChild("Featherframe"))

Featherframe.Start()

-- A windmill turned by script: written only when a player could notice.
local mill = workspace:WaitForChild("Windmill") :: Model
local home = mill:GetPivot()
local gate = Featherframe.Gate({ Radius = mill:GetExtentsSize().Magnitude / 2 })
RunService.Heartbeat:Connect(function()
	local pose = home * CFrame.Angles(0, 0, os.clock() * 0.5)
	if gate:Check(pose) then
		mill:PivotTo(pose)
	end
end)

-- Lower graphics only when the graphics card is the limit. On a CPU-limited machine it costs looks and gains nothing.
Featherframe.Measured:Connect(function(load)
	if load.Limit == "GPU" then
		print(("GPU-limited: %d fps, %.1f ms"):format(load.Fps, load.GpuMs))
	end
end)
