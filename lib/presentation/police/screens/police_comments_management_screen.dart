import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';
import 'dart:async';
import '../../../common/styles/styles.dart';
import '../../../domain/entities/desaparecido.dart';
import '../../../common/utils/geo_maps_helper.dart';

import '../../../core/utils/app_logger.dart';
class PoliceCommentsManagementScreen extends StatefulWidget {
  final Desaparecido desaparecido;

  const PoliceCommentsManagementScreen({super.key, required this.desaparecido});

  @override
  State<PoliceCommentsManagementScreen> createState() => _PoliceCommentsManagementScreenState();
}

class _PoliceCommentsManagementScreenState extends State<PoliceCommentsManagementScreen> {
  List<DocumentSnapshot> _comments = [];
  StreamSubscription? _commentsSubscription;
  late ScrollController _scrollController;
  bool _isLoadingComments = true;
  String _selectedFilter = 'todas'; // 'todas', 'pendiente', 'aprobado', 'reservado', 'rechazado'

  List<DocumentSnapshot> get _filteredComments {
    if (_selectedFilter == 'todas') return _comments;
    return _comments.where((doc) {
      final data = doc.data() as Map<String, dynamic>?;
      final estado = data?['estado_moderacion'] ?? 'pendiente';
      return estado == _selectedFilter;
    }).toList();
  }

  int _countByStatus(String status) {
    if (status == 'todas') return _comments.length;
    return _comments.where((doc) {
      final data = doc.data() as Map<String, dynamic>?;
      final estado = data?['estado_moderacion'] ?? 'pendiente';
      return estado == status;
    }).length;
  }

  @override
  void initState() {
    super.initState();
    _scrollController = ScrollController();
    _subscribeToComments();
  }

  @override
  void dispose() {
    _commentsSubscription?.cancel();
    _scrollController.dispose();
    super.dispose();
  }

  // Suscribirse a los comentarios
  void _subscribeToComments() {
    if (widget.desaparecido.id == null) {
      AppLogger.error('PoliceCommentsManagementScreen', '❌ [ERROR] ID de persona desaparecida es nulo');
      setState(() {
        _isLoadingComments = false;
      });
      return;
    }

    _commentsSubscription = FirebaseFirestore.instance
        .collection('desaparecidos')
        .doc(widget.desaparecido.id)
        .collection('comments')
        .orderBy('timestamp', descending: true) // Más recientes primero
        .snapshots()
        .listen(
          (snapshot) {
            setState(() {
              _comments = snapshot.docs;
              _isLoadingComments = false;
            });
          },
          onError: (error) {
            AppLogger.error('PoliceCommentsManagementScreen', '❌ [ERROR] Error al cargar comentarios: $error');
            setState(() {
              _isLoadingComments = false;
            });
          },
        );
  }

  // Obtener nombre del usuario
  Future<String> _getUserDisplayName(String userId) async {
    try {
      final userDoc = await FirebaseFirestore.instance
          .collection('ciudadanos')
          .doc(userId)
          .get();

      if (userDoc.exists) {
        final userData = userDoc.data() as Map<String, dynamic>;
        final nombres = userData['nombres'] ?? '';
        final apellidos = userData['apellidos'] ?? '';
        
        if (nombres.isNotEmpty && apellidos.isNotEmpty) {
          return '$nombres $apellidos';
        } else if (nombres.isNotEmpty) {
          return nombres;
        } else if (apellidos.isNotEmpty) {
          return apellidos;
        }
      }
      return 'Usuario sin nombre';
    } catch (e) {
      AppLogger.error('PoliceCommentsManagementScreen', '❌ [ERROR] Error al obtener nombre del usuario: $e');
      return 'Error al cargar nombre';
    }
  }

