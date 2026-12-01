import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';
import '../../../common/styles/styles.dart';
import '../../../services/account_deletion_service.dart';

class PoliceProfileScreen extends StatefulWidget {
  const PoliceProfileScreen({super.key});

  @override
  State<PoliceProfileScreen> createState() => _PoliceProfileScreenState();
}

class _PoliceProfileScreenState extends State<PoliceProfileScreen>
    with TickerProviderStateMixin {
  late AnimationController _fadeController;
  late AnimationController _slideController;
  late Animation<double> _fadeAnimation;
  late Animation<Offset> _slideAnimation;

  Map<String, dynamic>? userProfile;
  bool isLoading = true;

  @override
  void initState() {
    super.initState();
    _initializeAnimations();
    _loadUserProfile();
  }

  void _initializeAnimations() {
    _fadeController = AnimationController(
      duration: const Duration(milliseconds: 1500),
      vsync: this,
    );
    _slideController = AnimationController(
      duration: const Duration(milliseconds: 1200),
      vsync: this,
    );

    _fadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _fadeController, curve: Curves.easeInOut),
    );

    _slideAnimation = Tween<Offset>(
      begin: const Offset(0, 0.3),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(parent: _slideController, curve: Curves.elasticOut),
    );

    _fadeController.forward();
    _slideController.forward();
  }

  Future<void> _loadUserProfile() async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user != null) {
        // 1. Buscar en la colección 'policias' usando el UID del usuario
        DocumentSnapshot<Map<String, dynamic>> doc =
            await FirebaseFirestore.instance
                .collection('policias')
                .doc(user.uid)
                .get();

        Map<String, dynamic>? data;

        if (doc.exists && doc.data() != null) {
          data = doc.data();
        } else if (user.phoneNumber != null && user.phoneNumber!.isNotEmpty) {
          // 2. Fallback: Buscar por número de teléfono del usuario
          final phoneQuery = await FirebaseFirestore.instance
              .collection('policias')
              .where('telefono', isEqualTo: user.phoneNumber)
              .limit(1)
              .get();

          if (phoneQuery.docs.isNotEmpty) {
            data = phoneQuery.docs.first.data();
            // Sincronizar documento bajo doc(user.uid)
            try {
              await FirebaseFirestore.instance
                  .collection('policias')
                  .doc(user.uid)
                  .set(data, SetOptions(merge: true));
            } catch (_) {}
          }
        }

        if (!mounted) return;
        if (data != null) {
          setState(() {
            userProfile = data;
            isLoading = false;
          });
        } else {
          // Si no se encuentra en policias, mostrar datos genéricos de emergencia
          setState(() {
            userProfile = {
              'nombre': 'Oficial',
              'apellido': 'PNP',
              'rango': 'Efectivo Policial',
              'unidad': 'Unidad de Investigación Policial',
              'numero_cip': 'CIP-${user.uid.substring(0, 6).toUpperCase()}',
              'telefono': user.phoneNumber ?? 'No especificado',
              'departamento': 'No especificado',
              'admin': false,
              'rol': 'policia',
            };
            isLoading = false;
          });
        }
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        isLoading = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error al cargar perfil: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  String _formatDate(dynamic timestamp) {
    if (timestamp == null) return 'No especificado';

    try {
      if (timestamp is Timestamp) {
        final date = timestamp.toDate();
        return DateFormat('dd/MM/yyyy HH:mm').format(date);
      } else if (timestamp is String) {
        return timestamp;
      }
      return 'Formato no válido';
    } catch (e) {
      return 'Error en fecha';
    }
  }

  String _getFullName() {
    final nombre = userProfile?['nombre'] ?? '';
    final apellido = userProfile?['apellido'] ?? '';
    return '$nombre $apellido'.trim();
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
        body: Column(
          children: [
            _buildCustomAppBar(),
            Expanded(
              child: isLoading
                  ? Center(
                      child: CircularProgressIndicator(
                        valueColor: AlwaysStoppedAnimation<Color>(sem.actionPrimary),
                      ),
                    )
                  : FadeTransition(
                      opacity: _fadeAnimation,
                      child: SlideTransition(
                        position: _slideAnimation,
                        child: _buildContent(),
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCustomAppBar() {
    return Container(
      decoration: const BoxDecoration(
        gradient: AppColors.policeHeroGradient,
        border: Border(
          bottom: BorderSide(color: AppColors.goldSoftBorder, width: AppBorders.hairline),
        ),
      ),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: AppSpacing.sm,
          ),
          child: Row(
            children: [
              InkWell(
                onTap: () => Navigator.of(context).maybePop(),
                borderRadius: AppRadii.inputRadius,
                child: Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.1),
                    borderRadius: AppRadii.inputRadius,
                    border: Border.all(color: Colors.white.withValues(alpha: 0.16)),
                  ),
                  child: const FaIcon(
                    FontAwesomeIcons.arrowLeft,
                    color: Colors.white,
                    size: 18,
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              const Expanded(
                child: Text(
                  'MI PERFIL POLICIAL',
                  style: TextStyle(
                    fontFamily: AppTheme.displayFontFamily,
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.0,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppColors.goldLight.withValues(alpha: 0.16),
                  borderRadius: AppRadii.inputRadius,
                  border: Border.all(color: AppColors.goldSoftBorder),
                ),
                child: FaIcon(
                  userProfile?['admin'] == true
                      ? FontAwesomeIcons.userShield
                      : FontAwesomeIcons.userTie,
                  color: AppColors.goldLight,
                  size: 18,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildContent() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 840),
          child: Column(
            children: [
              _buildProfileHeader(),
              const SizedBox(height: AppSpacing.xl),
              _buildPersonalInfoCard(),
              const SizedBox(height: AppSpacing.lg),
              _buildProfessionalInfoCard(),
              const SizedBox(height: AppSpacing.lg),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: () => AccountDeletionService.confirmAndDeleteAccount(
                    context,
                    isPoliceAccount: true,
                  ),
                  icon: const Icon(Icons.delete_outline_rounded, color: AppColors.errorColor),
                  label: const Text(
                    'Eliminar mi cuenta y datos locales',
                    style: TextStyle(
                      color: AppColors.errorColor,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    side: BorderSide(color: AppColors.errorColor.withValues(alpha: 0.5)),
                    shape: RoundedRectangleBorder(borderRadius: AppRadii.cardRadius),
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.xl),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildProfileHeader() {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bool isAdmin = userProfile?['admin'] == true;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.xl),
      decoration: BoxDecoration(
        gradient: AppColors.policeHeroGradient,
        borderRadius: AppRadii.heroRadius,
        border: Border.all(
          color: isAdmin ? AppColors.goldLight : AppColors.goldSoftBorder,
          width: isAdmin ? 1.5 : AppBorders.hairline,
        ),
        boxShadow: AppShadows.hero(isDark: isDark),
      ),
      child: Column(
        children: [
          Container(
            width: 96,
            height: 96,
            decoration: BoxDecoration(
              color: AppColors.goldLight.withValues(alpha: 0.16),
              shape: BoxShape.circle,
              border: Border.all(
                color: AppColors.goldLight,
                width: 2.5,
              ),
            ),
            child: CircleAvatar(
              radius: 44,
              backgroundColor: Colors.transparent,
              child: FaIcon(
                isAdmin ? FontAwesomeIcons.userShield : FontAwesomeIcons.userTie,
                color: AppColors.goldLight,
                size: 38,
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          Text(
            _getFullName().isNotEmpty ? _getFullName() : 'Usuario Policial',
            style: const TextStyle(
              fontFamily: AppTheme.displayFontFamily,
              color: Colors.white,
              fontSize: 22,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.8,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            userProfile?['rango'] ?? 'Oficial de Policía',
            style: const TextStyle(
              color: AppColors.sidebarItemFg,
              fontSize: 15,
              fontWeight: FontWeight.w500,
            ),
            textAlign: TextAlign.center,
          ),
          if (isAdmin) ...[
            const SizedBox(height: AppSpacing.sm),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: AppSpacing.xxs),
              decoration: BoxDecoration(
                color: AppColors.goldLight,
                borderRadius: AppRadii.pillRadius,
              ),
              child: const Text(
                'ADMINISTRADOR',
                style: TextStyle(
                  color: AppColors.sidebarTop,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 0.8,
                ),
              ),
            ),
          ],
          const SizedBox(height: AppSpacing.md),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.xs),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.12),
              borderRadius: AppRadii.pillRadius,
              border: Border.all(color: Colors.white.withValues(alpha: 0.2)),
            ),
            child: Text(
              'CIP: ${userProfile?['numero_cip'] ?? 'No especificado'}',
              style: const TextStyle(
                color: AppColors.goldLight,
                fontSize: 13.5,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.8,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPersonalInfoCard() {
    return _buildGlassCard(
      title: 'INFORMACIÓN PERSONAL',
      icon: FontAwesomeIcons.idCard,
      accentColor: AppColors.kpiSteelBlue,
      child: Column(
        children: [
          _buildInfoRow('Nombre', userProfile?['nombre'] ?? 'No especificado'),
          _buildInfoRow(
            'Apellido',
            userProfile?['apellido'] ?? 'No especificado',
          ),
          _buildInfoRow(
            'Teléfono',
            userProfile?['telefono'] ?? 'No especificado',
          ),
          _buildInfoRow(
            'Departamento',
            userProfile?['departamento'] ?? 'No especificado',
          ),
          _buildInfoRow(
            'Fecha de Registro',
            _formatDate(userProfile?['fecha_registro']),
          ),
        ],
      ),
    );
  }

  Widget _buildProfessionalInfoCard() {
    return _buildGlassCard(
      title: 'INFORMACIÓN PROFESIONAL',
      icon: FontAwesomeIcons.shield,
      accentColor: AppColors.kpiMutedPurple,
      child: Column(
        children: [
          _buildInfoRow('Rango', userProfile?['rango'] ?? 'No especificado'),
          _buildInfoRow('Unidad', userProfile?['unidad'] ?? 'No especificado'),
          _buildInfoRow(
            'Número CIP',
            userProfile?['numero_cip'] ?? 'No especificado',
          ),
          _buildInfoRow('Rol', userProfile?['rol'] ?? 'policia'),
          _buildInfoRow(
            'Privilegios',
            userProfile?['admin'] == true
                ? 'Administrador'
                : 'Usuario estándar',
          ),
        ],
      ),
    );
  }

  Widget _buildGlassCard({
    required String title,
    required IconData icon,
    required Color accentColor,
    required Widget child,
  }) {
    final sem = context.semantic;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: sem.surfaceCard,
        borderRadius: AppRadii.heroRadius,
        border: Border.all(color: sem.borderHairline, width: AppBorders.hairline),
        boxShadow: AppShadows.card(isDark: isDark),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(AppSpacing.sm),
                decoration: BoxDecoration(
                  color: accentColor,
                  borderRadius: AppRadii.tileRadius,
                ),
                child: FaIcon(icon, color: Colors.white, size: 18),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    fontFamily: AppTheme.displayFontFamily,
                    color: sem.textPrimary,
                    fontSize: 15.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.4,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Divider(color: sem.borderHairline),
          const SizedBox(height: AppSpacing.sm),
          child,
        ],
      ),
    );
  }

  Widget _buildInfoRow(String label, String value) {
    final sem = context.semantic;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 120,
            child: Text(
              label,
              style: TextStyle(
                color: sem.textSecondary,
                fontSize: 13.5,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          Text(': ', style: TextStyle(color: sem.textSecondary, fontSize: 13.5)),
          Expanded(
            child: Text(
              value,
              style: TextStyle(
                color: sem.textPrimary,
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    _fadeController.dispose();
    _slideController.dispose();
    super.dispose();
  }
}
