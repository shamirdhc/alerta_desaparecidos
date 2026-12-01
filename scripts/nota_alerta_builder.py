#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
Utilidades compartidas de validación y generación de Notas de Alerta PNP
y selección de fotografía en Alta Definición.
"""

import io
import os
import textwrap
from typing import Any, Callable, Dict, List, Optional, Tuple

try:
    from PIL import Image, ImageDraw, ImageFont, ImageOps, ImageStat
    HAS_PIL = True
except ImportError:
    HAS_PIL = False

ROOT_DIR = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
FONTS_DIR = os.path.join(ROOT_DIR, "assets", "fonts")
POLICE_CREST_PATH = os.path.join(ROOT_DIR, "assets", "icons", "icon_police.png")


def _load_font(filename: str, size: int) -> Any:
    if not HAS_PIL:
        return None
    candidates = [
        os.path.join(FONTS_DIR, filename),
        r"C:\Windows\Fonts\arialbd.ttf" if "Bold" in filename else r"C:\Windows\Fonts\arial.ttf",
        "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf" if "Bold" in filename else "/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf",
    ]
    for path in candidates:
        if os.path.exists(path):
            try:
                return ImageFont.truetype(path, size)
            except Exception:
                continue
    return ImageFont.load_default()


def is_valid_storage_nota_url(url: Optional[str], foto_url: Optional[str] = "") -> bool:
    """
    Determina si imagen_ficha_url apunta a una Nota de Alerta real almacenada en Storage
    (y NO a un HTML ni a la foto cruda de sistemas.policia.gob.pe ni igual a foto_url).
    """
    if not url or not isinstance(url, str):
        return False
    clean = url.strip()
    if not clean.startswith("http"):
        return False
    lower = clean.lower()
    if "sistemas.policia.gob.pe" in lower:
        return False
    if "nota_alerta_menor" in lower or "nota_alerta_mujer" in lower or "nota_alerta_hombre" in lower:
        return False
    if "silueta.jpg" in lower:
        return False
    if foto_url and clean == str(foto_url).strip():
        return False
    return (
        "firebasestorage.googleapis.com" in lower
        or "storage.googleapis.com" in lower
    ) and ("_nota" in lower or "/fichas/" in lower or "%2ffichas%2f" in lower)


def get_image_dimensions(img_bytes: Optional[bytes]) -> Tuple[int, int]:
    """Devuelve (ancho, alto) en píxeles de una imagen en bytes, o (0, 0) si falla."""
    if not HAS_PIL or not img_bytes:
        return (0, 0)
    try:
        with Image.open(io.BytesIO(img_bytes)) as img:
            return img.size
    except Exception:
        return (0, 0)


def is_synthetic_pillow_nota_image(image_source: Any) -> bool:
    """
    Detecta afiches sintéticos generados localmente con Pillow (1160x1680 con franja
    superior e inferior azul marino #0F264A), distintos de la Nota de Alerta oficial PNP.
    """
    if not HAS_PIL or not image_source:
        return False
    try:
        src = io.BytesIO(image_source) if isinstance(image_source, (bytes, bytearray)) else image_source
        with Image.open(src) as img:
            w, h = img.size
            if w != 1160 or h != 1680:
                return False
            rgb = img.convert("RGB")
            top_bar = rgb.getpixel((w // 2, 60))
            bot_bar = rgb.getpixel((w // 2, h - 60))
            return (
                top_bar[0] < 35 and top_bar[1] < 60 and top_bar[2] > 45
                and bot_bar[0] < 35 and bot_bar[1] < 60 and bot_bar[2] > 45
            )
    except Exception:
        return False


def validate_captured_nota_image(image_source: Any) -> bool:
    """
    Valida que una captura de Nota de Alerta provenga del portal oficial PNP,
    tenga dimensiones reales de afiche (>= 800 x >= 1000 px), contenido visual
    no blanco/vacío y no sea un afiche sintético local de Pillow.
    """
    if not HAS_PIL or not image_source:
        return False
    if is_synthetic_pillow_nota_image(image_source):
        return False
    try:
        src = io.BytesIO(image_source) if isinstance(image_source, (bytes, bytearray)) else image_source
        with Image.open(src) as img:
            w, h = img.size
            if w < 800 or h < 1000:
                return False
            rgb = img.convert("RGB")
            # Evalúa región central (salta navbar superior si quedara algo blanco)
            sample = rgb.crop((int(w * 0.1), int(h * 0.15), int(w * 0.9), int(h * 0.85)))
            stat = ImageStat.Stat(sample)
            # Evita capturas completamente blancas, negras o monocolor
            if max(stat.stddev) < 8.0:
                return False
            return True
    except Exception:
        return False


def choose_best_photo_candidate(
    download_fn: Callable[[str], Optional[bytes]],
    candidate_urls: List[str],
    min_preferred_width: int = 200,
) -> Tuple[Optional[bytes], str, Tuple[int, int]]:
    """
    Recorre URLs candidatas en orden de prioridad y devuelve la fotografía
    no-silueta de mayor resolución disponible.
    """
    seen = set()
    ordered_urls: List[str] = []
    for u in candidate_urls:
        if u and isinstance(u, str):
            clean = u.strip()
            if clean.startswith("http") and clean not in seen:
                seen.add(clean)
                ordered_urls.append(clean)

    best_bytes: Optional[bytes] = None
    best_url = ""
    best_dims = (0, 0)

    for url in ordered_urls:
        raw = download_fn(url)
        if not raw:
            continue
        dims = get_image_dimensions(raw)
        w, h = dims
        if w == 0 or h == 0:
            # Si PIL no pudo medir pero la descarga fue válida, úsala si no hay mejor
            if best_bytes is None:
                best_bytes, best_url, best_dims = raw, url, dims
            continue
        if w > best_dims[0] or (w == best_dims[0] and len(raw) > len(best_bytes or b"")):
            best_bytes, best_url, best_dims = raw, url, dims
        if w >= min_preferred_width:
            break

    return best_bytes, best_url, best_dims


def _sanitize_text(val: Any, fallback: str = "") -> str:
    txt = str(val or "").strip()
    return txt if txt else fallback


def build_official_nota_alerta_jpeg(
    case_data: Dict[str, Any],
    photo_bytes: Optional[bytes] = None,
) -> bytes:
    """
    Genera una Nota de Alerta oficial PNP de alta resolución (1160 x 1680 px)
    como respaldo institucional determinista cuando el navegador headless no responde.
    """
    if not HAS_PIL:
        raise RuntimeError("Pillow no está instalado en este entorno.")

    W, H = 1160, 1680
    img = Image.new("RGB", (W, H), "#F8FAFC")
    draw = ImageDraw.Draw(img)

    # Paleta oficial PNP + DIRITPTIM
    NAVY_DARK = "#0B243E"
    NAVY = "#113254"
    CRIMSON = "#B91C1C"
    AMBER_GOLD = "#D4AF37"
    BORDER_SLATE = "#CBD5E1"
    TEXT_DARK = "#0F172A"
    TEXT_MUTED = "#475569"
    WHITE = "#FFFFFF"
    FOUND_GREEN = "#15803D"

    estado = str(case_data.get("estado", "activo")).strip().lower()
    is_found = estado in ("encontrado", "localizado")
    banner_color = FOUND_GREEN if is_found else CRIMSON
    edad_raw = _sanitize_text(case_data.get("edad"), "")
    is_minor = edad_raw.isdigit() and int(edad_raw) < 18

    # Fuentes tipográficas oficiales con soporte UTF-8 completo
    font_brand = _load_font("LibreFranklin-ExtraBold.ttf", 28)
    font_sub = _load_font("Inter-SemiBold.ttf", 19)
    font_badge = _load_font("LibreFranklin-ExtraBold.ttf", 34)
    font_name = _load_font("LibreFranklin-ExtraBold.ttf", 40)
    font_lbl = _load_font("Inter-Bold.ttf", 19)
    font_val = _load_font("Inter-Medium.ttf", 24)
    font_footer_big = _load_font("LibreFranklin-ExtraBold.ttf", 34)
    font_footer_sub = _load_font("Inter-SemiBold.ttf", 20)

    # 1. Marco exterior blanco y borde institucional
    draw.rectangle([20, 20, W - 20, H - 20], fill=WHITE, outline=NAVY_DARK, width=6)

    # 2. Encabezado Navy Institucional
    draw.rectangle([20, 20, W - 20, 195], fill=NAVY_DARK)
    draw.rectangle([20, 195, W - 20, 204], fill=AMBER_GOLD)

    # Escudo PNP a la izquierda
    if os.path.exists(POLICE_CREST_PATH):
        try:
            with Image.open(POLICE_CREST_PATH) as crest:
                crest_rgba = crest.convert("RGBA").resize((128, 128), Image.Resampling.LANCZOS)
                img.paste(crest_rgba, (52, 44), crest_rgba)
        except Exception:
            pass

    draw.text((205, 52), "POLICÍA NACIONAL DEL PERÚ", font=font_brand, fill=WHITE)
    draw.text(
        (205, 92),
        "DIRECCIÓN DE INVESTIGACIÓN CRIMINAL • SISTEMA NACIONAL DE BÚSQUEDA",
        font=font_sub,
        fill=AMBER_GOLD,
    )
    denuncia = _sanitize_text(case_data.get("dni"), _sanitize_text(case_data.get("safe_id"), "OFICIAL PNP"))
    draw.text((205, 130), f"REGISTRO / DENUNCIA N°: {denuncia}", font=font_sub, fill="#E2E8F0")

    # 3. Banda de Estado (NOTA DE ALERTA / AMBER / LOCALIZADO)
    draw.rectangle([48, 226, W - 48, 304], fill=banner_color)
    badge_text = (
        "PERSONA UBICADA — CASO CERRADO PNP"
        if is_found
        else ("NOTA DE ALERTA AMBER • MENOR DE EDAD" if is_minor else "NOTA DE ALERTA • PERSONA DESAPARECIDA")
    )
    bbox = draw.textbbox((0, 0), badge_text, font=font_badge)
    bw = bbox[2] - bbox[0]
    draw.text(((W - bw) // 2, 245), badge_text, font=font_badge, fill=WHITE)

    # 4. Contenedor de Fotografía Oficial (izquierda)
    photo_box = (48, 332, 468, 862)  # 420 x 530
    draw.rectangle(photo_box, fill="#E2E8F0", outline=NAVY, width=4)
    if photo_bytes:
        try:
            with Image.open(io.BytesIO(photo_bytes)) as p_img:
                p_rgb = ImageOps.exif_transpose(p_img).convert("RGB")
                fitted = ImageOps.fit(p_rgb, (412, 522), method=Image.Resampling.LANCZOS)
                img.paste(fitted, (52, 336))
        except Exception:
            draw.text((135, 580), "SIN FOTOGRAFÍA", font=font_lbl, fill=TEXT_MUTED)
    else:
        draw.text((115, 580), "FOTOGRAFÍA NO PUBLICADA", font=font_lbl, fill=TEXT_MUTED)

    # 5. Bloque Principal de Identidad (derecha de la foto)
    col_x = 500
    max_right_chars = 24
    apellidos = _sanitize_text(case_data.get("apellidos"), "").upper()
    nombres = _sanitize_text(case_data.get("nombres"), "").upper()
    full_name = f"{nombres} {apellidos}".strip() or _sanitize_text(case_data.get("nombre"), "PERSONA REPORTADA").upper()

    draw.text((col_x, 336), "APELLIDOS Y NOMBRES:", font=font_lbl, fill=CRIMSON)
    cur_y = 366
    for line in textwrap.wrap(full_name, width=22)[:3]:
        draw.text((col_x, cur_y), line, font=font_name, fill=TEXT_DARK)
        cur_y += 48

    cur_y += 12
    draw.line([(col_x, cur_y), (W - 48, cur_y)], fill=BORDER_SLATE, width=2)
    cur_y += 20

    summary_rows = [
        ("EDAD:", f"{edad_raw} años" if edad_raw.isdigit() else _sanitize_text(edad_raw, "No precisada")),
        ("SEXO:", _sanitize_text(case_data.get("sexo"), "No precisado").upper()),
        ("FECHA DEL HECHO:", _sanitize_text(case_data.get("fecha_hecho_str"), "Registro reciente PNP")),
        ("DEPARTAMENTO:", _sanitize_text(case_data.get("departamento"), "PERÚ").upper()),
        ("PROVINCIA / DISTRITO:", f"{_sanitize_text(case_data.get('provincia'), '-').upper()} / {_sanitize_text(case_data.get('distrito'), '-').upper()}"),
    ]

    for label, val in summary_rows:
        draw.text((col_x, cur_y), label, font=font_lbl, fill=NAVY)
        cur_y += 26
        for wline in textwrap.wrap(val, width=max_right_chars + 12)[:2]:
            draw.text((col_x, cur_y), wline, font=font_val, fill=TEXT_DARK)
            cur_y += 30
        cur_y += 10

    # 6. Ficha Detallada Inferior (Rasgos, Vestimenta, Circunstancias y Dependencia)
    section_y = 895
    draw.rectangle([48, section_y, W - 48, section_y + 46], fill="#EEF2F6", outline=BORDER_SLATE, width=2)
    draw.text((66, section_y + 11), "CARACTERÍSTICAS FÍSICAS, VESTIMENTA Y CIRCUNSTANCIAS", font=font_lbl, fill=NAVY_DARK)
    section_y += 66

    detail_blocks = [
        ("DEPENDENCIA POLICIAL:", f"{_sanitize_text(case_data.get('unidad_a_cargo'), 'COMISARÍA PNP')} • Tel: {_sanitize_text(case_data.get('telefono_contacto'), '114')}"),
        ("DETALLES Y SEÑAS:", _sanitize_text(case_data.get("detalles_adicionales"), "Información en verificación oficial por la PNP.")),
    ]
    for label, val in detail_blocks:
        if section_y > 1420:
            break
        draw.text((54, section_y), label, font=font_lbl, fill=CRIMSON)
        section_y += 28
        for wline in textwrap.wrap(val, width=78)[:8]:
            if section_y > 1430:
                break
            draw.text((54, section_y), wline, font=font_val, fill=TEXT_DARK)
            section_y += 32
        section_y += 16

    # 7. Pie de Página Oficial con Línea 114
    draw.rectangle([20, 1465, W - 20, H - 20], fill=NAVY_DARK)
    draw.rectangle([20, 1465, W - 20, 1473], fill=AMBER_GOLD)
    footer_1 = "SI TIENES INFORMACIÓN COMUNÍCATE DE INMEDIATO:"
    footer_2 = "LÍNEA 114  •  CENTRAL 105  •  CUALQUIER COMISARÍA PNP"
    footer_3 = "ATENCIÓN GRATUITA LAS 24 HORAS • IDENTIDAD RESERVADA"

    for text_line, font_used, y_pos, col in [
        (footer_1, font_footer_sub, 1492, AMBER_GOLD),
        (footer_2, font_footer_big, 1532, WHITE),
        (footer_3, font_footer_sub, 1592, "#CBD5E1"),
    ]:
        tb = draw.textbbox((0, 0), text_line, font=font_used)
        tw = tb[2] - tb[0]
        draw.text(((W - tw) // 2, y_pos), text_line, font=font_used, fill=col)

    out_buf = io.BytesIO()
    img.save(out_buf, format="JPEG", quality=92, optimize=True)
    return out_buf.getvalue()
