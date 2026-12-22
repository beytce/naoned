extends RefCounted
## Commerces de rez-de-chaussée des maisons générées (décor : on n'y entre pas).
## Chaque sorte : enseignes possibles, couleur du bandeau, store en toile (awning), terrasse sur le
## trottoir (terrace), enseigne en drapeau (flag : "cross" pharmacie, "tabac" losange rouge).
## Noms inventés pour Port-Mirabelle.

const KINDS := {
	"boulangerie": {"names": ["Boulangerie", "Au Fournil", "Pain Doré", "Boulangerie du Carillon"], "color": "#b9803e", "awning": true},
	"cafe": {"names": ["Café des Amis", "Le Petit Zinc", "Café du Port", "Bar de la Marine", "Le Comptoir"], "color": "#8a2f2a", "awning": true, "terrace": true},
	"pharmacie": {"names": ["Pharmacie"], "color": "#2f8a55", "flag": "cross"},
	"tabac": {"names": ["Tabac Presse", "Le Diplomate", "Tabac du Cours"], "color": "#3a4a6a", "flag": "tabac"},
	"pizzeria": {"names": ["Pizzeria Chez Nino", "Pizza Mirabelle", "Le Four à Bois"], "color": "#2f6a3a", "awning": true, "terrace": true},
	"fleurs": {"names": ["Fleurs", "L'Atelier Floral", "Mimosa"], "color": "#6a8a3a", "awning": true},
	"coiffure": {"names": ["Coiffure", "Salon Ondine", "Ciseaux d'Or"], "color": "#4a3a5a"},
	"boucherie": {"names": ["Boucherie", "Boucherie du Marché"], "color": "#9a2a2a", "awning": true},
	"epicerie": {"names": ["Épicerie", "Primeurs", "Alimentation Générale"], "color": "#3a6a4a", "awning": true},
	"laverie": {"names": ["Laverie", "Lavomatic du Quai"], "color": "#2f6a9a"},
	"librairie": {"names": ["Librairie", "Le Marque-Page"], "color": "#5a3a2a"},
	"agence": {"names": ["Immobilier", "Agence du Soleil"], "color": "#2a4a7a"},
	"glacier": {"names": ["Glaces", "Sorbets & Cie"], "color": "#d86a8a", "awning": true, "terrace": true},
	"bar": {"names": ["Bar Le Phare", "Le Zinc", "Bar des Sports"], "color": "#5a2a3a", "awning": true, "terrace": true},
}

## Sortes de commerces par style de quartier (une sorte peut revenir plusieurs fois : plus courante).
const BY_STYLE := {
	"panier": ["boulangerie", "cafe", "cafe", "pharmacie", "tabac", "pizzeria", "fleurs", "coiffure", "epicerie", "bar"],
	"village": ["boulangerie", "cafe", "fleurs", "boucherie", "tabac", "coiffure"],
	"port": ["cafe", "bar", "bar", "tabac", "pizzeria", "boucherie", "epicerie", "laverie"],
	"dock": ["bar", "cafe", "tabac", "laverie"],
	"cours": ["cafe", "cafe", "boulangerie", "pharmacie", "librairie", "tabac", "fleurs", "agence", "pizzeria"],
	"biscuit": ["epicerie", "laverie", "tabac", "coiffure", "pizzeria", "boulangerie", "bar"],
	"plage": ["glacier", "cafe", "bar", "pizzeria", "tabac", "agence"],
	"pralines": ["boulangerie", "fleurs", "pharmacie", "agence", "librairie", "cafe", "coiffure"],
}

## Part des maisons sur rue qui ont un commerce en bas, par style.
const SHARE := {"village": 0.22, "panier": 0.3, "port": 0.35, "dock": 0.7, "cours": 0.4, "biscuit": 0.2, "plage": 0.3, "pralines": 0.3}
