--!strict
--[[
	Featherframe - stop paying for frames nobody can see.
	A client-side performance module for Roblox that never trades looks for speed.

	local Featherframe = require(path.to.Featherframe)
	Featherframe.Start()

	  Start(options?)            begin managing SurfaceGuis and measuring load
	  Stop()                     restore everything that was changed
	  IsVisible(position, r)     can a sphere be on screen? use it to skip animation work
	  Pixels(position, size)     size on screen in pixels
	  Gate(options)              write scripted movers only when a player could notice
	  GetLoad()                  { Fps, FrameMs, GpuMs, Limit = "None" | "CPU" | "GPU" | "Unknown" }
	  GetStats()                 what is being saved, and what this module costs

	MIT licence.
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Stats = game:GetService("Stats")

local View = require(script.View)
local Signs = require(script.Signs)
local Gate = require(script.Gate)
local Load = require(script.Load)

export type Options = {
	Root: Instance?, -- where to look for SurfaceGuis (default workspace)
	Margin: number?, -- how much wider than the screen counts as visible (default 1.25)
	Near: number?, -- signs this close are never switched off (default 24 studs)
	Linger: number?, -- seconds out of sight before a sign is switched off (default 0.5)
	MinPixels: number?, -- signs smaller than this on screen are switched off (default 1)
	TargetFps: number?, -- used by GetLoad (default 60)
	Window: number?, -- seconds per load measurement (default 3)
	ManageSigns: boolean?, -- false: only measure load and answer visibility questions (default true)
}

local BIND = "Featherframe"
local PRIORITY = 100000 -- later than any camera script (Enum.RenderPriority.Last is 2000)

local Featherframe = {}

local running = false
local view: View.View? = nil
local focus: Vector3? = nil
local margin = 1.25
local signs: any = nil
local cost = 0
local reading: Load.Reading = { Fps = 0, FrameMs = 0, GpuMs = 0, Limit = "Unknown" }
local measured = Instance.new("BindableEvent")

-- Fires with a new reading once per window.
Featherframe.Measured = measured.Event

local function look()
	local camera = workspace.CurrentCamera
	if not camera then
		view = nil
		return
	end
	view = View.new(camera.CFrame, camera.FieldOfView, camera.ViewportSize, margin)
	local player = Players.LocalPlayer
	local character = player and player.Character
	local root = character and character.PrimaryPart
	focus = if root then root.Position else nil
end

local function current(): (View.View?, Vector3?)
	if not running then
		look() -- usable without Start()
	end
	return view, focus
end

function Featherframe.Start(options: Options?)
	assert(RunService:IsClient(), "Featherframe runs on the client")
	if running then
		return
	end
	running = true
	local o: Options = options or {}
	margin = o.Margin or 1.25
	local target, window = o.TargetFps or 60, o.Window or 3
	look()
	signs = if o.ManageSigns == false then nil else Signs.new(o.Root or workspace, { Near = o.Near or 24, Linger = o.Linger or 0.5, MinPixels = o.MinPixels or 1 })

	local since, frames = os.clock(), 0
	local gpu: { number } = {}
	-- after every camera script, before the frame is drawn: a sign that comes into view is on in that same frame
	RunService:BindToRenderStep(BIND, PRIORITY, function()
		local t0 = os.clock()
		look()
		if view and signs then
			signs:Step(view, t0)
		end
		frames += 1
		table.insert(gpu, Stats.RenderGPUFrameTime * 1000)
		if t0 - since >= window then
			local fps = frames / (t0 - since)
			local ms = Load.Median(gpu)
			reading = { Fps = fps, FrameMs = 1000 / fps, GpuMs = ms, Limit = Load.Judge(fps, ms, target) }
			since, frames = t0, 0
			table.clear(gpu)
			measured:Fire(reading)
		end
		cost += (os.clock() - t0 - cost) * 0.05
	end)
end

function Featherframe.Stop()
	if not running then
		return
	end
	running = false
	RunService:UnbindFromRenderStep(BIND)
	if signs then
		signs:Destroy()
		signs = nil
	end
end

function Featherframe.IsVisible(position: Vector3, radius: number?): boolean
	local v = current()
	return v == nil or View.Sees(v, position, radius or 0)
end

function Featherframe.Pixels(position: Vector3, size: number): number
	local v = current()
	return if v then View.Pixels(v, position, size) else math.huge
end

function Featherframe.Gate(options: Gate.Options)
	return Gate.new(options, current)
end

function Featherframe.GetLoad(): Load.Reading
	return table.clone(reading)
end

function Featherframe.GetStats()
	return {
		Running = running,
		Signs = if signs then signs.Count else 0,
		SignsOff = if signs then signs.Hidden else 0,
		CostMs = cost * 1000,
	}
end

return Featherframe
