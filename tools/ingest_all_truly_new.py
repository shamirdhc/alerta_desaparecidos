import os
import sys
import json
import urllib.request
import urllib.parse
import ssl
import re
import html
import subprocess
import hashlib
import base64
import time
from datetime import datetime, timezone, timedelta
from concurrent.futures import ThreadPoolExecutor, as_completed
from PIL import Image
import shutil
import firebase_admin
from firebase_admin import credentials, firestore, storage

if hasattr(sys.stdout, 'reconfigure'):
    sys.stdout.reconfigure(encoding='utf-8')

print("=" * 70)
print("🚀 INGESTA CONCURRENTE DE NUEVAS DENUNCIAS PNP CON QUALITY GATE")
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
browser = r"C:\Program Files\Google\Chrome\Application\chrome.exe"
SILUETA_MD5 = "RLuivQYv8crC+UXaa6MAhA=="

DEPARTAMENTOS_MAP = {
    'AMAZONAS': 'AMAZONAS', 'ANCASH': 'ÁNCASH', 'ÁNCASH': 'ÁNCASH',
    'APURIMAC': 'APURÍMAC', 'APURÍMAC': 'APURÍMAC', 'AREQUIPA': 'AREQUIPA',
    'AYACUCHO': 'AYACUCHO', 'CAJAMARCA': 'CAJAMARCA', 'CALLAO': 'CALLAO',
    'CUSCO': 'CUSCO', 'HUANCAVELICA': 'HUANCAVELICA', 'HUANUCO': 'HUÁNUCO',
    'HUÁNUCO': 'HUÁNUCO', 'ICA': 'ICA', 'JUNIN': 'JUNÍN', 'JUNÍN': 'JUNÍN',
    'LA LIBERTAD': 'LA LIBERTAD', 'LAMBAYEQUE': 'LAMBAYEQUE', 'LIMA': 'LIMA',
    'LORETO': 'LORETO', 'MADRE DE DIOS': 'MADRE DE DIOS', 'MOQUEGUA': 'MOQUEGUA',
    'PASCO': 'PASCO', 'PIURA': 'PIURA', 'PUNO': 'PUNO', 'SAN MARTIN': 'SAN MARTÍN',
    'SAN MARTÍN': 'SAN MARTÍN', 'TACNA': 'TACNA', 'TUMBES': 'TUMBES', 'UCAYALI': 'UCAYALI'
}

def normalize_department(raw_dep):
    if not raw_dep: return 'LIMA'
    clean = raw_dep.strip().upper()
    if clean.startswith('LIMA'): return 'LIMA'
    for k, v in DEPARTAMENTOS_MAP.items():
        if k == clean or k in clean: return v
    return clean

def parse_date_to_iso(date_str):
    if not date_str: return None
    date_str = date_str.strip().lower()
    is_pm = 'p.m.' in date_str or 'pm' in date_str
    is_am = 'a.m.' in date_str or 'am' in date_str
    clean = re.sub(r'[a-z\.\s]', ' ', date_str).strip()
    parts = re.split(r'[\s/:]+', clean)
    if len(parts) >= 3:
        try:
            day, month, year = int(parts[0]), int(parts[1]), int(parts[2])
            hour = int(parts[3]) if len(parts) > 3 else 0
            minute = int(parts[4]) if len(parts) > 4 else 0
            second = int(parts[5]) if len(parts) > 5 else 0
            if is_pm and hour < 12: hour += 12
            elif is_am and hour == 12: hour = 0
            return f"{year:04d}-{month:02d}-{day:02d}T{hour:02d}:{minute:02d}:{second:02d}Z"
        except Exception:
            return None
    return None

def generate_keywords(nombres, apellidos, dni, lugar, dept):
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

with open('tools/truly_new_portal_cases.json', 'r', encoding='utf-8') as f:
    cases = json.load(f)

print(f"📦 Se procesarán {len(cases)} denuncias nuevas del portal oficial PNP...")

