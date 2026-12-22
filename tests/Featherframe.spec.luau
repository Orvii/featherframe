-- Paste into the Studio command bar with the module at ReplicatedStorage.Featherframe.
local FF = game:GetService("ReplicatedStorage").Featherframe
local View, Gate, Load = require(FF.View), require(FF.Gate), require(FF.Load)
local SCREEN = Vector2.new(1600, 900)
local TAN = math.tan(math.rad(35))
local passed, failed = 0, 0
local function test(name, body)
	local ok, err = pcall(body)
	if ok then
		passed += 1
	else
		failed += 1
		warn("FAILED " .. name .. ": " .. tostring(err))
	end
end
local function ahead()
	return View.new(CFrame.lookAt(Vector3.zero, -Vector3.zAxis), 70, SCREEN)
end
local function gate(options, focus: Vector3?)
	local now = { t = 0 }
	return Gate.new(options, function()
		return ahead(), focus
	end, function()
		return now.t
	end), now
end

test("sees ahead, not behind", function()
	assert(View.Sees(ahead(), Vector3.new(0, 0, -50), 1))
	assert(not View.Sees(ahead(), Vector3.new(0, 0, 50), 1))
end)
test("counts partly visible spheres", function()
	assert(View.Sees(ahead(), Vector3.new(0, 50 * TAN + 3, -50), 5))
	assert(not View.Sees(ahead(), Vector3.new(0, 50 * TAN + 30, -50), 5))
end)
test("never hides a visible point", function()
	local rng, view, tx = Random.new(7), ahead(), TAN * SCREEN.X / SCREEN.Y
	for _ = 1, 4000 do
		local z = rng:NextNumber(0.5, 900)
		assert(View.Sees(view, Vector3.new(rng:NextNumber(-tx, tx) * z, rng:NextNumber(-TAN, TAN) * z, -z), 0.01))
	end
end)
test("pixel size matches the projection", function()
	assert(math.abs(View.Pixels(ahead(), Vector3.new(0, 0, -1000), 1) - 900 / (2 * TAN) / 999.5) < 1e-6)
end)
test("gate writes the first pose once", function()
	local g = gate({ Radius = 5 })
	assert(g:Check(CFrame.new(0, 0, -300)))
	assert(not g:Check(CFrame.new(0, 0, -300)))
end)
test("gate skips movers behind the camera until they are stale", function()
	local g, now = gate({ Radius = 5, MaxStale = 1 })
	g:Check(CFrame.new(0, 0, 500))
	assert(not g:Check(CFrame.new(20, 0, 500)))
	now.t = 1.1
	assert(g:Check(CFrame.new(20, 0, 500)))
end)
test("gate is exact near the focus", function()
	local g = gate({ Radius = 5, Near = 80 }, Vector3.new(0, 0, 450))
	g:Check(CFrame.new(0, 0, 500))
	assert(g:Check(CFrame.new(0.01, 0, 500)))
end)
test("gate follows the pixel error in view", function()
	local g = gate({ Radius = 5, Pixels = 0.5 })
	g:Check(CFrame.new(0, 0, -1000))
	assert(not g:Check(CFrame.new(0.1, 0, -1000)))
	assert(g:Check(CFrame.new(2, 0, -1000)))
end)
test("gate never leaves a ghost behind", function()
	local g = gate({ Radius = 5 })
	g:Check(CFrame.new(0, 0, -400))
	assert(g:Check(CFrame.new(0, 0, 400)))
end)
test("load judgement", function()
	assert(Load.Judge(60, 14, 60) == "None")
	assert(Load.Judge(30, 30, 60) == "GPU")
	assert(Load.Judge(30, 5, 60) == "CPU")
	assert(Load.Judge(30, 0, 60) == "Unknown")
end)

print(("Featherframe: %d passed, %d failed"):format(passed, failed))
return passed, failed
