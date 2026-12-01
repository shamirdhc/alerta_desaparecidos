import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:share_plus/share_plus.dart';
import '../../../services/gps_location_service.dart';
import '../../../common/styles/app_colors.dart';
import '../../../common/styles/app_theme.dart';
import '../../../common/styles/app_tokens.dart';
import '../../../common/assets/app_assets.dart';
import '../../../core/services/analytics_telemetry_service.dart';

class SosDialog extends StatefulWidget {
  const SosDialog({super.key});

  static Future<void> show(BuildContext context) {
    AnalyticsTelemetryService().logModuleUsage('Boton SOS');
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const SosDialog(),
    );
  }

  @override
  State<SosDialog> createState() => _SosDialogState();
}

class _SosDialogState extends State<SosDialog> {
  bool _isSirenActive = false;
  bool _sirenColorState = false;
  Timer? _sirenTimer;
  bool _isGettingLocation = false;

  @override
  void dispose() {
    _sirenTimer?.cancel();
    super.dispose();
  }

  void _toggleSiren() {
    if (_isSirenActive) {
      _sirenTimer?.cancel();
      setState(() {
        _isSirenActive = false;
      });
    } else {
      HapticFeedback.heavyImpact();
      setState(() {
        _isSirenActive = true;
      });
      _sirenTimer = Timer.periodic(const Duration(milliseconds: 350), (timer) {
        if (!mounted) {
          timer.cancel();
          return;
        }
        setState(() {
          _sirenColorState = !_sirenColorState;
        });
        HapticFeedback.vibrate();
      });
    }
  }

