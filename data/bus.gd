## La ligne 7 (étape 22) : le bus fait le tour de la ville, dans les deux sens.
## La boucle passe par des carrefours des quartiers (data/zones/) ; les arrêts sont donnés le long
## d'une rue (« on », « at » : 0 → 1), et posés des deux côtés par scripts/world/city_gen.gd, à l'endroit
## libre et droit le plus proche.

const NUMBER := "7"

const NODES := ["c_e", "j_e", "q_nw", "q_n", "b_2", "b_1", "n_n2", "s2", "e1", "n_e", "n_c", "n_w", "h_ne",
	"r_n", "h_nw", "h_sw", "h_s", "bv", "a3", "pw", "pc", "pe", "n_w2", "k1", "k2", "c_se"]

## Dans l'ordre de la boucle.
const STOPS := [
	{"id": "carillon", "name": "Place du Carillon", "on": "grandrue", "at": 0.26},
	{"id": "criee", "name": "Quai de la Criée", "on": "quai_n1", "at": 0.5},
	{"id": "dragees", "name": "Cours des Dragées", "on": "bd2", "at": 0.7},
	{"id": "fournee", "name": "La Fournée", "on": "b_fournee3", "at": 0.4},
	{"id": "terrier", "name": "Le Terrier", "on": "terrier1", "at": 0.5},
	{"id": "cedres", "name": "Les Cèdres", "on": "cedres_e", "at": 0.5},
	{"id": "vigie", "name": "La Vigie", "on": "vigie", "at": 0.5},
	{"id": "corso", "name": "Le Corso", "on": "corso_w", "at": 0.25},
	{"id": "belvedere", "name": "Le Belvédère", "on": "belvedere2", "at": 0.5},
	{"id": "cabines", "name": "Les Cabines", "on": "cabines", "at": 0.5},
	{"id": "promenade", "name": "La Promenade", "on": "prom3", "at": 0.71},
	{"id": "corniche", "name": "La Corniche", "on": "corniche1", "at": 0.5},
	{"id": "mouettes", "name": "Rue des Mouettes", "on": "mouettes", "at": 0.5},
]