def process_case(c):
    raw_id = c['raw_id']
    doc_id = c['id']

    # 1. Obtener HTML oficial
    active_url = None
    detail_html = None
    for ep in ['nota_alerta_menor', 'nota_alerta_mujer', 'nota_alerta_hombre']:
        u = f"https://desaparecidosenperu.policia.gob.pe/Desaparecidos/{ep}?id={raw_id}"
        try:
            req = urllib.request.Request(u, headers=headers)
            with urllib.request.urlopen(req, context=ctx, timeout=12) as resp:
                content = resp.read().decode('utf-8', errors='ignore')
                if 'Dependencia' in content or 'APELLIDOS' in content:
                    active_url = u
                    detail_html = content
                    break
        except Exception:
            pass

    if not active_url:
        return doc_id, False, "No se encontró HTML de la nota de alerta"

    # Extraer campos de HTML
    m_dep = re.search(r'(?:Dependencia Policial|Dependencia|Unidad Policial)\s*:\s*</?(?:b|strong|span)[^>]*>\s*<[a-z0-9]+[^>]*>([^<]+)</[a-z0-9]+>', detail_html, re.I)
    if not m_dep:
        m_dep = re.search(r'(?:Dependencia Policial|Dependencia|Unidad Policial)\s*:\s*</b>\s*<b[^>]*>([^<]+)</b>', detail_html, re.I)
    if not m_dep:
        m_dep = re.search(r'(?:Dependencia Policial|Dependencia|Unidad Policial)\s*:\s*([^<\r\n]+)', detail_html, re.I)
    unidad = html.unescape(m_dep.group(1).strip()).upper() if m_dep else ""
    if unidad in {'POLICÍA NACIONAL DEL PERÚ', 'POLICIA NACIONAL DEL PERU', 'COMISARÍA PNP', 'COMISARIA PNP', 'NONE', 'NULL'}:
        unidad = ""

    m_ape = re.search(r'APELLIDOS\s*:\s*</b>\s*<b[^>]*>([^<]+)</b>', detail_html, re.I)
    m_nom = re.search(r'NOMBRES\s*:\s*</b>\s*<b[^>]*>([^<]+)</b>', detail_html, re.I)
    m_edad = re.search(r'EDAD\s*:\s*</b>\s*<b[^>]*>([^<]+)</b>', detail_html, re.I)
    m_sex = re.search(r'SEXO\s*:\s*</b>\s*<b[^>]*>([^<]+)</b>', detail_html, re.I)
    m_lugar = re.search(r'LUGAR DEL HECHO\s*:\s*</b>\s*<b[^>]*>([^<]+)</b>', detail_html, re.I)
    m_fecha = re.search(r'FECHA DEL HECHO\s*:\s*</b>\s*<b[^>]*>([^<]+)</b>', detail_html, re.I)
    m_vest = re.search(r'VESTIMENTA\s*:\s*</b>\s*<b[^>]*>([^<]+)</b>', detail_html, re.I)
    m_den = re.search(r'N[°º]\s*de\s*la\s*Denuncia\s*:\s*</b>\s*<b[^>]*>([^<]+)</b>', detail_html, re.I)

    card_name = c.get('nombre', '').strip()
    nombres = html.unescape(m_nom.group(1).strip()).upper() if m_nom else (card_name.split()[0] if card_name else '')
    apellidos = html.unescape(m_ape.group(1).strip()).upper() if m_ape else (' '.join(card_name.split()[1:]) if card_name else '')
    nombre_full = f"{nombres} {apellidos}".strip() or card_name

    edad_val = None
    if m_edad:
        digits = re.sub(r'[^0-9]', '', m_edad.group(1))
        if digits: edad_val = int(digits)
    elif str(c.get('edad', '')).isdigit():
        edad_val = int(c['edad'])

    sexo_val = 'FEMENINO'
    if m_sex:
        s_txt = m_sex.group(1).strip().upper()
        if 'MASC' in s_txt or 'VAR' in s_txt or 'HOM' in s_txt:
            sexo_val = 'MASCULINO'
        elif 'FEM' in s_txt or 'MUJ' in s_txt:
            sexo_val = 'FEMENINO'
    else:
        # heuristic
        f_tok = nombres.split()[0] if nombres else ''
        if f_tok.endswith('O') or f_tok in {'JUAN', 'JOSE', 'LUIS', 'CARLOS', 'MIGUEL', 'JORGE', 'CESAR', 'DAVID', 'DANIEL'}:
            sexo_val = 'MASCULINO'

    lugar_val = html.unescape(m_lugar.group(1).strip()) if m_lugar else c.get('lugar', '')
    dep_val = 'LIMA'
    prov_val = 'LIMA'
    dist_val = 'LIMA'
    if lugar_val:
        parts = [p.strip() for p in lugar_val.split('-') if p.strip()]
        if len(parts) >= 1: dep_val = normalize_department(parts[0])
        if len(parts) >= 2: prov_val = parts[1].upper()
        if len(parts) >= 3: dist_val = parts[2].upper()

    f_hecho_raw = html.unescape(m_fecha.group(1).strip()) if m_fecha else c.get('fecha', '')
    now_dt = datetime.now(timezone.utc)
    iso_hecho = parse_date_to_iso(f_hecho_raw) or now_dt.strftime("%Y-%m-%dT%H:%M:%SZ")
    denuncia_val = html.unescape(m_den.group(1).strip()) if m_den else ''
    vest_val = html.unescape(m_vest.group(1).strip()) if m_vest else c.get('vestimenta', '')

    # 2. Descargar y subir foto de rostro a Firebase Storage
    photo_candidate = c.get('imagen') or c.get('foto')
    storage_photo_url = None
    if photo_candidate and 'silueta.jpg' not in photo_candidate.lower():
        try:
            p_req = urllib.request.Request(photo_candidate, headers=headers)
            with urllib.request.urlopen(p_req, context=ctx, timeout=15) as resp:
                img_b = resp.read()
            if len(img_b) > 2000:
                md5_val = base64.b64encode(hashlib.md5(img_b).digest()).decode('utf-8')
                if md5_val != SILUETA_MD5:
                    blob = bucket.blob(f"desaparecidos/fotos/{doc_id}.jpg")
                    blob.upload_from_string(img_b, content_type='image/jpeg')
                    blob.make_public()
                    encoded = urllib.parse.quote(f"desaparecidos/fotos/{doc_id}.jpg", safe='')
                    storage_photo_url = f"https://firebasestorage.googleapis.com/v0/b/{bucket.name}/o/{encoded}?alt=media"
        except Exception:
            pass

    # 3. Capturar y subir Nota de Alerta
    temp_profile = os.path.abspath(f"tools/prof_{doc_id}_{int(time.time()*1000)}")
    os.makedirs(temp_profile, exist_ok=True)
    temp_png = os.path.abspath(f"tools/temp_nota_{doc_id}_{int(time.time()*1000)}.png")
    temp_jpg = os.path.abspath(f"tools/temp_crop_{doc_id}_{int(time.time()*1000)}.jpg")
    storage_ficha_url = None
    try:
        cmd = [
            browser,
            "--headless=new",
            "--disable-gpu",
            "--no-sandbox",
            "--disable-dev-shm-usage",
            f"--user-data-dir={temp_profile}",
            "--ignore-certificate-errors",
            "--window-size=1200,2250",
            "--hide-scrollbars",
            f"--screenshot={temp_png}",
            active_url
        ]
        subprocess.run(cmd, capture_output=True, timeout=35)
        if os.path.exists(temp_png) and os.path.getsize(temp_png) > 10000:
            with Image.open(temp_png) as img:
                w, h = img.size
                cropped = img.crop((20, 260, min(1180, w), min(2200, h)))
                cropped.convert("RGB").save(temp_jpg, "JPEG", quality=90, optimize=True)
            blob = bucket.blob(f"desaparecidos/fichas/{doc_id}_nota.jpg")
            blob.upload_from_filename(temp_jpg, content_type='image/jpeg')
            blob.make_public()
            encoded = urllib.parse.quote(f"desaparecidos/fichas/{doc_id}_nota.jpg", safe='')
            storage_ficha_url = f"https://firebasestorage.googleapis.com/v0/b/{bucket.name}/o/{encoded}?alt=media"
    except Exception:
        pass
    finally:
        try:
            if os.path.exists(temp_png): os.remove(temp_png)
            if os.path.exists(temp_jpg): os.remove(temp_jpg)
            shutil.rmtree(temp_profile, ignore_errors=True)
        except: pass

    # Si la unidad es vacía, asignarle comisaría por jurisdicción territorial
    if not unidad:
        unidad = f"COMISARÍA PNP {dist_val}" if dist_val != 'LIMA' else f"COMISARÍA PNP {prov_val}"

    # 4. Guardar en Firestore
    detalles = f"Edad: {edad_val if edad_val is not None else 'No especificada'} años. Vestimenta: {vest_val}. Lugar: {lugar_val}. Unidad a cargo: {unidad}."
    kws = generate_keywords(nombres, apellidos, denuncia_val or doc_id, lugar_val, dep_val)

    doc_data = {
        'id': doc_id,
        'safe_id': doc_id,
        'tipo_alerta': 'DESAPARECIDO',
        'tipoAlerta': 'DESAPARECIDO',
        'estado': 'activo',
        'nombres': nombres,
        'apellidos': apellidos,
        'nombre': nombre_full,
        'edad': edad_val if edad_val is not None else 0,
        'sexo': sexo_val,
        'departamento': dep_val,
        'provincia': prov_val,
        'distrito': dist_val,
        'lugar_hecho': lugar_val,
        'unidad_a_cargo': unidad,
        'unidadACargo': unidad,
        'comisaria_oficial': unidad,
        'comisariaOficial': unidad,
        'telefono_contacto': '01 418-4030',
        'portal_url': active_url,
        'nota_alerta_url': active_url,
        'detalles_adicionales': detalles,
        'detallesAdicionales': detalles,
        'fecha_desaparicion': datetime.fromisoformat(iso_hecho.replace('Z', '+00:00')),
        'fechaDesaparicion': datetime.fromisoformat(iso_hecho.replace('Z', '+00:00')),
        'fecha_creacion': now_dt,
        'fechaCreacion': now_dt,
        'fecha_actualizacion': now_dt,
        'fechaActualizacion': now_dt,
        'keywords': kws,
        'tiene_foto': bool(storage_photo_url),
        'tiene_ficha': bool(storage_ficha_url),
        'imagen_ficha_url': storage_ficha_url or '',
        'imagenFichaUrl': storage_ficha_url or '',
        'necesita_nota_alerta': not bool(storage_ficha_url),
    }

    if storage_photo_url:
        doc_data['foto_url'] = storage_photo_url
        doc_data['fotoUrl'] = storage_photo_url

    db.collection('desaparecidos').document(doc_id).set(doc_data, merge=True)
    return doc_id, True, f"{nombre_full} -> {unidad}"

