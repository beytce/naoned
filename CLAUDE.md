# Port-Mirabelle

Jeu en monde ouvert (Godot 4.5, GDScript ; cible : stores iPhone/Android/PC, jouable à la manette ; version navigateur pour les essais), vue du dessus légèrement inclinée, style diorama/jouet pastel (formes douces, figurines, ombres douces, effet maquette). Monde mignon, gameplay adulte façon GTA. Tout est original, dessiné en code : aucun asset ni nom repris d'un jeu existant.

## Le porteur
Product owner, ne code pas : il playteste, donne son retour, décide. Lui expliquer simplement, sans jargon. Les décisions de game design lui appartiennent : poser la question avec des options et une recommandation. Langue : français, tutoiement.

## Règles de développement
- Étapes jouables : chaque étape finit par quelque chose à tester dans le navigateur (build publié + instructions de test).
- Un système à la fois, **jamais deux gros systèmes sans son feu vert**. Fin d'étape : comment tester, ce qui est fait, ce qui ne l'est pas, étape suivante proposée.
- Code modulaire : carte, joueur, PNJ, véhicules, police, missions, sauvegarde séparés (voir README).
- La carte est en données (`data/zones/`), jamais codée en dur ailleurs. Les tests valident la cohérence d'une zone.
- La logique (`scripts/world/`, `scripts/entities/`) ne dépend pas de l'affichage ; l'affichage (`scripts/render/`) lit l'état.
- Clavier, manette et tactile dès le départ ; menus navigables à la manette.
- Fluide sur mobile : décor fusionné en un seul maillage, aucun asset lourd, qualité auto qui baisse si le téléphone peine.
- Sauvegarde versionnée (`scripts/save/save_manager.gd`) : un changement de format doit relire les anciennes parties.
- Langue du code : anglais pour les identifiants, commentaires et interface en français.

## Décisions de game design (validées)
- Violence (Q1 = B) : conséquences réelles (les PNJ peuvent mourir, la police réagit) mais rendu sobre, sans sang : la figurine tombe et s'efface.
- Échec (Q2 = A) : à la GTA, réveil à l'hôpital ou au commissariat, perte d'une partie de l'argent ou des armes.
- Personnage (Q3 = A) : personnage à soi (apparence choisie), parle peu, passé esquissé (il fuit quelque chose).

## La ville
Port-Mirabelle, ville côtière couleur dragée, pourrie derrière la vitrine. Quartiers : Vieux-Carillon (départ), les Quais (mafia des Chapeaux-Melon), Zone Biscuit (gang des Lapins), Plage des Guimauves, Hauts-Pralines (riches, mairie). Fil rouge : le projet « Mirabelle Nouvelle » du maire qui veut raser le Vieux-Carillon ; histoire = réseau de personnages et de réputations, jamais imposée.

