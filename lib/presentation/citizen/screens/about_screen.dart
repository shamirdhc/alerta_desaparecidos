import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../common/assets/app_assets.dart';

class AboutScreen extends StatefulWidget {
  final VoidCallback? onBack;

  const AboutScreen({super.key, this.onBack});

  @override
  State<AboutScreen> createState() => _AboutScreenState();
}

class _AboutScreenState extends State<AboutScreen> {
  Future<void> _compartirApp() async {
    await Share.share(
      '🚨 *ALERTA DESAPARECIDOS PERÚ*\n'
      'Una plataforma ciudadana y tecnológica para apoyar a las familias en la búsqueda inmediata y prevención en la Hora Dorada.\n\n'
      '📱 Descarga y únete a la red solidaria en: https://pnpalerta.web.app\n'
      'Si tienes información sobre una persona desaparecida, llama gratis a la Línea 114 PNP.',
      subject: 'Alerta Desaparecidos Perú - Red Solidaria',
    );
  }

  Future<void> _llamarLinea114() async {
    final uri = Uri(scheme: 'tel', path: '114');
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF090E17),
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Color(0xFF070B12),
              Color(0xFF0F172A),
              Color(0xFF0A101D),
            ],
          ),
        ),
        child: SafeArea(
          child: Column(
            children: [
              // Cabecera Superior Táctica
              _buildTopBar(context),

              // Contenido Desplazable con Historia Humana
              Expanded(
                child: Align(
                  alignment: Alignment.topCenter,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 780),
                    child: SingleChildScrollView(
                      physics: const BouncingScrollPhysics(),
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                      child: Column(
                    children: [
                      // 1. Hero Institucional con Propósito
                      _buildHeroSection(),

                      const SizedBox(height: 20),

                      // 2. Imagen 1 y Manifiesto de Esperanza ("Detrás de cada Alerta hay un Latido")
                      _buildReencuentroImageCard(),

                      const SizedBox(height: 20),

                      // 3. Nuestra Razón de Ser: La Hora Dorada y Empatía Humana
                      _buildHumanMissionCard(),

                      const SizedBox(height: 20),

                      // 4. Pilares de Protección y Solidaridad
                      _buildImpactPillars(),

                      const SizedBox(height: 20),

                      // 5. Imagen 2: Policía y Comunidad Unidos
                      _buildCommunityImageCard(),

                      const SizedBox(height: 20),

                      // 6. Quiénes Integran Este Proyecto (Equipo Fundador Unificado)
                      _buildFoundersTeamCard(),

                      const SizedBox(height: 20),

                      // 7. Aviso de Independencia y Compromiso Cívico
                      _buildIndependenceNoticeCard(),

                      const SizedBox(height: 24),

                      // 8. Botonera Final de Acción Solidaria
                      _buildSolidarityActionFooter(),

                      const SizedBox(height: 30),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    ),
  ),
);
}

  Widget _buildTopBar(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: const Color(0xFF0B132B).withValues(alpha: 0.8),
        border: Border(
          bottom: BorderSide(
            color: Colors.white.withValues(alpha: 0.08),
            width: 1,
          ),
        ),
      ),
      child: Row(
        children: [
          IconButton(
            onPressed: () {
              if (widget.onBack != null) {
                widget.onBack!();
              } else if (Navigator.of(context).canPop()) {
                Navigator.of(context).pop();
              }
            },
            icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.white, size: 20),
            tooltip: 'Volver',
            style: IconButton.styleFrom(
              backgroundColor: Colors.white.withValues(alpha: 0.08),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
          ),
          const SizedBox(width: 12),
          const Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'NUESTRO PROPÓSITO',
                style: TextStyle(
                  color: Color(0xFF38BDF8),
                  fontSize: 10,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 1.0,
                ),
              ),
              Text(
                'Acerca de la Plataforma',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.2,
                ),
              ),
            ],
          ),
          const Spacer(),
          IconButton(
            onPressed: _compartirApp,
            icon: const Icon(Icons.share_rounded, color: Color(0xFF38BDF8), size: 20),
            tooltip: 'Compartir iniciativa',
            style: IconButton.styleFrom(
              backgroundColor: const Color(0xFF0284C7).withValues(alpha: 0.18),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeroSection() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFF0F1E36),
            Color(0xFF1E293B),
            Color(0xFF111E33),
          ],
        ),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: const Color(0xFF38BDF8).withValues(alpha: 0.45),
          width: 1.4,
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF0284C7).withValues(alpha: 0.22),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.4),
            blurRadius: 12,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        children: [
          // Emblema con Sello de Verificación
          Stack(
            clipBehavior: Clip.none,
            children: [
              Container(
                width: 76,
                height: 76,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: const LinearGradient(
                    colors: [Color(0xFF38BDF8), Color(0xFF0284C7)],
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF0284C7).withValues(alpha: 0.5),
                      blurRadius: 16,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Image.asset(
                  AppAssets.iconAppBase,
                  fit: BoxFit.contain,
                ),
              ),
              Positioned(
                bottom: -2,
                right: -2,
                child: Container(
                  padding: const EdgeInsets.all(3),
                  decoration: const BoxDecoration(
                    color: Color(0xFF0F172A),
                    shape: BoxShape.circle,
                  ),
                  child: Image.asset(
                    AppAssets.badgeVerificadoOficial,
                    width: 26,
                    height: 26,
                  ),
                ),
              ),
            ],
          ).animate().scale(duration: 600.ms, curve: Curves.easeOutBack),

          const SizedBox(height: 14),

          // Badge Táctico de Vocación
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: const Color(0xFFF59E0B).withValues(alpha: 0.18),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: const Color(0xFFF59E0B).withValues(alpha: 0.6),
                width: 1,
              ),
            ),
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.favorite_rounded, color: Color(0xFFF59E0B), size: 12),
                SizedBox(width: 5),
                Text(
                  'VOCACIÓN DE SERVICIO & SOLIDARIDAD CIUDADANA',
                  style: TextStyle(
                    color: Color(0xFFFCD34D),
                    fontSize: 9.5,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 0.5,
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 10),

          const Text(
            'Alerta Desaparecidos Perú',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 23,
              fontWeight: FontWeight.w900,
              color: Colors.white,
              letterSpacing: -0.3,
            ),
          ),

          const SizedBox(height: 6),

          Text(
            'Tecnología con alma creada para que ninguna familia peruana enfrente la soledad de una búsqueda sin respuesta.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 13,
              color: Colors.white.withValues(alpha: 0.85),
              height: 1.4,
              fontWeight: FontWeight.w400,
            ),
          ),
        ],
      ),
    );
  }

  /// Imagen de Alto Impacto: Reencuentro Familiar y Lágrimas de Alivio
  Widget _buildReencuentroImageCard() {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: const Color(0xFFF59E0B).withValues(alpha: 0.4),
          width: 1.4,
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFFF59E0B).withValues(alpha: 0.15),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.45),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(19),
        child: Stack(
          children: [
            // Imagen Fotográfica Fotorrealista
            AspectRatio(
              aspectRatio: 16 / 9.5,
              child: Image.asset(
                AppAssets.imageReencuentroFamiliar,
                fit: BoxFit.cover,
                errorBuilder: (context, error, stackTrace) {
                  return Container(
                    color: const Color(0xFF1E293B),
                    child: const Center(
                      child: Icon(Icons.family_restroom_rounded, color: Colors.white38, size: 48),
                    ),
                  );
                },
              ),
            ),

            // Sombreado Degradado Cinematográfico
            Positioned.fill(
              child: Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.transparent,
                      Colors.black.withValues(alpha: 0.2),
                      Colors.black.withValues(alpha: 0.85),
                    ],
                    stops: const [0.4, 0.65, 1.0],
                  ),
                ),
              ),
            ),

            // Texto Emocional en la Base de la Imagen
            Positioned(
              left: 14,
              right: 14,
              bottom: 12,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: const Color(0xFF10B981).withValues(alpha: 0.9),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.favorite_rounded, color: Colors.white, size: 11),
                        SizedBox(width: 4),
                        Text(
                          'EL VALOR DE UN REENCUENTRO',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 9.5,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 0.4,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 5),
                  const Text(
                    '“Detrás de cada alerta no hay un expediente ni una cifra: hay una madre sin dormir y un hogar esperando un abrazo.”',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 12.5,
                      fontStyle: FontStyle.italic,
                      fontWeight: FontWeight.w600,
                      height: 1.3,
                      shadows: [
                        Shadow(color: Colors.black, blurRadius: 4),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHumanMissionCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: const Color(0xFF0F172A),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.12),
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.3),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: const Color(0xFFEF4444).withValues(alpha: 0.18),
                  shape: BoxShape.circle,
                  border: Border.all(color: const Color(0xFFEF4444).withValues(alpha: 0.4)),
                ),
                child: const Icon(Icons.alarm_on_rounded, color: Color(0xFFEF4444), size: 20),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'LA HORA DORADA SALVA VIDAS',
                      style: TextStyle(
                        color: Color(0xFFEF4444),
                        fontSize: 10.5,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 0.6,
                      ),
                    ),
                    Text(
                      'No se debe esperar 24 horas',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            'Existe el mito doloroso de que para denunciar una desaparición se debe aguardar 24 o 48 horas. La ley peruana y el sentido común dictan lo contrario: los primeros minutos son decisivos.\n\nEsta plataforma nace para que cualquier familia pueda generar de inmediato un afiche oficial de difusión masiva, activar los códigos de emergencia y poner en alerta a la comunidad y a la policía antes de que se pierda la pista.',
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.82),
              fontSize: 12.5,
              height: 1.45,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildImpactPillars() {
    return Column(
      children: [
        _buildPillarTile(
          icon: Icons.notifications_active_rounded,
          color: const Color(0xFFF59E0B),
          title: 'Difusión Inmediata Alerta Amber',
          description:
              'Prioridad de máxima urgencia para menores de edad y mujeres en situación de riesgo según el D.L. N° 1428.',
        ),
        const SizedBox(height: 10),
        _buildPillarTile(
          icon: Icons.badge_rounded,
          color: const Color(0xFF0284C7),
          title: 'Kit Digital "Mi Familia Segura"',
          description:
              'Carnets SOS de bolsillo con foto de alta resolución y código QR para actuar de inmediato si un hijo o adulto mayor se extravía.',
        ),
        const SizedBox(height: 10),
        _buildPillarTile(
          icon: Icons.shield_rounded,
          color: const Color(0xFF10B981),
          title: 'Cercanía Policial en Todo el País',
          description:
              'Geolocalización en tiempo real de más de 1,300 comisarías PNP y centros CEM del MIMP para auxilio presencial inmediato.',
        ),
      ],
    );
  }

  Widget _buildPillarTile({
    required IconData icon,
    required Color color,
    required String title,
    required String description,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFF0F172A).withValues(alpha: 0.9),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: color.withValues(alpha: 0.35),
          width: 1.1,
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(9),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: color.withValues(alpha: 0.4), width: 1),
            ),
            child: Icon(icon, color: color, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  description,
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.75),
                    fontSize: 11.5,
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// Imagen 2: Policía y Comunidad Unidos
  Widget _buildCommunityImageCard() {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: const Color(0xFF38BDF8).withValues(alpha: 0.4),
          width: 1.4,
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF0284C7).withValues(alpha: 0.15),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.45),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(19),
        child: Stack(
          children: [
            AspectRatio(
              aspectRatio: 16 / 9.5,
              child: Image.asset(
                AppAssets.imageComunidadEsperanza,
                fit: BoxFit.cover,
                errorBuilder: (context, error, stackTrace) {
                  return Container(
                    color: const Color(0xFF1E293B),
                    child: const Center(
                      child: Icon(Icons.people_alt_rounded, color: Colors.white38, size: 48),
                    ),
                  );
                },
              ),
            ),
            Positioned.fill(
              child: Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.transparent,
                      Colors.black.withValues(alpha: 0.2),
                      Colors.black.withValues(alpha: 0.85),
                    ],
                    stops: const [0.4, 0.65, 1.0],
                  ),
                ),
              ),
            ),
            Positioned(
              left: 14,
              right: 14,
              bottom: 12,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: const Color(0xFF0284C7).withValues(alpha: 0.9),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.handshake_rounded, color: Colors.white, size: 11),
                        SizedBox(width: 4),
                        Text(
                          'FUERZA COLECTIVA',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 9.5,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 0.4,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 5),
                  const Text(
                    '“Cuando la policía y la ciudadanía caminan de la mano con empatía y tecnología, la esperanza de volver a casa nunca se apaga.”',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 12.5,
                      fontStyle: FontStyle.italic,
                      fontWeight: FontWeight.w600,
                      height: 1.3,
                      shadows: [
                        Shadow(color: Colors.black, blurRadius: 4),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// ÚNICA Sección Institucional y Elegante para los Integrantes
  Widget _buildFoundersTeamCard() {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFF0F1E33),
            Color(0xFF132238),
            Color(0xFF0C182B),
          ],
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: const Color(0xFF38BDF8).withValues(alpha: 0.4),
          width: 1.3,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.35),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(19),
        child: Stack(
          children: [
            // Marca de agua sutil
            Positioned(
              right: -20,
              top: -20,
              child: Opacity(
                opacity: 0.05,
                child: Image.asset(
                  AppAssets.iconAppPolice,
                  width: 160,
                  height: 160,
                ),
              ),
            ),

            Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Título de la Sección
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: const Color(0xFF38BDF8).withValues(alpha: 0.15),
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: const Color(0xFF38BDF8).withValues(alpha: 0.4),
                          ),
                        ),
                        child: const Icon(
                          Icons.diversity_3_rounded,
                          color: Color(0xFF38BDF8),
                          size: 20,
                        ),
                      ),
                      const SizedBox(width: 12),
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'QUIÉNES INTEGRAN ESTA INICIATIVA',
                              style: TextStyle(
                                color: Color(0xFF38BDF8),
                                fontSize: 10,
                                fontWeight: FontWeight.w900,
                                letterSpacing: 0.7,
                              ),
                            ),
                            Text(
                              'Equipo Fundador & Vocación',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 14),

                  Text(
                    'Esta plataforma es impulsada por miembros de la Policía Nacional del Perú que unieron tecnología, empatía y convicción cívica para poner una herramienta moderna en manos de las familias peruanas:',
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.8),
                      fontSize: 12,
                      height: 1.4,
                    ),
                  ),

                  const SizedBox(height: 16),

                  // Perfil 1: S2 PNP Shamir Deyvis HUERTA CCARHUAS
                  _buildMemberRow(
                    gradoYNombre: 'S2 PNP Shamir Deyvis HUERTA CCARHUAS',
                    rol: 'Creador & Desarrollo Tecnológico',
                    detalle:
                        'Suboficial de la Policía Nacional del Perú. Diseñador de la arquitectura tecnológica, georreferenciación y digitalización preventiva al servicio de la ciudadanía.',
                    icon: Icons.code_rounded,
                    accentColor: const Color(0xFF0284C7),
                  ),

                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 10),
                    child: Divider(color: Colors.white12, height: 1),
                  ),

                  // Perfil 2: S2 PNP Noé HURTADO CCARHUAS
                  _buildMemberRow(
                    gradoYNombre: 'S2 PNP Noé HURTADO CCARHUAS',
                    rol: 'Coordinación & Enlace Comunitario',
                    detalle:
                        'Suboficial de la Policía Nacional del Perú. Responsable de la articulación con redes de apoyo social, sensibilización comunitaria y difusión solidaria.',
                    icon: Icons.campaign_rounded,
                    accentColor: const Color(0xFF10B981),
                  ),

                  const SizedBox(height: 14),

                  // Sello de Origen
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.05),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
                    ),
                    child: const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.location_on_rounded, color: Color(0xFF38BDF8), size: 14),
                        SizedBox(width: 6),
                        Text(
                          'Concebido en Andahuaylas, Apurímac — Al servicio de todo el Perú',
                          style: TextStyle(
                            color: Color(0xFF94A3B8),
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMemberRow({
    required String gradoYNombre,
    required String rol,
    required String detalle,
    required IconData icon,
    required Color accentColor,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.all(9),
          decoration: BoxDecoration(
            color: accentColor.withValues(alpha: 0.18),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: accentColor.withValues(alpha: 0.4)),
          ),
          child: Icon(icon, color: accentColor, size: 20),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                gradoYNombre,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 13.5,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 0.2,
                ),
              ),
              const SizedBox(height: 2),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                decoration: BoxDecoration(
                  color: accentColor.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(5),
                ),
                child: Text(
                  rol,
                  style: TextStyle(
                    color: accentColor,
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                detalle,
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.72),
                  fontSize: 11.5,
                  height: 1.35,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildIndependenceNoticeCard() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF1E293B).withValues(alpha: 0.4),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.1),
          width: 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.verified_user_rounded, color: Color(0xFF94A3B8), size: 16),
              SizedBox(width: 8),
              Text(
                'Aviso Cívico e Independencia Institucional',
                style: TextStyle(
                  color: Color(0xFFCBD5E1),
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Esta aplicación es una iniciativa tecnológica independiente y cívica, desarrollada sin fines de lucro para servir de canal solidario entre las familias afectadas, la comunidad y los canales oficiales del Estado peruano.\n\nPara interponer una denuncia formal, acude a la comisaría PNP más cercana o llama gratis al 114 PNP.',
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.65),
              fontSize: 11,
              height: 1.4,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSolidarityActionFooter() {
    return Column(
      children: [
        // Botón Compartir
        SizedBox(
          width: double.infinity,
          height: 46,
          child: ElevatedButton.icon(
            onPressed: _compartirApp,
            icon: const Icon(Icons.share_rounded, size: 18),
            label: const Text(
              'COMPARTIR ESTA INICIATIVA SOLIDARIA',
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w900,
                letterSpacing: 0.4,
              ),
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF0284C7),
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              elevation: 4,
            ),
          ),
        ),

        const SizedBox(height: 10),

        // Botón Llamar 114
        SizedBox(
          width: double.infinity,
          height: 44,
          child: OutlinedButton.icon(
            onPressed: _llamarLinea114,
            icon: const Icon(Icons.phone_in_talk_rounded, size: 18, color: Color(0xFFEF4444)),
            label: const Text(
              'LLAMAR A LÍNEA 114 PNP (GRATUITA 24H)',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w900,
                color: Color(0xFFEF4444),
                letterSpacing: 0.3,
              ),
            ),
            style: OutlinedButton.styleFrom(
              side: BorderSide(color: const Color(0xFFEF4444).withValues(alpha: 0.6), width: 1.4),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              backgroundColor: const Color(0xFFEF4444).withValues(alpha: 0.08),
            ),
          ),
        ),
      ],
    );
  }
}
