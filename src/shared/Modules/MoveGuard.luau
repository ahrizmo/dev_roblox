--!strict
-- MoveGuard : règles PURES du garde-fou de déplacement (SecurityService), testées par Lune.
-- Seules les distances HORIZONTALES comptent (chutes et sauts jamais fautifs).
-- Une téléportation du serveur annonce sa DESTINATION : la position suivante doit en être proche. Oublier simplement
-- la dernière position laissait un tricheur aller n'importe où juste après un voyage (bouton « Hub ») ou une réapparition.

export type Point = { x: number, y: number, z: number }

export type Track = {
	valid: Point?, -- dernière position acceptée ; nil = nouveau personnage, pas encore mesuré
	lastCheck: number,
	strikes: number, -- mesures fautives d'affilée
}

local MoveGuard = {}

MoveGuard.STRIKES_TO_CORRECT = 2
MoveGuard.SPAWN_RADIUS = 60 -- un nouveau personnage est mesuré moins d'une seconde après son apparition

function MoveGuard.new(now: number): Track
	return { valid = nil, lastCheck = now, strikes = 0 }
end

-- Téléportation décidée par le serveur : la destination devient la référence
function MoveGuard.expect(track: Track, destination: Point)
	track.valid = destination
	track.strikes = 0
end

-- Personnage mort, absent ou tout juste créé
function MoveGuard.forget(track: Track)
	track.valid = nil
	track.strikes = 0
end

local function horizontal(a: Point, b: Point): number
	return math.sqrt((a.x - b.x) ^ 2 + (a.z - b.z) ^ 2)
end

-- Une mesure. `allowed` : vitesse acceptée (studs/s) ; `spawn` : point d'apparition le plus proche (nil = inconnu).
-- Renvoie la position où ramener le joueur, ou nil si tout va bien.
function MoveGuard.step(track: Track, position: Point, allowed: number, now: number, spawn: Point?): Point?
	local dt = now - track.lastCheck
	track.lastCheck = now
	local valid = track.valid
	if valid == nil then
		if spawn and horizontal(position, spawn) > MoveGuard.SPAWN_RADIUS then
			track.valid = spawn
			track.strikes = 1
		else
			track.valid = position
		end
		return nil
	end
	if dt <= 0 then
		return nil
	end
	if horizontal(position, valid) / dt <= allowed then
		track.strikes = 0
		track.valid = position
		return nil
	end
	track.strikes += 1
	if track.strikes < MoveGuard.STRIKES_TO_CORRECT then
		return nil
	end
	track.strikes = 0
	return valid -- la référence reste celle d'avant
end

return table.freeze(MoveGuard)
