# Personnages et animations : analyse, inventaire et plan (validés)

Demande du porteur du 23 décembre 2026. Deux sujets seulement : des personnages plus beaux, et toutes les animations, personnages et objets. Bâtiments, sols, ville, règles du jeu, missions, police, économie, sauvegarde et histoire ne bougent pas.

Mesures prises image par image, à 60 images par seconde, sur les deux vidéos déjà fournies (440 images de combat, 723 de balade). On reprend des principes et des durées, jamais un modèle, un personnage, un nom ou un son. Tout est resculpté dans Blender et animé dans Godot.

## Ce qu'il faut retenir

- **Nos figurines brillent, celles de la vidéo sont mates.** Fronts, chapeaux et cheveux ont chez nous un reflet de plastique. C'est la première chose qui fait « jouet générique ».
- **Nos couleurs sont pâles et réparties partout.** Dans la vidéo, une seule couleur profonde domine, avec un petit accent clair.
- **Nos personnages attendent les bras ballants.** Aucune posture ne dit qui ils sont.
- **Un vigile ressemble à un policier.** Même bleu, même casquette : à la distance du jeu, on les confond.
- **Les gestes du héros existent depuis le Témoin 2, pas ceux des autres.** Un agent, un voyou ou un garde sort son arme d'une image à l'autre.
- **Beaucoup d'objets changent d'état d'un coup.** Coffre de banque, grille, porte du personnel, vitrine, conteneur, caisse dans les bras, passerelle du navire : fermé, puis ouvert, sans rien entre les deux.

## Quatre décisions (réponses du porteur : 1.A, 2.A, 3.A, 4.A)

| Question | Choix | Ma recommandation |
|---|---|---|
| 1. Taille de la tête | A : comme aujourd'hui et comme la vidéo (environ 57 % de la hauteur, cheveux compris). B : entre les deux (42 %). C : un tiers (32 %), ce qu'écrit ta demande | **B** : les bras et la tenue se voient enfin, et le regard reste lisible de loin. En C, les yeux deviennent minuscules à l'écran |
| 2. Signature du héros | A : foulard rouge noué, deux pans qui flottent dans le dos. B : seulement le blouson, sans accessoire | **A** : on le repère de dos, d'en haut et dans la foule, et le foulard donne vie à chaque mouvement |
| 3. Vigiles | A : costume anthracite et béret noir. B : on garde le bleu et la casquette | **A** : fini la confusion avec la police |
| 4. Parcours témoin | A : la rue, puis un casse, puis le quai, en un seul film. B : la rue seulement | **A** : c'est le seul moyen de juger aussi les coffres, les caisses et les conteneurs |

Images : `docs/images/tete_abc.jpg` (question 1) et `docs/images/roles_avant_essai.jpg` (questions 2 et 3). Les essais sont montés hors du jeu. Seul le héros y est resculpté ; les autres rôles réutilisent les pièces actuelles, avec la nouvelle matière et les nouvelles couleurs.

Dans le plan précédent, à la même question sur la tête, tu avais répondu « comme la vidéo ». Ta nouvelle demande dit « un tiers ». La planche montre les trois, à hauteur totale identique : le personnage n'est jamais agrandi.

## 1. Ce que la vidéo nous apprend

### Les personnages

| Sujet | Mesuré dans la vidéo | Chez nous | Règle adoptée |
|---|---|---|---|
| Silhouette | Une grosse forme simple, lisible de tous les côtés | Beaucoup de petits détails de même force | Trois formes par personnage : coiffe, buste, jambes |
| Couleurs | 4 ou 5 au plus, une qui domine, un accent clair | 6 à 8 teintes moyennes | Une dominante profonde, une neutre, un accent |
| Matière | Mate, un seul reflet large et doux, dessous sombre | Reflets de plastique | Pâte mate ; seuls les yeux, le métal et les vitres brillent |
| Yeux | Deux ovales noirs verticaux, 2 à 2,5 fois plus hauts que larges, écartés | Ovales plus ronds | Yeux plus étroits, un seul petit reflet |
| Sourcils | Fins, inclinés vers le nez : l'air décidé | De toutes sortes | Le sourcil fait l'expression, avant la bouche |
| Nez, bouche | Un point clair ; un trait presque invisible | Nez, lèvres, narines, barbe de trois jours | Nez : une petite bosse. Bouche : un trait |
| Cheveux | Deux ou trois grandes mèches sculptées | Des dizaines de petites mèches | 6 à 10 masses, un épi qui signe la silhouette |
| Clignement | 0,12 à 0,17 s, toutes les 3 s environ | 0,16 s, toutes les 3 à 5 s | Déjà bon |
| Ombre sous les pieds | Un disque net, toujours là | Présente, douce | Déjà bon |