## Feuille de route
0. Passage de three.js à Godot 4 (objectif stores + manette), validé par le porteur.
1. ✅ Prototype (refait dans Godot) : place du Carillon, déplacement, collisions, caméra, PNJ qui réagissent, supérette Chez Nougat, la Bulle, sauvegarde.
2. 🧪 Conduite et vol de voitures (circulation, voler une voiture occupée, dégâts) — livrée, en attente de validation. Code de la route respecté (décision du porteur) ; le conducteur volé s'enfuit (il riposte à l'étape 3) ; panne sans explosion.
3. 🧪 Combat (santé, porte-monnaie, armurerie) — livrée, en attente de validation. Armes achetées chez un armurier (Armurerie Poivre, Vieux-Carillon). 1 500 € au départ pendant les essais (ramené à 50 € à l'étape 5). 6 armes maintenant : poings, batte 40, couteau 60, taser 150, pistolet 400, fusil à pompe 900 (balles 40/50 €). Plus tard : clé à molette 30, bombe au poivre 50, fumigène 80, revolver 650, pistolet-mitrailleur 1400, fusil de précision 2500. Choix par défaut : marchands invulnérables, santé qui remonte seule, réveil au Dispensaire du Port avec 20 % de frais, passants courageux (30 %) qui rendent les coups.
4. 🧪 Police et niveau de recherche — livrée, en attente de validation. Décision du porteur (A) : la police n'apprend un crime que si un témoin le voit et appelle (4 s, on peut l'en empêcher) ou si un agent le voit. 5 étoiles ; semé après 10 s + 5 s par étoile hors de vue. Choix par défaut : 2 agents en patrouille, voitures de police selon les étoiles (1, 1, 2, 3, 3), taser jusqu'à 2 étoiles puis pistolet, arrestation = sortie du commissariat sans ses armes (pas d'amende), étoiles non sauvegardées (recharger efface la recherche). Réglages dans `data/rules.gd`.
5. 🧪 Argent et activités illégales — premier morceau livré, en attente de validation : braquage de commerces (décision du porteur : A). Argent de départ ramené à 50 € (les parties en cours gardent le leur). Chez Nougat se braque arme en main (pas avec les poings) : le marchand lève les mains et vide la caisse en 8 s (150 à 300 €), l'alarme sonne à 3,5 s (2 étoiles), partir plus tôt = partir avec moins, caisse vide 4 min ensuite (sauvegardé, format v4). L'armurerie ne se braque pas. Deuxième morceau : garage clandestin (décision du porteur : C, dans le Vieux-Carillon, option 1) — Garage Clé-de-Douze, bout de rue fermé au sud-est, garagiste Gégé. Voiture volée 320 € (police 700 €), prix réduit selon les dégâts (40 € minimum), refuse les voitures du quartier (la Bulle…) et les clients recherchés, une voiture toutes les 2 min (sauvegardé, format v5). Troisième morceau : petits boulots louches (décision du porteur : A, contacts marqués d'un « ! ») — Basile sur le quai (livrer un paquet en temps limité, ou secouer un débiteur : un coup suffit, le tuer fait tout rater), Gégé (voiture d'une couleur commandée, +150 € à la vente). Un boulot à la fois, contact au repos 45 s ensuite (sauvegardé, format v6). Mini-carte en bas au milieu (nord en haut, centrée sur le joueur). Texte du jeu relu façon « unslop » (à la main : le plugin n'est pas installé).
6. 🧪 Jour/nuit et les Quais (décision du porteur : A et B) — livrée, en attente de validation. Jour/nuit : 18 min par journée, nuit de 21 h à 6 h (crépuscule 1 h 30), réverbères et fenêtres allumés, moitié moins de passants et de voitures la nuit, témoins et policiers voient à 60 % la nuit ; horaires : armurerie 8 h–20 h, Basile 17 h–5 h, commandes de Gégé 8 h–20 h, Chez Nougat toujours ouvert ; heure sauvegardée (format v7), départ à 9 h. Les Quais : deuxième quartier à l'est (x 80→160, `data/zones/quais.gd`), la ville est assemblée par `data/city.gd` ; relié par la rue du nord (la rue du sud reste fermée : garage). Entrepôt des Chapeaux-Melon, marché aux poissons, conteneurs, deux jetées, Poissonnerie La Sardine Dorée (6 h–19 h, braquable 200–350 €), Gaston (Chapeaux-Melon, 10 h–2 h, livraisons et dettes payées 40 % de plus), 4 Chapeaux-Melon qui restent sur leur territoire et se défendent entre eux. 3 agents en patrouille.
7. 🚧 Grand chantier visuel et ville (demande du porteur : rendu maquette plus riche, lumière plus cinéma, véhicules variés, vélos et trottinettes en libre-service, passants plus vivants, ville bien plus grande ; inspiré de ces références, rien de copié). 7.1 livré : shader de décor unique (`scripts/render/decor.gdshader`, motifs pavés/asphalte/herbe/toits/enduit par sommet, ombre au pied des murs, liseré de lumière), soleil qui tourne avec l'heure et lumière dorée le soir, tonemap filmique, halo, étalonnage (courbe en S, tons chauds/froids), façades avec volets, balcons et corniches, pelouses, massifs, haies, jardinières. Suite : 7.2 véhicules (styles, vélos, trottinettes), 7.3 passants, 7.4 nouveaux quartiers.
Puis : histoire, Zone Biscuit, Plage des Guimauves, Hauts-Pralines, logement, réputation auprès des gangs.

## Commandes
`godot --headless -s tests/run_tests.gd` (tests), `tools/export_web.sh` (version navigateur dans `build/web`, publiée sur l'artefact), `?q=0|1|2` fixe la qualité dans le navigateur, `?debug` expose `window.pmDebug`.
Pièges connus : en mode Compatibility (WebGL), convertir soi-même les couleurs de sommets en linéaire (`srgb_to_linear`) et ne pas réduire `scaling_3d_scale`. Le .wasm dépasse 32 Mo : l'export le compresse en .gz, décompressé par `web/shell.html`.
