# Guía Paso a Paso para Subir a Google Play Console (`Alerta Desaparecidos Perú`)

Esta carpeta contiene los archivos listos y las respuestas exactas alineadas con el código actual del paquete Play Store (`com.shamirdhc.alerta_desaparecidos`).

> ⚠️ **Importante antes de enviar a revisión:** Asegúrate de haber autorizado y ejecutado el despliegue de las páginas web legales (`privacidad.html`, `terminos.html`, `eliminar-cuenta.html`) en `https://pnpalerta.web.app` antes de pulsar **Enviar cambios a revisión** en Google Play Console, ya que Google valida que esos enlaces respondan `HTTP 200`.

---

## 1. Archivos listos para subir en Play Console
- **App Bundle firmado (`.aab`)**: `build/app/outputs/bundle/playStoreRelease/app-playStore-release.aab`
  - `targetSdkVersion`: **36 (Android 16)**
  - `minSdkVersion`: **23**
  - Sin `REQUEST_INSTALL_PACKAGES`, sin `AD_ID`, sin `ACCESS_ADSERVICES_*`, sin auto-actualizador OTA.
  - Librerías nativas `arm64-v8a` y `x86_64` verificadas con alineación **16 KB**.
- **Ícono de la app (512 × 512 PNG)**: `store_assets/play_store/icono_512x512.png`
- **Gráfico de funciones (1024 × 500 PNG)**: `store_assets/play_store/feature_graphic_1024x500.png`
- **Capturas de pantalla (pendientes de tomar sobre la versión actual)**:
  - Toma entre **4 y 6 capturas** en teléfono (y opcional 2 en tablet) usando la build actual **sin textos antiguos** como *"114 PNP"* o *"Nota Oficial"* para evitar rechazo por discrepancia con la política ciudadana independiente.
  - Pantallas recomendadas: (1) Alertas AMBER / Personas Desaparecidas, (2) Ficha con comentarios y botón de reporte/bloqueo, (3) Directorio de comisarías / mapa, (4) Mi Familia Segura (Carnet / Afiche), (5) Acerca de / Aviso independiente.

---

## 2. Ficha de Play Store (`Crecimiento -> Presencia en Play Store -> Ficha principal`)

- **Nombre de la app (máx. 30 caracteres):**
  `Alerta Desaparecidos Perú`
- **Descripción breve (máx. 80 caracteres):**
  `Alertas ciudadanas AMBER, búsqueda comunitaria y directorio 114/105 en Perú.`
- **Descripción completa (lista para copiar):**
```text
Alerta Desaparecidos Perú es una plataforma ciudadana independiente de apoyo comunitario para la difusión rápida de alertas de personas desaparecidas, alertas AMBER, orientación preventiva familiar y acceso directo a líneas de emergencia en el Perú.

FUNCIONES PRINCIPALES:
• Alertas AMBER y Casos Activos: Consulta alertas de personas desaparecidas filtrables por departamento, edad y fecha, con fichas claras diseñadas para difusión rápida en redes solidarias.
• Pistas Ciudadanas Moderadas: Aporta información de avistamiento con geolocalización opcional. Todos los comentarios cuentan con filtros de moderación automatizada, reportes in-app y bloqueo inmediato de usuarios.
• Mi Familia Segura (Almacenamiento Local Cifrado): Guarda preventivamente la ficha y fotografía de niños, adultos mayores o familiares vulnerables de forma cifrada en tu dispositivo para generar un Carnet o Afiche de búsqueda al instante ante una emergencia.
• Directorio Rápido de Emergencias: Ubicación y marcado directo de comisarías cercanas, Centros Emergencia Mujer (CEM Línea 100), Central de Emergencias 105 y Línea 114.
• Bilingüe e Inclusiva: Interfaz disponible en Español y Runasimi (Quechua).

AVISO DE INDEPENDENCIA Y FUENTES DE INFORMACIÓN:
Esta aplicación es una iniciativa ciudadana independiente y NO es una aplicación oficial ni representa a la Policía Nacional del Perú (PNP) ni a ninguna entidad gubernamental. La información pública referencial de casos se consulta a partir de portales públicos de difusión como https://desaparecidosenperu.policia.gob.pe y aportes ciudadanos moderados. Ante cualquier emergencia o avistamiento real, comunícate directamente con las líneas gratuitas 114 o 105.
```

---

## 3. Contenido de la aplicación (`Políticas -> Contenido de la aplicación`)

### A. Política de privacidad
- **URL:** `https://pnpalerta.web.app/privacidad.html`

### B. Acceso a la aplicación (App Access)
- Marca: **"Es posible que algunas funciones estén restringidas" / "Todas las funciones o parte de ellas están restringidas"** (o describe claramente ambos caminos):
  - **Acceso Ciudadano (Principal):** Libre ingreso desde la pantalla inicial mediante **"¿Emergencia? Ver alertas activas ahora"** (modo consulta rápida) o llenando datos básicos de colaborador ciudadano (sin SMS/OTP bloqueante).
  - **Acceso Administrativo (`Acceso de Gestión`):** Es exclusivo para moderadores internos autorizados de la plataforma mediante Google Sign-In en lista blanca (`colección policias`), **no requerido** para probar todas las funciones ciudadanas (alertas AMBER, búsqueda, pistas/comentarios, reportes/bloqueo UGC, directorio, Mi Familia Segura, perfil y eliminación de cuenta). Si necesitas que el revisor evalúe también el panel de gestión, crea una cuenta demo temporal y coloca aquí su correo/acceso de prueba; de lo contrario, indica explícitamente que esa pantalla es solo para moderadores internos y todo el flujo público ciudadano es accesible de inmediato.