### Les mouvements

| Sujet | Mesuré dans la vidéo | Chez nous | Règle adoptée |
|---|---|---|---|
| Préparation | 0,07 s, tout le corps tourne à l'opposé | Le bras seul | Le corps entier prépare le geste |
| Action | 0,07 s, très sec | 0,16 s, plus mou | Deux fois plus sec |
| Pose tenue | 0,25 s, le temps que l'effet se voie | Moins de 0,1 s : on ne la voit pas | Chaque coup finit sur une pose tenue |
| Retour | 0,13 s | Presque instantané | 0,13 s |
| Coup adverse annoncé | L'arme monte en 0,2 s et reste levée 0,4 s | Le coup part sans prévenir | L'adversaire arme son coup avant de frapper |
| Retournement | 0,3 s en une seule courbe, la tête d'abord | Demi-tour en 0,15 s | On garde le nôtre : tu l'as validé |
| Objet tenu | Calé contre le buste, il ne se balance pas | Bon pour le héros | Étendre à tous |
| Tissu | La pointe de la cape suit avec un léger retard | Bas du vêtement et mèches du héros | Foulard, manteaux et oreilles de Lapin en plus |
| Marche | Cinq pas par seconde | Identique | **On n'y touche pas** |

## 2. Inventaire de l'existant

« Fait » : bon, on y touche à peine. « Raide » : le mouvement existe mais sans préparation, sans poids ou sans retour. « Absent » : l'état change d'une image à l'autre.

### Personnages

| Rôle | Ce qui marche | Ce qui cloche |
|---|---|---|
| Joueur | Blouson et marinière | Turquoise vif, cheveux d'un brun quelconque, rien qui le distingue de dos |
| Police | Casquette crème, visible de loin | Chemise trop claire, posture molle |
| Chapeaux-Melon | Le chapeau | Violet pâle, feutre qui brille |
| Lapins | Les oreilles | Blanc éclatant, trop mignon pour une bande |
| Vigiles | — | On les prend pour des policiers |
| Marchands | Chacun son visage | Tous le même tablier crème, sans outil de métier |
| Dockers | Casque et gilet, très lisibles | Casque qui brille |
| Passants | Variés | Aussi vifs que les rôles importants : ils attirent l'œil |

### Animations des personnages

| Fait | Raide | Absent |
|---|---|---|
| Marche, course, saut, nage, clignement | Attente : respiration et regard au hasard | Posture propre à chaque rôle |
| Sortir, ranger, viser, recharger (héros) | Coups : pas de pose tenue | Sortir son arme (agents, bandes, gardes) |
| Monter et descendre de voiture | Se relever : le corps pivote d'un bloc | Encaisser un coup, être blessé |
| Pousser une porte de boutique | S'asseoir : le passant glisse d'un coup jusqu'au banc | Payer, recevoir un objet |
| Parler, se tourner l'un vers l'autre | Mains en l'air des marchands : d'une image à l'autre | Mettre le masque, porter le sac de butin |
| Témoin au téléphone | Foule : fuit bien, se calme d'un coup | Téléphone du héros, lit, coiffeur, cabine |
| Arrestation et menottes | Agents : visent, mais n'ont ni radio ni signes | Prendre et poser une caisse, coffre-fort |

### Animations des objets

