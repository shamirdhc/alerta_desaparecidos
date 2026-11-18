import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:alerta_desaparecidos/common/styles/app_colors.dart';
import '../../helpers/database_helpers.dart';
import '../../services/gps_location_service.dart';
import '../../services/session_service.dart';
import '../../services/spectator_mode_service.dart';
import '../../services/pwa_install_service.dart';
import 'modern_login_screen.dart';
import '../common_widgets/language_selector_toggle.dart';
import '../../common/localization/app_strings.dart';

/// Pantalla Oficial de Bienvenida y Configuración Rápida Ciudadana.
/// Reemplaza el antiguo flujo de dos pantallas (Welcome + Login Google).
/// Solicita una única vez en la primera instalación:
/// 1. Nombres
/// 2. Apellidos
/// 3. Número de Celular (9 dígitos)
/// 4. Ubicación de Alerta: Departamento, Provincia y Distrito (con auto-detección GPS).
/// Permite ingresar al instante a la plataforma sin necesidad de contraseña ni correos.
class WelcomeScreen extends StatefulWidget {
  const WelcomeScreen({super.key});

  @override
  State<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends State<WelcomeScreen>
    with TickerProviderStateMixin {
  // Animaciones de entrada
  late AnimationController _fadeController;
  late AnimationController _floatController;
  late Animation<double> _fadeAnimation;
  late Animation<Offset> _floatAnimation;

  // Controladores de texto
  final TextEditingController _nombresController = TextEditingController();
  final TextEditingController _apellidosController = TextEditingController();
  final TextEditingController _celularController = TextEditingController();

  // Helper de Ubigeo
  final DatabaseHelper _dbHelper = DatabaseHelper();
  List<Map<String, dynamic>> _departamentos = [];
  List<Map<String, dynamic>> _provincias = [];
  List<Map<String, dynamic>> _distritos = [];

  Map<String, dynamic>? _selectedDep;
  Map<String, dynamic>? _selectedProv;
  Map<String, dynamic>? _selectedDist;

  bool _isDetectingGps = false;
  bool _isSubmitting = false;

  @override
  void initState() {
    super.initState();
    _initAnimations();
    _loadInitialData();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      PwaInstallService.checkAndShowAutoInstallPrompt(
        context,
        delay: const Duration(seconds: 4),
      );
    });
  }

  void _initAnimations() {
    _fadeController = AnimationController(
      duration: const Duration(milliseconds: 900),
      vsync: this,
    );
    _fadeAnimation = CurvedAnimation(
      parent: _fadeController,
      curve: Curves.easeOutCubic,
    );

    _floatController = AnimationController(
      duration: const Duration(milliseconds: 2400),
      vsync: this,
    )..repeat(reverse: true);

    _floatAnimation = Tween<Offset>(
      begin: Offset.zero,
      end: const Offset(0, -0.04),
    ).animate(
      CurvedAnimation(parent: _floatController, curve: Curves.easeInOutSine),
    );

    _fadeController.forward();
  }

  Future<void> _loadInitialData() async {
    try {
      final deps = await _dbHelper.getDepartamentos();
      if (!mounted) return;

      setState(() {
        _departamentos = deps;
      });

      // Intentar auto-seleccionar si hay una ubicación GPS guardada previamente
      final loc = await GpsLocationService.getSavedLocation();
      if (loc != null && mounted && deps.isNotEmpty) {
        _applyDetectedLocation(loc.departamento, loc.provincia, loc.distrito);
      }
    } catch (e) {
      debugPrint('Aviso cargando ubigeo inicial: $e');
    }
  }

  Future<void> _applyDetectedLocation(String deptName, String provName, [String? distName]) async {
    if (_departamentos.isEmpty) {
      final deps = await _dbHelper.getDepartamentos();
      if (!mounted) return;
      setState(() => _departamentos = deps);
    }
    if (_departamentos.isEmpty) return;

    final depMatch = _departamentos.firstWhere(
      (d) => GpsLocationService.matches(d['name'].toString(), deptName),
      orElse: () => <String, dynamic>{},
    );

    if (depMatch.isNotEmpty && depMatch['id'] != null) {
      final depId = depMatch['id'].toString();
      final provs = await _dbHelper.getProvincias(depId);
      if (!mounted) return;

      Map<String, dynamic>? provMatch;
      if (provName.isNotEmpty) {
        provMatch = provs.firstWhere(
          (p) => GpsLocationService.matches(p['name'].toString(), provName),
          orElse: () => <String, dynamic>{},
        );
      }

      List<Map<String, dynamic>> dists = [];
      Map<String, dynamic>? distMatch;

      if (provMatch != null && provMatch.isNotEmpty && provMatch['id'] != null) {
        final provId = provMatch['id'].toString();
        dists = await _dbHelper.getDistritos(provId);
        if (distName != null && distName.isNotEmpty && dists.isNotEmpty) {
          final normTargetDist = GpsLocationService.normalize(distName);

          // 1. Coincidencia exacta normalizada
          distMatch = dists.firstWhere(
            (dist) => GpsLocationService.normalize(dist['name'].toString()) == normTargetDist,
            orElse: () => <String, dynamic>{},
          );

          // 2. Coincidencia por palabra completa dentro del objetivo (ej. "Talavera" en "Talavera de la Reyna")
          if (distMatch.isEmpty) {
            distMatch = dists.firstWhere(
              (dist) {
                final dNorm = GpsLocationService.normalize(dist['name'].toString());
                final regex = RegExp(r'\b' + RegExp.escape(dNorm) + r'\b');
                return regex.hasMatch(normTargetDist);
              },
              orElse: () => <String, dynamic>{},
            );
          }

          // 3. Coincidencia inversa de palabra completa (ej. objetivo "Talavera" en nombre de distrito)
          if (distMatch.isEmpty) {
            distMatch = dists.firstWhere(
              (dist) {
                final dNorm = GpsLocationService.normalize(dist['name'].toString());
                final regex = RegExp(r'\b' + RegExp.escape(normTargetDist) + r'\b');
                return regex.hasMatch(dNorm);
              },
              orElse: () => <String, dynamic>{},
            );
          }

          // 4. Subcadena bidireccional tolerante
          if (distMatch.isEmpty) {
            distMatch = dists.firstWhere(
              (dist) {
                final dNorm = GpsLocationService.normalize(dist['name'].toString());
                return normTargetDist.contains(dNorm) || dNorm.contains(normTargetDist);
              },
              orElse: () => <String, dynamic>{},
            );
          }
        }
      }

      setState(() {
        _selectedDep = depMatch;
        _provincias = provs;
        _selectedProv = (provMatch != null && provMatch.isNotEmpty) ? provMatch : null;
        _distritos = dists;
        _selectedDist = (distMatch != null && distMatch.isNotEmpty) ? distMatch : null;
      });
    }
  }

  Future<void> _detectGpsLocation() async {
    setState(() => _isDetectingGps = true);
    HapticFeedback.lightImpact();

    try {
      final loc = await GpsLocationService.getCurrentLocation(requestPermission: true);
      if (loc != null && loc.departamento.isNotEmpty) {
        await _applyDetectedLocation(loc.departamento, loc.provincia, loc.distrito);
        if (mounted) {
          final distText = loc.distrito.isNotEmpty ? ' • ${loc.distrito}' : '';
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Row(
                children: [
                  const Icon(Icons.check_circle_rounded, color: Colors.white, size: 20),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Ubicación detectada: ${loc.departamento} • ${loc.provincia}$distText',
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ),
                ],
              ),
              backgroundColor: const Color(0xFF059669),
              behavior: SnackBarBehavior.floating,
              duration: const Duration(seconds: 4),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
          );
        }
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('No se pudo obtener el GPS exacto. Selecciona tu ubicación manualmente.'),
              backgroundColor: Color(0xFFD97706),
              behavior: SnackBarBehavior.floating,
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Aviso GPS: $e. Elige tu zona en los selectores.'),
            backgroundColor: const Color(0xFFD97706),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isDetectingGps = false);
      }
    }
  }

  Future<void> _onDepartamentoSelected(Map<String, dynamic> dep) async {
    final depId = dep['id'].toString();
    setState(() {
      _selectedDep = dep;
      _selectedProv = null;
      _selectedDist = null;
      _provincias = [];
      _distritos = [];
    });

    try {
      final provs = await _dbHelper.getProvincias(depId);
      if (mounted) {
        setState(() {
          _provincias = provs;
        });
      }
    } catch (e) {
      debugPrint('Error cargando provincias: $e');
    }
  }

  Future<void> _onProvinciaSelected(Map<String, dynamic> prov) async {
    final provId = prov['id'].toString();
    setState(() {
      _selectedProv = prov;
      _selectedDist = null;
      _distritos = [];
    });

    try {
      final dists = await _dbHelper.getDistritos(provId);
      if (mounted) {
        setState(() {
          _distritos = dists;
        });
      }
    } catch (e) {
      debugPrint('Error cargando distritos: $e');
    }
  }

  Future<void> _submitOnboarding() async {
    final nombres = _nombresController.text.trim();
    final apellidos = _apellidosController.text.trim();
    final celular = _celularController.text.trim();

    if (nombres.length < 2) {
      _showWarningSnackBar('Por favor, ingresa tus nombres completos.');
      return;
    }

    if (apellidos.length < 2) {
      _showWarningSnackBar('Por favor, ingresa tus apellidos completos.');
      return;
    }

    if (celular.length != 9 || !celular.startsWith('9')) {
      _showWarningSnackBar('Ingresa un número de celular válido de 9 dígitos (inicia con 9).');
      return;
    }

    if (_selectedDep == null || _selectedProv == null || _selectedDist == null) {
      _showWarningSnackBar('Por favor, selecciona tu Departamento, Provincia y Distrito de alerta.');
      return;
    }

    setState(() => _isSubmitting = true);
    HapticFeedback.mediumImpact();

    final depName = _selectedDep!['name'].toString().trim().toUpperCase();
    final provName = _selectedProv!['name'].toString().trim();
    final distName = _selectedDist!['name'].toString().trim();
    final fullName = '$nombres $apellidos'.trim();

    try {
      // 1. Autenticación anónima silenciosa en segundo plano
      User? user = FirebaseAuth.instance.currentUser;
      if (user == null) {
        try {
          final userCred = await FirebaseAuth.instance
              .signInAnonymously()
              .timeout(const Duration(seconds: 6));
          user = userCred.user;
        } catch (authError) {
          debugPrint('⚠️ [AUTH SILENCIOSA] Aviso o fallback offline: $authError');
        }
      }

      final String effectiveUid = user?.uid ?? 'citizen_${DateTime.now().millisecondsSinceEpoch}';

      // 2. Persistir localmente en SharedPreferences de forma inmediata (Offline-First)
      await SessionService.saveUserSession(
        userRole: 'citizen',
        userId: effectiveUid,
        phoneNumber: celular,
        userName: fullName,
        nombres: nombres,
        apellidos: apellidos,
        departamento: depName,
        provincia: provName,
        distrito: distName,
        markOnboardingCompleted: true,
      );

      // Guardar también en ubicación GPS para filtros del feed
      await GpsLocationService.saveLocation(depName, provName, distrito: distName);

      // 3. Sincronizar en Firestore con la colección 'ciudadanos'
      try {
        await FirebaseFirestore.instance.collection('ciudadanos').doc(effectiveUid).set({
          'uid': effectiveUid,
          'nombres': nombres,
          'apellidos': apellidos,
          'nombre_completo': fullName,
          'celular': celular,
          'telefono': celular,
          'departamento': depName,
          'provincia': provName,
          'distrito': distName,
          'fecha_registro': FieldValue.serverTimestamp(),
          'origen_registro': 'onboarding_ciudadano_rapido',
        }, SetOptions(merge: true)).timeout(const Duration(seconds: 4));
      } catch (firestoreError) {
        debugPrint('⚠️ [FIRESTORE SYNC] Aviso al sincronizar perfil: $firestoreError');
      }

      if (!mounted) return;

      // 4. Navegación directa al inicio ciudadano eliminando el historial
      Navigator.of(context).pushNamedAndRemoveUntil('/citizen_home', (route) => false);
    } catch (e) {
      debugPrint('Error durante onboarding: $e');
      if (mounted) {
        _showWarningSnackBar('Ocurrió un inconveniente: $e. Reintenta por favor.');
      }
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  Future<void> _enterAsExplorer() async {
    setState(() => _isSubmitting = true);
    HapticFeedback.lightImpact();

    try {
      await SpectatorModeService.enterSpectatorMode(context);
    } catch (e) {
      debugPrint('Error entrando en modo explorador: $e');
      if (mounted) {
        _showWarningSnackBar('Inconveniente al iniciar modo explorador. Reintenta por favor.');
      }
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  void _showWarningSnackBar(String message) {
    HapticFeedback.heavyImpact();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const Icon(Icons.info_outline_rounded, color: Colors.white, size: 22),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                message,
                style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5),
              ),
            ),
          ],
        ),
        backgroundColor: const Color(0xFFDC2626),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        duration: const Duration(seconds: 4),
      ),
    );
  }

  Future<void> _openSelectorModal({
    required String title,
    required List<Map<String, dynamic>> items,
    required Function(Map<String, dynamic>) onSelected,
  }) async {
    if (items.isEmpty) return;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        String filter = '';
        return StatefulBuilder(
          builder: (modalCtx, setModalState) {
            final filteredItems = items.where((it) {
              final name = it['name']?.toString().toLowerCase() ?? '';
              return name.contains(filter.toLowerCase());
            }).toList();

            return Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 580),
                child: Container(
              height: MediaQuery.of(context).size.height * 0.72,
              decoration: const BoxDecoration(
                color: Color(0xFF0F172A),
                borderRadius: BorderRadius.only(
                  topLeft: Radius.circular(28),
                  topRight: Radius.circular(28),
                ),
                border: Border(
                  top: BorderSide(color: Color(0x33F59E0B), width: 1.5),
                ),
              ),
              child: Column(
                children: [
                  // Barra de arrastre
                  Container(
                    width: 44,
                    height: 4.5,
                    margin: const EdgeInsets.only(top: 12, bottom: 16),
                    decoration: BoxDecoration(
                      color: Colors.white24,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),

                  // Título
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          title,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.close_rounded, color: Colors.white70),
                          onPressed: () => Navigator.pop(modalCtx),
                        ),
                      ],
                    ),
                  ),

                  // Buscador predictivo rápido
                  Padding(
                    padding: const EdgeInsets.fromLTRB(18, 6, 18, 12),
                    child: TextField(
                      style: const TextStyle(color: Colors.white, fontSize: 14),
                      decoration: InputDecoration(
                        filled: true,
                        fillColor: Colors.white.withOpacity(0.08),
                        hintText: 'Buscar en la lista...',
                        hintStyle: const TextStyle(color: Colors.white54, fontSize: 13.5),
                        prefixIcon: const Icon(Icons.search_rounded, color: Colors.white70, size: 20),
                        contentPadding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(16),
                          borderSide: BorderSide(color: Colors.white.withOpacity(0.15)),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(16),
                          borderSide: BorderSide(color: Colors.white.withOpacity(0.15)),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(16),
                          borderSide: const BorderSide(color: Color(0xFFF59E0B), width: 1.5),
                        ),
                      ),
                      onChanged: (val) {
                        setModalState(() => filter = val.trim());
                      },
                    ),
                  ),

                  // Lista scrolleable
                  Expanded(
                    child: filteredItems.isEmpty
                        ? const Center(
                            child: Text(
                              'No se encontraron coincidencias',
                              style: TextStyle(color: Colors.white54, fontSize: 13.5),
                            ),
                          )
                        : ListView.separated(
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                            itemCount: filteredItems.length,
                            separatorBuilder: (_, __) => Divider(color: Colors.white.withOpacity(0.06), height: 1),
                            itemBuilder: (_, index) {
                              final item = filteredItems[index];
                              final itemName = item['name']?.toString() ?? '';
                              return ListTile(
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                title: Text(
                                  itemName,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 14.5,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                                trailing: const Icon(Icons.chevron_right_rounded, color: Colors.white38, size: 18),
                                onTap: () {
                                  Navigator.pop(modalCtx);
                                  onSelected(item);
                                },
                              );
                            },
                          ),
                  ),
                ],
              ),
            ),
          ),
        );
          },
        );
      },
    );
  }

  void _navigateToPoliceLogin() {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const ModernLoginScreen()),
    );
  }

  @override
  void dispose() {
    _fadeController.dispose();
    _floatController.dispose();
    _nombresController.dispose();
    _apellidosController.dispose();
    _celularController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    final isQuechua = strings.isQuechua;

    return Scaffold(
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: const BoxDecoration(
          gradient: AppColors.policeHeroGradient,
        ),
        child: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 500),
              child: FadeTransition(
                opacity: _fadeAnimation,
                child: SingleChildScrollView(
                  physics: const BouncingScrollPhysics(),
                  padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
                  child: Column(
                    children: [
                      const SizedBox(height: 10),

                      // Insignia Institucional + Selector de Idioma (Quechua / Español)
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Flexible(
                            child: _buildHeaderInsignia(isQuechua),
                          ),
                          const SizedBox(width: 8),
                          const LanguageSelectorToggle(),
                        ],
                      ),

                      const SizedBox(height: 22),

                      // Logo 3D con efecto de iluminación y halo
                      _build3DAnimatedLogo(),

                      const SizedBox(height: 20),

                      // Título y propuesta de valor
                      _buildTitleAndSubtitle(isQuechua),

                      const SizedBox(height: 24),

                      // Tarjeta de Formulario Rápido
                      _buildQuickRegistrationCard(isQuechua),

                      const SizedBox(height: 24),

                      // Botón Principal de Entrada
                      _buildEnterButton(isQuechua),

                      const SizedBox(height: 16),

                      // Separador O BIEN
                      _buildDividerOr(isQuechua),

                      const SizedBox(height: 16),

                      // Botón Modo Explorador (Solo mirar)
                      _buildExplorerModeButton(isQuechua),

                      const SizedBox(height: 22),

                      // Footer institucional y acceso policial
                      _buildFooterAndPoliceLink(isQuechua),

                      const SizedBox(height: 16),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeaderInsignia(bool isQuechua) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      decoration: BoxDecoration(
        color: const Color(0xFFF59E0B).withOpacity(0.12),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFF59E0B).withOpacity(0.4), width: 1.2),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.shield_rounded, color: Color(0xFFF59E0B), size: 14),
          const SizedBox(width: 7),
          Flexible(
            child: Text(
              isQuechua ? 'LLAQTAP UTQAY WILLAKUYNIN • PERÚ' : 'RED CIUDADANA DE ALERTA TEMPRANA • PERÚ',
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Color(0xFFFCD34D),
                fontSize: 10.5,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.6,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _build3DAnimatedLogo() {
    return SlideTransition(
      position: _floatAnimation,
      child: Center(
        child: Container(
          width: 130,
          height: 130,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                Color(0xFF1E3A8A), // Azul institucional
                Color(0xFF0F172A), // Slate profundo
              ],
            ),
            border: Border.all(
              color: const Color(0xFFF59E0B).withOpacity(0.85),
              width: 3.0,
            ),
            boxShadow: [
              // Halo exterior dorado/ámbar
              BoxShadow(
                color: const Color(0xFFF59E0B).withOpacity(0.35),
                blurRadius: 36,
                spreadRadius: 6,
                offset: const Offset(0, 8),
              ),
              // Sombra inferior 3D
              const BoxShadow(
                color: Colors.black87,
                blurRadius: 20,
                offset: Offset(0, 14),
              ),
              // Luz cenital interior 3D
              BoxShadow(
                color: Colors.white.withOpacity(0.25),
                blurRadius: 10,
                offset: const Offset(-4, -4),
              ),
            ],
          ),
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Image.asset(
              'assets/icons/icon_police.png',
              fit: BoxFit.contain,
              frameBuilder: (context, child, frame, wasSynchronouslyLoaded) {
                if (wasSynchronouslyLoaded || frame != null) {
                  return child;
                }
                return const Center(
                  child: Icon(
                    Icons.shield_rounded,
                    color: Color(0xFFF59E0B),
                    size: 56,
                  ),
                );
              },
              errorBuilder: (_, __, ___) => const Center(
                child: Icon(
                  Icons.shield_rounded,
                  color: Color(0xFFF59E0B),
                  size: 56,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTitleAndSubtitle(bool isQuechua) {
    return Column(
      children: [
        Text(
          isQuechua ? 'CHINKASQA RUNAKUNA WILLAY' : 'ALERTA DESAPARECIDOS',
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 27,
            fontWeight: FontWeight.w900,
            color: Colors.white,
            letterSpacing: -0.4,
            shadows: [
              Shadow(color: Colors.black54, offset: Offset(0, 3), blurRadius: 8),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.08),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Text(
            isQuechua
                ? 'Llaqtanchispi chinkasqa runakunata maskanapaq utqay willakuy'
                : 'Red Ciudadana de Búsqueda y Alerta Colaborativa',
            style: const TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: Color(0xFF67E8F9),
              letterSpacing: 0.3,
            ),
          ),
        ),
        const SizedBox(height: 12),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10),
          child: Text(
            isQuechua
                ? 'Allin yanapakuyta chaskinaykipaq sutiykita, maypi kasqaykita qillqaykuy. Huk kutillatam ruwanki.'
                : 'Para brindarte alertas inmediatas de tu zona y una atención rápida ante emergencias, indícanos tus datos básicos una sola vez.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 13.5,
              color: Colors.white.withOpacity(0.85),
              height: 1.4,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildQuickRegistrationCard(bool isQuechua) {
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: const Color(0xFF0F172A).withOpacity(0.88),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: Colors.white.withOpacity(0.14), width: 1.2),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.4),
            blurRadius: 24,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Subtítulo de sección
          Row(
            children: [
              const Icon(Icons.person_pin_rounded, color: Color(0xFFF59E0B), size: 20),
              const SizedBox(width: 8),
              Text(
                isQuechua ? 'Yanapaq Llaqtamasipa Willakuynin' : 'Datos del Ciudadano Colaborador',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.2,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // Nombres
          _buildTextField(
            controller: _nombresController,
            label: isQuechua ? 'Sutiykikuna (Nombres)' : 'Nombres',
            hint: isQuechua ? 'Ej. Juan Carlos' : 'Ej. Juan Carlos',
            icon: Icons.person_outline_rounded,
            capitalization: TextCapitalization.words,
          ),

          const SizedBox(height: 12),

          // Apellidos
          _buildTextField(
            controller: _apellidosController,
            label: isQuechua ? 'Ayllu sutiykikuna (Apellidos)' : 'Apellidos',
            hint: isQuechua ? 'Ej. Pérez Quispe' : 'Ej. Pérez Quispe',
            icon: Icons.badge_outlined,
            capitalization: TextCapitalization.words,
          ),

          const SizedBox(height: 12),

          // Celular
          _buildTextField(
            controller: _celularController,
            label: isQuechua ? 'Karu rimana yupay (Celular)' : 'Número de Celular',
            hint: '987 654 321',
            icon: Icons.phone_android_rounded,
            prefixText: '+51 ',
            keyboardType: TextInputType.phone,
            maxLength: 9,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          ),

          const SizedBox(height: 18),
          Divider(color: Colors.white.withOpacity(0.12), height: 1),
          const SizedBox(height: 16),

          // Cabecera de Ubicación Territorial con Botón GPS
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  const Icon(Icons.location_on_rounded, color: Color(0xFF10B981), size: 19),
                  const SizedBox(width: 6),
                  Text(
                    isQuechua ? 'Maypi kasqayki kiti' : 'Tu Zona de Alerta',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 14.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
              // Botón Auto-detectar GPS
              InkWell(
                onTap: _isDetectingGps ? null : _detectGpsLocation,
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: const Color(0xFF10B981).withOpacity(0.15),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFF10B981).withOpacity(0.4), width: 1),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (_isDetectingGps)
                        const SizedBox(
                          width: 13,
                          height: 13,
                          child: CircularProgressIndicator(strokeWidth: 2, color: Color(0xFF34D399)),
                        )
                      else
                        const Icon(Icons.my_location_rounded, color: Color(0xFF34D399), size: 14),
                      const SizedBox(width: 6),
                      Text(
                        isQuechua ? 'GPS tariy' : 'Auto-detectar GPS',
                        style: const TextStyle(
                          color: Color(0xFF34D399),
                          fontSize: 11.5,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 14),

          // 1. Selector Departamento
          _buildSelectorTile(
            label: isQuechua ? 'Suyu (Departamento)' : 'Departamento',
            value: _selectedDep?['name']?.toString() ?? (isQuechua ? 'Suyuta akllay' : 'Seleccionar Departamento'),
            isSelected: _selectedDep != null,
            icon: Icons.map_rounded,
            onTap: () {
              _openSelectorModal(
                title: isQuechua ? 'Suyuta akllay' : 'Seleccionar Departamento',
                items: _departamentos,
                onSelected: (dep) => _onDepartamentoSelected(dep),
              );
            },
          ),

          const SizedBox(height: 10),

          // 2. Selector Provincia
          _buildSelectorTile(
            label: isQuechua ? 'Wamani (Provincia)' : 'Provincia',
            value: _selectedProv?['name']?.toString() ?? (isQuechua ? 'Wamanita akllay' : 'Seleccionar Provincia'),
            isSelected: _selectedProv != null,
            icon: Icons.holiday_village_rounded,
            isEnabled: _selectedDep != null,
            onTap: () {
              if (_selectedDep == null) {
                _showWarningSnackBar(isQuechua ? 'Ñawpaqtaqa huk suyuta akllay.' : 'Elige primero un Departamento.');
                return;
              }
              _openSelectorModal(
                title: isQuechua ? 'Wamanita akllay' : 'Seleccionar Provincia',
                items: _provincias,
                onSelected: (prov) => _onProvinciaSelected(prov),
              );
            },
          ),

          const SizedBox(height: 10),

          // 3. Selector Distrito
          _buildSelectorTile(
            label: isQuechua ? 'Kiti (Distrito)' : 'Distrito',
            value: _selectedDist?['name']?.toString() ?? (isQuechua ? 'Kitita akllay' : 'Seleccionar Distrito'),
            isSelected: _selectedDist != null,
            icon: Icons.location_city_rounded,
            isEnabled: _selectedProv != null,
            onTap: () {
              if (_selectedProv == null) {
                _showWarningSnackBar(isQuechua ? 'Ñawpaqtaqa huk wamanita akllay.' : 'Elige primero una Provincia.');
                return;
              }
              _openSelectorModal(
                title: isQuechua ? 'Kitita akllay' : 'Seleccionar Distrito',
                items: _distritos,
                onSelected: (dist) {
                  setState(() => _selectedDist = dist);
                },
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String label,
    required String hint,
    required IconData icon,
    String? prefixText,
    TextInputType keyboardType = TextInputType.text,
    TextCapitalization capitalization = TextCapitalization.none,
    int? maxLength,
    List<TextInputFormatter>? inputFormatters,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            color: Colors.white.withOpacity(0.9),
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 6),
        TextField(
          controller: controller,
          keyboardType: keyboardType,
          textCapitalization: capitalization,
          maxLength: maxLength,
          inputFormatters: inputFormatters,
          style: const TextStyle(color: Colors.white, fontSize: 14.5, fontWeight: FontWeight.w600),
          decoration: InputDecoration(
            counterText: '',
            filled: true,
            fillColor: Colors.white.withOpacity(0.06),
            prefixText: prefixText,
            prefixStyle: const TextStyle(color: Color(0xFFF59E0B), fontSize: 14.5, fontWeight: FontWeight.bold),
            prefixIcon: Icon(icon, color: Colors.white70, size: 20),
            hintText: hint,
            hintStyle: TextStyle(color: Colors.white.withOpacity(0.35), fontSize: 13.5),
            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: BorderSide(color: Colors.white.withOpacity(0.14)),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: BorderSide(color: Colors.white.withOpacity(0.14)),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: const BorderSide(color: Color(0xFFF59E0B), width: 1.5),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildSelectorTile({
    required String label,
    required String value,
    required bool isSelected,
    required IconData icon,
    required VoidCallback onTap,
    bool isEnabled = true,
  }) {
    return InkWell(
      onTap: isEnabled ? onTap : null,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: isEnabled ? Colors.white.withOpacity(0.06) : Colors.white.withOpacity(0.02),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: isSelected
                ? const Color(0xFFF59E0B).withOpacity(0.6)
                : Colors.white.withOpacity(0.12),
            width: isSelected ? 1.4 : 1.0,
          ),
        ),
        child: Row(
          children: [
            Icon(
              icon,
              size: 19,
              color: isSelected
                  ? const Color(0xFFF59E0B)
                  : (isEnabled ? Colors.white70 : Colors.white24),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: TextStyle(
                      color: Colors.white.withOpacity(0.55),
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    value,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: isSelected ? Colors.white : Colors.white54,
                      fontSize: 13.5,
                      fontWeight: isSelected ? FontWeight.w700 : FontWeight.normal,
                    ),
                  ),
                ],
              ),
            ),
            Icon(
              Icons.keyboard_arrow_down_rounded,
              size: 20,
              color: isEnabled ? Colors.white70 : Colors.white24,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEnterButton(bool isQuechua) {
    return SizedBox(
      width: double.infinity,
      child: ElevatedButton(
        onPressed: _isSubmitting ? null : _submitOnboarding,
        style: ElevatedButton.styleFrom(
          backgroundColor: Colors.white,
          foregroundColor: const Color(0xFF0F172A),
          elevation: 8,
          shadowColor: const Color(0xFFF59E0B).withOpacity(0.35),
          padding: const EdgeInsets.symmetric(vertical: 17),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
        ),
        child: _isSubmitting
            ? Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.5,
                      valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF0F172A)),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Text(
                    isQuechua ? 'Yaykuchkanmi...' : 'Ingresando a la plataforma...',
                    style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800),
                  ),
                ],
              )
            : Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    isQuechua ? 'PLATAFORMAMAN YAYKUY' : 'INGRESAR A LA PLATAFORMA',
                    style: const TextStyle(
                      fontSize: 15.5,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 0.5,
                    ),
                  ),
                  const SizedBox(width: 10),
                  const Icon(Icons.arrow_forward_rounded, size: 20),
                ],
              ),
      ),
    );
  }

  Widget _buildDividerOr(bool isQuechua) {
    return Row(
      children: [
        Expanded(child: Divider(color: Colors.white.withOpacity(0.18), height: 1)),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: Text(
            isQuechua ? 'ICHAQA' : 'O BIEN',
            style: TextStyle(
              color: Colors.white.withOpacity(0.5),
              fontSize: 11,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.0,
            ),
          ),
        ),
        Expanded(child: Divider(color: Colors.white.withOpacity(0.18), height: 1)),
      ],
    );
  }

  Widget _buildExplorerModeButton(bool isQuechua) {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: const Color(0xFF0F172A).withOpacity(0.7),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: const Color(0xFF38BDF8).withOpacity(0.45),
          width: 1.3,
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF0284C7).withOpacity(0.15),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: _isSubmitting ? null : _enterAsExplorer,
          borderRadius: BorderRadius.circular(18),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            child: Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: const Color(0xFF0284C7).withOpacity(0.2),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: const Color(0xFF38BDF8).withOpacity(0.5),
                      width: 1,
                    ),
                  ),
                  child: const Icon(
                    Icons.visibility_rounded,
                    color: Color(0xFF38BDF8),
                    size: 22,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              isQuechua
                                  ? 'Qhawaylla qhaway / Maskay'
                                  : 'Solo quiero explorar y mirar',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 14.5,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 0.1,
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: const Color(0xFFF59E0B).withOpacity(0.2),
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(
                                color: const Color(0xFFF59E0B).withOpacity(0.6),
                                width: 0.8,
                              ),
                            ),
                            child: Text(
                              isQuechua ? 'Mana sesion' : 'Sin sesión',
                              style: const TextStyle(
                                color: Color(0xFFFCD34D),
                                fontSize: 9.5,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 3),
                      Text(
                        isQuechua
                            ? 'Qhawaylla qhaway • Sapa kutim formularioman kutinki'
                            : 'Consulta alertas ciudadanas • Sesión temporal',
                        style: TextStyle(
                          color: Colors.white.withOpacity(0.7),
                          fontSize: 11.5,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                const Icon(
                  Icons.arrow_forward_ios_rounded,
                  color: Color(0xFF38BDF8),
                  size: 15,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildFooterAndPoliceLink(bool isQuechua) {
    return Column(
      children: [
        // Leyenda de confidencialidad
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.lock_outline_rounded, size: 14, color: Colors.white.withOpacity(0.6)),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                isQuechua
                    ? 'Willakuyniykikunaqa Ley N° 29733 kamachikuyman hinam waqaychasqa kachkan.'
                    : 'Datos protegidos conforme a la Ley N° 29733 de Protección de Datos.',
                style: TextStyle(
                  fontSize: 11,
                  color: Colors.white.withOpacity(0.65),
                ),
                textAlign: TextAlign.center,
              ),
            ),
          ],
        ),

        const SizedBox(height: 16),

        // Acceso Administrativo discreto
        InkWell(
          onTap: _navigateToPoliceLogin,
          borderRadius: BorderRadius.circular(10),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.admin_panel_settings_rounded, size: 16, color: Color(0xFF67E8F9)),
                const SizedBox(width: 8),
                Text(
                  isQuechua ? '¿Kamachiqchu kanki? Administrador yaykuy' : '¿Eres Administrador? Acceso de Gestión',
                  style: const TextStyle(
                    fontSize: 12.5,
                    color: Color(0xFF67E8F9),
                    fontWeight: FontWeight.w600,
                    decoration: TextDecoration.underline,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
