// Service Worker para Firebase Cloud Messaging en Segundo Plano
// Alerta Desaparecidos - Policía Nacional del Perú

importScripts('https://www.gstatic.com/firebasejs/10.12.0/firebase-app-compat.js');
importScripts('https://www.gstatic.com/firebasejs/10.12.0/firebase-messaging-compat.js');

const STATIC_CACHE = 'pnp-alerta-static-v20';
const APP_SHELL_URLS = [
  '/',
  '/manifest.json',
  '/favicon.png',
  '/icons/Icon-192.png',
];

function isCacheableStaticRequest(request) {
  if (request.method !== 'GET') return false;
  const url = new URL(request.url);
  if (url.origin !== self.location.origin) return false;
  if (url.pathname === '/version.json') return false;
  return true;
}

function isNetworkFirstPath(pathname) {
  return pathname === '/' ||
    pathname === '/index.html' ||
    pathname === '/manifest.json' ||
    pathname.endsWith('flutter_bootstrap.js') ||
    pathname.endsWith('main.dart.js') ||
    pathname.endsWith('flutter.js') ||
    pathname.endsWith('AssetManifest.json') ||
    pathname.endsWith('AssetManifest.bin') ||
    pathname.endsWith('FontManifest.json');
}

// Ciclo de vida, precarga mínima de shell y compatibilidad completa PWA / WebAPK
self.addEventListener('install', (event) => {
  event.waitUntil(
    caches.open(STATIC_CACHE)
      .then((cache) => cache.addAll(APP_SHELL_URLS))
      .catch(() => {})
      .then(() => self.skipWaiting())
  );
});

self.addEventListener('activate', (event) => {
  event.waitUntil(
    caches.keys()
      .then((keys) => Promise.all(
        keys
          .filter((key) => key !== STATIC_CACHE && key.startsWith('pnp-alerta-'))
          .map((key) => caches.delete(key))
      ))
      .then(() => clients.claim())
  );
});

// Estrategia híbrida: Network-First en HTML/bundles JS críticos, Stale-While-Revalidate en estáticos inmutables
self.addEventListener('fetch', (event) => {
  const { request } = event;
  if (!isCacheableStaticRequest(request)) {
    return;
  }

  const url = new URL(request.url);
  if (request.mode === 'navigate' || isNetworkFirstPath(url.pathname)) {
    event.respondWith(
      fetch(request)
        .then((response) => {
          if (response && response.ok) {
            const copy = response.clone();
            caches.open(STATIC_CACHE).then((cache) => cache.put(request, copy)).catch(() => {});
          }
          return response;
        })
        .catch(() => caches.match(request).then((cached) => cached || (request.mode === 'navigate' ? caches.match('/') : undefined)))
    );
    return;
  }

  event.respondWith(
    caches.match(request).then((cached) => {
      const networkFetch = fetch(request)
        .then((response) => {
          if (response && response.ok) {
            const copy = response.clone();
            caches.open(STATIC_CACHE).then((cache) => cache.put(request, copy)).catch(() => {});
          }
          return response;
        })
        .catch(() => cached);
      return cached || networkFetch;
    })
  );
});

// Configuración oficial de Firebase Web
const firebaseConfig = {
  apiKey: "AIzaSyD0hbcfgvjzAKyNw0k81_-3y1wGbX3rogM",
  appId: "1:75698715605:web:a77a01a49471b69d151b5c",
  messagingSenderId: "75698715605",
  projectId: "alerta-desaparecidos-pnp",
  authDomain: "alerta-desaparecidos-pnp.firebaseapp.com",
  storageBucket: "alerta-desaparecidos-pnp.firebasestorage.app"
};

firebase.initializeApp(firebaseConfig);
const messaging = firebase.messaging();

// Manejador de notificaciones push en segundo plano (pestaña minimizada o cerrada)
messaging.onBackgroundMessage((payload) => {
  console.log('[firebase-messaging-sw.js] Notificación push recibida en segundo plano:', payload);

  const title = payload.notification?.title || payload.data?.title || '🚨 ALERTA DESAPARECIDOS PERÚ';
  const body = payload.notification?.body || payload.data?.body || 'Nueva alerta o información registrada en el sistema.';
  const photoUrl = payload.notification?.imageUrl || payload.data?.photoUrl || payload.data?.imageUrl || '/icons/Icon-192.png';
  const missingPersonId = payload.data?.missingPersonId || payload.data?.desaparecidoId || '';

  const notificationOptions = {
    body: body,
    icon: '/icons/Icon-192.png',
    badge: '/favicon.png',
    image: photoUrl !== '/icons/Icon-192.png' ? photoUrl : undefined,
    vibrate: [200, 100, 200, 100, 200],
    tag: missingPersonId ? `case_${missingPersonId}` : 'pnp_alert',
    renotify: true,
    requireInteraction: true,
    data: {
      url: '/',
      missingPersonId: missingPersonId,
      tipo: payload.data?.type || 'alerta_general'
    },
    actions: [
      { action: 'open_case', title: '🚨 Ver Caso' },
      { action: 'close', title: 'Cerrar' }
    ]
  };

  return self.registration.showNotification(title, notificationOptions);
});

// Manejo de clic sobre la notificación del navegador
self.addEventListener('notificationclick', (event) => {
  event.notification.close();

  if (event.action === 'close') {
    return;
  }

  const targetData = event.notification?.data || {};
  const missingPersonId = targetData.missingPersonId || '';
  const targetUrl = missingPersonId
    ? new URL(`/?caso=${encodeURIComponent(missingPersonId)}`, self.location.origin).href
    : new URL('/', self.location.origin).href;

  const promiseChain = clients.matchAll({
    type: 'window',
    includeUncontrolled: true
  }).then((windowClients) => {
    for (let i = 0; i < windowClients.length; i++) {
      const client = windowClients[i];
      if (client.url.startsWith(self.location.origin) && 'focus' in client) {
        if (missingPersonId && typeof client.postMessage === 'function') {
          client.postMessage({ type: 'OPEN_CASE', caseId: missingPersonId });
        }
        return client.focus();
      }
    }
    if (clients.openWindow) {
      return clients.openWindow(targetUrl);
    }
  });

  event.waitUntil(promiseChain);
});
