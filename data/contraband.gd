extends RefCounted
## CONTREBANDE (étape 22) — les quatre marchandises, ce qu'elles rapportent et ce qu'on risque.
## Décision du porteur : cigarettes, alcool, contrefaçon, armes ; missions des Chapeaux-Melon et vol libre.

## value : ce que La Fouine paie la caisse. crime : data/rules.gd (étoiles). job : ce que paie une livraison entière.
const GOODS := {
	"cigarettes": {"name": "cigarettes", "of": "de cigarettes", "value": 80, "crime": "contraband_1", "weight": 4, "job": 280},
	"alcohol": {"name": "alcool", "of": "d'alcool", "value": 130, "crime": "contraband_1", "weight": 3, "job": 400},
	"fakes": {"name": "contrefaçon", "of": "de contrefaçon", "value": 210, "crime": "contraband_2", "weight": 2, "job": 600},
	# Étape 41 : le tableau décroché dans une villa (weight 0 : jamais dans un conteneur du port).
	"art": {"name": "tableaux", "of": "du tableau", "thing": "le tableau", "value": 1900, "crime": "villa", "weight": 0, "job": 0},
	"guns": {"name": "armes", "of": "d'armes", "value": 450, "crime": "contraband_3", "weight": 1, "job": 1000},
}

## Caisses que chaque véhicule peut prendre.
const ROOM := {"camionnette": 8, "pickup": 6, "berline": 3, "taxi": 3, "citadine": 2, "police": 2, "cabriolet": 1,
	"vedette": 6, "chalutier": 12, "remorqueur": 8, "douane": 6}

## La nuit : conteneurs marqués à la craie, caisses dans chacun, temps pour le forcer.
const NIGHT := [21, 6]
const BOXES := 3
const BOX_CRATES := 3
const FORCE_TIME := 4.0
## Un conteneur vidé reste vide ce temps (la nuit suivante, il y en a d'autres).
const BOX_WAIT := 600.0

## Douaniers à pied : portée de la lampe, demi-angle, temps pour comprendre ; de tout près, ils voient partout.
const SIGHT := 17.0
const HALF_ANGLE := 0.55
const NOTICE := 0.45
const CLOSE := 3.2
## Un véhicule chargé qui passe sous leur nez.
const CAR_SIGHT := 11.0
## Le bruit d'un conteneur qu'on force les attire.
const HEARING := 34.0
## La vedette des douanes : elle repère un bateau chargé.
const BOAT_SIGHT := 42.0
const BOAT_CLOSE := 18.0

## Revente : le véhicule chargé doit être garé à cette distance du receleur (un bateau peut rester plus loin).
const SELL_NEAR := 26.0
const SELL_NEAR_BOAT := 60.0

const JOB := {
	"count": 4, "time": 420.0, "boat_bonus": 1.25,
	"van": "Quatre caisses %s derrière les cuves, et une camionnette. Charge, passe le portail, livre %s. Et pas de douaniers.",
	"boat": "Quatre caisses %s au bord du quai. Charge la vedette et livre %s, par la mer. La douane patrouille.",
	"thanks": ["Les Chapeaux-Melon ont bonne mémoire. Dans ce sens-là aussi.", "Rien vu, rien entendu. Parfait.", "Propre. On se reparlera."],
}

const LINES := {
	"halt": ["Douanes ! On ne bouge plus !", "Douanes ! Pose cette caisse !", "Hé ! Qu'est-ce que tu transportes ?"],
	"hear": ["C'était quoi, ce bruit ?", "Il y a quelqu'un ?"],
	"calm": ["Personne… Je continue ma ronde."],
}