| Fait | Raide | Absent |
|---|---|---|
| Portes de boutique, portières, portes de bus | Vitrine : intacte, puis brisée | Grille, porte du personnel et coffre de banque |
| Portes des hangars, grues | Grues : départ et arrêt secs | Portes de conteneur, passerelle du navire |
| Suspension, inclinaison, dégâts, débris | Voiture : ne s'affaisse pas quand on monte | Coffre de voiture, tiroir-caisse |
| Mobilier renversé, fumée, gerbes d'eau, traces de pneus | Parapluie : apparaît ouvert | Barrières du port (figées), billets et bijoux ramassés |
| Recul, éclair, douille, chargeur | Herbe : bouge au vent, pas sous les pas | Traces de pas, ronds dans l'eau autour des jambes |

## 3. Direction des personnages

**Règles communes.** Hauteur totale inchangée. Pâte mate. Trois formes, cinq couleurs au plus. Un accessoire par rôle, placé sur la tête ou les épaules : c'est ce que la caméra voit en premier. Les passants sont un ton en dessous de tous les rôles.

**Le héros.** Blouson bleu pétrole profond à grand col, marinière dans l'ouverture, jean sombre retroussé, baskets rouge brique, foulard rouge noué. Cheveux brun très foncé en une dizaine de masses, un épi au sommet. Sourcils droits, yeux étroits, bouche en trait. La barbe de trois jours disparaît de son visage de départ, trop fine pour la distance du jeu ; elle reste au choix chez le coiffeur. Il se tient pieds écartés, coudes pliés, menton un peu baissé. Le foulard reste avec les tenues achetées ; il s'enlève dans l'armoire. Coupes, vêtements et visages déjà payés sont gardés.

| Rôle | Couleur dominante | Accessoire signature | Posture au repos | Regard |
|---|---|---|---|---|
| Joueur | Bleu pétrole | Foulard rouge à deux pans | Ancré, prêt à partir | Décidé |
| Police | Bleu nuit | Casquette crème | Mains au ceinturon | Droit, attentif |
| Chapeaux-Melon | Aubergine sombre | Chapeau melon à ruban bordeaux | Mains croisées devant, buste droit | De haut |
| Lapins | Craie grisée | Capuche à oreilles, une cassée | Voûté, mains dans la poche, rebondit sur un pied | Par en dessous |
| Vigiles | Anthracite | Béret noir | Bras croisés | Fixe |
| Douaniers | Vert bouteille | Casquette plate et lampe | Lampe basse | Balaie |
| Marchands | Celle de leur boutique | Un outil de leur métier (mètre, crayon, ciseaux, torchon) | Mains sur le comptoir | Accueillant |
| Dockers | Orange brûlé | Casque | Appuyé, pouces au gilet | Fatigué, franc |
| Passants | Tons sourds | Aucun, ou un seul (sac, chapeau) | Trois ou quatre selon l'âge | Varié, jamais dur |

**Poids.** Le héros passe d'environ 26 000 triangles à 15 000, un passant d'environ 22 000 à 12 000. Des formes plus simples sont à la fois plus belles et plus légères.

## 4. Fiches d'animation

Durées en secondes : préparation / action / retour au calme. Règle gardée du Témoin 2 : **le bouton répond dès la première image, un geste ne retire jamais la main plus de 0,2 s en pleine action, et dégâts, étoiles et argent gardent leur calcul.**

« Annulation » dit ce qui coupe le geste. Une coupure repart toujours de la pose en cours, jamais d'un saut.

### Personnages : vie et déplacements

