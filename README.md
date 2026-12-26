# Port-Mirabelle

Jeu en monde ouvert, vue du dessus inclinée, style maquette aux couleurs réalistes, très végétal. Un monde mignon, un gameplay adulte.
Fait avec **Godot 4.5** (moteur libre) : objectif stores (iPhone, Android, PC) et manette ; une version navigateur sert aux essais.

## Lancer le jeu

Installer [Godot 4.5](https://godotengine.org/download) (version standard, pas .NET), puis :

```bash
godot --path . --editor                 # ouvrir le projet dans l'éditeur (F5 pour jouer)
godot --path .                          # jouer directement
tests/run_all.sh                        # tous les tests, sur quatre moteurs en parallèle (1 min 30)
godot --headless -s tests/run_tests.gd  # les mêmes à la suite ; « -- save,figurines » n'en lance que certains
tools/export_web.sh                     # version navigateur dans build/web (modèles d'export Web requis)
tools/export_mac.sh                     # version Mac dans build/mac/Port-Mirabelle.zip (modèle d'export macos.zip requis)
godot --headless -s tools/bake_city.gd  # prépare la ville (data/generated/city.bin) : à relancer après tout changement de carte
tools/blender/build.sh                  # refait les modèles Blender (plants.glb, building_kit.glb, vehicles.glb, people_kit.glb, held_kit.glb, street_kit.glb, city_kit.glb, port_kit.glb, et ceux de l'étape 41 : riders.glb, service.glb, halls_kit.glb, coves_kit.glb…) ; modules bpy, scikit-image, fast-simplification et pyfqmr requis
```

Pour essayer la version navigateur en local : `cd build/web && python3 -m http.server 8765`.
`?q=0`, `?q=1` ou `?q=2` dans l'adresse fixe la qualité graphique (essais de fluidité).
`?debug` expose `window.pmDebug("tp x y" | "act" | "state" | "face deg" | "hurt n" | "give arme" | "crime type" | "wanted n" | "carto x y" | "jobwait" | "time h" | "restart")` pour les essais automatiques (état dans `window.pmState`).

## Commandes

| | Clavier | Manette | Tactile |
|---|---|---|---|
| Marcher / diriger | ZQSD / WASD / flèches | stick gauche | joystick (pouce gauche, n'importe où) |
| Courir | Maj (maintenu) | clic du stick gauche (reste enclenché tant qu'on avance) | pousser le joystick jusqu'au bord |
| Action (monter, descendre, voler une voiture, parler, acheter, braquer arme en main, vendre une voiture au garage, demander du boulot aux contacts marqués « ! ») | E | Y (Triangle) | gros bouton rond |
| Sauter (appui bref : petit saut) | Espace | A (Croix) | — |
| Conduire : gauche / droite tournent le volant (« le stick montre où aller » est dans les options) | ZQSD / flèches | stick gauche ; RT accélère, LT freine et recule | joystick |
| Frein à main / klaxon | Espace / H | X (Carré) / clic du stick gauche | boutons qui apparaissent en voiture |
| Frapper / tirer (à pied, visée automatique) | F | RT (R2) | bouton « Frapper / Tirer » |
| Changer d'arme (maintenu : bandeau des armes, le jeu se fige) | Tab / A en AZERTY (Q en QWERTY) / 1 à 0 | LB (L1) / RB (R1) | pastille de l'arme |
| Viser et garder la cible / roulade | C / Ctrl | LT / B (Rond) | — |
| Tirer par la fenêtre (en voiture) | F | B | — |
| Carte et repère GPS / téléphone | V / T | View / flèche haut | — |
| Radio de bord (station suivante) / sirène d'un véhicule de secours | R / H | flèche droite / clic du stick gauche | — |
| Moto, jet-ski : petit saut (bref), roue arrière (tenu) / bloquer la roue arrière | Espace / F | A (Croix) / X (Carré) | — |
| Reculer / rapprocher la vue (gardé d'une partie à l'autre ; aussi dans les options) | molette, pincement, + / − (retour : K) | stick droit bas / haut (clic : retour) | — |
| Gestes de casse (serrure, coffre, perceuse, coupe-verre) : agir / tourner la molette / lâcher | E / Q D ou ← → / Ctrl | Y (Triangle) / stick gauche / B (Rond) | — |
| Changer de tenue | O, ou menu pause | menu pause | menu |
| Masque | M | flèche bas | — |
| Nager : plonger, remonter / se hisser sur un quai | Espace / E | A (Croix) / Y (Triangle) | — |
| Cabine de grue : chariot / monter, descendre / accrocher, poser / sortir | ZQSD / Espace, Maj / E / H | stick gauche / RT, LT / Y / clic du stick gauche | — |
| Menu | Échap | Start | ☰ |

## Organisation du code

| Dossier | Rôle |
|---|---|
| `data/weapons.gd`, `data/rules.gd`, `data/jobs.gd`, `data/vehicles.gd` | Armes (prix, dégâts, portée), réglages (santé, argent de départ, frais d'hôpital), petits boulots (contacts, paies, temps), modèles de véhicules (taille, vitesse, mélange de la circulation, prix des locations). `data/storefronts.gd` : commerces de rez-de-chaussée des maisons générées (noms, couleurs, store, terrasse). `data/clothes.gd` : vêtements et masques de Maison Bobine (rayons, modèles, couleurs, prix). `data/contraband.gd` : contrebande (marchandises, prix, douaniers, livraisons). `data/banks.gd` : banques et deuxième bijouterie (emplacements, plans tournés selon la porte, butin, gardes, caméras). |
| `scripts/game/city_audio.gd`, `tools/audio/make_sounds.py` | Sons de la ville (moteurs, pas, ambiances, pluie), fabriqués par calcul. `scripts/game/farm_game.gd` : ce que le joueur fait à la campagne (tracteur, bottes, marché, truffes ; réglages dans `data/farm.gd`). `scripts/game/port_game.gd` : ce que le joueur fait au port (grues, navires, bateaux, contrebande). `scripts/world/weather.gd` : météo (logique) ; `scripts/render/weather_view.gd` : pluie et éclairs. `scripts/entities/shop_life.gd` : clients et marchands des boutiques ; `scripts/render/shop_doors.gd` : portes vitrées. `data/home.gd` + `scripts/entities/home.gd` : le studio du joueur (lit, coffre-fort, armoire, garage). `data/bus.gd` + `scripts/entities/bus_line.gd` : la ligne de bus (tournée, arrêts, passagers, joueur à bord) ; `scripts/render/bus_stops_view.gd` : vitres et noms des arrêts. `data/salon.gd` : coiffeur et choix du visage ; `scripts/ui/clothes_menu.gd` : menu commun (boutique, garde-robe, coiffeur, visage), portrait dans `scripts/ui/portrait.gd`. |
| `data/zones/`, `data/city.gd` | **La carte, en données** : un quartier = un fichier (rues, maisons, objets, chemins des passants, gang) ; `city.gd` assemble les quartiers en une seule ville. |
| `scripts/world/` | Transforme les données en monde jouable (obstacles, chemins, intérieurs, voies de circulation, réseau des routes pour la police). Pour les quartiers en courbes : `street_net.gd` (rues courbes tirées de leurs points de passage), `terrain.gd` (collines, eau, replats, pente des rues plafonnée à 22 %), `city_gen.gd` (maisons, commerces, réverbères, arbres, poubelles, panneaux, feux, places de stationnement et trottoirs générés le long des rues, avec une graine fixe), `block_fill.gd` (cœurs de pâtés : cours, jardins, villas, ateliers, clôtures), `street_cuts.gd` (rues branchées au milieu d'une autre), `shop_sites.gd` (met chaque boutique au bord de son trottoir et redresse la rue devant elle), `traffic_signals.gd` (cycle des feux tricolores et lignes d'arrêt sur les voies). |
| `scripts/entities/` | Joueur, passants (PNJ), véhicules, circulation, combat, police (`police.gd` : témoins, étoiles, agents, voitures de police), braquage, garage, petits boulots (`jobs.gd`), vélos et trottinettes en libre-service (`rentals.gd`), voitures garées autour du joueur (`parked.gd`), objets physiques (`physics_props.gd`, moteur Jolt : pièces arrachées, mobilier renversé), mobilier de rue qui se renverse ou se plie (`street_props.gd`), corps projetés (`flight.gd`), oiseaux (`birds.gd`), le port (`port_life.gd` : portiques, grue, chariots élévateurs, palettes, dockers, cabines de grue ; `harbor.gd` : navires et leurs horaires ; `boat.gd` : bateaux pilotables ; `smuggling.gd` : contrebande et douaniers), casses (`heists.gd` : cinq niveaux réglés dans `data/heists.gd`, vitrines, portes, coffre, faisceaux, rideau de fer, gardes, rondes, caméras, repérage et tuyaux ; `heist_touch.gd` : les gestes à la main) : la logique de jeu. |
| `scripts/render/` | Affichage : maisons qui deviennent transparentes quand elles cachent le joueur (`house_veil.gd` choisit lesquelles, `veil.gd` et `veil.gdshader` font de même pour les pièces à part : façades, portes, murs des salles), relief, rues courbes, quais et mer des quartiers en courbes (`city_builder.gd`), façade de la mairie (`civic_front.gd`), décor fusionné avec un seul matériau (`decor.gdshader` : un motif en relief par sol — chaussée, dalles, pavés, sable, herbe, planches… —, toits, ombre au pied des murs, fenêtres allumées ; trame `assets/textures/ground_noise.png` faite par `tools/make_ground_noise.gd`), ciel et soleil qui suivent l'heure (`sky_light.gd`), figurines, voiture (`vehicle_model.gd` : portières, capot et pare-chocs articulés d'après `assets/models/vehicles_rig.gd`, cabosses, vitres, feu, suspension), mobilier de rue (`street_props_view.gd`), casses (`heist_view.gd` : vitrines, portes qui s'ouvrent, champ des caméras, lampe du vigile, gyrophare), traces de pneus (`skid_marks.gd`), cours et jardins (`yard_kit.gd`), oiseaux (`birds_view.gd`), le port (`port_kit.gd` : ce qui est fixe, `port_view.gd` : ce qui bouge, `smuggling_view.gd` : caisses et lampes des douaniers), la mer (`sea.gdshader`), la mer (`sea.gdshader`, avec la carte des profondeurs `data/generated/sea.res`), ce qui est à l'écran, pour que personne ne tire de hors champ (`scripts/core/view_frame.gd`), caméra fixe et zoom (`camera_rig.gd`, `sees` : ce qui est à l'écran), mouvements lissés entre deux tours de jeu (`glide.gd`), effet maquette et étalonnage (`tilt_shift.gdshader`). `rooms.gd` : intérieurs des boutiques en maison de poupée (ambiances dans `data/rooms.gd`, modèles `tools/blender/rooms.py`). |
| `scripts/ui/` | Interface : bulles, messages, mini-carte (`minimap.gd`), carte plein écran (`city_map.gd`), écran titre, options, dialogues, téléphone, bandeau des armes, commandes tactiles, menu, boutique et consigne (`shop_menu.gd`), cabine d'essayage (`clothes_menu.gd`). |
| `data/economy.gd`, `data/garage.gd`, `data/trades.gd` | Étape 37, l'argent : commerces à acheter, amendes, titres ; voitures à soi, atelier ; les trois lieux ajoutés. Logique : `scripts/entities/economy.gd`, `my_cars.gd` ; lien avec le jeu : `scripts/game/money_game.gd` ; menu : `scripts/ui/deal_menu.gd` ; pancartes : `scripts/render/money_signs.gd` ; partie simulée : `tools/preview/money_run.gd`. |
| `data/encounters.gd`, `data/strangers.gd`, `data/races.gd`, `data/rescue.gd`, `data/radio.gd`, `data/coups.gd`, `data/gala.gd`, `data/halls.gd`, `data/grand.gd`, `data/casino.gd`, `data/nightclub.gd`, `data/fuel.gd`, `data/rail.gd`, `data/circuit.gd`, `data/coves.gd` | Étape 41 : tout ce qui se règle dans les imprévus de rue, les inconnus, les courses, les secours, la radio, les nouveaux coups, les grandes salles et les grands lieux. |
| `scripts/game/encounters/`, `strangers/`, `race/`, `rescue/`, `coups/`, `places/` | Étape 41 : un dossier par sujet, un fichier par scène ; chacun est appelé par son objet dans `scripts/game/` (`street_side.gd`, `strangers_side.gd`, `race_side.gd`, `rescue_side.gd`, `coup_side.gd`, `hall_side.gd`, `places_side.gd`, `ride_side.gd`). `route_pilot.gd` : le conducteur qui suit un trajet ; `infiltration.gd` : le côté discret des banques ; `bike_physics.gd` : la conduite des motos. |
| `scripts/save/` | Sauvegarde locale versionnée. |
| `scripts/entities/wheel_drive.gd` | Étape 42 : conduite au volant, celle par défaut. |
| `scripts/entities/point_drive.gd`, `scripts/game/swim_side.gd`, `scripts/ui/weapon_strip.gd` | Étape 35 : conduite « le stick montre où aller », nage et plongée, bandeau des armes. Mesures et règles de la vue fixe : `docs/camera_fixe.md`. |
| `scripts/core/` | Commandes (clavier, manette, tactile). |
| `scripts/game/` | Le chef d'orchestre qui relie tout. |
| `data/looks.gd`, `scripts/render/character_model.gd`, `tools/blender/people.py` (le héros), `roles.py` (police, bande), `folk.py` (tous les autres), `figures.py` (têtes et silhouettes communes), `accessories.py` (objets tenus), `clay.py` | Personnages : apparence des habitants, assemblage et animation, sculpture des pièces. |
| `scripts/entities/street_fear.gd`, `street_talk.gd` | La rue : qui a peur de quoi, quand et comment il réagit, passant ou conducteur tenu en joue ; ce que les gens disent. Réglages : `data/street_fear.gd`, `data/street_talk.gd`. |
| `scripts/entities/ragdoll.gd`, `melee_ring.gd`, `fright.gd`, `scripts/render/figure_fall.gd`, `figure_feet.gd`, `figure_brawl.gd` | Le corps qui tombe (simulé), qui se tient où dans une bagarre, la peur (sursaut, cri, à terre, fuite, cachette) ; et leur image : chute, pieds plantés à l'arrêt comme en marche, garde et coups. Réglages : `data/falls.gd`, `data/brawl.gd`, `data/fright.gd`. |
| `scripts/render/figure_acts.gd`, `figure_life.gd`, `data/gestures.gd` | Gestes des personnages (armes, portières, coups) et ce qui les rend vivants (posture, attente, regard, chute) ; durées en données. `figure_tasks.gd` : ce que font leurs mains (payer, porter, masquer, forcer, percer, radio, sursaut, fuite) ; `scripts/game/hand_work.gd` : quand elles le font, et les objets qui vont avec. |
| `scripts/game/day_scenes.gd`, `scripts/render/ground_touch.gd` | Gestes du quotidien : téléphone, coffre-fort, armoire, lit, fauteuil du coiffeur, cabine d'essayage, échelle des grues. Traces de pas, pas mouillés et herbe qui s'écarte, autour du joueur seulement. |
| `data/vehicles.gd`, `scripts/render/vehicle_model.gd`, `tools/blender/vehicles.py` (+ `carkit.py`) | Véhicules : tailles et conduite, assemblage et dégâts, sculpture. `scripts/render/mesh_lod.gd` : versions allégées vues de loin. |
| `scripts/entities/car_physics.gd`, `data/handling.gd`, `scripts/render/drive_fx.gd` | Conduite du joueur : pneus, poids, glisse, sauts ; caractère de chaque voiture ; fumée, gerbes, vibrations. |
| `tools/preview/` | Studio photo (`studio.gd` : planches de personnages et de véhicules) et photos dans le jeu (`game_shot.gd`). |
| `tests/` | Tests automatiques. |
| `web/`, `tools/` | Page de chargement navigateur et script d'export. |

À venir dans leurs propres dossiers : `combat/`, `police/`, `economy/`, `missions/`.

## Ajouter quelque chose à la carte

Tout se passe dans `data/zones/` : un fichier par quartier (`carillon.gd`, `quais.gd`, `biscuit.gd`, `plage.gd`, `pralines.gd`, `port.gd`, et hors de la ville `campagne.gd`, `village.gd`, `plaine.gd`), en coordonnées de la ville (x vers l'est, y vers le sud), **dessinées au tiers** : `data/city.gd` passe tout à la taille réelle (×3). Après un changement, relancer `tools/bake_city.gd`. Un nouveau quartier = un fichier + une ligne dans `data/city.gd`.

Deux façons de dessiner un quartier :

- **en courbes (format 2, tous les quartiers)** : on donne des carrefours (`street_nodes`) et des rues (`streets` : de quel carrefour à quel autre, points de passage `via`, largeur, `kind` road / alley / stairs, nom, passages piétons) ; le relief (`relief` : collines, eau avec le genre de chaque bord — quai, rochers, plage —, replats) ; les sols particuliers (`landuse` : place, sable, parc à conteneurs, pelouse, planches, terrain de sport avec sa couleur). Les maisons ordinaires, les réverbères, les arbres des boulevards et les trottoirs des passants sont générés. Un objet peut se placer par rapport à une rue : `"on": "corniche2", "at": 0.6, "offset": -5.6` (60 % de la rue, 5,6 m à droite). La circulation donne des boucles de carrefours (`traffic.loops`) ;
- **en rectangles (format 1, ancien, plus utilisé)** : rues droites (`roads`), sols (`ground`), tout est écrit à la main. Le code le lit encore.

Dans les deux cas :

- **une maison** : une ligne dans `buildings` (position, taille, hauteur, couleur, type de toit, côté de la porte) ;
- **un arbre, un banc, un réverbère…** : une ligne dans `props` ;
- **une voiture garée** : une ligne dans `vehicles` (de préférence hors des voies de circulation) ;
- **la circulation** : `traffic` donne le tour des rues (`ring`, ou `loops` en courbes), le nombre de voitures, leurs vitesses et leurs couleurs ;
- **un petit boulot** : un contact dans `jobs.contacts` (sa fiche dans `data/jobs.gd`), un lieu de livraison dans `jobs.drops` ;
- **un gang** : une ligne dans `gangs` (nom, nombre, territoire, tenue, répliques) ;
- **la campagne** : un fichier marqué `"metres": true` est entièrement en mètres réels ; ses champs (`fields`), bois (`woods`) et cours de ferme (`landuse`) sont des polygones que `scripts/world/rural_fill.gd` remplit de rangs, de cultures et d'arbres. Les noms de carrefour doivent être uniques sur toute la carte ;
- **des objets au mètre près** : le bloc `metric` d'un quartier est en mètres réels (voir `port.gd`) ;
- **des horaires** : `hours: [de, à]` sur un commerce ou un contact (`[17, 5]` = le soir et la nuit) ;
- **un trajet de passants** : des points dans `walk_nodes`, des liaisons dans `walk_links` (`=` à la fin dessine un passage piéton).

Les tests vérifient ensuite que la carte reste cohérente : point d'apparition libre, aucun chemin de passant qui traverse un mur, tous les chemins reliés, voies de circulation dégagées, voitures garées hors des voies, pas de marche brutale dans les rues, eau infranchissable. `godot --headless -s tools/map_preview.gd -- carte.png 4` dessine la carte vue de dessus (rues, relief, maisons, chemins) pour vérifier un quartier d'un coup d'œil.
