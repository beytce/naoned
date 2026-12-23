# Analyse de la vidéo de référence et plan (étape 39, à valider)

Demande du porteur du 23 décembre 2026 : analyser la référence, comparer, proposer un plan, puis attendre. **Rien n'a été modifié dans le jeu.** On reprend des principes et des mesures, jamais un modèle, un personnage, un nom, une icône ou un son.

Mesures prises sur deux vidéos (12 s de balade, 7,5 s de combat, 1 163 images) et deux captures ; chez nous, sur 313 images filmées dans le jeu et trois captures en rendu Mac.

## Ce qu'il faut retenir

- **La marche est déjà juste.** Même allure à l'écran (23 % de la largeur par seconde des deux côtés) et mêmes cinq pas par seconde. On n'y touche pas.
- **La caméra est trop collée.** Dans la référence, le personnage se décale jusqu'à 25 % de la largeur, du côté opposé à sa marche : on voit où il va. Chez nous, il ne quitte jamais le centre de plus de 1,6 %.
- **Il manque des ombres franches le jour.** Les zones sombres occupent 18 à 22 % de l'image dans les deux captures de référence, 1 % chez nous à 11 h. Notre soleil est dans le dos de la caméra : les ombres partent derrière les objets, là où on ne les voit pas.
- **Le sol est trop bavard.** Nos pavés mesurent un sixième du personnage, les dalles de la référence environ la moitié. Il se dispute l'attention avec le héros.
- **Le vrai retard est dans les gestes.** Monter en voiture, sortir une arme, mettre un masque, payer, se faire arrêter : aujourd'hui, tout cela se fait d'un coup, sans geste.

## Trois décisions pour toi

| Question | Choix possibles | Ma recommandation |
|---|---|---|
| 1. Taille de la tête | A : 47 % du corps, comme aujourd'hui et proche de la vidéo. B : 40 %, le réglage de la rue témoin que tu avais validée à l'étape 33. C : 35 %, un vrai tiers | B : plus adulte, et le visage reste lisible de loin |
| 2. Temps pour monter en voiture | A : 0,7 s, et 0,5 s quand on est poursuivi. B : 1,4 s, plus réaliste | A : le geste se voit sans gêner une fuite |
| 3. Recharger une arme | A : un geste, sans bloquer le tir. B : un vrai temps mort où l'on ne peut pas tirer | A : tu as demandé de garder le combat tel quel |

Sur la tête, ta demande et la vidéo se contredisent : un tiers dans le texte, plus de la moitié à l'image. C'est la seule question qui change toutes les figurines, d'où la planche de comparaison.

## 1. Graphismes

| Sujet | Référence | Aujourd'hui | Réglage proposé |
|---|---|---|---|
| Taille du héros à l'écran | 11 à 11,5 % de la hauteur | 14 % | Caméra à 36 m au lieu de 32 (12,5 %) |
| Tête | Environ 60 % de la figurine, capuche comprise | 47 %, du menton au sommet du crâne | Question 1. `HEAD_SIZE` : A = 1,0 ; B = 0,8 ; C = 0,62, avec le col à reprendre |
| Formes | Arêtes toutes arrondies, pierres irrégulières | Bien sur les maisons et la végétation, plus raide sur trottoirs et panneaux | Arrondis de 4 à 6 cm sur bordures, marches, panneaux et pancartes de la rue témoin |
| Matière | Mate, un seul reflet doux sur les têtes | Proche ; carrosseries un peu ternes en plein jour | Garder ; reflet large et doux sur le toit des voitures |
| Zones sombres | 18 à 22 % de l'image (deux captures) | 1 % à 11 h, 6 % à 18 h | Viser 10 à 15 % le jour |
| Ombre au soleil | 40 % de la clarté du sol éclairé | 49 % à 11 h, 55 % à 18 h | 42 % environ, teinte bleu-violet gardée |
| Direction du soleil | De côté : les ombres traversent le chemin | Derrière la caméra à midi | Au moins 35° de décalage latéral à toute heure, hauteur maximale 42° au lieu de 50° |
| Hautes lumières | Clarté 77 à 84 sur 100 | 87 à 88 : trottoirs et façades trop blancs | Trottoir et enduits clairs 8 % plus foncés, exposition 0,80 au lieu de 0,84 |
| Flou du haut | Contours 1,4 à 1,5 fois plus larges dans le premier huitième de l'image | 1,3 pixel tout en haut : presque rien | Flou de 4 pixels en haut, qui commence plus tôt |
| Flou du bas | Marqué dans le dernier cinquième, à l'œil (sous-titres gênants pour mesurer) | 5 pixels tout en bas | Garder |
| Zone nette | De 17 à 75 % de la hauteur | De 5 à 75 % | De 15 à 75 % |

