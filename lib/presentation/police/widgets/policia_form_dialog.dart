import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../../../common/state_enum.dart';
import '../../../common/styles/app_colors.dart';
import '../../../common/styles/app_theme.dart';
import '../../../common/styles/app_tokens.dart';
import '../../../domain/entities/policia.dart';
import '../view_models/policia_management_view_model.dart';

class PoliciaFormDialog extends StatefulWidget {
  final Policia? policia;
  final PoliciaManagementViewModel viewModel;

  const PoliciaFormDialog({super.key, this.policia, required this.viewModel});

  @override
  State<PoliciaFormDialog> createState() => _PoliciaFormDialogState();
}

class _PoliciaFormDialogState extends State<PoliciaFormDialog> {
  final _formKey = GlobalKey<FormState>();
  final _nombreController = TextEditingController();
  final _apellidoController = TextEditingController();
  final _telefonoController = TextEditingController();
  final _departamentoController = TextEditingController();
  final _unidadController = TextEditingController();
  final _rangoController = TextEditingController();
  final _cipController = TextEditingController();

  String _selectedRol = 'policia';
  bool _isAdmin = false;
  bool _isEditing = false;

  final List<String> _departamentos = [
    'AMAZONAS',
    'ÁNCASH',
    'APURÍMAC',
    'AREQUIPA',
    'AYACUCHO',
    'CAJAMARCA',
    'CALLAO',
    'CUSCO',
    'HUANCAVELICA',
    'HUÁNUCO',
    'ICA',
    'JUNÍN',
    'LA LIBERTAD',
    'LAMBAYEQUE',
    'LIMA',
    'LORETO',
    'MADRE DE DIOS',
    'MOQUEGUA',
    'PASCO',
    'PIURA',
    'PUNO',
    'SAN MARTÍN',
    'TACNA',
    'TUMBES',
    'UCAYALI',
  ];

  final List<String> _rangos = [
    // Suboficiales (menor rango)
    'S3 PNP',
    'S2 PNP',
    'S1 PNP',

    // Suboficiales Técnicos
    'ST3 PNP',
    'ST2 PNP',
    'ST1 PNP',

    // Suboficiales Superiores
    'SB PNP',
    'SS PNP',

    // Oficiales
    'ALFRZ PNP',
    'TNTE PNP',
    'CAP PNP',

    // Oficiales Superiores
    'MAY PNP',
    'CMDTE PNP',
    'CRNL PNP',

    // General (mayor rango)
    'GNRAL PNP',
  ];

  @override
  void initState() {
    super.initState();
    _isEditing = widget.policia != null;

    if (_isEditing) {
      _nombreController.text = widget.policia!.nombre;
      _apellidoController.text = widget.policia!.apellido;
      // Extraer solo los 9 dígitos del teléfono (sin el +51)
      final telefono = widget.policia!.telefono;
      if (telefono.startsWith('+51') && telefono.length == 12) {
        _telefonoController.text = telefono.substring(3);
      } else {
        _telefonoController.text = telefono;
      }
      _departamentoController.text = widget.policia!.departamento;
      _unidadController.text = widget.policia!.unidad;
      _rangoController.text = widget.policia!.rango;
      _cipController.text = widget.policia!.numeroCip;
      _selectedRol = widget.policia!.rol;
      _isAdmin = widget.policia!.admin;
    } else {
      // Para nuevos usuarios, dejar el campo vacío (solo mostrarán los 9 dígitos)
      _telefonoController.text = '';
    }
  }

