## Les imprévus de la rue (étape 41) : quand et où la ville interpelle le joueur. Une scène par ligne ; ce qui s'y passe
## est dans scripts/game/encounters/. Rien n'est imposé : passer son chemin suffit, la scène s'éteint d'elle-même.
##
## where : "walk" trottoir de ville, "road" bord d'une rue où l'on roule, "sea" mer près d'un quai, "slope" rue en pente,
## "tree" au pied d'un arbre. foot, drive : proposé à pied, au volant. hours : [de, à] (vide : toujours).
## weight : chances d'être tirée ; near, far : à combien de mètres du joueur (toujours hors de sa vue).
const LIST := {
	"snatch": {"name": "Vol à l'arraché", "where": "walk", "foot": true, "drive": false, "hours": [8, 24], "weight": 1.2, "near": 26.0, "far": 46.0},
	"hitch": {"name": "Auto-stoppeur", "where": "road", "foot": false, "drive": true, "hours": [], "weight": 1.6, "near": 60.0, "far": 130.0, "rural": true},
	"breakdown": {"name": "Voiture en panne", "where": "road", "foot": true, "drive": true, "hours": [], "weight": 1.3, "near": 40.0, "far": 120.0, "rural": true},
	"tourist": {"name": "Touriste perdue", "where": "walk", "foot": true, "drive": false, "hours": [9, 20], "weight": 1.0, "near": 26.0, "far": 44.0},
	"snapshot": {"name": "Une photo, s'il vous plaît", "where": "walk", "foot": true, "drive": false, "hours": [9, 21], "weight": 0.8, "near": 26.0, "far": 44.0},
	"groom": {"name": "Marié en retard", "where": "road", "foot": true, "drive": true, "hours": [10, 18], "weight": 0.7, "near": 45.0, "far": 110.0},
	"drift": {"name": "Barque à la dérive", "where": "sea", "foot": true, "drive": true, "hours": [6, 22], "weight": 1.4, "near": 20.0, "far": 90.0},
	"cat": {"name": "Chat perché", "where": "tree", "foot": true, "drive": false, "hours": [8, 21], "weight": 0.8, "near": 24.0, "far": 50.0},
	"brawl": {"name": "Dispute", "where": "walk", "foot": true, "drive": false, "hours": [11, 26], "weight": 1.0, "near": 26.0, "far": 44.0},
	"racket": {"name": "Racket", "where": "walk", "foot": true, "drive": false, "hours": [18, 28], "weight": 1.1, "near": 26.0, "far": 44.0},
	"spill": {"name": "Cageot renversé", "where": "slope", "foot": true, "drive": false, "hours": [7, 19], "weight": 0.9, "near": 26.0, "far": 60.0},
	"fugitive": {"name": "L'homme aux menottes", "where": "walk", "foot": true, "drive": false, "hours": [], "weight": 0.7, "near": 26.0, "far": 44.0},
	"briefcase": {"name": "La mallette", "where": "walk", "foot": true, "drive": false, "hours": [9, 24], "weight": 0.8, "near": 26.0, "far": 44.0},
	"bags": {"name": "Les cabas de Madame", "where": "walk", "foot": true, "drive": false, "hours": [8, 20], "weight": 1.0, "near": 26.0, "far": 44.0},
	"cart": {"name": "La charrette folle", "where": "slope", "foot": true, "drive": false, "hours": [7, 20], "weight": 0.8, "near": 26.0, "far": 60.0},
}

## Attente avant la première rencontre, puis entre deux (secondes de jeu calme).
const FIRST := 70.0
const EVERY := [95.0, 190.0]
## Une scène ne revient pas avant d'en avoir vu tant d'autres.
const MEMORY := 7
## Au-delà, la scène est abandonnée (m) ; engagée (le joueur s'en est mêlé), on lui laisse plus de champ.
const LOST := 95.0
const LOST_ENGAGED := 240.0
## Personne ne s'en mêle : au bout de tant de secondes, chacun rentre chez soi.
const PATIENCE := 75.0

const PAY := {"snatch": 40, "student": 15, "musician": 0, "runaway": 180, "breakdown": 35, "push": 45, "tourist": 20, "snapshot": 10, "groom": 120, "drift": 50, "cat": 15, "brawl": 20,
	"racket": 60, "spill": 15, "fugitive": 150, "briefcase": 50, "stolen_case": 400, "purse": 60, "bags": 12, "cart": 30}

