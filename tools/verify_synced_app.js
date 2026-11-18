const { spawn } = require('child_process');
const fs = require('fs');
const path = require('path');
const http = require('http');

const CHROME_PATH = "C:\\Program Files\\Google\\Chrome\\Application\\chrome.exe";
const CDP_PORT = 9265;
const SERVER_PORT = 8095;
const BUILD_DIR = path.join(__dirname, '..', 'build', 'web');
const ARTIFACT_DIR = "C:\\Users\\51948\\.gemini\\antigravity\\brain\\c445da1e-f259-4b38-97d7-dcc04a159bc0";

function startServer() {
  const server = http.createServer((req, res) => {
    let reqUrl = req.url.split('?')[0];
    if (reqUrl === '/' || reqUrl === '') reqUrl = '/index.html';
    const filePath = path.join(BUILD_DIR, reqUrl);
    
    fs.readFile(filePath, (err, data) => {
      if (err) {
        res.writeHead(404);
        res.end('Not found');
        return;
      }
      let contentType = 'text/html';
      if (filePath.endsWith('.js')) contentType = 'application/javascript';
      else if (filePath.endsWith('.json')) contentType = 'application/json';
      else if (filePath.endsWith('.css')) contentType = 'text/css';
      else if (filePath.endsWith('.png')) contentType = 'image/png';
      else if (filePath.endsWith('.jpg')) contentType = 'image/jpeg';
      else if (filePath.endsWith('.svg')) contentType = 'image/svg+xml';
      else if (filePath.endsWith('.wasm')) contentType = 'application/wasm';
      
      res.writeHead(200, { 'Content-Type': contentType });
      res.end(data);
    });
  });
  return new Promise((resolve) => {
    server.listen(SERVER_PORT, '127.0.0.1', () => {
      console.log(`Web server listening on http://127.0.0.1:${SERVER_PORT}`);
      resolve(server);
    });
  });
}

async function sleep(ms) { return new Promise(r => setTimeout(r, ms)); }

async function main() {
  console.log("==================================================");
  console.log("🖥️ VERIFICACIÓN VISUAL EN VIVO: ALERTA AMBER Y DESAPARECIDOS");
  console.log("==================================================");

  const server = await startServer();
  const userDir = path.join(__dirname, '..', '.chrome_synced_verify');
  if (fs.existsSync(userDir)) {
    try { fs.rmSync(userDir, { recursive: true, force: true }); } catch (_) {}
  }

  const chromeProc = spawn(CHROME_PATH, [
    '--headless=new',
    '--disable-gpu',
    '--no-sandbox',
    '--ignore-certificate-errors',
    `--remote-debugging-port=${CDP_PORT}`,
    `--user-data-dir=${userDir}`,
    '--window-size=1280,1000',
    'about:blank'
  ]);

  try {
    let list = null;
    for (let i = 0; i < 20; i++) {
      await sleep(500);
      try {
        const res = await fetch(`http://127.0.0.1:${CDP_PORT}/json/list`);
        if (res.ok) { list = await res.json(); break; }
      } catch (_) {}
    }
    if (!list) throw new Error("Chrome not responding on CDP port " + CDP_PORT);

    const target = list.find(t => t.type === 'page');
    const ws = new WebSocket(target.webSocketDebuggerUrl);
    await new Promise((res, rej) => { ws.onopen = res; ws.onerror = rej; });

    let idCounter = 1;
    function send(method, params = {}) {
      return new Promise((resolve) => {
        const curId = idCounter++;
        const onMsg = (e) => {
          try {
            const data = JSON.parse(e.data);
            if (data.id === curId) {
              ws.removeEventListener('message', onMsg);
              resolve(data.result);
            }
          } catch (_) {}
        };
        ws.addEventListener('message', onMsg);
        ws.send(JSON.stringify({ id: curId, method, params }));
      });
    }

    await send('Page.enable');
    await send('Runtime.enable');

    console.log("1. Inicializando configuración de sesión...");
    await send('Page.navigate', { url: `http://127.0.0.1:${SERVER_PORT}/` });
    await sleep(2500);

    await send('Runtime.evaluate', {
      expression: `
        localStorage.setItem('flutter.user_onboarding_completed', 'true');
        localStorage.setItem('flutter.user_role', 'citizen');
        localStorage.setItem('flutter.citizen_nombres', 'Juan Carlos');
        localStorage.setItem('flutter.citizen_apellidos', 'Quispe Ramos');
        localStorage.setItem('flutter.citizen_celular', '987654321');
        localStorage.setItem('flutter.citizen_departamento', 'APURIMAC');
        localStorage.setItem('flutter.citizen_provincia', 'ANDAHUAYLAS');
        localStorage.setItem('flutter.citizen_distrito', 'TALAVERA');
      `
    });

    // 2. Verificar módulo Alerta AMBER (tab=0)
    console.log("2. Navegando a Alerta AMBER (tab=0)...");
    await send('Page.navigate', { url: `http://127.0.0.1:${SERVER_PORT}/?tab=0` });
    console.log("   Esperando renderizado de Firestore y Storage (12s)...");
    await sleep(12000);

    const shotAmber = await send('Page.captureScreenshot', { format: 'png' });
    const shotAmberPath = path.join(ARTIFACT_DIR, 'proof_amber_synced.png');
    fs.writeFileSync(shotAmberPath, Buffer.from(shotAmber.data, 'base64'));
    console.log(`   ✓ Captura AMBER guardada: ${shotAmberPath} (${Math.round(shotAmber.data.length * 0.75 / 1024)} KB)`);

    // 3. Verificar módulo Desaparecidos (tab=1)
    console.log("3. Navegando a Desaparecidos (tab=1)...");
    await send('Page.navigate', { url: `http://127.0.0.1:${SERVER_PORT}/?tab=1` });
    console.log("   Esperando renderizado de casos recientes (14s)...");
    await sleep(14000);

    const shotDesap = await send('Page.captureScreenshot', { format: 'png' });
    const shotDesapPath = path.join(ARTIFACT_DIR, 'proof_desaparecidos_synced.png');
    fs.writeFileSync(shotDesapPath, Buffer.from(shotDesap.data, 'base64'));
    console.log(`   ✓ Captura DESAPARECIDOS guardada: ${shotDesapPath} (${Math.round(shotDesap.data.length * 0.75 / 1024)} KB)`);

    ws.close();
    console.log("\n🎉 Verificación visual completada exitosamente!");
  } finally {
    try { chromeProc.kill(); } catch (_) {}
    server.close();
  }
}

main().catch(err => {
  console.error("❌ Error en script de verificación:", err);
  process.exit(1);
});