  @override
  Widget build(BuildContext context) {
    final sem = context.semantic;
    return ChangeNotifierProvider<PoliciaManagementViewModel>.value(
      value: widget.viewModel,
      child: Dialog(
        backgroundColor: sem.surfaceCard,
        shape: RoundedRectangleBorder(
          borderRadius: AppRadii.modalRadius,
          side: BorderSide(color: sem.borderHairline, width: AppBorders.hairline),
        ),
        child: SizedBox(
          width: MediaQuery.of(context).size.width * 0.9,
          height: MediaQuery.of(context).size.height * 0.8,
          child: Column(
            children: [
              _buildHeader(),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(AppSpacing.lg),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      children: [
                        _buildPersonalInfoSection(),
                        const SizedBox(height: AppSpacing.lg),
                        _buildContactInfoSection(),
                        const SizedBox(height: AppSpacing.lg),
                        _buildProfessionalInfoSection(),
                        const SizedBox(height: AppSpacing.lg),
                        _buildPermissionsSection(),
                      ],
                    ),
                  ),
                ),
              ),
              _buildActions(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeader() {
    final sem = context.semantic;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: const BoxDecoration(
        gradient: AppColors.policeHeroGradient,
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppRadii.modal - 1),
        ),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(AppSpacing.xs),
            decoration: BoxDecoration(
              color: sem.goldAccent.withValues(alpha: 0.18),
              borderRadius: AppRadii.badgeRadius,
              border: Border.all(color: sem.goldAccent.withValues(alpha: 0.4)),
            ),
            child: Icon(
              _isEditing ? Icons.edit : Icons.person_add,
              color: sem.goldAccent,
              size: 22,
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _isEditing ? 'Editar Policía' : 'Nuevo Policía',
                  style: const TextStyle(
                    fontFamily: AppTheme.displayFontFamily,
                    color: Colors.white,
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text(
                  _isEditing
                      ? 'Modificar información institucional'
                      : 'Registrar nueva cuenta autorizada',
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.85),
                    fontSize: 13,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            onPressed: () => Navigator.pop(context),
            icon: const Icon(Icons.close, color: Colors.white),
          ),
        ],
      ),
    );
  }

  Widget _buildPersonalInfoSection() {
    return _buildSection('Información Personal', Icons.person, [
      _buildTextField(
        controller: _nombreController,
        label: 'Nombres',
        icon: Icons.person_outline,
        validator: (value) {
          if (value?.trim().isEmpty ?? true) {
            return 'Los nombres son requeridos';
          }
          return null;
        },
        onChanged: (value) {
          final cursorPosition = _nombreController.selection.start;
          final upperValue = value.toUpperCase();
          _nombreController.value = _nombreController.value.copyWith(
            text: upperValue,
            selection: TextSelection.collapsed(offset: cursorPosition),
          );
        },
      ),
      const SizedBox(height: 16),
      _buildTextField(
        controller: _apellidoController,
        label: 'Apellidos',
        icon: Icons.person_outline,
        validator: (value) {
          if (value?.trim().isEmpty ?? true) {
            return 'Los apellidos son requeridos';
          }
          return null;
        },
        onChanged: (value) {
          final cursorPosition = _apellidoController.selection.start;
          final upperValue = value.toUpperCase();
          _apellidoController.value = _apellidoController.value.copyWith(
            text: upperValue,
            selection: TextSelection.collapsed(offset: cursorPosition),
          );
        },
      ),
    ]);
  }

  Widget _buildContactInfoSection() {
    return _buildSection('Información de Contacto', Icons.contact_phone, [
      _buildPhoneNumberField(),
    ]);
  }

