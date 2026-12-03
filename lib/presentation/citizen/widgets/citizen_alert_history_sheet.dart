import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import '../../../common/styles/app_colors.dart';
import '../../../common/styles/app_theme.dart';
import '../../../common/styles/app_tokens.dart';
import '../../../domain/entities/desaparecido.dart';
import '../../../services/app_update_service.dart';
import '../../../services/notification_counter_service.dart';
import '../../../services/notification_history_service.dart';
import '../screens/citizen_home_screen.dart';
import '../screens/missing_person_details_screen.dart';
import '../screens/view_missing_screen.dart';

/// Bandeja de alertas ciudadanas recientes recibidas en el dispositivo.
/// Permite revisar casos perdidos si se deslizó la notificación del sistema
/// y navegar directamente a la ficha de cada persona desaparecida.
class CitizenAlertHistorySheet extends StatefulWidget {
  const CitizenAlertHistorySheet({super.key});

  static Future<void> show(BuildContext context) async {
    HapticFeedback.lightImpact();
    await NotificationHistoryService().initialize();
    await NotificationCounterService().initialize();
    if (!context.mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const CitizenAlertHistorySheet(),
    );
  }

  @override
  State<CitizenAlertHistorySheet> createState() =>
      _CitizenAlertHistorySheetState();
}

class _CitizenAlertHistorySheetState extends State<CitizenAlertHistorySheet> {
  final NotificationHistoryService _historyService =
      NotificationHistoryService();
  final NotificationCounterService _counterService =
      NotificationCounterService();
  bool _openingCase = false;

