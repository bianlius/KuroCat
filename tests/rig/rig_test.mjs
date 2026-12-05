// Checks the web renderers' part-space mapping (KuroRenderer.mapPointToCanvas) against tests/rig/golden.tsv.
// Usage: node tests/rig/rig_test.mjs [extra renderer dirs...]
//   always checks homepage/pet; pass e.g. ../KuroCat-Workshop to also check the workshop copy.
import fs from 'node:fs';
import path from 'node:path';
import vm from 'node:vm';
import { fileURLToPath } from 'node:url';

const here = path.dirname(fileURLToPath(import.meta.url));
const root = path.resolve(here, '../..');
const golden = fs.readFileSync(path.join(here, 'golden.tsv'), 'utf8').trim().split('\n');

function loadRenderer(dir) {
  // Just enough browser for the IIFEs to define window.KuroSpec / window.KuroRenderer.
  const noop = () => {};
  const fakeCtx = new Proxy({}, { get: () => noop });
  const document = {
    createElement: () => ({ getContext: () => fakeCtx, style: {}, addEventListener: noop }),
    getElementById: () => null, querySelector: () => null, querySelectorAll: () => [],
    addEventListener: noop, documentElement: { style: {} }, body: { appendChild: noop }
  };
  const window = { document, addEventListener: noop, removeEventListener: noop, devicePixelRatio: 1,
    requestAnimationFrame: noop, setTimeout, clearTimeout, console };
  window.window = window;
  window.Image = class { set src(_v) {} addEventListener() {} };
  window.Path2D = class { constructor() { return new Proxy({}, { get: () => noop }); } };
  const ctx = vm.createContext(window);
  for (const file of ['spec.js', 'renderer.js']) {
    // Expose the private contour helper only in this test VM, like the Swift harness.
    const source = fs.readFileSync(path.join(dir, file), 'utf8')
      .replace('global.KuroRenderer = {', 'global.KuroRenderer = { roundNeckHandle, roundNeckJawPoint, tailProfileScale, rigidArmMarkPoint, lanceEarUV, lanceTailPoint, tuckLanceTailPoint, fitLanceEarTip, jawSide,');
    vm.runInContext(source, ctx, { filename: path.join(dir, file) });
  }
  if (!window.KuroRenderer || !window.KuroRenderer.mapPointToCanvas) throw new Error(`${dir}: no KuroRenderer.mapPointToCanvas`);
  return window.KuroRenderer;
}

function check(dir) {
  const R = loadRenderer(dir);
  const tol = 1e-6;
  let bad = 0;
  for (const line of golden) {
    const [kind, ...rest] = line.split('\t');
    const v = rest.map(Number);
    const [ex, ey] = v.slice(-2);
    let got;
    if (kind === 'lanceEar') {
      got=R.lanceEarUV(v[0],v[1]);
    } else if (kind === 'lanceTail') {
      got=R.lanceTailPoint({x:v[0],y:v[1]},v[2],v[3],v[4],v[5]);
    } else if (kind === 'sleepTail') {
      got = R.tuckLanceTailPoint({ x: v[0], y: v[1] }, { x: v[2], y: v[3] }, { x: v[4], y: v[5] }, v[6]);
    } else if (kind === 'earFit') {
      got=R.fitLanceEarTip({x:v[0],y:v[1]},{x:v[2],y:v[3]},{x:v[4],y:v[5]},v[6],v[7],v[8]);
    } else if (kind === 'rigidMark') {
      got = R.rigidArmMarkPoint({x:v[0],y:v[1]},{x:v[2],y:v[3]},{x:v[4],y:v[5]},{x:v[6],y:v[7]});
    } else if (kind === 'taper') {
      const gain = R.tailProfileScale(v[0], v[1]); got = {x: gain, y: 5.5 * gain};
    } else if (kind === 'faceJaw') {
      got = R.jawSide(true, v[0], v[1])[v[2]];
    } else if (kind === 'head') {
      const [x, y, skull, dome, headScale, headYaw, headPitch, headTilt, hx, hy] = v;
      const skin = { headSurface: dome ? 'dome' : 'plane', shape: { headScale, bodyWidth: 1 } };
      const state = { headYaw, headPitch, headTilt, bodySquash: 1, bodyTilt: 0, lieIntensity: 0 };
      got = R.mapPointToCanvas({ x, y }, skull ? 'skull' : 'head', skin, 184, 226, { x: hx, y: hy }, state);
    } else if (kind === 'jaw') {
      got = R.roundNeckJawPoint({ x: v[0], y: v[1] }, { x: v[2], y: v[3] }, v[4]);
    } else if (kind === 'neck') {
      got = R.roundNeckHandle({ x: v[0], y: v[1] }, { x: v[2], y: v[3] }, { x: v[4], y: v[5] }, v[6]);
      if (v[6] === .65) {
        const cross = (v[0] - v[2]) * (got.y - v[1]) - (v[1] - v[3]) * (got.x - v[0]);
        if (Math.abs(cross) > 1e-8) throw new Error('Neck join has a corner');
      }
    } else {
      const [x, y, bodyWidth, bodySquash, lieIntensity, bodyTilt, sx, sy] = v;
      const skin = { headSurface: 'dome', shape: { headScale: 1, bodyWidth } };
      const state = { headYaw: 0, headPitch: 0, headTilt: 0, bodySquash, lieIntensity, bodyTilt };
      got = R.mapPointToCanvas({ x, y }, 'body', skin, sx, sy, { x: 184, y: 126 }, state);
    }
    if (!(Math.abs(got.x - ex) <= tol && Math.abs(got.y - ey) <= tol)) {
      if (++bad <= 10) console.error(`MISMATCH ${dir}: ${line} -> got (${got.x}, ${got.y})`);
    }
  }
  const label = path.relative(root, dir) || dir;
  if (bad) { console.error(`JS rig (${label}): ${bad} of ${golden.length} cases differ`); return false; }
  console.log(`JS rig (${label}): ${golden.length} cases match`);
  return true;
}

const dirs = [path.join(root, 'homepage/pet'), ...process.argv.slice(2).map((d) => path.resolve(d))];
const ok = dirs.map(check).every(Boolean);
process.exit(ok ? 0 : 1);
