const { chromium } = require('playwright');
(async () => {
  const b = await chromium.launch({ args: ['--use-gl=swiftshader'] });
  const c = await b.newContext({ viewport: { width: 390, height: 844 }, deviceScaleFactor: 1.5, hasTouch: true, locale: 'ar' });
  const p = await c.newPage();
  p.on('console', m => { if (m.type() === 'error') console.log(m.text().slice(0, 400)); });
  p.on('pageerror', e => console.log('PE', String(e).slice(0, 400)));
  let n = 0;
  const shot = async (name, w = 1500) => { await p.waitForTimeout(w); n++; await p.screenshot({ path: `/tmp/o/${String(n).padStart(2, '0')}-${name}.jpg`, type: 'jpeg', quality: 80 }); };
  const tap = async (x, y, w = 1200) => { await p.mouse.click(x, y); await p.waitForTimeout(w); };
  const wheel = async d => { await p.mouse.move(195, 420); await p.mouse.wheel(0, d); await p.waitForTimeout(900); };
  await p.goto('http://localhost:8080'); await shot('onb1', 14000);
  await tap(195, 768); await shot('onb2');
  await tap(195, 768); await shot('home1', 5000);
  for (let i = 2; i < 7; i++) { await wheel(690); await shot('home' + i, 1200); }
  await p.reload(); await p.waitForTimeout(9000);
  await tap(75, 235, 2000); await shot('wheel'); await p.mouse.move(195, 640); await p.mouse.wheel(0, 100); await shot('wheel2'); await tap(195, 785, 2500); await shot('after');
  await tap(39, 785, 2500); await wheel(700); await tap(195, 642, 1500); await shot('signup'); await wheel(500); await shot('signup2');
  await tap(195, 785, 2500); await shot('submit');
  await b.close();
})();
