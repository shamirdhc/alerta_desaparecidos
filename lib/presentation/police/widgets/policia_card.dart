import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../common/styles/app_colors.dart';
import '../../../common/styles/app_theme.dart';
import '../../../common/styles/app_tokens.dart';
import '../../../domain/entities/policia.dart';
import '../../common_widgets/sintrap_textured_card.dart';

class PoliciaCard extends StatelessWidget {
  final Policia policia;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  const PoliciaCard({
    super.key,
    required this.policia,
    required this.onEdit,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final sem = context.semantic;

    return SintrapTexturedCard(
      margin: const EdgeInsets.only(bottom: AppSpacing.sm),
      borderRadius: AppRadii.heroRadius,
      showCrownStripe: false,
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(AppSpacing.md),
            decoration: BoxDecoration(
              gradient: policia.admin
                  ? AppColors.policeHeroGradient
                  : const LinearGradient(
                      colors: [AppColors.sidebarTop, AppColors.kpiSteelBlue],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(AppRadii.hero - 1),
              ),
              border: Border(
                bottom: BorderSide(
                  color: policia.admin
                      ? sem.goldAccent.withValues(alpha: 0.65)
                      : Colors.white.withValues(alpha: 0.12),
                  width: policia.admin ? AppBorders.kpiTopStripe : AppBorders.hairline,
                ),
              ),
            ),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 26,
                  backgroundColor: sem.goldAccent.withValues(alpha: 0.2),
                  child: Text(
                    '${policia.nombre.isNotEmpty ? policia.nombre[0] : 'P'}${policia.apellido.isNotEmpty ? policia.apellido[0] : 'N'}',
                    style: TextStyle(
                      fontFamily: AppTheme.displayFontFamily,
                      color: AppColors.sidebarActiveFg,
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        policia.nombreCompleto,
                        style: const TextStyle(
                          fontFamily: AppTheme.displayFontFamily,
                          color: Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: AppSpacing.xs,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.18),
                              borderRadius: AppRadii.badgeRadius,
                            ),
                            child: Text(
                              policia.rango,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          if (policia.admin) ...[
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: AppSpacing.xs,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: sem.goldAccent,
                                borderRadius: AppRadii.badgeRadius,
                              ),
                              child: const Text(
                                'ADMIN',
                                style: TextStyle(
                                  color: AppColors.primaryDark,
                                  fontSize: 10,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
                PopupMenuButton<String>(
                  icon: const Icon(Icons.more_vert, color: Colors.white),
                  color: sem.surfaceCard,
                  shape: RoundedRectangleBorder(
                    borderRadius: AppRadii.tileRadius,
                    side: BorderSide(color: sem.borderHairline),
                  ),
                  onSelected: (value) {
                    switch (value) {
                      case 'edit':
                        onEdit();
                        break;
                      case 'delete':
                        onDelete();
                        break;
                    }
                  },
                  itemBuilder: (context) => [
                    PopupMenuItem(
                      value: 'edit',
                      child: Row(
                        children: [
                          Icon(Icons.edit, size: 18, color: sem.textPrimary),
                          const SizedBox(width: AppSpacing.xs),
                          Text(
                            'Editar',
                            style: TextStyle(color: sem.textPrimary),
                          ),
                        ],
                      ),
                    ),
                    PopupMenuItem(
                      value: 'delete',
                      child: Row(
                        children: [
                          Icon(Icons.delete, size: 18, color: sem.emergencyCrimson),
                          const SizedBox(width: AppSpacing.xs),
                          Text(
                            'Eliminar',
                            style: TextStyle(color: sem.emergencyCrimson),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Column(
              children: [
                _buildInfoRow(Icons.phone, 'Teléfono', policia.telefono,
                    sem.textSecondary, sem.textPrimary),
                const SizedBox(height: AppSpacing.xs),
                _buildInfoRow(Icons.badge, 'CIP', policia.numeroCip,
                    sem.textSecondary, sem.textPrimary),
                const SizedBox(height: AppSpacing.xs),
                _buildInfoRow(Icons.location_on, 'Departamento',
                    policia.departamento, sem.textSecondary, sem.textPrimary),
                const SizedBox(height: AppSpacing.xs),
                _buildInfoRow(Icons.business, 'Unidad', policia.unidad,
                    sem.textSecondary, sem.textPrimary),
                const SizedBox(height: AppSpacing.xs),
                _buildInfoRow(
                  Icons.calendar_today,
                  'Registro',
                  DateFormat('dd/MM/yyyy').format(policia.fechaRegistro),
                  sem.textSecondary,
                  sem.textPrimary,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInfoRow(IconData icon, String label, String value,
      Color labelColor, Color valueColor) {
    return Row(
      children: [
        Icon(icon, size: 16, color: labelColor),
        const SizedBox(width: 8),
        Text(
          '$label:',
          style: TextStyle(
            color: labelColor,
            fontSize: 13,
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            value,
            style: TextStyle(
              color: valueColor,
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }
}