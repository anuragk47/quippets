// Web performance benchmark for Quippets (run on CI with Playwright).
// Phone-sized viewport, CPU slowed 4x, against a URL (default: the live site).
// Measures start-up, frame times while idle / booping / scrolling / waking
// everyone, and long main-thread tasks. Writes results/<label>.json + shots.
import { chromium } from 'playwright';
import fs from 'node:fs';

const url = process.argv[2] || 'https://anuragk47.github.io/quippets/';
const label = process.argv[3] || 'run';
const runs = Number(process.argv[4] || 3);
const dsf = Number(process.argv[5] || 3); // phones are ~3x
const sound = (process.argv[6] || 'on') === 'on';
fs.mkdirSync('results', { recursive: true });

const stateFor = () => JSON.stringify(JSON.stringify({
  adopted: ['cat', 'fish', 'snowman'], nicknames: {}, boops: {}, boopsToday: {}, boopsDay: '',
  says: {}, lastPet: 'cat', sound, haptics: false, pickedPets: true, sawGetApp: true,
}));

function stats(deltas) {
  const d = deltas.filter((x) => x > 0).sort((a, b) => a - b);
  if (!d.length) return null;
  const q = (p) => d[Math.min(d.length - 1, Math.floor(p * d.length))];
  const mean = d.reduce((a, b) => a + b, 0) / d.length;
  const janky = d.filter((x) => x > 25).length; // missed at least one 60Hz frame
  return { frames: d.length, fps: +(1000 / mean).toFixed(1), p50: +q(.5).toFixed(1), p95: +q(.95).toFixed(1), p99: +q(.99).toFixed(1), jankPct: +(100 * janky / d.length).toFixed(1) };
}

