// Types de la carte. Une zone est décrite UNIQUEMENT par des données (voir zones/*.ts).
// Repère : x vers l'est, y vers le sud, en mètres. Un rectangle = coin haut-gauche + taille.

export interface Rect {
  x: number;
  y: number;
  w: number;
  h: number;
}

export interface Point {
  x: number;
  y: number;
}

export type RoofStyle = 'gable' | 'hip' | 'flat';

/** Bâtiment plein : on ne peut pas y entrer. */
export interface BuildingDef extends Rect {
  id: string;
  /** Hauteur des murs, en mètres. */
  height: number;
  color: string;
  roof: RoofStyle;
  roofColor: string;
  /** Côté de la porte décorative (aucune porte si absent). */
  door?: 'n' | 's' | 'e' | 'w';
}

/** Bâtiment où l'on entre : murs fins, porte, intérieur. */
export interface InteriorDef extends Rect {
  id: string;
  name: string;
  height: number;
  color: string;
  roofColor: string;
  /** Côté de la porte et sa position (0 = début du mur, 1 = fin). */
  door: { side: 'n' | 's' | 'e' | 'w'; at: number; width: number };
  /** Mobilier intérieur qui bloque le passage (coordonnées absolues). */
  furniture: Array<Rect & { kind: 'shelf' | 'counter' | 'fridge' }>;
  /** Personne derrière le comptoir. */
  keeper?: Point & { name: string; greeting: string };
  sign?: string;
}

export type PropType =
  | 'tree'
  | 'bench'
  | 'lamp'
  | 'fountain'
  | 'stall'
  | 'busStop'
  | 'barrier'
  | 'bollard'
  | 'flowerbed'
  | 'kiosk';

export interface PropDef extends Point {
  type: PropType;
  /** Orientation en degrés (0 = face au sud). */
  rot?: number;
  color?: string;
  /** Taille libre selon le type (rayon de la fontaine, largeur d'une barrière…). */
  size?: number;
}

export interface VehicleDef extends Point {
  id: string;
  model: 'bulle';
  /** Cap en degrés : 0 = vers l'est, 90 = vers le sud. */
  heading: number;
  color: string;
}

/** Sol : chaussée par défaut ; ces zones sont des trottoirs, une place ou de l'eau. */
export interface GroundDef extends Rect {
  kind: 'sidewalk' | 'plaza' | 'water' | 'grass';
}

export interface WalkNode extends Point {
  id: string;
}

export interface ZoneDef {
  id: string;
  name: string;
  city: string;
  width: number;
  height: number;
  spawn: Point & { facing: number };
  ground: GroundDef[];
  /** Chaussées (pour le marquage au sol). 'h' = est-ouest, 'v' = nord-sud. */
  roads: Array<Rect & { dir: 'h' | 'v' }>;
  buildings: BuildingDef[];
  interiors: InteriorDef[];
  props: PropDef[];
  vehicles: VehicleDef[];
  /** Chemins des passants : des points et les liaisons entre eux. */
  walk: {
    nodes: WalkNode[];
    /** Paires d'identifiants ; '=' en fin de paire = passage piéton dessiné. */
    links: string[];
  };
  npcCount: number;
  /** Murs invisibles en plus des bords de la zone (eau, chantiers). */
  extraWalls?: Rect[];
}
