--!strict
-- SaveLogic : règles PURES de la sauvegarde (format de l'enregistrement, verrou de session, migrations, complétion).
-- Aucune API Roblox : testé automatiquement (Lune, CI). Utilisé par DataService (serveur) uniquement, mais placé
-- dans Shared pour être testable (il ne contient aucun secret : seulement des règles de format).
--
-- Enregistrement stocké dans le DataStore (format 2) :
--   { schema = 2, data = <PlayerData>, session = { id, placeId, lockedAt } | nil }
-- Format 1 (étapes 5 à 8) : le PlayerData brut, sans enveloppe ; converti automatiquement au chargement.

export type Session = {
	id: string, -- identifiant unique du serveur qui détient le profil
	placeId: number,
	lockedAt: number, -- os.time() du dernier renouvellement (chargement, sauvegarde régulière)
}

export type Record = {
	schema: number,
	data: { [any]: any }?,
	session: Session?,
}

export type Migration = (data: { [any]: any }) -> ()

local SaveLogic = {}

SaveLogic.SCHEMA = 2

-- Convertit la valeur lue dans le DataStore en enregistrement au format actuel.
function SaveLogic.toRecord(raw: unknown): Record
	if typeof(raw) ~= "table" then
		return { schema = SaveLogic.SCHEMA, data = nil, session = nil }
	end
	local value = raw :: { [any]: any }
	if value.schema == nil then
		-- Format 1 : PlayerData brut
		return { schema = SaveLogic.SCHEMA, data = value, session = nil }
	end
	local data: { [any]: any }? = if typeof(value.data) == "table" then value.data :: any else nil
	local session = value.session
	local validSession = typeof(session) == "table"
		and typeof(session.id) == "string"
		and typeof(session.lockedAt) == "number"
	return {
		schema = SaveLogic.SCHEMA,
		data = data,
		session = if validSession then session :: Session else nil,
	}
end

-- Vrai si le serveur `sessionId` peut prendre le profil : libre, déjà à lui, ou verrou abandonné
-- (pas renouvelé depuis `staleAfter` secondes : serveur planté sans avoir libéré le profil).
function SaveLogic.canClaim(session: Session?, sessionId: string, now: number, staleAfter: number): boolean
	if session == nil or session.id == sessionId then
		return true
	end
	return now - session.lockedAt >= staleAfter
end

-- Vrai si le serveur `sessionId` détient toujours le profil (condition pour écrire).
function SaveLogic.ownsSession(session: Session?, sessionId: string): boolean
	return session ~= nil and session.id == sessionId
end

export type MigrateResult = "ok" | "newer" | "invalid"

-- Applique les migrations manquantes : migrations[v] transforme une donnée de version v en version v + 1.
-- "newer" : la donnée vient d'une version du jeu plus récente que ce serveur (ne jamais l'écraser).
function SaveLogic.migrate(data: { [any]: any }, migrations: { [number]: Migration }, target: number): MigrateResult
	local version = data.version
	if version == nil then
		version = 1
	end
	if typeof(version) ~= "number" or version < 1 or version % 1 ~= 0 then
		return "invalid"
	end
	if version > target then
		return "newer"
	end
	while version < target do
		local step = migrations[version]
		if step == nil then
			return "invalid"
		end
		step(data)
		version += 1
		data.version = version
	end
	return "ok"
end

-- Ajoute les champs manquants (profil créé avant l'ajout d'un champ) sans toucher aux valeurs existantes.
-- Les tables vides du modèle (dictionnaires libres) ne sont pas fusionnées en profondeur.
function SaveLogic.reconcile(target: { [any]: any }, template: { [any]: any })
	for key, value in template do
		local current = target[key]
		-- Champ absent, ou type corrompu (ex. nombre devenu texte) : valeur par défaut plutôt que de planter
		if current == nil or typeof(value) ~= typeof(current) then
			target[key] = if typeof(value) == "table" then table.clone(value) else value
		elseif typeof(value) == "table" and next(value) ~= nil then
			SaveLogic.reconcile(current, value)
		end
	end
end

return table.freeze(SaveLogic)