## Ce que l'on se dit.
const SAY := {
	"snatch": {"victim": ["Au voleur ! Mon sac !", "Arrêtez-le ! Il a mon sac !"], "wait": "Il est parti par là !", "thanks": ["Mon sac ! Toute ma vie est là-dedans. Tenez.", "Il y a encore des gens bien. Prenez ça, si, si."],
		"kept": "Mais… vous aussi ?! Au voleur !", "thief": ["Pousse-toi !", "Trop lent !"], "caught": ["Aïe ! Garde-le, ton sac !", "C'est bon, je lâche !"]},
	"tourist": {"call": "Excusez-moi ! Je crois que je tiens mon plan à l'envers.", "ask": "Je cherche %s. C'est loin ?", "chat": ["Chez nous, les rues sont droites.", "C'est ravissant. Pourquoi veut-on raser tout ça ?", "Ne marchez pas si vite, j'ai de mauvaises sandales !",
		"Mon guide dit que la ville est « tranquille ». Il date un peu."], "thanks": "C'est là ! Vous êtes un ange. Tenez, pour votre peine.", "lost": "Bon… Je vais demander à quelqu'un d'autre."},
	"snapshot": {"call": "Pardon ! Vous pourriez nous prendre en photo ?", "pose": ["Attends, rentre le ventre !", "Souris, pour une fois !"], "thanks": "Oh, elle est superbe ! Merci mille fois.", "poor": "On voit surtout le trottoir… Merci quand même."},
	"cat": {"call": "Psst ! Vous, là ! Biscotte est montée et ne sait plus descendre.", "thanks": "Biscotte ! Vilaine fille. Merci, vraiment. Prenez ça.", "wait": "Doucement, elle griffe quand elle a peur."},
	"bags": {"call": "Jeune homme ! Vous qui avez de bons bras…", "chat": ["Le maire veut mon immeuble pour y mettre un parking.", "Quarante-deux ans que j'habite ici. Quarante-deux.", "Doucement, il y a des œufs !", "Mon mari portait tout. Il est mort d'un rhume, lui qui portait tout."],
		"thanks": "Vous êtes un brave petit. Tenez, et prenez aussi ce pot de confiture.", "kept": "Mes courses ! Il s'en va avec mes courses !"},
	"spill": {"call": "Mes oranges ! Rattrapez-les, elles filent !", "thanks": "Tout y est, ou presque. Prenez-en une, elles sont de Val-Réglisse.", "few": "Le reste finira à la mer… Merci d'avoir couru."},
	"cart": {"call": "Ma charrette ! Elle descend toute seule !", "thanks": "Vous l'avez arrêtée à mains nues ! Tenez, tenez.", "crash": "Mon étal… Vingt cageots…"},
	"brawl": {"a": ["C'était MA place !", "Répète un peu ?", "Ta voiture dépasse !"], "b": ["Ta place ? Quelle place ?", "Je répète quand je veux !", "Et ta sœur, elle dépasse ?"], "calm": ["Bon, bon. On ne va pas se battre pour ça.", "Il a raison. On est ridicules."], "thanks": "Merci. Sans vous, on finissait à l'hôpital."},
	"racket": {"thug": ["Ton portefeuille. Vite.", "On ne le répétera pas."], "victim": ["Laissez-moi, je n'ai rien !", "À l'aide !"], "turn": ["De quoi tu te mêles, toi ?", "Tu veux jouer au héros ?"], "scared": ["Ouh là, il est armé ! On s'en va !", "C'est bon, c'est bon !"],
		"thanks": "Sans vous… Tenez. C'est de bon cœur, et ça vaut mieux que dans leurs poches."},
	"fugitive": {"call": "Toi ! Casse-moi ces menottes, je te paierai !", "work": "Plus vite, ils arrivent !", "thanks": "Libre ! Voilà pour toi. On ne s'est jamais vus.", "caught": "Vendu ! Je m'en souviendrai !", "agent": "Merci de l'avoir retenu. La ville vous doit ça."},
	"briefcase": {"owner": ["Taxi ! Taxi !", "En retard, en retard, toujours en retard…"], "thanks": "Ma mallette ! Je n'avais même pas vu… Tenez, et pas un mot à mon associé.", "kept": "Une serviette pleine de billets. Personne ne t'a vu. Presque personne.", "goons": ["Cette mallette est à nous.", "Pose ça par terre. Doucement."]},
	"breakdown": {"call": "Elle fume, elle tousse, elle ne démarre plus…", "try": "Si vous y connaissez quelque chose…", "fixed": "Elle ronronne ! Vous avez des mains en or. Tenez.", "push": "Rien à faire. On la pousse jusqu'à la place libre, là-devant ?", "pushed": "Ici, ça ira. Le dépanneur saura la trouver. Merci !"},
	"hitch": {"call": "Hé ! Vous allez par là ?", "wait": "Vous me prenez ?"},
	"groom": {"call": "Je me marie dans deux minutes et ma voiture est morte !", "drive": ["Plus vite, elle va croire que j'ai changé d'avis !", "Attention au gâteau ! Non, il n'y a pas de gâteau, je panique !", "Ma cravate est droite ? Dites que ma cravate est droite."],
		"thanks": "On y est ! Vous êtes invité, pour toujours. Tenez !", "late": "Trop tard… Elle est repartie avec le photographe.", "guests": ["Le voilà !", "Vive les mariés !", "Enfin !"]},
	"drift": {"call": "Hé ho ! Le moteur a rendu l'âme, je pars au large !", "help": "Poussez vers le quai, je rame avec les mains !", "thanks": "Terre ferme ! Je vous dois une bouillabaisse. En attendant, tenez."},
}

## Les trois sortes d'auto-stoppeurs : apparence, où ils vont, ce qu'ils racontent en route.
const RIDERS := {
	"student": {"name": "Étudiante", "sex": "f", "lines": ["J'ai un oral dans une heure. Sur le droit de la mer.", "Vous conduisez toujours comme ça ?", "Mon prof dit que le port appartient à tout le monde. Et au maire, un peu plus.", "On respire mieux dès qu'on sort de la ville."], "bye": "C'est parfait ici. Tenez, pour l'essence !"},
	"musician": {"name": "Musicien", "sex": "m", "lines": ["Je joue de la contrebasse. Enfin, je jouais. On me l'a volée.", "Vous connaissez la boîte de nuit de la corniche ? On m'y attend.", "Le secret, c'est le silence entre les notes. Et de se faire payer d'avance."], "bye": "Merci, l'ami. Je n'ai rien sur moi, mais je parlerai de toi en ville."},
	"runaway": {"name": "Homme pressé", "sex": "m", "lines": ["Roule. Ne te retourne pas.", "Si on te demande, tu n'as vu personne.", "C'est quoi, cette voiture derrière ?", "Je t'expliquerai. Non, en fait, je ne t'expliquerai pas."], "bye": "Arrête-toi là. Prends ça, et oublie ma tête."},
}
