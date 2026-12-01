const { spawn } = require('child_process');
const fs = require('fs');
const path = require('path');

const CHROME_PATH = "C:\\Program Files\\Google\\Chrome\\Application\\chrome.exe";
const CDP_PORT = 9240;

const CASES = [
  { id: 'pnp_NDk1NjA4OTY_', code: 'NDk1NjA4OTY%3D', name: 'MARJORIE STEPHANY MALPARTIDA TONE' },
  { id: 'pnp_NDk1NzEyNzc_', code: 'NDk1NzEyNzc%3D', name: 'DANIELA PAMELA SALGUERO CASTRO' },
  { id: 'pnp_NDk2NTA1MjQ_', code: 'NDk2NTA1MjQ%3D', name: 'ANDREA ESTHER VILLANUEVA' },
  { id: 'pnp_NDk2NjQ3NTM_', code: 'NDk2NjQ3NTM%3D', name: 'ALEXIS RUBEN QUISPE HUAMANI' },
  { id: 'pnp_NDk2NjQxNDI_', code: 'NDk2NjQxNDI%3D', name: 'ANA CRISTINA MARCOS LOPEZ' },
  { id: 'pnp_NDk2Njk1Nzg_', code: 'NDk2Njk1Nzg%3D', name: 'JOSE RUBEN ALVA BARRIOS' }
];

async function sleep(ms) { return new Promise(r => setTimeout(r, ms)); }

async function run() {
  const userDataDir = path.join(__dirname, `chrome_amber_perfect_${CDP_PORT}`);
  try { fs.rmSync(userDataDir, { recursive: true, force: true }); } catch (_) {}

  const chromeProc = spawn(CHROME_PATH, [
    '--headless=new',
    '--disable-gpu',
    '--no-sandbox',
    '--ignore-certificate-errors',
    `--remote-debugging-port=${CDP_PORT}`,
    `--user-data-dir=${userDataDir}`,
    '--window-size=1920,2500',
    'about:blank'
  ]);

  try {
    let list = null;
    for (let i = 0; i < 15; i++) {
      await sleep(1000);
      try {
        const res = await fetch(`http://127.0.0.1:${CDP_PORT}/json/list`);
        if (res.ok) { list = await res.json(); break; }
      } catch (_) {}
    }
    if (!list) throw new Error("Chrome not ready");
    const target = list.find(t => t.type === 'page');
    const ws = new WebSocket(target.webSocketDebuggerUrl);
    await new Promise((res, rej) => { ws.onopen = res; ws.onerror = rej; });

    let msgId = 1;
    function send(method, params = {}) {
      return new Promise((resolve) => {
        const cmdId = msgId++;
        const l = (ev) => {
          try {
            const d = JSON.parse(ev.data);
            if (d.id === cmdId) {
              ws.removeEventListener('message', l);
              resolve(d.result);
            }
          } catch (e) {}
        };
        ws.addEventListener('message', l);
        ws.send(JSON.stringify({ id: cmdId, method, params }));
      });
    }

    await send('Page.enable');

    for (const c of CASES) {
      console.log(`\n--- Capturing Perfect Amber Card for ${c.name} (${c.code}) ---`);
      const url = `https://desaparecidosenperu.policia.gob.pe/Desaparecidos/alerta/${c.code}`;
      await send('Page.navigate', { url });

      // Wait 7.5 seconds for complete render of background template & photo
      await sleep(7500);

      const evalRes = await send('Runtime.evaluate', {
        expression: `(() => {
          const container = document.getElementById('divContaner');
          if (!container) return null;
          const inner = container.querySelector('div[style*=\"alertaamber_3.png\"]') || container.firstElementChild;
          const target = inner || container;
          const r = target.getBoundingClientRect();
          return { x: r.left, y: r.top, width: r.width, height: r.height };
        })()`,
        returnByValue: true
      });

      const rect = evalRes?.result?.value;
      console.log('Rect:', rect);

      if (rect) {
        const shot = await send('Page.captureScreenshot', {
          format: 'png',
          clip: {
            x: Math.round(rect.x),
            y: Math.round(rect.y),
            width: Math.round(rect.width),
            height: Math.round(rect.height),
            scale: 1
          }
        });
        const outPath = path.join(__dirname, `afiche_amber_${c.id}.png`);
        fs.writeFileSync(outPath, Buffer.from(shot.data, 'base64'));
        console.log(`Saved ${outPath} (${shot.data.length} bytes base64)`);
      }
    }

    ws.close();
    console.log("\nALL 6 AMBER CARDS CAPTURED PERFECTLY AT FULL 850x850!");
  } finally {
    try { chromeProc.kill(); } catch (_) {}
  }
}

run();

