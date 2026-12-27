--!strict
-- ShortNumber : grands nombres lisibles (« 12,345 », « 1.24M », « 38.5B »). Les PV du mode Infini n'ont pas de plafond.
-- Module PUR (aucune API Roblox) : testé par la CI.

local UNITS = { "M", "B", "T", "Qa", "Qi", "Sx", "Sp", "Oc", "No", "Dc" }

local ShortNumber = {}

-- Entier groupé par milliers sous le million ; au-delà, trois chiffres utiles et une lettre
function ShortNumber.format(value: number): string
	if value ~= value then
		return "0"
	elseif value < 999_999.5 then
		local grouped = tostring(math.floor(value + 0.5)):reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", "")
		return grouped
	end
	local unit = 1
	local scaled = value / 1_000_000
	while scaled >= 999.5 and unit < #UNITS do
		scaled /= 1000
		unit += 1
	end
	if scaled >= 999.5 then
		return string.format("%.2e", value)
	end
	local digits = if scaled >= 99.95 then "%.0f" elseif scaled >= 9.995 then "%.1f" else "%.2f"
	return string.format(digits, scaled) .. UNITS[unit]
end

return table.freeze(ShortNumber)
