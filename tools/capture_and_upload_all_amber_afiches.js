const { spawn } = require('child_process');
const fs = require('fs');
const path = require('path');

const CHROME_PATH = "C:\\Program Files\\Google\\Chrome\\Application\\chrome.exe";
const CDP_PORT = 9229;

const CASES = [
  { id: 'pnp_NDk1NjA4OTY_', code: 'NDk1NjA4OTY%3D', name: 'MARJORIE STEPHANY MALPARTIDA TONE' },
  { id: 'pnp_NDk1NzEyNzc_', code: 'NDk1NzEyNzc%3D', name: 'DANIELA PAMELA SALGUERO CASTRO' },
  { id: 'pnp_NDk2NTA1MjQ_', code: 'NDk2NTA1MjQ%3D', name: 'ANDREA ESTHER VILLANUEVA' },
  { id: 'pnp_NDk2NjQ3NTM_', code: 'NDk2NjQ3NTM%3D', name: 'ALEXIS RUBEN QUISPE HUAMANI' },
  { id: 'pnp_NDk2NjQxNDI_', code: 'NDk2NjQxNDI%3D', name: 'ANA CRISTINA MARCOS LOPEZ' },
  { id: 'pnp_NDk2Njk1Nzg_', code: 'NDk2Njk1Nzg%3D', name: 'JOSE RUBEN ALVA BARRIOS' }
];

async function sleep(ms) {
  return new Promise(r => setTimeout(r, ms));
}

async function run() {
  const userDataDir = path.join(__dirname, `chrome_amber_batch_${CDP_PORT}`);
  try { fs.rmSync(userDataDir, { recursive: true, force: true }); } catch (_) {}

  const chromeProc = spawn(CHROME_PATH, [
    '--headless=new',
    '--disable-gpu',
    '--no-sandbox',
    '--ignore-certificate-errors',
    `--remote-debugging-port=${CDP_PORT}`,
    `--user-data-dir=${userDataDir}`,
    '--window-size=1200,1200',
    'about:blank'
  ]);

  try {
    let list = null;
    for (let i = 0; i < 15; i++) {
      await sleep(1000);
      try {
        const res = await fetch(`http://127.0.0.1:${CDP_PORT}/json/list`);
        if (res.ok) {
          list = await res.json();
          break;
        }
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
    await send('DOM.enable');

    for (const c of CASES) {
      console.log(`\n--- Capturing Amber Afiche for ${c.name} (${c.code}) ---`);
      const url = `https://desaparecidosenperu.policia.gob.pe/Desaparecidos/alerta/${c.code}`;
      await send('Page.navigate', { url });

      // Wait for page & image load
      await sleep(6500);

      // Check bounding box
      const evalRes = await send('Runtime.evaluate', {
        expression: `(() => {
          const el = document.getElementById('divContaner');
          if (!el) return null;
          const rect = el.getBoundingClientRect();
          return { x: rect.x, y: rect.y, width: rect.width, height: rect.height };
        })()`,
        returnByValue: true
      });

      const rect = evalRes?.result?.value;
      console.log('rect:', rect);

      let shot;
      if (rect && rect.width > 0 && rect.height > 0) {
        shot = await send('Page.captureScreenshot', {
          format: 'png',
          clip: {
            x: Math.max(0, rect.x),
            y: Math.max(0, rect.y),
            width: rect.width,
            height: rect.height,
            scale: 1
          }
        });
      } else {
        shot = await send('Page.captureScreenshot', { format: 'png' });
      }

      const outFile = path.join(__dirname, `afiche_amber_${c.id}.png`);
      fs.writeFileSync(outFile, Buffer.from(shot.data, 'base64'));
      console.log(`Saved ${outFile} (${shot.data.length} bytes base64)`);
    }

    ws.close();
    console.log("\nALL 6 AMBER AFICHES CAPTURED SUCCESSFULLY!");
  } finally {
    try { chromeProc.kill(); } catch (_) {}
  }
}

run();

