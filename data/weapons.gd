## ARMES — réglages de toutes les armes, en données.
##
## kind : "melee" (corps à corps), "stun" (immobilise sans blesser), "gun" (arme à feu).
## damage : points de santé retirés (un passant en a 60, le joueur 100).
## range : portée en mètres. arc : demi-angle visé (degrés). cooldown : secondes entre deux coups.
## knock : fait tomber la cible. stun : secondes d'immobilisation.
## Armes à feu : ammo_start (munitions fournies à l'achat), ammo_pack / ammo_price (recharge en boutique),
## pellets / spread (plombs du fusil et dispersion en degrés).
## Les prix sont provisoires : ils seront équilibrés quand l'argent se gagnera (étape 5).
## Lot D : "spray" (bombe au poivre : aveugle tout le monde dans un cône), "throw" (fumigène lancé :
## un nuage qui cache le joueur aux témoins et à la police). Une arme qui a ammo_pack se recharge
## en boutique (balles, charges, grenades). driveby : se tire par la fenêtre d'une voiture.
## combo : coups enchaînés (le troisième fait tomber). sniper : vise de loin, cible verrouillée seulement.

const ORDER := ["fists", "wrench", "bat", "knife", "pepper", "taser", "smoke", "pistol", "revolver", "smg", "shotgun", "sniper"]

const WEAPONS := {
	"fists": {
		"name": "Poings", "kind": "melee", "price": 0,
		"damage": 9, "range": 1.85, "arc": 55, "cooldown": 0.45, "knock": false, "combo": true,
	},
	"wrench": {
		"name": "Clé à molette", "kind": "melee", "price": 30, "short": "Clé",
		"damage": 18, "range": 1.9, "arc": 55, "cooldown": 0.6, "knock": false, "combo": true,
		"about": "Lourde et pas chère. Trois coups de suite, il tombe.",
	},
	"bat": {
		"name": "Batte", "kind": "melee", "price": 40,
		"damage": 26, "range": 2.0, "arc": 60, "cooldown": 0.8, "knock": true,
		"about": "Lente, mais elle fait tomber.",
	},
	"knife": {
		"name": "Couteau", "kind": "melee", "price": 60,
		"damage": 30, "range": 1.85, "arc": 45, "cooldown": 0.5, "knock": false,
		"about": "Rapide, à bout portant.",
	},
	"taser": {
		"name": "Taser", "kind": "stun", "price": 150,
		"damage": 0, "range": 7.0, "arc": 25, "cooldown": 1.6, "stun": 4.0,
		"about": "Immobilise sans blesser.",
	},
	"pepper": {
		"name": "Bombe au poivre", "kind": "spray", "price": 50, "short": "Poivre",
		"damage": 0, "range": 4.0, "arc": 32, "cooldown": 1.2, "stun": 3.0,
		"ammo_start": 6, "ammo_pack": 6, "ammo_price": 15, "unit": "charges",
		"about": "Aveugle tous ceux qui sont devant toi. Six charges.",
	},
	"smoke": {
		"name": "Fumigène", "kind": "throw", "price": 80,
		"damage": 0, "range": 11.0, "arc": 40, "cooldown": 1.0, "smoke": 6.5, "smoke_time": 14.0,
		"ammo_start": 3, "ammo_pack": 3, "ammo_price": 45, "unit": "fumigènes",
		"about": "Un nuage épais : personne ne te voit à travers. Idéal pour semer la police.",
	},
	"pistol": {
		"name": "Pistolet", "kind": "gun", "price": 400,
		"damage": 34, "range": 22.0, "arc": 30, "cooldown": 0.35,
		"ammo_start": 24, "ammo_pack": 24, "ammo_price": 40,
		"about": "Simple, précis, bruyant. Se tire aussi par la fenêtre.",
		"driveby": true,
	},
	"revolver": {
		"name": "Revolver", "kind": "gun", "price": 650,
		"damage": 60, "range": 26.0, "arc": 26, "cooldown": 0.75, "knock": true,
		"ammo_start": 12, "ammo_pack": 12, "ammo_price": 50, "driveby": true,
		"about": "Lent mais une balle suffit souvent.",
	},
	"smg": {
		"name": "Pistolet-mitrailleur", "kind": "gun", "price": 1400, "short": "Mitrailleur",
		"damage": 13, "range": 18.0, "arc": 32, "cooldown": 0.09, "jitter": 7,
		"ammo_start": 90, "ammo_pack": 60, "ammo_price": 90, "driveby": true,
		"about": "Une rafale tant que tu appuies. Parfait par la fenêtre d'une voiture.",
	},
	"shotgun": {
		"name": "Fusil à pompe", "kind": "gun", "price": 900, "short": "Fusil",
		"damage": 16, "range": 9.0, "arc": 30, "cooldown": 0.95, "pellets": 6, "spread": 22, "knock": true,
		"ammo_start": 8, "ammo_pack": 8, "ammo_price": 50,
		"about": "Terrible de près, inutile de loin.",
	},
	"sniper": {
		"name": "Fusil de précision", "kind": "gun", "price": 2500, "short": "Précision",
		"damage": 140, "range": 60.0, "arc": 10, "cooldown": 1.5, "knock": true, "sniper": true,
		"ammo_start": 6, "ammo_pack": 6, "ammo_price": 80,
		"about": "Touche à 60 m. Verrouille ta cible (visée) avant de tirer.",
	},
}