## 2. Disposition des éléments

| Sujet | Référence | Aujourd'hui | Réglage proposé |
|---|---|---|---|
| Sol | Grandes dalles calmes, bordures nettes, taches claires larges | Petits pavés réguliers partout | Pavés 2,5 fois plus grands, contraste divisé par deux, rangée de bordure plus claire |
| Chemin | 5 personnages de large, 8 avec ses bas-côtés, bordé de socles et de murets | Chaussée de 7 personnages, vide au milieu | Même largeur (la circulation en dépend) ; caniveaux, seuils et passages dessinent un couloir |
| Premier regard | Le héros, puis un seul point fort coloré par écran | Quatre façades vives, stores, fleurs et enseignes à égalité | Un point fort par écran ; façades voisines 15 % moins saturées |
| Objets | Groupes de deux à quatre, puis du vide | Semés régulièrement le long des murs | Trois groupes composés dans la rue témoin (terrasse, livraison, fleurs), du vide entre eux |
| Hauteurs | Bas devant, haut derrière, jamais rien devant le héros | Règle déjà en place ; panneaux et pancartes passent encore devant | Pancarte « À vendre » décalée de 2 m de la porte |
| Entrées | Marche, encadrement et lumière | Porte peu visible sous le store à 11 h | Seuil en pierre claire, paillasson, lampe allumée dans la boutique même le jour |

## 3. Effets visuels

| Sujet | Référence | Aujourd'hui | Réglage proposé |
|---|---|---|---|
| Coup porté | Éclat étoilé plus large que le personnage, 0,1 s ; étincelles 0,2 s ; sol teinté de rouge | Étoile qui tourne 0,32 s, image figée 0,04 à 0,1 s | Éclat plus grand et plus court (0,12 s), quatre éclats, lueur au sol 0,1 s |
| Action réussie | Une trentaine de petits éclats, un peu moins d'une seconde, puis rien | Message écrit surtout | Six à dix éclats crème pour ramasser, payer, ouvrir ; 0,5 s |
| Pas | Quelques brins qui volent dans l'herbe | Poussière seulement en retombant d'un saut | Deux grains de poussière tous les deux pas en courant, brins dans l'herbe |
| Eau et herbe | Reflets en paquets, touffes qui bougent | Déjà en place | Rien |
| Écran | Aucun effet permanent | Poussière dorée discrète | Rien |

## 4. Déplacements

| Sujet | Référence | Aujourd'hui | Réglage proposé |
|---|---|---|---|
| Allure | 2,6 hauteurs de personnage par seconde | 2,5 (6,4 m/s) | Garder |
| Départ et arrêt | Un dixième de seconde, sans glisser | Pareil | Garder |
| Virages | Courbe continue | Pareil (demi-tour en 0,15 s) | Garder |
| Collisions | Glisse le long des bords | Glisse, mais reste collé derrière un pare-chocs | Contourner tout seul un obstacle de moins d'un mètre quand on pousse presque à côté |
| Portes | Pas visibles dans la vidéo | Le héros peut buter sur le montant | Guidage doux vers le milieu de la porte (30 cm au plus) |

La démarche a demandé trois essais à l'étape 35. Ses réglages restent verrouillés par le test « Caméra fixe ».

## 5. Mouvements du corps

| Sujet | Référence | Aujourd'hui | Réglage proposé |
|---|---|---|---|
| Rythme et rebond | 5 pas par seconde, rebond de quelques pour cent de la taille | Pareil | Garder |
| Tête | D'aplomb, presque immobile | D'aplomb, regarde le virage d'abord | Garder |
| Tissu et cheveux | La capuche et la cape suivent avec un léger retard | Tout est rigide | Cheveux, bas de blouson, foulards et robes : retard de 0,12 s, 5 % de la taille au plus |
| Bras avec un objet | L'objet est tenu à deux mains contre le corps, il ne balance pas | L'arme pend et balance ; la batte traverse le sol | Une tenue par famille d'arme (voir les gestes) |
| Attente | Clignement, objet serré | Respiration, clignement, coup d'œil autour | Une petite action toutes les 6 à 10 s : manches, montre, étirement, regard vers un passant proche |