| Geste | Déclencheur | Durée | Ce qu'on voit | Son | Effet | Annulation |
|---|---|---|---|---|---|---|
| Attente vivante | 2 s sans bouger | 0,2 / 0,8 / 0,3, toutes les 5 à 9 s | Le poids passe d'une jambe à l'autre. Puis un geste à lui : le héros resserre son foulard, l'agent parle à sa radio, le Melon ajuste son chapeau | Tissu, très bas | Aucun | Tout bouton ou stick |
| Regard | Quelqu'un parle, une voiture arrive, un objet est utilisable, un crime a lieu | 0,05 / 0,12 / 0,3 | Les yeux puis la tête tournent, 60° au plus ; le corps ne suit pas | Aucun | Aucun | Une cible plus importante |
| Marche, course | Stick | Inchangée | Validée. S'ajoutent les pans du foulard et les poings fermés en course | Pas selon le sol | Poussière en course | — |
| Arrêt de course | Stick lâché en courant | 0 / 0,12 / 0,15 | Talons plantés, buste en arrière, le foulard passe devant | Semelle | Petit nuage | Stick |
| Saut | Croix | 0,04 / inchangé / 0,12 | Genoux fléchis, bras ouverts, réception tassée | Élan, réception | Poussière | Roulade |
| Roulade | Rond | 0,03 / 0,40 / 0,07 | Épaule d'abord, pas la tête ; le foulard s'enroule | Tissu | Poussière | Saut, une fois au sol |
| Nager, se hisser | Bord de l'eau, Triangle | 0,1 / 0,35 / 0,2 | Deux mains sur le bord, traction, un genou, debout ; il secoue ses bras | Eau qui coule | Gouttes, flaque | Non, trop court |

### Personnages : armes et combat

| Geste | Déclencheur | Durée | Ce qu'on voit | Son | Effet | Annulation |
|---|---|---|---|---|---|---|
| Coup de poing | Frapper | 0,06 / 0,07 / 0,25 tenus | Tout le corps s'arme à l'opposé, détente, pose tenue bras tendu | Souffle, impact | Éclat bref | Coup suivant, roulade |
| Troisième coup | Troisième appui à la suite | 0,10 / 0,08 / 0,30 tenus | Pas en avant, coup montant | Impact grave | Éclat plus large | Roulade |
| Batte, clé | Frapper | 0,08 / 0,09 / 0,28 tenus | Arc complet, l'arme finit derrière l'épaule | Souffle long, bois ou métal | Éclat | Roulade |
| Sortir, ranger, viser, recharger | Boutons actuels | Inchangée | Validés au Témoin 2 ; mêmes gestes pour agents, bandes et gardes (0,2 s, avant leur premier tir) | Existants | — | Existante |
| Tir | Frapper, arme en main | 0 / 0,04 / 0,16 | Recul du poignet, de l'épaule, puis du buste ; la culasse recule | Existant | Éclair bref, douille | Tir suivant |
| Lancer un fumigène | Frapper | 0,12 / 0,08 / 0,20 | Bras armé derrière la tête, l'objet part de la main en cloche | Souffle, rebond | Traînée | Roulade, avant le lâcher |
| Adversaire qui frappe | Il est prêt à frapper | 0,35 annoncés / 0,08 / 0,25 tenus | Il recule l'épaule, sourcils froncés, arme levée. L'attente entre deux coups existe déjà : elle devient visible. Pour le premier, il arme en approchant. Dégâts et cadence ne changent pas | Inspiration | Éclat | S'il est touché |
| Encaisser | Coup ou balle reçus | 0 / 0,08 / 0,22 | Le buste part dans le sens du coup, la tête suit, un pas de rattrapage | Impact sourd | Éclat | Ne bloque jamais |
| Blessé | Santé sous 35 % | Boucle | Une main sur les côtes, il boite ; sa vitesse ne change pas | Souffle court | Aucun | La santé remonte |
| Tomber | Coup fort, voiture, explosion | 0,05 / inchangé / — | Bras qui cherchent l'équilibre, puis le corps qui roule | Existant | Poussière | — |
| Se relever | Fin de l'étourdissement | 0,15 / 0,35 / 0,2 | Il roule sur le côté, pousse sur les mains, un genou, debout, s'époussette | Tissu | Poussière | Stick dès qu'il est à genoux |
| À couvert | Près d'un mur, menacé | 0,05 / 0,15 / 0,15 | Dos ou épaule contre l'abri, il se penche pour tirer | Tissu | Aucun | Stick |

### Personnages : interactions

