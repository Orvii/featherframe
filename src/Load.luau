--!strict
-- Load: tells what limits the frame rate. Lowering shadows or effects helps only when the GPU is the limit; doing it
-- on a CPU-limited machine costs looks and gains nothing.

export type Reading = { Fps: number, FrameMs: number, GpuMs: number, Limit: string } -- "None" | "GPU" | "CPU" | "Unknown"

local Load = {}

-- Pure decision, separated for tests. gpuMs <= 0 means the platform does not report it.
function Load.Judge(fps: number, gpuMs: number, targetFps: number): string
	if fps >= targetFps * 0.92 then
		return "None"
	elseif gpuMs <= 0 then
		return "Unknown"
	end
	return if gpuMs >= 0.7 * 1000 / math.max(fps, 1) then "GPU" else "CPU"
end

function Load.Median(values: { number }): number
	if #values == 0 then
		return 0
	end
	local copy = table.clone(values)
	table.sort(copy)
	return copy[math.ceil(#copy / 2)]
end

return Load