## 6. Caméra

| Sujet | Référence | Aujourd'hui | Réglage proposé |
|---|---|---|---|
| Angle | Fixe, environ 45° | 45°, champ de 28° | Garder |
| Place du héros en balade | De 22 à 74 % de la largeur, de 20 à 47 % de la hauteur | 48,4 à 51,1 % de la largeur | Avance de 12 % de la largeur sur les côtés, 10 % vers le bas, 4 % vers le haut |
| Vitesse du décalage | Se fait en 0,7 s environ, d'un mouvement continu | Aucun décalage | Départ après 0,35 s dans la même direction, puis 0,7 s ; retour en 1,2 s à l'arrêt |
| Combat | Entre 43 et 52 % de la largeur, presque pas de décalage | Vise vers la cible | Avance coupée quand on vise, qu'on frappe ou qu'on est dans une boutique |
| Suivi | Pas de retard visible | 0,06 s | Garder : c'est le cadre qui glisse, pas le héros qui traîne |
| Entrée dans une boutique | Pas visible dans la vidéo | La façade fond en moins d'une demi-seconde, avec un passage gris et sombre | Lampes allumées avant le fondu, façade qui s'abaisse au lieu de devenir grise, 0,45 s |

L'avance est moitié moins forte que dans la référence parce que nos rues sont plus denses. À l'étape 35, toute avance avait été retirée car elle faisait tanguer l'image à chaque virage : le délai de 0,35 s sert à l'éviter. Elle se coupera dans les options.

## 7. Interface

| Sujet | Référence | Aujourd'hui | Réglage proposé |
|---|---|---|---|
| Toujours visible | Quatre petits cœurs, une jauge, deux objets, le plan | Dix cœurs, quatre raccourcis, arme, argent, heure, plan | Cœurs de moitié plus petits et cachés à pleine santé ; raccourcis montrés 3 s puis cachés |
| Aides | Aucune en balade | Quatre pastilles pendant 14 s | 6 s, puis seulement l'action possible |
| Nom du quartier | Petit, en bas à gauche, environ 3 s | Grande plaque au milieu en haut | En bas à gauche, sans plaque, 3 s |
| Plan | 13 % de la largeur | 16 % | 13 % |
| Choix d'objet | S'ouvre en 0,13 s, se ferme en 0,2 s, monde flouté | Bandeau en 0,11 s | Garder le bandeau |

## Inventaire des gestes actuels

« Fait » : le geste existe. « Sec » : l'action existe mais se fait d'un coup. « Absent » : rien ne se voit.