| Geste | Déclencheur | Durée | Ce qu'on voit | Son | Effet | Annulation |
|---|---|---|---|---|---|---|
| Payer | Achat validé | 0,1 / 0,25 / 0,15 | Main à la poche, billets sur le comptoir ; le marchand les prend et ouvre son tiroir | Papier, tiroir | Paillettes discrètes | Non ; on peut acheter à la suite |
| Recevoir | Après l'achat | 0,1 / 0,25 / 0,15 | Le marchand pose l'objet, le héros le range à sa ceinture ou dans son dos | Objet posé | Aucun | Stick |
| Téléphone | Flèche haut | 0,08 / 0,12 / 0,15 | Il sort l'appareil, l'écran éclaire son visage, le menu s'ouvre | Clic | Lueur | Rond |
| Masque | Flèche bas | 0,1 / 0,2 / 0,1 | Deux mains au visage, tête baissée ; il relève la tête masqué | Tissu | Aucun | Coup reçu : le masque est mis |
| Sac de butin | Premier objet volé | Continu | Un sac apparaît sur l'épaule et gonfle en trois tailles ; il penche un peu quand c'est lourd | Tissu, métal | Aucun | — |
| Ramasser | Triangle | 0,08 / 0,2 / 0,1 | Il se penche, attrape, l'objet suit sa main jusqu'au sac | Papier ou métal | Un éclat | Stick |
| Crocheter, écouter, percer | Pendant les gestes de casse | 0,15 / boucle / 0,15 | Accroupi devant la serrure, oreille contre le coffre, bras qui vibrent avec la perceuse | Existants | Étincelles | Rond |
| Prendre une caisse | Triangle | 0,12 / 0,28 / 0,1 | Genoux pliés, deux mains dessous, il se redresse et cale la caisse contre lui | Bois | Poussière | Avant de soulever |
| Poser, charger | Triangle | 0,1 / 0,25 / 0,1 | Il descend la caisse jusqu'au sol, ou la glisse dans le coffre | Bois sur tôle | Aucun | Non |
| Monter à vélo, le relever | Triangle | 0,1 / 0,3 / 0,1 | Il redresse le guidon, enjambe, un pied sur la pédale | Roue libre | Aucun | Stick, avant d'enjamber |
| Monter en voiture | Triangle | Inchangée | Validé au Témoin 2 ; mêmes gestes pour agents et conducteurs | Existants | La caisse s'affaisse | Existante |
| Monter en bateau | Triangle | 0,15 / 0,35 / 0,15 | Un pied sur le bord, l'autre dedans, le bateau penche | Bois, eau | Ronds dans l'eau | Avant le premier pied |
| Dormir | Triangle devant le lit | 0,2 / 0,8 / 0,8 | Il s'assoit, s'allonge, l'écran s'éteint ; au réveil il s'étire | Ressorts | Aucun | Avant le noir |
| Coffre-fort, armoire | Triangle | 0,1 / 0,3 / 0,2 | Il tourne la molette ou tire la porte, le menu s'ouvre | Clics, charnière | Aucun | Rond |
| Coiffeur, cabine | Achat | 0,2 / 0,6 / 0,3 | Assis, ciseaux du coiffeur, regard au miroir ; ou rideau tiré, puis rouvert | Ciseaux, anneaux | Mèches qui tombent | Rond passe la scène |

### Personnages : police, passants et foule

