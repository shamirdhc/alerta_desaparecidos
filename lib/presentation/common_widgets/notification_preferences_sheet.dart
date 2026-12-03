import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../common/styles/app_colors.dart';
import '../../common/styles/app_theme.dart';
import '../../common/styles/app_tokens.dart';
import '../../core/config/app_distribution.dart';
import '../../services/fcm_notification_service.dart';
import '../../services/language_service.dart';
import '../../services/notification_preferences_service.dart';
import 'package:provider/provider.dart';

/// Hoja interactiva para configurar qué alertas push recibir y en qué horario.
class NotificationPreferencesSheet extends StatefulWidget {
  final String? departmentOverride;

  const NotificationPreferencesSheet({
    super.key,
    this.departmentOverride,
  });

  static Future<void> show(
    BuildContext context, {
    String? departmentOverride,
  }) async {
    HapticFeedback.lightImpact();
    await NotificationPreferencesService.instance.ensureLoaded();
    if (!context.mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => NotificationPreferencesSheet(
        departmentOverride: departmentOverride,
      ),
    );
  }

  /// Muestra un pre-prompt contextual no intrusivo una sola vez cuando el permiso
  /// del sistema aún está sin decidir (`AuthorizationStatus.notDetermined`).
  /// Retorna `true` si mostró el diálogo para coordinar otros avisos iniciales.
  static Future<bool> showContextualPromptIfNeeded(
    BuildContext context, {
    String? userDepartment,
  }) async {
    final prefsService = NotificationPreferencesService.instance;
    await prefsService.ensureLoaded();
    if (prefsService.prePromptCompleted) return false;

    final status = await FCMNotificationService().getCurrentPermissionStatus();
    if (status == AuthorizationStatus.authorized ||
        status == AuthorizationStatus.provisional) {
      await prefsService.markPrePromptCompleted();
      await FCMNotificationService().syncCurrentSessionAndPreferences(
        ensureToken: true,
      );
      return false;
    }

    if (status == AuthorizationStatus.denied) {
      await prefsService.markPrePromptCompleted();
      return false;
    }

    if (!context.mounted) return false;
    AlertScope chosenScope = prefsService.scope == AlertScope.muted
        ? AlertScope.myDepartment
        : prefsService.scope;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          final sem = ctx.semantic;
          final cleanDept = (userDepartment ?? '').trim().toUpperCase();
          final hasDept =
              cleanDept.isNotEmpty &&
              cleanDept != 'TODOS' &&
              cleanDept != 'TODAS';

          return SafeArea(
            top: false,
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 540),
                child: Container(
                  margin: const EdgeInsets.fromLTRB(16, 0, 16, 20),
                  padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
                  decoration: BoxDecoration(
                    color: sem.surfaceCard,
                    borderRadius: AppRadii.modalRadius,
                    border: Border.all(
                      color: sem.goldAccent.withValues(alpha: 0.45),
                    ),
                    boxShadow: AppShadows.elevated(
                      isDark: Theme.of(ctx).brightness == Brightness.dark,
                    ),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Center(
                        child: Container(
                          width: 42,
                          height: 4,
                          decoration: BoxDecoration(
                            color: sem.borderHairline,
                            borderRadius: AppRadii.pillRadius,
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: sem.emergencyCrimson.withValues(alpha: 0.12),
                              borderRadius: AppRadii.tileRadius,
                            ),
                            child: Icon(
                              Icons.notifications_active_rounded,
                              color: sem.emergencyCrimson,
                              size: 24,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Activa tus Alertas Ciudadanas',
                                  style: TextStyle(
                                    fontFamily: AppTheme.displayFontFamily,
                                    fontSize: 16.5,
                                    fontWeight: FontWeight.w800,
                                    color: sem.textPrimary,
                                  ),
                                ),
                                Text(
                                  'Elige qué avisos recibir sin saturar tu teléfono',
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    color: sem.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      _ScopeChoiceTile(
                        title: hasDept
                            ? 'Solo mi departamento ($cleanDept) + AMBER'
                            : 'Solo mi zona + Alertas AMBER',
                        subtitle: 'Recomendado: evita avisos de otras regiones',
                        selected: chosenScope == AlertScope.myDepartment,
                        onTap: () => setModalState(
                          () => chosenScope = AlertScope.myDepartment,
                        ),
                      ),
                      const SizedBox(height: 8),
                      _ScopeChoiceTile(
                        title: 'Solo Alertas AMBER críticas',
                        subtitle: 'Únicamente casos prioritarios de alto riesgo',
                        selected: chosenScope == AlertScope.amberOnly,
                        onTap: () => setModalState(
                          () => chosenScope = AlertScope.amberOnly,
                        ),
                      ),
                      const SizedBox(height: 8),
                      _ScopeChoiceTile(
                        title: 'Todo el Perú',
                        subtitle: 'Todas las nuevas alertas publicadas a nivel nacional',
                        selected: chosenScope == AlertScope.allPeru,
                        onTap: () => setModalState(
                          () => chosenScope = AlertScope.allPeru,
                        ),
                      ),
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          TextButton(
                            onPressed: () async {
                              await prefsService.updatePreferences(
                                notificationsEnabled: false,
                                prePromptCompleted: true,
                              );
                              if (ctx.mounted) Navigator.pop(ctx);
                            },
                            child: const Text('Ahora no'),
                          ),
                          const Spacer(),
                          ElevatedButton.icon(
                            onPressed: () async {
                              await prefsService.updatePreferences(
                                scope: chosenScope,
                                notificationsEnabled: true,
                                prePromptCompleted: true,
                              );
                              await FCMNotificationService()
                                  .requestPermissionAndActivate();
                              if (ctx.mounted) Navigator.pop(ctx);
                            },
                            icon: const Icon(
                              Icons.notifications_on_rounded,
                              size: 18,
                            ),
                            label: const Text(
                              'Activar Alertas',
                              style: TextStyle(fontWeight: FontWeight.w800),
                            ),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: sem.brandNavy,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 18,
                                vertical: 12,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: AppRadii.buttonRadius,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
    return true;
  }

  @override
  State<NotificationPreferencesSheet> createState() =>
      _NotificationPreferencesSheetState();
}

class _NotificationPreferencesSheetState
    extends State<NotificationPreferencesSheet> {
  final NotificationPreferencesService _prefsService =
      NotificationPreferencesService.instance;
  AuthorizationStatus _osStatus = AuthorizationStatus.notDetermined;
  String? _userDepartment;
  bool _isSyncing = false;

  @override
  void initState() {
    super.initState();
    _loadState();
  }

  Future<void> _loadState() async {
    await _prefsService.ensureLoaded();
    final status = await FCMNotificationService().getCurrentPermissionStatus();
    String? dept = widget.departmentOverride;
    if (dept == null || dept.trim().isEmpty) {
      try {
        final prefs = await SharedPreferences.getInstance();
        dept = prefs.getString('user_departamento') ??
            prefs.getString('user_department');
      } catch (_) {}
    }
    if (!mounted) return;
    setState(() {
      _osStatus = status;
      _userDepartment = dept;
    });
  }

  Future<void> _applyUpdate({
    bool? enabled,
    AlertScope? scope,
    bool? amber,
    bool? found,
    bool? quietHours,
    bool? appUpdates,
  }) async {
    setState(() => _isSyncing = true);
    try {
      if (enabled == true &&
          _osStatus != AuthorizationStatus.authorized &&
          _osStatus != AuthorizationStatus.provisional) {
        final granted = await FCMNotificationService()
            .requestPermissionAndActivate();
        _osStatus = granted;
      }

      await _prefsService.updatePreferences(
        notificationsEnabled: enabled,
        scope: scope,
        amberCriticalEnabled: amber,
        foundUpdatesEnabled: found,
        quietHoursEnabled: quietHours,
        appUpdatesEnabled: appUpdates,
        prePromptCompleted: true,
      );
      await FCMNotificationService().syncCurrentSessionAndPreferences(
        ensureToken: true,
      );
    } finally {
      if (mounted) setState(() => _isSyncing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final sem = context.semantic;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isQuechua = context.watch<LanguageService>().isQuechua;
    final cleanDept = (_userDepartment ?? '').trim().toUpperCase();
    final hasDept =
        cleanDept.isNotEmpty && cleanDept != 'TODOS' && cleanDept != 'TODAS';

    return ListenableBuilder(
      listenable: _prefsService,
      builder: (context, _) {
        final enabled = _prefsService.notificationsEnabled &&
            _prefsService.scope != AlertScope.muted;
        final scope = _prefsService.scope;

        return SafeArea(
          top: false,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: Container(
                margin: const EdgeInsets.fromLTRB(14, 0, 14, 14),
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
                decoration: BoxDecoration(
                  color: sem.surfaceCard,
                  borderRadius: AppRadii.modalRadius,
                  border: Border.all(color: sem.borderHairline),
                  boxShadow: AppShadows.elevated(isDark: isDark),
                ),
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Center(
                        child: Container(
                          width: 42,
                          height: 4,
                          decoration: BoxDecoration(
                            color: sem.borderHairline,
                            borderRadius: AppRadii.pillRadius,
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(9),
                            decoration: BoxDecoration(
                              gradient: AppColors.policeHeroGradient,
                              borderRadius: AppRadii.tileRadius,
                              border: Border.all(
                                color: sem.goldAccent.withValues(alpha: 0.45),
                              ),
                            ),
                            child: Icon(
                              Icons.notifications_active_rounded,
                              color: sem.goldAccent,
                              size: 20,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  isQuechua
                                      ? 'Willakuykuna Kamachiy'
                                      : 'Alertas y Notificaciones',
                                  style: TextStyle(
                                    fontFamily: AppTheme.displayFontFamily,
                                    fontSize: 17,
                                    fontWeight: FontWeight.w800,
                                    color: sem.textPrimary,
                                  ),
                                ),
                                Text(
                                  _isSyncing
                                      ? 'Sincronizando preferencias...'
                                      : 'Controla qué alertas recibir y en qué horario',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: sem.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            onPressed: () => Navigator.pop(context),
                            icon: const Icon(Icons.close_rounded),
                          ),
                        ],
                      ),
                      if (_osStatus == AuthorizationStatus.denied) ...[
                        const SizedBox(height: 10),
                        Container(
                          padding: const EdgeInsets.all(11),
                          decoration: BoxDecoration(
                            color: sem.emergencyCrimson.withValues(alpha: 0.10),
                            borderRadius: AppRadii.tileRadius,
                            border: Border.all(
                              color: sem.emergencyCrimson.withValues(
                                alpha: 0.35,
                              ),
                            ),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                Icons.notifications_off_rounded,
                                color: sem.emergencyCrimson,
                                size: 19,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  'El sistema tiene bloqueadas las notificaciones para esta app. Actívalas en Ajustes > Aplicaciones > Notificaciones.',
                                  style: TextStyle(
                                    fontSize: 11.8,
                                    color: sem.textPrimary,
                                    height: 1.35,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                      const SizedBox(height: 14),
                      SwitchListTile.adaptive(
                        contentPadding: EdgeInsets.zero,
                        title: const Text(
                          'Recibir alertas push',
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 14.5,
                          ),
                        ),
                        subtitle: Text(
                          enabled
                              ? 'Activas (${scope.displayLabel(isQuechua: isQuechua, department: _userDepartment)})'
                              : 'Notificaciones push pausadas en este dispositivo',
                          style: TextStyle(
                            fontSize: 12,
                            color: sem.textSecondary,
                          ),
                        ),
                        value: enabled,
                        activeTrackColor: sem.foundEmerald,
                        onChanged: _isSyncing
                            ? null
                            : (val) => _applyUpdate(
                                  enabled: val,
                                  scope: val && scope == AlertScope.muted
                                      ? AlertScope.myDepartment
                                      : null,
                                ),
                      ),
                      const Divider(height: 16),
                      Text(
                        'ALCANCE DE NUEVOS CASOS',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.9,
                          color: sem.eyebrowGold,
                        ),
                      ),
                      const SizedBox(height: 8),
                      _ScopeChoiceTile(
                        title: hasDept
                            ? 'Solo mi departamento ($cleanDept)'
                            : 'Solo mi departamento',
                        subtitle: 'Evita alertas lejanas y prioriza tu región',
                        selected: enabled && scope == AlertScope.myDepartment,
                        onTap: _isSyncing
                            ? null
                            : () => _applyUpdate(
                                  enabled: true,
                                  scope: AlertScope.myDepartment,
                                ),
                      ),
                      const SizedBox(height: 6),
                      _ScopeChoiceTile(
                        title: 'Todo el Perú',
                        subtitle: 'Recibe alertas de desapariciones a nivel nacional',
                        selected: enabled && scope == AlertScope.allPeru,
                        onTap: _isSyncing
                            ? null
                            : () => _applyUpdate(
                                  enabled: true,
                                  scope: AlertScope.allPeru,
                                ),
                      ),
                      const SizedBox(height: 6),
                      _ScopeChoiceTile(
                        title: 'Solo Alertas AMBER críticas',
                        subtitle: 'Solo casos urgentes de alto riesgo',
                        selected: enabled && scope == AlertScope.amberOnly,
                        onTap: _isSyncing
                            ? null
                            : () => _applyUpdate(
                                  enabled: true,
                                  scope: AlertScope.amberOnly,
                                ),
                      ),
                      const SizedBox(height: 12),
                      SwitchListTile.adaptive(
                        contentPadding: EdgeInsets.zero,
                        title: const Text(
                          'Alertas AMBER prioritarias',
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 14,
                          ),
                        ),
                        subtitle: Text(
                          'Avisos inmediatos ante riesgo crítico de menores o personas vulnerables',
                          style: TextStyle(
                            fontSize: 12,
                            color: sem.textSecondary,
                          ),
                        ),
                        value: _prefsService.amberCriticalEnabled,
                        activeTrackColor: sem.emergencyCrimson,
                        onChanged: !enabled || _isSyncing
                            ? null
                            : (val) => _applyUpdate(amber: val),
                      ),
                      SwitchListTile.adaptive(
                        contentPadding: EdgeInsets.zero,
                        title: const Text(
                          'Avisos de personas encontradas',
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 14,
                          ),
                        ),
                        subtitle: Text(
                          'Notifica cuando un caso activo se resuelve con éxito',
                          style: TextStyle(
                            fontSize: 12,
                            color: sem.textSecondary,
                          ),
                        ),
                        value: _prefsService.foundUpdatesEnabled,
                        activeTrackColor: sem.foundEmerald,
                        onChanged: !enabled || _isSyncing
                            ? null
                            : (val) => _applyUpdate(found: val),
                      ),
                      SwitchListTile.adaptive(
                        contentPadding: EdgeInsets.zero,
                        title: const Text(
                          'Horario de descanso (22:00 – 07:00)',
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 14,
                          ),
                        ),
                        subtitle: Text(
                          'Pausa avisos regulares durante la noche manteniendo solo Alertas AMBER urgentes',
                          style: TextStyle(
                            fontSize: 12,
                            color: sem.textSecondary,
                          ),
                        ),
                        value: _prefsService.quietHoursEnabled,
                        activeTrackColor: sem.goldAccent,
                        onChanged: !enabled || _isSyncing
                            ? null
                            : (val) => _applyUpdate(quietHours: val),
                      ),
                      if (AppDistribution.supportsInAppApkOta)
                        SwitchListTile.adaptive(
                          contentPadding: EdgeInsets.zero,
                          title: const Text(
                            'Avisos de nueva versión',
                            style: TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 14,
                            ),
                          ),
                          subtitle: Text(
                            'Recibe una notificación silenciosa cuando exista una actualización disponible',
                            style: TextStyle(
                              fontSize: 12,
                              color: sem.textSecondary,
                            ),
                          ),
                          value: _prefsService.appUpdatesEnabled,
                          activeTrackColor: sem.brandNavy,
                          onChanged: !enabled || _isSyncing
                              ? null
                              : (val) => _applyUpdate(appUpdates: val),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _ScopeChoiceTile extends StatelessWidget {
  final String title;
  final String subtitle;
  final bool selected;
  final VoidCallback? onTap;

  const _ScopeChoiceTile({
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final sem = context.semantic;
    return InkWell(
      onTap: onTap,
      borderRadius: AppRadii.tileRadius,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: selected
              ? sem.brandNavy.withValues(alpha: 0.08)
              : sem.surfaceSubtle,
          borderRadius: AppRadii.tileRadius,
          border: Border.all(
            color: selected ? sem.brandNavy : sem.borderHairline,
            width: selected ? 1.5 : AppBorders.hairline,
          ),
        ),
        child: Row(
          children: [
            Icon(
              selected
                  ? Icons.radio_button_checked_rounded
                  : Icons.radio_button_unchecked_rounded,
              color: selected ? sem.brandNavy : sem.textMuted,
              size: 20,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 13.2,
                      fontWeight: FontWeight.w700,
                      color: sem.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 1),
                  Text(
                    subtitle,
                    style: TextStyle(
                      fontSize: 11.5,
                      color: sem.textSecondary,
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
}