async function once(browser, i) {
  const ctx = await browser.newContext({ viewport: { width: 390, height: 844 }, deviceScaleFactor: dsf, isMobile: true, hasTouch: false });
  await ctx.addInitScript((s) => {
    if (!sessionStorage.getItem('seeded')) { localStorage.setItem('flutter.quippets.v1', s); sessionStorage.setItem('seeded', '1'); }
    window.__longTasks = [];
    try { new PerformanceObserver((l) => { for (const e of l.getEntries()) window.__longTasks.push(e.duration); }).observe({ entryTypes: ['longtask'] }); } catch (_) {}
    window.__frames = null;
    window.__startFrames = () => { window.__frames = []; let last = performance.now(); const f = (t) => { if (!window.__frames) return; window.__frames.push(t - last); last = t; requestAnimationFrame(f); }; requestAnimationFrame(f); };
    window.__stopFrames = () => { const f = window.__frames; window.__frames = null; return f; };
    // When the pixel loader goes away, the first real screen has drawn.
    const t0 = performance.now();
    // The app calls window.ppReady() once its first real screen has drawn.
    let hooked = false;
    const hook = () => {
      if (hooked || typeof window.ppReady !== 'function') return;
      hooked = true;
      const orig = window.ppReady;
      window.ppReady = function () { if (!window.__ready) window.__ready = performance.now() - t0; return orig.apply(this, arguments); };
    };
    new MutationObserver(hook).observe(document.documentElement, { childList: true, subtree: true });
    document.addEventListener('DOMContentLoaded', hook);
  }, stateFor());
  const page = await ctx.newPage();
  const consoleLines = [];
  page.on('console', (m) => consoleLines.push(`[${m.type()}] ${m.text()}`));
  page.on('pageerror', (e) => consoleLines.push(`[pageerror] ${e.message}`));
  const cdp = await ctx.newCDPSession(page);
  await cdp.send('Emulation.setCPUThrottlingRate', { rate: 4 });

  const nav0 = Date.now();
  await page.goto(url + (url.includes('?') ? '&' : '?') + 'time=day', { waitUntil: 'load' });
  try {
    await page.waitForFunction(() => {
      const l = document.getElementById('pp-loader');
      if (!window.__ready && (!l || l.classList.contains('gone'))) window.__ready = performance.now();
      return window.__ready;
    }, null, { timeout: 90000, polling: 100 });
  } catch (e) {
    await page.screenshot({ path: `results/${label}-timeout.png` });
    fs.writeFileSync(`results/${label}-console.txt`, consoleLines.join('\n'));
    throw e;
  }
  const ready = await page.evaluate(() => window.__ready);
  const loadMs = Date.now() - nav0;
  await page.waitForTimeout(2500);
  if (i === 0) await page.screenshot({ path: `results/${label}-pet.png` });

  const W = 390, H = 844;
  async function measure(name, action, ms = 5000) {
    await page.evaluate(() => { window.__longTasks = []; window.__startFrames(); });
    await action(ms);
    const deltas = await page.evaluate(() => window.__stopFrames());
    const lt = await page.evaluate(() => window.__longTasks);
    return [name, { ...stats(deltas.slice(2)), longTasks: lt.length, longTaskMs: Math.round(lt.reduce((a, b) => a + b, 0)) }];
  }
  const out = {};
  let r;
  r = await measure('idle', async (ms) => page.waitForTimeout(ms)); out[r[0]] = r[1];
  if (i === 0) await cdp.send('Profiler.enable'), await cdp.send('Profiler.setSamplingInterval', { interval: 500 }), await cdp.send('Profiler.start');
  r = await measure('booping', async (ms) => {
    const end = Date.now() + ms;
    let shot = i === 0;
    while (Date.now() < end) {
      await page.mouse.click(W / 2, H * .45);
      if (shot && Date.now() > end - ms + 1500) { shot = false; await page.screenshot({ path: `results/${label}-boop.png` }); }
      await page.waitForTimeout(220);
    }
  }); out[r[0]] = r[1];
  if (i === 0) {
    // Where the time went while booping: self time by script and the top
    // functions (Dart names are minified, but CanvasKit's are not).
    const { profile } = await cdp.send('Profiler.stop');
    const self = new Map();
    const dt = profile.timeDeltas;
    const byId = new Map(profile.nodes.map((n) => [n.id, n]));
    const counts = new Map();
    for (const sid of profile.samples) counts.set(sid, (counts.get(sid) || 0) + 1);
    const byUrl = {}, byFn = {};
    let total = 0;
    for (const [id, c] of counts) {
      const n = byId.get(id); const cf = n.callFrame;
      const url = (cf.url || '').split('/').pop() || cf.functionName || '(native)';
      byUrl[url] = (byUrl[url] || 0) + c; total += c;
      const fn = `${cf.functionName || '(anon)'} @ ${url}`;
      byFn[fn] = (byFn[fn] || 0) + c;
    }
    const pct = (o) => Object.fromEntries(Object.entries(o).sort((a, b) => b[1] - a[1]).slice(0, 25).map(([k, v]) => [k, +(100 * v / total).toFixed(1)]));
    fs.writeFileSync(`results/${label}-profile.json`, JSON.stringify({ byScript: pct(byUrl), topFunctions: pct(byFn) }, null, 1));
  }
  // All pets (4th of 5 nav slots).
  await page.mouse.click(W * .7, H - 40);
  await page.waitForTimeout(2000);
  if (i === 0) await page.screenshot({ path: `results/${label}-all.png` });
  r = await measure('scrollAll', async (ms) => {
    const end = Date.now() + ms; let dir = 1;
    await page.mouse.move(W / 2, H * .6);
    while (Date.now() < end) { await page.mouse.wheel(0, 120 * dir); await page.waitForTimeout(60); if (Math.random() < .08) dir = -dir; }
  }); out[r[0]] = r[1];
  await page.mouse.wheel(0, -5000); await page.waitForTimeout(800);
  r = await measure('wakeEveryone', async (ms) => {
    await page.mouse.click(W - 75, 105);
    await page.waitForTimeout(ms);
  }); out[r[0]] = r[1];
  if (i === 0) await page.screenshot({ path: `results/${label}-wake.png` });
  // Switching between tabs: pet, pet, settings, all pets, pet...
  const slot = (n) => W / 2 + (n - 2) * 64;
  await page.mouse.click(slot(0), H - 55);
  await page.waitForTimeout(1200);
  r = await measure('tabs', async () => {
    for (const n of [1, 2, 4, 3, 0, 4, 0, 2]) { await page.mouse.click(slot(n), H - 55); await page.waitForTimeout(600); }
  }); out[r[0]] = r[1];
  if (i === 0) await page.screenshot({ path: `results/${label}-tabs.png` });
  if (i === 0) fs.writeFileSync(`results/${label}-console.txt`, consoleLines.join('\n'));
  await ctx.close();
  return { readyMs: Math.round(ready), loadMs, ...out };
}

const browser = await chromium.launch({ args: ['--enable-gpu-rasterization', '--ignore-gpu-blocklist'] });
const all = [];
for (let i = 0; i < runs; i++) all.push(await once(browser, i));
await browser.close();

// Median of each number across runs.
const med = (xs) => { const s = [...xs].sort((a, b) => a - b); return s[Math.floor(s.length / 2)]; };
const summary = {};
for (const k of Object.keys(all[0])) {
  if (typeof all[0][k] === 'number') summary[k] = med(all.map((r) => r[k]));
  else { summary[k] = {}; for (const m of Object.keys(all[0][k])) summary[k][m] = med(all.map((r) => r[k][m])); }
}
fs.writeFileSync(`results/${label}.json`, JSON.stringify({ url, runs: all, median: summary }, null, 1));
console.log(label, JSON.stringify(summary, null, 1));
