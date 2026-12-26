const { chromium } = require('playwright');
(async () => {
  const b = await chromium.launch({ args: ['--use-gl=swiftshader'] });
  for (const [n, s, o] of [['home2','home',560],['burger','catburger',0],['asian','catasian',0],['place','place',0],['place2','place',330],['vote','vote',0],['add','add',0],['login','login',0],['wheel','wheel',0]]) {
    const c = await b.newContext({ viewport: { width: 402, height: 874 }, deviceScaleFactor: 3, hasTouch: true, locale: 'ar' });
    const p = await c.newPage(); p.on('pageerror', e => console.log(n, String(e).slice(0, 300)));
    await p.goto(`http://localhost:8080/?s=${s}&o=${o}`); await p.waitForTimeout(16000);
    await p.screenshot({ path: `/tmp/o/${n}.png` }); await c.close();
  }
  await b.close();
})();
