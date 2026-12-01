import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../common/styles/app_colors.dart';
import '../../../common/styles/app_theme.dart';
import '../../../common/styles/app_tokens.dart';
import '../../../services/session_service.dart';
import '../../../services/fcm_notification_service.dart';
import '../../../services/gps_location_service.dart';
import '../../../services/account_deletion_service.dart';
import '../../../common/constants/peru_locations.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../core/utils/executive_and_duplicate_helpers.dart';
import '../../common_widgets/scale_on_tap.dart';
import '../../common_widgets/tactile_surface_container.dart';

/// Panel de Perfil de Usuario Ciudadano estilo AlToque.
/// Permite visualizar y modificar ÚNICAMENTE los 4 campos solicitados:
/// 1. Nombre Completo
/// 2. Celular
/// 3. Departamento
/// 4. Provincia
/// Incluye detección automática de ubicación por GPS y sincronización con Firestore y SharedPreferences.
class CitizenProfilePanel extends StatefulWidget {
  final String initialName;
  final String initialPhone;
  final String? initialDepartamento;
  final String? initialProvincia;
  final Function(String fullName, String celular, String departamento, String provincia)? onUserUpdated;

  const CitizenProfilePanel({
    super.key,
    required this.initialName,
    this.initialPhone = '',
    this.initialDepartamento,
    this.initialProvincia,
    this.onUserUpdated,
  });

  /// Muestra el panel modal en la parte inferior con esquinas redondeadas y estilo táctil 3D
  static Future<void> show(
    BuildContext context, {
    required String initialName,
    String initialPhone = '',
    String? initialDepartamento,
    String? initialProvincia,
    String? initialDni, // Mantenido para retrocompatibilidad pero ignorado
    Function(String fullName, String departamento, String provincia)? onUserUpdated,
  }) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => CitizenProfilePanel(
        initialName: initialName,
        initialPhone: initialPhone,
        initialDepartamento: initialDepartamento,
        initialProvincia: initialProvincia,
        onUserUpdated: (name, phone, dept, prov) {
          if (onUserUpdated != null) {
            onUserUpdated(name, dept, prov);
          }
        },
      ),
    );
  }

  @override
  State<CitizenProfilePanel> createState() => _CitizenProfilePanelState();
}

class _CitizenProfilePanelState extends State<CitizenProfilePanel> {
  bool _isEditing = false;
  bool _isSaving = false;
  bool _isDetectingGps = false;
  String _loadedNombres = '';
  String _loadedApellidos = '';

  late TextEditingController _nombreCompletoController;
  late TextEditingController _celularController;
  String? _selectedDepartamento;
  String? _selectedProvincia;

  final List<String> _departamentosPeru = PeruLocations.departamentos;

  @override
  void initState() {
    super.initState();
    _nombreCompletoController = TextEditingController(text: widget.initialName.trim());
    _celularController = TextEditingController(text: widget.initialPhone.trim());
    final initialDept = widget.initialDepartamento ?? 'LIMA';
    final matchedDept = PeruLocations.departamentos.firstWhere(
      (d) => PeruLocations.normalize(d) == PeruLocations.normalize(initialDept),
      orElse: () => 'LIMA',
    );
    _selectedDepartamento = matchedDept;
    _selectedProvincia = PeruLocations.matchProvincia(matchedDept, widget.initialProvincia);

    _loadExistingUserData();
  }

  Future<void> _loadExistingUserData() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final cachedNombres = (prefs.getString('user_nombres') ?? '').trim();
      final cachedApellidos = (prefs.getString('user_apellidos') ?? '').trim();
      if (mounted && (cachedNombres.isNotEmpty || cachedApellidos.isNotEmpty)) {
        setState(() {
          _loadedNombres = cachedNombres;
          _loadedApellidos = cachedApellidos;
          if (_nombreCompletoController.text.trim().isEmpty ||
              _nombreCompletoController.text.trim().toLowerCase() == 'usuario') {
            _nombreCompletoController.text =
                '$cachedNombres $cachedApellidos'.trim().toUpperCase();
          }
        });
      }

