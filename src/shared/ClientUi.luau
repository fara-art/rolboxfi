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

function ClientUi.revealStyle(ultra: boolean, global: boolean, phone: boolean, reduced: boolean)
	if reduced then
		return { intro = 0, hold = 3.2, particles = 0, rings = 0 }
	end
	local particles = if global then 24 elseif ultra then 16 else 8
	return {
		intro = if global then 0.62 elseif ultra then 0.46 else 0.2,
		hold = if global then 3.9 elseif ultra then 3.2 else 2.4,
		particles = if phone then math.floor(particles * 0.5) else particles,
		rings = if global then 3 elseif ultra then 2 else 1,
	}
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