  Widget _buildProfessionalInfoSection() {
    return _buildSection('Información Profesional', Icons.work, [
      _buildDropdownField(
        value:
            _departamentoController.text.isEmpty
                ? null
                : _departamentoController.text,
        label: 'Departamento',
        icon: Icons.location_on,
        items: _departamentos,
        onChanged: (value) {
          _departamentoController.text = value ?? '';
        },
        validator: (value) {
          if (value?.trim().isEmpty ?? true) {
            return 'El departamento es requerido';
          }
          return null;
        },
      ),
      const SizedBox(height: 16),
      _buildTextField(
        controller: _unidadController,
        label: 'Unidad',
        icon: Icons.business,
        validator: (value) {
          if (value?.trim().isEmpty ?? true) {
            return 'La unidad es requerida';
          }
          return null;
        },
        onChanged: (value) {
          final cursorPosition = _unidadController.selection.start;
          final upperValue = value.toUpperCase();
          _unidadController.value = _unidadController.value.copyWith(
            text: upperValue,
            selection: TextSelection.collapsed(offset: cursorPosition),
          );
        },
      ),
      const SizedBox(height: 16),
      _buildDropdownField(
        value: _rangoController.text.isEmpty ? null : _rangoController.text,
        label: 'Rango',
        icon: Icons.military_tech,
        items: _rangos,
        onChanged: (value) {
          _rangoController.text = value ?? '';
        },
        validator: (value) {
          if (value?.trim().isEmpty ?? true) {
            return 'El rango es requerido';
          }
          return null;
        },
      ),
      const SizedBox(height: 16),
      _buildTextField(
        controller: _cipController,
        label: 'Número CIP',
        icon: Icons.badge,
        validator: (value) {
          if (value?.trim().isEmpty ?? true) {
            return 'El CIP es requerido';
          }
          return null;
        },
        onChanged: (value) {
          final cursorPosition = _cipController.selection.start;
          final upperValue = value.toUpperCase();
          _cipController.value = _cipController.value.copyWith(
            text: upperValue,
            selection: TextSelection.collapsed(offset: cursorPosition),
          );
        },
      ),
    ]);
  }