  Future<void> _onItemTap(NotificationHistoryItem item) async {
    if (_openingCase) return;
    await _historyService.markAsRead(item.id);
    if (!mounted) return;

    if (item.type == 'app_update') {
      Navigator.pop(context);
      await AppUpdateService.checkAndPromptIfAvailable(
        context,
        fromNotification: true,
      );
      return;
    }

    if (item.type == 'batch_missing_summary' &&
        item.desaparecidoId.trim().isEmpty) {
      Navigator.pop(context);
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => const CitizenHomeScreen(
            initialIndex: 1,
            initialMissingFilter: MissingQuickFilter.miDepartamento,
          ),
        ),
      );
      return;
    }

    if (item.desaparecidoId.trim().isEmpty) return;

    setState(() => _openingCase = true);
    try {
      final Desaparecido? caso = await _historyService.getDesaparecidoData(
        item.desaparecidoId.trim(),
      );
      if (!mounted) return;
      Navigator.pop(context);
      if (caso != null) {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => MissingPersonDetailsScreen(desaparecido: caso),
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('La ficha solicitada ya no está disponible.'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _openingCase = false);
    }
  }

  Future<void> _markAllRead() async {
    await _historyService.markAllAsRead();
    await _counterService.markAllAsRead();
    if (mounted) setState(() {});
  }

  IconData _iconForType(String type) {
    switch (type) {
      case 'amber_alert':
        return Icons.warning_amber_rounded;
      case 'case_found':
        return Icons.verified_rounded;
      case 'app_update':
        return Icons.system_update_rounded;
      case 'batch_missing_summary':
        return Icons.view_list_rounded;
      default:
        return Icons.person_search_rounded;
    }
  }

  Color _accentForType(AppSemanticTheme sem, String type) {
    switch (type) {
      case 'amber_alert':
        return sem.emergencyCrimson;
      case 'case_found':
        return sem.foundEmerald;
      case 'app_update':
        return sem.goldAccent;
      default:
        return sem.brandNavy;
    }
  }

  @override
  Widget build(BuildContext context) {
    final sem = context.semantic;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return SafeArea(
      top: false,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560, maxHeight: 580),
          child: Container(
            margin: const EdgeInsets.fromLTRB(14, 0, 14, 14),
            padding: const EdgeInsets.fromLTRB(18, 12, 18, 16),
            decoration: BoxDecoration(
              color: sem.surfaceCard,
              borderRadius: AppRadii.modalRadius,
              border: Border.all(color: sem.borderHairline),
              boxShadow: AppShadows.elevated(isDark: isDark),
            ),
            child: ValueListenableBuilder<List<NotificationHistoryItem>>(
              valueListenable: _historyService.historyNotifier,
              builder: (context, allItems, _) {
                final items = allItems
                    .where((item) => item.type != 'comment')
                    .toList(growable: false);
                final unreadCount = items.where((i) => !i.isRead).length;

                return Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 42,
                      height: 4,
                      decoration: BoxDecoration(
                        color: sem.borderHairline,
                        borderRadius: AppRadii.pillRadius,
                      ),
                    ),
                    const SizedBox(height: 12),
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
                            Icons.notifications_rounded,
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
                                'Historial de Alertas',
                                style: TextStyle(
                                  fontFamily: AppTheme.displayFontFamily,
                                  fontSize: 16.5,
                                  fontWeight: FontWeight.w800,
                                  color: sem.textPrimary,
                                ),
                              ),
                              Text(
                                unreadCount > 0
                                    ? '$unreadCount alerta(s) sin leer · toca para abrir la ficha'
                                    : 'Toca cualquier aviso para abrir su ficha directa',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: sem.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (unreadCount > 0)
                          TextButton(
                            onPressed: _markAllRead,
                            child: const Text(
                              'Marcar leídas',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        IconButton(
                          onPressed: () => Navigator.pop(context),
                          icon: const Icon(Icons.close_rounded),
                        ),
                      ],
                    ),
                    const Divider(height: 16),
                    if (items.isEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 28),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.notifications_none_rounded,
                              size: 40,
                              color: sem.textMuted,
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'Aún no hay alertas recientes en tu historial',
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w600,
                                color: sem.textSecondary,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Aquí aparecerán los casos de tu departamento, Alertas AMBER y avisos de actualización.',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 12,
                                color: sem.textMuted,
                              ),
                            ),
                          ],
                        ),
                      )
                    else
                      Flexible(
                        child: ListView.separated(
                          shrinkWrap: true,
                          itemCount: items.length,
                          separatorBuilder: (_, __) => const SizedBox(height: 8),
                          itemBuilder: (context, index) {
                            final item = items[index];
                            final accent = _accentForType(sem, item.type);
                            final dateText = DateFormat(
                              'dd/MM HH:mm',
                            ).format(item.timestamp);

                            return InkWell(
                              onTap: _openingCase ? null : () => _onItemTap(item),
                              borderRadius: AppRadii.tileRadius,
                              child: Container(
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: item.isRead
                                      ? sem.surfaceSubtle
                                      : accent.withValues(alpha: 0.08),
                                  borderRadius: AppRadii.tileRadius,
                                  border: Border.all(
                                    color: item.isRead
                                        ? sem.borderHairline
                                        : accent.withValues(alpha: 0.45),
                                  ),
                                ),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.all(8),
                                      decoration: BoxDecoration(
                                        color: accent.withValues(alpha: 0.14),
                                        shape: BoxShape.circle,
                                      ),
                                      child: Icon(
                                        _iconForType(item.type),
                                        size: 18,
                                        color: accent,
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            children: [
                                              Expanded(
                                                child: Text(
                                                  item.title,
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: TextStyle(
                                                    fontSize: 13,
                                                    fontWeight: FontWeight.w800,
                                                    color: sem.textPrimary,
                                                  ),
                                                ),
                                              ),
                                              const SizedBox(width: 6),
                                              Text(
                                                dateText,
                                                style: TextStyle(
                                                  fontSize: 10.5,
                                                  color: sem.textMuted,
                                                ),
                                              ),
                                            ],
                                          ),
                                          const SizedBox(height: 3),
                                          Text(
                                            item.body,
                                            maxLines: 2,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontSize: 12,
                                              color: sem.textSecondary,
                                            ),
                                          ),
                                          if (item.departamento.isNotEmpty) ...[
                                            const SizedBox(height: 4),
                                            Text(
                                              '📍 ${item.departamento}',
                                              style: TextStyle(
                                                fontSize: 11,
                                                fontWeight: FontWeight.w700,
                                                color: sem.eyebrowGold,
                                              ),
                                            ),
                                          ],
                                        ],
                                      ),
                                    ),
                                    if (!item.isRead) ...[
                                      const SizedBox(width: 6),
                                      Container(
                                        width: 8,
                                        height: 8,
                                        margin: const EdgeInsets.only(top: 5),
                                        decoration: BoxDecoration(
                                          color: accent,
                                          shape: BoxShape.circle,
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}
