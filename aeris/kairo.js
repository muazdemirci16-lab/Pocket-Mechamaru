// Kairo, der Held von Aeris: komplett per Code gebaut, nach dem Turnaround-Video.
// Blickrichtung +z, seine rechte Seite ist -x, Füße bei y = 0, etwa 1,8 hoch.
import * as T from 'three';
import { mergeGeometries, mergeVertices } from 'three/addons/utils/BufferGeometryUtils.js';

export const C = { navy: 0x1d2450, navyD: 0x151a3c, black: 0x17161f, cream: 0xf0dcb8, gold: 0xe0ab4e, brown: 0x6b4430, brownD: 0x452b22, red: 0xc4241f, redD: 0x9a181c, skin: 0xffdcc4, cyan: 0x2cc4d8, white: 0xf6f9ff, silver: 0xdfe8f5 };

// Realistische Materialien: Stoffstruktur, Metall und Haut werden an der Farbe erkannt
const NOISE = 'float hs(vec3 p){return fract(sin(dot(p,vec3(12.99,78.23,37.72)))*43758.55);}float vn(vec3 p){vec3 i=floor(p),f=fract(p);f=f*f*(3.-2.*f);return mix(mix(mix(hs(i),hs(i+vec3(1,0,0)),f.x),mix(hs(i+vec3(0,1,0)),hs(i+vec3(1,1,0)),f.x),f.y),mix(mix(hs(i+vec3(0,0,1)),hs(i+vec3(1,0,1)),f.x),mix(hs(i+vec3(0,1,1)),hs(i+vec3(1,1,1)),f.x),f.y),f.z);}';
const lin = h => { const c = new T.Color(h); return `vec3(${c.r.toFixed(4)},${c.g.toFixed(4)},${c.b.toFixed(4)})` };
export const toon = (o = {}) => {
  const m = new T.MeshStandardMaterial({ roughness: .86, ...o }); if (!o.vertexColors) return m;
  m.onBeforeCompile = s => {
    s.vertexShader = 'varying vec3 vO;\n' + s.vertexShader.replace('#include <begin_vertex>', '#include <begin_vertex>\nvO=position;');
    s.fragmentShader = 'varying vec3 vO;\n' + NOISE + '\n' + s.fragmentShader.replace('#include <color_fragment>', `#include <color_fragment>
      vec3 fc=vColor.rgb;float gold=1.-smoothstep(.03,.07,distance(fc,${lin(C.gold)})),silb=1.-smoothstep(.02,.05,distance(fc,${lin(C.silver)})),haut=1.-smoothstep(.03,.09,distance(fc,${lin(C.skin)})),haar=smoothstep(.45,.6,fc.b)*(1.-silb)*(1.-haut),stoff=(1.-gold)*(1.-silb)*(1.-haut)*(1.-haar);
      float nah=1.-smoothstep(2.5,7.,length(vViewPosition)),gross=vn(vO*24.),fein=vn(vO*vec3(900.,420.,900.)),straehne=vn(vec3(vO.x*330.,vO.y*26.,vO.z*330.));
      diffuseColor.rgb*=mix(1.,.72+.5*gross,stoff)*mix(1.,.80+.36*fein,stoff*nah)*mix(1.,.62+.5*straehne,haar);diffuseColor.rgb=mix(diffuseColor.rgb,diffuseColor.rgb*vec3(.93,.80,.74),haut);`)
      .replace('#include <roughnessmap_fragment>', 'float roughnessFactor=mix(mix(mix(.88+.1*gross,.30+.2*gross,gold),.16,silb),.52,max(haut,haar));').replace('#include <metalnessmap_fragment>', 'float metalnessFactor=max(gold*.95,silb*.95);')
      .replace('#include <normal_fragment_maps>', `{float bh=stoff*(vn(vO*46.)*.0035+vn(vO*17.)*.006+fein*.0004*nah)+haar*straehne*.0015*nah;vec3 vp=-vViewPosition,a=dFdx(vp),b=dFdy(vp),r1=cross(b,normal),r2=cross(normal,a);float dd=dot(a,r1);normal=normalize(abs(dd)*normal-sign(dd)*(dFdx(bh)*r1+dFdy(bh)*r2));}`)
      .replace('#include <emissivemap_fragment>', 'totalEmissiveRadiance+=haut*diffuseColor.rgb*vec3(.16,.05,.035)+(1.-smoothstep(.03,.12,distance(fc,'+lin(C.cyan)+')))*(1.-haar)*vec3(.0,.35,.42);');
  }; return m;
};
export const outline = () => null;

