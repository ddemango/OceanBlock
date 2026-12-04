// App Store screenshots taken from the real app with real play in progress.
// Usage: npm run build && node scripts/store-shots.mjs   → store/screenshot-N.png, store/ipad-screenshot-N.png
import { spawn } from 'node:child_process';
import { createRequire } from 'node:module';
const { chromium } = createRequire(import.meta.url)('playwright');

const PORT = 4186, BASE = `http://localhost:${PORT}/`;
const server = spawn('npx', ['vite', 'preview', '--port', String(PORT), '--strictPort'], { stdio: 'ignore' });
await new Promise((r) => setTimeout(r, 2500));
const browser = await chromium.launch();

// Apple sizes: 6.9" iPhone 1320×2868, 13" iPad 2064×2752
const DEVICES = [
  { prefix: 'screenshot', width: 440, height: 956, scale: 3 },
  { prefix: 'ipad-screenshot', width: 1032, height: 1376, scale: 2 },
];

for (const d of DEVICES) {
  const ctx = await browser.newContext({ viewport: { width: d.width, height: d.height }, deviceScaleFactor: d.scale, hasTouch: true });
  const page = await ctx.newPage();
  page.on('pageerror', (e) => console.log('ERR', e.message));
  const open = async (hash) => {
    await page.goto(BASE + hash);
    await page.waitForFunction(() => window.__unwind?.getApp().ready);
    await page.waitForTimeout(600);
    const ok = page.getByTestId('tutorial-ok');
    if (await ok.count()) { await page.waitForTimeout(400); await ok.click(); await ok.waitFor({ state: 'detached' }); }
  };
  const toPage = async (key, x, y) => {
    const v = await page.evaluate((k) => window[k].stage.view, key);
    const b = await page.getByTestId('stage').boundingBox();
    return { x: b.x + x * v.s + v.x, y: b.y + y * v.s + v.y };
  };
  const onStage = (pt) => page.evaluate(([x, y]) => !!document.elementFromPoint(x, y)?.closest('[data-testid="stage"]'), [pt.x, pt.y]);
  const shot = async (n) => { await page.waitForTimeout(900); await page.screenshot({ path: `store/${d.prefix}-${n}.png` }); console.log(`${d.prefix}-${n}`); };

  // 2. jigsaw part-way through
  await open('#/play/holidays-find-3-jigsaw/64');
  await page.waitForFunction(() => window.__jigsaw?.assets, null, { timeout: 20000 });
  const J = await page.evaluate(() => { const { geom } = window.__jigsaw; return { pw: geom.pw, ph: geom.ph, cols: geom.cols, pieces: geom.pieces.map((p) => ({ id: p.id, x: p.x, y: p.y, col: p.col, row: p.row })) }; });
  const want = J.pieces.filter((p) => (p.row >= 3 || p.col <= 1 || (p.row === 2 && p.col < 5)) && !(p.row === 4 && p.col === 4) && !(p.row === 5 && p.col === 6));
  for (const p of want) {
    const placed = await page.evaluate((id) => window.__jigsaw.st.groups.some((g) => g.pieces.includes(id)), p.id);
    if (placed) continue;
    const el = page.locator(`[data-piece="${p.id}"]`);
    if (!(await el.count())) continue;
    await el.scrollIntoViewIfNeeded();
    const b = await el.boundingBox();
    const from = { x: b.x + b.width / 2, y: b.y + b.height / 2 };
    const to = await toPage('__jigsaw', p.x + J.pw / 2, p.y + J.ph / 2);
    await page.mouse.move(from.x, from.y); await page.mouse.down();
    await page.mouse.move(from.x, from.y - 14, { steps: 2 });
    await page.mouse.move((from.x + to.x) / 2, (from.y + to.y) / 2, { steps: 3 });
    await page.mouse.move(to.x, to.y, { steps: 3 }); await page.mouse.up();
    await page.waitForTimeout(30);
  }
  await page.mouse.move(5, 5);
  await shot(2);

  // 3. painting part-way through
  await open('#/play/pets-paint-1/pbn');
  await page.waitForFunction(() => window.__paint);
  const P = await page.evaluate(() => ({ labels: window.__paint.geom.labels, colours: window.__paint.regionColours }));
  const palette = [...new Set(P.colours)];
  for (const c of palette.slice(0, Math.ceil(palette.length * 0.62))) {
    await page.locator(`.swatch[data-colour="${c}"]`).click();
    for (let i = 0; i < P.labels.length; i++) {
      if (P.colours[i] !== c) continue;
      const pt = await toPage('__paint', P.labels[i].x, P.labels[i].y);
      if (await onStage(pt)) await page.mouse.click(pt.x, pt.y);
    }
  }
  await page.locator(`.swatch[data-colour="${palette[Math.ceil(palette.length * 0.62)]}"]`).click();
  await shot(3);

  // 4. hidden objects, some found
  await open('#/play/pets-find-3/default');
  await page.waitForFunction(() => window.__find);
  const T = await page.evaluate(() => window.__find.targets.map((t) => ({ id: t.id, ...window.__find.pointInside(t.id) })));
  let found = 0;
  for (const t of T) {
    if (found >= 6) break;
    const pt = await toPage('__find', t.x, t.y);
    if (!(await onStage(pt))) continue;
    await page.mouse.click(pt.x, pt.y); found++;
    await page.waitForTimeout(150);
  }
  await page.waitForTimeout(1400);
  await shot(4);

  // 5. the library
  await open('#/explore');
  await shot(5);

  // 6. make your own: a photo-like picture drawn here, so no third-party image is used
  await open('#/create');
  const b64 = await page.evaluate(() => {
    const c = document.createElement('canvas'); c.width = 1600; c.height = 1200; const g = c.getContext('2d');
    let s = 42; const r = () => { s = (s * 16807) % 2147483647; return s / 2147483647; };
    const sky = g.createLinearGradient(0, 0, 0, 700); sky.addColorStop(0, '#5b8fd6'); sky.addColorStop(1, '#f4c9a0'); g.fillStyle = sky; g.fillRect(0, 0, 1600, 1200);
    const sun = g.createRadialGradient(1150, 300, 10, 1150, 300, 220); sun.addColorStop(0, '#fff6d0'); sun.addColorStop(0.3, '#ffd27a'); sun.addColorStop(1, 'rgba(255,200,120,0)'); g.fillStyle = sun; g.fillRect(0, 0, 1600, 1200);
    for (let i = 0; i < 4; i++) { g.fillStyle = ['#4f7a56', '#3d6847', '#5d8a4a', '#2f5a3c'][i]; g.beginPath(); g.moveTo(0, 1200); for (let x = 0; x <= 1600; x += 40) g.lineTo(x, 600 + i * 110 + Math.sin(x / (180 + i * 60) + i) * 60); g.lineTo(1600, 1200); g.fill(); }
    for (let i = 0; i < 26; i++) { const x = r() * 1600, y = 650 + r() * 300; g.fillStyle = '#6b4a2f'; g.fillRect(x - 6, y, 12, 90); g.fillStyle = ['#2e6b3a', '#3f7d3c', '#1f5530'][i % 3]; g.beginPath(); g.ellipse(x, y, 40 + r() * 30, 60 + r() * 40, 0, 0, 7); g.fill(); }
    for (let i = 0; i < 260; i++) { const x = r() * 1600, y = 980 + r() * 220; g.fillStyle = ['#e85d75', '#f7d046', '#ffffff', '#b15ee8', '#ff8c42'][i % 5]; g.beginPath(); g.arc(x, y, 6 + r() * 10, 0, 7); g.fill(); }
    return c.toDataURL('image/jpeg', 0.9).split(',')[1];
  });
  await page.getByTestId('photo-input').setInputFiles({ name: 'meadow.jpg', mimeType: 'image/jpeg', buffer: Buffer.from(b64, 'base64') });
  await page.waitForSelector('.create-preview img');
  await page.getByTestId('photo-title').fill('Our meadow walk');
  await shot(6);

  // 1. Home, last, so it shows the Keep going card
  await open('#/');
  await shot(1);
  await ctx.close();
}
await browser.close();
server.kill();