| Geste | Déclencheur | Durée | Ce qu'on voit | Son | Effet | Annulation |
|---|---|---|---|---|---|---|
| Agent : appel radio | Il voit un crime ou perd le joueur | 0,1 / 0,8 / 0,2 | Main à l'épaule, tête penchée | Grésillement | Aucun | Coup reçu |
| Agent : sommation | Il rattrape le joueur | 0,1 / 0,3 / 0,2 | Bras tendu, paume ouverte, l'autre main sur l'arme | Sifflet | Aucun | Fuite du joueur |
| Agent : sortie de voiture | Arrivée sur place | 0,2 / 0,3 / 0,2 | Portière, un pied, debout, à l'abri derrière elle | Existants | La caisse remonte | Coup reçu |
| Arrestation | Inchangé | Inchangée | Validée au Témoin 2 | Existants | — | — |
| S'asseoir, se lever | Banc ou terrasse | 0,15 / 0,35 / 0,2 | Il marche jusqu'au bord, se retourne, s'assoit une main sur l'assise | Bois | Aucun | Peur |
| Foule : surprise | Coup, tir ou choc proche | 0,05 / 0,15 / 0,3 | Sursaut, tête vers le bruit, épaules hautes | Exclamation | Aucun | — |
| Foule : fuite | Après la surprise | 0,1 / boucle | Buste en avant, bras levés pour certains, un sac serré pour d'autres | Pas, cris brefs | Poussière | Danger loin |
| Foule : curieux | Danger à plus de 15 m | 0,2 / 4 à 8 / 0,3 | Deux ou trois s'arrêtent, se penchent ; l'un regarde avec son téléphone | Murmures | Aucun | Danger proche |
| Foule : retour au calme | Danger fini | 3 à 5 | Ils ralentissent, regardent derrière eux, les épaules descendent, puis ils reprennent leur chemin | Souffle | Aucun | Nouveau danger |
| Marchand | Client, attente, braquage | 0,15 / 0,3 / 0,2 | Il sert, essuie son comptoir, lève les mains en douceur | Torchon, tiroir | Aucun | Braquage |
| Parapluie | La pluie commence ou s'arrête | 0,1 / 0,25 / 0,1 | Il s'ouvre au-dessus de la tête, se secoue avant de se fermer | Toile | Gouttes | Course |

### Objets : portes, coffres et contenants

| Objet | Déclencheur | Durée | Ce qu'on voit | Son | Effet | Annulation |
|---|---|---|---|---|---|---|
| Portes de boutique | La main qui pousse | Inchangée | Validées au Témoin 2 | Existants | — | — |
| Grille, porte du personnel | La main ou le pied-de-biche | 0,08 / 0,35 / 0,9 | La poignée, puis le battant ; forcée, elle cède d'un coup sec et vibre | Serrure, charnière | Éclat de bois si forcée | — |
| Porte ronde du coffre | Coffre ouvert | 0,4 / 1,2 / 0,3 | Le volant tourne, les verrous rentrent, la porte lourde part lentement et s'arrête avec un léger retour. Le passage est libre dès le début, comme aujourd'hui | Verrous, masse d'acier | Souffle de poussière, lumière | — |
| Rideau de fer | Alarme | 0,05 / 0,5 / 0,3 | Il tombe, rebondit de 3 cm, vibre | Tôle | Poussière | — |
| Vitrine | Coup ou balle | 0 / 0,5 / — | Une fêlure, une image, puis les éclats tombent et glissent | Verre | Éclats | — |
| Tiroir-caisse | Paiement ou braquage | 0,03 / 0,1 / 0,2 | Il jaillit, tremble, se referme à la main | Ressort | Aucun | — |
| Portes de conteneur | Pied-de-biche | 0,3 / 0,9 / 0,3 | La barre tourne, un battant puis l'autre, tôle qui bat | Acier | Poussière, rouille | Rond pendant l'effort |
| Coffre de voiture | Caisse chargée ou reprise | 0,08 / 0,25 / 0,2 | Le hayon monte, la caisse s'affaisse, il se referme | Vérin, claquement | Aucun | — |
| Portes de hangar, de bus | Inchangé | Inchangée | Existantes ; un petit rebond en fin de course | Existants | Aucun | — |

### Objets : port, ramassage et casse

| Objet | Déclencheur | Durée | Ce qu'on voit | Son | Effet | Annulation |
|---|---|---|---|---|---|---|
| Grues | Travail ou joueur aux commandes | 0,4 / inchangé / 0,6 | Départ et arrêt en douceur, pinces qui se verrouillent, charge qui se balance puis se calme | Moteur, pinces | Feu orange | — |
| Barrières du port | Un véhicule s'approche à moins de 12 m | 0,2 / 1,0 / 0,3 | La lisse monte, tremble en haut, redescend derrière lui. Décor seulement : elle ne bloque jamais le passage | Moteur, butée | Feu rouge, puis vert | — |
| Passerelle du navire | Accostage ou départ | 0,3 / 1,5 / 0,3 | Elle descend jusqu'au quai, se pose, remonte avant le départ | Chaîne | Poussière | — |
| Objet ramassé | La main le touche | 0 / 0,2 / 0,1 | Il suit la main jusqu'au sac, en rapetissant | Selon l'objet | Un éclat | — |
| Objet porté | Tant qu'il est tenu | Continu | Il suit les mains avec un léger retard, tape à chaque pas en course | Discret | Aucun | — |
| Objet lancé | Lâcher de la main | Trajectoire | Il tourne, rebondit deux fois, roule, s'arrête | Rebonds | Poussière | — |
| Objet cassé | Choc | 0 / 0,05 / — | Il s'écrase une image, puis se sépare en gros morceaux | Selon la matière | 4 à 8 morceaux | — |