### C. Anuncios
- **"No, mi app no contiene anuncios."** (El SDK `AD_ID` fue removido del sabor `playStore`).

### D. Público objetivo y contenido
- **Grupo de edad objetivo recomendado:** **18 o más** (o **13-15, 16-17, 18+** si no marcas menores de 13 años).
  - ⚠️ **No marques niños menores de 13 años**, ya que no es una app dirigida al público infantil ni diseñada bajo el programa *Families*.

### E. Clasificación de contenido (IARC)
- Categoría: **Social / Utilidad / Seguridad ciudadana** (o *Comunicación / Herramientas*).
- Marca **SÍ** en **Contenido generado por usuarios (UGC)** / **Interacción entre usuarios** e indica que existe moderación previa, reporte in-app de abuso y bloqueo instantáneo de usuarios.
- Marca **SÍ** en compartir ubicación física solo cuando el usuario elige usar el radar GPS o adjuntar coordenadas en una pista.

### F. Aplicaciones gubernamentales (Government Apps)
- **¿Tu app pertenece a un gobierno o representa a una entidad gubernamental?** → **NO**.
- Si Play Console consulta sobre fuentes de información pública/emergencias:
  - Explica que es una **plataforma ciudadana independiente** que no representa al Estado peruano ni a la PNP, incluye aviso visible de no afiliación en Bienvenida y Acerca de, y cita el portal público `https://desaparecidosenperu.policia.gob.pe`.

### G. Seguridad infantil (Estándares CSAE 2026)
- La app cuenta con **tolerancia cero** frente a abuso y explotación sexual infantil (CSAE), visible antes de publicar en el diálogo legal (`LegalDisclaimerDialog`), en [terminos.html](https://pnpalerta.web.app/terminos.html) y en el menú de **Reportar comentario** (opción *"Contenido grave / Seguridad infantil (CSAE)"*).
- URL pública de estándares publicada: `https://pnpalerta.web.app/terminos.html`
- Indica el correo oficial de contacto de seguridad (`Point of Contact`) que administras en Play Console.

---

## 4. Seguridad de los datos (`Data Safety`)

### Resumen general
- ¿Recopila o comparte la app alguno de los tipos de datos obligatorios? → **Sí**.
- ¿Todos los datos recopilados se cifran en tránsito? → **Sí** (HTTPS/TLS + `usesCleartextTraffic="false"`).
- ¿Ofreces una forma para que los usuarios soliciten la eliminación de su cuenta y datos? → **Sí**:
  - **En la app:** Menú de usuario / Mi Perfil → *"Eliminar mi cuenta y datos"*.
  - **URL web pública de eliminación:** `https://pnpalerta.web.app/eliminar-cuenta.html`

### Tipos de datos declarados según el código fuente
1. **Ubicación**
   - *Ubicación aproximada* y *Ubicación precisa*: **Recopilada**, **Opcional** (controlado por el usuario para radar GPS de comisarías cercanas, alertas por zona y georreferencia opcional en pistas).
   - Finalidad: *Funcionalidad de la app*.
   - ¿Compartida con terceros?: **No** (se procesa en tu proyecto Firebase/Google Maps).
2. **Información personal**
   - *Nombre*, *Dirección de correo electrónico* (cuando el usuario opta por Google Sign-In) y *Número de teléfono* (si el ciudadano decide ingresarlo en su perfil o pista).
   - **Recopilada**, **Opcional / Iniciada por el usuario**.
   - Finalidad: *Funcionalidad de la app, Administración de la cuenta, Prevención de fraudes / seguridad*.
3. **Mensajes / Contenido del usuario (Comentarios y Pistas)**
   - **Recopilado**, **Opcional** (comentarios públicos/pistas y reportes de moderación `reportes_ugc`).
   - Finalidad: *Funcionalidad de la app, Moderación y seguridad comunitaria*.
4. **Fotos**
   - **Opcional** (fotografías de perfil familiar en *Mi Familia Segura* se cifran localmente en el dispositivo y solo salen del teléfono si el ciudadano decide compartir un afiche/carnet o aportar evidencia visual).
5. **Actividad en la app e Información/rendimiento + Identificadores de dispositivo**
   - *Registros de fallos / Diagnóstico* (`firebase_crashlytics`), *Interacciones en la app* (`firebase_analytics`) e *ID/Token de dispositivo* (`firebase_messaging` para notificaciones push de alertas AMBER).
   - Finalidad: *Análisis, Seguridad, Cumplimiento y Notificaciones críticas*.

---

## 5. Prueba cerrada obligatoria (si tu cuenta Play Console es personal nueva)
Si creaste una cuenta personal de Play Console después de noviembre de 2023, Google exige antes de habilitar Producción:
1. Subir `app-playStore-release.aab` a **Prueba cerrada (Closed testing)**.
2. Agregar al menos **12 testers reales** (por correo Google) y lograr que **al menos 12 estén activos de forma continua durante 14 días**.
3. Recién al cumplirse los 14 días continuos Play Console desbloqueará el botón **Solicitar acceso a producción**.