const smooth = (a, b, x) => { x = Math.min(1, Math.max(0, (x - a) / (b - a))); return x * x * (3 - 2 * x) };
function geo(pos, idx) {
  const g = new T.BufferGeometry(); g.setAttribute('position', new T.Float32BufferAttribute(pos, 3)); g.setIndex(idx); g.computeVertexNormals(); return g;
}
// Körper aus elliptischen Ringen: [y, rx, rz, x, z]
function loft(rings, seg = 20) {
  const p = [], ix = [], n = rings.length;
  for (const [y, rx, rz = rx, x = 0, z = 0] of rings) for (let i = 0; i < seg; i++) { const a = i / seg * Math.PI * 2; p.push(x + Math.sin(a) * rx, y, z + Math.cos(a) * rz) }
  const up = rings[n - 1][0] > rings[0][0];
  const tri = (a, b, c) => up ? ix.push(a, b, c) : ix.push(a, c, b);
  for (let r = 0; r < n - 1; r++) for (let i = 0; i < seg; i++) { const j = (i + 1) % seg, a = r * seg + i, b = r * seg + j; tri(a, b, b + seg); tri(a, b + seg, a + seg) }
  for (const [r, f] of [[0, 1], [n - 1, 0]]) { const [y, , , x = 0, z = 0] = rings[r], c = p.length / 3; p.push(x, y, z); for (let i = 0; i < seg; i++) { const a = r * seg + i, b = r * seg + (i + 1) % seg; f ? tri(c, b, a) : tri(c, a, b) } }
  return geo(p, ix);
}
// Offene Schale (Jacke, Kragen): Winkelbereich a0..a1 ab Vorderseite, mit Dicke
function shell(rings, a0, a1, th = .012, seg = 28) {
  const p = [], ix = [], m = (seg + 1) * 2, n = rings.length;
  for (const [y, rx, rz = rx, x = 0, z = 0] of rings) {
    for (let i = 0; i <= seg; i++) { const a = a0 + (a1 - a0) * i / seg; p.push(x + Math.sin(a) * rx, y, z + Math.cos(a) * rz) }
    for (let i = seg; i >= 0; i--) { const a = a0 + (a1 - a0) * i / seg; p.push(x + Math.sin(a) * (rx - th), y, z + Math.cos(a) * (rz - th)) }
  }
  for (let r = 0; r < n - 1; r++) for (let i = 0; i < m; i++) { const j = (i + 1) % m, a = r * m + i, b = r * m + j; ix.push(a, b, b + m, a, b + m, a + m) }
  for (let i = 0; i < seg; i++) { const o = i, q = m - 1 - i, t = (n - 1) * m; ix.push(o, q, q - 1, o, q - 1, o + 1, t + o, t + q - 1, t + q, t + o, t + o + 1, t + q - 1) }
  return geo(p, ix);
}
const box = (w, h, d) => new T.BoxGeometry(w, h, d);
const ball = (r, x = 1, y = 1, z = 1) => new T.SphereGeometry(r, 14, 10).scale(x, y, z);
const ring = (r, t, s = 26) => new T.TorusGeometry(r, t, 8, s);

