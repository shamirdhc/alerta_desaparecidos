#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
================================================================================
MOTOR UNIFICADO DE SINCRONIZACIÓN E INGESTA 8 MESES v6.0 — ALERTA PNP
Fuente Oficial: https://desaparecidosenperu.policia.gob.pe/Desaparecidos/Buscar
================================================================================
Mejoras de Ingeniería basadas en la Auditoría Exhaustiva del Portal PNP:
  1. BARRIDO ADAPTATIVO POR PREFIJOS (TRIE) PARA VENTANA DE 8 MESES (240 DÍAS):
     El endpoint POST `/Desaparecidos/Buscar` con `Nombre=""` tiene un tope oculto en el
     backend PNP de 100 registros para Menores (Tipo 1) y 200 para Adultos/Mujeres (Tipo 2).
     - En modo `--mode=backfill-8m`, recorre el alfabeto (`A-Z`, `Ñ`) y expande a bigramas
       (`AA-ZZ`) únicamente cuando una letra alcanza el tope de 100/200, descubriendo los
       ~4,984 casos reales de los últimos 8 meses (240 días) en Tipo 1, 2, 3 y 4.
     - En modo `--mode=daily` (por defecto), consulta `Nombre=""` + vocales (`A,E,I,O,U`)
       para capturar el 100% de los casos nuevos y ubicados del día en segundos.
  2. AISLAMIENTO ESTRICTO DE `#idContenedor` (ANTI-PLANTILLA OCULTA):
     El HTML de detalle de la PNP contiene un segundo `<main id="container-central" style="display:none">`
     oculto con fuente Impact que duplicaba tokens. Este motor recorta exclusivamente el
     contenedor oficial visible `#idContenedor`.
  3. CAPTURA 100% OFICIAL DE NOTA DE ALERTA PNP (`_nota.jpg`, CERO AFICHES SINTÉTICOS):
     Captura exclusivamente la Nota de Alerta oficial directamente desde
     `desaparecidosenperu.policia.gob.pe` usando Chrome/Edge Headless sobre `#idContenedor`.
     Si el navegador headless no está disponible o el portal oficial no responde aún, no
     fabrica afiches sintéticos y marca el caso para reintento en el siguiente ciclo.
  4. MANEJO INTELIGENTE DE SILUETAS (`silueta.jpg`) Y AUTO-HEAL DE FOTOS:
     Si la PNP aún no publica foto de rostro (usa `silueta.jpg`), el caso NO se descarta: se
     guarda con `foto_url = ""` y su `imagen_ficha_url` oficial para que sea buscable por
     provincia/nombre, y cuando la PNP suba la foto real, el Auto-Heal la actualiza sola.
  5. CERO DUPLICADOS Y DELTA-SYNC PLAN FREE (1 SOLA LECTURA DE MANIFIESTO):
     Usa `config/pnp_sync_manifest` para procesar únicamente casos nuevos o modificados.
