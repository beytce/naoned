# Port-Mirabelle

Jeu en monde ouvert navigateur (PC + mobile), vue du dessus légèrement inclinée, style diorama/jouet pastel (formes douces, figurines, ombres douces, effet maquette). Monde mignon, gameplay adulte façon GTA. Tout est original, dessiné en code : aucun asset ni nom repris d'un jeu existant.

## Le porteur
Product owner, ne code pas : il playteste, donne son retour, décide. Lui expliquer simplement, sans jargon. Les décisions de game design lui appartiennent : poser la question avec des options et une recommandation. Langue : français, tutoiement.

## Règles de développement
- Étapes jouables : chaque étape finit par quelque chose à tester dans le navigateur (build publié + instructions de test).
- Un système à la fois, **jamais deux gros systèmes sans son feu vert**. Fin d'étape : comment tester, ce qui est fait, ce qui ne l'est pas, étape suivante proposée.
- Code modulaire : carte, joueur, PNJ, véhicules, police, missions, sauvegarde séparés (voir README).
- La carte est en données (`src/world/zones/`), jamais codée en dur ailleurs. `npm test` valide la cohérence d'une zone.
- La logique (`entities/`, `physics/`, `world/`) n'importe pas three.js ; l'affichage (`render/`) lit l'état.
- Fluide sur mobile : décor fusionné en un seul maillage, aucun asset lourd, qualité auto qui baisse si le téléphone peine.
- Sauvegarde versionnée (`src/save/save.ts`) : un changement de format doit relire les anciennes parties.
- Langue du code : anglais pour les identifiants, commentaires et interface en français.

## Décisions de game design (validées)
- Violence (Q1 = B) : conséquences réelles (les PNJ peuvent mourir, la police réagit) mais rendu sobre, sans sang : la figurine tombe et s'efface.
- Échec (Q2 = A) : à la GTA, réveil à l'hôpital ou au commissariat, perte d'une partie de l'argent ou des armes.
- Personnage (Q3 = A) : personnage à soi (apparence choisie), parle peu, passé esquissé (il fuit quelque chose).

## La ville
Port-Mirabelle, ville côtière couleur dragée, pourrie derrière la vitrine. Quartiers : Vieux-Carillon (départ), les Quais (mafia des Chapeaux-Melon), Zone Biscuit (gang des Lapins), Plage des Guimauves, Hauts-Pralines (riches, mairie). Fil rouge : le projet « Mirabelle Nouvelle » du maire qui veut raser le Vieux-Carillon ; histoire = réseau de personnages et de réputations, jamais imposée.

## Feuille de route
1. ✅ Prototype : place du Carillon, déplacement, collisions, caméra, PNJ qui réagissent, supérette Chez Nougat, la Bulle, sauvegarde.
2. Conduite et vol de voitures (circulation, voler une voiture occupée, dégâts).
3. Combat (poings, batte, arme ; santé ; peur, fuite, riposte).
4. Police et niveau de recherche.
5. Argent et activités illégales.
Puis : histoire, autres quartiers, jour/nuit, logement, gangs.

## Commandes
`npm run dev`, `npm test`, `npm run typecheck`, `npm run build`. Essais navigateur : `?debug` expose `window.game`.
