import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../common/styles/app_colors.dart';
import '../../../common/styles/app_theme.dart';
import '../../../common/styles/app_tokens.dart';

class MarkAsFoundDialog extends StatefulWidget {
  final Function(DateTime fechaEncontrado, String detalles) onConfirm;

  const MarkAsFoundDialog({
    super.key,
    required this.onConfirm,
  });

  @override
  State<MarkAsFoundDialog> createState() => _MarkAsFoundDialogState();
}

class _MarkAsFoundDialogState extends State<MarkAsFoundDialog> {
  final _formKey = GlobalKey<FormState>();
  final _detallesController = TextEditingController();
  DateTime _fechaEncontrado = DateTime.now();
  TimeOfDay _horaEncontrado = TimeOfDay.now();

  @override
  void dispose() {
    _detallesController.dispose();
    super.dispose();
  }

  Future<void> _selectDate() async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: _fechaEncontrado,
      firstDate: DateTime(2020),
      lastDate: DateTime.now(),
      locale: const Locale('es', 'ES'),
    );
    if (picked != null) {
      setState(() {
        _fechaEncontrado = DateTime(
          picked.year,
          picked.month,
          picked.day,
          _fechaEncontrado.hour,
          _fechaEncontrado.minute,
        );
      });
    }
  }

  Future<void> _selectTime() async {
    final TimeOfDay? picked = await showTimePicker(
      context: context,
      initialTime: _horaEncontrado,
    );
    if (picked != null) {
      setState(() {
        _horaEncontrado = picked;
        _fechaEncontrado = DateTime(
          _fechaEncontrado.year,
          _fechaEncontrado.month,
          _fechaEncontrado.day,
          picked.hour,
          picked.minute,
        );
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final sem = context.semantic;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Dialog(
      backgroundColor: sem.surfaceCard,
      shape: RoundedRectangleBorder(
        borderRadius: AppRadii.modalRadius,
        side: BorderSide(color: sem.borderHairline, width: AppBorders.hairline),
      ),
      elevation: 0,
      child: Container(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.72,
          maxWidth: 420,
        ),
        decoration: BoxDecoration(
          borderRadius: AppRadii.modalRadius,
          color: sem.surfaceCard,
          boxShadow: AppShadows.elevated(isDark: isDark),
        ),
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(AppSpacing.xl),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(AppSpacing.sm),
                            decoration: BoxDecoration(
                              color: sem.foundEmerald.withValues(alpha: 0.14),
                              borderRadius: AppRadii.tileRadius,
                            ),
                            child: Icon(
                              Icons.person_search_rounded,
                              color: sem.foundEmerald,
                              size: 26,
                            ),
                          ),
                          const SizedBox(width: AppSpacing.md),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Marcar como Encontrado',
                                  style: TextStyle(
                                    fontFamily: AppTheme.displayFontFamily,
                                    fontSize: 19,
                                    fontWeight: FontWeight.w800,
                                    color: sem.textPrimary,
                                  ),
                                ),
                                Text(
                                  'Complete la información del hallazgo',
                                  style: TextStyle(
                                    fontSize: 13,
                                    color: sem.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.xl),
                      Text(
                        'FECHA Y HORA DEL HALLAZGO',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.9,
                          color: sem.eyebrowGold,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      Row(
                        children: [
                          Expanded(
                            child: InkWell(
                              onTap: _selectDate,
                              borderRadius: AppRadii.inputRadius,
                              child: Container(
                                padding: const EdgeInsets.all(AppSpacing.md),
                                decoration: BoxDecoration(
                                  border: Border.all(
                                    color: sem.inputBorder,
                                    width: AppBorders.hairline,
                                  ),
                                  borderRadius: AppRadii.inputRadius,
                                  color: sem.inputFill,
                                ),
                                child: Row(
                                  children: [
                                    Icon(
                                      Icons.calendar_today,
                                      color: sem.actionPrimary,
                                      size: 20,
                                    ),
                                    const SizedBox(width: AppSpacing.sm),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            'Fecha',
                                            style: TextStyle(
                                              fontSize: 11.5,
                                              color: sem.textSecondary,
                                            ),
                                          ),
                                          Text(
                                            DateFormat('dd/MM/yyyy').format(_fechaEncontrado),
                                            style: TextStyle(
                                              fontSize: 15,
                                              fontWeight: FontWeight.w700,
                                              color: sem.textPrimary,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: AppSpacing.sm),
                          Expanded(
                            child: InkWell(
                              onTap: _selectTime,
                              borderRadius: AppRadii.inputRadius,
                              child: Container(
                                padding: const EdgeInsets.all(AppSpacing.md),
                                decoration: BoxDecoration(
                                  border: Border.all(
                                    color: sem.inputBorder,
                                    width: AppBorders.hairline,
                                  ),
                                  borderRadius: AppRadii.inputRadius,
                                  color: sem.inputFill,
                                ),
                                child: Row(
                                  children: [
                                    Icon(
                                      Icons.access_time,
                                      color: sem.actionPrimary,
                                      size: 20,
                                    ),
                                    const SizedBox(width: AppSpacing.sm),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            'Hora',
                                            style: TextStyle(
                                              fontSize: 11.5,
                                              color: sem.textSecondary,
                                            ),
                                          ),
                                          Text(
                                            _horaEncontrado.format(context),
                                            style: TextStyle(
                                              fontSize: 15,
                                              fontWeight: FontWeight.w700,
                                              color: sem.textPrimary,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.lg),
                      Text(
                        'DETALLES DEL HALLAZGO',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.9,
                          color: sem.eyebrowGold,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      TextFormField(
                        controller: _detallesController,
                        maxLines: 4,
                        textCapitalization: TextCapitalization.characters,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: sem.textPrimary,
                        ),
                        decoration: const InputDecoration(
                          hintText:
                              'Describa las circunstancias del hallazgo, estado de salud, ubicación donde fue encontrado, etc...',
                        ),
                        onChanged: (value) {
                          final upperValue = value.toUpperCase();
                          if (value != upperValue) {
                            _detallesController.value = _detallesController.value.copyWith(
                              text: upperValue,
                              selection: TextSelection.collapsed(offset: upperValue.length),
                            );
                          }
                        },
                        validator: (value) {
                          if (value == null || value.trim().isEmpty) {
                            return 'Por favor, ingrese los detalles del hallazgo';
                          }
                          if (value.trim().length < 10) {
                            return 'Los detalles deben tener al menos 10 caracteres';
                          }
                          return null;
                        },
                      ),
                    ],
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
                child: Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => Navigator.of(context).pop(),
                        style: AppButtonStyles.secondaryButtonStyle(isDark: isDark),
                        child: const Text('Cancelar'),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: ElevatedButton(
                        onPressed: () {
                          if (_formKey.currentState!.validate()) {
                            widget.onConfirm(
                              _fechaEncontrado,
                              _detallesController.text.trim().toUpperCase(),
                            );
                            Navigator.of(context).pop();
                          }
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: sem.foundEmerald,
                          foregroundColor: Colors.white,
                          minimumSize: const Size(0, AppSpacing.buttonMinHeight),
                          shape: RoundedRectangleBorder(
                            borderRadius: AppRadii.buttonRadius,
                          ),
                          elevation: 0,
                        ),
                        child: const Text('Confirmar'),
                      ),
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