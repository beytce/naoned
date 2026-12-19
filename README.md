# Port-Mirabelle

Jeu en monde ouvert dans le navigateur, vue du dessus inclinée, style maquette pastel. Un monde mignon, un gameplay adulte.

## Lancer le jeu

```bash
npm install
npm run dev      # puis ouvrir l'adresse affichée (aussi accessible depuis un téléphone sur le même réseau)
npm test         # tests (collisions, carte, voiture, sauvegarde)
npm run build    # version publiable dans dist/
```

## Commandes

| | Clavier | Tactile |
|---|---|---|
| Marcher | ZQSD / WASD / flèches | joystick (pouce gauche, n'importe où) |
| Courir | Maj | pousser le joystick jusqu'au bord |
| Action (monter, descendre, parler) | E | gros bouton rond |
| Frein à main / klaxon | Espace / H | boutons qui apparaissent en voiture |
| Menu | Échap | ☰ |

## Organisation du code

| Dossier | Rôle |
|---|---|
| `src/world/zones/` | **La carte, en données** : une zone = un fichier (rues, maisons, objets, chemins des passants). |
| `src/world/` | Transforme les données en monde jouable (obstacles, chemins, intérieurs). |
| `src/physics/` | Collisions en 2D vue de dessus. |
| `src/entities/` | Joueur, passants (PNJ), véhicules : la logique, sans affichage. |
| `src/render/` | Affichage 3D (three.js) : décor, figurines, voiture, caméra, effet maquette. |
| `src/ui/` | Interface : bulles, messages, commandes tactiles, menu. |
| `src/save/` | Sauvegarde locale versionnée. |
| `src/game/` | Le chef d'orchestre qui relie tout. |

À venir dans leurs propres dossiers : `combat/`, `police/`, `economy/`, `missions/`.

## Ajouter quelque chose à la carte

Tout se passe dans `src/world/zones/carillon.ts` (x vers l'est, y vers le sud, en mètres) :

- **une maison** : une ligne dans `buildings` (position, taille, hauteur, couleur, type de toit, côté de la porte) ;
- **un arbre, un banc, un réverbère…** : une ligne dans `props` ;
- **une voiture** : une ligne dans `vehicles` ;
- **un trajet de passants** : des points dans `walk.nodes`, des liaisons dans `walk.links` (`=` à la fin dessine un passage piéton).

`npm test` vérifie ensuite que la carte reste cohérente : point d'apparition libre, aucun chemin de passant qui traverse un mur, tous les chemins reliés.