      final user = FirebaseAuth.instance.currentUser;
      if (user != null) {
        final doc = await FirebaseFirestore.instance.collection('ciudadanos').doc(user.uid).get();
        if (doc.exists && mounted) {
          final data = doc.data();
          if (data != null) {
            setState(() {
              final nombres = data['nombres']?.toString().trim() ?? '';
              final apellidos = data['apellidos']?.toString().trim() ?? '';
              if (nombres.isNotEmpty) _loadedNombres = nombres;
              _loadedApellidos = apellidos;
              final full = data['nombre_completo']?.toString().trim() ?? '$nombres $apellidos'.trim();
              if (full.isNotEmpty) {
                _nombreCompletoController.text = full.toUpperCase();
              } else if (user.displayName != null && user.displayName!.isNotEmpty) {
                _nombreCompletoController.text = user.displayName!.toUpperCase();
              }

              final tel = data['telefono']?.toString() ?? data['celular']?.toString() ?? '';
              if (tel.isNotEmpty) {
                _celularController.text = tel;
              }

              final dept = data['departamento']?.toString();
              if (dept != null && dept.isNotEmpty) {
                final matchedDept = PeruLocations.departamentos.firstWhere(
                  (d) => PeruLocations.normalize(d) == PeruLocations.normalize(dept),
                  orElse: () => _selectedDepartamento ?? 'LIMA',
                );
                _selectedDepartamento = matchedDept;
              }

              final prov = data['provincia']?.toString();
              if (prov != null && prov.isNotEmpty) {
                _selectedProvincia = PeruLocations.matchProvincia(_selectedDepartamento ?? 'LIMA', prov);
              }
            });
          }
        }
      } else {
        final prefs = await SharedPreferences.getInstance();
        final storedDept = prefs.getString('user_departamento') ?? prefs.getString('user_department');
        final storedProv = prefs.getString('user_provincia');
        final storedPhone = prefs.getString('last_phone_number');
        if (mounted) {
          setState(() {
            if (storedDept != null && storedDept.isNotEmpty) {
              final matchedDept = PeruLocations.departamentos.firstWhere(
                (d) => PeruLocations.normalize(d) == PeruLocations.normalize(storedDept),
                orElse: () => _selectedDepartamento ?? 'LIMA',
              );
              _selectedDepartamento = matchedDept;
            }
            if (storedProv != null && storedProv.isNotEmpty) {
              _selectedProvincia = PeruLocations.matchProvincia(_selectedDepartamento ?? 'LIMA', storedProv);
            }
            if (storedPhone != null && storedPhone.isNotEmpty) {
              _celularController.text = storedPhone;
            }
          });
        }
      }
    } catch (e) {
      debugPrint('[PROFILE] Error al cargar datos: $e');
    }
  }

  @override
  void dispose() {
    _nombreCompletoController.dispose();
    _celularController.dispose();
    super.dispose();
  }

  /// Detecta automáticamente departamento y provincia por GPS
  Future<void> _detectLocationWithGps() async {
    setState(() => _isDetectingGps = true);
    HapticFeedback.lightImpact();

    try {
      final result = await GpsLocationService.getCurrentLocation(requestPermission: true);
      if (result != null && mounted) {
        setState(() {
          _selectedDepartamento = result.departamento;
          _selectedProvincia = result.provincia;
        });

        final sem = context.semantic;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: sem.brandNavy,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(borderRadius: AppRadii.cardRadius),
            content: Row(
              children: [
                Icon(Icons.gps_fixed_rounded, color: sem.goldAccent, size: 20),
                const SizedBox(width: AppSpacing.xs),
                Expanded(
                  child: Text(
                    'GPS detectado: ${result.provincia}, ${result.departamento}',
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      }
    } catch (e) {
      debugPrint('[PROFILE] Error detectando GPS: $e');
    } finally {
      if (mounted) {
        setState(() => _isDetectingGps = false);
      }
    }
  }

  Future<void> _saveProfileChanges() async {
    final nombreCompleto = _nombreCompletoController.text.trim().toUpperCase();
    final celular = _celularController.text.trim();
    final rawDept = _selectedDepartamento ?? 'LIMA';
    final departamento = PeruLocations.departamentos.firstWhere(
      (d) => PeruLocations.normalize(d) == PeruLocations.normalize(rawDept),
      orElse: () => 'LIMA',
    );
    final provincia = PeruLocations.matchProvincia(departamento, _selectedProvincia);

    if (nombreCompleto.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Por favor, ingresa tu nombre completo.')),
      );
      return;
    }

    if (celular.isNotEmpty && celular.length < 9) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('El número celular debe tener 9 dígitos.')),
      );
      return;
    }

    setState(() => _isSaving = true);
    HapticFeedback.mediumImpact();

    try {
      final User? user = await SessionService.ensureFirebaseAuth();

      if (user != null) {
        await FirebaseFirestore.instance.collection('ciudadanos').doc(user.uid).set({
          'nombre_completo': nombreCompleto,
          'nombres': nombreCompleto,
          'apellidos': '',
          'telefono': celular,
          'celular': celular,
          'departamento': departamento,
          'provincia': provincia,
          'fecha_actualizacion': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));

        try {
          await user.updateDisplayName(nombreCompleto);
        } catch (_) {}
      }

      await GpsLocationService.saveLocation(departamento, provincia);

      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('user_departamento', departamento);
      await prefs.setString('user_department', departamento);
      await prefs.setString('user_provincia', provincia);
      if (celular.isNotEmpty) {
        await prefs.setString('last_phone_number', celular);
        await prefs.setString('phoneNumber', celular);
        await prefs.setString('user_phone', celular);
      }
      await prefs.setString('user_name', nombreCompleto);
      await prefs.setString('userName', nombreCompleto);

      await SessionService.saveUserSession(
        userId: user?.uid ?? 'citizen_${DateTime.now().millisecondsSinceEpoch}',
        phoneNumber: celular,
        userRole: 'citizen',
        userName: nombreCompleto,
        departamento: departamento,
        provincia: provincia,
        distrito: prefs.getString('user_distrito'),
        markOnboardingCompleted: true,
      );
      unawaited(FCMNotificationService().syncCurrentSessionAndPreferences());

      if (widget.onUserUpdated != null) {
        widget.onUserUpdated!(nombreCompleto, celular, departamento, provincia);
      }

      if (mounted) {
        setState(() {
          _isSaving = false;
          _isEditing = false;
        });

        final sem = context.semantic;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: sem.foundEmerald,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(borderRadius: AppRadii.cardRadius),
            content: const Row(
              children: [
                Icon(Icons.check_circle_rounded, color: Colors.white, size: 20),
                SizedBox(width: AppSpacing.xs),
                Expanded(
                  child: Text(
                    '¡Datos del ciudadano actualizados correctamente!',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isSaving = false);
        final sem = context.semantic;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: sem.emergencyCrimson,
            content: Text('Error al guardar cambios: $e'),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final sem = context.semantic;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final displayName = _nombreCompletoController.text.trim().isNotEmpty
        ? _nombreCompletoController.text.trim()
        : 'Ciudadano Registrado';
    final isNameSameAsLoaded = _loadedNombres.isNotEmpty &&
        displayName.toUpperCase() ==
            '$_loadedNombres $_loadedApellidos'.trim().toUpperCase();
    final initialLetter = ProfileInitialsHelper.resolve(
      nombres: isNameSameAsLoaded ? _loadedNombres : displayName,
      apellidos: isNameSameAsLoaded ? _loadedApellidos : '',
      fullName: displayName,
      authDisplayName: FirebaseAuth.instance.currentUser?.displayName,
      emptyFallback: 'C',
    );

    final deptKey = PeruLocations.departamentos.firstWhere(
      (d) => PeruLocations.normalize(d) == PeruLocations.normalize(_selectedDepartamento ?? 'LIMA'),
      orElse: () => 'LIMA',
    );
    final provinciasDisponibles = PeruLocations.getProvincias(deptKey);
    if (_selectedProvincia != null) {
      _selectedProvincia = PeruLocations.matchProvincia(deptKey, _selectedProvincia);
    }
    if (_selectedProvincia == null && provinciasDisponibles.isNotEmpty) {
      _selectedProvincia = provinciasDisponibles.first;
    }

    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: Align(
        alignment: Alignment.bottomCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: TactileSurfaceContainer(
            borderRadius: const BorderRadius.vertical(
              top: Radius.circular(AppRadii.modal + 6),
            ),
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
            border: Border.all(
              color: sem.borderHairline,
              width: AppBorders.hairline,
            ),
            boxShadow: AppShadows.elevated(isDark: isDark),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 44,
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
                        padding: const EdgeInsets.all(AppSpacing.xs),
                        decoration: BoxDecoration(
                          color: sem.actionSoftBg,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: sem.goldAccent.withValues(alpha: 0.45),
                            width: AppBorders.hairline,
                          ),
                        ),
                        child: Icon(
                          Icons.person_rounded,
                          color: sem.eyebrowGold,
                          size: 20,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _isEditing
                                  ? 'Editar Datos del Ciudadano'
                                  : 'Mi Perfil Ciudadano',
                              style: TextStyle(
                                fontFamily: AppTheme.displayFontFamily,
                                fontSize: 17,
                                fontWeight: FontWeight.w800,
                                color: sem.textPrimary,
                                letterSpacing: 0.1,
                              ),
                            ),
                            Text(
                              'Alerta Desaparecidos Perú',
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w500,
                                color: sem.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close_rounded),
                        color: sem.textSecondary,
                        onPressed: () => Navigator.pop(context),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Center(
                    child: Container(
                      width: 72,
                      height: 72,
                      padding: const EdgeInsets.all(2.5),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: const LinearGradient(
                          colors: [
                            AppColors.goldBrass,
                            AppColors.goldAmber,
                            AppColors.sidebarActiveFg,
                          ],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        boxShadow: AppShadows.card(isDark: isDark),
                      ),
                      child: Container(
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: sem.brandNavy,
                        ),
                        child: Center(
                          child: Text(
                            initialLetter,
                            style: TextStyle(
                              fontFamily: AppTheme.displayFontFamily,
                              fontSize: 28,
                              fontWeight: FontWeight.w800,
                              color: AppColors.sidebarActiveFg,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Center(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.sm,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: sem.foundEmerald.withValues(alpha: 0.12),
                        borderRadius: AppRadii.pillRadius,
                        border: Border.all(
                          color: sem.foundEmerald.withValues(alpha: 0.35),
                          width: AppBorders.hairline,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.verified_rounded,
                            color: sem.foundEmerald,
                            size: 14,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            'Ciudadano Activo • ${_selectedProvincia ?? 'Lima'}, ${_selectedDepartamento ?? 'LIMA'}',
                            style: TextStyle(
                              color: sem.foundEmerald,
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

              const SizedBox(height: 18),

              // Vista de Información o Formulario de Edición (SOLO 4 CAMPOS)
              if (!_isEditing) ...[
                // =============================================================
                // MODO VISTA: SOLO 4 CAMPOS
                // =============================================================
                _buildInfoTile(
                  icon: Icons.person_rounded,
                  label: 'NOMBRE COMPLETO',
                  value: displayName,
                  isDark: isDark,
                ),
                const SizedBox(height: 10),
                _buildInfoTile(
                  icon: Icons.phone_iphone_rounded,
                  label: 'NÚMERO DE CELULAR',
                  value: _celularController.text.isNotEmpty
                      ? _celularController.text
                      : 'No registrado',
                  isDark: isDark,
                ),
                const SizedBox(height: 10),
                _buildInfoTile(
                  icon: Icons.map_rounded,
                  label: 'DEPARTAMENTO',
                  value: _selectedDepartamento ?? 'LIMA',
                  isDark: isDark,
                ),
                const SizedBox(height: 10),
                _buildInfoTile(
                  icon: Icons.location_city_rounded,
                  label: 'PROVINCIA',
                  value: _selectedProvincia ?? 'Lima',
                  isDark: isDark,
                ),

                const SizedBox(height: AppSpacing.lg),
                ScaleOnTap(
                  onTap: () => setState(() => _isEditing = true),
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    decoration: BoxDecoration(
                      gradient: AppColors.primaryButtonGradient,
                      borderRadius: AppRadii.cardRadius,
                      border: Border.all(
                        color: sem.goldAccent.withValues(alpha: 0.35),
                        width: AppBorders.hairline,
                      ),
                      boxShadow: AppShadows.card(isDark: isDark),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.edit_rounded, color: sem.goldAccent, size: 18),
                        const SizedBox(width: AppSpacing.xs),
                        const Text(
                          'Editar Datos',
                          style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w700,
                            fontSize: 14.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  onPressed: () => AccountDeletionService.confirmAndDeleteAccount(context),
                  icon: Icon(Icons.delete_outline_rounded, color: sem.emergencyCrimson, size: 18),
                  label: Text(
                    'Eliminar mi cuenta y datos',
                    style: TextStyle(
                      color: sem.emergencyCrimson,
                      fontWeight: FontWeight.w700,
                      fontSize: 13.5,
                    ),
                  ),
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    side: BorderSide(color: sem.emergencyCrimson.withValues(alpha: 0.45)),
                    shape: RoundedRectangleBorder(borderRadius: AppRadii.cardRadius),
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 12,
                  children: [
                    TextButton(
                      onPressed: () => launchUrl(
                        Uri.parse('https://pnpalerta.web.app/privacidad.html'),
                        mode: LaunchMode.externalApplication,
                      ),
                      child: const Text('Política de Privacidad', style: TextStyle(fontSize: 12)),
                    ),
                    TextButton(
                      onPressed: () => launchUrl(
                        Uri.parse('https://pnpalerta.web.app/terminos.html'),
                        mode: LaunchMode.externalApplication,
                      ),
                      child: const Text('Términos de Uso', style: TextStyle(fontSize: 12)),
                    ),
                  ],
                ),
              ] else ...[
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.sm,
                    vertical: AppSpacing.xs,
                  ),
                  decoration: BoxDecoration(
                    color: sem.execNoteBg,
                    borderRadius: AppRadii.tileRadius,
                    border: Border.all(color: sem.execNoteBorder),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.info_outline_rounded,
                        color: sem.eyebrowGold,
                        size: 18,
                      ),
                      const SizedBox(width: AppSpacing.xs),
                      Expanded(
                        child: Text(
                          'Solo se edita tu Nombre, Celular, Departamento y Provincia para ubicar las alertas cercanas.',
                          style: TextStyle(
                            fontSize: 11.5,
                            color: sem.textPrimary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),

                // 1. Nombre Completo
                _buildInputField(
                  controller: _nombreCompletoController,
                  label: 'Nombre Completo',
                  icon: Icons.person_rounded,
                  isDark: isDark,
                  keyboardType: TextInputType.name,
                ),

                const SizedBox(height: 12),

                // 2. Celular
                _buildInputField(
                  controller: _celularController,
                  label: 'Número de Celular',
                  icon: Icons.phone_iphone_rounded,
                  isDark: isDark,
                  keyboardType: TextInputType.phone,
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(9),
                  ],
                ),

                const SizedBox(height: 12),

                ScaleOnTap(
                  onTap: _isDetectingGps ? null : _detectLocationWithGps,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      vertical: 10,
                      horizontal: AppSpacing.sm,
                    ),
                    decoration: BoxDecoration(
                      color: sem.foundEmerald.withValues(alpha: 0.12),
                      borderRadius: AppRadii.tileRadius,
                      border: Border.all(
                        color: sem.foundEmerald.withValues(alpha: 0.38),
                        width: AppBorders.hairline,
                      ),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        _isDetectingGps
                            ? SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  valueColor: AlwaysStoppedAnimation<Color>(
                                    sem.foundEmerald,
                                  ),
                                ),
                              )
                            : Icon(
                                Icons.my_location_rounded,
                                color: sem.foundEmerald,
                                size: 18,
                              ),
                        const SizedBox(width: AppSpacing.xs),
                        Text(
                          _isDetectingGps
                              ? 'Detectando por GPS...'
                              : 'Usar mi ubicación GPS actual',
                          style: TextStyle(
                            color: sem.foundEmerald,
                            fontWeight: FontWeight.w700,
                            fontSize: 12.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Departamento',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: sem.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      decoration: BoxDecoration(
                        color: sem.inputFill,
                        borderRadius: AppRadii.inputRadius,
                        border: Border.all(
                          color: sem.inputBorder,
                          width: AppBorders.hairline,
                        ),
                      ),
                      child: DropdownButtonHideUnderline(
                        child: DropdownButton<String>(
                          value: _departamentosPeru.contains(_selectedDepartamento)
                              ? _selectedDepartamento
                              : 'LIMA',
                          isExpanded: true,
                          dropdownColor: sem.surfaceCard,
                          icon: const Icon(Icons.arrow_drop_down_rounded),
                          items: _departamentosPeru.map((dept) {
                            return DropdownMenuItem<String>(
                              value: dept,
                              child: Text(
                                dept,
                                style: TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w600,
                                  color: sem.textPrimary,
                                ),
                              ),
                            );
                          }).toList(),
                          onChanged: (val) {
                            if (val != null) {
                              setState(() {
                                _selectedDepartamento = val;
                                final provs = PeruLocations.getProvincias(val);
                                _selectedProvincia = provs.isNotEmpty ? provs.first : null;
                              });
                            }
                          },
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.sm),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Provincia',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: sem.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      decoration: BoxDecoration(
                        color: sem.inputFill,
                        borderRadius: AppRadii.inputRadius,
                        border: Border.all(
                          color: sem.inputBorder,
                          width: AppBorders.hairline,
                        ),
                      ),
                      child: DropdownButtonHideUnderline(
                        child: DropdownButton<String>(
                          value: provinciasDisponibles.contains(_selectedProvincia)
                              ? _selectedProvincia
                              : (provinciasDisponibles.isNotEmpty
                                  ? provinciasDisponibles.first
                                  : null),
                          isExpanded: true,
                          dropdownColor: sem.surfaceCard,
                          icon: const Icon(Icons.arrow_drop_down_rounded),
                          items: provinciasDisponibles.map((prov) {
                            return DropdownMenuItem<String>(
                              value: prov,
                              child: Text(
                                prov,
                                style: TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w600,
                                  color: sem.textPrimary,
                                ),
                              ),
                            );
                          }).toList(),
                          onChanged: (val) {
                            if (val != null) {
                              setState(() => _selectedProvincia = val);
                            }
                          },
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.lg),
                Row(
                  children: [
                    Expanded(
                      child: ScaleOnTap(
                        onTap: () => setState(() => _isEditing = false),
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
                          decoration: BoxDecoration(
                            color: sem.surfaceSubtle,
                            borderRadius: AppRadii.buttonRadius,
                            border: Border.all(
                              color: sem.borderHairline,
                              width: AppBorders.hairline,
                            ),
                          ),
                          child: Center(
                            child: Text(
                              'Cancelar',
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                color: sem.textPrimary,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      flex: 2,
                      child: ScaleOnTap(
                        onTap: _isSaving ? null : _saveProfileChanges,
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
                          decoration: BoxDecoration(
                            color: sem.foundEmerald,
                            borderRadius: AppRadii.buttonRadius,
                            boxShadow: AppShadows.card(isDark: isDark),
                          ),
                          child: Center(
                            child: _isSaving
                                ? const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                                    ),
                                  )
                                : const Text(
                                    'Guardar Cambios',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    ),
  ),
);
  }

  Widget _buildInfoTile({
    required IconData icon,
    required String label,
    required String value,
    required bool isDark,
  }) {
    final sem = context.semantic;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: sem.surfaceCard,
        borderRadius: AppRadii.cardRadius,
        border: Border.all(
          color: sem.borderHairline,
          width: AppBorders.hairline,
        ),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(AppSpacing.xs),
            decoration: BoxDecoration(
              color: sem.actionSoftBg,
              shape: BoxShape.circle,
            ),
            child: Icon(
              icon,
              size: 16,
              color: isDark ? sem.goldAccent : sem.actionPrimary,
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 9.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.6,
                    color: sem.textMuted,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: sem.textPrimary,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInputField({
    required TextEditingController controller,
    required String label,
    required IconData icon,
    required bool isDark,
    TextInputType keyboardType = TextInputType.text,
    List<TextInputFormatter>? inputFormatters,
  }) {
    final sem = context.semantic;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: sem.textSecondary,
          ),
        ),
        const SizedBox(height: 5),
        TextField(
          controller: controller,
          keyboardType: keyboardType,
          inputFormatters: inputFormatters,
          style: TextStyle(
            color: sem.textPrimary,
            fontWeight: FontWeight.w600,
            fontSize: 13.5,
          ),
          decoration: InputDecoration(
            isDense: true,
            filled: true,
            fillColor: sem.inputFill,
            prefixIcon: Icon(icon, size: 18, color: sem.textSecondary),
            contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          ),
        ),
      ],
    );
  }
}