  // Mostrar detalles del usuario que comentó
  Future<void> _showUserDetails(String userId) async {
    try {
      final userDoc = await FirebaseFirestore.instance
          .collection('ciudadanos')
          .doc(userId)
          .get();

      if (!mounted) return;
      if (!userDoc.exists) {
        _showErrorMessage('Usuario no encontrado');
        return;
      }

      final userData = userDoc.data()!;
      final nombres = userData['nombres'] ?? 'Sin nombre';
      final apellidos = userData['apellidos'] ?? 'Sin apellido';
      final telefono = userData['telefono'] ?? 'Sin teléfono';
      final email = userData['email'] ?? 'Sin email';
      final departamento = userData['departamento'] ?? 'Sin departamento';
      final provincia = userData['provincia'] ?? 'Sin provincia';
      final distrito = userData['distrito'] ?? 'Sin distrito';
      final fechaRegistro = userData['fechaRegistro'] as Timestamp?;
      final vetado = userData['vetado'] ?? false;

      showDialog(
        context: context,
        builder: (context) {
          final sem = context.semantic;
          final isDark = Theme.of(context).brightness == Brightness.dark;
          return Dialog(
            backgroundColor: sem.surfaceCard,
            shape: RoundedRectangleBorder(
              borderRadius: AppRadii.modalRadius,
              side: BorderSide(color: sem.borderHairline),
            ),
            child: Container(
              constraints: const BoxConstraints(maxWidth: 400),
              decoration: BoxDecoration(
                borderRadius: AppRadii.modalRadius,
                color: sem.surfaceCard,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Header SINTRAP
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    decoration: const BoxDecoration(
                      gradient: AppColors.policeHeroGradient,
                      borderRadius: BorderRadius.vertical(
                        top: Radius.circular(AppRadii.modal - 1),
                      ),
                    ),
                    child: Column(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(AppSpacing.md),
                          decoration: BoxDecoration(
                            color: AppColors.goldLight.withValues(alpha: 0.16),
                            shape: BoxShape.circle,
                            border: Border.all(color: AppColors.goldSoftBorder),
                          ),
                          child: const Icon(
                            Icons.person,
                            size: 36,
                            color: AppColors.goldLight,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        const Text(
                          'Detalles del Usuario',
                          style: TextStyle(
                            fontFamily: AppTheme.displayFontFamily,
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                            color: Colors.white,
                          ),
                        ),
                        if (vetado)
                          Container(
                            margin: const EdgeInsets.only(top: AppSpacing.xs),
                            padding: const EdgeInsets.symmetric(
                              horizontal: AppSpacing.sm,
                              vertical: AppSpacing.xxs,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.errorColor,
                              borderRadius: AppRadii.pillRadius,
                            ),
                            child: const Text(
                              'USUARIO VETADO',
                              style: TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w800,
                                fontSize: 11.5,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  // Contenido
                  Container(
                    margin: const EdgeInsets.all(AppSpacing.md),
                    padding: const EdgeInsets.all(AppSpacing.md),
                    decoration: BoxDecoration(
                      color: sem.surfaceSubtle,
                      borderRadius: AppRadii.cardRadius,
                      border: Border.all(color: sem.borderHairline),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _buildInfoRowOriginal(
                          Icons.person,
                          'Nombre Completo',
                          '$nombres $apellidos',
                        ),
                        _buildInfoRowOriginal(
                          Icons.phone,
                          'Teléfono',
                          telefono,
                        ),
                        _buildInfoRowOriginal(
                          Icons.email,
                          'Email',
                          email,
                        ),
                        _buildInfoRowOriginal(
                          Icons.location_on,
                          'Ubicación',
                          '$departamento, $provincia, $distrito',
                        ),
                        if (fechaRegistro != null)
                          _buildInfoRowOriginal(
                            Icons.calendar_today,
                            'Fecha de Registro',
                            DateFormat('dd/MM/yyyy').format(fechaRegistro.toDate()),
                          ),
                      ],
                    ),
                  ),
                  // Botones de acción
                  Container(
                    padding: const EdgeInsets.fromLTRB(AppSpacing.md, 0, AppSpacing.md, AppSpacing.lg),
                    child: Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () => Navigator.of(context).pop(),
                            style: AppButtonStyles.secondaryButtonStyle(isDark: isDark),
                            child: const Text('Cerrar'),
                          ),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(
                          child: ElevatedButton(
                            onPressed: () {
                              Navigator.of(context).pop();
                              _showVetUserDialog(userId);
                            },
                            style: vetado
                                ? AppButtonStyles.primaryButtonStyle.copyWith(
                                    backgroundColor: WidgetStatePropertyAll(sem.foundEmerald),
                                  )
                                : AppButtonStyles.dangerButtonStyle,
                            child: Text(vetado ? 'Desvetar' : 'Vetar Usuario'),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      );
    } catch (e) {
      AppLogger.error('PoliceCommentsManagementScreen', '❌ [ERROR] Error al mostrar detalles del usuario: $e');
      _showErrorMessage('Error al cargar detalles del usuario');
    }
  }

  // Widget helper para filas de información
  Widget _buildInfoRowOriginal(IconData icon, String label, String value) {
    final sem = context.semantic;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.md),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(AppSpacing.xs),
            decoration: BoxDecoration(
              color: sem.actionSoftBg,
              borderRadius: AppRadii.badgeRadius,
            ),
            child: Icon(icon, color: sem.actionPrimary, size: 16),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 12,
                    color: sem.textSecondary,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  style: TextStyle(
                    fontSize: 14,
                    color: sem.textPrimary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // Mostrar diálogo para vetar usuario
  Future<void> _showVetUserDialog(String userId) async {
    final confirmed = await _showVetConfirmationDialog(userId);
    if (confirmed == true) {
      await _toggleUserVetStatus(userId);
    }
  }

  // Mostrar diálogo de confirmación para vetar usuario
  Future<bool?> _showVetConfirmationDialog(String userId) async {
    // Obtener información del usuario
    final userDoc = await FirebaseFirestore.instance
        .collection('ciudadanos')
        .doc(userId)
        .get();
    
    if (!mounted) return false;

    String userName = 'Usuario';
    bool isCurrentlyVetted = false;
    
    if (userDoc.exists) {
      final userData = userDoc.data() as Map<String, dynamic>;
      final nombres = userData['nombres'] ?? '';
      final apellidos = userData['apellidos'] ?? '';
      userName = '$nombres $apellidos'.trim();
      if (userName.isEmpty) userName = 'Usuario';
      isCurrentlyVetted = userData['vetado'] ?? false;
    }

    if (!mounted) return false;

    return await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext context) {
        final sem = context.semantic;
        final isDark = Theme.of(context).brightness == Brightness.dark;
        final statusColor = isCurrentlyVetted ? sem.foundEmerald : sem.emergencyCrimson;
        return Dialog(
          shape: RoundedRectangleBorder(
            borderRadius: AppRadii.modalRadius,
            side: BorderSide(color: sem.borderHairline),
          ),
          elevation: 0,
          backgroundColor: sem.surfaceCard,
          child: Container(
            padding: const EdgeInsets.all(AppSpacing.lg),
            decoration: BoxDecoration(
              color: sem.surfaceCard,
              borderRadius: AppRadii.modalRadius,
              boxShadow: AppShadows.elevated(isDark: isDark),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Icono
                Container(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  decoration: BoxDecoration(
                    color: statusColor.withValues(alpha: 0.12),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    isCurrentlyVetted ? Icons.check_circle : Icons.warning_rounded,
                    size: 44,
                    color: statusColor,
                  ),
                ),
                const SizedBox(height: AppSpacing.md),

                // Título
                Text(
                  isCurrentlyVetted ? '✅ DESVETAR USUARIO' : '⚠️ VETAR USUARIO',
                  style: TextStyle(
                    fontFamily: AppTheme.displayFontFamily,
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: statusColor,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: AppSpacing.md),

                // Mensaje principal
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(AppSpacing.md),
                  decoration: BoxDecoration(
                    color: sem.surfaceSubtle,
                    borderRadius: AppRadii.tileRadius,
                    border: Border.all(
                      color: statusColor.withValues(alpha: 0.35),
                      width: AppBorders.hairline,
                    ),
                  ),
                  child: Column(
                    children: [
                      Text(
                        isCurrentlyVetted
                            ? 'Está a punto de DESVETAR al usuario:'
                            : 'Está a punto de VETAR al usuario:',
                        style: TextStyle(
                          fontSize: 14,
                          color: sem.textSecondary,
                        ),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        userName,
                        style: TextStyle(
                          fontFamily: AppTheme.displayFontFamily,
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                          color: sem.textPrimary,
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),

                // Botones
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => Navigator.of(context).pop(false),
                        style: AppButtonStyles.secondaryButtonStyle(isDark: isDark),
                        child: const Text('Cancelar'),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: ElevatedButton(
                        onPressed: () => Navigator.of(context).pop(true),
                        style: isCurrentlyVetted
                            ? AppButtonStyles.primaryButtonStyle.copyWith(
                                backgroundColor: WidgetStatePropertyAll(sem.foundEmerald),
                              )
                            : AppButtonStyles.dangerButtonStyle,
                        child: Text(isCurrentlyVetted ? 'Desvetar' : 'Vetar'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  // Cambiar estado de vetado del usuario
  Future<void> _toggleUserVetStatus(String userId) async {
    try {
      // Obtener estado actual
      final userDoc = await FirebaseFirestore.instance
          .collection('ciudadanos')
          .doc(userId)
          .get();

      if (!mounted) return;
      if (!userDoc.exists) {
        _showErrorMessage('Usuario no encontrado');
        return;
      }

      final userData = userDoc.data() as Map<String, dynamic>;
      final currentVetStatus = userData['vetado'] ?? false;
      final newVetStatus = !currentVetStatus;

      if (newVetStatus) {
        // Vetar usuario completamente
        await _vetUserCompletely(userId);
      } else {
        // Solo cambiar el estado de vetado
        await FirebaseFirestore.instance
            .collection('ciudadanos')
            .doc(userId)
            .update({'vetado': false});
      }

      _showSuccessMessage(
        newVetStatus
            ? 'Usuario vetado exitosamente. Se han eliminado todos sus comentarios.'
            : 'Usuario desvetado exitosamente',
      );
    } catch (e) {
      AppLogger.error('PoliceCommentsManagementScreen', '❌ [ERROR] Error al cambiar estado de vetado: $e');
      _showErrorMessage('Error al actualizar estado del usuario');
    }
  }

  // Vetar usuario completamente (eliminar comentarios y marcar como vetado)
  Future<void> _vetUserCompletely(String userId) async {
    final batch = FirebaseFirestore.instance.batch();

    // Marcar usuario como vetado
    final userRef = FirebaseFirestore.instance.collection('ciudadanos').doc(userId);
    batch.update(userRef, {'vetado': true});

    // Eliminar todos los comentarios del usuario en todos los casos
    final allCommentsQuery = await FirebaseFirestore.instance
        .collectionGroup('comments')
        .where('userId', isEqualTo: userId)
        .get();

    for (final doc in allCommentsQuery.docs) {
      batch.delete(doc.reference);
    }

    await batch.commit();
  }

  // Eliminar comentario específico
  Future<void> _deleteComment(String commentId) async {
    try {
      await FirebaseFirestore.instance
          .collection('desaparecidos')
          .doc(widget.desaparecido.id)
          .collection('comments')
          .doc(commentId)
          .delete();

      _showSuccessMessage('Comentario eliminado exitosamente');
    } catch (e) {
      AppLogger.error('PoliceCommentsManagementScreen', '❌ [ERROR] Error al eliminar comentario: $e');
      _showErrorMessage('Error al eliminar comentario');
    }
  }

  // Mostrar diálogo de confirmación para eliminar comentario
  Future<void> _showDeleteCommentDialog(String commentId) async {
    final sem = context.semantic;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: sem.surfaceCard,
        shape: RoundedRectangleBorder(
          borderRadius: AppRadii.modalRadius,
          side: BorderSide(color: sem.borderHairline),
        ),
        title: Row(
          children: [
            Icon(Icons.delete_outline, color: sem.emergencyCrimson),
            const SizedBox(width: AppSpacing.xs),
            Text(
              'Eliminar Comentario',
              style: TextStyle(
                fontFamily: AppTheme.displayFontFamily,
                fontWeight: FontWeight.w800,
                color: sem.textPrimary,
              ),
            ),
          ],
        ),
        content: Text(
          '¿Está seguro de que desea eliminar este comentario? Esta acción no se puede deshacer.',
          style: TextStyle(color: sem.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text('Cancelar', style: TextStyle(color: sem.textSecondary)),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: AppButtonStyles.dangerButtonStyle,
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await _deleteComment(commentId);
    }
  }

  // Realizar llamada telefónica
  Future<void> _makePhoneCall(String phoneNumber) async {
    if (phoneNumber.isEmpty || phoneNumber == 'Sin número') {
      _showErrorMessage('Número de teléfono no disponible');
      return;
    }

    try {
      final Uri launchUri = Uri(
        scheme: 'tel',
        path: phoneNumber,
      );
      await launchUrl(launchUri);
    } catch (e) {
      AppLogger.error('PoliceCommentsManagementScreen', '❌ [ERROR] Error al realizar llamada: $e');
      _showErrorMessage('Error al intentar llamar');
    }
  }

  // Abrir WhatsApp con el número del ciudadano
  Future<void> _openWhatsApp(String phoneNumber) async {
    if (phoneNumber.isEmpty || phoneNumber == 'Sin número') {
      _showErrorMessage('Número de teléfono no disponible');
      return;
    }

    try {
      final cleanNumber = phoneNumber.replaceAll(RegExp(r'\D'), '');
      final formattedNumber = cleanNumber.startsWith('51') ? cleanNumber : '51$cleanNumber';
      final Uri uri = Uri.parse('https://wa.me/$formattedNumber');
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
      } else {
        _showErrorMessage('No se pudo abrir WhatsApp');
      }
    } catch (e) {
      _showErrorMessage('Error al abrir WhatsApp');
    }
  }

  // Actualizar el estado de moderación del comentario (Aprobado / Reservado / Rechazado)
  Future<void> _updateCommentModeration(String commentId, String nuevoEstado) async {
    try {
      await FirebaseFirestore.instance
          .collection('desaparecidos')
          .doc(widget.desaparecido.id)
          .collection('comments')
          .doc(commentId)
          .update({
        'estado_moderacion': nuevoEstado,
        'moderado_at': FieldValue.serverTimestamp(),
      });

      final mensaje = nuevoEstado == 'aprobado'
          ? '✅ Pista aprobada para difusión pública'
          : nuevoEstado == 'reservado'
              ? '🔒 Marcada como Pista Policial Reservada'
              : '❌ Pista descartada';
      _showSuccessMessage(mensaje);
    } catch (e) {
      AppLogger.error('PoliceCommentsManagementScreen', '❌ [ERROR] Error actualizando moderación: $e');
      _showErrorMessage('Error al moderar la pista');
    }
  }

  // Widget para botones de acción verticales
  Widget _buildVerticalActionButton({
    required IconData icon,
    required Color color,
    required VoidCallback onPressed,
    required String tooltip,
  }) {
    return Tooltip(
      message: tooltip,
      child: Container(
        width: 38,
        height: 38,
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.1),
          borderRadius: AppRadii.badgeRadius,
          border: Border.all(
            color: color.withValues(alpha: 0.3),
            width: AppBorders.hairline,
          ),
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onPressed,
            borderRadius: AppRadii.badgeRadius,
            child: Icon(
              icon,
              color: color,
              size: 19,
            ),
          ),
        ),
      ),
    );
  }

  // Widget para mostrar un comentario
  Widget _buildCommentBubble(DocumentSnapshot comment) {
    final sem = context.semantic;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final data = comment.data() as Map<String, dynamic>;
    final text = data['text'] ?? '';
    final timestamp = data['timestamp'] as Timestamp?;
    final userId = data['userId'] ?? '';
    final phoneNumber = data['phoneNumber'] ?? '';
    final estadoModeracion = data['estado_moderacion'] ?? 'pendiente';

    Color badgeColor;
    String badgeText;
    IconData badgeIcon;

    switch (estadoModeracion) {
      case 'aprobado':
        badgeColor = sem.foundEmerald;
        badgeText = 'APROBADO PÚBLICO';
        badgeIcon = Icons.check_circle;
        break;
      case 'reservado':
        badgeColor = sem.actionPrimary;
        badgeText = 'PISTA RESERVADA POLICIAL';
        badgeIcon = Icons.lock_rounded;
        break;
      case 'rechazado':
        badgeColor = sem.emergencyCrimson;
        badgeText = 'DESCARTADO / SPAM';
        badgeIcon = Icons.cancel;
        break;
      default:
        badgeColor = sem.warningAmber;
        badgeText = 'PENDIENTE DE REVISIÓN';
        badgeIcon = Icons.hourglass_top_rounded;
    }

    return Container(
      margin: const EdgeInsets.only(bottom: AppSpacing.md),
      decoration: BoxDecoration(
        color: sem.surfaceCard,
        borderRadius: AppRadii.cardRadius,
        boxShadow: AppShadows.card(isDark: isDark),
        border: Border.all(
          color: badgeColor.withValues(alpha: 0.45),
          width: 1.2,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Contenido principal
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Badge de estado de moderación
                    Container(
                      margin: const EdgeInsets.only(bottom: AppSpacing.xs),
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: badgeColor.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(AppRadii.xs),
                        border: Border.all(color: badgeColor.withValues(alpha: 0.45)),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(badgeIcon, size: 14, color: badgeColor),
                          const SizedBox(width: 5),
                          Text(
                            badgeText,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                              color: badgeColor,
                            ),
                          ),
                        ],
                      ),
                    ),
                    // Información del usuario
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.sm,
                        vertical: AppSpacing.xs,
                      ),
                      decoration: BoxDecoration(
                        gradient: AppColors.policeCardGradient,
                        borderRadius: AppRadii.badgeRadius,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          // Nombre del usuario
                          FutureBuilder<String>(
                            future: _getUserDisplayName(userId),
                            builder: (context, snapshot) {
                              return Text(
                                snapshot.data ?? 'Cargando...',
                                style: const TextStyle(
                                  fontFamily: AppTheme.displayFontFamily,
                                  fontWeight: FontWeight.w800,
                                  fontSize: 15.5,
                                  color: Colors.white,
                                ),
                                overflow: TextOverflow.ellipsis,
                                maxLines: 1,
                              );
                            },
                          ),
                          const SizedBox(height: 4),
                          // Número telefónico
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.phone_rounded,
                                size: 14,
                                color: AppColors.goldLight,
                              ),
                              const SizedBox(width: 4),
                              Flexible(
                                child: Text(
                                  phoneNumber.isEmpty || phoneNumber == 'Sin número'
                                      ? 'Sin número registrado'
                                      : phoneNumber,
                                  style: const TextStyle(
                                    fontSize: 13.5,
                                    color: AppColors.sidebarItemFg,
                                    fontWeight: FontWeight.w500,
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                  maxLines: 1,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),

                    // Contenido del comentario
                    Container(
                      width: double.infinity,
                      constraints: const BoxConstraints(
                        maxHeight: 200,
                      ),
                      padding: const EdgeInsets.all(AppSpacing.sm),
                      decoration: BoxDecoration(
                        color: sem.surfaceSubtle,
                        borderRadius: AppRadii.badgeRadius,
                        border: Border.all(
                          color: sem.borderHairline,
                          width: AppBorders.hairline,
                        ),
                      ),
                      child: SingleChildScrollView(
                        child: Text(
                          text,
                          style: TextStyle(
                            fontSize: 14.5,
                            color: sem.textPrimary,
                            height: 1.4,
                          ),
                        ),
                      ),
                    ),
                    // 🗺️ Botón interactivo a Google Maps si contiene georreferencia
                    if (GeoMapsHelper.hasGeoreference(text)) ...[
                      const SizedBox(height: AppSpacing.xs),
                      Material(
                        color: Colors.transparent,
                        child: InkWell(
                          onTap: () => GeoMapsHelper.openGoogleMaps(text),
                          borderRadius: AppRadii.badgeRadius,
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                            decoration: BoxDecoration(
                              color: sem.actionSoftBg,
                              borderRadius: AppRadii.badgeRadius,
                              border: Border.all(
                                color: sem.actionPrimary.withValues(alpha: 0.4),
                                width: 1.2,
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.map_rounded, size: 15, color: sem.actionPrimary),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Text(
                                    GeoMapsHelper.getLabelForGeoref(text),
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                      color: sem.actionPrimary,
                                    ),
                                  ),
                                ),
                                Icon(Icons.open_in_new_rounded, size: 14, color: sem.actionPrimary),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: AppSpacing.xs),

                    // Fecha y hora
                    if (timestamp != null)
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.access_time_rounded,
                            size: 12,
                            color: sem.textMuted,
                          ),
                          const SizedBox(width: 4),
                          Flexible(
                            child: Text(
                              DateFormat('dd/MM/yyyy HH:mm').format(timestamp.toDate()),
                              style: TextStyle(
                                fontSize: 12,
                                color: sem.textMuted,
                              ),
                              overflow: TextOverflow.ellipsis,
                              maxLines: 1,
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
              ),

              const SizedBox(width: AppSpacing.sm),

              // Botones de acción policial (Llamada, WhatsApp y Moderación)
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Botón Google Maps si tiene georreferencia
                  if (GeoMapsHelper.hasGeoreference(text)) ...[
                    _buildVerticalActionButton(
                      icon: Icons.map_rounded,
                      color: sem.actionPrimary,
                      onPressed: () => GeoMapsHelper.openGoogleMaps(text),
                      tooltip: 'Abrir georreferencia en Google Maps',
                    ),
                    const SizedBox(height: AppSpacing.xs),
                  ],

                  // Botón Aprobar para el público
                  _buildVerticalActionButton(
                    icon: Icons.check_circle_outline_rounded,
                    color: sem.foundEmerald,
                    onPressed: () => _updateCommentModeration(comment.id, 'aprobado'),
                    tooltip: 'Aprobar para el público',
                  ),
                  const SizedBox(height: AppSpacing.xs),

                  // Botón Pista Reservada
                  _buildVerticalActionButton(
                    icon: Icons.lock_outline_rounded,
                    color: AppColors.kpiSteelBlue,
                    onPressed: () => _updateCommentModeration(comment.id, 'reservado'),
                    tooltip: 'Guardar como Pista Reservada',
                  ),
                  const SizedBox(height: AppSpacing.xs),

                  // Botón WhatsApp directo
                  _buildVerticalActionButton(
                    icon: Icons.chat_rounded,
                    color: sem.foundEmerald,
                    onPressed: () => _openWhatsApp(phoneNumber),
                    tooltip: 'Escribir por WhatsApp',
                  ),
                  const SizedBox(height: AppSpacing.xs),

                  // Botón llamar
                  _buildVerticalActionButton(
                    icon: Icons.phone_rounded,
                    color: AppColors.kpiSlateNavy,
                    onPressed: () => _makePhoneCall(phoneNumber),
                    tooltip: 'Llamar al informante',
                  ),
                  const SizedBox(height: AppSpacing.xs),

                  // Botón info
                  _buildVerticalActionButton(
                    icon: Icons.info_outline_rounded,
                    color: sem.actionPrimary,
                    onPressed: () => _showUserDetails(userId),
                    tooltip: 'Ver detalles del informante',
                  ),
                  const SizedBox(height: AppSpacing.xs),

                  // Botón descartar
                  _buildVerticalActionButton(
                    icon: Icons.delete_outline_rounded,
                    color: sem.emergencyCrimson,
                    onPressed: () => _showDeleteCommentDialog(comment.id),
                    tooltip: 'Descartar / Eliminar',
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  // Mostrar mensaje de error
  void _showErrorMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const Icon(Icons.error, color: Colors.white),
            const SizedBox(width: AppSpacing.xs),
            Expanded(child: Text(message, style: const TextStyle(color: Colors.white))),
          ],
        ),
        backgroundColor: AppColors.errorColor,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: AppRadii.inputRadius,
        ),
      ),
    );
  }

  // Mostrar mensaje de éxito
  void _showSuccessMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const Icon(Icons.check_circle, color: Colors.white),
            const SizedBox(width: AppSpacing.xs),
            Expanded(child: Text(message, style: const TextStyle(color: Colors.white))),
          ],
        ),
        backgroundColor: AppColors.successColor,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: AppRadii.inputRadius,
        ),
      ),
    );
  }

  Widget _buildFilterBar() {
    final sem = context.semantic;
    final filters = [
      {'id': 'todas', 'label': 'Todas', 'icon': Icons.all_inbox_rounded, 'color': sem.actionPrimary},
      {'id': 'pendiente', 'label': 'Pendientes', 'icon': Icons.hourglass_top_rounded, 'color': sem.warningAmber},
      {'id': 'aprobado', 'label': 'Aprobadas', 'icon': Icons.check_circle_outline, 'color': sem.foundEmerald},
      {'id': 'reservado', 'label': 'Reservadas PNP', 'icon': Icons.lock_outline, 'color': AppColors.kpiSteelBlue},
      {'id': 'rechazado', 'label': 'Descartadas', 'icon': Icons.cancel_outlined, 'color': sem.emergencyCrimson},
    ];

    return Container(
      decoration: BoxDecoration(
        color: sem.topbarBg,
        border: Border(bottom: BorderSide(color: sem.borderHairline)),
      ),
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
        child: Row(
          children: filters.map((f) {
            final id = f['id'] as String;
            final isSelected = _selectedFilter == id;
            final count = _countByStatus(id);
            final color = f['color'] as Color;

            return Padding(
              padding: const EdgeInsets.only(right: AppSpacing.xs),
              child: FilterChip(
                selected: isSelected,
                avatar: Icon(
                  f['icon'] as IconData,
                  size: 16,
                  color: isSelected ? Colors.white : color,
                ),
                label: Text('${f['label']} ($count)'),
                labelStyle: TextStyle(
                  fontSize: 13,
                  fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                  color: isSelected ? Colors.white : sem.textPrimary,
                ),
                selectedColor: color,
                backgroundColor: color.withValues(alpha: 0.08),
                checkmarkColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: AppRadii.pillRadius,
                  side: BorderSide(
                    color: isSelected ? Colors.transparent : sem.borderHairline,
                  ),
                ),
                onSelected: (selected) {
                  setState(() {
                    _selectedFilter = id;
                  });
                },
              ),
            );
          }).toList(),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final sem = context.semantic;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        if (Navigator.of(context).canPop()) {
          Navigator.of(context).pop();
        }
      },
      child: Scaffold(
        backgroundColor: sem.canvasBg,
        appBar: AppBar(
          leading: IconButton(
            icon: const Icon(Icons.arrow_back_ios_new_rounded, color: AppColors.goldLight, size: 20),
            tooltip: 'Volver',
            onPressed: () => Navigator.of(context).maybePop(),
          ),
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Gestión de Comentarios',
                style: TextStyle(
                  fontFamily: AppTheme.displayFontFamily,
                  fontSize: 17.5,
                  fontWeight: FontWeight.w800,
                  color: Colors.white,
                ),
              ),
              Text(
                '${widget.desaparecido.nombres} ${widget.desaparecido.apellidos}',
                style: const TextStyle(
                  fontSize: 13,
                  color: AppColors.goldLight,
                ),
              ),
            ],
          ),
          backgroundColor: AppColors.sidebarTop,
          foregroundColor: Colors.white,
          elevation: 0,
          bottom: const PreferredSize(
            preferredSize: Size.fromHeight(1),
            child: Divider(height: 1, thickness: 1, color: AppColors.goldSoftBorder),
          ),
          actions: [
            Container(
              margin: const EdgeInsets.only(right: AppSpacing.md),
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: 6),
              decoration: BoxDecoration(
                color: AppColors.goldLight.withValues(alpha: 0.16),
                borderRadius: AppRadii.pillRadius,
                border: Border.all(color: AppColors.goldSoftBorder),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.comment, size: 15, color: AppColors.goldLight),
                  const SizedBox(width: 4),
                  Text(
                    '${_comments.length}',
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                      fontSize: 13.5,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        body: _isLoadingComments
            ? Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    CircularProgressIndicator(
                      color: sem.actionPrimary,
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Text(
                      'Cargando comentarios...',
                      style: TextStyle(
                        color: sem.textSecondary,
                        fontSize: 15,
                      ),
                    ),
                  ],
                ),
              )
            : Column(
                children: [
                  _buildFilterBar(),
                  Expanded(
                    child: _filteredComments.isEmpty
                        ? Center(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  Icons.filter_list_off_rounded,
                                  size: 56,
                                  color: sem.textMuted,
                                ),
                                const SizedBox(height: AppSpacing.sm),
                                Text(
                                  _selectedFilter == 'todas'
                                      ? 'No hay comentarios aún'
                                      : 'No hay comentarios con este filtro',
                                  style: TextStyle(
                                    fontFamily: AppTheme.displayFontFamily,
                                    fontSize: 18,
                                    fontWeight: FontWeight.w700,
                                    color: sem.textPrimary,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  _selectedFilter == 'todas'
                                      ? 'Los comentarios de los ciudadanos aparecerán aquí'
                                      : 'Prueba seleccionando "Todas" u otra categoría',
                                  style: TextStyle(
                                    fontSize: 14,
                                    color: sem.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          )
                        : ListView.builder(
                            controller: _scrollController,
                            padding: const EdgeInsets.all(AppSpacing.md),
                            itemCount: _filteredComments.length,
                            itemBuilder: (context, index) {
                              return _buildCommentBubble(_filteredComments[index]);
                            },
                          ),
                  ),
                ],
              ),
      ),
    );
  }
}