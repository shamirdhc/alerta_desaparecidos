import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:intl/intl.dart';
import '../../../common/styles/styles.dart';
import '../../../domain/entities/desaparecido.dart';
import '../../../helpers/share_helper.dart';
import '../../common_widgets/theme_sun_moon_toggle.dart';
import '../../citizen/screens/full_screen_image_screen.dart';

class FoundDetailsScreen extends StatefulWidget {
  final Desaparecido encontrado;

  const FoundDetailsScreen({super.key, required this.encontrado});

  @override
  State<FoundDetailsScreen> createState() => _FoundDetailsScreenState();
}

class _FoundDetailsScreenState extends State<FoundDetailsScreen>
    with TickerProviderStateMixin {
  late AnimationController _fadeController;
  late Animation<double> _fadeAnimation;

  @override
  void initState() {
    super.initState();
    _fadeController = AnimationController(
      duration: const Duration(milliseconds: 600),
      vsync: this,
    );

    _fadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _fadeController, curve: Curves.easeInOut),
    );

    _fadeController.forward();
  }

  @override
  void dispose() {
    _fadeController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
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
          backgroundColor: sem.topbarBg,
          elevation: 0,
          leading: IconButton(
            icon: FaIcon(
              FontAwesomeIcons.arrowLeft,
              color: sem.textPrimary,
              size: 18,
            ),
            tooltip: 'Volver',
            onPressed: () => Navigator.of(context).maybePop(),
          ),
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'EXPEDIENTE DE PERSONA UBICADA',
                style: TextStyle(
                  fontFamily: AppTheme.displayFontFamily,
                  color: sem.textPrimary,
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.5,
                ),
              ),
              Text(
                'Policía Nacional del Perú • Caso Resuelto',
                style: TextStyle(
                  color: sem.foundEmerald,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          actions: const [
            ThemeSunMoonToggle(),
            SizedBox(width: AppSpacing.xs),
          ],
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(1),
            child: Container(
              color: sem.topbarBorder,
              height: 1,
            ),
          ),
        ),
        body: SafeArea(
          child: FadeTransition(
            opacity: _fadeAnimation,
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 800),
                  child: Column(
                    children: [
                      _buildSuccessBanner(isDark, sem),
                      const SizedBox(height: AppSpacing.lg),
                      if (widget.encontrado.imagenFichaUrl != null &&
                          widget.encontrado.imagenFichaUrl!.isNotEmpty)
                        _buildFichaOficialSection(isDark, sem),
                      const SizedBox(height: AppSpacing.lg),
                      _buildPersonalInfo(isDark, sem),
                      const SizedBox(height: AppSpacing.md),
                      _buildFoundInfo(isDark, sem),
                      const SizedBox(height: AppSpacing.md),
                      _buildLocationInfo(isDark, sem),
                      if (widget.encontrado.encontradoDetalles != null &&
                          widget.encontrado.encontradoDetalles!.isNotEmpty) ...[
                        const SizedBox(height: AppSpacing.md),
                        _buildFoundDetails(isDark, sem),
                      ],
                      const SizedBox(height: AppSpacing.xl),
                      _buildActionButtons(context, sem),
                      const SizedBox(height: AppSpacing.xxl),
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

  Widget _buildSuccessBanner(bool isDark, AppSemanticTheme sem) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.xl),
      decoration: BoxDecoration(
        gradient: AppColors.policeHeroGradient,
        borderRadius: AppRadii.heroRadius,
        border: Border.all(
          color: AppColors.successColor.withValues(alpha: 0.55),
          width: 1.5,
        ),
        boxShadow: AppShadows.hero(isDark: isDark),
      ),
      child: Column(
        children: [
          Stack(
            children: [
              Container(
                width: 100,
                height: 110,
                decoration: BoxDecoration(
                  borderRadius: AppRadii.heroRadius,
                  border: Border.all(color: AppColors.successColor, width: 3),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(AppRadii.card - 1),
                  child: widget.encontrado.fotoUrl != null &&
                          widget.encontrado.fotoUrl!.isNotEmpty
                      ? Image.network(
                          widget.encontrado.fotoUrl!,
                          fit: BoxFit.cover,
                          errorBuilder: (context, error, stackTrace) => Container(
                            color: Colors.white.withValues(alpha: 0.14),
                            child: const Center(
                              child: FaIcon(FontAwesomeIcons.user, color: Colors.white, size: 40),
                            ),
                          ),
                        )
                      : Container(
                          color: Colors.white.withValues(alpha: 0.14),
                          child: const Center(
                            child: FaIcon(FontAwesomeIcons.user, color: Colors.white, size: 40),
                          ),
                        ),
                ),
              ),
              Positioned(
                bottom: 0,
                right: 0,
                child: Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: AppColors.successColor,
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 2),
                  ),
                  child: const FaIcon(
                    FontAwesomeIcons.check,
                    color: Colors.white,
                    size: 13,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: AppSpacing.xxs),
            decoration: BoxDecoration(
              color: AppColors.successColor,
              borderRadius: AppRadii.pillRadius,
            ),
            child: const Text(
              '¡CASO RESUELTO CON ÉXITO!',
              style: TextStyle(
                color: Colors.white,
                fontSize: 11.5,
                fontWeight: FontWeight.w900,
                letterSpacing: 0.8,
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            '${widget.encontrado.nombres} ${widget.encontrado.apellidos}',
            style: const TextStyle(
              fontFamily: AppTheme.displayFontFamily,
              color: Colors.white,
              fontSize: 22,
              fontWeight: FontWeight.w800,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: AppSpacing.xxs),
          const Text(
            'Persona ubicada y reintegrada a su entorno familiar',
            style: TextStyle(
              color: AppColors.goldLight,
              fontSize: 13,
              fontWeight: FontWeight.w500,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  Widget _buildFichaOficialSection(bool isDark, AppSemanticTheme sem) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: sem.surfaceCard,
        borderRadius: AppRadii.heroRadius,
        border: Border.all(color: sem.borderHairline),
        boxShadow: AppShadows.card(isDark: isDark),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(AppSpacing.xs),
                decoration: BoxDecoration(
                  color: sem.actionSoftBg,
                  borderRadius: AppRadii.badgeRadius,
                ),
                child: FaIcon(
                  FontAwesomeIcons.fileLines,
                  color: sem.actionPrimary,
                  size: 16,
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'FICHA DE BÚSQUEDA REGISTRADA',
                      style: TextStyle(
                        fontFamily: AppTheme.displayFontFamily,
                        color: sem.textPrimary,
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      'Documento de referencia registrado en el sistema',
                      style: TextStyle(
                        color: sem.textSecondary,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          GestureDetector(
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => FullScreenImageScreen(
                    imageUrl: widget.encontrado.imagenFichaUrl!,
                  ),
                ),
              );
            },
            child: Stack(
              alignment: Alignment.center,
              children: [
                ClipRRect(
                  borderRadius: AppRadii.tileRadius,
                  child: Image.network(
                    widget.encontrado.imagenFichaUrl!,
                    height: 180,
                    width: double.infinity,
                    fit: BoxFit.cover,
                    errorBuilder: (context, error, stackTrace) => Container(
                      height: 100,
                      color: sem.surfaceSubtle,
                      child: Center(
                        child: Text(
                          'Documento registrado en expediente',
                          style: TextStyle(color: sem.textSecondary),
                        ),
                      ),
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.md,
                    vertical: AppSpacing.xs,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.obsidianNavy.withValues(alpha: 0.78),
                    borderRadius: AppRadii.pillRadius,
                    border: Border.all(color: AppColors.goldSoftBorder),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      FaIcon(
                        FontAwesomeIcons.magnifyingGlassPlus,
                        color: AppColors.goldLight,
                        size: 14,
                      ),
                      SizedBox(width: AppSpacing.xs),
                      Text(
                        'Tocar para ampliar con zoom',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPersonalInfo(bool isDark, AppSemanticTheme sem) {
    return _buildSectionCard(
      title: 'INFORMACIÓN PERSONAL',
      icon: FontAwesomeIcons.idCard,
      color: AppColors.kpiSteelBlue,
      isDark: isDark,
      sem: sem,
      children: [
        if (widget.encontrado.dni != null &&
            widget.encontrado.dni!.trim().isNotEmpty)
          _buildInfoItem('DNI', widget.encontrado.dni!, sem),
        if (widget.encontrado.edadCalculada != null &&
            widget.encontrado.edadCalculada! > 0)
          _buildInfoItem('Edad', '${widget.encontrado.edadCalculada} años', sem),
        if (widget.encontrado.sexo != null &&
            widget.encontrado.sexo!.trim().isNotEmpty)
          _buildInfoItem('Sexo', widget.encontrado.sexo!, sem),
        if (widget.encontrado.fechaNacimiento != null)
          _buildInfoItem(
            'Fecha de Nacimiento',
            DateFormat('dd/MM/yyyy').format(widget.encontrado.fechaNacimiento!),
            sem,
          ),
      ],
    );
  }

  Widget _buildFoundInfo(bool isDark, AppSemanticTheme sem) {
    return _buildSectionCard(
      title: 'DATOS DE LA LOCALIZACIÓN',
      icon: FontAwesomeIcons.circleCheck,
      color: sem.foundEmerald,
      isDark: isDark,
      sem: sem,
      children: [
        _buildInfoItem(
          'Estado Actual',
          'UBICADO / RESUELTO',
          sem,
          valueColor: sem.foundEmerald,
        ),
        if (widget.encontrado.fechaEncontrado != null)
          _buildInfoItem(
            'Fecha de Localización',
            DateFormat('dd/MM/yyyy HH:mm').format(widget.encontrado.fechaEncontrado!),
            sem,
          ),
        if (widget.encontrado.fechaDesaparicion != null)
          _buildInfoItem(
            'Fecha de Desaparición Original',
            DateFormat('dd/MM/yyyy HH:mm').format(widget.encontrado.fechaDesaparicion!),
            sem,
          ),
      ],
    );
  }

  Widget _buildLocationInfo(bool isDark, AppSemanticTheme sem) {
    return _buildSectionCard(
      title: 'JURISDICCIÓN POLICIAL',
      icon: FontAwesomeIcons.locationDot,
      color: AppColors.kpiSlateNavy,
      isDark: isDark,
      sem: sem,
      children: [
        if (widget.encontrado.departamento != null &&
            widget.encontrado.departamento!.trim().isNotEmpty)
          _buildInfoItem('Departamento', widget.encontrado.departamento!, sem),
        if (widget.encontrado.provincia != null &&
            widget.encontrado.provincia!.trim().isNotEmpty)
          _buildInfoItem('Provincia', widget.encontrado.provincia!, sem),
        if (widget.encontrado.distrito != null &&
            widget.encontrado.distrito!.trim().isNotEmpty)
          _buildInfoItem('Distrito', widget.encontrado.distrito!, sem),
      ],
    );
  }

  Widget _buildFoundDetails(bool isDark, AppSemanticTheme sem) {
    return _buildSectionCard(
      title: 'ACTA / CIRCUNSTANCIAS DEL HALLAZGO',
      icon: FontAwesomeIcons.fileSignature,
      color: AppColors.goldBrass,
      isDark: isDark,
      sem: sem,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: AppSpacing.xxs),
          child: Text(
            widget.encontrado.encontradoDetalles!,
            style: TextStyle(
              color: sem.textPrimary,
              fontSize: 13.5,
              height: 1.5,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildSectionCard({
    required String title,
    required IconData icon,
    required Color color,
    required bool isDark,
    required AppSemanticTheme sem,
    required List<Widget> children,
  }) {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: sem.surfaceCard,
        borderRadius: AppRadii.heroRadius,
        border: Border.all(color: sem.borderHairline),
        boxShadow: AppShadows.card(isDark: isDark),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: AppSpacing.sm,
            ),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.08),
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(AppRadii.hero - 1),
              ),
              border: Border(
                bottom: BorderSide(color: sem.borderHairline),
              ),
            ),
            child: Row(
              children: [
                FaIcon(icon, color: color, size: 14),
                const SizedBox(width: AppSpacing.xs),
                Text(
                  title,
                  style: TextStyle(
                    fontFamily: AppTheme.displayFontFamily,
                    color: color,
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.5,
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: children,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInfoItem(
    String label,
    String value,
    AppSemanticTheme sem, {
    Color? valueColor,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.xs),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 140,
            child: Text(
              label,
              style: TextStyle(
                color: sem.textSecondary,
                fontSize: 12.5,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: TextStyle(
                color: valueColor ?? sem.textPrimary,
                fontSize: 13,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActionButtons(BuildContext context, AppSemanticTheme sem) {
    return SizedBox(
      width: double.infinity,
      child: ElevatedButton.icon(
        onPressed: () => _shareFoundCase(context),
        icon: const FaIcon(FontAwesomeIcons.shareNodes, size: 16),
        label: const Text('Compartir Comunicado de Ubicación'),
        style: AppButtonStyles.primaryButtonStyle.copyWith(
          backgroundColor: WidgetStatePropertyAll(sem.foundEmerald),
        ),
      ),
    );
  }

  Future<void> _shareFoundCase(BuildContext context) async {
    final e = widget.encontrado;
    final fullName = '${e.nombres} ${e.apellidos}'.trim();
    final dniText = (e.dni != null && e.dni!.isNotEmpty) ? '(DNI: ${e.dni}) ' : '';
    final message =
        '🟢 *PERSONA UBICADA - CASO RESUELTO*\n\n'
        'La Policía Nacional del Perú comunica con satisfacción que *$fullName* $dniText'
        'ha sido *UBICADO(A)* y se encuentra a buen recaudo con sus familiares.\n\n'
        'Agradecemos a la ciudadanía y a los medios de comunicación por su valiosa colaboración.';

    final String? notaUrl = (e.imagenFichaUrl?.isNotEmpty == true)
        ? e.imagenFichaUrl
        : (e.fotoUrl?.isNotEmpty == true ? e.fotoUrl : null);

    await ShareHelper.shareCase(
      context: context,
      message: message,
      subject: 'Persona Ubicada: $fullName',
      imageUrl: notaUrl,
    );
  }
}