// Taps quiz answers with a touchscreen, many times, and checks every tap
// answers the quiz. Needs the app opened with ?quizlog=1, which logs the
// answer buttons' positions and each tap to the console.
// Usage: node quiz_taps.mjs http://localhost:8080/
import { chromium } from 'playwright';
import fs from 'fs';

const url = process.argv[2] || 'http://localhost:8080/';
fs.mkdirSync('shots', { recursive: true });
const browser = await chromium.launch();
const report = [];
let fails = 0;
let overlaps = 0;

for (const [W, H] of [[390, 844], [360, 740], [412, 915]]) {
  const ctx = await browser.newContext({ viewport: { width: W, height: H }, deviceScaleFactor: 2.75, isMobile: true, hasTouch: true });
  const state = JSON.stringify(JSON.stringify({ adopted: ['cat'], nicknames: {}, boops: {}, says: { cat: 'quiz' }, lastPet: 'cat', sound: false, haptics: false, pickedPets: true, sawGetApp: true, quizAdded: true }));
  await ctx.addInitScript((s) => localStorage.setItem('flutter.quippets.v1', s), state);
  const page = await ctx.newPage();
  const log = [];
  page.on('console', (m) => { const t = m.text(); if (t.includes('QUIZ')) log.push(t); });
  await page.goto(url + '?time=day&quizlog=1', { waitUntil: 'load' });
  await page.waitForFunction(() => { const l = document.getElementById('pp-loader'); return !l || l.classList.contains('gone'); }, null, { timeout: 90000 });
  await page.waitForTimeout(1500);

  for (let round = 0; round < 24; round++) {
    // Boop the pet (lower half of the stage), then wait a while like a person reading.
    await page.touchscreen.tap(W / 2, H * 0.55);
    const waits = [150, 250, 400, 700, 1200, 2500];
    await page.waitForTimeout(waits[round % waits.length]);
    const chips = [...log].reverse().find((l) => l.includes('chips open=true'));
    if (!chips) { report.push(`${W}x${H} r${round}: no open quiz after boop`); continue; }
    const rects = chips.split('rects=')[1].split(';').filter(Boolean).map((r) => r.split(',').map(Number));
    const head = Number((chips.match(/head=(-?\d+)/) || [])[1]);
    const lowest = Math.max(...rects.map(([, y, , h]) => y + h));
    if (lowest > head) { overlaps++; report.push(`${W}x${H} r${round}: buttons ${lowest - head}px over the pet`); if (overlaps <= 3) await page.screenshot({ path: `shots/quiz-overlap-${W}-${round}.png` }); }
    const i = round % rects.length;
    const [x, y, w, h] = rects[i];
    // Somewhere inside the button, not always the middle.
    const tx = x + w * (0.25 + 0.5 * ((round * 7) % 10) / 10), ty = y + h * (0.3 + 0.4 * ((round * 3) % 10) / 10);
    const mark = log.length;
    await page.touchscreen.tap(tx, ty);
    await page.waitForTimeout(450);
    const after = log.slice(mark);
    const answered = after.some((l) => l.includes(`answer-tap i=${i}`));
    const shown = after.some((l) => l.includes('chips open=false'));
    const ok = answered && shown;
    if (!ok) {
      fails++;
      await page.screenshot({ path: `shots/quiz-tap-fail-${W}-${round}.png` });
    }
    report.push(`${W}x${H} r${round} wait=${waits[round % waits.length]} chip=${i} at ${Math.round(tx)},${Math.round(ty)} rect=${rects[i]}: ${ok ? 'ok' : 'FAIL'}\n    ${after.join('\n    ')}`);
    // Next round's boop moves on to a new question.
  }
  fs.writeFileSync(`shots/quiz-taps-${W}-console.txt`, log.join('\n'));
  await page.screenshot({ path: `shots/quiz-taps-${W}-end.png` });
  await ctx.close();
}
await browser.close();
fs.writeFileSync('shots/quiz-taps.txt', `fails: ${fails}, overlaps: ${overlaps}\n` + report.join('\n'));
console.log(`quiz taps: ${fails} failed, ${overlaps} over the pet`);
