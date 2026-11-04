import os
import sys
import math
from PIL import Image, ImageDraw, ImageFont, ImageFilter

if sys.stdout.encoding != 'utf-8':
    try:
        sys.stdout.reconfigure(encoding='utf-8')
    except Exception:
        pass

# Paths
FONTS_DIR = "C:/Windows/Fonts"
FONT_BOLD = os.path.join(FONTS_DIR, "segoeuib.ttf") if os.path.exists(os.path.join(FONTS_DIR, "segoeuib.ttf")) else os.path.join(FONTS_DIR, "arialbd.ttf")
FONT_REGULAR = os.path.join(FONTS_DIR, "segoeui.ttf") if os.path.exists(os.path.join(FONTS_DIR, "segoeui.ttf")) else os.path.join(FONTS_DIR, "arial.ttf")

def get_font(size, bold=False):
    f_path = FONT_BOLD if bold else FONT_REGULAR
    try:
        return ImageFont.truetype(f_path, size)
    except Exception:
        return ImageFont.load_default()

print("Generating Asset Library for Alerta Desaparecidos...")

# ==============================================================================
# 1. TEXTURES
# ==============================================================================
os.makedirs("assets/images/textures", exist_ok=True)

def generate_guilloche_texture():
    width, height = 800, 800
    img = Image.new("RGBA", (width, height), (15, 23, 42, 255)) # Dark navy Slate 900
    draw = ImageDraw.Draw(img)
    
    # Mathematical rosette / guilloché curves
    cx, cy = width // 2, height // 2
    steps = 1800
    
    for r_base, alpha, col in [(240, 60, (56, 189, 248)), (180, 80, (2, 132, 199)), (300, 45, (37, 99, 235))]:
        points = []
        for i in range(steps + 1):
            theta = 2 * math.pi * i / 600
            # Hypotrochoid formula
            R, r, d = r_base, 42, 75
            x = cx + (R - r) * math.cos(theta) + d * math.cos((R - r) * theta / r)
            y = cy + (R - r) * math.sin(theta) - d * math.sin((R - r) * theta / r)
            points.append((x, y))
        
        for i in range(len(points) - 1):
            draw.line([points[i], points[i+1]], fill=(*col, alpha), width=1)
            
    # Fine grid overlay
    for x in range(0, width, 40):
        draw.line([(x, 0), (x, height)], fill=(255, 255, 255, 12), width=1)
    for y in range(0, height, 40):
        draw.line([(0, y), (width, y)], fill=(255, 255, 255, 12), width=1)
        
    img.save("assets/images/textures/texture_guilloche_security.png")
    print("✓ Saved texture_guilloche_security.png")