// Sammelt Teile und verschmilzt sie pro Gelenk zu einem Mesh plus Kontur
class Part {
  constructor() { this.g = [] }
  add(g, color, x = 0, y = 0, z = 0, rx = 0, ry = 0, rz = 0) {
    g = g.index ? g.clone() : mergeVertices(g); g.deleteAttribute('uv');
    g.applyMatrix4(new T.Matrix4().compose(new T.Vector3(x, y, z), new T.Quaternion().setFromEuler(new T.Euler(rx, ry, rz)), new T.Vector3(1, 1, 1)));
    if (!g.attributes.color) { const c = new T.Color(color), n = g.attributes.position.count, a = new Float32Array(n * 3); for (let i = 0; i < n; i++) c.toArray(a, i * 3); g.setAttribute('color', new T.BufferAttribute(a, 3)) }
    this.g.push(g); return this;
  }
  build(mat, line) {
    const g = mergeGeometries(this.g), o = new T.Group(), a = new T.Mesh(g, mat); a.castShadow = true; a.receiveShadow = true; o.add(a);
    if (line) { const h = mergeGeometries(this.g.map(q => { q = q.clone(); q.deleteAttribute('normal'); q.deleteAttribute('color'); q = mergeVertices(q, 1e-5); q.computeVertexNormals(); return q })); o.add(new T.Mesh(h, line)) }
    return o;
  }
}
/* ---------- Kopf ---------- */
const FACE = [[.012, .018, .016, 0, .062], [.022, .040, .040, 0, .046], [.045, .066, .068, 0, .028], [.08, .088, .094, 0, .010], [.12, .099, .108, 0, 0], [.165, .104, .112, 0, -.004], [.21, .100, .107, 0, -.006], [.25, .078, .085, 0, -.008], [.275, .035, .04, 0, -.008]];
function faceAt(y) { let i = 0; while (i < FACE.length - 2 && FACE[i + 1][0] < y) i++; const a = FACE[i], b = FACE[i + 1], k = (y - a[0]) / (b[0] - a[0]); return a.map((v, j) => v + (b[j] - v) * k) }
function faceDecal() {
  const W = 24, H = 18, p = [], uv = [], ix = [];
  for (let j = 0; j <= H; j++) { const y = .024 + j / H * .146, [, rx, rz, x, z] = faceAt(y); for (let i = 0; i <= W; i++) { const u = i / W, X = (u - .5) * .172, s = Math.min(.985, Math.abs(X) / rx) * Math.sign(X); p.push(X, y, z + Math.sqrt(1 - s * s) * rz + .0018); uv.push(u, j / H) } }
  for (let j = 0; j < H; j++) for (let i = 0; i < W; i++) { const a = j * (W + 1) + i; ix.push(a, a + 1, a + W + 2, a, a + W + 2, a + W + 1) }
  const g = geo(p, ix); g.setAttribute('uv', new T.Float32BufferAttribute(uv, 2)); return g;
}
function faceTexture(state) {
  const c = document.createElement('canvas'); c.width = 1024; c.height = 870; const g = c.getContext('2d'); g.lineCap = g.lineJoin = 'round';
  for (const s of [-1, 1]) {
    g.save(); g.translate(512 + s * 222, 345); g.scale(s * 1.22, 1.38); // +x zeigt zur Schläfe
    if (state === 'zu') { g.strokeStyle = '#1c2140'; g.lineWidth = 17; g.beginPath(); g.moveTo(-98, 30); g.quadraticCurveTo(0, 74, 112, 16); g.stroke() }
    else {
      const eye = new Path2D('M-100 28 Q-72 -58 14 -66 Q88 -62 118 -14 Q104 52 46 72 Q-46 82 -100 28Z');
      g.fillStyle = '#fff'; g.fill(eye); g.save(); g.clip(eye);
      const q = g.createLinearGradient(0, -70, 0, 80); q.addColorStop(0, '#0b5c86'); q.addColorStop(.45, '#16b7d6'); q.addColorStop(1, '#8ffaff');
      g.fillStyle = q; g.beginPath(); g.ellipse(4, 2, 62, 82, 0, 0, 7); g.fill(); g.lineWidth = 9; g.strokeStyle = '#0a466b'; g.stroke();
      g.fillStyle = state === 'aura' ? '#eaffff' : '#07324f'; g.beginPath(); g.ellipse(4, 0, 21, 34, 0, 0, 7); g.fill();
      g.fillStyle = '#0b204855'; g.fillRect(-120, -80, 260, 42); g.restore();
      g.fillStyle = '#fff'; g.beginPath(); g.ellipse(-20 * s, -26, 17, 21, 0, 0, 7); g.fill(); g.beginPath(); g.ellipse(26 * s, 36, 9, 11, 0, 0, 7); g.fill();
      g.strokeStyle = '#171a35'; g.lineWidth = 22; g.beginPath(); g.moveTo(-104, 20); g.quadraticCurveTo(-72, -62, 14, -70); g.quadraticCurveTo(88, -66, 128, -18); g.stroke(); g.lineWidth = 12; g.beginPath(); g.moveTo(112, -26); g.lineTo(150, -34); g.stroke();
      g.strokeStyle = '#7b5262'; g.lineWidth = 6; g.beginPath(); g.moveTo(-40, 76); g.quadraticCurveTo(28, 86, 78, 56); g.stroke();
    }
    g.strokeStyle = '#8fb9cf'; g.lineWidth = 17; g.beginPath(); g.moveTo(-84, -92); g.quadraticCurveTo(10, -128, 118, -104); g.stroke(); g.restore();
  }
  g.strokeStyle = '#c98674'; g.lineWidth = 7; g.beginPath(); g.moveTo(506, 520); g.lineTo(522, 532); g.stroke();
  g.strokeStyle = '#9c4f4d'; g.lineWidth = 9; g.beginPath(); g.moveTo(462, 652); g.quadraticCurveTo(512, 664, 566, 644); g.stroke();
  const t = new T.CanvasTexture(c); t.colorSpace = T.SRGBColorSpace; t.anisotropy = 4; return t;
}
// Eine Haarsträhne, die über den Kopf läuft. az: Richtung (0 = vorn), e0/e1: Höhe, flare: Abstehen
function lock(az, e0, e1, w, flare = .02, twist = 0, r0 = .112, tint = 0) {
  const N = 9, S = 6, p = [], col = [], ix = [], pt = t => { const a = az + twist * t * t, e = e0 + (e1 - e0) * t, r = r0 + .02 * Math.sin(t * Math.PI * .8) + flare * t * t; return new T.Vector3(Math.sin(a) * Math.cos(e) * r * .98, .165 + Math.sin(e) * r * 1.08, Math.cos(a) * Math.cos(e) * r * 1.04 - .006) };
  const w0 = new T.Color(C.white), w1 = new T.Color(C.cyan), c = new T.Color();
  for (let k = 0; k <= N; k++) {
    const t = k / N, q = pt(t), d = pt(Math.min(1, t + .02)).sub(pt(Math.max(0, t - .02))).normalize(), out = q.clone().sub(new T.Vector3(0, .15, 0)).normalize(), b = d.clone().cross(out).normalize(), n = b.clone().cross(d);
    const ww = w * (t < .3 ? .7 + t : 1) * Math.pow(1 - t, .62) + .0004;
    for (let i = 0; i < S; i++) { const a = i / S * Math.PI * 2; p.push(...q.clone().addScaledVector(b, Math.cos(a) * ww).addScaledVector(n, Math.sin(a) * ww * .42).toArray()); c.copy(w0).lerp(w1, 1 - smooth(.125 + tint, .205 + tint, q.y)); col.push(c.r, c.g, c.b) }
  }
  for (let k = 0; k < N; k++) for (let i = 0; i < S; i++) { const j = (i + 1) % S, a = k * S + i, b = k * S + j; ix.push(a, b, b + S, a, b + S, a + S) }
  const g = geo(p, ix), pos = g.attributes.position, nor = g.attributes.normal; // Normalen nach außen sichern
  let s = 0; for (let i = 0; i < S; i++) { const v = new T.Vector3().fromBufferAttribute(pos, 3 * S + i).sub(pt(3 / N)); s += v.dot(new T.Vector3().fromBufferAttribute(nor, 3 * S + i)) }
  if (s < 0) { const a = g.index.array; for (let i = 0; i < a.length; i += 3) [a[i], a[i + 1]] = [a[i + 1], a[i]]; g.computeVertexNormals() }
  g.setAttribute('color', new T.Float32BufferAttribute(col, 3)); return g;
}
function hair(P) {
  const cap = loft([[.115, .104, .098, 0, -.022], [.16, .114, .118, 0, -.012], [.205, .113, .118, 0, -.010], [.25, .092, .098, 0, -.01], [.283, .05, .055, 0, -.01], [.292, .012, .012, 0, -.01]]);
  const c = [], a = new T.Color(C.white), b = new T.Color(C.cyan), q = new T.Color(), pos = cap.attributes.position; for (let i = 0; i < pos.count; i++) { if (pos.getZ(i) > .02 && pos.getY(i) < .21) pos.setZ(i, .02); q.copy(a).lerp(b, 1 - smooth(.12, .19, pos.getY(i))); c.push(q.r, q.g, q.b) }
  cap.setAttribute('color', new T.Float32BufferAttribute(c, 3)); cap.computeVertexNormals(); P.add(cap);
  const L = (...a) => P.add(lock(...a));
  // Pony
  for (const [az, e, w, tw] of [[-.86, -.36, .030, .1], [-.60, -.12, .031, .16], [-.36, -.02, .029, .2], [-.13, -.2, .026, .16], [.10, .06, .028, -.12], [.34, -.05, .030, -.16], [.60, -.16, .031, -.12], [.86, -.38, .030, -.08]]) L(az * .8, 1.25, e - .1, w, .026, tw * 1.5, .117, .035);
  for (const [az, e] of [[-.46, .2], [-.02, .22], [.46, .18]]) L(az, 1.35, e, .036, .034, .35, .123, .02);
  // Schläfen und Seiten
  for (const s of [-1, 1]) { L(s * 1.12, 1.1, -.62, .028, .014, 0, .114); L(s * 1.35, 1.1, -.42, .032, .032, s * .1, .114); L(s * 1.65, 1.1, -.36, .034, .046, s * .12, .114); L(s * 1.95, 1.1, -.5, .034, .04, s * .1, .112); L(s * 1.5, 1.3, .1, .038, .05, s * .2, .12); L(s * 1.0, 1.35, .24, .036, .045, s * .2, .122) }
  // Hinterkopf in drei Lagen
  for (let i = 0; i < 7; i++) L(Math.PI + (i - 3) * .33, .9, -.78 + Math.abs(i - 3) * .05, .032, .022 + (i % 2) * .014, (i - 3) * .06, .112);
  for (let i = 0; i < 6; i++) L(Math.PI + (i - 2.5) * .42, 1.1, -.28, .036, .042, (i - 2.5) * .08, .116);
  for (let i = 0; i < 6; i++) L(Math.PI + (i - 2.5) * .5, 1.35, .2, .040, .052, (i % 2 ? .3 : -.3), .12);
  // Oben, wuschelig
  for (let i = 0; i < 9; i++) L(i / 9 * 6.28 + .3, 1.5, .5 + (i % 3) * .22, .040, .034 + (i % 3) * .012, i % 2 ? .7 : -.6, .123);
  L(.5, 1.2, 1.5, .02, .075, 1.2, .125); L(-2, 1.2, 1.42, .018, .06, -1, .125);
}
/* ---------- Schwert ---------- */
export function sword() {
  const P = new Part(), blade = new T.CylinderGeometry(.026, .032, .74, 4).rotateY(Math.PI / 4).scale(1, 1, .28);
  P.add(blade, C.silver, 0, 0, .50, Math.PI / 2).add(new T.ConeGeometry(.026, .12, 4).rotateY(Math.PI / 4).scale(1, 1, .28), C.silver, 0, 0, .93, Math.PI / 2);
  P.add(new T.CylinderGeometry(.013, .013, .2, 10), C.brownD, 0, 0, -.01, Math.PI / 2).add(ball(.021), C.gold, 0, 0, -.12);
  for (const s of [-1, 1]) P.add(new T.ConeGeometry(.02, .12, 6), C.gold, s * .06, 0, .125, 0, 0, -s * 1.9);
  P.add(box(.07, .032, .05), C.gold, 0, 0, .11);
  const o = P.build(toon({ vertexColors: true }), outline(.0035));
  const gem = new T.Mesh(new T.OctahedronGeometry(.024), new T.MeshBasicMaterial({ color: new T.Color(.6, 3.2, 4) })); gem.position.set(0, 0, .13); gem.scale.z = 1.4; o.add(gem);
  const core = new T.Mesh(box(.007, .0185, .62), new T.MeshBasicMaterial({ color: new T.Color(.25, 1.5, 1.9) })); core.position.z = .47; o.add(core); return o;
}
/* ---------- Ganze Figur ---------- */
export function createKairo() {
  const mat = toon({ vertexColors: true }), line = outline(), J = {}, root = new T.Group();
  const joint = (name, parent, x, y, z, fill) => { const g = new T.Group(); g.position.set(x, y, z); parent.add(g); J[name] = g; if (fill) { const p = new Part(); fill(p); g.add(p.build(mat, line)) } return g };
  const hips = joint('hips', root, 0, .98, 0, P => {
    P.add(loft([[-.10, .10, .085], [-.05, .134, .098], [.02, .131, .097], [.10, .114, .086]]), C.navy);
    P.add(loft([[.052, .131, .102], [.056, .137, .107], [.092, .131, .103], [.096, .125, .098]]), C.brown);
    P.add(box(.062, .052, .014), C.gold, 0, .074, .107).add(box(.036, .027, .016), C.brownD, 0, .074, .108).add(box(.01, .03, .018), C.gold, .004, .074, .109).add(box(.05, .044, .012), C.gold, 0, .074, -.106);
    P.add(loft([[-.016, .139, .108], [.016, .139, .108]], 26), C.brown, -.004, .018, 0, 0, 0, .30);
    for (const s of [-1, 1]) P.add(box(.052, .092, .086), C.brown, s * .152, -.008, -.018, 0, 0, s * .1).add(box(.06, .04, .094), C.brownD, s * .155, .026, -.018, 0, 0, s * .1).add(ball(.008), C.gold, s * .187, .002, -.018);
    P.add(box(.07, .085, .045), C.brown, .07, -.005, -.112).add(box(.076, .035, .05), C.brownD, .07, .026, -.113);
    P.add(ring(.017, .0045), C.gold, -.088, .012, .118);
  });
  const charm = joint('charm', hips, -.088, -.004, .122, P => {
    P.add(box(.008, .035, .008), C.gold, 0, -.014).add(ring(.036, .0078), C.gold, 0, -.066).add(new T.OctahedronGeometry(.021).scale(.85, 1.15, .6), C.cyan, 0, -.066).add(ball(.011), C.gold, 0, -.11);
    for (const s of [-1, 0, 1]) P.add(new T.ConeGeometry(.011, .1, 5), C.red, s * .012, -.158, 0, Math.PI, 0, s * -.2);
  });
  const spine = joint('spine', hips, 0, .08, 0, P => {
    P.add(loft([[-.02, .112, .084], [.07, .104, .078], [.17, .122, .09], [.27, .142, .096, 0, .002], [.335, .128, .08], [.375, .07, .058], [.42, .046, .046]]), C.black);
    P.add(loft([[.36, .044, .044], [.46, .041, .042, 0, .004]]), C.skin);
    const jk = [[.125, .150, .118], [.20, .153, .120], [.28, .163, .118], [.335, .150, .102], [.378, .088, .076]], a = .50, z = Math.PI * 2 - a, up = (r, d) => r.map(q => [q[0], q[1] + d, q[2] + d]);
    P.add(shell(jk, a, z, .014, 40), C.navy);
    P.add(shell([[.108, .154, .122], [.140, .156, .124]], a - .02, z + .02, .02, 40), C.cream).add(shell([[.143, .1555, .1235], [.150, .1555, .1235]], a, z, .016, 40), C.gold);
    for (const [p, q] of [[a - .03, a + .20], [z - .20, z + .03]]) P.add(shell(up(jk, .005), p, q, .02, 6), C.cream);
    for (const [p, q] of [[a + .21, a + .25], [z - .25, z - .21]]) P.add(shell(up(jk, .005), p, q, .018, 3), C.gold);
    // Revers, Klammern, Reißverschluss
    for (const s of [-1, 1]) P.add(new T.ConeGeometry(.045, .10, 3).scale(1, 1, .22), C.navyD, s * .082, .292, .112, -.12, s * .5, Math.PI + s * .28).add(new T.OctahedronGeometry(.011).scale(1, 1.3, .4), C.gold, s * .084, .30, .126, 0, s * .5);
    for (const y of [.185, .235]) P.add(box(.046, .017, .012), C.gold, -.060, y, .119, 0, -.42).add(ball(.009), C.gold, -.082, y, .114);
    P.add(box(.012, .034, .008), C.gold, 0, .285, .098);
    for (const s of [-1, 1]) P.add(box(.004, .07, .004), C.gold, s * .035, .03, .083, 0, 0, s * .5);
    // Rücken-Emblem
    P.add(new T.OctahedronGeometry(.034).scale(.8, 1.25, .25), C.silver, 0, .262, -.120).add(box(.005, .09, .005), C.gold, 0, .19, -.122);
    for (const s of [-1, 1]) P.add(box(.09, .005, .005), C.gold, s * .062, .30, -.114, 0, s * .28, s * .42).add(box(.07, .005, .005), C.gold, s * .046, .222, -.119, 0, s * .2, -s * .5);
    // Kragen und Schal
    P.add(shell([[.355, .090, .082, 0, -.006], [.41, .078, .078, 0, -.012], [.462, .092, .09, 0, -.018]], .75, Math.PI * 2 - .75, .009), C.navy).add(shell([[.457, .092, .09, 0, -.018], [.466, .094, .092, 0, -.018]], .75, Math.PI * 2 - .75, .012), C.gold);
    P.add(ring(.082, .026).scale(1.08, 1, .92).rotateX(Math.PI / 2), C.red, 0, .374, .006, .16).add(ring(.074, .022).rotateX(Math.PI / 2), C.red, 0, .400, .002, .05, 0, .09).add(ring(.088, .017).rotateX(Math.PI / 2), C.redD, 0, .352, .012, .3, 0, -.1);
    P.add(new T.ConeGeometry(.066, .085, 12).scale(1, 1, .42), C.red, 0, .325, .098, Math.PI - .12);
    P.add(ball(.017, 1, 1, .5), C.gold, .088, .372, .072, 0, .7);
  });
  joint('head', spine, 0, .425, .004, P => {
    P.add(loft(FACE, 28), C.skin);
    for (const s of [-1, 1]) P.add(ball(.024, .4, 1, .7), C.skin, s * .101, .098, -.008, 0, s * .3);
    hair(P);
  });
  const faces = { auf: faceTexture('auf'), zu: faceTexture('zu'), aura: faceTexture('aura') };
  const face = new T.Mesh(faceDecal(), new T.MeshStandardMaterial({ map: faces.auf, roughness: .55, transparent: true, polygonOffset: true, polygonOffsetFactor: -1 })); J.head.add(face);

  for (const [k, s] of [['R', -1], ['L', 1]]) {
    const up = joint('arm' + k, spine, s * .158, .325, 0, P => {
      P.add(loft([[.026, .018, .022], [.014, .042, .048], [-.03, .058, .061], [-.12, .056, .058], [-.205, .054, .055]]), C.navy);
      P.add(loft([[-.196, .056, .057], [-.200, .064, .065], [-.238, .061, .062], [-.243, .05, .051]]), C.cream).add(loft([[-.180, .0565, .0575], [-.187, .0565, .0575]]), C.gold);
      P.add(box(.012, .062, .054), C.gold, s * .057, -.045, 0, 0, 0, s * .06).add(new T.OctahedronGeometry(.021).scale(.45, 1.1, 1), C.cyan, s * .063, -.045).add(box(.01, .014, .062), C.brown, s * .061, -.218);
    });
    const fo = joint('fore' + k, up, 0, -.245, 0, P => {
      P.add(loft([[.03, .041], [0, .042], [-.07, .040], [-.17, .029], [-.2, .028]]), C.skin);
      P.add(loft([[-.145, .032], [-.15, .035], [-.2, .033], [-.21, .03]]), C.black).add(loft([[-.166, .0365], [-.181, .0365]]), C.brown).add(box(.014, .018, .01), C.gold, 0, -.173, .036);
    });
    const hand = joint('hand' + k, fo, 0, -.205, 0, P => {
      P.add(loft([[.012, .024, .028], [-.02, .022, .037], [-.055, .021, .038], [-.066, .015, .032]]), C.black);
      for (let i = 0; i < 4; i++) { const z = .027 - i * .018; P.add(new T.CapsuleGeometry(.0088, .02, 3, 7), i % 2 ? C.skin : C.skin, -s * .006, -.077, z, 0, 0, -s * .35).add(new T.CapsuleGeometry(.0084, .018, 3, 7), C.skin, -s * .024, -.089, z, 0, 0, -s * 1.5) }
      P.add(new T.CapsuleGeometry(.0095, .03, 3, 7), C.skin, -s * .016, -.045, .043, -.55, 0, -s * .4);
    });
    if (k === 'R') { const w = sword(); w.position.set(.02, -.068, 0); hand.add(w); J.sword = w }

    const th = joint('leg' + k, hips, s * .072, -.045, 0, P => {
      P.add(loft([[.05, .066, .08], [0, .079, .091], [-.10, .080, .087], [-.25, .069, .073], [-.39, .058, .062], [-.455, .055, .059]]), C.navy);
      P.add(box(.005, .15, .005), C.gold, s * .076, -.11, .03, 0, 0, s * .06).add(box(.005, .09, .005), C.gold, s * .062, -.2, .052, .5, 0, s * .1);
      if (k === 'R') P.add(loft([[-.205, .0755, .081], [-.209, .080, .086], [-.243, .077, .083], [-.247, .072, .078]]), C.brown).add(box(.032, .034, .012), C.gold, 0, -.226, .083);
      P.add(box(.05, .005, .005), C.gold, s * .02, -.36, .061, 0, 0, s * .5);
    });
    const sh = joint('shin' + k, th, 0, -.44, 0, P => {
      P.add(loft([[.03, .052, .055], [-.02, .058, .064, 0, .003], [-.10, .063, .068, 0, -.006], [-.18, .064, .068, 0, -.006], [-.225, .070, .073], [-.26, .062, .064]]), C.navy);
      P.add(box(.05, .005, .005), C.gold, -s * .012, -.03, .066, 0, 0, -s * .45);
      P.add(loft([[-.22, .064, .067], [-.224, .076, .079], [-.268, .073, .076], [-.274, .062, .065]]), C.cream);
      P.add(loft([[-.255, .062, .065], [-.33, .052, .058], [-.40, .049, .058, 0, .004], [-.44, .050, .062, 0, .008]]), C.brown);
      P.add(loft([[-.318, .0555, .0615], [-.338, .0535, .0605]]), C.brownD).add(box(.012, .024, .018), C.gold, s * .054, -.328, 0);
      P.add(box(.034, .15, .012), C.brownD, 0, -.352, .056, .02); for (let i = 0; i < 5; i++) for (const q of [-1, 1]) P.add(box(.044, .0052, .006), C.cream, 0, -.292 - i * .028, .065, 0, 0, q * .32);
    });
    joint('foot' + k, sh, 0, -.435, 0, P => {
      const f = loft([[-.075, .02, .03], [-.066, .045, .035], [-.02, .050, .042, 0, .006], [.05, .055, .040, 0, .002], [.11, .050, .032, 0, -.004], [.142, .026, .019, 0, -.008]]).rotateX(Math.PI / 2);
      P.add(f, C.brown, 0, -.022, .02).add(loft([[-.09, .02], [-.082, .046], [.05, .058], [.12, .052], [.156, .022]].map(q => [q[0], q[1], .013])).rotateX(Math.PI / 2), C.brownD, 0, -.064 + .013, .02);
      P.add(loft([[.075, .0545, .0395], [.09, .054, .0385]]).rotateX(Math.PI / 2), C.gold, 0, -.023, .02); for (let i = 0; i < 2; i++) P.add(box(.046, .005, .006), C.cream, 0, .017 - i * .006, .065 + i * .024, -.3);
    });
  }
  const back = sword(), Z = new T.Vector3(.5, -.86, 0).normalize(), Y = new T.Vector3(0, 0, 1);
  back.quaternion.setFromRotationMatrix(new T.Matrix4().makeBasis(Y.clone().cross(Z), Y, Z)); back.position.set(-.19, .43, -.165); spine.add(back); J.back = back;
  return { root, J, face, faces, setFace(n) { face.material.map = faces[n] } };
}
/* ---------- Schalbänder mit echter Physik ---------- */
export class Ribbon {
  constructor(anchor, local, side) {
    this.anchor = anchor; this.local = local; this.side = side; this.N = 11; this.len = .058; this.p = Array.from({ length: this.N }, () => new T.Vector3()); this.o = this.p.map(q => q.clone()); this.ready = false;
    const c = document.createElement('canvas'); c.width = 128; c.height = 640; const g = c.getContext('2d'); g.fillStyle = '#c4241f'; g.beginPath(); g.moveTo(0, 0); g.lineTo(128, 0); g.lineTo(128, 640); g.lineTo(64, 545); g.lineTo(0, 640); g.fill();
    g.fillStyle = '#a51b20'; g.fillRect(0, 0, 14, 640); g.strokeStyle = '#ffd9a8'; g.lineWidth = 8; for (const [y, r] of [[455, 44], [455, 20]]) { g.beginPath(); g.moveTo(64, y - r * 1.5); g.lineTo(64 + r, y); g.lineTo(64, y + r * 1.5); g.lineTo(64 - r, y); g.closePath(); g.stroke() } g.beginPath(); g.moveTo(16, 585); g.lineTo(64, 515); g.lineTo(112, 585); g.stroke();
    const t = new T.CanvasTexture(c); t.colorSpace = T.SRGBColorSpace; t.flipY = false;
    const uv = [], ix = []; for (let i = 0; i < this.N; i++) { uv.push(0, i / (this.N - 1), 1, i / (this.N - 1)); if (i) { const a = i * 2; ix.push(a - 2, a, a - 1, a - 1, a, a + 1) } }
    const b = new T.BufferGeometry(); b.setAttribute('position', new T.BufferAttribute(new Float32Array(this.N * 6), 3)); b.setAttribute('uv', new T.Float32BufferAttribute(uv, 2)); b.setIndex(ix);
    this.mesh = new T.Mesh(b, toon({ map: t, alphaTest: .5, side: T.DoubleSide })); this.mesh.frustumCulled = false; this.mesh.castShadow = true;
  }
  update(dt, time, root) {
    const a = this.anchor.localToWorld(this.local.clone()), q = root.getWorldQuaternion(new T.Quaternion()), back = new T.Vector3(0, 0, -1).applyQuaternion(q), right = new T.Vector3(1, 0, 0).applyQuaternion(q), v = new T.Vector3();
    if (!this.ready || this.p[0].distanceTo(a) > 2) { this.p.forEach((p, i) => { p.copy(a).addScaledVector(back, i * .012); p.y -= i * this.len; this.o[i].copy(p) }); this.ready = true }
    const s = dt * dt;
    for (let i = 1; i < this.N; i++) { const p = this.p[i]; v.copy(p).sub(this.o[i]).multiplyScalar(.93); this.o[i].copy(p); p.add(v); p.y -= 7 * s; const w = 1.3 + Math.sin(time * 2.6 + i * .7 + this.side) * 1.2; p.addScaledVector(back, w * s).addScaledVector(right, (this.side * .9 + Math.sin(time * 1.9 + i * .5) * .8) * s) }
    this.p[0].copy(a);
    for (let k = 0; k < 6; k++) for (let i = 1; i < this.N; i++) {
      const A = this.p[i - 1], B = this.p[i]; v.copy(B).sub(A); const l = v.length() || 1, d = (l - this.len) / l; if (i === 1) B.addScaledVector(v, -d); else { A.addScaledVector(v, d * .5); B.addScaledVector(v, -d * .5) } this.p[0].copy(a);
      const r = root.position, dx = B.x - r.x, dz = B.z - r.z, b = dx * back.x + dz * back.z; if (b < .2 && B.y < a.y - .03) { B.x += back.x * (.2 - b); B.z += back.z * (.2 - b) }
      if (B.y < r.y + .04) B.y = r.y + .04;
    }
    const pos = this.mesh.geometry.attributes.position; for (let i = 0; i < this.N; i++) { const w = .026 + i / this.N * .042, p = this.p[i]; pos.setXYZ(i * 2, p.x - right.x * w, p.y, p.z - right.z * w); pos.setXYZ(i * 2 + 1, p.x + right.x * w, p.y, p.z + right.z * w) }
    pos.needsUpdate = true; this.mesh.geometry.computeVertexNormals();
  }
}
