# Audit du jeu (après l'étape 41)

Demande du porteur : audit complet (animations, image, réactions des PNJ, 3D et lumières, blocages, véhicules) et recommandations. Rien n'a été corrigé pendant l'audit. Version illustrée pour le porteur : page « Audit de Port-Mirabelle ».

**Conclusion** : l'image, les personnages, les intérieurs et la police sont au niveau. Le point faible est la réaction de la rue. Réparer (lot 1), faire réagir la rue (lot 2), puis conduite, pieds, finitions ; l'histoire et les objets ensuite.

## Méthode et limites
- `tests/run_all.sh` : 11 195 vérifications, 0 échec. Tous les joueurs simulés de `tools/preview/` de l'étape 39 à 41 relancés, plus des bancs jetables (joueur au hasard, poches fermées, descente de voiture, chocs, poursuite, réactions, circulation, glisse des pieds).
- Pas de carte graphique : images par seconde réelles non mesurées. Calcul seul, machine chargée : tour 7,4 ms à pied et 8,8 ms en voiture en moyenne (pires 36 et 31), plus 5 à 6 ms par image ; 3,3 à 3,8 M triangles et environ 1 240 appels sur la place du Carillon.
- Non vérifiés : son, ressenti à la manette, nage au hasard, version navigateur. Les pilotes simulés sont grossiers : chiffres plutôt pessimistes.

## Lot 1 — Pannes (aucune décision de design) — ✅ validé (étape 42)
| Panne | Mesure | Où |
|---|---|---|
| Madame Olympe, chapitre 3 : les gros bras à terre (`KNOCKED`) comptent comme partis ; ils se relèvent et mettent le héros K.-O. pendant la scène de la pelleteuse, récompense perdue | 5 essais sur 5 (`strangers_run -- olympe_3`) | `scripts/game/strangers/olympe.gd`, `_stand`, phases « fight », « stop », « won » |
| Dépannage de Toinette : si le client ne monte pas, boulot sans fin, non payé, suivant refusé | 1 fois en série complète, jamais seul (`riders_run`) | `scripts/game/coups/tow_job.gd`, `_unhook` : `if ride: return` sans limite de temps |
| La dépanneuse des secours s'arrête à 12 m de l'épave et renonce après 45 s | reproductible (`rescue_run -- tow`) | `scripts/game/rescue/` |
| La circulation renverse des piétons, secouristes compris | 22 en 225 s sur trois quartiers, 3 à l'écran | `npc_manager.gd` : `_perceive` ne lit que `player.driven` ; `_contacts` renverse même au contact du flanc |
| Le bouton d'action prend un véhicule garé avant la voiture à voler, même plus loin | lu dans le code, vu dans le film `gestes.gd voler` | `game.gd`, `_context` : `_nearest_free_vehicle` avant `_nearest_jackable` |
| Descente de voiture dans un jardin clos dont on ne sort pas | 2 sur 1 500 : (-48, -213) et (-21, 108) ; 7 autres derrière un muret franchissable | `game.gd`, `_door_spot` : ne teste ni les autres véhicules ni l'accès, se rabat sur `spots[0]` même bloqué |
| Camionnette coincée pour de bon entre arbre, muret et buisson | Plage (-57,5 ; 6,5) ; gênants : (-172,9 ; 229,1), Biscuit (185 ; -231,8) | décor, et `point_drive.gd` (marche arrière de 2,2 s au plus) |
| Banc : un passant se décale d'un coup | 0,16 m en s'asseyant, 0,13 m en se relevant (`daily_run`) | `NpcManager._slide`, `Npc.slip` |

À pied : 2 230 départs, 55 750 s simulées, aucun blocage. En voiture : 718 départs, 11 blocages de plus de 24 s, presque tous défaits en reculant.

À revoir au passage, vus une fois en série mais pas seuls : lit à 0,84 m (`daily_run`), passants qui traversent le duel (`races_run`), clients de la station ; et `places_run` lancé seul sur la station : « aucune voiture abîmée ».

