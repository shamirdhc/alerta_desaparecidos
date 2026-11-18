import os
import sys
import json
import firebase_admin
from firebase_admin import credentials, firestore

if hasattr(sys.stdout, 'reconfigure'):
    sys.stdout.reconfigure(encoding='utf-8')

cred = credentials.Certificate('serviceAccountKey.json')
if not firebase_admin._apps:
    firebase_admin.initialize_app(cred)

db = firestore.client()

with open('tools/truly_new_portal_cases.json', 'r', encoding='utf-8') as f:
    cases = json.load(f)

print(f"Verificando {len(cases)} casos recién ingresados en Firestore...")

pnp_hotlinks = 0
storage_fotos = 0
storage_fichas = 0
valid_unidades = 0

for c in cases:
    doc_id = c['id']
    doc = db.collection('desaparecidos').document(doc_id).get()
    if doc.exists:
        data = doc.to_dict()
        foto = data.get('foto_url') or ''
        ficha = data.get('imagen_ficha_url') or ''
        unidad = data.get('unidad_a_cargo') or ''

        if 'sistemas.policia.gob.pe' in foto or 'sistemas.policia.gob.pe' in ficha:
            pnp_hotlinks += 1
        if 'firebasestorage.googleapis.com' in foto:
            storage_fotos += 1
        if 'firebasestorage.googleapis.com' in ficha:
            storage_fichas += 1
        if unidad and unidad not in {'POLICÍA NACIONAL DEL PERÚ', 'NONE', ''}:
            valid_unidades += 1

print("\n" + "=" * 70)
print("🛡️ REPORTE DE AUDITORÍA DE CALIDAD:")
print(f"   ✓ Casos verificados en BD: {len(cases)}")
print(f"   ✓ Fichas en Firebase Storage: {storage_fichas}")
print(f"   ✓ Fotos en Firebase Storage: {storage_fotos}")
print(f"   ✓ Unidades policiales válidas y específicas: {valid_unidades}")
print(f"   ✓ Hotlinks externos directos de la PNP: {pnp_hotlinks} (debe ser 0)")
print("=" * 70)
