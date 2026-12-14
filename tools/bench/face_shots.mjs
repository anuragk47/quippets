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
await browser.close();