## Lot 2 — La rue réagit — ✅ validé (étape 42)
Les mesures ci-dessous datent d'avant le lot. Ce qui a été fait : voir l'étape 42 de `CLAUDE.md`.
- Arme braquée sur un passant pendant 12 s : 0 réaction (0 sur 35 et 0 sur 32 présents).
- Coup de feu : tous fuient à la même image, même derrière un mur, 3 s tout droit, et 33 sur 33 se promènent de nouveau après 12 s (`NpcManager.alarm`). Explosion : même schéma.
- Corps au sol : personne ne le remarque au-delà de 10 m.
- Marchands (`FIXED`) ignorés par `alarm` : aucune réaction à un tir dans la boutique.
- Conducteurs (`traffic.gd`) : aucune réaction, même voiture touchée.
- 10 phrases « talk » et 8 « chat » en tout.

Proposition : étendre `Fright` (déjà très bon en banque et en villa) à la rue, avec délai tiré au sort, vue et ouïe arrêtées par les murs, mains en l'air, supplication, cachette, attroupement, inquiétude qui dure ; conducteurs qui reculent, s'enfuient ou abandonnent leur voiture ; phrases selon l'heure, le quartier, la météo, la réputation.

## Lot 3 — Conduite et poursuites (validé et fusionné)
Mesures d'avant les réparations ; ce qui a été fait est décrit à l'étape 42 de `CLAUDE.md`.
- **Demande du porteur : la direction doit marcher d'une autre manière** que « le stick montre où aller » (`PointDrive`). Fait : volant et gâchettes par défaut, l'autre dans les options.
- Dégâts d'un choc de face : 26 % à 30 km/h, 42 à 50, 62 à 70, 82 à 90 ; identiques pour tous les modèles (`Vehicle.damage`). De biais : 11, 18, 27, 37.
- Trois étoiles : quatre voitures au contact en 2 à 3 s, bloquées 0 à 3 % du temps (bien) ; fuyard arrêté en 7 à 11 s, trois fois sur trois.
- Circulation : aucun chevauchement ; 47 à 55 % du temps à l'arrêt, feux compris ; aux Quais et à la Plage, une voiture ne contourne pas un joueur immobile en 25 s.

## Lot 4 — Pieds et démarrages ✅ validé et fusionné
Mesures d'avant les réparations ; ce qui a été fait est décrit à l'étape 42 de `CLAUDE.md`.
- Le pied posé glisse à 45 % de l'allure en marchant et 69 % en courant (héros), 51 et 63 % pour un passant. Cause : la phase de marche (`CharacterModel._lively`, `animate`) dépend du temps, pas de la distance. À l'arrêt (`FigureFeet`) : parfait. Garder vitesse et dandinement validés.
- 27 sauts de pose de plus de 35° en une image sur environ 700 images filmées, surtout au démarrage.

## Lot 5 — Image et fluidité (image livrée, en attente de validation)
Ce qui a été fait est décrit à l’étape 42 de `CLAUDE.md` ; il reste la « suite 4 » et les réglages de fluidité, qui attendent les mesures du porteur.
- Tirets noirs dans les places pavées en cercle : `decor.gdshader`, `bump` (`dFdx`/`dFdy`) sur les ruptures de `ground_plaza`.
- Fenêtres de toit recouvertes par les tuiles (Biscuit, Plage) ; façade de la mairie : mur nu et vitrines de magasin.
- Voiles empilés illisibles quand trois maisons s'effacent ; feuillages trop verts et brillants ; terrasses trop serrées.
- Héros peu distinct de dos ; icônes du haut dans un autre style que les pastilles du bas ; manche des poings lagon, blouson pétrole.
- Herbes hautes en carrés alignés : ressemblance forte avec Echoes of Wisdom, à rendre plus personnelles.
- Puis la « suite 4 » de l'étape 39 (style de la rue témoin ailleurs) et les réglages de fluidité d'après les mesures du porteur.

## Décisions attendues du porteur
1. Passant braqué : A mains en l'air, B fuite, **C selon son caractère, il peut donner son argent** (recommandé).
2. Solidité des voitures : A inchangée, **B environ deux fois plus, selon le modèle** (recommandé), C presque increvables.
3. Arbres et herbes : A inchangés, **B plus doux, herbes en touffes irrégulières** (recommandé), C redessinés.
4. Départ : **A lot 1 seul** (recommandé), B lots 1 et 2 à la suite.
