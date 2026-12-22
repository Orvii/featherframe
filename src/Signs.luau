--!strict
--!native
--!optimize 2
-- Signs: switches off SurfaceGuis that cannot produce a pixel this frame and switches them back on in the same
-- frame they can. The engine keeps paying for every enabled SurfaceGui, including those behind the camera.
--
-- A sign is off only when it is (a) outside the widened view, (b) facing away from the camera, or (c) smaller than
-- one pixel. Signs near the camera are never touched. Add the attribute FeatherIgnore to a SurfaceGui to opt out.
--
-- Cost: signs that stand still are tested as whole cells first, a cell out of view costs one test, and nothing is
-- tested while the camera rests. Signs on moving parts are tested one by one.

local View = require(script.Parent.View)

type Entry = {
	gui: SurfaceGui,
	part: BasePart,
	frame: CFrame, -- part placement the fields below were computed from
	center: Vector3,
	normal: Vector3,
	radius: number,
	oneSided: boolean,
	hidden: boolean, -- switched off by us
	foreign: boolean, -- switched off by the game: hands off until the game switches it on
	unseen: number, -- when it went out of sight
	cell: Cell,
}
type Cell = {
	list: { Entry },
	center: Vector3,
	radius: number, -- covers every sign in the cell
	largest: number,
	asleep: boolean, -- every sign in it is off
	unseen: number,
	order: number,
}

export type Options = { Near: number, Linger: number, MinPixels: number }

local Signs = {}
Signs.__index = Signs

local CELL = 48
local REST_STUDS, REST_COS = 0.1, math.cos(math.rad(0.3))
local REFRESH_FRAMES = 30 -- ownership and placement of each still sign is re-read this often

local function place(e: Entry): boolean
	local part = e.part
	local cf = part.CFrame
	if cf == e.frame then
		return false
	end
	e.frame = cf
	local size, axis = part.Size, Vector3.FromNormalId(e.gui.Face)
	e.center = cf:PointToWorldSpace(axis * size / 2)
	e.normal = cf:VectorToWorldSpace(axis)
	e.radius = (size * (Vector3.one - axis:Abs())).Magnitude / 2
	e.oneSided = part:IsA("Part") and part.Shape == Enum.PartType.Block
	return true
end

local function newCell(center: Vector3, order: number): Cell
	return { list = {}, center = center, radius = 0, largest = 0, asleep = false, unseen = math.huge, order = order }
end

function Signs.new(root: Instance, options: Options)
	local self = setmetatable({
		options = options,
		index = {} :: { [Instance]: Entry },
		cells = {} :: { [Vector3]: Cell },
		moving = newCell(Vector3.zero, 0), -- signs on parts that move, scripted or simulated
		links = {} :: { RBXScriptConnection },
		frame = 0,
		made = 0,
		lastFrame = CFrame.identity,
		lastFocal = 0,
		restedAt = math.huge,
		Count = 0,
		Hidden = 0,
	}, Signs)
	local function add(d: Instance)
		if d:IsA("SurfaceGui") then
			self:Add(d)
		end
	end
	table.insert(self.links, root.DescendantAdded:Connect(add))
	table.insert(self.links, root.DescendantRemoving:Connect(function(d)
		if self.index[d] then
			self:Remove(d :: SurfaceGui)
		end
	end))
	for _, d in root:QueryDescendants("SurfaceGui") do
		add(d)
	end
	return self
end

function Signs._join(self: any, e: Entry, moving: boolean)
	local cell: Cell
	if moving then
		cell = self.moving
	else
		local c = e.center / CELL
		local key = Vector3.new(math.round(c.X), math.round(c.Y), math.round(c.Z))
		cell = self.cells[key]
		if not cell then
			self.made += 1
			cell = newCell(key * CELL, self.made)
			self.cells[key] = cell
		end
		cell.radius = math.max(cell.radius, (e.center - cell.center).Magnitude + e.radius)
		cell.largest = math.max(cell.largest, e.radius)
	end
	cell.asleep = false
	cell.unseen = math.huge
	e.cell = cell
	table.insert(cell.list, e)
	self.restedAt = math.huge
end

