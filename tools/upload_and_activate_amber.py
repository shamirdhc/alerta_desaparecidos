import os
import sys
import json
import urllib.request
import urllib.parse
import ssl
from datetime import datetime, timezone, timedelta
import firebase_admin
from firebase_admin import credentials, firestore, storage
from PIL import Image

if hasattr(sys.stdout, 'reconfigure'):
    sys.stdout.reconfigure(encoding='utf-8')

print("=" * 70)
print("🚀 INGESTA Y ACTIVACIÓN OFICIAL DE ALERTAS AMBER EN STORAGE Y FIRESTORE")
print("=" * 70)

cred = credentials.Certificate('serviceAccountKey.json')
if not firebase_admin._apps:
    firebase_admin.initialize_app(cred, {
        'storageBucket': 'alerta-desaparecidos-pnp.firebasestorage.app'
    })

db = firestore.client()
bucket = storage.bucket()
ctx = ssl._create_unverified_context()
headers = {'User-Agent': 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36'}

ACTIVE_AMBER = [
    {
        'id': 'pnp_NDk3OTg4NDY_',
        'raw_id': 'NDk3OTg4NDY=',
        'nombres': 'YACIRA KEILY',
        'apellidos': 'HUAMAN MANDUJANO',
        'nombre_completo': 'YACIRA KEILY HUAMAN MANDUJANO',
        'edad': 4,
        'sexo': 'FEMENINO',
        'departamento': 'HUÁNUCO',
        'provincia': 'AMBO',
        'distrito': 'AMBO',
        'lugar_hecho': 'HUANUCO-AMBO-AMBO- PE-18 602, AMBO 10421, PERÚ',
        'fecha_desaparicion_iso': '2026-11-16T15:00:00Z',
        'unidad_a_cargo': 'REGPOL - HUANUCO - COMISARIA AMBO "C"',
        'pnp_photo_url': 'https://sistemas.policia.gob.pe/archivos/fotos_desaparecidos/21728812-36661205.jpg',
        'portal_url': 'https://desaparecidosenperu.policia.gob.pe/Desaparecidos/alerta/NDk3OTg4NDY%3d',
        'nota_url': 'https://desaparecidosenperu.policia.gob.pe/Desaparecidos/nota_alerta_menor?id=NDk3OTg4NDY=',
        'vestimenta': 'GORRA DE COLOR ROSADO, VESTIDO JEAN CELESTE, POLO BLANCO , PANTALAON COLOR BLANCO, SANDALIAS AZULES CON VERDE Y DIBUJOS ANIMADOS',
        'denuncia': '36661205'
    },
    {
        'id': 'pnp_NDk3ODkwNDQ_',
        'raw_id': 'NDk3ODkwNDQ=',
        'nombres': 'JAIRO AARON',
        'apellidos': 'VILLEGAS BARBOZA',
        'nombre_completo': 'JAIRO AARON VILLEGAS BARBOZA',
        'edad': 14,
        'sexo': 'MASCULINO',
        'departamento': 'LAMBAYEQUE',
        'provincia': 'CHICLAYO',
        'distrito': 'CHICLAYO',
        'lugar_hecho': 'LAMBAYEQUE-CHICLAYO-CHICLAYO- PASTOR BOGGIANO, CHICLAYO, PERÚ',
        'fecha_desaparicion_iso': '2026-11-15T18:40:00Z',
        'unidad_a_cargo': 'DIRITPTIM PNP - DIVINTRAP - LAMBAYEQUE',
        'pnp_photo_url': 'https://sistemas.policia.gob.pe/archivos/fotos_desaparecidos/21441531-36653771.jpg',
        'portal_url': 'https://desaparecidosenperu.policia.gob.pe/Desaparecidos/alerta/NDk3ODkwNDQ%3d',
        'nota_url': 'https://desaparecidosenperu.policia.gob.pe/Desaparecidos/nota_alerta_menor?id=NDk3ODkwNDQ=',
        'vestimenta': 'POLO MANGA CORTA COLOR VERDE CLARO, BERMUDA DEPORTIVA COLOR VERDE CLARO, ZAPATILLAS DEPORTIVAS BLANCAS CON MORADO',
        'denuncia': '36653771'
    },
    {
        'id': 'pnp_NDk3MDcyNzM_',
        'raw_id': 'NDk3MDcyNzM=',
        'nombres': 'CAMILA SAMANTHA',
        'apellidos': 'PONCE ORE',
        'nombre_completo': 'CAMILA SAMANTHA PONCE ORE',
        'edad': 13,
        'sexo': 'FEMENINO',
        'departamento': 'LIMA',
        'provincia': 'LIMA',
        'distrito': 'PUENTE PIEDRA',
        'lugar_hecho': 'LIMA-LIMA-PUENTE PIEDRA- CENTRO EDUCATIVO COLEGIO NRO 2069- SANTA ROSA',
        'fecha_desaparicion_iso': '2026-11-06T18:14:00Z',
        'unidad_a_cargo': 'REGPOL - LIMA CENTRO - COMISARIA PUENTE PIEDRA "A"',
        'pnp_photo_url': 'https://sistemas.policia.gob.pe/archivos/fotos_desaparecidos/18733465-36593403.jpg',
        'portal_url': 'https://desaparecidosenperu.policia.gob.pe/Desaparecidos/alerta/NDk3MDcyNzM%3d',
        'nota_url': 'https://desaparecidosenperu.policia.gob.pe/Desaparecidos/nota_alerta_menor?id=NDk3MDcyNzM=',
        'vestimenta': 'BUZO COMPLETO COLOR AZUL DE COLEGIO CON RAYAS PLOMAS A LOS COSTADOS, CASACA AZUL DE COLEGIO, POLO AZUL DE COLEGIO, ZAPATILLAS BLANCAS',
        'denuncia': '36593403'
    },
    {
        'id': 'pnp_NDk3Nzk0NzA_',
        'raw_id': 'NDk3Nzk0NzA=',
        'nombres': 'JOSE HERNANDO',
        'apellidos': 'RENGIFO SILVANO',
        'nombre_completo': 'JOSE HERNANDO RENGIFO SILVANO',
        'edad': 27,
        'sexo': 'MASCULINO',
        'departamento': 'UCAYALI',
        'provincia': 'CORONEL PORTILLO',
        'distrito': 'CALLERIA',
        'lugar_hecho': 'UCAYALI-CORONEL PORTILLO-CALLERIA- JIRÓN THOMAS DAVILA SANDOVAL MZ.13 - LT.7, PUCALLPA 25002, PERÚ',
        'fecha_desaparicion_iso': '2026-11-13T10:30:00Z',
        'unidad_a_cargo': 'DIRITPTIM PNP - DIVINTRAP - UCAYALI',
        'pnp_photo_url': 'https://sistemas.policia.gob.pe/archivos/fotos_desaparecidos/11808730-36647046.jpg',
        'portal_url': 'https://desaparecidosenperu.policia.gob.pe/Desaparecidos/alerta/NDk3Nzk0NzA%3d',
        'nota_url': 'https://desaparecidosenperu.policia.gob.pe/Desaparecidos/nota_alerta_menor?id=NDk3Nzk0NzA=',
        'vestimenta': 'SHORT COLOR AZUL, POLO COLOR AZUL, SANDALIAS COLOR NEGRO',
        'denuncia': '36647046'
    }
]

ACTIVE_IDS = {c['id'] for c in ACTIVE_AMBER}

def upload_bytes(data_bytes, storage_path, content_type='image/jpeg'):
    blob = bucket.blob(storage_path)
    blob.upload_from_string(data_bytes, content_type=content_type)
    blob.make_public()
    encoded = urllib.parse.quote(storage_path, safe='')
    return f"https://firebasestorage.googleapis.com/v0/b/{bucket.name}/o/{encoded}?alt=media"

def upload_file(local_path, storage_path, content_type='image/png'):
    blob = bucket.blob(storage_path)
    blob.upload_from_filename(local_path, content_type=content_type)
    blob.make_public()
    encoded = urllib.parse.quote(storage_path, safe='')
    return f"https://firebasestorage.googleapis.com/v0/b/{bucket.name}/o/{encoded}?alt=media"

def generate_keywords(nombres, apellidos, dni, lugar, dept):
    import re
    words = set()
    raw = f"{nombres} {apellidos} {dni or ''} {lugar or ''} {dept or ''}".lower()
    clean = (raw.replace('á', 'a').replace('é', 'e').replace('í', 'i')
                .replace('ó', 'o').replace('ú', 'u').replace('ñ', 'n'))
    tokens = re.split(r'[\s\-,./;:]+', raw) + re.split(r'[\s\-,./;:]+', clean)
    for t in tokens:
        t = t.strip()
        if len(t) >= 2:
            words.add(t)
            for l in range(2, min(len(t), 8)):
                words.add(t[:l])
    return sorted(list(words))[:80]

now = datetime.now(timezone.utc)
now_iso = now.strftime("%Y-%m-%dT%H:%M:%SZ")

print("\n1. Demoteando casos anteriores que ya no son Alerta AMBER oficial...")
current_amber_docs = db.collection('desaparecidos').where('tipo_alerta', '==', 'AMBER').get()
for doc in current_amber_docs:
    if doc.id not in ACTIVE_IDS:
        print(f"   Demoteando {doc.id} ({doc.to_dict().get('nombre')}) -> 'DESAPARECIDO'")
        doc.reference.update({
            'tipo_alerta': 'DESAPARECIDO',
            'tipoAlerta': 'DESAPARECIDO',
            'fecha_actualizacion': now_iso,
            'fechaActualizacion': now_iso
        })

print("\n2. Procesando y activando las 4 Alertas AMBER oficiales en Firebase...")
for c in ACTIVE_AMBER:
    doc_id = c['id']
    name = c['nombre_completo']
    print(f"\n--- Procesando {name} ({doc_id}) ---")

    # A. Foto de rostro a Storage
    photo_url = None
    try:
        req = urllib.request.Request(c['pnp_photo_url'], headers=headers)
        with urllib.request.urlopen(req, context=ctx, timeout=15) as resp:
            b = resp.read()
            photo_url = upload_bytes(b, f"desaparecidos/fotos/{doc_id}.jpg", 'image/jpeg')
            print(f"   ✓ Foto rostro en Storage: {photo_url}")
    except Exception as e:
        print(f"   ⚠️ Error descargando foto: {e}")

    # B. Afiche oficial AMBER a Storage
    afiche_local = os.path.join('tools', f"afiche_amber_{doc_id}.png")
    afiche_url = None
    if os.path.exists(afiche_local) and os.path.getsize(afiche_local) > 5000:
        afiche_url = upload_file(afiche_local, f"desaparecidos/afiches/amber_{doc_id}.png", 'image/png')
        print(f"   ✓ Afiche oficial en Storage: {afiche_url}")
    else:
        print(f"   ⚠️ No se encontró afiche local {afiche_local}")

    # C. Nota de alerta a Storage
    nota_local = os.path.join('tools', f"nota_amber_{doc_id}.png")
    nota_url = None
    if os.path.exists(nota_local) and os.path.getsize(nota_local) > 5000:
        nota_url = upload_file(nota_local, f"desaparecidos/fichas/{doc_id}_nota.jpg", 'image/jpeg')
        print(f"   ✓ Nota de alerta en Storage: {nota_url}")

    # Imagen ficha a usar: preferir afiche_url para Amber (o nota_url si no hay afiche)
    primary_ficha = afiche_url or nota_url

    # D. Guardar/Actualizar en Firestore
    detalles = f"Edad: {c['edad']} años. Vestimenta: {c['vestimenta']}. Lugar: {c['lugar_hecho']}. Unidad a cargo: {c['unidad_a_cargo']}. ALERTA AMBER de Emergencia (D.L. 1428)."
    kws = generate_keywords(c['nombres'], c['apellidos'], c['denuncia'], c['lugar_hecho'], c['departamento'])

    doc_data = {
        'id': doc_id,
        'safe_id': doc_id,
        'tipo_alerta': 'AMBER',
        'tipoAlerta': 'AMBER',
        'estado': 'activo',
        'nombres': c['nombres'],
        'apellidos': c['apellidos'],
        'nombre': name,
        'edad': c['edad'],
        'sexo': c['sexo'],
        'departamento': c['departamento'],
        'provincia': c['provincia'],
        'distrito': c['distrito'],
        'lugar_hecho': c['lugar_hecho'],
        'unidad_a_cargo': c['unidad_a_cargo'],
        'unidadACargo': c['unidad_a_cargo'],
        'comisaria_oficial': c['unidad_a_cargo'],
        'comisariaOficial': c['unidad_a_cargo'],
        'telefono_contacto': '114',
        'portal_url': c['portal_url'],
        'nota_alerta_url': c['nota_url'],
        'detalles_adicionales': detalles,
        'detallesAdicionales': detalles,
        'fecha_desaparicion': datetime.fromisoformat(c['fecha_desaparicion_iso'].replace('Z', '+00:00')),
        'fecha_creacion': now,
        'fecha_actualizacion': now,
        'keywords': kws
    }

    if photo_url:
        doc_data['foto_url'] = photo_url
        doc_data['fotoUrl'] = photo_url
        doc_data['tiene_foto'] = True

    if primary_ficha:
        doc_data['imagen_ficha_url'] = primary_ficha
        doc_data['imagenFichaUrl'] = primary_ficha
        doc_data['tiene_ficha'] = True

    doc_ref = db.collection('desaparecidos').document(doc_id)
    doc_ref.set(doc_data, merge=True)
    print(f"   🎉 Documento Firestore {doc_id} actualizado como ALERTA AMBER activa con éxito!")

print("\n" + "=" * 70)
print("✅ CONCILIACIÓN Y ACTIVACIÓN DE ALERTA AMBER COMPLETADA AL 100%")
print("=" * 70)
