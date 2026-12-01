import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../common/styles/app_colors.dart';
import '../../common/styles/app_theme.dart';
import '../../common/styles/app_tokens.dart';
import '../../services/session_service.dart';

class LegalDisclaimerDialog extends StatefulWidget {
  final String phoneNumber;

  const LegalDisclaimerDialog({
    super.key,
    required this.phoneNumber,
  });

  /// Verifica si el usuario ya aceptó el aviso legal.
  /// Si ya lo aceptó, retorna `true` de inmediato sin mostrar diálogo.
  /// Si es la primera vez, muestra el diálogo formal y guarda la respuesta.
  static Future<bool> checkAndShow(
    BuildContext context, {
    required String phoneNumber,
  }) async {
    final alreadyAccepted = await SessionService.hasAcceptedLegalDisclaimer();
    if (alreadyAccepted) {
      return true;
    }

    if (!context.mounted) return false;

    final accepted = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => LegalDisclaimerDialog(phoneNumber: phoneNumber),
    );

    if (accepted == true) {
      await SessionService.setAcceptedLegalDisclaimer(true);
      return true;
    }

    return false;
  }

  @override
  State<LegalDisclaimerDialog> createState() => _LegalDisclaimerDialogState();
}

class _LegalDisclaimerDialogState extends State<LegalDisclaimerDialog> {
  bool _isChecked = false;

  @override
  Widget build(BuildContext context) {
    final sem = context.semantic;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return AlertDialog(
      backgroundColor: sem.surfaceCard,
      shape: RoundedRectangleBorder(
        borderRadius: AppRadii.modalRadius,
        side: BorderSide(
          color: sem.borderHairline,
          width: AppBorders.hairline,
        ),
      ),
      titlePadding: const EdgeInsets.fromLTRB(24, 24, 24, 12),
      contentPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
      actionsPadding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
      title: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: sem.goldAccent.withValues(alpha: 0.16),
              shape: BoxShape.circle,
              border: Border.all(
                color: sem.goldAccent.withValues(alpha: 0.45),
                width: AppBorders.hairline,
              ),
            ),
            child: Icon(
              Icons.gavel_rounded,
              color: sem.eyebrowGold,
              size: 26,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Text(
              'Aviso de Responsabilidad Legal',
              style: TextStyle(
                fontFamily: AppTheme.displayFontFamily,
                color: sem.textPrimary,
                fontWeight: FontWeight.w800,
                fontSize: 18,
              ),
            ),
          ),
        ],
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'El comentario o pista que envíes será visible dentro de la plataforma ciudadana para apoyar en la búsqueda de la persona desaparecida.',
              style: TextStyle(
                fontSize: 14,
                height: 1.4,
                color: sem.textPrimary,
              ),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(AppSpacing.sm),
              decoration: BoxDecoration(
                color: sem.emergencyCrimson.withValues(alpha: 0.08),
                borderRadius: AppRadii.tileRadius,
                border: Border.all(
                  color: sem.emergencyCrimson.withValues(alpha: 0.35),
                  width: AppBorders.hairline,
                ),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.warning_amber_rounded,
                    color: sem.emergencyCrimson,
                    size: 22,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Tolerancia cero ante insultos, acoso, datos falsos o cualquier forma de abuso/explotación infantil (CSAE). Suministrar alertas falsas a la autoridad está penado por el Art. 368 del Código Penal Peruano.',
                      style: TextStyle(
                        fontSize: 12.5,
                        color: isDark
                            ? AppColors.emergencyLight
                            : AppColors.dangerDark,
                        fontWeight: FontWeight.w600,
                        height: 1.35,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 12,
              children: [
                TextButton(
                  onPressed: () => launchUrl(
                    Uri.parse('https://pnpalerta.web.app/terminos.html'),
                    mode: LaunchMode.externalApplication,
                  ),
                  style: TextButton.styleFrom(padding: EdgeInsets.zero),
                  child: const Text('Ver Términos de Uso', style: TextStyle(fontSize: 12, decoration: TextDecoration.underline)),
                ),
                TextButton(
                  onPressed: () => launchUrl(
                    Uri.parse('https://pnpalerta.web.app/privacidad.html'),
                    mode: LaunchMode.externalApplication,
                  ),
                  style: TextButton.styleFrom(padding: EdgeInsets.zero),
                  child: const Text('Política de Privacidad', style: TextStyle(fontSize: 12, decoration: TextDecoration.underline)),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              'Tu número registrado (${widget.phoneNumber.isNotEmpty ? widget.phoneNumber : "registrado en tu cuenta"}) y tu usuario quedarán vinculados a este reporte para que los agentes puedan contactarte.',
              style: TextStyle(
                fontSize: 13,
                color: sem.textSecondary,
                height: 1.35,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Este aviso de responsabilidad solo se mostrará esta única vez.',
              style: TextStyle(
                fontSize: 12,
                color: sem.textMuted,
                fontStyle: FontStyle.italic,
              ),
            ),
            const SizedBox(height: 14),
            InkWell(
              onTap: () => setState(() => _isChecked = !_isChecked),
              borderRadius: AppRadii.badgeRadius,
              child: Row(
                children: [
                  Checkbox(
                    value: _isChecked,
                    onChanged: (val) => setState(() => _isChecked = val ?? false),
                    activeColor: isDark ? sem.goldAccent : sem.brandNavy,
                  ),
                  Expanded(
                    child: Text(
                      'He leído, comprendo y asumo la responsabilidad legal.',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: sem.textPrimary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('Cancelar'),
        ),
        ElevatedButton(
          onPressed: _isChecked ? () => Navigator.of(context).pop(true) : null,
          style: isDark
              ? AppButtonStyles.goldButtonStyle
              : AppButtonStyles.primaryButtonStyle,
          child: const Text('Aceptar y Enviar'),
        ),
      ],
    );
  }
}
