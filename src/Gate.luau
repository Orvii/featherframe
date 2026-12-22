--!strict
--!native
--!optimize 2
-- Gate: decides whether a scripted rigid object (train, lift, windmill, boat) has to be written this frame.
-- Moving hundreds of anchored parts is expensive; moving them when nobody can tell is wasted work.
--
-- Check(pose) returns true when the object is near, or when it is in view and has drifted at least `Pixels` on
-- screen since the last accepted pose. Out of view it still refreshes every `MaxStale` seconds.

local View = require(script.Parent.View)

export type Options = {
	Radius: number, -- bounding sphere of the object
	Near: number?, -- always exact within this distance of the camera or the focus (default 80)
	Pixels: number?, -- allowed screen error (default 0.5)
	MaxStale: number?, -- seconds (default 1)
}

local Gate = {}
Gate.__index = Gate

function Gate.new(options: Options, current: () -> (View.View?, Vector3?), clock: (() -> number)?)
	return setmetatable({
		radius = options.Radius,
		near = options.Near or 80,
		pixels = options.Pixels or 0.5,
		stale = options.MaxStale or 1,
		current = current,
		clock = clock or os.clock,
		pose = nil :: CFrame?,
		at = 0,
	}, Gate)
end

function Gate.Check(self: any, pose: CFrame, force: boolean?): boolean
	local now = self.clock()
	local view, focus = self.current()
	local last: CFrame? = self.pose
	local pass = force or not last or not view
	if not pass and pose ~= last then
		local v = view :: View.View
		local reach = self.near + self.radius
		local p = pose.Position
		pass = now - self.at >= self.stale
			or (p - v.Eye).Magnitude < reach
			or (focus ~= nil and (p - focus).Magnitude < reach)
			or (
				(View.Sees(v, p, self.radius) or View.Sees(v, (last :: CFrame).Position, self.radius))
				and View.Drift(v, last :: CFrame, pose, self.radius) >= self.pixels
			)
	end
	if pass then
		self.pose = pose
		self.at = now
	end
	return pass == true
end

return Gate
