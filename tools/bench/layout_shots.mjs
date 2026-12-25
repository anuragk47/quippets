// Screenshots of the web app's pages at several window sizes, for checking
// layout. The apps' sizes (with safe areas) are drawn by
// test/layout_shots_test.dart. Usage: node layout_shots.mjs <url>
import { chromium } from 'playwright';
import fs from 'node:fs';

const url = process.argv[2] || 'http://localhost:8080/';
fs.mkdirSync('shots', { recursive: true });
const browser = await chromium.launch({ args: ['--use-gl=swiftshader', '--enable-unsafe-swiftshader'] });
const base = { adopted: ['cat', 'whale', 'alien'], nicknames: {}, boops: { cat: 128, whale: 62, alien: 39 }, says: {}, lastPet: 'cat', sound: false, haptics: false, pickedPets: true, sawGetApp: true, quizAdded: true };
const errors = [];

async function open(name, w, h, extra = {}, query = '', scale = 1) {
  const ctx = await browser.newContext({ viewport: { width: w, height: h }, deviceScaleFactor: scale });
  await ctx.addInitScript((s) => localStorage.setItem('flutter.quippets.v1', s), JSON.stringify(JSON.stringify({ ...base, ...extra })));
  const page = await ctx.newPage();
  page.on('console', (m) => { if (m.type() === 'error') errors.push(`${name}: ${m.text()}`); });
  page.on('pageerror', (e) => errors.push(`${name}: ${e.message}`));
  await page.goto(url + '?time=day' + query, { waitUntil: 'load' });
  await page.waitForFunction(() => { const l = document.getElementById('pp-loader'); return !l || l.classList.contains('gone'); }, null, { timeout: 90000 });
  await page.waitForTimeout(1200);
  await page.locator('flt-semantics-placeholder').dispatchEvent('click').catch(() => {});
  await page.waitForTimeout(500);
  const shot = (s) => page.screenshot({ path: `shots/web-${name}-${s}.png` });
  const press = async (label) => {
    try {
      await page.getByRole('button', { name: label }).first().click({ timeout: 6000 });
    } catch (e) {
      const names = await page.evaluate(() => [...document.querySelectorAll('[role=button],[role=dialog]')].map((e) => `${e.getAttribute('role')}:${e.getAttribute('aria-label') || e.textContent}`.slice(0, 40)).slice(0, 14));
      errors.push(`${name}: "${label}": ${String(e).slice(0, 700)}\n  has ${names.join(' | ')}`);
    }
    await page.waitForTimeout(800);
  };
  return { ctx, page, shot, press };
}

for (const [name, w, h] of [['phone', 402, 754], ['small', 360, 640], ['tablet', 820, 1180], ['narrow', 820, 900], ['laptop', 1280, 720], ['desktop', 1440, 900], ['short', 1100, 520]]) {
  const { ctx, page, shot, press } = await open(name, w, h);
  await shot('pet');
  await page.mouse.click(w / 2, h * 0.4);
  await page.waitForTimeout(900);
  await shot('boop');
  await press(/^Personality/);
  await shot('personality');
  await press('Done');
  await press('All pets');
  await shot('all');
  await press(/^Dog/);
  await shot('view');
  await press('Adopt Dog');
  await shot('swap');
  await press('Not now');
  await press('Settings');
  await shot('settings');
  await ctx.close();
}
for (const [name, w, h] of [['phone', 402, 754], ['desktop', 1440, 900]]) {
  let o = await open(name, w, h, { pickedPets: false, sawGetApp: false, adopted: [] });
  await o.shot('pick');
  await o.ctx.close();
  o = await open(name, w, h, { sawGetApp: false });
  await o.shot('getapp');
  await o.ctx.close();
  o = await open(name, w, h, { tipsPending: true });
  await o.shot('tip1');
  await o.press('Next');
  await o.shot('tip2');
  await o.ctx.close();
}
// How sharp text is on a 3x phone: as people get it, and at the old 2x.
for (const [name, query] of [['sharp', ''], ['sharp-2x', '&dpr=2']]) {
  const { ctx, shot, press } = await open(name, 402, 754, {}, query, 3);
  await shot('card');
  await press(/^Play/);
  await shot('play');
  await ctx.close();
}
// Play, each game's first look and the quiz, in a real browser.
for (const [name, w, h] of [['phone', 402, 754], ['small', 360, 640], ['tablet', 820, 1180], ['laptop', 1280, 720], ['short', 1100, 520]]) {
  const { ctx, shot, press } = await open(name, w, h, { gamesKnown: ['lineup', 'walk', 'seating', 'chewed', 'quiz'] }, '&day=2');
  await press(/^Play/);
  await shot('play');
  for (const [label, file] of [[/^Secret line-up/, 'lineup'], [/^One long walk/, 'walk'], [/^Seating plan/, 'seating'], [/^Chewed word/, 'chewed'], [/^Quiz/, 'quiz']]) {
    await press(label);
    await shot(`play-${file}`);
    await press('Back to Play');
  }
  await ctx.close();
}
// Back stays in the app, and Enter boops (both once broke only on the web).
{
  const { ctx, page, press } = await open('keys', 1280, 720);
  const has = (label) => page.getByRole('button', { name: label }).count();
  const check = (ok, what) => { if (!ok) errors.push(`keys: ${what}`); };
  const back = async () => { await page.goBack({ timeout: 5000 }).catch(() => {}); await page.waitForTimeout(1200); };
  await press('All pets');
  await press(/^Dog/);
  check(await has('Adopt Dog'), 'Dog did not open');
  await back();
  check(page.url().startsWith(url), 'Back left the site from a viewed pet');
  check(!(await has('Adopt Dog')) && (await has(/^Dog/)), 'Back did not go from a viewed pet to All pets');
  await back();
  check(await has(/^Personality/), 'Back did not go from All pets to the pet');
  const boops = async () => { await page.waitForTimeout(2500); return page.evaluate(() => JSON.parse(JSON.parse(localStorage.getItem('flutter.quippets.v1'))).boops.cat); };
  for (const key of ['Enter', 'Space']) {
    const before = await boops().catch(() => -1);
    await page.getByRole('button', { name: /^Boop/ }).first().focus({ timeout: 5000 }).catch((e) => errors.push(`keys: ${e}`));
    await page.keyboard.press(key);
    const after = await boops().catch(() => -1);
    check(after === before + 1, `${key}: ${before} boops, then ${after}`);
  }
  await ctx.close();
}
await browser.close();
fs.writeFileSync('shots/web-errors.txt', errors.join('\n') || 'none');