### Objets : véhicules, armes et nature

| Objet | Déclencheur | Durée | Ce qu'on voit | Son | Effet | Annulation |
|---|---|---|---|---|---|---|
| Suspension | Monter, descendre, charger | 0 / 0,1 / 0,4 | La caisse s'affaisse de 3 à 5 cm du bon côté, puis remonte | Ressort | Aucun | — |
| Inclinaison en route | Freinage, virage, bosse | Inchangée | Existante ; un petit tremblement au ralenti | Existants | Fumée d'échappement | — |
| Deux-roues | Virage, arrêt | 0,05 / continu / 0,2 | Il penche dans le virage, un pied à terre à l'arrêt | Roue libre | Aucun | — |
| Armes | Tir | 0 / 0,04 / 0,12 | Culasse, pompe, barillet ou verrou selon l'arme | Existants | Éclair d'une image, douille, fumée légère | — |
| Herbe | Personnage ou voiture qui passe | 0 / 0,1 / 0,6 | Les touffes s'écartent, puis se redressent avec un petit retour | Froissement | Brins qui volent | — |
| Eau | Jambes, coque, chute | 0 / continu / 1,2 | Ronds autour des jambes, sillage derrière un bateau, gerbe | Clapot | Gouttes | — |
| Poussière | Course, freinage, chute, porte lourde | 0 / 0,1 / 0,5 | Deux ou trois bouffées mates, jamais un nuage permanent | — | — | — |
| Traces | Sable, terre, sol mouillé, dérapage | 0 / immédiat / 8 à 12 | Empreintes de pas qui s'effacent ; traces de pneus existantes | — | — | — |

## 5. Le parcours témoin

Un seul film, le même trajet avant et après, joué avec les vrais boutons, 75 secondes environ.

1. **La rue, place du Carillon.** Le héros attend, un passant le croise et le regarde. Il marche, court, s'arrête net, saute un muret.
2. **La boutique, Chez Nougat.** Il pousse la porte, paie, reçoit, salue, ressort.
3. **L'accroc.** Un Chapeau-Melon arme son coup ; esquive, trois coups, il tombe et se relève. La foule sursaute, fuit, puis se calme.
4. **Le casse, l'agence du Carillon.** Masque, porte forcée, coffre qui s'ouvre, billets jusqu'au sac, un agent à la radio.
5. **La fuite.** Voiture, dérapage, portière d'agent.
6. **Le quai.** Conteneur ouvert, caisse soulevée, chargée dans le coffre, barrière qui se lève.

**Ce qui est livré.** Les gestes de ce trajet : regard vers le héros, arrêt talons plantés, payer et recevoir, coup annoncé, tomber et se relever, sursaut, fuite et retour au calme, masque, pied-de-biche, serrure, perceuse, butin glissé dans un sac qui grossit, appel radio, sortie de voiture d'un agent, prendre, porter et charger une caisse. La roulade aussi : la tête du héros passait sous le sol, il roule maintenant en boule sur l'épaule. Les objets : tiroir-caisse, grille et porte du personnel, porte ronde du coffre, coffre de voiture, portes de conteneur, barrière du port. Devant un comptoir, une serrure ou un coffre, le personnage se tient de trois quarts : la caméra est au sud, son dos cachait ses mains.

