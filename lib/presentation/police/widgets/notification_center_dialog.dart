import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:intl/intl.dart';
import '../../../common/styles/app_colors.dart';
import '../../../common/styles/app_theme.dart';
import '../../../common/styles/app_tokens.dart';
import '../../common_widgets/glass_container.dart';
import '../../../services/notification_history_service.dart';
import '../../../services/police_notification_service.dart';
import '../screens/police_comments_management_screen.dart';

import '../../../core/utils/app_logger.dart';
class NotificationCenterDialog extends StatefulWidget {
  const NotificationCenterDialog({super.key});

  @override
  State<NotificationCenterDialog> createState() => _NotificationCenterDialogState();
}

class _NotificationCenterDialogState extends State<NotificationCenterDialog> {
  final NotificationHistoryService _historyService = NotificationHistoryService();
  final PoliceNotificationService _notificationService = PoliceNotificationService();
  Map<String, List<NotificationHistoryItem>> _groupedNotifications = {};
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadNotifications();
  }

  Future<void> _loadNotifications() async {
    try {
      setState(() => _isLoading = true);

      // Obtener el departamento del policía actual
      final policeService = PoliceNotificationService();
      await policeService.initialize();
      
      // Obtener todas las notificaciones agrupadas por fecha
      final allGrouped = _historyService.getNotificationsGroupedByDate();
      
      // Filtrar solo las notificaciones del departamento del policía
      final filtered = <String, List<NotificationHistoryItem>>{};
      
      for (final entry in allGrouped.entries) {
        final departmentFiltered = entry.value.where((notification) {
          // Aquí puedes agregar lógica adicional de filtrado si es necesario
          return true; // Por ahora, mostrar todas las notificaciones del historial
        }).toList();
        
        if (departmentFiltered.isNotEmpty) {
          filtered[entry.key] = departmentFiltered;
        }
      }

      if (!mounted) return;
      setState(() {
        _groupedNotifications = filtered;
        _isLoading = false;
      });
    } catch (e) {
      AppLogger.error('NotificationCenterDialog', '❌ Error al cargar notificaciones: $e');
      if (!mounted) return;
      setState(() => _isLoading = false);
    }
  }

  Future<void> _navigateToComments(NotificationHistoryItem notification) async {
    try {
      // Marcar la notificación como leída
      await _historyService.markAsRead(notification.id);
      
      // Obtener los datos actualizados del desaparecido
      final desaparecido = await _historyService.getDesaparecidoData(notification.desaparecidoId);
      
      if (desaparecido != null && mounted) {
        // Cerrar el diálogo actual
        Navigator.of(context).pop();
        
        // Navegar a la pantalla de gestión de comentarios
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (context) => PoliceCommentsManagementScreen(
              desaparecido: desaparecido,
            ),
          ),
        );
        
        // Proporcionar feedback háptico
        HapticFeedback.lightImpact();
      } else {
        _showErrorSnackBar('No se pudo cargar la información del caso');
      }
    } catch (e) {
      AppLogger.error('NotificationCenterDialog', '❌ Error al navegar a comentarios: $e');
      _showErrorSnackBar('Error al abrir el caso');
    }
  }

  void _showErrorSnackBar(String message) {
    if (mounted) {
      final sem = context.semantic;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: sem.emergencyCrimson,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _markAllAsRead() async {
    try {
      await _historyService.markAllAsRead();
      await _notificationService.counterService?.markAllAsRead();
      await _loadNotifications();

      if (mounted) {
        final sem = context.semantic;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('Todas las notificaciones marcadas como leídas'),
            backgroundColor: sem.foundEmerald,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      AppLogger.error('NotificationCenterDialog', '❌ Error al marcar todas como leídas: $e');
      _showErrorSnackBar('Error al marcar notificaciones como leídas');
    }
  }

  Future<void> _clearHistory() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) {
        final sem = ctx.semantic;
        return AlertDialog(
          title: const Text('Limpiar Historial'),
          content: const Text(
            '¿Estás seguro de que quieres eliminar todo el historial de notificaciones?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Cancelar'),
            ),
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              style: TextButton.styleFrom(foregroundColor: sem.emergencyCrimson),
              child: const Text('Eliminar'),
            ),
          ],
        );
      },
    );

    if (confirmed == true) {
      try {
        await _historyService.clearHistory();
        await _loadNotifications();

        if (mounted) {
          final sem = context.semantic;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: const Text('Historial eliminado correctamente'),
              backgroundColor: sem.foundEmerald,
              behavior: SnackBarBehavior.floating,
            ),
          );
        }
      } catch (e) {
        AppLogger.error('NotificationCenterDialog', '❌ Error al limpiar historial: $e');
        _showErrorSnackBar('Error al eliminar el historial');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final sem = context.semantic;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Dialog(
      backgroundColor: Colors.transparent,
      child: Container(
        constraints: const BoxConstraints(maxWidth: 500, maxHeight: 700),
        decoration: BoxDecoration(
          borderRadius: AppRadii.modalRadius,
          boxShadow: AppShadows.elevated(isDark: isDark),
        ),
        child: ClipRRect(
          borderRadius: AppRadii.modalRadius,
          child: AdaptiveBackdropFilter(
            sigmaX: 14,
            sigmaY: 14,
            child: Container(
              decoration: BoxDecoration(
                gradient: AppColors.sidebarGradient,
                borderRadius: AppRadii.modalRadius,
                border: Border.all(
                  color: sem.goldAccent.withValues(alpha: 0.35),
                  width: AppBorders.hairline,
                ),
              ),
              child: Column(
                children: [
                  _buildHeader(),
                  Expanded(child: _buildContent()),
                  _buildFooter(),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeader() {
    final sem = context.semantic;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(
            color: sem.sidebarBorder,
            width: AppBorders.hairline,
          ),
        ),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(AppSpacing.sm),
            decoration: BoxDecoration(
              gradient: AppColors.emergencyCardGradient,
              borderRadius: AppRadii.tileRadius,
            ),
            child: const FaIcon(
              FontAwesomeIcons.bell,
              color: Colors.white,
              size: 18,
            ),
          ),
          const SizedBox(width: 14),
          const Expanded(
            child: Text(
              'CENTRO DE ALERTAS',
              style: TextStyle(
                fontFamily: AppTheme.displayFontFamily,
                color: Colors.white,
                fontSize: 18,
                fontWeight: FontWeight.w800,
                letterSpacing: 1.0,
              ),
            ),
          ),
          PopupMenuButton<String>(
            icon: const FaIcon(
              FontAwesomeIcons.ellipsisVertical,
              color: Colors.white,
              size: 16,
            ),
            color: sem.sidebarTop,
            onSelected: (value) {
              switch (value) {
                case 'mark_all_read':
                  _markAllAsRead();
                  break;
                case 'clear_history':
                  _clearHistory();
                  break;
                case 'refresh':
                  _loadNotifications();
                  break;
              }
            },
            itemBuilder: (context) => [
              const PopupMenuItem(
                value: 'mark_all_read',
                child: Row(
                  children: [
                    FaIcon(FontAwesomeIcons.check, size: 16, color: Colors.white),
                    SizedBox(width: 8),
                    Text('Marcar todas como leídas', style: TextStyle(color: Colors.white)),
                  ],
                ),
              ),
              const PopupMenuItem(
                value: 'refresh',
                child: Row(
                  children: [
                    FaIcon(FontAwesomeIcons.arrowsRotate, size: 16, color: Colors.white),
                    SizedBox(width: 8),
                    Text('Actualizar', style: TextStyle(color: Colors.white)),
                  ],
                ),
              ),
              PopupMenuItem(
                value: 'clear_history',
                child: Row(
                  children: [
                    FaIcon(FontAwesomeIcons.trash, size: 16, color: AppColors.emergencyLight),
                    const SizedBox(width: 8),
                    Text('Limpiar historial', style: TextStyle(color: AppColors.emergencyLight)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(width: AppSpacing.xs),
          Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: AppRadii.inputRadius,
              onTap: () => Navigator.pop(context),
              child: Container(
                padding: const EdgeInsets.all(AppSpacing.xs),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.1),
                  borderRadius: AppRadii.inputRadius,
                ),
                child: const FaIcon(
                  FontAwesomeIcons.xmark,
                  color: Colors.white,
                  size: 16,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildContent() {
    final sem = context.semantic;
    if (_isLoading) {
      return Center(
        child: CircularProgressIndicator(
          valueColor: AlwaysStoppedAnimation<Color>(sem.goldAccent),
        ),
      );
    }

    if (_groupedNotifications.isEmpty) {
      return _buildEmptyState();
    }

    return RefreshIndicator(
      onRefresh: _loadNotifications,
      color: sem.goldAccent,
      child: ListView.builder(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
        itemCount: _groupedNotifications.length,
        itemBuilder: (context, index) {
          final entry = _groupedNotifications.entries.elementAt(index);
          return _buildDateGroup(entry.key, entry.value);
        },
      ),
    );
  }

  Widget _buildEmptyState() {
    final sem = context.semantic;
    return Container(
      padding: const EdgeInsets.all(40),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          FaIcon(
            FontAwesomeIcons.bellSlash,
            color: sem.sidebarItemMuted,
            size: 56,
          ),
          const SizedBox(height: AppSpacing.lg),
          const Text(
            'Sin notificaciones',
            style: TextStyle(
              fontFamily: AppTheme.displayFontFamily,
              color: Colors.white,
              fontSize: 19,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            'No hay alertas en tu historial.\nLas nuevas notificaciones aparecerán aquí.',
            style: TextStyle(
              color: sem.sidebarItemMuted,
              fontSize: 13.5,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  Widget _buildDateGroup(String date, List<NotificationHistoryItem> notifications) {
    final sem = context.semantic;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.sm,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: sem.sidebarActivePill,
                  borderRadius: AppRadii.pillRadius,
                  border: Border.all(
                    color: sem.goldAccent.withValues(alpha: 0.45),
                    width: AppBorders.hairline,
                  ),
                ),
                child: Text(
                  date,
                  style: TextStyle(
                    color: sem.sidebarActiveText,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Container(
                  height: 1,
                  color: AppColors.sidebarDivider,
                ),
              ),
            ],
          ),
        ),
        ...notifications.map((notification) => _buildNotificationItem(notification)),
        const SizedBox(height: AppSpacing.xs),
      ],
    );
  }

  Widget _buildNotificationItem(NotificationHistoryItem notification) {
    final sem = context.semantic;
    final timeFormat = DateFormat('HH:mm');
    final time = timeFormat.format(notification.timestamp);

    return Container(
      margin: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: AppRadii.cardRadius,
          onTap: () => _navigateToComments(notification),
          child: Container(
            padding: const EdgeInsets.all(AppSpacing.md),
            decoration: BoxDecoration(
              color: notification.isRead
                  ? Colors.white.withValues(alpha: 0.05)
                  : sem.emergencyCrimson.withValues(alpha: 0.14),
              borderRadius: AppRadii.cardRadius,
              border: Border.all(
                color: notification.isRead
                    ? sem.sidebarBorder
                    : sem.emergencyCrimson.withValues(alpha: 0.45),
                width: AppBorders.hairline,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    if (!notification.isRead)
                      Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(
                          color: sem.emergencyCrimson,
                          shape: BoxShape.circle,
                        ),
                      ),
                    if (!notification.isRead) const SizedBox(width: AppSpacing.xs),
                    Expanded(
                      child: Text(
                        notification.desaparecidoNombre,
                        style: TextStyle(
                          fontFamily: AppTheme.displayFontFamily,
                          color: Colors.white,
                          fontSize: 15,
                          fontWeight: notification.isRead ? FontWeight.w500 : FontWeight.w800,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    Text(
                      time,
                      style: TextStyle(
                        color: sem.sidebarItemMuted,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  notification.body,
                  style: TextStyle(
                    color: sem.sidebarItemText,
                    fontSize: 13.5,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: AppSpacing.xs),
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.xs,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: sem.actionPrimary.withValues(alpha: 0.65),
                        borderRadius: AppRadii.badgeRadius,
                      ),
                      child: Text(
                        notification.departamento,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const Spacer(),
                    FaIcon(
                      FontAwesomeIcons.chevronRight,
                      color: sem.goldAccent,
                      size: 12,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildFooter() {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: SizedBox(
        width: double.infinity,
        child: ElevatedButton(
          onPressed: () => Navigator.pop(context),
          style: AppButtonStyles.goldButtonStyle,
          child: const Text('Cerrar'),
        ),
      ),
    );
  }
}