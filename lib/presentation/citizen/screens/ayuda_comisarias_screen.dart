import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'comisarias_screen.dart';
import 'agenda_policial.dart';
import 'directorio_cem_screen.dart';
import '../widgets/sos_dialog.dart';
import '../../../common/styles/app_colors.dart';
import '../../../common/localization/app_strings.dart';
import '../../../core/services/analytics_telemetry_service.dart';

/// 🏛️ PANTALLA UNIFICADA: AYUDA Y COMISARÍAS NACIONALES
/// Consolida en un solo módulo ergonómico y accesible:
/// 1. Botones de discado directo de emergencia (Líneas 114, 105, 100).
/// 2. Mapa interactivo con radar GPS de comisarías cercanas (ComisariasScreen).
/// 3. Directorio telefónico de comisarías a nivel nacional (AgendaPolicial).
/// 4. Directorio de Centros Emergencia Mujer (DirectorioCEM).
class AyudaComisariasScreen extends StatefulWidget {
  final int initialSubTabIndex;

  const AyudaComisariasScreen({super.key, this.initialSubTabIndex = 0});

  @override
  State<AyudaComisariasScreen> createState() => _AyudaComisariasScreenState();
}

class _AyudaComisariasScreenState extends State<AyudaComisariasScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    AnalyticsTelemetryService().logModuleUsage('Ayuda y Comisarías Unificado');
    _tabController = TabController(
      length: 3,
      vsync: this,
      initialIndex: widget.initialSubTabIndex.clamp(0, 2),
    );
    _tabController.addListener(() {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _makeCall(String phoneNumber) async {
    final uri = Uri.parse('tel:$phoneNumber');
    try {
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri);
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Línea $phoneNumber disponible en llamadas móviles directas'),
              backgroundColor: const Color(0xFF1E293B),
            ),
          );
        }
      }
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final strings = AppStrings.of(context);
    final isQuechua = strings.isQuechua;

    return Scaffold(
      backgroundColor: isDark ? const Color(0xFF090D16) : AppColors.backgroundColor,
      body: SafeArea(
        child: Column(
          children: [
            // 🚨 1. BANNER SUPERIOR DE LÍNEAS DE AUXILIO INMEDIATO (3 BOTONES DIRECTOS)
            _buildEmergencyLinesBanner(isDark, isQuechua),

            // 🎛️ 2. SELECTOR DE VISTA ELEGANTE (3 PESTAÑAS)
            _buildTabBar(isDark, isQuechua),

            // 📱 3. CONTENIDO SEGÚN LA PESTAÑA SELECCIONADA
            Expanded(
              child: TabBarView(
                controller: _tabController,
                physics: const NeverScrollableScrollPhysics(), // Evita conflicto de arrastre con el mapa
                children: const [
                  // Pestaña 0: Mapa GPS en vivo y Comisaría más cercana
                  ComisariasScreen(isActive: true),
                  // Pestaña 1: Directorio Nacional y teléfonos de guardia
                  AgendaPolicialScreen(),
                  // Pestaña 2: Directorio de Centros Emergencia Mujer
                  DirectorioCemScreen(),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmergencyLinesBanner(bool isDark, bool isQuechua) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.fromLTRB(12, 8, 12, 6),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: isDark
              ? const [Color(0xFF0F172A), Color(0xFF1E293B)]
              : const [Color(0xFFFFFFFF), Color(0xFFF1F5F9)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isDark ? const Color(0xFF38BDF8).withValues(alpha: 0.3) : const Color(0xFFCBD5E1),
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.4 : 0.08),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(4),
                decoration: const BoxDecoration(
                  color: Color(0xFFEF4444),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.phone_in_talk_rounded, color: Colors.white, size: 12),
              ),
              const SizedBox(width: 6),
              Text(
                isQuechua ? 'UTQAY LLAMAYKUNA (GRATUITO 24/7)' : 'LÍNEAS DE AUXILIO INMEDIATO (GRATIS 24/7)',
                style: TextStyle(
                  color: isDark ? const Color(0xFF38BDF8) : const Color(0xFF1E40AF),
                  fontSize: 10.5,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 0.6,
                ),
              ),
              const Spacer(),
              InkWell(
                onTap: () => SosDialog.show(context),
                borderRadius: BorderRadius.circular(8),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                  decoration: BoxDecoration(
                    color: const Color(0xFFDC2626),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Text(
                    'SOS',
                    style: TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              // 114: Desaparecidos
              Expanded(
                child: _buildCallButton(
                  title: '114',
                  subtitle: isQuechua ? 'Chinkasqakuna' : 'Desaparecidos',
                  color: const Color(0xFFEF4444),
                  icon: Icons.person_search_rounded,
                  onTap: () => _makeCall('114'),
                  isDark: isDark,
                ),
              ),
              const SizedBox(width: 6),
              // 105: PNP
              Expanded(
                child: _buildCallButton(
                  title: '105',
                  subtitle: isQuechua ? 'Kumisariya' : 'Policía 24/7',
                  color: const Color(0xFF0284C7),
                  icon: Icons.local_police_rounded,
                  onTap: () => _makeCall('105'),
                  isDark: isDark,
                ),
              ),
              const SizedBox(width: 6),
              // 100: CEM
              Expanded(
                child: _buildCallButton(
                  title: '100',
                  subtitle: isQuechua ? 'Warmikuna' : 'Mujer / CEM',
                  color: const Color(0xFF8B5CF6),
                  icon: Icons.shield_rounded,
                  onTap: () => _makeCall('100'),
                  isDark: isDark,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildCallButton({
    required String title,
    required String subtitle,
    required Color color,
    required IconData icon,
    required VoidCallback onTap,
    required bool isDark,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
        decoration: BoxDecoration(
          color: color.withValues(alpha: isDark ? 0.18 : 0.10),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: color.withValues(alpha: isDark ? 0.6 : 0.4), width: 1.2),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: color, size: 16),
            const SizedBox(width: 5),
            Flexible(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      color: isDark ? Colors.white : const Color(0xFF0F172A),
                      fontSize: 12.5,
                      fontWeight: FontWeight.w900,
                      height: 1.1,
                    ),
                  ),
                  Text(
                    subtitle,
                    style: TextStyle(
                      color: color,
                      fontSize: 9,
                      fontWeight: FontWeight.bold,
                      height: 1.0,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTabBar(bool isDark, bool isQuechua) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF0F172A) : const Color(0xFFE2E8F0),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isDark ? const Color(0xFF1E293B) : const Color(0xFFCBD5E1),
          width: 1,
        ),
      ),
      child: TabBar(
        controller: _tabController,
        dividerColor: Colors.transparent,
        indicatorSize: TabBarIndicatorSize.tab,
        indicator: BoxDecoration(
          gradient: LinearGradient(
            colors: isDark
                ? const [Color(0xFF0284C7), Color(0xFF2563EB)]
                : const [Color(0xFF2563EB), Color(0xFF1D4ED8)],
          ),
          borderRadius: BorderRadius.circular(11),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF0284C7).withValues(alpha: 0.35),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        labelColor: Colors.white,
        unselectedLabelColor: isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B),
        labelStyle: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800),
        unselectedLabelStyle: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
        tabs: [
          Tab(
            height: 36,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.location_on_rounded, size: 14),
                const SizedBox(width: 4),
                Text(isQuechua ? 'Saywiti GPS' : 'Mapa GPS'),
              ],
            ),
          ),
          Tab(
            height: 36,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.contact_phone_rounded, size: 14),
                const SizedBox(width: 4),
                Text(isQuechua ? 'Kumisariyas' : 'Directorio PNP'),
              ],
            ),
          ),
          Tab(
            height: 36,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.shield_rounded, size: 14),
                const SizedBox(width: 4),
                Text(isQuechua ? 'CEM' : 'Centro CEM'),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

