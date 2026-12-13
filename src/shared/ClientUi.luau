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

return ClientUi