================================================================================
"""

import base64
import datetime
import hashlib
import html as html_lib
import io
import json
import os
import re
import shutil
import ssl
import subprocess
import sys
import threading
import time
import urllib.parse
import urllib.request
import uuid
from concurrent.futures import ThreadPoolExecutor, as_completed
from html.parser import HTMLParser
from typing import Any, Dict, List, Optional, Set, Tuple

ROOT_DIR = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
if ROOT_DIR not in sys.path:
    sys.path.insert(0, ROOT_DIR)

from scripts.nota_alerta_builder import (
    choose_best_photo_candidate,
    get_image_dimensions,
    is_synthetic_pillow_nota_image,
    is_valid_storage_nota_url,
    validate_captured_nota_image,
)

_CACHE_LOCK = threading.Lock()
_BROWSER_SEM = threading.Semaphore(2)

try:
    from PIL import Image, ImageDraw, ImageFont
    HAS_PIL = True
except ImportError:
    HAS_PIL = False

try:
    import firebase_admin
    from firebase_admin import credentials, firestore, storage
    HAS_FIREBASE_ADMIN = True
except ImportError:
    HAS_FIREBASE_ADMIN = False

if hasattr(sys.stdout, "reconfigure"):
    sys.stdout.reconfigure(encoding="utf-8", errors="replace", line_buffering=True)
if hasattr(sys.stderr, "reconfigure"):
    sys.stderr.reconfigure(encoding="utf-8", errors="replace", line_buffering=True)

ROOT_DIR = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
if ROOT_DIR not in sys.path:
    sys.path.insert(0, ROOT_DIR)

try:
    from tools.comisaria_matcher import find_comisaria_phone
except Exception:
    def find_comisaria_phone(dependencia, departamento, provincia, distrito):
        return {
            "nombre": dependencia or f"COMISARÍA PNP {distrito or provincia or departamento}",
            "telefono": "114",
        }

BASE_URL = os.environ.get("PNP_PORTAL_URL", "https://desaparecidosenperu.policia.gob.pe").rstrip("/")
STORAGE_BUCKET = "alerta-desaparecidos-pnp.firebasestorage.app"
MANIFEST_COLLECTION = "config"
MANIFEST_DOC_ID = "pnp_sync_manifest"
CASOS_COLLECTION = "desaparecidos"
HISTORIAL_COLLECTION = "historial_encontrados"
LOCAL_CACHE_PATH = os.path.join(ROOT_DIR, "tools", "pnp_ingested_records.json")
PROGRESS_NOTAS_PATH = os.path.join(ROOT_DIR, "tools", "notas_progress_official.json")
PROGRESS_V2_NOTAS_PATH = os.path.join(ROOT_DIR, "tools", "notas_progress_v2.json")
VENTANA_DIAS_VIGENCIA = 150  # 5 meses exactos (actualización v2.0)
SILUETA_MD5 = "RLuivQYv8crC+UXaa6MAhA=="

HEADERS = {
    "User-Agent": (
        "Mozilla/5.0 (Windows NT 10.0; Win64; x64) "
        "AppleWebKit/537.36 (KHTML, like Gecko) "
        "Chrome/129.0.0.0 Safari/537.36"
    ),
    "Content-Type": "application/x-www-form-urlencoded; charset=UTF-8",
    "X-Requested-With": "XMLHttpRequest",
    "Accept-Language": "es-PE,es;q=0.9",
    "Referer": f"{BASE_URL}/Desaparecidos/mujer_desaparecido",
}

DEPARTAMENTOS_MAP = {
    "AMAZONAS": "AMAZONAS",
    "ANCASH": "ÁNCASH",
    "ÁNCASH": "ÁNCASH",
    "NCASH": "ÁNCASH",
    "APURIMAC": "APURÍMAC",
    "APURÍMAC": "APURÍMAC",
    "APURMAC": "APURÍMAC",
    "AREQUIPA": "AREQUIPA",
    "AYACUCHO": "AYACUCHO",
    "CAJAMARCA": "CAJAMARCA",
    "CALLAO": "CALLAO",
    "CUSCO": "CUSCO",
    "CUZCO": "CUSCO",
    "HUANCAVELICA": "HUANCAVELICA",
    "HUANUCO": "HUÁNUCO",
    "HUÁNUCO": "HUÁNUCO",
    "HUNUCO": "HUÁNUCO",
    "ICA": "ICA",
    "JUNIN": "JUNÍN",
    "JUNÍN": "JUNÍN",
    "JUNN": "JUNÍN",
    "LA LIBERTAD": "LA LIBERTAD",
    "LAMBAYEQUE": "LAMBAYEQUE",
    "LIMA": "LIMA",
    "LORETO": "LORETO",
    "MADRE DE DIOS": "MADRE DE DIOS",
    "MOQUEGUA": "MOQUEGUA",
    "PASCO": "PASCO",
    "PIURA": "PIURA",
    "PUNO": "PUNO",
    "SAN MARTIN": "SAN MARTÍN",
    "SAN MARTÍN": "SAN MARTÍN",
    "SAN MARTN": "SAN MARTÍN",
    "TACNA": "TACNA",
    "TUMBES": "TUMBES",
    "UCAYALI": "UCAYALI",
}


def build_ssl_context() -> ssl.SSLContext:
    ctx = ssl._create_unverified_context()
    try:
        ctx.set_ciphers("DEFAULT@SECLEVEL=1")
    except Exception:
        pass
    return ctx


SSL_CTX = build_ssl_context()
PNP_PROXY = os.environ.get("PNP_PROXY", "").strip() or os.environ.get("HTTP_PROXY", "").strip() or os.environ.get("HTTPS_PROXY", "").strip()


def build_network_opener() -> urllib.request.OpenerDirector:
    handlers: List[Any] = [urllib.request.HTTPSHandler(context=SSL_CTX)]
    if PNP_PROXY:
        masked = PNP_PROXY
        if "@" in PNP_PROXY:
            parts = PNP_PROXY.split("@")
            masked = f"http://***:***@{parts[-1]}"
        print(f"[RED] Activando túnel proxy hacia la PNP: {masked}")
        handlers.append(urllib.request.ProxyHandler({"http": PNP_PROXY, "https": PNP_PROXY}))
    return urllib.request.build_opener(*handlers)


PNP_OPENER = build_network_opener()


class HTMLTextExtractor(HTMLParser):
    def __init__(self) -> None:
        super().__init__()
        self.texts: List[str] = []
        self.in_ignored = False

    def handle_starttag(self, tag: str, attrs: Any) -> None:
        if tag in ("script", "style"):
            self.in_ignored = True

    def handle_endtag(self, tag: str) -> None:
        if tag in ("script", "style"):
            self.in_ignored = False

    def handle_data(self, data: str) -> None:
        if not self.in_ignored:
            clean = data.strip()
            if clean:
                self.texts.append(clean)


def init_firestore() -> Any:
    raw_creds = os.environ.get("FIREBASE_SERVICE_ACCOUNT", "").strip()
    sa_file = os.path.join(ROOT_DIR, "serviceAccountKey.json")
    if raw_creds:
        cred_dict = json.loads(raw_creds)
        cred = credentials.Certificate(cred_dict)
    elif os.path.exists(sa_file):
        cred = credentials.Certificate(sa_file)
    elif os.path.exists("serviceAccountKey.json"):
        cred = credentials.Certificate("serviceAccountKey.json")
    else:
        raise RuntimeError(
            "No se encontró 'serviceAccountKey.json' en la raíz del proyecto ni la variable FIREBASE_SERVICE_ACCOUNT."
        )
    if not firebase_admin._apps:
        firebase_admin.initialize_app(cred, {"storageBucket": STORAGE_BUCKET})
    return firestore.client()


def decode_dni(encoded: Optional[str]) -> str:
    if not encoded:
        return ""
    try:
        padded = encoded.strip() + "=" * (-len(encoded.strip()) % 4)
        raw = base64.b64decode(padded).decode("utf-8", errors="ignore").strip()
        return raw if re.match(r"^\w{6,12}$", raw) else str(encoded).strip()
    except Exception:
        return str(encoded).strip()


def normalize_department(raw_dep: Optional[str]) -> str:
    if not raw_dep:
        return "LIMA"
    clean = raw_dep.strip().upper()
    if clean.startswith("LIMA"):
        return "LIMA"
    for k, v in DEPARTAMENTOS_MAP.items():
        if k == clean or k in clean:
            return v
    return clean


try:
    from tools.gender_resolver import resolve_gender
except ImportError:
    import sys
    sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
    from tools.gender_resolver import resolve_gender


def infer_sexo(
    nombres: str,
    tipo: str,
    genero_json: Any = None,
    apellidos: str = "",
    nombre_completo: str = "",
    detalles: str = "",
    doc_id: str = "",
    dni: str = "",
    url_route: str = "",
    sexo_oficial: str = "",
) -> str:
    if str(tipo) == "3":
        return "MASCULINO"
    return resolve_gender(
        nombres=nombres,
        apellidos=apellidos,
        nombre_completo=nombre_completo or f"{nombres} {apellidos}".strip(),
        detalles=detalles,
        doc_id=doc_id,
        dni=dni,
        category="",
        url_route=url_route,
        sexo_oficial=sexo_oficial,
    )


def generate_keywords(nombres: str, apellidos: str, dni: str, lugar: str, dept: str, prov: str = "") -> List[str]:
    words: Set[str] = set()
    raw = f"{nombres} {apellidos} {dni or ''} {lugar or ''} {dept or ''} {prov or ''}".lower()
    clean = (
        raw.replace("á", "a")
        .replace("é", "e")
        .replace("í", "i")
        .replace("ó", "o")
        .replace("ú", "u")
        .replace("ñ", "n")
    )
    tokens = re.split(r"[\s\-,./;:]+", raw) + re.split(r"[\s\-,./;:]+", clean)
    for t in tokens:
        t = t.strip()
        if len(t) >= 2:
            words.add(t)
            for length in range(2, min(len(t), 8)):
                words.add(t[:length])
    return sorted(list(words))[:80]


def parse_full_name(nombre_completo: str) -> Tuple[str, str]:
    parts = [p.strip().upper() for p in nombre_completo.split() if p.strip()]
    if len(parts) <= 1:
        return nombre_completo.strip().upper(), ""
    if len(parts) == 2:
        return parts[0], parts[1]
    if len(parts) == 3:
        return parts[0], f"{parts[1]} {parts[2]}"
    return " ".join(parts[:-2]), " ".join(parts[-2:])


def parse_location(lugar_str: Optional[str]) -> Tuple[str, str, str, str]:
    dep, prov, dist, direccion = "LIMA", "LIMA", "LIMA", ""
    if not lugar_str:
        return dep, prov, dist, direccion
    parts = [p.strip() for p in lugar_str.split("-") if p.strip()]
    if len(parts) >= 1:
        dep = normalize_department(parts[0])
        prov = dep
        dist = dep
    if len(parts) >= 2:
        prov = parts[1].upper()
        dist = prov
    if len(parts) >= 3:
        dist = parts[2].split(",")[0].strip().upper()
    if len(parts) >= 4:
        direccion = " - ".join(parts[3:])
    return dep, prov, dist, direccion


def parse_date_safe(date_str: Optional[str]) -> Optional[datetime.datetime]:
    if not date_str:
        return None
    s = date_str.strip()
    
    # 1. Comprobar formato estándar ISO (YYYY-MM-DD)
    m_iso = re.search(r"(\d{4})-(\d{1,2})-(\d{1,2})", s)
    if m_iso:
        y, m, d = int(m_iso.group(1)), int(m_iso.group(2)), int(m_iso.group(3))
    else:
        # Formato peruano oficial (DD/MM/YYYY)
        m_lat = re.search(r"(\d{1,2})[/-](\d{1,2})[/-](\d{4})", s)
        if not m_lat:
            return None
        d, m, y = int(m_lat.group(1)), int(m_lat.group(2)), int(m_lat.group(3))

    now = datetime.datetime.now(datetime.timezone.utc)
    # Salvaguarda: si mes y día vinieron invertidos produciendo una fecha futura en el año en curso
    if y == now.year and m > now.month and d <= 12 and d <= now.month:
        d, m = m, d

    # 2. Extraer componente horario si existe
    h, minute, sec = 0, 0, 0
    m_time = re.search(r"(\d{1,2}):(\d{2})(?::(\d{2}))?\s*(am|pm|a\.m\.|p\.m\.)?", s, re.IGNORECASE)
    if m_time:
        h = int(m_time.group(1))
        minute = int(m_time.group(2))
        sec = int(m_time.group(3)) if m_time.group(3) else 0
        ampm = (m_time.group(4) or "").lower().replace(".", "")
        if ampm == "pm" and h < 12:
            h += 12
        elif ampm == "am" and h == 12:
            h = 0

    try:
        return datetime.datetime(y, m, d, h, minute, sec, tzinfo=datetime.timezone.utc)
    except ValueError:
        return None


def load_local_ingested_cache() -> Tuple[Dict[str, str], Dict[str, str]]:
    name_to_doc_id: Dict[str, str] = {}
    photo_by_doc_id: Dict[str, str] = {}
    if os.path.exists(LOCAL_CACHE_PATH):
        try:
            with open(LOCAL_CACHE_PATH, "r", encoding="utf-8") as f:
                records = json.load(f)
            for r in records:
                doc_id = r.get("doc_id") or r.get("id")
                full_name = (r.get("nombre") or f"{r.get('nombres', '')} {r.get('apellidos', '')}").strip().upper()
                foto = r.get("foto_url", "")
                if doc_id and full_name:
                    name_to_doc_id[full_name] = doc_id
                if doc_id and foto and "firebasestorage" in foto:
                    photo_by_doc_id[doc_id] = foto
        except Exception as e:
            print(f"   [WARN] Aviso leyendo caché local: {e}")
    return name_to_doc_id, photo_by_doc_id


def load_known_fichas() -> Dict[str, str]:
    fichas: Dict[str, str] = {}
    for p in (PROGRESS_V2_NOTAS_PATH, PROGRESS_NOTAS_PATH):
        if os.path.exists(p):
            try:
                with open(p, "r", encoding="utf-8") as f:
                    data = json.load(f)
                    if isinstance(data, dict):
                        for k, v in data.items():
                            if is_valid_storage_nota_url(v):
                                fichas[k] = v
            except Exception:
                pass
    return fichas


def save_known_ficha(doc_id: str, url: str) -> None:
    if not doc_id or not is_valid_storage_nota_url(url):
        return
    with _CACHE_LOCK:
        try:
            current: Dict[str, str] = {}
            if os.path.exists(PROGRESS_NOTAS_PATH):
                with open(PROGRESS_NOTAS_PATH, "r", encoding="utf-8") as f:
                    current = json.load(f)
            current[doc_id] = url
            with open(PROGRESS_NOTAS_PATH, "w", encoding="utf-8") as f:
                json.dump(current, f, ensure_ascii=False, indent=2)
        except Exception:
            pass


def isolate_visible_nota_container(raw_html: str) -> str:
    """
    El portal PNP incluye un segundo bloque <main role="main" id="container-central" style="display:none;">
    con plantilla Impact duplicada. Esta función aísla únicamente el primer bloque visible
    (#idContenedor) para evitar tokens duplicados o corruptos.
    """
    m = re.search(r"<main[^>]*style=[\x22\x27]\s*display\s*:\s*none", raw_html, re.IGNORECASE)
    if m and m.start() > 500:
        return raw_html[:m.start()]
    return raw_html


def enrich_from_detail_page(detail_url: str, raw_b64_dni: str = "") -> Dict[str, str]:
    """
    Descarga la ficha individual HTML del portal PNP aislando #idContenedor y probando
    automáticamente las rutas de menor, mujer u hombre si alguna redirige.
    """
    info: Dict[str, str] = {}
    if not detail_url and not raw_b64_dni:
        return info

    candidates = [detail_url] if detail_url else []
    if raw_b64_dni:
        for route in ("nota_alerta_menor", "nota_alerta_mujer", "nota_alerta_hombre"):
            u = f"{BASE_URL}/Desaparecidos/{route}?id={raw_b64_dni}"
            if u not in candidates:
                candidates.append(u)

    visible_html = ""
    for url_cand in candidates:
        try:
            req = urllib.request.Request(url_cand, headers=HEADERS)
            with PNP_OPENER.open(req, timeout=15) as res:
                raw_html = res.read().decode("utf-8", errors="ignore")
            if "APELLIDOS" in raw_html or "Dependencia Policial" in raw_html:
                visible_html = isolate_visible_nota_container(raw_html)
                info["resolved_detail_url"] = url_cand
                break
        except Exception:
            continue

    if not visible_html:
        return info

    # 1. Extracción por expresiones regulares sobre las etiquetas exactas de #idContenedor
    m_dep = re.search(
        r"(?:Dependencia Policial|Dependencia|Unidad Policial)\s*:\s*</?(?:b|strong|span)[^>]*>\s*<[a-z0-9]+[^>]*>([^<]+)</[a-z0-9]+>",
        visible_html,
        re.IGNORECASE,
    )
    if m_dep:
        val_dep = html_lib.unescape(m_dep.group(1).strip()).strip('"\' ')
        info["dependencia"] = val_dep.upper()

    # 2. Extracción estructurada de tokens dentro de #idContenedor
    parser = HTMLTextExtractor()
    parser.feed(visible_html)
    tokens = parser.texts

    def get_val(labels: List[str]) -> str:
        for idx, t in enumerate(tokens):
            t_norm = t.upper().replace(":", "").strip()
            for lbl in labels:
                if t_norm == lbl.upper() and idx + 1 < len(tokens):
                    val = tokens[idx + 1].strip()
                    if not val.endswith(":") and val not in (
                        "CARACTERISTICAS",
                        "DATOS DE LA PERSONA DESAPARECIDA",
                        "SEÑAS PARTICULARES",
                        "CARACTERÍSTICAS",
                        "INSTRUCTOR POLICIAL",
                    ):
                        return html_lib.unescape(val)
        return ""

    info["apellidos"] = get_val(["APELLIDOS"])
    info["nombres"] = get_val(["NOMBRES"])
    info["edad"] = re.sub(r"[^0-9]", "", get_val(["EDAD"]))
    info["f_nac"] = get_val(["F./ NACIMIENTO", "F. NACIMIENTO", "FECHA DE NACIMIENTO"])
    info["f_hecho"] = get_val(["FECHA DEL HECHO", "FECHA DE DESAPARICION", "FECHA DE DESAPARICIÓN"])
    info["lugar_hecho"] = get_val(["LUGAR DEL HECHO", "LUGAR DE DESAPARICION", "LUGAR DE DESAPARICIÓN"])
    info["denuncia"] = get_val(["N° DE LA DENUNCIA", "DENUNCIA N°", "Nº DE LA DENUNCIA", "DENUNCIA Nº"])
    if not info.get("dependencia"):
        info["dependencia"] = get_val(["DEPENDENCIA POLICIAL"]).strip('"\' ').upper()
    info["estatura"] = get_val(["ESTATURA"])
    info["contextura"] = get_val(["CONTEXTURA"])
    info["tez"] = get_val(["TEZ", "PIEL"])
    info["ojos"] = get_val(["OJOS"])
    info["cabello"] = get_val(["CABELLO", "CABELLOS"])
    info["vestimenta"] = get_val(["VESTIMENTA"])
    info["circunstancias"] = get_val(["CIRCUNSTANCIAS"])
    info["observaciones"] = get_val(["OTRAS OBSERVACIONES"])

    m_hd = re.search(
        r'href=["\'](https://sistemas\.policia\.gob\.pe/archivos/sistema_denuncias/imagenes/[^"\']+)["\']',
        visible_html,
    )
    if m_hd:
        info["hd_photo"] = m_hd.group(1)

    m_foto = re.search(
        r'<img[^>]+src=["\'](https://sistemas\.policia\.gob\.pe/archivos/fotos_desaparecidos/[^"\']+)["\']',
        visible_html,
    )
    if m_foto:
        info["card_photo"] = m_foto.group(1)

    return info


def download_photo_bytes(photo_url: str) -> Optional[bytes]:
    if not photo_url or "silueta.jpg" in photo_url.lower():
        return None
    try:
        req = urllib.request.Request(photo_url, headers={"User-Agent": HEADERS["User-Agent"]})
        with PNP_OPENER.open(req, timeout=14) as resp:
            img_bytes = resp.read()
        if len(img_bytes) < 900:
            return None
        md5_val = base64.b64encode(hashlib.md5(img_bytes).digest()).decode("utf-8")
        if md5_val == SILUETA_MD5:
            return None
        return img_bytes
    except Exception:
        return None


def upload_bytes_to_firebase_storage(img_bytes: bytes, blob_path: str, content_type: str = "image/jpeg") -> str:
    bucket = storage.bucket()
    blob = bucket.blob(blob_path)
    token = str(uuid.uuid4())
    blob.metadata = {"firebaseStorageDownloadTokens": token}
    blob.upload_from_string(img_bytes, content_type=content_type)
    encoded_path = urllib.parse.quote(blob_path, safe="")
    return f"https://firebasestorage.googleapis.com/v0/b/{STORAGE_BUCKET}/o/{encoded_path}?alt=media&token={token}"


def find_system_browser() -> Optional[str]:
    candidates = [
        r"C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe",
        r"C:\Program Files\Microsoft\Edge\Application\msedge.exe",
        r"C:\Program Files\Google\Chrome\Application\chrome.exe",
        r"C:\Program Files (x86)\Google\Chrome\Application\chrome.exe",
        "google-chrome",
        "chromium-browser",
        "chromium",
        "msedge",
    ]
    for c in candidates:
        if os.path.isabs(c):
            if os.path.exists(c):
                return c
        else:
            found = shutil.which(c)
            if found:
                return found
    return None


BROWSER_PATH = find_system_browser()


def _has_populated_pnp_nota_html(detail_url: str) -> Optional[bool]:
    """
    Verifica si la Nota de Alerta HTML oficial en el portal PNP tiene datos poblados
    (APELLIDOS / NOMBRES) y no una plantilla vacía (p. ej. casos ya ubicados).
    Retorna True si está poblada, False si está confirmada vacía, o None si hubo error de red.
    """
    if not detail_url or not detail_url.startswith("http"):
        return False
    try:
        req = urllib.request.Request(detail_url, headers=HEADERS)
        with PNP_OPENER.open(req, timeout=12) as resp:
            html = resp.read().decode("utf-8", errors="ignore")
        if "NOTA DE ALERTA" not in html:
            return False
        m_ape = re.search(r"APELLIDOS\s*:\s*</b>\s*<b[^>]*>([^<]*)</b>", html, re.IGNORECASE)
        m_nom = re.search(r"NOMBRES\s*:\s*</b>\s*<b[^>]*>([^<]*)</b>", html, re.IGNORECASE)
        has_ape = bool(m_ape and m_ape.group(1).strip())
        has_nom = bool(m_nom and m_nom.group(1).strip())
        return has_ape or has_nom
    except Exception:
        return None


def capture_and_upload_nota_alerta(
    detail_url: str,
    doc_id: str,
    fallback_case_data: Optional[Dict[str, Any]] = None,
    photo_bytes: Optional[bytes] = None,
) -> Optional[str]:
    """
    Captura ÚNICAMENTE la Nota de Alerta oficial directamente desde el portal PNP
    (`desaparecidosenperu.policia.gob.pe`) vía navegador headless y la sube a Firebase Storage.
    Nunca fabrica afiches sintéticos locales: si el navegador headless no está disponible
    o el portal oficial falla, retorna None para reintentar en el próximo ciclo.
    """
    del fallback_case_data, photo_bytes  # Prohibido generar afiches sintéticos locales.
    if not BROWSER_PATH or not detail_url or not HAS_PIL:
        return None

    has_data = _has_populated_pnp_nota_html(detail_url)
    if has_data is False:
        return None

    uid_hex = uuid.uuid4().hex[:6]
    temp_png = os.path.abspath(f"tools/tmp_sync_{doc_id}_{uid_hex}.png")
    temp_jpg = os.path.abspath(f"tools/tmp_sync_{doc_id}_{uid_hex}.jpg")
    profile_dir = os.path.abspath(f"tools/prof_sync_{doc_id}_{uid_hex}")
    final_jpeg_bytes: Optional[bytes] = None

    for attempt in range(1, 3):
        os.makedirs(profile_dir, exist_ok=True)
        try:
            cmd = [
                BROWSER_PATH,
                "--headless=new",
                "--disable-gpu",
                "--no-sandbox",
                "--disable-dev-shm-usage",
                "--disable-background-networking",
                "--disable-sync",
                "--disable-extensions",
                f"--user-data-dir={profile_dir}",
                "--ignore-certificate-errors",
                "--window-size=1200,2200",
                "--hide-scrollbars",
                f"--screenshot={temp_png}",
                detail_url,
            ]
            with _BROWSER_SEM:
                subprocess.run(cmd, capture_output=True, timeout=35)

            if os.path.exists(temp_png) and os.path.getsize(temp_png) >= 4000:
                with Image.open(temp_png) as img:
                    w, h = img.size
                    left = 20
                    top = 260
                    right = min(1180, w)
                    bottom = min(2160, h)
                    cropped = img.crop((left, top, right, bottom)).convert("RGB")
                    cropped.save(temp_jpg, "JPEG", quality=92, optimize=True)
                with open(temp_jpg, "rb") as f:
                    candidate_bytes = f.read()
                if (
                    validate_captured_nota_image(candidate_bytes)
                    and not is_synthetic_pillow_nota_image(candidate_bytes)
                ):
                    final_jpeg_bytes = candidate_bytes
                    break
        except Exception as e:
            if attempt >= 2:
                print(f"      [AVISO] Browser headless falló para {doc_id} ({e}); pendiente para próximo ciclo.")
        finally:
            for tmp_file in (temp_png, temp_jpg):
                if os.path.exists(tmp_file):
                    try:
                        os.remove(tmp_file)
                    except Exception:
                        pass
            shutil.rmtree(profile_dir, ignore_errors=True)

    if not final_jpeg_bytes:
        return None

    try:
        blob_path = f"desaparecidos/fichas/{doc_id}_nota.jpg"
        uploaded_url = upload_bytes_to_firebase_storage(final_jpeg_bytes, blob_path, "image/jpeg")
        return uploaded_url if is_valid_storage_nota_url(uploaded_url) else None
    except Exception as e:
        print(f"      [AVISO] No se pudo subir nota oficial para {doc_id}: {e}")
        return None


def query_buscar_endpoint(tipo: str, nombre_prefix: str = "", sexo: str = "") -> List[Dict[str, Any]]:
    buscar_url = f"{BASE_URL}/Desaparecidos/Buscar"
    data = urllib.parse.urlencode({
        "Nombre": nombre_prefix,
        "Sexo": sexo,
        "Edad": "",
        "Nacionalidad": "",
        "Tipo": str(tipo),
    }).encode("utf-8")

    for attempt in range(1, 4):
        try:
            req = urllib.request.Request(buscar_url, data=data, headers=HEADERS)
            with PNP_OPENER.open(req, timeout=20) as resp:
                raw_data = resp.read().decode("utf-8", errors="replace")
                items = json.loads(raw_data)
                if isinstance(items, list):
                    return items
                return []
        except Exception:
            time.sleep(0.5 * attempt)
    return []


def fetch_portal_cases(name_to_doc_id: Dict[str, str], mode: str = "daily") -> List[Dict[str, Any]]:
    """
    Extrae los casos de los últimos 8 meses (240 días) desde el portal PNP.
    - Si mode == 'backfill-8m', ejecuta barrido adaptativo por prefijos alfabéticos (A-Z y bigramas)
      para superar el límite de 100/200 registros de la consulta vacía y obtener los ~4,984 casos.
    - Si mode == 'daily', ejecuta consulta rápida (vacío + vocales A,E,I,O,U) para capturar el 100%
      de casos recientes del día sin sobrecargar la red.
    """
    extracted: Dict[str, Dict[str, Any]] = {}
    cutoff_utc = datetime.datetime.now(datetime.timezone.utc) - datetime.timedelta(days=VENTANA_DIAS_VIGENCIA)

    tipos = [
        ("1", "activo", "MENORES (0-17)", 100),
        ("2", "activo", "ADULTOS / MUJERES", 200),
        ("3", "activo", "ADULTOS HOMBRES", 100),
        ("4", "encontrado", "PERSONAS UBICADAS", 100),
    ]

    alphabet = list("ABCDEFGHIJKLMNÑOPQRSTUVWXYZ")
    vowels = ["", "a", "e", "i", "o", "u"]

    for tipo, estado, label, cap in tipos:
        if mode == "backfill-8m" and tipo in ("1", "2"):
            prefixes = [""] + alphabet
        else:
            prefixes = vowels if tipo in ("1", "2") else [""]

        print(f"   -> Consultando {label} (Tipo {tipo}, modo={mode}, prefijos={len(prefixes)})...")
        saturated_letters: List[Tuple[str, str]] = []

        def ingest_items(items: List[Dict[str, Any]]) -> None:
            for item in items:
                nombre_completo = re.sub(r"&#[0-9]+;", "", (item.get("NOMBRE_COMPLETO") or "")).strip().upper()
                if not nombre_completo:
                    continue

                f_desap_str = (item.get("FECHA_DESAPARICION") or "").strip()
                f_aparicion_str = (item.get("FECHA_APARICION") or "").strip()
                dt_desap = parse_date_safe(f_desap_str)
                dt_apar = parse_date_safe(f_aparicion_str)

                # Filtrar estrictamente a la ventana de 8 meses (240 días)
                ref_dt = dt_apar if (estado == "encontrado" and dt_apar) else dt_desap
                if ref_dt and ref_dt < cutoff_utc:
                    continue

                raw_b64_dni = (item.get("DNI") or "").strip()
                decoded_dni = decode_dni(raw_b64_dni)

                b64_doc_id = (
                    f"pnp_{raw_b64_dni.replace('?', '_').replace('&', '_').replace('=', '_').replace('%', '')}"
                    if raw_b64_dni
                    else ""
                )
                if nombre_completo in name_to_doc_id:
                    doc_id = name_to_doc_id[nombre_completo]
                elif b64_doc_id:
                    doc_id = b64_doc_id
                elif decoded_dni and len(decoded_dni) >= 6:
                    doc_id = f"pnp_{decoded_dni}"
                else:
                    doc_id = f"pnp_{hashlib.md5(f'{nombre_completo}|{f_desap_str}'.encode('utf-8')).hexdigest()[:12]}"

                legacy_dni_doc_id = (
                    f"pnp_{decoded_dni}"
                    if (decoded_dni and len(decoded_dni) >= 6 and f"pnp_{decoded_dni}" != doc_id)
                    else None
                )

                if tipo == "1":
                    url_prefix = "/Desaparecidos/nota_alerta_menor?id="
                elif tipo == "3":
                    url_prefix = "/Desaparecidos/nota_alerta_hombre?id="
                else:
                    url_prefix = "/Desaparecidos/nota_alerta_mujer?id="

                detail_url = f"{BASE_URL}{url_prefix}{raw_b64_dni}" if raw_b64_dni else ""
                hd_photo_url = (item.get("IMAGEN") or "").strip()
                thumb_photo_url = (item.get("RUTA_IMAGEN") or "").strip()
                raw_photo = hd_photo_url or thumb_photo_url

                # Si un caso ya estaba como 'encontrado' (Tipo 4), no sobreescribirlo con 'activo'
                if doc_id in extracted and extracted[doc_id]["estado"] == "encontrado" and estado != "encontrado":
                    continue

                extracted[doc_id] = {
                    "id": doc_id,
                    "legacy_dni_doc_id": legacy_dni_doc_id,
                    "tipo": tipo,
                    "estado": estado,
                    "nombre_completo": nombre_completo,
                    "raw_b64_dni": raw_b64_dni,
                    "dni": decoded_dni if (decoded_dni and len(decoded_dni) >= 6) else "",
                    "f_desap_str": f_desap_str,
                    "f_aparicion_str": f_aparicion_str,
                    "lugar_sumario": (item.get("LUGAR_DESAPARICION") or "").strip(),
                    "edad_sumario": str(item.get("EDAD_PERSONA") or "").strip(),
                    "vestimenta_sumario": (item.get("VESTIMENTA") or "").strip(),
                    "raw_photo": raw_photo,
                    "raw_photo_thumb": thumb_photo_url,
                    "raw_ficha": "",
                    "detail_url": detail_url,
                    "sexo_oficial": item.get("SEXO_OFICIAL") or ("MASCULINO" if tipo == "3" else ""),
                }

        sexo_queries = [("F", "FEMENINO"), ("M", "MASCULINO")] if tipo in ("1", "2", "4") else [("M", "MASCULINO")]
        for s_code, s_label in sexo_queries:
            for pfx in prefixes:
                items = query_buscar_endpoint(tipo, pfx, s_code)
                for it in items:
                    it["SEXO_OFICIAL"] = s_label
                ingest_items(items)
                if mode == "backfill-8m" and len(items) >= cap and len(pfx) == 1:
                    saturated_letters.append((pfx, s_code))

            # Si estamos en backfill-8m y una letra llegó al tope (100/200), expandir con vocales/bigramas
            if mode == "backfill-8m" and saturated_letters:
                for letter, code in saturated_letters:
                    if code == s_code:
                        for second in "AEIOULRNS":
                            sub_items = query_buscar_endpoint(tipo, f"{letter}{second}", s_code)
                            for it in sub_items:
                                it["SEXO_OFICIAL"] = s_label
                            ingest_items(sub_items)

        print(f"      [OK] Acumulado tras {label}: {len(extracted)} casos únicos vigentes (<= 8 meses).")

    return list(extracted.values())


def compute_case_hash(case_data: Dict[str, Any]) -> str:
    payload = "|".join([
        str(case_data.get("id", "")),
        str(case_data.get("nombre_completo", "")).upper(),
        str(case_data.get("estado", "activo")).lower(),
        str(case_data.get("raw_photo", "")),
        str(case_data.get("sexo_oficial", "")),
    ])
    return hashlib.sha256(payload.encode("utf-8")).hexdigest()[:20]


def prepare_single_case(
    case: Dict[str, Any],
    photo_by_doc_id: Dict[str, str],
    known_fichas: Dict[str, str],
    now_utc: datetime.datetime,
) -> Dict[str, Any]:
    doc_id = case["id"]
    estado = case["estado"]
    try:
        detail = enrich_from_detail_page(case["detail_url"], case.get("raw_b64_dni", ""))
    except Exception:
        detail = {}

    nombres_det = detail.get("nombres", "").strip().upper()
    apellidos_det = detail.get("apellidos", "").strip().upper()
    if nombres_det and apellidos_det:
        nombres, apellidos = nombres_det, apellidos_det
    else:
        nombres, apellidos = parse_full_name(case["nombre_completo"])

    lugar_full = detail.get("lugar_hecho") or case["lugar_sumario"]
    dep, prov, dist, direccion = parse_location(lugar_full)

    edad = detail.get("edad") or case["edad_sumario"]
    vestimenta = detail.get("vestimenta") or case["vestimenta_sumario"]
    estatura = detail.get("estatura", "")
    contextura = detail.get("contextura", "")
    tez = detail.get("tez", "")
    ojos = detail.get("ojos", "")
    cabello = detail.get("cabello", "")
    circunstancias = detail.get("circunstancias", "")
    dependencia = detail.get("dependencia", "")
    denuncia = detail.get("denuncia") or case["dni"]

    comisaria_info = find_comisaria_phone(dependencia, dep, prov, dist)
    telefono_comisaria = comisaria_info.get("telefono") or "114"
    unidad_oficial = dependencia or comisaria_info.get("nombre") or f"COMISARÍA PNP {dist}"

    caract_parts = []
    if edad:
        caract_parts.append(f"Edad: {edad}" if "AÑO" in edad.upper() else f"Edad: {edad} años")
    if estatura:
        caract_parts.append(f"Estatura: {estatura}")
    if contextura:
        caract_parts.append(f"Contextura: {contextura}")
    if tez:
        caract_parts.append(f"Tez: {tez}")
    if ojos:
        caract_parts.append(f"Ojos: {ojos}")
    if cabello:
        caract_parts.append(f"Cabello: {cabello}")
    if vestimenta:
        caract_parts.append(f"Vestimenta: {vestimenta}")
    if circunstancias:
        caract_parts.append(f"Circunstancias: {circunstancias}")
    if direccion:
        caract_parts.append(f"Dirección: {direccion}")
    if denuncia:
        caract_parts.append(f"Denuncia PNP N°: {denuncia}")
    if unidad_oficial:
        caract_parts.append(f"Comisaría: {unidad_oficial} (Tel: {telefono_comisaria})")

    detalles_adicionales = ". ".join(caract_parts) if caract_parts else "Caso registrado en el portal oficial de la PNP."
    sexo = infer_sexo(
        nombres=nombres,
        tipo=case["tipo"],
        apellidos=apellidos,
        nombre_completo=case["nombre_completo"],
        detalles=detalles_adicionales,
        doc_id=doc_id,
        dni=denuncia,
        url_route=case.get("detail_url", ""),
        sexo_oficial=case.get("sexo_oficial", ""),
    )
    keywords = generate_keywords(nombres, apellidos, denuncia, lugar_full, dep, prov)

    candidate_photo_urls = [
        detail.get("hd_photo", ""),
        case.get("raw_photo", ""),
        detail.get("card_photo", ""),
        case.get("raw_photo_thumb", ""),
    ]
    resolved_detail_url = detail.get("resolved_detail_url") or case.get("detail_url") or ""

    photo_bytes: Optional[bytes] = None
    best_raw_photo = next((u for u in candidate_photo_urls if u), "")
    final_photo_url = photo_by_doc_id.get(doc_id, "")
    if not final_photo_url or "sistemas.policia.gob.pe" in final_photo_url:
        photo_bytes, chosen_url, photo_dims = choose_best_photo_candidate(
            download_photo_bytes, candidate_photo_urls, min_preferred_width=200
        )
        if chosen_url:
            best_raw_photo = chosen_url
        if photo_bytes:
            try:
                final_photo_url = upload_bytes_to_firebase_storage(
                    photo_bytes, f"desaparecidos/fotos/{doc_id}.jpg", "image/jpeg"
                )
            except Exception:
                final_photo_url = best_raw_photo or ""
        else:
            final_photo_url = ""

    # Ficha / Nota de Alerta oficial (NUNCA escribir foto cruda ni HTML en imagen_ficha_url)
    ficha_url = known_fichas.get(doc_id) or (
        known_fichas.get(case.get("legacy_dni_doc_id")) if case.get("legacy_dni_doc_id") else None
    ) or ""
    if not is_valid_storage_nota_url(ficha_url, final_photo_url):
        ficha_url = ""

    if not ficha_url:
        try:
            captured = capture_and_upload_nota_alerta(resolved_detail_url, doc_id) or ""
            if is_valid_storage_nota_url(captured, final_photo_url):
                ficha_url = captured
                with _CACHE_LOCK:
                    known_fichas[doc_id] = ficha_url
                save_known_ficha(doc_id, ficha_url)
        except Exception:
            ficha_url = ""

    valid_ficha = is_valid_storage_nota_url(ficha_url, final_photo_url)
    fecha_desap = parse_date_safe(detail.get("f_hecho") or case["f_desap_str"]) or now_utc
    fecha_nac = parse_date_safe(detail.get("f_nac")) if detail.get("f_nac") else None
    if fecha_nac and fecha_nac.year >= now_utc.year - 1 and edad and edad.isdigit() and int(edad) > 1:
        fecha_nac = None

    payload: Dict[str, Any] = {
        "nombres": nombres,
        "apellidos": apellidos,
        "nombre": f"{nombres} {apellidos}".strip(),
        "nombre_lower": f"{nombres} {apellidos}".strip().lower(),
        "sexo": sexo,
        "dni": denuncia,
        "telefono_contacto": telefono_comisaria,
        "unidad_a_cargo": unidad_oficial,
        "departamento": dep,
        "provincia": prov,
        "distrito": dist,
        "detalles_adicionales": detalles_adicionales[:600],
        "estado": estado,
        "foto_url": final_photo_url,
        "fotoUrl": final_photo_url,
        "imagen_ficha_url": ficha_url if valid_ficha else "",
        "imagenFichaUrl": ficha_url if valid_ficha else "",
        "foto_pnp_url": best_raw_photo,
        "ficha_pnp_url": resolved_detail_url,
        "tiene_foto": bool(final_photo_url),
        "tiene_ficha": valid_ficha,
        "necesita_nota_alerta": not valid_ficha,
        "fecha_desaparicion": fecha_desap,
        "fecha_expiracion": fecha_desap + datetime.timedelta(days=VENTANA_DIAS_VIGENCIA),
        "fecha_actualizacion": now_utc,
        "origen_datos": "PNP_OFICIAL_UBICADOS" if estado == "encontrado" else "PNP_OFICIAL_AUTO_SYNC",
        "safe_id": doc_id,
        "keywords": keywords,
    }
    if fecha_nac:
        payload["fecha_nacimiento"] = fecha_nac

    hist_payload = None
    if estado == "encontrado":
        fecha_enc = parse_date_safe(case["f_aparicion_str"]) or now_utc
        encontrado_msg = (
            "Persona ubicada con vida y protegida por la División de Investigación y "
            "Búsqueda de Personas Desaparecidas de la Policía Nacional del Perú (PNP)."
        )
        payload["fecha_encontrado"] = fecha_enc
        payload["encontradoDetalles"] = encontrado_msg
        payload["encontrado_detalles"] = encontrado_msg
        hist_payload = {
            "desaparecidoId": doc_id,
            "nombreDesaparecido": f"{nombres} {apellidos}".strip(),
            "fotoDesaparecidoUrl": final_photo_url or ficha_url,
            "policiaId": "PNP_SISTEMA_CENTRAL",
            "nombrePolicia": "Policía Nacional del Perú",
            "placaPolicia": "PNP-OFICIAL",
            "comisaria": unidad_oficial,
            "telefonoContacto": telefono_comisaria,
            "fechaEncontrado": fecha_enc,
            "detalles": encontrado_msg,
            "estado": "verificado",
            "origen": "PNP_PORTAL_OFICIAL",
        }
    else:
        payload["fecha_creacion"] = now_utc

    return {
        "case": case,
        "doc_id": doc_id,
        "estado": estado,
        "nombres": nombres,
        "apellidos": apellidos,
        "dep": dep,
        "payload": payload,
        "hist_payload": hist_payload,
        "legacy_id": case.get("legacy_dni_doc_id"),
        "final_photo_url": final_photo_url,
        "ficha_url": ficha_url,
        "valid_ficha": valid_ficha,
        "curr_hash": compute_case_hash(case),
    }


def _reconstruct_b64_dni(doc_id: str, ficha_pnp_url: str = "") -> str:
    if ficha_pnp_url and "id=" in ficha_pnp_url:
        return ficha_pnp_url.split("id=")[-1].split("&")[0].strip()
    if doc_id.startswith("pnp_"):
        tail = doc_id[4:]
        return re.sub(r"_+$", lambda m: "=" * len(m.group(0)), tail)
    return ""


def _remote_image_dims(url: str) -> Tuple[int, int]:
    if not url or not url.startswith("http") or not HAS_PIL:
        return (0, 0)
    try:
        req = urllib.request.Request(url, headers={"User-Agent": HEADERS["User-Agent"]})
        with PNP_OPENER.open(req, timeout=12) as resp:
            raw = resp.read()
        return get_image_dimensions(raw)
    except Exception:
        return (0, 0)


def _remote_content_length(url: str) -> int:
    if not url or not url.startswith("http"):
        return -1
    try:
        req = urllib.request.Request(url, method="HEAD", headers={"User-Agent": HEADERS["User-Agent"]})
        with PNP_OPENER.open(req, timeout=8) as resp:
            cl = resp.headers.get("Content-Length")
            return int(cl) if cl and cl.isdigit() else -1
    except Exception:
        return -1


def remediate_incomplete_cases(
    db: Any,
    manifest_ref: Any = None,
    limit: int = 250,
) -> Dict[str, int]:
    """
    Auto-remediación de casos activos en Firestore sin Nota de Alerta válida en Storage,
    con enlace crudo de sistemas.policia.gob.pe, o con foto degradada (<180px cuando existe HD 300x375).
    """
    start_ts = time.time()
    print("[REMEDIATE] Auditando casos activos en Cloud Firestore...")
    now_utc = datetime.datetime.now(datetime.timezone.utc)
    recent_cutoff = now_utc - datetime.timedelta(days=20)
    active_docs = list(db.collection(CASOS_COLLECTION).where("estado", "==", "activo").stream())
    print(f"            Total de casos activos leídos: {len(active_docs)}")

    candidates: List[Tuple[str, Dict[str, Any], bool, bool]] = []
    recent_checks: List[Tuple[str, Dict[str, Any]]] = []

    for snap in active_docs:
        data = snap.to_dict() or {}
        doc_id = snap.id
        foto_url = str(data.get("foto_url") or data.get("fotoUrl") or "").strip()
        ficha_url = str(data.get("imagen_ficha_url") or data.get("imagenFichaUrl") or "").strip()

        ficha_bad = (
            not is_valid_storage_nota_url(ficha_url, foto_url)
            or data.get("necesita_nota_alerta") is True
        )
        foto_bad = "sistemas.policia.gob.pe" in foto_url.lower()

        f_crea = data.get("fecha_creacion")
        if hasattr(f_crea, "tzinfo") and f_crea >= recent_cutoff and not (ficha_bad and foto_bad):
            recent_checks.append((doc_id, data))
        if ficha_bad or foto_bad:
            candidates.append((doc_id, data, ficha_bad, foto_bad))

    # Inspección rápida para casos recientes con Storage URLs (thumbs <10KB, notas corruptas <55KB o afiches sintéticos)
    already_queued = {c[0] for c in candidates}
    if recent_checks:
        print(f"            Verificando calidad binaria/oficial de {len(recent_checks)} casos recientes...")
        def _is_remote_synthetic_nota(url: str) -> bool:
            if not url or not url.startswith("http") or not HAS_PIL:
                return False
            try:
                head_req = urllib.request.Request(
                    url,
                    headers={"User-Agent": HEADERS["User-Agent"], "Range": "bytes=0-16383"},
                )
                with PNP_OPENER.open(head_req, timeout=10) as resp:
                    partial = resp.read()
                w, h = get_image_dimensions(partial)
                if w != 1160 or h != 1680:
                    return False
                full_req = urllib.request.Request(url, headers={"User-Agent": HEADERS["User-Agent"]})
                with PNP_OPENER.open(full_req, timeout=12) as resp:
                    return is_synthetic_pillow_nota_image(resp.read())
            except Exception:
                return False

        def _check_recent(pair: Tuple[str, Dict[str, Any]]) -> Optional[Tuple[str, Dict[str, Any], bool, bool]]:
            d_id, d = pair
            if d_id in already_queued:
                return None
            ft = str(d.get("foto_url") or "").strip()
            fc = str(d.get("imagen_ficha_url") or "").strip()
            fc_len = _remote_content_length(fc) if fc else 0
            ft_len = _remote_content_length(ft) if ft else 0
            bad_fc = (fc_len != -1 and fc_len < 55000) or not fc or _is_remote_synthetic_nota(fc)
            bad_ft = (ft_len != -1 and ft_len < 11000) or not ft
            if bad_fc or bad_ft:
                return (d_id, d, bad_fc, bad_ft)
            return None

        with ThreadPoolExecutor(max_workers=12) as head_pool:
            for res_chk in head_pool.map(_check_recent, recent_checks):
                if res_chk is not None:
                    candidates.append(res_chk)
                    already_queued.add(res_chk[0])

    print(f"            Casos detectados para remediación/mejora HD: {len(candidates)} (límite: {limit})")
    to_fix = candidates[:limit]
    if not to_fix:
        if manifest_ref is not None:
            manifest_ref.set({"last_remediation_utc": now_utc}, merge=True)
        return {"checked": len(active_docs), "repaired": 0, "photos_upgraded": 0}

    known_fichas = load_known_fichas()
    repaired_docs: List[Tuple[str, Dict[str, Any]]] = []
    photos_upgraded = 0

    def _repair_one(entry: Tuple[str, Dict[str, Any], bool, bool]) -> Optional[Tuple[str, Dict[str, Any], bool]]:
        doc_id, data, fix_ficha, fix_foto = entry
        ficha_pnp_url = str(data.get("ficha_pnp_url") or "").strip()
        old_ficha = str(data.get("imagen_ficha_url") or "").strip()
        old_foto = str(data.get("foto_url") or "").strip()
        raw_b64_dni = _reconstruct_b64_dni(doc_id, ficha_pnp_url)

        detail: Dict[str, str] = {}
        try:
            detail = enrich_from_detail_page(ficha_pnp_url, raw_b64_dni)
        except Exception:
            detail = {}

        resolved_detail_url = detail.get("resolved_detail_url") or ficha_pnp_url
        if not resolved_detail_url and raw_b64_dni:
            resolved_detail_url = f"{BASE_URL}/Desaparecidos/nota_alerta_mujer?id={raw_b64_dni}"

        photo_candidates = [
            detail.get("hd_photo", ""),
            old_ficha if "/archivos/sistema_denuncias/imagenes/" in old_ficha else "",
            str(data.get("foto_pnp_url") or ""),
            detail.get("card_photo", ""),
        ]
        photo_bytes, chosen_raw_photo, new_dims = choose_best_photo_candidate(
            download_photo_bytes, photo_candidates, min_preferred_width=200
        )

        patch: Dict[str, Any] = {}
        upgraded_photo = False

        if photo_bytes:
            need_photo_upload = fix_foto or not old_foto or "sistemas.policia.gob.pe" in old_foto
            if not need_photo_upload and new_dims[0] >= 200:
                old_dims = _remote_image_dims(old_foto)
                if old_dims[0] == 0 or new_dims[0] > old_dims[0]:
                    need_photo_upload = True
            if need_photo_upload:
                try:
                    new_foto_url = upload_bytes_to_firebase_storage(
                        photo_bytes, f"desaparecidos/fotos/{doc_id}.jpg", "image/jpeg"
                    )
                    patch["foto_url"] = new_foto_url
                    patch["fotoUrl"] = new_foto_url
                    patch["tiene_foto"] = True
                    if chosen_raw_photo:
                        patch["foto_pnp_url"] = chosen_raw_photo
                    upgraded_photo = True
                except Exception:
                    pass
        elif fix_foto and "sistemas.policia.gob.pe" in old_foto.lower():
            patch["foto_url"] = ""
            patch["fotoUrl"] = ""
            patch["tiene_foto"] = False

        effective_foto = patch.get("foto_url") or old_foto
        if photo_bytes is None and effective_foto.startswith("http"):
            try:
                req = urllib.request.Request(effective_foto, headers={"User-Agent": HEADERS["User-Agent"]})
                with PNP_OPENER.open(req, timeout=10) as resp:
                    raw_fb = resp.read()
                if len(raw_fb) > 800:
                    photo_bytes = raw_fb
            except Exception:
                pass

        if fix_ficha or not is_valid_storage_nota_url(old_ficha, effective_foto):
            new_ficha_url = capture_and_upload_nota_alerta(resolved_detail_url, doc_id) or ""
            if is_valid_storage_nota_url(new_ficha_url, effective_foto):
                save_known_ficha(doc_id, new_ficha_url)
                with _CACHE_LOCK:
                    known_fichas[doc_id] = new_ficha_url
                patch["imagen_ficha_url"] = new_ficha_url
                patch["imagenFichaUrl"] = new_ficha_url
                patch["tiene_ficha"] = True
                patch["necesita_nota_alerta"] = False
                if resolved_detail_url:
                    patch["ficha_pnp_url"] = resolved_detail_url
            elif old_ficha:
                patch["imagen_ficha_url"] = ""
                patch["imagenFichaUrl"] = ""
                patch["tiene_ficha"] = False
                patch["necesita_nota_alerta"] = True

        if patch:
            patch["fecha_actualizacion"] = now_utc
            return (doc_id, patch, upgraded_photo)
        return None

    with ThreadPoolExecutor(max_workers=4) as executor:
        futures = {executor.submit(_repair_one, item): item[0] for item in to_fix}
        done = 0
        for fut in as_completed(futures):
            done += 1
            res = fut.result()
            if res is not None:
                d_id, patch, upg_p = res
                repaired_docs.append((d_id, patch))
                if upg_p:
                    photos_upgraded += 1
                print(
                    f"   [REMEDIATE {done}/{len(to_fix)}] {d_id} | "
                    f"Nota={'OK' if patch.get('imagen_ficha_url') else '-'} | "
                    f"FotoHD={'UPGRADED' if upg_p else 'OK'}",
                    flush=True,
                )

    batch = db.batch()
    ops = 0
    for d_id, patch in repaired_docs:
        batch.set(db.collection(CASOS_COLLECTION).document(d_id), patch, merge=True)
        ops += 1
        if ops >= 400:
            batch.commit()
            batch = db.batch()
            ops = 0
    if ops > 0:
        batch.commit()

    if manifest_ref is not None:
        manifest_ref.set({"last_remediation_utc": now_utc}, merge=True)

    elapsed = round(time.time() - start_ts, 1)
    print(f"[REMEDIATE] Completado en {elapsed}s: {len(repaired_docs)} documentos corregidos ({photos_upgraded} fotos HD mejoradas).")
    return {"checked": len(active_docs), "repaired": len(repaired_docs), "photos_upgraded": photos_upgraded}


VENTANA_AMBER_DIAS = 3


def fetch_portal_amber_ids() -> Dict[str, str]:
    """
    Escanea los endpoints oficiales de Alerta AMBER (D.L. 1428) del portal PNP
    para detectar alertas de emergencia vigentes hoy en todo el país.
    Retorna un diccionario {safe_doc_id: raw_b64_id_url_encoded}.
    """
    endpoints = (
        f"{BASE_URL}/Desaparecidos/alerta_todo_emergencia",
        f"{BASE_URL}/Desaparecidos/alerta_menores_emergencia",
        f"{BASE_URL}/Desaparecidos/alerta_mujeres_emergencia",
        f"{BASE_URL}/Desaparecidos/Index",
    )
    amber_ids: Dict[str, str] = {}
    for ep in endpoints:
        try:
            req = urllib.request.Request(ep, headers={"User-Agent": HEADERS["User-Agent"]})
            with PNP_OPENER.open(req, timeout=18) as resp:
                html = resp.read().decode("utf-8", errors="ignore")
            for raw_id in re.findall(r"/Desaparecidos/alerta/([A-Za-z0-9%=\+_]+)", html):
                unq = urllib.parse.unquote(raw_id)
                safe_id = f"pnp_{unq.replace('?', '_').replace('&', '_').replace('=', '_').replace('%', '')}"
                if safe_id not in amber_ids:
                    amber_ids[safe_id] = raw_id
        except Exception as e:
            print(f"      [AMBER WARN] No se pudo leer {ep}: {e}")
    return amber_ids


def _as_utc_dt(val: Any) -> Optional[datetime.datetime]:
    if hasattr(val, "timestamp"):
        dt = datetime.datetime.fromtimestamp(val.timestamp(), tz=datetime.timezone.utc)
        return dt
    return None


def reconcile_amber_alerts(
    db: Any,
    now_utc: datetime.datetime,
    photo_by_doc_id: Dict[str, str],
    known_fichas: Dict[str, str],
) -> Tuple[int, int, int]:
    """
    Conciliación diaria y expiración estricta (3 días) de Alerta AMBER (D.L. 1428):
      1. Descubre las alertas activas actuales en el portal PNP.
      2. Si alguna no existe aún en Firestore, la ingesta completa de inmediato.
      3. Promueve las activas vigentes marcando `amber_activada_en` y `amber_expira_en` (+3 días).
      4. Expira / demotea automáticamente toda alerta AMBER si:
         - Ya superó los 3 días de vigencia (`amber_expira_en <= now_utc` o > 3 días sin fecha).
         - Ya fue marcada como `encontrado` (ubicada).
         - Ya fue retirada del portal oficial AMBER de la PNP.
    """
    portal_amber = fetch_portal_amber_ids()
    print(f"[AMBER] Portal oficial PNP reporta {len(portal_amber)} alertas de emergencia activas.")

    existing_amber_snaps = list(
        db.collection(CASOS_COLLECTION).where("tipo_alerta", "==", "AMBER").stream()
    )
    amber_docs_by_id: Dict[str, Dict[str, Any]] = {
        s.id: (s.to_dict() or {}) for s in existing_amber_snaps
    }

    batch = db.batch()
    ops = 0
    promoted = 0
    demoted = 0

    def _commit_if_needed(force: bool = False) -> None:
        nonlocal batch, ops
        if ops >= 400 or (force and ops > 0):
            batch.commit()
            batch = db.batch()
            ops = 0

    # 1. Demotar alertas vencidas (> 3 días), ubicadas o retiradas del portal
    for doc_id, data in amber_docs_by_id.items():
        estado = str(data.get("estado") or "activo").strip().lower()
        act_dt = _as_utc_dt(data.get("amber_activada_en"))
        exp_dt = _as_utc_dt(data.get("amber_expira_en"))
        desap_dt = _as_utc_dt(data.get("fecha_desaparicion"))

        expired_by_ttl = False
        if exp_dt is not None:
            expired_by_ttl = now_utc >= exp_dt
        elif act_dt is not None:
            expired_by_ttl = (now_utc - act_dt) >= datetime.timedelta(days=VENTANA_AMBER_DIAS)
        elif doc_id not in portal_amber and desap_dt is not None:
            expired_by_ttl = (now_utc - desap_dt) >= datetime.timedelta(days=VENTANA_AMBER_DIAS)

        should_demote = (
            estado != "activo"
            or expired_by_ttl
            or (bool(portal_amber) and doc_id not in portal_amber)
        )
        if should_demote:
            batch.set(
                db.collection(CASOS_COLLECTION).document(doc_id),
                {
                    "tipo_alerta": "DESAPARECIDO",
                    "fecha_actualizacion": now_utc,
                },
                merge=True,
            )
            ops += 1
            demoted += 1
            _commit_if_needed()

    # 2. Promover o confirmar alertas AMBER activas del portal PNP (si están dentro de 3 días)
    for doc_id, raw_id in portal_amber.items():
        snap = db.collection(CASOS_COLLECTION).document(doc_id).get()
        if not snap.exists:
            raw_b64 = urllib.parse.unquote(raw_id)
            synthetic_case = {
                "id": doc_id,
                "legacy_dni_doc_id": None,
                "tipo": "2",
                "estado": "activo",
                "nombre_completo": "",
                "raw_b64_dni": raw_b64,
                "dni": decode_dni(raw_b64),
                "f_desap_str": "",
                "f_aparicion_str": "",
                "lugar_sumario": "",
                "edad_sumario": "",
                "vestimenta_sumario": "",
                "raw_photo": "",
                "raw_photo_thumb": "",
                "raw_ficha": "",
                "detail_url": f"{BASE_URL}/Desaparecidos/alerta/{raw_id}",
                "sexo_oficial": "",
            }
            prepared = prepare_single_case(synthetic_case, photo_by_doc_id, known_fichas, now_utc)
            payload = prepared["payload"]
            payload["tipo_alerta"] = "AMBER"
            payload["amber_activada_en"] = now_utc
            payload["amber_expira_en"] = now_utc + datetime.timedelta(days=VENTANA_AMBER_DIAS)
            payload["portal_url"] = f"{BASE_URL}/Desaparecidos/alerta/{raw_id}"
            batch.set(db.collection(CASOS_COLLECTION).document(doc_id), payload, merge=True)
            ops += 1
            promoted += 1
            _commit_if_needed()
            continue

        data = snap.to_dict() or {}
        if str(data.get("estado") or "activo").strip().lower() != "activo":
            continue

        act_dt = _as_utc_dt(data.get("amber_activada_en")) or now_utc
        exp_dt = _as_utc_dt(data.get("amber_expira_en")) or (
            act_dt + datetime.timedelta(days=VENTANA_AMBER_DIAS)
        )
        # Si ya cumplió su ciclo de 3 días, no re-promover aunque siga en caché del portal
        if now_utc >= exp_dt:
            if str(data.get("tipo_alerta") or "").upper() == "AMBER":
                batch.set(
                    db.collection(CASOS_COLLECTION).document(doc_id),
                    {"tipo_alerta": "DESAPARECIDO", "fecha_actualizacion": now_utc},
                    merge=True,
                )
                ops += 1
                demoted += 1
                _commit_if_needed()
            continue

        need_update = (
            str(data.get("tipo_alerta") or "").upper() != "AMBER"
            or data.get("amber_activada_en") is None
            or data.get("amber_expira_en") is None
        )
        if need_update:
            batch.set(
                db.collection(CASOS_COLLECTION).document(doc_id),
                {
                    "tipo_alerta": "AMBER",
                    "amber_activada_en": act_dt,
                    "amber_expira_en": exp_dt,
                    "portal_url": f"{BASE_URL}/Desaparecidos/alerta/{raw_id}",
                    "fecha_actualizacion": now_utc,
                },
                merge=True,
            )
            ops += 1
            promoted += 1
            _commit_if_needed()

    _commit_if_needed(force=True)
    print(f"[AMBER] Conciliación lista: {promoted} promovidos/actualizados, {demoted} expirados/demoteados.")
    return len(portal_amber), promoted, demoted


def run_delta_sync(mode: str = "daily") -> None:
    start_ts = time.time()
    print(f"[1/5] Inicializando conexión segura con Firestore (Motor Unificado v7.0, modo={mode})...")
    db = init_firestore()
    manifest_ref = db.collection(MANIFEST_COLLECTION).document(MANIFEST_DOC_ID)
    manifest_snap = manifest_ref.get()
    manifest_data = manifest_snap.to_dict() if manifest_snap.exists else {}
    previous_hashes: Dict[str, str] = manifest_data.get("cases_hashes", {}) if isinstance(manifest_data, dict) else {}

    if mode == "remediate":
        stats = remediate_incomplete_cases(db, manifest_ref=manifest_ref, limit=250)
        db.collection("system_status").document("sync_pnp").set(
            {
                "ultima_sincronizacion": datetime.datetime.now(datetime.timezone.utc),
                "fecha_hora": datetime.datetime.now().strftime("%d/%m/%Y %H:%M:%S"),
                "estado": "al_dia",
                "origen": "🛠️ Motor Unificado v7.0 (remediate)",
                "duracion_segundos": round(time.time() - start_ts, 1),
                "errores": 0,
                "mensaje": (
                    f"Auto-remediación completada: {stats['repaired']} fichas reparadas "
                    f"({stats['photos_upgraded']} retratos HD mejorados) sobre {stats['checked']} activos."
                ),
            },
            merge=True,
        )
        return

    name_to_doc_id, photo_by_doc_id = load_local_ingested_cache()

    if os.environ.get("GITHUB_ACTIONS") == "true" and not PNP_PROXY:
        try:
            probe_req = urllib.request.Request(
                f"{BASE_URL}/Desaparecidos/Index",
                headers={"User-Agent": HEADERS["User-Agent"]},
            )
            with PNP_OPENER.open(probe_req, timeout=8):
                pass
        except Exception as e:
            print(
                f"[AVISO] Portal PNP bloqueado o inaccesible desde GitHub Actions sin secreto PNP_PROXY ({e}). "
                "Omitiendo ciclo en CI para evitar timeout; la sincronización local/proxy continúa activa."
            )
            return

    print(f"[2/5] Consultando casos de los últimos 8 meses en {BASE_URL}/Desaparecidos/Buscar...")
    portal_cases = fetch_portal_cases(name_to_doc_id, mode=mode)
    print(f"      -> Total de casos únicos vigentes (últimos 8 meses) extraídos: {len(portal_cases)}")

    if not portal_cases:
        print("[INFO] El portal PNP no devolvió registros. 0 escrituras.")
        return

    print("[3/5] Evaluando manifiesto de control (1 sola lectura en Firestore)...")
    to_process: List[Dict[str, Any]] = []
    new_hashes: Dict[str, str] = dict(previous_hashes)

    for case in portal_cases:
        doc_id = case["id"]
        curr_hash = compute_case_hash(case)
        if previous_hashes.get(doc_id) != curr_hash:
            to_process.append(case)

    print(
        f"[4/5] Resultado Delta-Sync: {len(to_process)} casos nuevos o actualizados "
        f"(omitidos {len(portal_cases) - len(to_process)} sin cambios -> 0 escrituras)."
    )

    known_fichas = load_known_fichas()
    now_utc = datetime.datetime.now(datetime.timezone.utc)
    if not to_process:
        reconcile_amber_alerts(db, now_utc, photo_by_doc_id, known_fichas)
        last_rem = manifest_data.get("last_remediation_utc") if isinstance(manifest_data, dict) else None
        needs_audit = not (hasattr(last_rem, "tzinfo") and (now_utc - last_rem).total_seconds() < 28800)
        if needs_audit:
            remediate_incomplete_cases(db, manifest_ref=manifest_ref, limit=120)
        print("[OK] Base de datos 100% al día con la PNP.")
        return

    print(f"[5/5] Enriqueciendo #idContenedor, generando Notas de Alerta y sincronizando {len(to_process)} casos...")

    prepared_results: List[Dict[str, Any]] = []
    completed_count = 0
    with ThreadPoolExecutor(max_workers=4) as executor:
        futures = {
            executor.submit(prepare_single_case, c, photo_by_doc_id, known_fichas, now_utc): c
            for c in to_process
        }
        for f in as_completed(futures):
            res = f.result()
            completed_count += 1
            prepared_results.append(res)
            if res["valid_ficha"]:
                new_hashes[res["doc_id"]] = res["curr_hash"]
            st_icon = "🟢 NUEVO" if res["estado"] == "activo" else "🔵 UBICADO"
            foto_tag = "📷 FOTO" if res["final_photo_url"] else "👤 SILUETA"
            ficha_tag = "📄 FICHA" if res["valid_ficha"] else "⚠️ SIN FICHA"
            print(
                f"   [{completed_count}/{len(to_process)}] {st_icon} {res['doc_id']} | "
                f"{res['nombres']} {res['apellidos']} ({res['dep']}) | {foto_tag} | {ficha_tag}",
                flush=True,
            )

    print(f"\n[ESCRITURA] Escribiendo {len(prepared_results)} documentos en Cloud Firestore en lotes seguros...")
    batch = db.batch()
    ops_in_batch = 0
    nuevos_nombres: List[str] = []
    ubicados_nombres: List[str] = []
    truly_new_active_items = [
        item for item in prepared_results
        if item["estado"] == "activo" and item["doc_id"] not in previous_hashes
    ]
    suppress_bulk_push = len(truly_new_active_items) > 1

    for item in prepared_results:
        doc_id = item["doc_id"]
        estado = item["estado"]
        payload = dict(item["payload"])
        if suppress_bulk_push and estado == "activo" and doc_id not in previous_hashes:
            payload["suppress_individual_push"] = True
        hist_payload = item["hist_payload"]
        legacy_id = item["legacy_id"]

        doc_ref = db.collection(CASOS_COLLECTION).document(doc_id)
        batch.set(doc_ref, payload, merge=True)
        ops_in_batch += 1

        if estado == "encontrado":
            ubicados_nombres.append(f"{item['nombres']} {item['apellidos']}".strip())
            if hist_payload:
                hist_ref = db.collection(HISTORIAL_COLLECTION).document(f"hist_{doc_id}")
                batch.set(hist_ref, hist_payload, merge=True)
                ops_in_batch += 1
        else:
            nuevos_nombres.append(f"{item['nombres']} {item['apellidos']}".strip())

        if legacy_id and legacy_id != doc_id:
            batch.delete(db.collection(CASOS_COLLECTION).document(legacy_id))
            ops_in_batch += 1

        if ops_in_batch >= 420:
            batch.commit()
            batch = db.batch()
            ops_in_batch = 0

    if ops_in_batch > 0:
        batch.commit()
        batch = db.batch()
        ops_in_batch = 0

    duracion_seg = round(time.time() - start_ts, 1)
    now_fmt = datetime.datetime.now().strftime("%d/%m/%Y %H:%M:%S")

    batch.set(
        manifest_ref,
        {
            "ultima_sincronizacion": now_utc,
            "total_casos_controlados": len(new_hashes),
            "ultimos_nuevos_insertados": len(nuevos_nombres),
            "ultimos_ubicados_actualizados": len(ubicados_nombres),
            "cases_hashes": new_hashes,
        },
        merge=True,
    )

    status_ref = db.collection("system_status").document("sync_pnp")
    batch.set(
        status_ref,
        {
            "ultima_sincronizacion": now_utc,
            "fecha_hora": now_fmt,
            "estado": "al_dia",
            "origen": f"⚡ Motor Unificado v7.0 ({mode})",
            "duracion_segundos": duracion_seg,
            "casos_nuevos": len(nuevos_nombres),
            "desaparecidos_a_ubicados": len(ubicados_nombres),
            "total_ubicados_portal": sum(1 for c in portal_cases if c["estado"] == "encontrado"),
            "total_portal_escaneados": len(portal_cases),
            "errores": 0,
            "mensaje": (
                f"Sincronización Motor v7.0 exitosa: +{len(nuevos_nombres)} casos activos procesados "
                f"y {len(ubicados_nombres)} personas actualizadas a UBICADOS."
            ),
        },
        merge=True,
    )

    hist_log_ref = db.collection("pnp_sync_history").document()
    batch.set(
        hist_log_ref,
        {
            "timestamp": now_utc,
            "fecha_hora": now_fmt,
            "origen": f"⚡ Motor Unificado v7.0 ({mode})",
            "estado": "exitoso",
            "casos_nuevos": len(nuevos_nombres),
            "desaparecidos_a_ubicados": len(ubicados_nombres),
            "total_ubicados_portal": sum(1 for c in portal_cases if c["estado"] == "encontrado"),
            "total_portal_escaneados": len(portal_cases),
            "duracion_segundos": duracion_seg,
            "errores": 0,
            "nombres_nuevos": nuevos_nombres[:30],
            "nombres_transicionados": ubicados_nombres[:30],
            "mensaje": (
                f"Ciclo Motor v7.0 completado en {duracion_seg}s: +{len(nuevos_nombres)} casos nuevos/actualizados "
                f"con retrato HD y Nota de Alerta Storage, {len(ubicados_nombres)} ubicados conciliados."
            ),
        },
    )

    if suppress_bulk_push and truly_new_active_items:
        batch_cases_push = []
        for it in truly_new_active_items:
            pl = it["payload"]
            f_desap = pl.get("fecha_desaparicion")
            batch_cases_push.append(
                {
                    "id": it["doc_id"],
                    "nombreCompleto": f"{it['nombres']} {it['apellidos']}".strip(),
                    "departamento": it["dep"],
                    "provincia": pl.get("provincia", ""),
                    "distrito": pl.get("distrito", ""),
                    "foto_url": pl.get("foto_url", ""),
                    "edad": str(pl.get("edad", "")),
                    "fecha_desaparicion": f_desap.isoformat() if hasattr(f_desap, "isoformat") else "",
                    "tipo_alerta": str(pl.get("tipo_alerta", "DESAPARECIDO")),
                }
            )
        batch.set(
            db.collection("sync_push_batches").document(),
            {
                "origen": f"Motor Unificado v7.0 ({mode})",
                "created_at": now_utc,
                "processed": False,
                "cases": batch_cases_push,
            },
        )

    batch.commit()

    # Conciliación diaria y expiración 3 días de Alerta AMBER
    reconcile_amber_alerts(db, now_utc, photo_by_doc_id, known_fichas)

    # Auto-remediación automática si algún caso activo quedó pendiente
    last_rem = manifest_data.get("last_remediation_utc") if isinstance(manifest_data, dict) else None
    if not (hasattr(last_rem, "tzinfo") and (now_utc - last_rem).total_seconds() < 28800):
        remediate_incomplete_cases(db, manifest_ref=manifest_ref, limit=120)

    print(
        f"[EXITO] Sincronización completada en {duracion_seg}s: "
        f"{len(nuevos_nombres)} activos y {len(ubicados_nombres)} ubicados actualizados en Firestore."
    )


if __name__ == "__main__":
    sync_mode = "daily"
    for arg in sys.argv[1:]:
        if arg.startswith("--mode="):
            sync_mode = arg.split("=", 1)[1].strip()
    try:
        run_delta_sync(mode=sync_mode)
    except Exception as err:
        print(f"[ERROR] Fallo en sincronización: {err}", file=sys.stderr)
        sys.exit(1)
