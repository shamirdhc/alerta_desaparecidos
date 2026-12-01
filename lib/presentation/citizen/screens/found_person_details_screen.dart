import 'package:flutter/material.dart';
import 'package:alerta_desaparecidos/helpers/share_helper.dart';
import '../../../common/styles/styles.dart';
import '../../../core/performance/adaptive_performance_service.dart';
import '../../../domain/entities/desaparecido.dart';
import 'package:intl/intl.dart';
import 'full_screen_image_screen.dart';

class FoundPersonDetailsScreen extends StatefulWidget {
  final Desaparecido desaparecido;

  const FoundPersonDetailsScreen({super.key, required this.desaparecido});

  @override
  State<FoundPersonDetailsScreen> createState() => _FoundPersonDetailsScreenState();
}

class _FoundPersonDetailsScreenState extends State<FoundPersonDetailsScreen>
    with TickerProviderStateMixin {
  late AnimationController _celebrationController;
  late AnimationController _pulseController;
  late Animation<double> _celebrationAnimation;
  late Animation<double> _pulseAnimation;

  @override
  void initState() {
    super.initState();

    _celebrationController = AnimationController(
      duration: const Duration(milliseconds: 1500),
      vsync: this,
    );

    _pulseController = AnimationController(
      duration: const Duration(milliseconds: 2000),
      vsync: this,
    );

    _celebrationAnimation = Tween<double>(
      begin: 0.0,
      end: 1.0,
    ).animate(CurvedAnimation(
      parent: _celebrationController,
      curve: Curves.elasticOut,
    ));

    _pulseAnimation = Tween<double>(
      begin: 1.0,
      end: 1.1,
    ).animate(CurvedAnimation(
      parent: _pulseController,
      curve: Curves.easeInOut,
    ));

    // Iniciar animaciones
    _celebrationController.forward();
    AdaptivePerformanceService.repeatIfAmbient(_pulseController, reverse: true);
  }

  @override
  void dispose() {
    _celebrationController.dispose();
    _pulseController.dispose();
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
          leading: IconButton(
            icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.white, size: 20),
            onPressed: () => Navigator.of(context).maybePop(),
            tooltip: 'Volver',
          ),
          title: const Text(
            '¡PERSONA ENCONTRADA!',
            style: TextStyle(
              fontFamily: AppTheme.displayFontFamily,
              fontWeight: FontWeight.w800,
              color: Colors.white,
              fontSize: 18,
            ),
          ),
          backgroundColor: Colors.transparent,
          elevation: 0,
          flexibleSpace: Container(
            decoration: const BoxDecoration(
              gradient: AppColors.policeHeroGradient,
            ),
          ),
          actions: [
            Container(
              margin: const EdgeInsets.only(right: AppSpacing.xs),
              child: IconButton(
                icon: Container(
                  padding: const EdgeInsets.all(AppSpacing.xs),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.14),
                    borderRadius: AppRadii.buttonRadius,
                    border: Border.all(
                      color: AppColors.goldSoftBorder,
                      width: AppBorders.hairline,
                    ),
                  ),
                  child: const Icon(Icons.share, color: AppColors.goldLight, size: 20),
                ),
                onPressed: () {
                  final d = widget.desaparecido;
                  final fullName = '${d.nombres} ${d.apellidos}'.trim();
                  final location = '${d.distrito ?? ''}, ${d.departamento ?? ''}'.trim();
                  final message =
                      '💚 *¡GRAN NOTICIA! PERSONA LOCALIZADA Y A SALVO* 💚\n\n'
                      '• Nombre: $fullName\n'
                      '• Región: $location\n\n'
                      'Gracias al apoyo solidario de la ciudadanía y a los esfuerzos comunitarios, esta persona ha sido localizada favorablemente.\n\n'
                      '¡Celebramos cada reencuentro familiar!';
                  final String? bestImageUrl = widget.desaparecido.fotoUrl?.isNotEmpty == true
                      ? widget.desaparecido.fotoUrl
                      : (widget.desaparecido.imagenFichaUrl?.isNotEmpty == true
                          ? widget.desaparecido.imagenFichaUrl
                          : null);
                  ShareHelper.shareCase(
                    context: context,
                    message: message,
                    subject: 'Persona Localizada: $fullName',
                    imageUrl: bestImageUrl,
                  );
                },
                tooltip: 'Compartir',
              ),
            ),
          ],
        ),
        body: Container(
          width: double.infinity,
          height: double.infinity,
          color: sem.canvasBg,
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Align(
              alignment: Alignment.topCenter,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 820),
                child: AnimatedBuilder(
                  animation: _celebrationAnimation,
                  builder: (context, child) {
                    return Transform.scale(
                      scale: _celebrationAnimation.value,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          // Header celebratorio
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(AppSpacing.xl),
                            decoration: BoxDecoration(
                              gradient: const LinearGradient(
                                colors: [AppColors.sidebarTop, AppColors.successColor],
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                              ),
                              borderRadius: AppRadii.heroRadius,
                              border: Border.all(
                                color: AppColors.goldSoftBorder,
                                width: AppBorders.hairline,
                              ),
                              boxShadow: AppShadows.hero(isDark: isDark),
                            ),
                            child: Column(
                              children: [
                                AnimatedBuilder(
                                  animation: _pulseAnimation,
                                  builder: (context, child) {
                                    return Transform.scale(
                                      scale: _pulseAnimation.value,
                                      child: Container(
                                        padding: const EdgeInsets.all(AppSpacing.md),
                                        decoration: BoxDecoration(
                                          color: AppColors.goldLight.withValues(alpha: 0.16),
                                          shape: BoxShape.circle,
                                          border: Border.all(color: AppColors.goldSoftBorder),
                                        ),
                                        child: const Icon(
                                          Icons.celebration,
                                          size: 48,
                                          color: AppColors.goldLight,
                                        ),
                                      ),
                                    );
                                  },
                                ),
                                const SizedBox(height: AppSpacing.md),
                                const Text(
                                  '¡MISIÓN CUMPLIDA!',
                                  style: TextStyle(
                                    fontFamily: AppTheme.displayFontFamily,
                                    fontSize: 24,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.white,
                                  ),
                                  textAlign: TextAlign.center,
                                ),
                                const SizedBox(height: AppSpacing.xs),
                                Text(
                                  'Persona Localizada Exitosamente',
                                  style: TextStyle(
                                    fontSize: 16,
                                    color: Colors.white.withValues(alpha: 0.9),
                                    fontWeight: FontWeight.w500,
                                  ),
                                  textAlign: TextAlign.center,
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: AppSpacing.xl),

                          // Información de la persona encontrada
                          Container(
                            decoration: BoxDecoration(
                              color: sem.surfaceCard,
                              borderRadius: AppRadii.cardRadius,
                              border: Border.all(
                                color: sem.borderHairline,
                                width: AppBorders.hairline,
                              ),
                              boxShadow: AppShadows.card(isDark: isDark),
                            ),
                            clipBehavior: Clip.antiAlias,
                            child: Column(
                              children: [
                                // Header con foto
                                Container(
                                  decoration: const BoxDecoration(
                                    gradient: LinearGradient(
                                      colors: [AppColors.sidebarTop, AppColors.successColor],
                                      begin: Alignment.topLeft,
                                      end: Alignment.bottomRight,
                                    ),
                                    borderRadius: BorderRadius.only(
                                      topLeft: Radius.circular(AppRadii.card),
                                      topRight: Radius.circular(AppRadii.card),
                                    ),
                                  ),
                                  padding: const EdgeInsets.all(AppSpacing.lg),
                                  child: Column(
                                    children: [
                                      if (widget.desaparecido.fotoUrl != null)
                                        GestureDetector(
                                          onTap: () {
                                            Navigator.push(
                                              context,
                                              MaterialPageRoute(
                                                builder: (context) => FullScreenImageScreen(
                                                  imageUrl: widget.desaparecido.fotoUrl!,
                                                  heroTag: 'found_details_${widget.desaparecido.id}',
                                                ),
                                              ),
                                            );
                                          },
                                          child: Stack(
                                            alignment: Alignment.bottomRight,
                                            children: [
                                              Container(
                                                height: 200,
                                                width: 200,
                                                decoration: BoxDecoration(
                                                  borderRadius: AppRadii.heroRadius,
                                                  boxShadow: AppShadows.elevated(isDark: isDark),
                                                ),
                                                child: ClipRRect(
                                                  borderRadius: AppRadii.heroRadius,
                                                  child: Image.network(
                                                    widget.desaparecido.fotoUrl!,
                                                    fit: BoxFit.cover,
                                                    loadingBuilder: (context, child, loadingProgress) {
                                                      if (loadingProgress == null) return child;
                                                      return Container(
                                                        color: sem.surfaceSubtle,
                                                        child: Center(
                                                          child: CircularProgressIndicator(
                                                            color: sem.foundEmerald,
                                                          ),
                                                        ),
                                                      );
                                                    },
                                                    errorBuilder: (context, error, stackTrace) {
                                                      return Container(
                                                        color: sem.surfaceSubtle,
                                                        child: Icon(
                                                          Icons.person,
                                                          size: 80,
                                                          color: sem.textMuted,
                                                        ),
                                                      );
                                                    },
                                                  ),
                                                ),
                                              ),
                                              Container(
                                                margin: const EdgeInsets.all(AppSpacing.xs),
                                                padding: const EdgeInsets.all(6),
                                                decoration: BoxDecoration(
                                                  color: AppColors.obsidianNavy.withValues(alpha: 0.72),
                                                  shape: BoxShape.circle,
                                                ),
                                                child: const Icon(
                                                  Icons.fullscreen_rounded,
                                                  color: Colors.white,
                                                  size: 18,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      const SizedBox(height: AppSpacing.md),
                                      Text(
                                        '${widget.desaparecido.nombres} ${widget.desaparecido.apellidos}',
                                        style: const TextStyle(
                                          fontFamily: AppTheme.displayFontFamily,
                                          fontSize: 24,
                                          fontWeight: FontWeight.bold,
                                          color: Colors.white,
                                        ),
                                        textAlign: TextAlign.center,
                                      ),
                                      if (widget.desaparecido.imagenFichaUrl != null &&
                                          widget.desaparecido.imagenFichaUrl!.isNotEmpty) ...[
                                        const SizedBox(height: 14),
                                        ElevatedButton.icon(
                                          onPressed: () {
                                            Navigator.push(
                                              context,
                                              MaterialPageRoute(
                                                builder: (context) => FullScreenImageScreen(
                                                  imageUrl: widget.desaparecido.imagenFichaUrl!,
                                                  heroTag: 'found_ficha_${widget.desaparecido.id}',
                                                ),
                                              ),
                                            );
                                          },
                                          icon: const Icon(Icons.description_outlined, color: Colors.white, size: 18),
                                          label: const Text(
                                            'Ver Ficha de Alerta',
                                            style: TextStyle(
                                              color: Colors.white,
                                              fontWeight: FontWeight.bold,
                                              fontSize: 13,
                                            ),
                                          ),
                                          style: ElevatedButton.styleFrom(
                                            backgroundColor: sem.foundEmerald,
                                            foregroundColor: Colors.white,
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: AppSpacing.md,
                                              vertical: 10,
                                            ),
                                            shape: RoundedRectangleBorder(
                                              borderRadius: AppRadii.pillRadius,
                                            ),
                                            elevation: 1,
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),

                                // Información esencial
                                Padding(
                                  padding: const EdgeInsets.all(AppSpacing.lg),
                                  child: Column(
                                    children: [
                                      if (widget.desaparecido.fechaEncontrado != null)
                                        _buildInfoRow(
                                          Icons.verified_rounded,
                                          'Fecha de localización',
                                          DateFormat('dd/MM/yyyy').format(widget.desaparecido.fechaEncontrado!),
                                          sem.foundEmerald,
                                        ),
                                      _buildInfoRow(
                                        Icons.wc,
                                        'Sexo',
                                        widget.desaparecido.sexo ?? 'No especificado',
                                        sem.foundEmerald,
                                      ),
                                      _buildInfoRow(
                                        Icons.location_on,
                                        'Lugar del hecho / desaparición',
                                        '${widget.desaparecido.distrito ?? ''}, ${widget.desaparecido.provincia ?? ''}, ${widget.desaparecido.departamento ?? ''}',
                                        sem.foundEmerald,
                                      ),
                                      if (widget.desaparecido.fechaDesaparicion != null)
                                        _buildInfoRow(
                                          Icons.calendar_today,
                                          'Fecha de desaparición',
                                          DateFormat('dd/MM/yyyy').format(widget.desaparecido.fechaDesaparicion!),
                                          sem.foundEmerald,
                                        ),
                                      if (widget.desaparecido.unidadACargo != null &&
                                          widget.desaparecido.unidadACargo!.isNotEmpty)
                                        _buildInfoRow(
                                          Icons.local_police_rounded,
                                          'Comisaría o Jurisdicción',
                                          widget.desaparecido.unidadACargo!,
                                          sem.brandNavy,
                                        ),
                                      if (widget.desaparecido.telefonoContacto != null &&
                                          widget.desaparecido.telefonoContacto!.isNotEmpty)
                                        _buildInfoRow(
                                          Icons.phone_in_talk_rounded,
                                          'Teléfono de contacto',
                                          widget.desaparecido.telefonoContacto!,
                                          sem.actionPrimary,
                                        ),
                                      if (widget.desaparecido.detallesAdicionales != null &&
                                          widget.desaparecido.detallesAdicionales!.isNotEmpty)
                                        _buildInfoRow(
                                          Icons.info_outline_rounded,
                                          'Información adicional',
                                          widget.desaparecido.detallesAdicionales!,
                                          sem.foundEmerald,
                                        ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),

                          const SizedBox(height: AppSpacing.lg),

                          // Detalles de cómo fue encontrado
                          if (widget.desaparecido.encontradoDetalles != null &&
                              widget.desaparecido.encontradoDetalles!.isNotEmpty)
                            Container(
                              width: double.infinity,
                              decoration: BoxDecoration(
                                color: sem.foundEmerald.withValues(alpha: isDark ? 0.14 : 0.08),
                                borderRadius: AppRadii.cardRadius,
                                border: Border.all(
                                  color: sem.foundEmerald.withValues(alpha: 0.35),
                                  width: AppBorders.hairline,
                                ),
                              ),
                              padding: const EdgeInsets.all(AppSpacing.lg),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.all(AppSpacing.xs),
                                        decoration: BoxDecoration(
                                          color: sem.foundEmerald.withValues(alpha: 0.15),
                                          borderRadius: AppRadii.badgeRadius,
                                        ),
                                        child: Icon(
                                          Icons.search,
                                          color: sem.foundEmerald,
                                          size: 24,
                                        ),
                                      ),
                                      const SizedBox(width: AppSpacing.sm),
                                      Text(
                                        'Detalles del hallazgo',
                                        style: TextStyle(
                                          fontFamily: AppTheme.displayFontFamily,
                                          fontSize: 18,
                                          fontWeight: FontWeight.bold,
                                          color: sem.foundEmerald,
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: AppSpacing.sm),
                                  Text(
                                    widget.desaparecido.encontradoDetalles!.trim(),
                                    style: TextStyle(
                                      fontSize: 15.5,
                                      color: sem.textPrimary,
                                      height: 1.5,
                                    ),
                                  ),
                                ],
                              ),
                            ),

                          const SizedBox(height: AppSpacing.lg),

                          // Footer celebratorio
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(AppSpacing.lg),
                            decoration: BoxDecoration(
                              gradient: const LinearGradient(
                                colors: [AppColors.sidebarTop, AppColors.successColor],
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                              ),
                              borderRadius: AppRadii.cardRadius,
                              border: Border.all(
                                color: AppColors.goldSoftBorder,
                                width: AppBorders.hairline,
                              ),
                            ),
                            child: Column(
                              children: [
                                const Icon(
                                  Icons.verified,
                                  size: 32,
                                  color: AppColors.goldLight,
                                ),
                                const SizedBox(height: AppSpacing.xs),
                                const Text(
                                  'CASO CERRADO EXITOSAMENTE',
                                  style: TextStyle(
                                    fontFamily: AppTheme.displayFontFamily,
                                    fontSize: 16,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.white,
                                  ),
                                  textAlign: TextAlign.center,
                                ),
                                const SizedBox(height: AppSpacing.xxs),
                                Text(
                                  'Encontrado el ${widget.desaparecido.fechaEncontrado != null ? DateFormat('dd/MM/yyyy').format(widget.desaparecido.fechaEncontrado!) : 'Fecha no especificada'}',
                                  style: const TextStyle(
                                    fontSize: 14,
                                    color: Colors.white70,
                                  ),
                                  textAlign: TextAlign.center,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildInfoRow(IconData icon, String label, String value, Color color) {
    final sem = context.semantic;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.md),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(AppSpacing.xs),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              borderRadius: AppRadii.badgeRadius,
            ),
            child: Icon(icon, color: color, size: 20),
          ),
          const SizedBox(width: AppSpacing.md),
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
                const SizedBox(height: AppSpacing.xxs),
                Text(
                  value,
                  style: TextStyle(
                    fontSize: 16,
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
}