| Famille | Fait | Sec | Absent |
|---|---|---|---|
| Armes | Visée, coups enchaînés, roulade, tir par la fenêtre, tir depuis un abri | Sortir, ranger, changer d'arme, s'accroupir | Recul du corps, recharger, arme rangée visible dans le dos ou à la ceinture |
| Véhicules | Pédaler, tenir le guidon, être éjecté, rouler au sol | Monter, descendre, voler, sortir un conducteur (la portière s'ouvre, le héros disparaît) | S'asseoir, démarrer, mains qui tournent le volant, regard dans le virage, relever un vélo |
| Portes | Battants qui s'ouvrent et se referment, clochette, façade qui s'efface | La porte s'ouvre seule à 2 m | Main qui pousse ou tire, fermeture amortie |
| Monde | Sauter, monter sur un muret, nager, plonger, porter une caisse, creuser | Ramasser, poser, se hisser sur un quai, dormir (écran noir) | S'asseoir, acheter, payer, téléphoner, essayer une tenue, se faire coiffer |
| Dialogue | Boîte avec portrait ; le passant fait signe | Le passant agite la main pendant toute la discussion | Le héros regarde, écoute, hoche la tête |
| Police | Poursuite, encerclement, taser, sirènes | Arrestation (le héros reste debout, écran noir) | Mains en l'air du héros, menottes, fouille |
| États | Respiration, regard, clignement, peur, colère, K.-O. | Masque mis et retiré, chute, relevé des passants | Fatigue, blessure légère, relevé du héros |
| Foule | Sursaut, fuite, bousculade, chute, bulles, parapluie, téléphone en marchant | Mains en l'air du marchand | Témoin qui sort son téléphone pour appeler, passants mains en l'air, retour au calme progressif |

Deux défauts vus en filmant : la batte tenue le long du corps traverse le sol (elle apparaît en violet), et l'intérieur de Chez Nougat passe par un gris sombre avant de s'éclairer.

## Fiches des gestes

La vidéo ne montre ni armes à feu, ni voitures, ni portes, ni arrestation. Les durées ci-dessous sont donc **mes propositions**, dans le rythme de la référence : départ vif, retour souple. Elles se liront dans un seul fichier de réglages.

| Geste | Déclencheur | Anticipation + action + retour | Son et effet | Si on annule |
|---|---|---|---|---|
| Sortir une arme de poing | L1, R1, bandeau | 0,06 + 0,14 + 0,08 s ; la main va à la ceinture | Cliquetis court | Un autre choix enchaîne sans finir |
| Sortir une arme longue ou la batte | Idem | 0,10 + 0,20 + 0,10 s ; la main passe derrière l'épaule | Frottement de tissu | Idem |
| Ranger | Choix des poings | 0,05 + 0,18 + 0,07 s ; l'arme reste visible à sa place | Clic doux | Viser la ressort aussitôt |
| Porter | Arme en main | Une main : bras plié à la hanche ; deux mains : arme en travers du buste | Aucun | Sans objet |
| Viser | L2 | 0 + 0,12 + 0,18 s ; buste tourné vers la cible, jambes libres | Aucun | Relâcher : retour en 0,18 s |
| Tirer | R2 | 0 + 0,05 + 0,16 s ; recul de l'épaule 6 à 14° selon l'arme | Son existant, éclair 0,07 s, douille | Le tir suivant repart de la pose en cours |
| Recharger | Chargeur vide, ou 1,5 s sans tirer | 0,10 + 0,55 + 0,15 s | Deux clics | Tirer, rouler ou courir l'interrompt sans perte |
| Coup de poing, batte | R2 | 0,07 + 0,10 + 0,18 s ; batte 0,14 + 0,12 + 0,28 s | Son existant, traînée claire, éclat | Roulade possible pendant le retour |
| Se couvrir | Contre un abri, menacé | 0 + 0,18 + 0,15 s ; une main posée sur l'abri | Frottement | Bouger : il se relève en 0,12 s |
| Pousser une porte | Marcher vers le battant | 0,08 + 0,30 + 0,20 s ; main tendue, battant qui suit la main | Clochette au contact | Reculer : la porte se referme en 0,9 s |
| Monter en voiture | Triangle | Deux pas, puis portière 0,20 + s'asseoir 0,30 + fermer 0,20 s | Portière, claquement, moteur | Stick poussé avant de s'asseoir : il renonce |
| Descendre | Triangle, à l'arrêt | Portière 0,18 + sortir 0,27 + refermer 0,20 s | Portière | En fuite : la portière reste ouverte |
| Sortir un conducteur | Triangle | Portière 0,15 + tirer 0,35 s, puis monter | Portière, cri du conducteur | Un coup reçu interrompt le geste |
| Voiture fermée à clé | Triangle | Coup de coude 0,12 + 0,18 s, puis monter | Vitre brisée, alarme parfois | S'éloigner : la vitre reste cassée |
| Conduire | Volant | Mains qui tournent de 35° au plus, tête de 15° vers le virage | Aucun | Sans objet |
| Relever un vélo, se relever | Triangle ; fin de chute | 0,10 + 0,35 + 0,15 s ; appui sur une main, un genou, debout | Poussière légère | Bouger accélère la fin |
| Parler | Triangle devant quelqu'un | Les deux se tournent en 0,2 s ; un geste par réplique, 0,6 s | Aucun | S'éloigner : petit salut |
| Payer, ramasser, poser | Achat, objet | 0,08 + 0,25 + 0,15 s ; l'objet passe par la main | Pièces ou choc doux, six éclats | L'achat est déjà compté, seul le geste s'arrête |
| Téléphone | Flèche haut | 0,06 + 0,16 + 0,12 s ; visage éclairé la nuit | Petit bip | Rangé en 0,12 s |
| Masque | Flèche bas | 0,08 + 0,28 + 0,10 s ; les deux mains au visage | Tissu | Coup reçu : le masque reste comme avant |
| Lit, coffre, coiffeur | Triangle | S'asseoir 0,35 s puis écran habituel | Existants | Rond : il se relève |
| Arrestation | Agent au contact | Mains en l'air 0,25 s, agent derrière lui, menottes 0,5 s, puis fondu | Clic des menottes | Rien ne change : l'arrestation est déjà acquise |
| K.-O. | Santé à zéro | Genou 0,18 s, chute 0,30 s, poussière | Choc sourd | Sans objet |
| Témoin qui appelle | Crime vu | Téléphone à l'oreille en 0,3 s, tenu pendant les 4 s actuelles | Bulle existante | Bousculé : le téléphone tombe |
| Foule qui se calme | Danger passé | Cours, marche vite, se retourne, reprend, sur 6 à 10 s | Aucun | Nouveau danger : il repart |

Règle pour tous : le bouton répond dès la première image, le geste ne retire jamais la main au joueur plus de 0,2 s en pleine action, et le résultat (dégâts, étoiles, argent) garde le calcul actuel.

## Le plan

Rue témoin proposée : **la rue devant Chez Nougat**, là où commence la partie. En trente mètres, elle réunit une boutique qui s'ouvre, un café, un passage piéton, des voitures et des passants. La Grand-Rue n'a que le studio, fermé tant qu'on ne l'a pas acheté.

| Étape | Contenu | Ce que tu valides |
|---|---|---|
| Témoin 1 : l'image et la caméra | Avance de la caméra, recul à 36 m, tête choisie, soleil de côté et ombres, flou du haut, sol calmé, trois groupes d'objets, interface allégée, éclat des coups, tissu qui suit | Captures à 11 h, 18 h et 22 h, et vidéo du même trajet avant/après |
| Témoin 2 : les gestes du parcours | Pousser une porte, parler, sortir, viser, tirer, ranger ; monter, conduire, descendre ; poursuite, mains en l'air, menottes ; témoin au téléphone | Vidéo avant/après du parcours complet que tu as décrit |
| Suite 3 : tous les autres gestes | Payer, téléphone, masque, s'asseoir, lit, coffre, coiffeur, caisses, vélo, relevé, blessure, foule qui se calme | Une vidéo par famille |
| Suite 4 : l'image dans toute la ville | Sol, lumière et groupes d'objets, quartier par quartier, puis la banque, puis le port | Un quartier à la fois |

Chaque étape attend ton feu vert. L'ordre suit ce qui se voit le plus : la caméra et la lumière changent chaque seconde de jeu, les gestes viennent juste après.

**Ce qui ne bouge pas** : missions, police, économie, sauvegarde, tes cinq commandes, la démarche, la carte.

**Ce que j'écarte, sauf avis contraire** : la roue des armes (tu as préféré le bandeau à l'étape 35), les motos (le jeu n'en a pas encore, elles restent dans la suite du lot D), pousser un conteneur (la grue le fait déjà au port).

**Fluidité** : 60 images par seconde visées. La rue de Chez Nougat demande aujourd'hui 4,0 millions de triangles et 1 167 appels de dessin ; je m'engage à ne pas dépasser 5 % de plus à l'étape témoin. Des ombres plus longues coûtent un peu : elles seront réduites en qualité moyenne et courtes en qualité basse. La vitesse réelle ne se mesure que sur ton Mac.

## Limites de l'analyse

- Je n'ai pas pu voir ce qui déclenche le décalage de la caméra dans la référence : la marche, le lieu ou le stick droit. Le sens et la durée, eux, se lisent bien.
- Les vidéos sont des captures d'écran d'un essai filmé, plus sombres que l'original. Les mesures de lumière viennent des deux captures nettes.
- Les tuiles de sol et l'ombre de la référence sont mesurées sur une seule image chacune.
- La montée en voiture n'est pas dans mes films du jeu : le héros simulé est resté derrière le pare-chocs. Ce que j'en dis vient de la lecture du code (`_enter`, `_exit_vehicle` dans `scripts/game/game.gd`).
