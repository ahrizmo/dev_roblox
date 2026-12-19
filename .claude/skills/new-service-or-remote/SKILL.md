---
name: new-service-or-remote
description: Modèles et checklist pour créer un Service serveur, un Controller client, un RemoteEvent ou un champ de sauvegarde dans Hook Hunters, en respectant l'architecture Rojo (enregistrement explicite, init/start), les remotes centralisés et les règles anti-exploit. À utiliser quand l'utilisateur dit « crée un service », « nouveau controller », « ajoute un remote », « le client doit demander au serveur de… », « sauvegarde ce champ ».
---

# new-service-or-remote

Références : sections 4 (structure), 10 (remotes), 11 (sécurité) de `CLAUDE.md`. Modèle à suivre :
`src/server/Services/InventoryService.luau` (handlers sûrs) et le flux du sprint décrit dans `CLAUDE.md`.

## 1. Service serveur

Fichier `src/server/Services/<Nom>Service.luau` :

```luau
--!strict
-- <Rôle du service, et pourquoi il existe.>

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config.NomConfig) -- toutes les valeurs dans une config
local DataService = require(script.Parent.DataService)
local RateLimiter = require(ReplicatedStorage.Shared.Modules.RateLimiter)
local Remotes = require(ReplicatedStorage.Shared.Remotes)

local NomService = {}

local requestLimiter = RateLimiter.new(4, 6) -- requêtes/s, rafale

local function onRequest(player: Player, itemId: unknown)
	-- 1. débit  2. types et bornes  3. droits / état  4. effet calculé par le serveur
	if not requestLimiter:allow(player) then
		return
	end
	if typeof(itemId) ~= "string" or #itemId > 32 or Config.ITEMS[itemId] == nil then
		return
	end
	local data = DataService.get(player)
	if data == nil then
		return
	end
	-- ... vérifier possession / distance / solde, puis appliquer
	DataService.markDirty(player)
end

function NomService.init()
	-- préparation, sans dépendre de l'état des autres services
end

function NomService.start()
	Remotes.getEvent("RequestNomAction").OnServerEvent:Connect(onRequest)
	Players.PlayerRemoving:Connect(function(player)
		requestLimiter:remove(player)
	end)
end

return NomService
```

Puis l'**enregistrer** dans `src/server/init.server.luau` avec `register("NomService", require(...))`, à la bonne
place : l'ordre de la liste est l'ordre de `init()` (après `DataService` et les services dont il dépend). Pas de
`require` dynamique.

## 2. Controller client

Fichier `src/client/Controllers/<Nom>Controller.luau`, même forme `init()` / `start()`, enregistré dans
`src/client/init.client.luau`. Le client **affiche, capte les entrées et demande** ; il ne décide jamais d'un résultat.
L'interface va dans `src/client/UI/` (construite en code, réutiliser `UI/Window` pour fenêtres, cartes, boutons, toasts).
Lire l'état depuis les **attributs écrits par le serveur** sur le `Player` (noms dans `Constants.luau`).

## 3. Remote

Dans `src/shared/Remotes.luau`, ajouter le nom **à la fois** :
- dans le type `EventName` (ou `UnreliableEventName`), avec un commentaire `-- client -> serveur : (args typés)` ;
- dans la liste `EVENT_NAMES` (ou `UNRELIABLE_EVENT_NAMES`).

Règles :
- Nom = intention, verbe + nom : `RequestX` (client -> serveur), `XUpdated` / `XEvent` / `XResult` (serveur -> client).
- `RemoteEvent` par défaut ; `UnreliableRemoteEvent` pour l'état fréquent non critique ; jamais `InvokeClient`.
- Remote réservé à Studio : le préfixer `Debug` et l'ignorer côté serveur si `not RunService:IsStudio()`.

## 4. Checklist de sécurité du handler (obligatoire)

- [ ] Débit limité (`RateLimiter`) et limiteur nettoyé à `PlayerRemoving`.
- [ ] Chaque argument typé `unknown` puis vérifié (`typeof`, nombres finis `x == x and math.abs(x) < math.huge`,
      chaînes ≤ 32 caractères, instances : `IsA` + appartenance attendue).
- [ ] Valeurs dans une liste blanche (id présent dans une config).
- [ ] Droits : possession, solde (`CurrencyService.spend` retourne faux = refus), distance revérifiée côté serveur,
      état compatible (`InLobby`, `IsCapturing`…).
- [ ] Le client envoie une **intention**, jamais un résultat (montant, réussite, position finale).
- [ ] Aucun texte libre affiché à d'autres joueurs sans `TextService` (filtrage).
- [ ] Monnaie uniquement via `CurrencyService.add / spend`, appelés par des services serveur.

## 5. Sauvegarde (nouveau champ de profil)

1. Ajouter le champ au type `PlayerData` dans `src/shared/Types.luau`.
2. Ajouter sa valeur par défaut dans `defaultData()` de `src/server/Services/DataService.luau`.
   Un champ simple manquant est complété au chargement par `SaveLogic.reconcile` : **pas de migration nécessaire**.
3. Migration seulement si une donnée existante doit être **transformée** (renommage, changement de format) :
   ajouter `MIGRATIONS[v]` (v -> v + 1) et incrémenter `DATA_VERSION`. Ne jamais modifier une migration publiée.
   Ajouter un test dans `tests/run.luau` (section sauvegarde).
4. Après modification : `DataService.markDirty(player)` (sauvegarde périodique) ; `DataService.saveNow` seulement
   pour un achat Robux (voir `PurchaseService`).

## 6. Fin

- Mettre à jour `CLAUDE.md` : arbre de la section 4, et les choix de conception de l'étape en cours.
- Lancer `roblox-preflight`. Proposer un test abusif dans Studio (arguments invalides, spam, départ en pleine action).
