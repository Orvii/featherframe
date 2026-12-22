--!strict
--!native
--!optimize 2
-- View: pure camera math. No services, no state, so it can be unit tested anywhere.

export type View = {
	CFrame: CFrame,
	Eye: Vector3,
	Focal: number, -- pixels covered by one stud at a distance of one stud
	TanX: number,
	TanY: number,
	SecX: number,
	SecY: number,
}

local View = {}

-- fov: vertical field of view in degrees. margin: 1 = exact screen, 1.2 = 20% wider on every side.
function View.new(cframe: CFrame, fov: number, viewport: Vector2, margin: number?): View
	local height = math.max(viewport.Y, 1)
	local tanY = math.tan(math.rad(math.clamp(fov, 1, 120)) / 2)
	local tanX = tanY * math.max(viewport.X, 1) / height
	local wide = margin or 1
	local tx, ty = tanX * wide, tanY * wide
	return {
		CFrame = cframe,
		Eye = cframe.Position,
		Focal = height / (2 * tanY),
		TanX = tx,
		TanY = ty,
		SecX = math.sqrt(1 + tx * tx),
		SecY = math.sqrt(1 + ty * ty),
	}
end

-- True when a sphere touches the view. It never reports a visible sphere as hidden.
function View.Sees(view: View, position: Vector3, radius: number): boolean
	local p = view.CFrame:PointToObjectSpace(position)
	local depth = -p.Z
	if depth < -radius then
		return false
	end
	return math.abs(p.X) <= depth * view.TanX + radius * view.SecX
		and math.abs(p.Y) <= depth * view.TanY + radius * view.SecY
end

-- Size on screen, in pixels, of something `size` studs large at `position`. Infinite when the eye is inside it.
function View.Pixels(view: View, position: Vector3, size: number): number
	local distance = (position - view.Eye).Magnitude - size / 2
	if distance <= 0.1 then
		return math.huge
	end
	return size * view.Focal / distance
end

-- How far, in pixels, a rigid object of this radius appears to have moved between two poses.
function View.Drift(view: View, from: CFrame, to: CFrame, radius: number): number
	local moved = (to.Position - from.Position).Magnitude
	local cos = math.clamp(from.LookVector:Dot(to.LookVector), -1, 1)
	local cosUp = math.clamp(from.UpVector:Dot(to.UpVector), -1, 1)
	local turn = math.max(math.acos(cos), math.acos(cosUp))
	local distance = math.max(math.min((to.Position - view.Eye).Magnitude, (from.Position - view.Eye).Magnitude) - radius, 0.1)
	return (moved + turn * radius) * view.Focal / distance
end

return View
