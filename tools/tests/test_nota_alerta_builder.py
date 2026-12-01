#!/usr/bin/env python3
# -*- coding: utf-8 -*-
import io
import os
import sys
import unittest
from PIL import Image

ROOT_DIR = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
if ROOT_DIR not in sys.path:
    sys.path.insert(0, ROOT_DIR)

from unittest.mock import patch

from scripts.nota_alerta_builder import (
    build_official_nota_alerta_jpeg,
    choose_best_photo_candidate,
    get_image_dimensions,
    is_synthetic_pillow_nota_image,
    is_valid_storage_nota_url,
    validate_captured_nota_image,
)
from scripts import sync_desaparecidos_pnp


def _make_jpeg(w: int, h: int, color=(40, 90, 160)) -> bytes:
    img = Image.new("RGB", (w, h), color)
    # Agrega franja contrastante para que ImageStat.stddev no sea 0 en pruebas de afiche
    for x in range(0, w, 20):
        img.putpixel((x, h // 2), (240, 220, 40))
    buf = io.BytesIO()
    img.save(buf, format="JPEG", quality=90)
    return buf.getvalue()


class NotaAlertaBuilderTests(unittest.TestCase):
    def test_valid_storage_nota_url_rejects_raw_pnp_and_html(self):
        self.assertFalse(is_valid_storage_nota_url(""))
        self.assertFalse(
            is_valid_storage_nota_url(
                "https://sistemas.policia.gob.pe/archivos/sistema_denuncias/imagenes/abc.jpg"
            )
        )
        self.assertFalse(
            is_valid_storage_nota_url(
                "https://sistemas.policia.gob.pe/archivos/fotos_desaparecidos/abc.jpg"
            )
        )
        self.assertFalse(
            is_valid_storage_nota_url(
                "https://desaparecidosenperu.policia.gob.pe/Desaparecidos/nota_alerta_menor?id=NDk4ODM4MTQ="
            )
        )
        foto = "https://firebasestorage.googleapis.com/v0/b/alerta-desaparecidos-pnp.firebasestorage.app/o/desaparecidos%2Ffotos%2Fpnp_1.jpg?alt=media&token=1"
        self.assertFalse(is_valid_storage_nota_url(foto, foto))
        nota = "https://firebasestorage.googleapis.com/v0/b/alerta-desaparecidos-pnp.firebasestorage.app/o/desaparecidos%2Ffichas%2Fpnp_1_nota.jpg?alt=media&token=2"
        self.assertTrue(is_valid_storage_nota_url(nota, foto))

    def test_choose_best_photo_candidate_prefers_hd_over_thumb(self):
        thumb_url = "https://sistemas.policia.gob.pe/archivos/fotos_desaparecidos/small.jpg"
        hd_url = "https://sistemas.policia.gob.pe/archivos/sistema_denuncias/imagenes/hd.jpg"
        fake_store = {
            thumb_url: _make_jpeg(112, 140),
            hd_url: _make_jpeg(300, 375),
        }
        raw, url, dims = choose_best_photo_candidate(
            lambda u: fake_store.get(u),
            [thumb_url, hd_url],
            min_preferred_width=200,
        )
        self.assertEqual(url, hd_url)
        self.assertEqual(dims, (300, 375))
        self.assertIsNotNone(raw)

    def test_validate_rejects_blank_and_synthetic_pillow_poster(self):
        tiny = _make_jpeg(300, 375)
        self.assertFalse(validate_captured_nota_image(tiny))
        blank_big = io.BytesIO()
        Image.new("RGB", (1160, 1680), (255, 255, 255)).save(blank_big, format="JPEG")
        self.assertFalse(validate_captured_nota_image(blank_big.getvalue()))

        poster_bytes = build_official_nota_alerta_jpeg(
            {
                "nombres": "NIDIA GABRIELA",
                "apellidos": "BENITES QUISPE",
                "edad": "15",
                "sexo": "FEMENINO",
                "dni": "DEN-123456",
                "departamento": "APURÍMAC",
                "provincia": "ANDAHUAYLAS",
                "distrito": "ANDAHUAYLAS",
                "unidad_a_cargo": "DEPINCRI ANDAHUAYLAS",
                "telefono_contacto": "114",
                "fecha_hecho_str": "24/11/2026",
                "detalles_adicionales": "Cabello lacio negro, casaca negra, pantalón jean celeste.",
                "estado": "activo",
                "safe_id": "pnp_NDk4ODM4MTQ_",
            },
            photo_bytes=_make_jpeg(300, 375),
        )
        self.assertEqual(get_image_dimensions(poster_bytes), (1160, 1680))
        self.assertTrue(is_synthetic_pillow_nota_image(poster_bytes))
        self.assertFalse(validate_captured_nota_image(poster_bytes))

        official_img = Image.new("RGB", (1160, 1900), (255, 255, 255))
        for x in range(80, 1080):
            for y in range(250, 750):
                official_img.putpixel((x, y), (18, 52, 96))
        official_buf = io.BytesIO()
        official_img.save(official_buf, format="JPEG", quality=92)
        official_screenshot_bytes = official_buf.getvalue()
        self.assertFalse(is_synthetic_pillow_nota_image(official_screenshot_bytes))
        self.assertTrue(validate_captured_nota_image(official_screenshot_bytes))

    def test_capture_never_falls_back_to_synthetic_pillow_when_browser_missing(self):
        with patch.object(sync_desaparecidos_pnp, "BROWSER_PATH", None):
            result = sync_desaparecidos_pnp.capture_and_upload_nota_alerta(
                "https://desaparecidosenperu.policia.gob.pe/Desaparecidos/nota_alerta_menor?id=NDk5NDAyOTI=",
                "pnp_NDk5NDAyOTI_",
                fallback_case_data={"nombres": "ROSSY", "apellidos": "TICONA"},
                photo_bytes=_make_jpeg(300, 375),
            )
        self.assertIsNone(result)

    def test_capture_rejects_empty_pnp_template_html(self):
        with patch.object(sync_desaparecidos_pnp, "BROWSER_PATH", "fake-chrome"), patch.object(
            sync_desaparecidos_pnp, "_has_populated_pnp_nota_html", return_value=False
        ):
            result = sync_desaparecidos_pnp.capture_and_upload_nota_alerta(
                "https://desaparecidosenperu.policia.gob.pe/Desaparecidos/nota_alerta_mujer?id=NDk5Mjg0NDA=",
                "pnp_NDk5Mjg0NDA_",
            )
        self.assertIsNone(result)


if __name__ == "__main__":
    unittest.main()
