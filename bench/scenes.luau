-- Run on the client during a Studio playtest while sample.py is recording. Edit SCENES for your map.
local TAG = "before" -- a name for this version of the game, passed to report.py
local REPEATS, SETTLE, SECONDS = 3, 1.8, 1.8
local SCENES = {
	{ "spawn", Vector3.new(0, 20, 60), Vector3.new(0, 5, 0) }, -- name, camera position, look at
}

local RunService = game:GetService("RunService")
local camera = workspace.CurrentCamera
local pose = camera.CFrame
-- before Featherframe (100000), so the module sees the benchmark camera
RunService:BindToRenderStep("BenchCamera", 1900, function()
	camera.CameraType = Enum.CameraType.Scriptable
	camera.CFrame = pose
end)
for _ = 1, REPEATS do
	for _, scene in SCENES do
		pose = CFrame.lookAt(scene[2], scene[3])
		task.wait(SETTLE)
		local start, frames, clock = DateTime.now().UnixTimestampMillis, 0, os.clock()
		while os.clock() - clock < SECONDS do
			RunService.RenderStepped:Wait()
			frames += 1
		end
		print(("ABROW,%s,%s,%d,%d,%d"):format(TAG, scene[1], start, DateTime.now().UnixTimestampMillis, frames))
	end
end
RunService:UnbindFromRenderStep("BenchCamera")
camera.CameraType = Enum.CameraType.Custom