**Écarts avec le plan.** Chez Nougat ne vend rien au héros : c'est un client qui paie et repart avec son sachet, et le héros fait son achat à l'Armurerie Poivre. L'appel radio ouvre la fuite au lieu de fermer le casse. Toute la police et tous les Chapeaux-Melon portent la nouvelle tenue, pas seulement ceux du trajet : deux uniformes différents côte à côte auraient paru une erreur. La vitrine, le rideau de fer, la passerelle, les grues et les autres gestes des fiches restent pour l'étape 4.

Personnages refaits pour ce témoin : le héros d'abord, puis un agent, un Chapeau-Melon, Monsieur Nougat et trois passants. Les autres suivent à l’étape 3, une fois ce témoin validé (c’est fait).

## 6. Étapes, chacune avec ton feu vert

| Étape | Contenu | Ce que tu reçois |
|---|---|---|
| 1. Le héros parfait (validé) | Sculpture, matière, visage, foulard, posture, attente, regard, coups, encaisser, se relever | Photos avant / après, un film et une version Mac |
| 2. Le parcours témoin (validé) | Les six scènes, les cinq rôles du trajet, les gestes et objets qu'on y voit | Le film avant / après et une version Mac |
| 3. Tous les personnages (validé) | Police, bandes, vigiles, douaniers, marchands, dockers, passants, garde-robe et coiffures | Planche complète et version Mac |
| 4. Le reste des animations | Bateaux, lit, coiffeur, grues, passerelle, herbe, eau, traces | Films courts et version Mac |

**Ce qui est livré à l'étape 4.** Mer et eau : enjamber le bord d'un bateau, la coque qui s'enfonce et se balance, se hisser sur le quai, dégouliner, s'ébrouer. Chez soi : coffre-fort et armoire ouverts à la main, se coucher, dormir, s'étirer, sortir son téléphone. Boutiques : le fauteuil du coiffeur, la cabine d'essayage. Port : grues adoucies, échelle des cabines, passerelle, portes des hangars. Casses : rideau de fer, vitrine qui se fend puis éclate. Rue : bancs, parapluies, « Halte ! », épaule à l'abri, fumigène lancé, culasse et pompe des armes, pied à terre et vélo relevé, moteur au ralenti. Sol : herbe qui s'écarte, traces de pas, pas mouillés.

**Écarts avec le plan.** Le rideau de fer, la vitrine et la passerelle, prévus au parcours témoin, sont ici. La cabine d'essayage est devenue une cabine à mi-hauteur : fermée jusqu'en haut, sa tête passait à travers. Deux anciens défauts corrigés au passage : dans toutes les boutiques les semelles s'enfonçaient de dix centimètres dans le plancher, et la tête du pilote sortait du toit des bateaux à cabine. On barre maintenant ces bateaux debout sur le pont, à une vraie roue, où l'on se voit.

**Vu en filmant, pas corrigé (hors périmètre : les sols).** Quand un arbre se perce devant le joueur, le sol autour de lui perd ses nuances d'un coup, puis les retrouve. C'était déjà là avant cette étape : dans `WorldBuilder.build`, la matière percée (`_cut_mat`) ne reçoit pas la trame des sols (`ground_tex`) que reçoit `_decor_mat`. À corriger avec le feu vert du porteur.

## 7. Garanties

- **Rien d'autre ne bouge.** Les commandes, la marche, les dégâts, les étoiles, les prix, les missions et la carte gardent leurs valeurs. Les vérifications automatiques doivent rester au vert.
- **Sauvegardes gardées.** Une partie en cours s'ouvre telle quelle, avec ses vêtements et ses coupes.
- **Aucune téléportation, aucun membre à travers un objet, aucune porte sans geste.** Le joueur simulé du Témoin 2 contrôle déjà les sauts de position et les durées. Il suivra tout le parcours et contrôlera aussi mains, portes et caisses.
- **60 images par seconde visées.** Figurines environ 40 % plus légères ; gestes calculés seulement à l'écran ; herbe, traces et ronds dans l'eau limités autour du joueur et coupés en qualité basse. Le chiffre réel se lit sur ton Mac, avec le compteur des options : ici, je ne mesure que le travail demandé à la machine.
- **Tout est original.** Sculptures, gestes et sons sont faits par nos propres outils.