  Widget _buildPermissionsSection() {
    final sem = context.semantic;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return _buildSection('Permisos y Rol', Icons.admin_panel_settings, [
      Container(
        decoration: BoxDecoration(
          color: sem.surfaceSubtle,
          borderRadius: AppRadii.heroRadius,
          border: Border.all(
            color: sem.borderHairline,
            width: AppBorders.hairline,
          ),
          boxShadow: AppShadows.card(isDark: isDark),
        ),
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.all(AppSpacing.lg),
              decoration: BoxDecoration(
                gradient: AppColors.policeHeroGradient,
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(AppRadii.hero - 1),
                ),
                border: Border(
                  bottom: BorderSide(
                    color: _isAdmin
                        ? sem.goldAccent
                        : Colors.white.withValues(alpha: 0.14),
                    width: _isAdmin ? AppBorders.kpiTopStripe : AppBorders.hairline,
                  ),
                ),
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(AppSpacing.sm),
                    decoration: BoxDecoration(
                      color: sem.goldAccent.withValues(alpha: 0.18),
                      borderRadius: AppRadii.tileRadius,
                    ),
                    child: Icon(
                      _isAdmin ? Icons.admin_panel_settings : Icons.security,
                      color: sem.goldAccent,
                      size: 24,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Nivel de Acceso',
                          style: TextStyle(
                            fontFamily: AppTheme.displayFontFamily,
                            color: Colors.white,
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          _isAdmin ? 'ADMINISTRADOR' : 'ESTÁNDAR',
                          style: TextStyle(
                            color: _isAdmin
                                ? AppColors.sidebarActiveFg
                                : Colors.white.withValues(alpha: 0.85),
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Row(
                children: [
                  Expanded(
                    child: _buildPrivilegeOption(
                      title: 'BASICO',
                      subtitle: '',
                      icon: Icons.person_outline,
                      isSelected: !_isAdmin,
                      onTap: () => setState(() => _isAdmin = false),
                      accentColor: sem.actionPrimary,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: _buildPrivilegeOption(
                      title: 'ADMIN',
                      subtitle: '',
                      icon: Icons.admin_panel_settings_outlined,
                      isSelected: _isAdmin,
                      onTap: () => setState(() => _isAdmin = true),
                      accentColor: sem.eyebrowGold,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    ]);
  }

  Widget _buildPrivilegeOption({
    required String title,
    required String subtitle,
    required IconData icon,
    required bool isSelected,
    required VoidCallback onTap,
    required Color accentColor,
  }) {
    final sem = context.semantic;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: AppDurations.fast,
        padding: const EdgeInsets.all(AppSpacing.md),
        decoration: BoxDecoration(
          color: isSelected
              ? (isDark ? sem.bottomNavActivePill : sem.brandNavy)
              : sem.surfaceCard,
          borderRadius: AppRadii.tileRadius,
          border: Border.all(
            color: isSelected ? sem.goldAccent : sem.borderHairline,
            width: isSelected ? 1.5 : AppBorders.hairline,
          ),
          boxShadow: isSelected ? AppShadows.card(isDark: isDark) : const [],
        ),
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.all(AppSpacing.sm),
              decoration: BoxDecoration(
                color: isSelected
                    ? sem.goldAccent.withValues(alpha: 0.2)
                    : sem.surfaceSubtle,
                borderRadius: AppRadii.inputRadius,
              ),
              child: Icon(
                icon,
                color: isSelected ? AppColors.sidebarActiveFg : accentColor,
                size: 24,
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              title,
              style: TextStyle(
                fontFamily: AppTheme.displayFontFamily,
                fontWeight: FontWeight.w700,
                fontSize: 14,
                color: isSelected ? Colors.white : sem.textPrimary,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: AppSpacing.xs),
            if (isSelected)
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.xs,
                  vertical: 3,
                ),
                decoration: BoxDecoration(
                  color: sem.goldAccent,
                  borderRadius: AppRadii.badgeRadius,
                ),
                child: const Text(
                  'SELECCIONADO',
                  style: TextStyle(
                    color: AppColors.primaryDark,
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildSection(String title, IconData icon, List<Widget> children) {
    final sem = context.semantic;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: sem.surfaceCard,
        borderRadius: AppRadii.cardRadius,
        border: Border.all(color: sem.borderHairline, width: AppBorders.hairline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: sem.eyebrowGold, size: 20),
              const SizedBox(width: AppSpacing.xs),
              Text(
                title,
                style: TextStyle(
                  fontFamily: AppTheme.displayFontFamily,
                  fontSize: 15.5,
                  fontWeight: FontWeight.w800,
                  color: sem.textPrimary,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          ...children,
        ],
      ),
    );
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String label,
    required IconData icon,
    TextInputType? keyboardType,
    String? Function(String?)? validator,
    void Function(String)? onChanged,
  }) {
    final sem = context.semantic;
    return TextFormField(
      controller: controller,
      keyboardType: keyboardType,
      validator: validator,
      onChanged: onChanged,
      style: TextStyle(
        fontSize: 14,
        color: sem.textPrimary,
        fontWeight: FontWeight.w500,
      ),
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: Icon(icon, color: sem.actionPrimary),
      ),
    );
  }

  Widget _buildDropdownField({
    required String? value,
    required String label,
    required IconData icon,
    required List<String> items,
    required void Function(String?) onChanged,
    String? Function(String?)? validator,
  }) {
    final sem = context.semantic;
    return DropdownButtonFormField<String>(
      value: value,
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: Icon(icon, color: sem.actionPrimary),
      ),
      items: items.map((item) {
        return DropdownMenuItem(value: item, child: Text(item));
      }).toList(),
      onChanged: onChanged,
      validator: validator,
    );
  }

  Widget _buildActions() {
    final sem = context.semantic;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: sem.surfaceSubtle,
        border: Border(top: BorderSide(color: sem.borderHairline)),
        borderRadius: const BorderRadius.vertical(
          bottom: Radius.circular(AppRadii.modal - 1),
        ),
      ),
      child: AnimatedBuilder(
        animation: widget.viewModel,
        builder: (context, child) {
          final isLoading = _isEditing
              ? widget.viewModel.updateState == RequestState.Loading
              : widget.viewModel.createState == RequestState.Loading;

          return Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: isLoading ? null : () => Navigator.pop(context),
                  style: AppButtonStyles.secondaryButtonStyle(isDark: isDark),
                  child: const Text('Cancelar'),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                flex: 2,
                child: ElevatedButton(
                  onPressed: isLoading ? null : _submitForm,
                  style: isDark
                      ? AppButtonStyles.goldButtonStyle
                      : AppButtonStyles.primaryButtonStyle,
                  child: isLoading
                      ? const SizedBox(
                          height: 20,
                          width: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                          ),
                        )
                      : Text(_isEditing ? 'Actualizar' : 'Crear Policía'),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  void _submitForm() async {
    if (!_formKey.currentState!.validate()) return;

    // Usar directamente el viewModel pasado como parámetro
    final viewModel = widget.viewModel;

    // Construir el número completo con +51
    final telefonoCompleto = '+51${_telefonoController.text.trim()}';

    final policia = Policia(
      uid: _isEditing ? widget.policia!.uid : '',
      nombre: _nombreController.text.trim(),
      apellido: _apellidoController.text.trim(),
      telefono: telefonoCompleto,
      departamento: _departamentoController.text.trim(),
      unidad: _unidadController.text.trim(),
      rango: _rangoController.text.trim(),
      numeroCip: _cipController.text.trim(),
      rol: _selectedRol,
      admin: _isAdmin,
      fechaRegistro:
          _isEditing ? widget.policia!.fechaRegistro : DateTime.now(),
    );

    try {
      if (_isEditing) {
        await viewModel.updatePolicia(policia);
      } else {
        await viewModel.createPolicia(policia);
      }

      if (mounted) {
        Navigator.pop(context);
        _showSuccessMessage(viewModel.successMessage);
      }
    } catch (e) {
      if (mounted) {
        _showErrorMessage(viewModel.errorMessage);
      }
    }
  }

  void _showSuccessMessage(String message) {
    final sem = context.semantic;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const Icon(Icons.check_circle, color: Colors.white),
            const SizedBox(width: AppSpacing.xs),
            Text(message),
          ],
        ),
        backgroundColor: sem.foundEmerald,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: AppRadii.badgeRadius),
      ),
    );
  }

  void _showErrorMessage(String message) {
    final sem = context.semantic;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const Icon(Icons.error, color: Colors.white),
            const SizedBox(width: AppSpacing.xs),
            Expanded(child: Text(message)),
          ],
        ),
        backgroundColor: sem.emergencyCrimson,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: AppRadii.badgeRadius),
        duration: const Duration(seconds: 4),
      ),
    );
  }