function Signs._leave(self: any, e: Entry)
	local list = e.cell.list
	local i = table.find(list, e)
	if i then
		list[i] = list[#list]
		table.remove(list)
	end
end

function Signs.Add(self: any, gui: SurfaceGui)
	if self.index[gui] or gui:GetAttribute("FeatherIgnore") or gui:FindFirstChildWhichIsA("VideoFrame", true) then
		return
	end
	local part = gui.Adornee or gui.Parent
	if not part or not part:IsA("BasePart") then
		return
	end
	local e = {
		gui = gui, part = part, frame = CFrame.new(math.huge, 0, 0), center = Vector3.zero, normal = Vector3.yAxis, radius = 1,
		oneSided = false, hidden = false, foreign = not gui.Enabled, unseen = math.huge,
	} :: any
	place(e)
	self.index[gui] = e
	self.Count += 1
	self:_join(e, not part.Anchored)
end

function Signs._show(self: any, e: Entry)
	if e.hidden then
		e.hidden = false
		self.Hidden -= 1
		e.gui.Enabled = true
	end
end

function Signs._hide(self: any, e: Entry)
	if e.hidden or e.foreign then
		return
	elseif e.gui.Enabled then
		e.hidden = true
		self.Hidden += 1
		e.gui.Enabled = false
	else
		e.foreign = true
	end
end

function Signs.Remove(self: any, gui: SurfaceGui)
	local e: Entry = self.index[gui]
	if e then
		self:_show(e)
		self:_leave(e)
		self.index[gui] = nil
		self.Count -= 1
	end
end

-- The game may switch a sign itself, and may move a part we took for still.
function Signs._refresh(self: any, e: Entry): boolean
	local on = e.gui.Enabled
	if on == e.hidden or e.foreign then
		if e.hidden then
			e.hidden = false
			self.Hidden -= 1
		end
		if e.foreign == on then
			e.cell.asleep = false
			self.restedAt = math.huge
		end
		e.foreign = not on
	end
	return place(e)
end

function Signs._test(self: any, e: Entry, view: View.View, now: number)
	if e.foreign then
		return
	end
	local o: Options = self.options
	local offset = view.Eye - e.center
	local distance = offset.Magnitude
	if
		distance < o.Near + e.radius
		or (
			2 * e.radius * view.Focal >= o.MinPixels * math.max(distance - e.radius, 0.1)
			and not (e.oneSided and offset:Dot(e.normal) < -0.1)
			and View.Sees(view, e.center, e.radius)
		)
	then
		e.unseen = math.huge
		if e.hidden then
			self:_show(e)
		end
	elseif not e.hidden then
		if e.unseen == math.huge then
			e.unseen = now
		elseif now - e.unseen > o.Linger then
			self:_hide(e)
		end
	end
end

function Signs.Step(self: any, view: View.View, now: number)
	local o: Options = self.options
	self.frame = (self.frame + 1) % REFRESH_FRAMES
	local turn = self.frame

	for _, e in self.moving.list do
		self:_refresh(e)
		self:_test(e, view, now)
	end

	-- resting camera: once every linger has run out nothing can change. Breathing and idle sway count as rest,
	-- they stay far inside the view margin.
	local was: CFrame, is = self.lastFrame, view.CFrame
	if
		view.Focal ~= self.lastFocal
		or (is.Position - was.Position).Magnitude > REST_STUDS
		or is.LookVector:Dot(was.LookVector) < REST_COS
		or is.UpVector:Dot(was.UpVector) < REST_COS
	then
		self.lastFrame, self.lastFocal = view.CFrame, view.Focal
		self.restedAt = now
	elseif self.restedAt == math.huge then
		self.restedAt = now
	end
	local resting = now - self.restedAt > o.Linger * 2 + 0.2

	local eye, focal = view.Eye, view.Focal
	for _, cell: Cell in self.cells do
		if cell.order % REFRESH_FRAMES == turn then
			local list = cell.list
			for i = #list, 1, -1 do
				local e = list[i]
				if self:_refresh(e) then
					self:_leave(e)
					self:_join(e, true)
				end
			end
		end
		if resting then
			continue
		end
		local distance = (cell.center - eye).Magnitude - cell.radius
		if
			distance < o.Near
			or (2 * cell.largest * focal >= o.MinPixels * distance and View.Sees(view, cell.center, cell.radius))
		then
			cell.asleep = false
			cell.unseen = math.huge
			for _, e in cell.list do
				self:_test(e, view, now)
			end
		elseif not cell.asleep then
			if cell.unseen == math.huge then
				cell.unseen = now
			elseif now - cell.unseen > o.Linger then
				for _, e in cell.list do
					self:_hide(e)
				end
				cell.asleep = true
			end
		end
	end
end

function Signs.Destroy(self: any)
	for _, c in self.links do
		c:Disconnect()
	end
	table.clear(self.links)
	for gui in table.clone(self.index) do
		self:Remove(gui)
	end
	table.clear(self.cells)
end

return Signs
