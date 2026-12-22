--!strict
-- MountLogic : règles des montures (pur, testé par la CI).

local MountConfig = require(script.Parent.Parent.Config.MountConfig)
local SprintConfig = require(script.Parent.Parent.Config.SprintConfig)

local MountLogic = {}

export type RideContext = {
	wantsRide: boolean, -- demande du joueur
	alive: boolean,
	sitting: boolean,
	capturing: boolean,
	onParkour: boolean, -- la vitesse rendrait les sauts trop faciles
}

-- Monture choisie valide (connue et possédée), sinon nil.
function MountLogic.active(owned: { [string]: boolean }, equipped: string): MountConfig.MountDef?
	return if owned[equipped] then MountConfig.MOUNTS[equipped] else nil
end

function MountLogic.canRide(context: RideContext): boolean
	return context.wantsRide
		and context.alive
		and not context.sitting
		and not context.capturing
		and not context.onParkour
end

function MountLogic.describe(mount: MountConfig.MountDef): string
	local gain = math.floor((mount.speed / SprintConfig.SPRINT_SPEED - 1) * 100 + 0.5)
	return `Vitesse {mount.speed} (+{gain} % sur le sprint)`
end

return table.freeze(MountLogic)
