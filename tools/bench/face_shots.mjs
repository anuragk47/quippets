// Screenshots of pet pages holding a mood (?mood=...) and of a real boop,
// for checking faces on CI. Usage: node face_shots.mjs <url>
import { chromium } from 'playwright';
import fs from 'node:fs';

const url = process.argv[2] || 'http://localhost:8080/';
fs.mkdirSync('shots', { recursive: true });
const pets = ['cat', 'giraffe', 'turtle', 'frog', 'snowman', 'duck'];
const moods = ['neutral', 'joy', 'love', 'surprised', 'sad', 'dizzy', 'grumpy', 'curious'];

const browser = await chromium.launch({ args: ['--use-gl=swiftshader', '--enable-unsafe-swiftshader'] });
async function open(pet, query) {
  const ctx = await browser.newContext({ viewport: { width: 390, height: 700 }, deviceScaleFactor: 1 });
  const state = JSON.stringify(JSON.stringify({ adopted: [pet], nicknames: {}, boops: {}, says: {}, lastPet: pet, sound: false, haptics: false, pickedPets: true, sawGetApp: true }));
  await ctx.addInitScript((s) => localStorage.setItem('flutter.quippets.v1', s), state);
  const page = await ctx.newPage();
  const log = [];
  page.on('console', (m) => log.push(`[${m.type()}] ${m.text()}`));
  page.on('pageerror', (e) => log.push(`[pageerror] ${e.message}`));
  await page.goto(url + '?time=day' + query, { waitUntil: 'load' });
  await page.waitForFunction(() => { const l = document.getElementById('pp-loader'); return !l || l.classList.contains('gone'); }, null, { timeout: 90000 });
  await page.waitForTimeout(1500);
  return { ctx, page, log };
}
// Onboarding step 2 on a phone (web version), three pets adopted.
for (const [file, w, pets] of [['step2-web', 412, ['snail', 'frog', 'bee']], ['step2-web-long-360', 360, ['gingerbread-man', 'polar-bear', 'jellyfish']]]) {
  const ctx = await browser.newContext({ viewport: { width: w, height: 780 }, deviceScaleFactor: 2 });
  const state = JSON.stringify(JSON.stringify({ adopted: pets, nicknames: {}, boops: {}, says: {}, lastPet: pets[0], sound: false, haptics: false, pickedPets: true, sawGetApp: false }));
  await ctx.addInitScript((s) => localStorage.setItem('flutter.quippets.v1', s), state);
  const page = await ctx.newPage();
  await page.goto(url + '?time=night', { waitUntil: 'load' });
  await page.waitForFunction(() => { const l = document.getElementById('pp-loader'); return !l || l.classList.contains('gone'); }, null, { timeout: 90000 });
  await page.waitForTimeout(2000);
  await page.screenshot({ path: `shots/${file}.png` });
  await ctx.close();
}
// First-run tips, right after onboarding: phones and a wide screen.
// Step 1, after a boop inside the spotlight, then Next (bottom right of the
// card) for step 2.
for (const [file, w, h] of [['tips-390', 390, 700], ['tips-360', 360, 640], ['tips-412-tall', 412, 900], ['tips-wide', 1280, 800]]) {
  const ctx = await browser.newContext({ viewport: { width: w, height: h }, deviceScaleFactor: 2 });
  const state = JSON.stringify(JSON.stringify({ adopted: ['snail', 'frog'], nicknames: {}, boops: {}, says: {}, lastPet: 'snail', sound: false, haptics: false, pickedPets: true, sawGetApp: true, tipsPending: true }));
  await ctx.addInitScript((s) => localStorage.setItem('flutter.quippets.v1', s), state);
  const page = await ctx.newPage();
  await page.goto(url + '?time=day', { waitUntil: 'load' });
  await page.waitForFunction(() => { const l = document.getElementById('pp-loader'); return !l || l.classList.contains('gone'); }, null, { timeout: 90000 });
  await page.waitForTimeout(1800);
  await page.screenshot({ path: `shots/${file}-1.png` });
  await page.mouse.click(w < 1200 ? w / 2 : 400, h * 0.35);
  await page.waitForTimeout(800);
  await page.screenshot({ path: `shots/${file}-1-booped.png` });
  // Turn on Flutter's semantics tree so the Next button can be found by text.
  try {
    await page.locator('flt-semantics-placeholder').dispatchEvent('click');
    await page.waitForTimeout(800);
    await page.getByRole('button', { name: 'Next' }).first().click({ timeout: 8000 });
    await page.waitForTimeout(900);
    await page.screenshot({ path: `shots/${file}-2.png` });
  } catch (e) {
    fs.writeFileSync(`shots/${file}-2-error.txt`, String(e));
  }
  await ctx.close();
}
for (const pet of pets) {
  for (const mood of moods) {
    const { ctx, page, log } = await open(pet, `&mood=${mood}`);
    await page.waitForTimeout(700);
    await page.screenshot({ path: `shots/${pet}-${mood}.png` });
    if (log.some((l) => l.includes('error') || l.includes('Exception'))) fs.writeFileSync(`shots/${pet}-${mood}-console.txt`, log.join('\n'));
    await ctx.close();
  }
}
// A real boop sequence on the cat.
{
  const { ctx, page, log } = await open('cat', '');
  for (let i = 0; i < 4; i++) {
    await page.mouse.click(195, 420);
    await page.waitForTimeout(500);
    await page.screenshot({ path: `shots/boop-${i}.png` });
  }
  fs.writeFileSync('shots/boop-console.txt', log.join('\n'));
  await ctx.close();
}
// Speech bubble sizes: short lines big, long lines smaller, on two phones.
for (const [w, h] of [[390, 700], [360, 640]]) {
  for (const cat of ['rap', 'pep', 'pun', 'day', 'quiz']) {
    const ctx = await browser.newContext({ viewport: { width: w, height: h }, deviceScaleFactor: 2 });
    const state = JSON.stringify(JSON.stringify({ adopted: ['cat'], nicknames: {}, boops: {}, says: { cat }, lastPet: 'cat', sound: false, haptics: false, pickedPets: true, sawGetApp: true }));
    await ctx.addInitScript((s) => localStorage.setItem('flutter.quippets.v1', s), state);
    const page = await ctx.newPage();
    await page.goto(url + '?time=day', { waitUntil: 'load' });
    await page.waitForFunction(() => { const l = document.getElementById('pp-loader'); return !l || l.classList.contains('gone'); }, null, { timeout: 90000 });
    await page.waitForTimeout(1500);
    for (let i = 0; i < 3; i++) {
      await page.mouse.click(w / 2, h * 0.6);
      await page.waitForTimeout(700);
      await page.screenshot({ path: `shots/bubble-${w}-${cat}-${i}.png` });
    }
    await ctx.close();
  }
}
// Personality sheet: Random, one whole personality plus a line from another,
// a pet that says a mix, and the Corporate buddy and Rapper lines. Tall phone so most of the sheet shows.
for (const [name, says] of [['random', 'random'], ['mix', 'roast+take+fact'], ['partial', 'pun'], ['office', 'office'], ['rap', 'rap']]) {
  const W = 390, H = 844;
  const ctx = await browser.newContext({ viewport: { width: W, height: H }, deviceScaleFactor: 2, isMobile: true, hasTouch: true });
  const state = JSON.stringify(JSON.stringify({ adopted: ['cat'], nicknames: {}, boops: {}, says: { cat: says }, lastPet: 'cat', sound: false, haptics: false, pickedPets: true, sawGetApp: true }));
  await ctx.addInitScript((s) => localStorage.setItem('flutter.quippets.v1', s), state);
  const page = await ctx.newPage();
  await page.goto(url + '?time=day', { waitUntil: 'load' });
  await page.waitForFunction(() => { const l = document.getElementById('pp-loader'); return !l || l.classList.contains('gone'); }, null, { timeout: 90000 });
  await page.waitForTimeout(1500);
  await page.screenshot({ path: `shots/personality-${name}-page.png` });
  for (let i = 0; i < 3; i++) {
    await page.touchscreen.tap(W / 2, H * 0.45);
    await page.waitForTimeout(650);
    await page.screenshot({ path: `shots/personality-${name}-boop-${i}.png` });
  }
  // The Personality button sits just above the bottom nav (about 135px up).
  await page.touchscreen.tap(165, H - 135);
  await page.waitForTimeout(900);
  await page.screenshot({ path: `shots/personality-${name}-sheet-0.png` });
  await page.mouse.move(W / 2, 420);
  await page.mouse.wheel(0, 500);
  await page.waitForTimeout(600);
  await page.screenshot({ path: `shots/personality-${name}-sheet-1.png` });
  await page.mouse.wheel(0, 900);
  await page.waitForTimeout(600);
  await page.screenshot({ path: `shots/personality-${name}-sheet-2.png` });
  for (const i of [3, 4]) {
    await page.mouse.wheel(0, 500);
    await page.waitForTimeout(600);
    await page.screenshot({ path: `shots/personality-${name}-sheet-${i}.png` });
  }
  await ctx.close();
}
// Settings, scrolled to the bottom (About and Credits).
{
  const { ctx, page } = await open('cat', '');
  await page.screenshot({ path: 'shots/nav.png' });
  await page.mouse.click(390 - 40, 700 - 30);
  await page.waitForTimeout(800);
  await page.screenshot({ path: 'shots/settings-0.png' });
  for (let i = 1; i <= 3; i++) {
    await page.mouse.move(195, 350);
    await page.mouse.wheel(0, 600);
    await page.waitForTimeout(600);
    await page.screenshot({ path: `shots/settings-${i}.png` });
  }
  await ctx.close();
}
// "They say" sheet on a phone: open it, then swipe down on the grid.
// Android and iPhone user agents (Flutter picks scroll physics from them).
for (const [name, ua] of [
  ['android', 'Mozilla/5.0 (Linux; Android 14; Pixel 8) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0 Mobile Safari/537.36'],
  ['iphone', 'Mozilla/5.0 (iPhone; CPU iPhone OS 18_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.0 Mobile/15E148 Safari/604.1'],
]) {
  const W = 390, H = 664;
  const ctx = await browser.newContext({ viewport: { width: W, height: H }, deviceScaleFactor: 2, isMobile: true, hasTouch: true, userAgent: ua });
  const state = JSON.stringify(JSON.stringify({ adopted: ['cat'], nicknames: {}, boops: {}, says: {}, lastPet: 'cat', sound: false, haptics: false, pickedPets: true, sawGetApp: true }));
  await ctx.addInitScript((s) => localStorage.setItem('flutter.quippets.v1', s), state);
  const page = await ctx.newPage();
  const log = [];
  page.on('console', (m) => log.push(`[${m.type()}] ${m.text()}`));
  page.on('pageerror', (e) => log.push(`[pageerror] ${e.message}`));
  await page.goto(url + '?time=day', { waitUntil: 'load' });
  await page.waitForFunction(() => { const l = document.getElementById('pp-loader'); return !l || l.classList.contains('gone'); }, null, { timeout: 90000 });
  await page.waitForTimeout(1500);
  // The "They say" button, just above the bottom nav at 390x664.
  await page.touchscreen.tap(165, 529);
  await page.waitForTimeout(900);
  await page.screenshot({ path: `shots/says-${name}-0-open.png` });
  const cdp = await ctx.newCDPSession(page);
  const touch = (type, y) => cdp.send('Input.dispatchTouchEvent', { type, touchPoints: type === 'touchEnd' ? [] : [{ x: W / 2, y }] });
  let y = 330;
  await touch('touchStart', y);
  for (let i = 0; i < 14; i++) { y += 12; await touch('touchMove', y); await page.waitForTimeout(16); }
  await page.screenshot({ path: `shots/says-${name}-1-dragging.png` });
  for (let i = 0; i < 6; i++) { y += 12; await touch('touchMove', y); await page.waitForTimeout(16); }
  await touch('touchEnd', y);
  await page.waitForTimeout(900);
  await page.screenshot({ path: `shots/says-${name}-2-after-swipe.png` });
  fs.writeFileSync(`shots/says-${name}-console.txt`, log.join('\n'));
  await ctx.close();
}
await browser.close();