  Future<void> _makeCall(String number) async {
    final uri = Uri.parse('tel:$number');
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri);
    }
  }

  Future<void> _shareCurrentLocation() async {
    setState(() => _isGettingLocation = true);
    try {
      final loc = await GpsLocationService.getCurrentLocation();
      if (loc != null) {
        final mapsUrl = 'https://maps.google.com/?q=${loc.latitude},${loc.longitude}';
        final message =
            '🚨 *¡ALERTA DE EMERGENCIA - AUXILIO!* 🚨\n'
            'Necesito ayuda urgente. Mi ubicación actual en tiempo real es:\n'
            '$mapsUrl\n'
            '📍 Departamento: ${loc.departamento}, Provincia: ${loc.provincia}\n'
            'Por favor envía ayuda o comunícate a la Policía (105 / 114).';

        await Share.share(message, subject: 'ALERTA DE EMERGENCIA SOS');
      } else {
        final message =
            '🚨 *¡ALERTA DE EMERGENCIA - AUXILIO!* 🚨\n'
            'Necesito ayuda urgente. Por favor comunícate a la Policía (105 / 114) o a mis contactos de emergencia.';
        await Share.share(message, subject: 'ALERTA DE EMERGENCIA SOS');
      }
    } catch (e) {
      if (mounted) {
        final sem = context.semantic;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('No se pudo obtener la ubicación GPS: $e'),
            backgroundColor: sem.emergencyCrimson,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isGettingLocation = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final sem = context.semantic;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final sirenBg = _sirenColorState
        ? sem.emergencyCrimson
        : AppColors.primaryColor;

    final baseBg = _isSirenActive ? sirenBg : sem.surfaceCard;

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 580),
        child: AnimatedContainer(
          duration: AppDurations.fast,
          decoration: BoxDecoration(
            color: baseBg,
            borderRadius: const BorderRadius.vertical(
              top: Radius.circular(AppRadii.modal + 6),
            ),
            border: Border.all(
              color: _isSirenActive
                  ? Colors.white.withValues(alpha: 0.35)
                  : sem.borderHairline,
              width: AppBorders.hairline,
            ),
            boxShadow: AppShadows.elevated(isDark: isDark),
          ),
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Center(
                child: Container(
                  width: 44,
                  height: 4,
                  decoration: BoxDecoration(
                    color: _isSirenActive
                        ? Colors.white70
                        : sem.borderHairline,
                    borderRadius: AppRadii.pillRadius,
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: _isSirenActive
                          ? Colors.white24
                          : sem.emergencyCrimson.withValues(alpha: 0.14),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Icons.emergency_rounded,
                      color: _isSirenActive
                          ? Colors.white
                          : sem.emergencyCrimson,
                      size: 26,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'CENTRAL DE AUXILIO SOS',
                          style: TextStyle(
                            fontFamily: AppTheme.displayFontFamily,
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                            color: _isSirenActive
                                ? Colors.white
                                : sem.textPrimary,
                            letterSpacing: 0.4,
                          ),
                        ),
                        Text(
                          'Marcación inmediata y auxilio ciudadano',
                          style: TextStyle(
                            fontSize: 12,
                            color: _isSirenActive
                                ? Colors.white70
                                : sem.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: Icon(
                      Icons.close_rounded,
                      color: _isSirenActive ? Colors.white : sem.textSecondary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.lg),
              GestureDetector(
                onTap: _toggleSiren,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.md,
                    vertical: 14,
                  ),
                  decoration: BoxDecoration(
                    gradient: _isSirenActive
                        ? LinearGradient(
                            colors: [
                              AppColors.surfaceWhite,
                              AppColors.surfaceSubtle,
                            ],
                          )
                        : AppColors.emergencyCardGradient,
                    borderRadius: AppRadii.heroRadius,
                    boxShadow: AppShadows.card(isDark: isDark),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        _isSirenActive
                            ? Icons.volume_off_rounded
                            : Icons.campaign_rounded,
                        color: _isSirenActive
                            ? sem.emergencyCrimson
                            : Colors.white,
                        size: 24,
                      ),
                      const SizedBox(width: 10),
                      Flexible(
                        child: Text(
                          _isSirenActive
                              ? 'APAGAR ALARMA DESTELLANTE'
                              : 'ACTIVAR ALARMA DESTELLANTE SOS',
                          style: TextStyle(
                            fontFamily: AppTheme.displayFontFamily,
                            fontSize: 13.5,
                            fontWeight: FontWeight.w800,
                            color: _isSirenActive
                                ? sem.emergencyCrimson
                                : Colors.white,
                            letterSpacing: 0.4,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),
              ElevatedButton.icon(
                onPressed: _isGettingLocation ? null : _shareCurrentLocation,
                icon: _isGettingLocation
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(
                        Icons.share_location_rounded,
                        color: Colors.white,
                      ),
                label: Text(
                  _isGettingLocation
                      ? 'Obteniendo GPS...'
                      : 'Enviar Mi Ubicación Exacta por WhatsApp',
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 13.5,
                  ),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: sem.foundEmerald,
                  foregroundColor: Colors.white,
                  minimumSize: const Size(double.infinity, 48),
                  shape: RoundedRectangleBorder(
                    borderRadius: AppRadii.buttonRadius,
                  ),
                  elevation: 0,
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  'LLAMADA DIRECTA DE EMERGENCIA (GRATIS):',
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.8,
                    color: _isSirenActive
                        ? Colors.white.withValues(alpha: 0.85)
                        : sem.eyebrowGold,
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: _buildEmergencyPhoneCard(
                      context: context,
                      number: '105',
                      assetIcon: AppAssets.iconLinea105,
                      title: 'Central PNP 105',
                      subtitle: 'Emergencias Nacional',
                      icon: Icons.local_police_rounded,
                      color: sem.actionPrimary,
                      onTap: () => _makeCall('105'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _buildEmergencyPhoneCard(
                      context: context,
                      number: '114',
                      assetIcon: AppAssets.iconLinea114,
                      title: 'Desaparecidos',
                      subtitle: 'Línea Gratuita 24/7',
                      icon: Icons.person_search_rounded,
                      color: sem.emergencyCrimson,
                      onTap: () => _makeCall('114'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: _buildEmergencyPhoneCard(
                      context: context,
                      number: '116',
                      title: 'Bomberos',
                      subtitle: 'Incendios y Rescate',
                      icon: Icons.fire_truck_rounded,
                      color: sem.warningAmber,
                      onTap: () => _makeCall('116'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _buildEmergencyPhoneCard(
                      context: context,
                      number: '100',
                      assetIcon: AppAssets.iconLinea100,
                      title: 'Línea 100',
                      subtitle: 'Violencia Familiar / MIMP',
                      icon: Icons.volunteer_activism_rounded,
                      color: sem.kpiTerracotta,
                      onTap: () => _makeCall('100'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildEmergencyPhoneCard({
    required BuildContext context,
    required String number,
    required String title,
    required String subtitle,
    required IconData icon,
    String? assetIcon,
    required Color color,
    required VoidCallback onTap,
  }) {
    final sem = context.semantic;
    final onCardFg = _isSirenActive ? Colors.white : sem.textPrimary;
    final subFg = _isSirenActive ? Colors.white70 : sem.textSecondary;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () {
          HapticFeedback.mediumImpact();
          onTap();
        },
        borderRadius: AppRadii.cardRadius,
        child: Container(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.sm,
            vertical: AppSpacing.sm,
          ),
          decoration: BoxDecoration(
            color: _isSirenActive
                ? Colors.white.withValues(alpha: 0.14)
                : sem.surfaceSubtle,
            borderRadius: AppRadii.cardRadius,
            border: Border.all(
              color: _isSirenActive
                  ? Colors.white.withValues(alpha: 0.3)
                  : sem.borderHairline,
              width: AppBorders.hairline,
            ),
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(AppSpacing.xs),
                decoration: BoxDecoration(
                  color: color,
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, color: Colors.white, size: 18),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        Text(
                          number,
                          style: TextStyle(
                            fontFamily: AppTheme.displayFontFamily,
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            color: _isSirenActive ? Colors.white : color,
                          ),
                        ),
                        const Spacer(),
                        Icon(
                          Icons.phone_in_talk_rounded,
                          color: _isSirenActive ? Colors.white : color,
                          size: 14,
                        ),
                      ],
                    ),
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: onCardFg,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(
                      subtitle,
                      style: TextStyle(
                        fontSize: 9.5,
                        color: subFg,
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
      ),
    );
  }
}
