-- Pure presentation policy so phone sizing and first-play transitions can be tested without Studio.
local ClientUi = {}

function ClientUi.tapSide(designSize: number, scale: number): number
	-- 48 at rest leaves at least 44 during the shared button's 0.92 press animation.
	return math.max(designSize, math.ceil(48 / scale))
end

function ClientUi.hideHud(phone: boolean, windowOpen: boolean): boolean
	return phone and windowOpen
end

function ClientUi.showTutorial(active: boolean, building: boolean, windowOpen: boolean): boolean
	return active and not building and not windowOpen
end

function ClientUi.tutorialStep(current: number, totalRolls: number, hasPlot: boolean, hasPlacedStar: boolean): number
	if current >= 4 then
		return current
	elseif hasPlot and hasPlacedStar then
		return 4
	elseif totalRolls < 1 then
		return 1
	elseif not hasPlot then
		return 2
	end
	return 3
end

function ClientUi.phoneWindow(height: number, panelFraction: number, closeHeight: number): (number, number)
	local topRoom = math.ceil(closeHeight) + 8
	local bottomRoom = 8
	local panel = math.min(height * panelFraction, math.max(1, height - topRoom - bottomRoom))
	local minCenter = topRoom + panel / 2
	local maxCenter = height - bottomRoom - panel / 2
	local center = math.clamp(height * 0.56, math.min(minCenter, maxCenter), maxCenter)
	return panel / height, center / height
end

function ClientUi.newPressGate()
	local held: { [any]: boolean } = {}
	local gate = {}
	function gate:begin(key)
		held[key] = true
	end
	function gate:isHeld(): boolean
		return next(held) ~= nil
	end
	function gate:release(key): boolean
		if not held[key] then
			return false
		end
		held[key] = nil
		return not self:isHeld()
	end
	function gate:clear(): boolean
		local hadInput = self:isHeld()
		table.clear(held)
		return hadInput
	end
	return gate
end

function ClientUi.milestoneStatus(required: number, claimed: boolean, rolls: number): string
	if claimed then
		return "claimed"
	end
	return if rolls >= required then "ready" else "locked"
end

function ClientUi.milestoneSummary(milestones, claims, rolls: number): (number, number?, number)
	local ready, previous = 0, 0
	for i, milestone in milestones do
		local required = milestone.rolls
		if rolls < required then
			return ready, required, math.clamp((rolls - previous) / (required - previous), 0, 1)
		end
		if not claims[tostring(i)] then
			ready += 1
		end
		previous = required
	end
	return ready, nil, 1
end

-- Bounded timings and budgets for one continuous approach and one impact.
function ClientUi.starfallStyle(tier: string, phone: boolean, reduced: boolean, cooldown: number)
	local height = if tier == "global" then 4 elseif tier == "ultra" then 3 elseif tier == "rare" then 2 else 1
	local quick = height == 1
	local flight = if quick then math.clamp(cooldown * 0.46, 0.19, 0.48) else 0.34 + 0.24 * height
	local hold = if quick then math.clamp(cooldown - flight, 0.23, 0.56) else 0.98 + 0.36 * height
	return {
		blackout = if reduced then 0 else 1.5,
		pulse = if reduced then 0 else 0.30,
		flight = if reduced then 0 else flight,
		hold = hold,
		sparks = if reduced then 0 elseif phone then 7 + height * 3 else 14 + height * 5,
		trails = if reduced then 0 elseif phone then 6 + height else 9 + height * 2,
		rings = if reduced then 0 elseif quick then 1 else height,
		stars = if reduced then 0 elseif phone then 14 + height * 2 else 27 + height * 3,
	}
end

-- One low-opacity rise and fall, never a repeated flash.
function ClientUi.starfallPulse(elapsed: number, duration: number): number
	if duration <= 0 or elapsed <= 0 or elapsed >= duration then
		return 0
	end
	return 0.18 * math.sin(math.pi * elapsed / duration)^2
end

function ClientUi.starfallPosition(progress: number): (number, number, number)
	local t = math.clamp(progress, 0, 1)
	local p = t ^ 1.65 -- perspective acceleration
	local a = 1 - p
	-- Bezier, in screen coordinates. Sizing stays based on the viewport's short side.
	local x = a^3 * 0.93 + 3*a^2*p * 0.72 + 3*a*p^2 * 0.68 + p^3 * 0.5
	local y = a^3 * -0.07 + 3*a^2*p * 0.10 + 3*a*p^2 * 0.24 + p^3 * 0.57
	return x, y, 0.055 + 0.945 * t^3
end

-- Use on-screen width, not design units, so a scaled phone still gets a single column.
function ClientUi.upgradeColumns(width: number): number
	return if width >= 480 then 2 else 1
end

function ClientUi.upgradeAvailability(balance: number, cost: number, maxed: boolean): (string, number)
	if maxed then
		return "max", 1
	end
	return if balance >= cost then "ready" else "locked", math.clamp(balance / math.max(1, cost), 0, 1)
end

function ClientUi.upgradeAsset(value): string?
	local str = tostring(value or "")
	local id = str:match("^rbxassetid://(%d+)$") or str:match("^(%d+)$")
	return if id and tonumber(id) > 0 then "rbxassetid://" .. id else nil
end

function ClientUi.crateGrid(width: number, count: number): (number, number)
	local columns = math.clamp(math.floor((width + 8) / 88), 1, math.min(5, math.max(1, count)))
	return columns, math.min(126, math.max(1, math.floor((width - (columns - 1) * 8) / columns)))
end

return ClientUi
