// Rendu : lumière douce, ombres, et effet maquette (flou en haut et en bas de l'écran).
import * as THREE from 'three';
import { PALETTE as C } from './palette';

export type Quality = 0 | 1 | 2; // basse, moyenne, haute

const TILT_SHIFT = {
  vertex: /* glsl */ `
    varying vec2 vUv;
    void main() { vUv = uv; gl_Position = vec4(position.xy, 0.0, 1.0); }
  `,
  fragment: /* glsl */ `
    uniform sampler2D tDiffuse;
    uniform vec2 texel;
    uniform float strength;
    varying vec2 vUv;
    const vec2 taps[12] = vec2[](
      vec2(-0.326, -0.406), vec2(-0.840, -0.074), vec2(-0.696, 0.457), vec2(-0.203, 0.621),
      vec2(0.962, -0.195), vec2(0.473, -0.480), vec2(0.519, 0.767), vec2(0.185, -0.893),
      vec2(0.507, 0.064), vec2(0.896, 0.412), vec2(-0.322, -0.933), vec2(-0.792, -0.598)
    );
    void main() {
      vec4 base = texture2D(tDiffuse, vUv);
      float band = smoothstep(0.16, 0.5, abs(vUv.y - 0.52)) * strength;
      vec3 col = base.rgb;
      if (band > 0.01) {
        vec3 sum = col;
        for (int i = 0; i < 12; i++) sum += texture2D(tDiffuse, vUv + taps[i] * texel * band * 7.0).rgb;
        col = sum / 13.0;
      }
      // Couleurs un peu plus franches, comme un jouet sous la lampe.
      float l = dot(col, vec3(0.299, 0.587, 0.114));
      col = mix(vec3(l), col, 1.05);
      float vig = smoothstep(1.15, 0.35, length(vUv - 0.5));
      col *= mix(0.88, 1.0, vig);
      gl_FragColor = linearToOutputTexel(vec4(col, 1.0));
    }
  `,
};

export class Renderer {
  readonly renderer: THREE.WebGLRenderer;
  readonly scene = new THREE.Scene();
  readonly camera: THREE.PerspectiveCamera;
  readonly sun: THREE.DirectionalLight;
  quality: Quality;
  private target: THREE.WebGLRenderTarget | null = null;
  private postScene = new THREE.Scene();
  private postCam = new THREE.OrthographicCamera(-1, 1, 1, -1, 0, 1);
  private postMat: THREE.ShaderMaterial;
  private readonly isTouch: boolean;

  constructor(private readonly canvas: HTMLCanvasElement) {
    this.isTouch = matchMedia('(pointer: coarse)').matches;
    this.renderer = new THREE.WebGLRenderer({ canvas, antialias: !this.isTouch, powerPreference: 'high-performance' });
    this.renderer.shadowMap.enabled = true;
    this.renderer.shadowMap.type = THREE.PCFSoftShadowMap;
    this.renderer.outputColorSpace = THREE.SRGBColorSpace;

    this.scene.background = new THREE.Color(C.sky);
    this.scene.fog = new THREE.Fog(C.fog, 55, 110);

    this.camera = new THREE.PerspectiveCamera(34, 1, 1, 200);

    const hemi = new THREE.HemisphereLight('#fff6fb', '#c7b6e6', 2.1);
    this.scene.add(hemi);
    this.sun = new THREE.DirectionalLight('#fff0dc', 2.4);
    this.sun.castShadow = true;
    this.sun.shadow.bias = -0.0004;
    this.sun.shadow.normalBias = 0.03;
    this.sun.shadow.radius = 4;
    const s = this.sun.shadow.camera;
    s.left = -30;
    s.right = 30;
    s.top = 30;
    s.bottom = -30;
    s.near = 1;
    s.far = 90;
    this.scene.add(this.sun, this.sun.target);

    this.postMat = new THREE.ShaderMaterial({
      uniforms: { tDiffuse: { value: null }, texel: { value: new THREE.Vector2() }, strength: { value: 1 } },
      vertexShader: TILT_SHIFT.vertex,
      fragmentShader: TILT_SHIFT.fragment,
      depthTest: false,
      depthWrite: false,
    });
    const tri = new THREE.BufferGeometry();
    tri.setAttribute('position', new THREE.Float32BufferAttribute([-1, -1, 0, 3, -1, 0, -1, 3, 0], 3));
    tri.setAttribute('uv', new THREE.Float32BufferAttribute([0, 0, 2, 0, 0, 2], 2));
    const quad = new THREE.Mesh(tri, this.postMat);
    quad.frustumCulled = false;
    this.postScene.add(quad);

    this.quality = this.isTouch ? 1 : 2;
    this.applyQuality();
    window.addEventListener('resize', () => this.resize());
    this.resize();
  }

  setQuality(q: Quality): void {
    if (q === this.quality) return;
    this.quality = q;
    this.applyQuality();
  }

  private applyQuality(): void {
    const q = this.quality;
    const dpr = window.devicePixelRatio || 1;
    this.renderer.setPixelRatio(Math.min(dpr, q === 2 ? 2 : q === 1 ? 1.5 : 1));
    const size = q === 2 ? 2048 : 1024;
    if (this.sun.shadow.mapSize.x !== size) {
      this.sun.shadow.mapSize.set(size, size);
      this.sun.shadow.map?.dispose();
      this.sun.shadow.map = null;
    }
    this.renderer.shadowMap.type = q === 0 ? THREE.PCFShadowMap : THREE.PCFSoftShadowMap;
    this.resize();
  }

  resize(): void {
    const w = this.canvas.clientWidth || window.innerWidth;
    const h = this.canvas.clientHeight || window.innerHeight;
    this.renderer.setSize(w, h, false);
    this.camera.aspect = w / h;
    // Écran en portrait (téléphone) : on élargit le champ pour voir assez autour de soi.
    this.camera.fov = w < h ? 46 : 34;
    this.camera.updateProjectionMatrix();
    this.target?.dispose();
    this.target = null;
    if (this.quality > 0) {
      const pr = this.renderer.getPixelRatio();
      this.target = new THREE.WebGLRenderTarget(Math.floor(w * pr), Math.floor(h * pr), {
        samples: this.isTouch ? 0 : 4,
        type: THREE.HalfFloatType,
      });
      this.postMat.uniforms.texel.value.set(1 / (w * pr), 1 / (h * pr)).multiplyScalar(pr);
      this.postMat.uniforms.strength.value = this.quality === 2 ? 1 : 0.75;
    }
  }

  /** Le soleil suit la caméra pour garder des ombres nettes là où l'on regarde. */
  followSun(x: number, z: number): void {
    const texel = 60 / this.sun.shadow.mapSize.x;
    const sx = Math.round(x / texel) * texel;
    const sz = Math.round(z / texel) * texel;
    this.sun.target.position.set(sx, 0, sz);
    this.sun.position.set(sx - 14, 34, sz + 18);
  }

  render(): void {
    if (this.target) {
      this.renderer.setRenderTarget(this.target);
      this.renderer.render(this.scene, this.camera);
      this.renderer.setRenderTarget(null);
      this.postMat.uniforms.tDiffuse.value = this.target.texture;
      this.renderer.render(this.postScene, this.postCam);
    } else {
      this.renderer.render(this.scene, this.camera);
    }
  }
}