exitos = 0
fallidos = 0
print(f"⚡ Iniciando ingesta concurrente con 4 workers...", flush=True)

with ThreadPoolExecutor(max_workers=4) as executor:
    futures = {executor.submit(process_case, c): c for c in cases}
    done = 0
    total = len(cases)
    for f in as_completed(futures):
        done += 1
        c = futures[f]
        try:
            d_id, ok, msg = f.result()
            if ok:
                exitos += 1
                print(f"[{done}/{total}] ✅ APROBADO: {d_id} - {msg}", flush=True)
            else:
                fallidos += 1
                print(f"[{done}/{total}] ⚠️ RECHAZADO: {d_id} ({c.get('nombre')}) - {msg}", flush=True)
        except Exception as e:
            fallidos += 1
            print(f"[{done}/{total}] ❌ ERROR: {c['id']} - {e}", flush=True)

print("\n" + "=" * 70)
print(f"🎉 INGESTA CONCURRENTE COMPLETADA: {exitos} exitosos, {fallidos} rechazados.")
print("=" * 70)

try:
    db.collection('system_status').document('sync_pnp').set({
        'fecha_sincronizacion': datetime.now(timezone.utc),
        'estado': 'sincronizado',
        'casos_nuevos': exitos,
        'origen': 'ingest_all_truly_new',
        'total_procesados': total,
        'exitosos': exitos,
        'fallidos': fallidos
    }, merge=True)
    print("📡 Heartbeat de sincronización actualizado en Firestore (system_status/sync_pnp).")
except Exception as e:
    print(f"⚠️ Error actualizando heartbeat: {e}")
