import os
import sys
import json
import urllib.request
import urllib.parse
import ssl
from datetime import datetime, timezone
import firebase_admin
from firebase_admin import credentials, firestore

if hasattr(sys.stdout, 'reconfigure'):
    sys.stdout.reconfigure(encoding='utf-8')

print("=" * 70)
print("🔍 RECONCILIACIÓN DE PERSONAS UBICADAS (PORTAL PNP -> FIRESTORE)")
print("=" * 70)

cred = credentials.Certificate('serviceAccountKey.json')
if not firebase_admin._apps:
    firebase_admin.initialize_app(cred)

db = firestore.client()
ctx = ssl._create_unverified_context()

# 1. Obtener lista oficial de UBICADOS del portal PNP
url_buscar = 'https://desaparecidosenperu.policia.gob.pe/Desaparecidos/Buscar'
data_post = urllib.parse.urlencode({'Nombre': '', 'Sexo': '', 'Edad': '', 'Nacionalidad': '', 'Tipo': '4'}).encode('utf-8')
headers = {
    'User-Agent': 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36',
    'Content-Type': 'application/x-www-form-urlencoded; charset=UTF-8',
    'X-Requested-With': 'XMLHttpRequest'
}

req = urllib.request.Request(url_buscar, data=data_post, headers=headers)
with urllib.request.urlopen(req, context=ctx, timeout=20) as resp:
    raw_ubicados = json.loads(resp.read().decode('utf-8', errors='replace'))

print(f"📡 Portal PNP reporta {len(raw_ubicados)} personas en su sección de UBICADOS.")

pnp_ubicados_map = {}
for u in raw_ubicados:
    dni = u.get('DNI', '')
    if dni:
        safe_id = f"pnp_{dni.replace('?', '_').replace('&', '_').replace('=', '_').replace('%', '')}"
        pnp_ubicados_map[safe_id] = u

now = datetime.now(timezone.utc)
now_iso = now.strftime("%Y-%m-%dT%H:%M:%SZ")

# 2. Consultar casos en Firestore para ver si están como 'activo'
transicionados = 0
for safe_id, u_info in pnp_ubicados_map.items():
    doc_ref = db.collection('desaparecidos').document(safe_id)
    doc = doc_ref.get()
    if doc.exists:
        data = doc.to_dict()
        estado = data.get('estado', '')
        if estado == 'activo':
            nombre = data.get('nombre') or f"{data.get('nombres')} {data.get('apellidos')}"
            print(f"   🎉 [PERSONA UBICADA] {nombre} ({safe_id}) transicionado a 'encontrado'!")
            doc_ref.update({
                'estado': 'encontrado',
                'origen_ubicacion': 'Sincronización Automática Portal PNP',
                'fecha_aparicion': now,
                'fecha_actualizacion': now,
                'fechaActualizacion': now
            })
            transicionados += 1

print(f"\n✅ Total de casos activos transicionados a 'encontrado': {transicionados}")
