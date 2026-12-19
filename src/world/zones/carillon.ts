import type { ZoneDef } from '../types';

/**
 * PLACE DU CARILLON — première zone de Port-Mirabelle (Vieux-Carillon).
 *
 * Tout ce qui est dans la zone est ici. Pour ajouter une maison, un arbre, un banc :
 * ajouter une ligne dans la bonne liste. Repère : x vers l'est, y vers le sud, en mètres.
 *
 * Plan (80 × 80 m) :
 *   - rues nord-sud : x 20→28 et x 52→60 ; rues est-ouest : y 20→28 et y 52→60
 *   - la place au centre (28→52), cinq pâtés de maisons autour
 *   - le quai au sud (y 60→66), puis le canal
 */
export const carillon: ZoneDef = {
  id: 'carillon',
  name: 'Place du Carillon',
  city: 'Port-Mirabelle',
  width: 80,
  height: 80,
  // Arrêt de bus, au bord de la place, face à la supérette.
  spawn: { x: 36.6, y: 29.1, facing: -90 },

  ground: [
    { kind: 'sidewalk', x: 0, y: 0, w: 20, h: 20 },
    { kind: 'sidewalk', x: 28, y: 0, w: 24, h: 20 },
    { kind: 'sidewalk', x: 60, y: 0, w: 20, h: 20 },
    { kind: 'sidewalk', x: 0, y: 28, w: 20, h: 24 },
    { kind: 'sidewalk', x: 60, y: 28, w: 20, h: 24 },
    { kind: 'plaza', x: 28, y: 28, w: 24, h: 24 },
    { kind: 'sidewalk', x: 0, y: 60, w: 80, h: 6 },
    { kind: 'water', x: 0, y: 66, w: 80, h: 14 },
  ],

  roads: [
    { dir: 'v', x: 20, y: 0, w: 8, h: 60 },
    { dir: 'v', x: 52, y: 0, w: 8, h: 60 },
    { dir: 'h', x: 0, y: 20, w: 80, h: 8 },
    { dir: 'h', x: 0, y: 52, w: 80, h: 8 },
  ],

  buildings: [
    // Pâté nord-ouest
    { id: 'nw1', x: 0.5, y: 8, w: 8, h: 9.5, height: 7, color: '#f9b9c6', roof: 'gable', roofColor: '#e9897d', door: 's' },
    { id: 'nw2', x: 9, y: 7, w: 8.5, h: 10.5, height: 9, color: '#b8ead3', roof: 'hip', roofColor: '#5fb3a8', door: 's' },
    { id: 'nw3', x: 0.5, y: 0.5, w: 17, h: 6, height: 6, color: '#d3c2f2', roof: 'flat', roofColor: '#a98bd6' },
    // Pâté nord (autour de la supérette)
    { id: 'nm1', x: 30.5, y: 0.5, w: 3.6, h: 17, height: 8.5, color: '#d3c2f2', roof: 'gable', roofColor: '#a98bd6', door: 's' },
    { id: 'nm2', x: 46, y: 0.5, w: 3.5, h: 17, height: 7, color: '#fde9a6', roof: 'hip', roofColor: '#e9897d', door: 's' },
    { id: 'nm3', x: 34.5, y: 0.5, w: 11, h: 6, height: 9.5, color: '#bfe0f7', roof: 'flat', roofColor: '#7fb2dc' },
    // Pâté nord-est
    { id: 'ne1', x: 62.5, y: 8, w: 8, h: 9.5, height: 6.5, color: '#ffd0b0', roof: 'gable', roofColor: '#e9897d', door: 's' },
    { id: 'ne2', x: 71, y: 7.5, w: 8.5, h: 10, height: 8, color: '#b8ead3', roof: 'gable', roofColor: '#5fb3a8', door: 's' },
    { id: 'ne3', x: 62.5, y: 0.5, w: 17, h: 6.5, height: 10, color: '#f9b9c6', roof: 'flat', roofColor: '#e9897d' },
    // Pâté ouest
    { id: 'wm1', x: 0.5, y: 30.5, w: 17, h: 8, height: 7, color: '#fde9a6', roof: 'gable', roofColor: '#e9897d', door: 'n' },
    { id: 'wm2', x: 0.5, y: 39.5, w: 8, h: 10, height: 9, color: '#d3c2f2', roof: 'hip', roofColor: '#a98bd6', door: 's' },
    { id: 'wm3', x: 9, y: 39.5, w: 8.5, h: 10, height: 6, color: '#bfe0f7', roof: 'gable', roofColor: '#7fb2dc', door: 'e' },
    // Pâté est
    { id: 'em1', x: 62.5, y: 30.5, w: 8, h: 9, height: 8, color: '#b8ead3', roof: 'gable', roofColor: '#5fb3a8', door: 'n' },
    { id: 'em2', x: 71, y: 30.5, w: 8.5, h: 9, height: 6, color: '#ffd0b0', roof: 'hip', roofColor: '#e9897d', door: 'n' },
    { id: 'em3', x: 62.5, y: 40, w: 17, h: 9.5, height: 7, color: '#f9b9c6', roof: 'gable', roofColor: '#e9897d', door: 's' },
  ],

  interiors: [
    {
      id: 'nougat',
      name: 'Chez Nougat',
      sign: 'CHEZ NOUGAT',
      x: 34.5,
      y: 7,
      w: 11,
      h: 10.5,
      height: 4.2,
      color: '#fff3e2',
      roofColor: '#6fc2b8',
      door: { side: 's', at: 0.5, width: 1.6 },
      furniture: [
        { kind: 'shelf', x: 37.5, y: 8.5, w: 1, h: 4 },
        { kind: 'shelf', x: 40.5, y: 8.5, w: 1, h: 4 },
        { kind: 'fridge', x: 43.6, y: 7.6, w: 1.5, h: 5.5 },
        { kind: 'counter', x: 35.2, y: 14.5, w: 3, h: 0.8 },
      ],
      keeper: { x: 36.4, y: 13.7, name: 'Monsieur Nougat', greeting: 'Bienvenue chez Nougat !' },
    },
  ],

  props: [
    // La place
    { type: 'fountain', x: 40, y: 40, size: 3 },
    { type: 'tree', x: 34, y: 34 },
    { type: 'tree', x: 46, y: 34 },
    { type: 'tree', x: 34, y: 46 },
    { type: 'tree', x: 46, y: 46 },
    { type: 'bench', x: 36.5, y: 32.5, rot: 0 },
    { type: 'bench', x: 43.5, y: 47.5, rot: 180 },
    { type: 'flowerbed', x: 43.5, y: 32.5, color: '#ffb3c7' },
    { type: 'flowerbed', x: 36.5, y: 47.5, color: '#ffe08a' },
    { type: 'stall', x: 47, y: 37, rot: 270, color: '#ff9fb2' },
    { type: 'stall', x: 47, y: 43, rot: 270, color: '#8fd6c9' },
    { type: 'busStop', x: 33.5, y: 29.2, rot: 180 },
    // Réverbères le long des trottoirs
    { type: 'lamp', x: 19.6, y: 10 },
    { type: 'lamp', x: 28.4, y: 10 },
    { type: 'lamp', x: 51.6, y: 10 },
    { type: 'lamp', x: 60.4, y: 10 },
    { type: 'lamp', x: 10, y: 19.6 },
    { type: 'lamp', x: 70, y: 19.6 },
    { type: 'lamp', x: 10, y: 28.4 },
    { type: 'lamp', x: 70, y: 28.4 },
    { type: 'lamp', x: 19.6, y: 40 },
    { type: 'lamp', x: 60.4, y: 40 },
    { type: 'lamp', x: 10, y: 51.6 },
    { type: 'lamp', x: 70, y: 51.6 },
    { type: 'lamp', x: 24, y: 60.4 },
    { type: 'lamp', x: 56, y: 60.4 },
    // Le quai
    { type: 'tree', x: 8, y: 64.5 },
    { type: 'tree', x: 30, y: 64.5 },
    { type: 'tree', x: 50, y: 64.5 },
    { type: 'bench', x: 16, y: 64.6, rot: 0 },
    { type: 'bench', x: 44, y: 64.6, rot: 0 },
    { type: 'bench', x: 66, y: 64.6, rot: 0 },
    { type: 'kiosk', x: 73, y: 64.2, color: '#ffc2a6' },
    // Chantiers au bout des rues (limites de la zone pour l'instant)
    { type: 'barrier', x: 24, y: 0.6, size: 8, rot: 0 },
    { type: 'barrier', x: 56, y: 0.6, size: 8, rot: 0 },
    { type: 'barrier', x: 0.6, y: 24, size: 8, rot: 90 },
    { type: 'barrier', x: 79.4, y: 24, size: 8, rot: 90 },
    { type: 'barrier', x: 0.6, y: 56, size: 8, rot: 90 },
    { type: 'barrier', x: 79.4, y: 56, size: 8, rot: 90 },
  ],

  vehicles: [{ id: 'bulle', model: 'bulle', x: 44, y: 26.3, heading: 0, color: '#ffd66e' }],

  walk: {
    nodes: [
      { id: 'nw_a', x: 18.75, y: 2 },
      { id: 'nw_c', x: 18.75, y: 18.75 },
      { id: 'nw_b', x: 2, y: 18.75 },
      { id: 'nm_a', x: 29.25, y: 2 },
      { id: 'nm_b', x: 29.25, y: 18.75 },
      { id: 'nm_door', x: 40, y: 18.75 },
      { id: 'nm_c', x: 50.75, y: 18.75 },
      { id: 'nm_d', x: 50.75, y: 2 },
      { id: 'ne_a', x: 61.25, y: 2 },
      { id: 'ne_b', x: 61.25, y: 18.75 },
      { id: 'ne_c', x: 78, y: 18.75 },
      { id: 'wm_a', x: 2, y: 29.25 },
      { id: 'wm_b', x: 18.75, y: 29.25 },
      { id: 'wm_c', x: 18.75, y: 50.75 },
      { id: 'wm_d', x: 2, y: 50.75 },
      { id: 'em_a', x: 61.25, y: 29.25 },
      { id: 'em_b', x: 78, y: 29.25 },
      { id: 'em_c', x: 61.25, y: 50.75 },
      { id: 'em_d', x: 78, y: 50.75 },
      // La place : bords des passages piétons, tour de la place, tour de la fontaine
      { id: 'pc_nw', x: 29.25, y: 29.25 },
      { id: 'pc_n', x: 40, y: 29.25 },
      { id: 'pc_ne', x: 50.75, y: 29.25 },
      { id: 'pc_se', x: 50.75, y: 50.75 },
      { id: 'pc_s', x: 40, y: 50.75 },
      { id: 'pc_sw', x: 29.25, y: 50.75 },
      { id: 'p_nw', x: 30.2, y: 30.2 },
      { id: 'p_n', x: 40, y: 30.2 },
      { id: 'p_ne', x: 49.8, y: 30.2 },
      { id: 'p_e', x: 49.8, y: 40 },
      { id: 'p_se', x: 49.8, y: 49.8 },
      { id: 'p_s', x: 40, y: 49.8 },
      { id: 'p_sw', x: 30.2, y: 49.8 },
      { id: 'p_w', x: 30.2, y: 40 },
      { id: 'f_n', x: 40, y: 35 },
      { id: 'f_e', x: 45, y: 40 },
      { id: 'f_s', x: 40, y: 45 },
      { id: 'f_w', x: 35, y: 40 },
      // Le quai
      { id: 'q_a', x: 2, y: 61.5 },
      { id: 'q_1', x: 18.75, y: 61.5 },
      { id: 'q_2', x: 29.25, y: 61.5 },
      { id: 'q_3', x: 40, y: 61.5 },
      { id: 'q_4', x: 50.75, y: 61.5 },
      { id: 'q_5', x: 61.25, y: 61.5 },
      { id: 'q_e', x: 78, y: 61.5 },
    ],
    links: [
      // Trottoirs
      'nw_a nw_c', 'nw_c nw_b',
      'nm_a nm_b', 'nm_b nm_door', 'nm_door nm_c', 'nm_c nm_d',
      'ne_a ne_b', 'ne_b ne_c',
      'wm_a wm_b', 'wm_b wm_c', 'wm_c wm_d',
      'em_a em_b', 'em_a em_c', 'em_c em_d',
      // Place
      'p_nw p_n', 'p_n p_ne', 'p_ne p_e', 'p_e p_se', 'p_se p_s', 'p_s p_sw', 'p_sw p_w', 'p_w p_nw',
      'p_n f_n', 'p_e f_e', 'p_s f_s', 'p_w f_w',
      'f_n f_e', 'f_e f_s', 'f_s f_w', 'f_w f_n',
      'pc_nw p_nw', 'pc_n p_n', 'pc_ne p_ne', 'pc_se p_se', 'pc_s p_s', 'pc_sw p_sw',
      // Quai
      'q_a q_1', 'q_1 q_2', 'q_2 q_3', 'q_3 q_4', 'q_4 q_5', 'q_5 q_e',
      // Passages piétons (=)
      'nw_c nm_b =', 'nm_c ne_b =', 'nw_c wm_b =', 'nw_b wm_a =', 'ne_c em_b =', 'ne_b em_a =',
      'nm_b pc_nw =', 'nm_door pc_n =', 'nm_c pc_ne =',
      'wm_b pc_nw =', 'em_a pc_ne =', 'wm_c pc_sw =', 'em_c pc_se =',
      'wm_c q_1 =', 'pc_sw q_2 =', 'pc_s q_3 =', 'pc_se q_4 =', 'em_c q_5 =', 'wm_d q_a =', 'em_d q_e =',
    ],
  },

  npcCount: 10,
};