  @override
  void dispose() {
    _nombreController.dispose();
    _apellidoController.dispose();
    _telefonoController.dispose();
    _departamentoController.dispose();
    _unidadController.dispose();
    _rangoController.dispose();
    _cipController.dispose();
    super.dispose();
  }

  Widget _buildPhoneNumberField() {
    final sem = context.semantic;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Teléfono',
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: sem.textSecondary,
          ),
        ),
        const SizedBox(height: AppSpacing.xs),
        Container(
          decoration: BoxDecoration(
            color: sem.inputFill,
            border: Border.all(color: sem.inputBorder, width: AppBorders.hairline),
            borderRadius: AppRadii.inputRadius,
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.sm,
                  vertical: AppSpacing.md,
                ),
                decoration: BoxDecoration(
                  color: sem.surfaceSubtle,
                  borderRadius: const BorderRadius.only(
                    topLeft: Radius.circular(AppRadii.input - 1),
                    bottomLeft: Radius.circular(AppRadii.input - 1),
                  ),
                  border: Border(right: BorderSide(color: sem.borderHairline)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.phone, color: sem.textSecondary, size: 18),
                    const SizedBox(width: AppSpacing.xs),
                    Text(
                      '+51',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: sem.textPrimary,
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: TextFormField(
                  controller: _telefonoController,
                  keyboardType: TextInputType.number,
                  maxLength: 9,
                  style: TextStyle(
                    color: sem.textPrimary,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(9),
                  ],
                  decoration: const InputDecoration(
                    hintText: '',
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    contentPadding: EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 14,
                    ),
                    counterText: '',
                  ),
                  validator: (value) {
                    if (value?.trim().isEmpty ?? true) {
                      return 'El teléfono es requerido';
                    }
                    if (value!.length != 9) {
                      return 'Debe tener exactamente 9 dígitos';
                    }
                    return null;
                  },
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'Ingrese los 9 dígitos de su número celular',
          style: TextStyle(fontSize: 12, color: sem.textMuted),
        ),
      ],
    );
  }
}