def generate_tactical_dots():
    width, height = 400, 400
    img = Image.new("RGBA", (width, height), (10, 15, 29, 255))
    draw = ImageDraw.Draw(img)
    spacing = 16
    for x in range(spacing // 2, width, spacing):
        for y in range(spacing // 2, height, spacing):
            # Radial distance from center for glow falloff
            dist = math.sqrt((x - width//2)**2 + (y - height//2)**2)
            alpha = max(20, int(110 - dist * 0.35))
            draw.ellipse([x - 1.5, y - 1.5, x + 1.5, y + 1.5], fill=(56, 189, 248, alpha))
    img.save("assets/images/textures/texture_tactical_dots.png")
    print("✓ Saved texture_tactical_dots.png")

def generate_carbon_mesh():
    width, height = 400, 400
    img = Image.new("RGBA", (width, height), (15, 23, 42, 255))
    draw = ImageDraw.Draw(img)
    hex_size = 18
    h = hex_size * math.sqrt(3)
    
    for row in range(-1, int(height / h) + 2):
        for col in range(-1, int(width / (hex_size * 1.5)) + 2):
            cx = col * hex_size * 1.5
            cy = row * h + (col % 2) * (h / 2)
            points = []
            for i in range(6):
                angle = math.pi / 3 * i
                px = cx + hex_size * 0.85 * math.cos(angle)
                py = cy + hex_size * 0.85 * math.sin(angle)
                points.append((px, py))
            draw.polygon(points, outline=(30, 41, 59, 255), fill=(18, 26, 47, 255))
            # Specular top highlight
            draw.line([points[0], points[1]], fill=(56, 189, 248, 60), width=1)
    img.save("assets/images/textures/texture_carbon_mesh.png")
    print("✓ Saved texture_carbon_mesh.png")

def generate_security_lines():
    width, height = 500, 500
    img = Image.new("RGBA", (width, height), (248, 250, 252, 255))
    draw = ImageDraw.Draw(img)
    spacing = 14
    for i in range(-height, width, spacing):
        draw.line([(i, 0), (i + height, height)], fill=(203, 213, 225, 120), width=1)
        if (i // spacing) % 4 == 0:
            draw.line([(i, 0), (i + height, height)], fill=(14, 165, 233, 70), width=1)
    img.save("assets/images/textures/texture_security_lines.png")
    print("✓ Saved texture_security_lines.png")

generate_guilloche_texture()
generate_tactical_dots()
generate_carbon_mesh()
generate_security_lines()

# ==============================================================================
# 2. BADGES & STATUS EMBLEMS (512x512)
# ==============================================================================
os.makedirs("assets/icons/badges", exist_ok=True)

def generate_badge_amber():
    size = 512
    img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    draw = ImageDraw.Draw(img)
    
    # Outer Glow
    for r in range(240, 210, -3):
        alpha = int(25 * (240 - r) / 30)
        draw.rounded_rectangle([256 - r, 256 - r, 256 + r, 256 + r], radius=50, outline=(245, 158, 11, alpha), width=3)
        
    # Main Hexagonal Shield
    shield_pts = [
        (256, 40), (440, 110), (440, 330), (256, 470), (72, 330), (72, 110)
    ]
    draw.polygon(shield_pts, fill=(30, 27, 24, 255), outline=(245, 158, 11, 255))
    
    # Inner border
    inner_shield = [
        (256, 60), (420, 125), (420, 320), (256, 445), (92, 320), (92, 125)
    ]
    draw.polygon(inner_shield, fill=(15, 18, 28, 255), outline=(251, 191, 36, 180))
    
    # Amber Beacon Icon
    draw.ellipse([216, 140, 296, 220], fill=(245, 158, 11, 255))
    draw.ellipse([236, 160, 276, 200], fill=(255, 255, 255, 255))
    
    # Exclamation mark
    draw.rectangle([250, 240, 262, 310], fill=(245, 158, 11, 255))
    draw.ellipse([249, 325, 263, 339], fill=(245, 158, 11, 255))
    
    # Text
    f_title = get_font(32, bold=True)
    f_sub = get_font(20, bold=True)
    draw.text((256, 365), "ALERTA AMBER", fill=(251, 191, 36, 255), font=f_title, anchor="mm")
    draw.text((256, 405), "PRIORIDAD NACIONAL", fill=(255, 255, 255, 230), font=f_sub, anchor="mm")
    
    img.save("assets/icons/badges/badge_amber_alert.png")
    print("✓ Saved badge_amber_alert.png")

def generate_badge_localizado():
    size = 512
    img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    draw = ImageDraw.Draw(img)
    
    # Glowing green seal
    draw.ellipse([36, 36, 476, 476], fill=(16, 185, 129, 30), outline=(16, 185, 129, 200), width=4)
    draw.ellipse([56, 56, 456, 456], fill=(6, 78, 59, 255), outline=(52, 211, 153, 255), width=6)
    draw.ellipse([70, 70, 442, 442], outline=(16, 185, 129, 120), width=2)
    
    # Large Emerald Checkmark
    check_pts = [(160, 240), (230, 310), (360, 170)]
    draw.line(check_pts, fill=(52, 211, 153, 255), width=32, joint="curve")
    draw.line(check_pts, fill=(255, 255, 255, 255), width=18, joint="curve")
    
    # Text
    f_title = get_font(30, bold=True)
    f_sub = get_font(20, bold=True)
    draw.text((256, 355), "LOCALIZADO", fill=(255, 255, 255, 255), font=f_title, anchor="mm")
    draw.text((256, 395), "A SALVO Y A SALVO", fill=(110, 231, 183, 255), font=f_sub, anchor="mm")
    
    img.save("assets/icons/badges/badge_localizado_exito.png")
    print("✓ Saved badge_localizado_exito.png")

def generate_badge_hora_dorada():
    size = 512
    img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    draw = ImageDraw.Draw(img)
    
    # Crimson Shield
    shield_pts = [(256, 40), (450, 100), (450, 340), (256, 470), (62, 340), (62, 100)]
    draw.polygon(shield_pts, fill=(136, 19, 55, 255), outline=(225, 29, 72, 255), width=8)
    inner_pts = [(256, 60), (430, 115), (430, 325), (256, 445), (82, 325), (82, 115)]
    draw.polygon(inner_pts, fill=(15, 23, 42, 255), outline=(244, 63, 94, 180), width=4)
    
    # Chronometer / Stopwatch
    cx, cy = 256, 210
    draw.ellipse([cx - 70, cy - 70, cx + 70, cy + 70], outline=(244, 63, 94, 255), width=10)
    draw.line([(cx, cy), (cx + 35, cy - 35)], fill=(255, 255, 255, 255), width=8)
    draw.ellipse([cx - 8, cy - 8, cx + 8, cy + 8], fill=(244, 63, 94, 255))
    
    # Text
    f_big = get_font(38, bold=True)
    f_sub = get_font(20, bold=True)
    draw.text((256, 330), "48 HORAS", fill=(255, 255, 255, 255), font=f_big, anchor="mm")
    draw.text((256, 380), "HORA DORADA VITAL", fill=(251, 113, 133, 255), font=f_sub, anchor="mm")
    draw.text((256, 412), "D.L. N° 1428 • INMEDIATO", fill=(148, 163, 184, 255), font=get_font(16, bold=False), anchor="mm")
    
    img.save("assets/icons/badges/badge_hora_dorada.png")
    print("✓ Saved badge_hora_dorada.png")

def generate_badge_verificado():
    size = 512
    img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    draw = ImageDraw.Draw(img)
    
    # Blue / Cyan Certified Shield
    draw.ellipse([46, 46, 466, 466], fill=(2, 132, 199, 40), outline=(56, 189, 248, 255), width=6)
    draw.ellipse([66, 66, 446, 446], fill=(15, 23, 42, 255), outline=(14, 165, 233, 160), width=4)
    
    # Star & Ribbon
    star_cx, star_cy = 256, 220
    draw.polygon([(256, 120), (280, 185), (350, 190), (298, 235), (315, 305), (256, 265), (197, 305), (214, 235), (162, 190), (232, 185)], fill=(56, 189, 248, 255))
    
    f_t = get_font(28, bold=True)
    f_s = get_font(18, bold=True)
    draw.text((256, 350), "CERTIFICADO", fill=(255, 255, 255, 255), font=f_t, anchor="mm")
    draw.text((256, 388), "INFORMACIÓN OFICIAL", fill=(56, 189, 248, 255), font=f_s, anchor="mm")
    
    img.save("assets/icons/badges/badge_verificado_oficial.png")
    print("✓ Saved badge_verificado_oficial.png")

generate_badge_amber()
generate_badge_localizado()
generate_badge_hora_dorada()
generate_badge_verificado()

# ==============================================================================
# 3. EMERGENCY & CORE ICONS (256x256)
# ==============================================================================
def generate_icon_114():
    s = 256
    img = Image.new("RGBA", (s, s), (0, 0, 0, 0))
    draw = ImageDraw.Draw(img)
    # Red rounded container with 3D gradient look
    draw.rounded_rectangle([12, 12, 244, 244], radius=48, fill=(225, 29, 72, 255), outline=(251, 113, 133, 255), width=4)
    # Inner dark disc
    draw.ellipse([38, 38, 218, 218], fill=(159, 18, 57, 255))
    # Phone symbol
    f_num = get_font(72, bold=True)
    f_lbl = get_font(22, bold=True)
    draw.text((128, 105), "114", fill=(255, 255, 255, 255), font=f_num, anchor="mm")
    draw.text((128, 170), "GRATUITO", fill=(254, 205, 211, 255), font=f_lbl, anchor="mm")
    draw.text((128, 195), "DESAPARECIDOS", fill=(255, 255, 255, 220), font=get_font(14, bold=True), anchor="mm")
    img.save("assets/icons/icon_linea_114_emergencia.png")
    print("✓ Saved icon_linea_114_emergencia.png")

def generate_icon_105():
    s = 256
    img = Image.new("RGBA", (s, s), (0, 0, 0, 0))
    draw = ImageDraw.Draw(img)
    draw.rounded_rectangle([12, 12, 244, 244], radius=48, fill=(37, 99, 235, 255), outline=(96, 165, 250, 255), width=4)
    draw.ellipse([38, 38, 218, 218], fill=(30, 64, 175, 255))
    f_num = get_font(72, bold=True)
    f_lbl = get_font(22, bold=True)
    draw.text((128, 105), "105", fill=(255, 255, 255, 255), font=f_num, anchor="mm")
    draw.text((128, 170), "POLICÍA 24/7", fill=(191, 219, 254, 255), font=f_lbl, anchor="mm")
    draw.text((128, 195), "EMERGENCIA NACIONAL", fill=(255, 255, 255, 220), font=get_font(13, bold=True), anchor="mm")
    img.save("assets/icons/icon_linea_105_policial.png")
    print("✓ Saved icon_linea_105_policial.png")

def generate_icon_100():
    s = 256
    img = Image.new("RGBA", (s, s), (0, 0, 0, 0))
    draw = ImageDraw.Draw(img)
    draw.rounded_rectangle([12, 12, 244, 244], radius=48, fill=(147, 51, 234, 255), outline=(192, 132, 252, 255), width=4)
    draw.ellipse([38, 38, 218, 218], fill=(107, 33, 168, 255))
    f_num = get_font(72, bold=True)
    f_lbl = get_font(22, bold=True)
    draw.text((128, 105), "100", fill=(255, 255, 255, 255), font=f_num, anchor="mm")
    draw.text((128, 170), "LÍNEA MUJER", fill=(233, 213, 255, 255), font=f_lbl, anchor="mm")
    draw.text((128, 195), "CENTRO CEM • MIMP", fill=(255, 255, 255, 220), font=get_font(13, bold=True), anchor="mm")
    img.save("assets/icons/icon_linea_100_cem.png")
    print("✓ Saved icon_linea_100_cem.png")

def generate_icon_radar():
    s = 256
    img = Image.new("RGBA", (s, s), (0, 0, 0, 0))
    draw = ImageDraw.Draw(img)
    draw.rounded_rectangle([12, 12, 244, 244], radius=48, fill=(15, 23, 42, 255), outline=(56, 189, 248, 255), width=4)
    cx, cy = 128, 128
    for r in [30, 58, 86]:
        draw.ellipse([cx - r, cy - r, cx + r, cy + r], outline=(56, 189, 248, 140), width=2)
    draw.line([(cx, cy - 90), (cx, cy + 90)], fill=(56, 189, 248, 100), width=1)
    draw.line([(cx - 90, cy), (cx + 90, cy)], fill=(56, 189, 248, 100), width=1)
    # Glowing radar sweep blip
    draw.ellipse([cx + 38, cy - 35, cx + 52, cy - 21], fill=(245, 158, 11, 255))
    draw.ellipse([cx - 8, cy - 8, cx + 8, cy + 8], fill=(56, 189, 248, 255))
    img.save("assets/icons/icon_radar_gps_tactico.png")
    print("✓ Saved icon_radar_gps_tactico.png")

def generate_icon_family_card():
    s = 256
    img = Image.new("RGBA", (s, s), (0, 0, 0, 0))
    draw = ImageDraw.Draw(img)
    draw.rounded_rectangle([12, 12, 244, 244], radius=48, fill=(13, 148, 136, 255), outline=(45, 212, 191, 255), width=4)
    # Card shape
    draw.rounded_rectangle([44, 54, 212, 202], radius=16, fill=(255, 255, 255, 245), outline=(15, 118, 110, 255), width=3)
    # Photo frame inside card
    draw.rounded_rectangle([58, 70, 112, 134], radius=8, fill=(204, 251, 241, 255), outline=(13, 148, 136, 255), width=2)
    # Card lines
    draw.rectangle([124, 76, 198, 86], fill=(15, 118, 110, 255))
    draw.rectangle([124, 96, 188, 104], fill=(13, 148, 136, 200))
    draw.rectangle([124, 114, 178, 122], fill=(13, 148, 136, 150))
    # Bottom emergency pill
    draw.rounded_rectangle([58, 154, 198, 188], radius=8, fill=(225, 29, 72, 255))
    draw.text((128, 171), "SOS FAMILIA", fill=(255, 255, 255, 255), font=get_font(13, bold=True), anchor="mm")
    img.save("assets/icons/icon_carnet_sos_familia.png")
    print("✓ Saved icon_carnet_sos_familia.png")

generate_icon_114()
generate_icon_105()
generate_icon_100()
generate_icon_radar()
generate_icon_family_card()

# ==============================================================================
# 4. ILLUSTRATIONS / EMPTY STATES (800x600)
# ==============================================================================
os.makedirs("assets/images/illustrations", exist_ok=True)

def generate_illustration_empty():
    w, h = 800, 600
    img = Image.new("RGBA", (w, h), (15, 23, 42, 255))
    draw = ImageDraw.Draw(img)
    
    # Soft background concentric circles
    cx, cy = 400, 250
    for r in [220, 160, 100]:
        draw.ellipse([cx - r, cy - r, cx + r, cy + r], outline=(56, 189, 248, 30), width=2)
        
    # Large stylized magnifying glass
    glass_cx, glass_cy, glass_r = 370, 230, 85
    draw.ellipse([glass_cx - glass_r, glass_cy - glass_r, glass_cx + glass_r, glass_cy + glass_r], outline=(56, 189, 248, 255), width=14, fill=(30, 41, 59, 220))
    # Glass handle
    draw.line([(glass_cx + 60, glass_cy + 60), (glass_cx + 140, glass_cy + 140)], fill=(2, 132, 199, 255), width=22)
    draw.line([(glass_cx + 60, glass_cy + 60), (glass_cx + 140, glass_cy + 140)], fill=(56, 189, 248, 255), width=12)
    
    # Question mark inside glass
    draw.text((glass_cx, glass_cy), "?", fill=(56, 189, 248, 220), font=get_font(90, bold=True), anchor="mm")
    
    # Messages
    f_title = get_font(34, bold=True)
    f_body = get_font(20, bold=False)
    draw.text((w // 2, 430), "No se encontraron casos registrados", fill=(255, 255, 255, 255), font=f_title, anchor="mm")
    draw.text((w // 2, 480), "Verifica la ortografía del nombre, DNI o selecciona 'Todos los departamentos'", fill=(148, 163, 184, 255), font=f_body, anchor="mm")
    draw.text((w // 2, 515), "Si deseas reportar una nueva desaparición, usa el botón de emergencia 'Reportar'", fill=(56, 189, 248, 255), font=get_font(18, bold=True), anchor="mm")
    
    img.save("assets/images/illustrations/illustration_sin_resultados.png")
    print("✓ Saved illustration_sin_resultados.png")

def generate_illustration_reunion():
    w, h = 800, 600
    img = Image.new("RGBA", (w, h), (15, 23, 42, 255))
    draw = ImageDraw.Draw(img)
    
    # Warm glowing sun/hearth in background
    cx, cy = 400, 240
    for r in [200, 150, 100]:
        draw.ellipse([cx - r, cy - r, cx + r, cy + r], fill=(16, 185, 129, 25))
    draw.ellipse([cx - 80, cy - 80, cx + 80, cy + 80], fill=(16, 185, 129, 180), outline=(52, 211, 153, 255), width=6)
    
    # Large white checkmark
    check = [(cx - 40, cy), (cx - 10, cy + 35), (cx + 45, cy - 25)]
    draw.line(check, fill=(255, 255, 255, 255), width=14, joint="curve")
    
    f_title = get_font(34, bold=True)
    f_body = get_font(20, bold=False)
    draw.text((w // 2, 420), "¡Caso Resuelto: Persona Localizada!", fill=(52, 211, 153, 255), font=f_title, anchor="mm")
    draw.text((w // 2, 470), "Gracias a la colaboración ciudadana y las alertas comunitarias,", fill=(241, 245, 249, 255), font=f_body, anchor="mm")
    draw.text((w // 2, 505), "este ciudadano ya se encuentra protegido y reunido con sus seres queridos.", fill=(148, 163, 184, 255), font=f_body, anchor="mm")
    
    img.save("assets/images/illustrations/illustration_caso_resuelto.png")
    print("✓ Saved illustration_caso_resuelto.png")

generate_illustration_empty()
generate_illustration_reunion()

# ==============================================================================
# 5. MOCKUPS (1200x800)
# ==============================================================================
os.makedirs("assets/images/mockups", exist_ok=True)

def generate_mockup_carnet():
    w, h = 1200, 800
    img = Image.new("RGBA", (w, h), (11, 19, 43, 255))
    draw = ImageDraw.Draw(img)
    
    # Background glowing grid
    for x in range(0, w, 60):
        draw.line([(x, 0), (x, h)], fill=(56, 189, 248, 20), width=1)
    for y in range(0, h, 60):
        draw.line([(0, y), (w, y)], fill=(56, 189, 248, 20), width=1)
        
    # Title
    f_header = get_font(36, bold=True)
    f_sub = get_font(20, bold=False)
    draw.text((w // 2, 60), "CARNET DIGITAL DE IDENTIFICACIÓN SOS", fill=(255, 255, 255, 255), font=f_header, anchor="mm")
    draw.text((w // 2, 100), "Herramienta Preventiva Familiar • Red Ciudadana de Protección", fill=(56, 189, 248, 255), font=f_sub, anchor="mm")
    
    # 3D Card Mockup (Anverso)
    card_w, card_h = 440, 270
    c1_x, c1_y = 130, 220
    # Shadow
    draw.rounded_rectangle([c1_x + 12, c1_y + 12, c1_x + card_w + 12, c1_y + card_h + 12], radius=22, fill=(0, 0, 0, 160))
    # Card body
    draw.rounded_rectangle([c1_x, c1_y, c1_x + card_w, c1_y + card_h], radius=22, fill=(248, 250, 252, 255), outline=(14, 165, 233, 255), width=3)
    # Card Header strip
    draw.rounded_rectangle([c1_x, c1_y, c1_x + card_w, c1_y + 60], radius=22, fill=(15, 23, 42, 255))
    draw.rectangle([c1_x, c1_y + 35, c1_x + card_w, c1_y + 60], fill=(15, 23, 42, 255))
    draw.text((c1_x + 20, c1_y + 30), "PERÚ • CARNET SOS NIÑO/A", fill=(255, 255, 255, 255), font=get_font(18, bold=True), anchor="lm")
    # Photo placeholder
    draw.rounded_rectangle([c1_x + 22, c1_y + 75, c1_x + 130, c1_y + 205], radius=12, fill=(226, 232, 240, 255), outline=(2, 132, 199, 255), width=2)
    draw.text((c1_x + 76, c1_y + 140), "FOTO HD\n720p", fill=(100, 116, 139, 255), font=get_font(14, bold=True), anchor="mm")
    # Info lines
    draw.text((c1_x + 145, c1_y + 90), "NOMBRES: LUCÍA TORRES M.", fill=(15, 23, 42, 255), font=get_font(15, bold=True))
    draw.text((c1_x + 145, c1_y + 115), "EDAD: 8 AÑOS • DNI: 74839201", fill=(71, 85, 105, 255), font=get_font(13, bold=False))
    draw.text((c1_x + 145, c1_y + 140), "GRUPO SANGUÍNEO: O+", fill=(225, 29, 72, 255), font=get_font(13, bold=True))
    draw.text((c1_x + 145, c1_y + 165), "TELÉFONO SOS: 987 654 321", fill=(2, 132, 199, 255), font=get_font(13, bold=True))
    # Bottom emergency bar
    draw.rounded_rectangle([c1_x, c1_y + card_h - 40, c1_x + card_w, c1_y + card_h], radius=22, fill=(225, 29, 72, 255))
    draw.rectangle([c1_x, c1_y + card_h - 40, c1_x + card_w, c1_y + card_h - 20], fill=(225, 29, 72, 255))
    draw.text((c1_x + card_w // 2, c1_y + card_h - 20), "EN CASO DE EXTRAVÍO LLAMAR AL 114", fill=(255, 255, 255, 255), font=get_font(14, bold=True), anchor="mm")

    # 3D Card Mockup (Reverso)
    c2_x, c2_y = 630, 220
    draw.rounded_rectangle([c2_x + 12, c2_y + 12, c2_x + card_w + 12, c2_y + card_h + 12], radius=22, fill=(0, 0, 0, 160))
    draw.rounded_rectangle([c2_x, c2_y, c2_x + card_w, c2_y + card_h], radius=22, fill=(248, 250, 252, 255), outline=(16, 185, 129, 255), width=3)
    # QR Code placeholder
    draw.rounded_rectangle([c2_x + 26, c2_y + 35, c2_x + 130, c2_y + 140], radius=10, fill=(15, 23, 42, 255))
    draw.text((c2_x + 78, c2_y + 88), "CÓDIGO\nQR SOS", fill=(255, 255, 255, 255), font=get_font(15, bold=True), anchor="mm")
    draw.text((c2_x + 145, c2_y + 50), "ALERGIAS / CONDICIÓN MÉDICA:", fill=(15, 23, 42, 255), font=get_font(13, bold=True))
    draw.text((c2_x + 145, c2_y + 72), "• Ninguna conocida", fill=(71, 85, 105, 255), font=get_font(13, bold=False))
    draw.text((c2_x + 145, c2_y + 95), "CONTACTO DE RESPALDO:", fill=(15, 23, 42, 255), font=get_font(13, bold=True))
    draw.text((c2_x + 145, c2_y + 117), "• Mamá: 981 234 567", fill=(13, 148, 136, 255), font=get_font(13, bold=True))
    # Bottom note
    draw.rounded_rectangle([c2_x, c2_y + card_h - 40, c2_x + card_w, c2_y + card_h], radius=22, fill=(13, 148, 136, 255))
    draw.rectangle([c2_x, c2_y + card_h - 40, c2_x + card_w, c2_y + card_h - 20], fill=(13, 148, 136, 255))
    draw.text((c2_x + card_w // 2, c2_y + card_h - 20), "EXPEDIDO POR RED CIUDADANA ALERTA PERÚ", fill=(255, 255, 255, 255), font=get_font(13, bold=True), anchor="mm")
    
    # Feature Callouts
    draw.text((w // 2, 570), "⚡ CARACTERÍSTICAS DEL KIT DIGITAL:", fill=(56, 189, 248, 255), font=get_font(22, bold=True), anchor="mm")
    features = [
        "1. Generación instantánea en PDF para billetera o bolsillo",
        "2. Código QR de auxilio para lectura policial y comunitaria",
        "3. Activación de alerta inmediata sin pérdida de tiempo en la Hora Dorada"
    ]
    for i, f in enumerate(features):
        draw.text((w // 2, 620 + i * 40), f, fill=(241, 245, 249, 255), font=get_font(19, bold=False), anchor="mm")
        
    img.save("assets/images/mockups/mockup_carnet_sos_3d.png")
    print("✓ Saved mockup_carnet_sos_3d.png")

def generate_mockup_afiche():
    w, h = 1200, 800
    img = Image.new("RGBA", (w, h), (15, 23, 42, 255))
    draw = ImageDraw.Draw(img)
    
    # Title
    draw.text((w // 2, 60), "AFICHE OFICIAL DE BÚSQUEDA Y DIFUSIÓN DIGITAL", fill=(255, 255, 255, 255), font=get_font(34, bold=True), anchor="mm")
    draw.text((w // 2, 100), "Optimizado para Redes Sociales, WhatsApp e Impresión Comunitaria", fill=(244, 63, 94, 255), font=get_font(20, bold=False), anchor="mm")
    
    # Poster Mockup Box (Centered)
    pw, ph = 420, 580
    px, py = (w - pw) // 2, 150
    # Shadow
    draw.rounded_rectangle([px + 14, py + 14, px + pw + 14, py + ph + 14], radius=16, fill=(0, 0, 0, 180))
    # Poster body
    draw.rounded_rectangle([px, py, px + pw, py + ph], radius=16, fill=(255, 255, 255, 255), outline=(225, 29, 72, 255), width=4)
    # Crimson header
    draw.rounded_rectangle([px, py, px + pw, py + 95], radius=16, fill=(225, 29, 72, 255))
    draw.rectangle([px, py + 60, px + pw, py + 95], fill=(225, 29, 72, 255))
    draw.text((px + pw // 2, py + 45), "SE BUSCA", fill=(255, 255, 255, 255), font=get_font(42, bold=True), anchor="mm")
    draw.text((px + pw // 2, py + 80), "ALERTA DE DESAPARICIÓN", fill=(254, 205, 211, 255), font=get_font(16, bold=True), anchor="mm")
    
    # Photo box
    draw.rounded_rectangle([px + 70, py + 115, px + pw - 70, py + 345], radius=12, fill=(241, 245, 249, 255), outline=(203, 213, 225, 255), width=2)
    draw.text((px + pw // 2, py + 230), "RETRATO HD\nNATIVO", fill=(148, 163, 184, 255), font=get_font(24, bold=True), anchor="mm")
    
    # Name & details
    draw.text((px + pw // 2, py + 375), "MARÍA FERNANDA FLORES", fill=(15, 23, 42, 255), font=get_font(22, bold=True), anchor="mm")
    draw.text((px + pw // 2, py + 405), "14 AÑOS • LIMA, SAN JUAN DE LURIGANCHO", fill=(71, 85, 105, 255), font=get_font(14, bold=True), anchor="mm")
    draw.text((px + pw // 2, py + 430), "Visto por última vez: 02 de Noviembre de 2026", fill=(100, 116, 139, 255), font=get_font(13, bold=False), anchor="mm")
    
    # Call to action footer
    draw.rounded_rectangle([px + 20, py + 465, px + pw - 20, py + 555], radius=14, fill=(15, 23, 42, 255))
    draw.text((px + pw // 2, py + 490), "SI TIENES INFORMACIÓN LLAMA AL:", fill=(251, 191, 36, 255), font=get_font(14, bold=True), anchor="mm")
    draw.text((px + pw // 2, py + 525), "📞 LÍNEA 114 (GRATUITA 24/7)", fill=(255, 255, 255, 255), font=get_font(20, bold=True), anchor="mm")
    
    img.save("assets/images/mockups/mockup_afiche_digital.png")
    print("✓ Saved mockup_afiche_digital.png")

generate_mockup_carnet()
generate_mockup_afiche()

# ==============================================================================
# 6. THUMBNAILS (400x300)
# ==============================================================================
os.makedirs("assets/images/thumbnails", exist_ok=True)

def generate_thumbnails():
    thumbs = [
        ("thumb_menor_edad.png", (225, 29, 72), "MENORES DE EDAD", "Alertas Amber prioritarias"),
        ("thumb_adulto_mayor.png", (245, 158, 11), "ADULTOS MAYORES", "Protección y extravío senil"),
        ("thumb_comisaria_gps.png", (2, 132, 199), "COMISARÍAS GPS", "Rutas y dependencias cercanas"),
        ("thumb_pistas_comunidad.png", (16, 185, 129), "PISTAS CIUDADANAS", "Colaboración comunitaria segura")
    ]
    
    for filename, col, title, sub in thumbs:
        img = Image.new("RGBA", (400, 300), (15, 23, 42, 255))
        draw = ImageDraw.Draw(img)
        # Background gradient block
        draw.rounded_rectangle([16, 16, 384, 284], radius=24, fill=(30, 41, 59, 255), outline=col, width=3)
        # Colored hero pill
        draw.rounded_rectangle([36, 36, 120, 120], radius=18, fill=(*col, 40), outline=col, width=2)
        draw.ellipse([64, 64, 92, 92], fill=col)
        # Title and sub
        draw.text((36, 170), title, fill=(255, 255, 255, 255), font=get_font(24, bold=True))
        draw.text((36, 215), sub, fill=(148, 163, 184, 255), font=get_font(16, bold=False))
        # Arrow indicator
        draw.text((345, 235), "→", fill=col, font=get_font(28, bold=True), anchor="mm")
        img.save(os.path.join("assets/images/thumbnails", filename))
        print(f"✓ Saved {filename}")

generate_thumbnails()

print("\n🎉 All 19 high-resolution assets generated successfully in assets/!")
