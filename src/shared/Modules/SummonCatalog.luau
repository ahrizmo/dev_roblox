--!strict
-- SummonCatalog : fiche commune de tout ce que donne l'Invocation (familiers et montures), pur, testé par la CI.
-- Les identifiants sont uniques entre les deux listes (vérifié par les tests).

local MountConfig = require(script.Parent.Parent.Config.MountConfig)
local MountLogic = require(script.Parent.MountLogic)
local PetConfig = require(script.Parent.Parent.Config.PetConfig)
local PetLogic = require(script.Parent.PetLogic)

export type Entry = {
	id: string,
	kind: "Pet" | "Mount",
	displayName: string,
	rarity: string,
	icon: string,
	effect: string, -- effet affiché
}

local SummonCatalog = {}

function SummonCatalog.get(id: string): Entry?
	local pet = PetConfig.PETS[id]
	if pet then
		return {
			id = id,
			kind = "Pet",
			displayName = pet.displayName,
			rarity = pet.rarity,
			icon = pet.icon,
			effect = PetLogic.describe(pet),
		}
	end
	local mount = MountConfig.MOUNTS[id]
	if mount then
		return {
			id = id,
			kind = "Mount",
			displayName = mount.displayName,
			rarity = mount.rarity,
			icon = mount.icon,
			effect = MountLogic.describe(mount),
		}
	end
	return nil
end

return table.freeze(SummonCatalog)
