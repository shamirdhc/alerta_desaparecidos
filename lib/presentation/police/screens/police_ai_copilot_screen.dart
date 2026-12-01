import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import '../../../common/styles/styles.dart';
import '../../../data/models/comisaria_model.dart';
import '../../../services/ai_guidance_chat_service.dart';

class PoliceAiCopilotScreen extends StatefulWidget {
  final String? initialQuery;

  const PoliceAiCopilotScreen({super.key, this.initialQuery});

  @override
  State<PoliceAiCopilotScreen> createState() => _PoliceAiCopilotScreenState();
}

class _PoliceAiCopilotScreenState extends State<PoliceAiCopilotScreen> {
  final TextEditingController _textController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  late final AiGuidanceChatService _chatService;

  final List<ChatGuidanceMessage> _messages = [];
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _chatService = AiGuidanceChatService(audience: ChatAudience.police);

    // Mensaje de bienvenida táctico policial
    _messages.add(
      ChatGuidanceMessage(
        id: 'copilot_welcome',
        text: '''
👮 Saludos, Oficial. Soy el **Copiloto Táctico Operativo PNP**, tu asistente inteligente en procedimientos, doctrina y normativa para la **Investigación de Personas Desaparecidas**.

Mi base de conocimiento incluye:
- 📋 **D.L. N° 1428 y D.S. 003-2020-IN:** Obligaciones inmediatas del instructor y oficial de guardia (Cero horas).
- ⚡ **Alerta de Emergencia (Alerta Amber):** Criterios de activación inmediata para menores y víctimas de violencia.
- 📱 **Geolocalización Móvil (Art. 13 D.L. 1428):** Requisitos y procedimiento célere ante la Fiscalía Provincial Penal de turno.
- 🛂 **Bloqueo y Alertas:** Coordinación con Migraciones (puestos fronterizos / aeropuertos) y SUTRAN (terminales terrestres).
- 🏢 **Directorio Policial Nacional:** Consulta de cualquier comisaría o unidad PNP para coordinaciones inmediatas.

¿Qué procedimiento operativo o caso deseas consultar?
''',
        isUser: false,
        timestamp: DateTime.now(),
        suggestedChips: [
          '⚡ Criterios de activación de Alerta Amber',
          '📱 Protocolo de geolocalización Art. 13 DL 1428',
          '🛂 Notificación a Migraciones y SUTRAN',
          '📋 Plazos de emisión de Nota de Alerta al SIPD',
          '🏢 Buscar comisaría por distrito',
        ],
      ),
    );

    if (widget.initialQuery != null && widget.initialQuery!.trim().isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _handleSendMessage(widget.initialQuery!);
      });
    }
  }

  @override
  void dispose() {
    _textController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _handleSendMessage(String text) async {
    final query = text.trim();
    if (query.isEmpty || _isLoading) return;

    _textController.clear();
    HapticFeedback.lightImpact();

    final userMsg = ChatGuidanceMessage(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      text: query,
      isUser: true,
      timestamp: DateTime.now(),
    );

    setState(() {
      _messages.add(userMsg);
      _isLoading = true;
    });

    _scrollToBottom();

    try {
      final aiResponse = await _chatService.sendMessage(query);
      if (mounted) {
        setState(() {
          _messages.add(aiResponse);
          _isLoading = false;
        });
        _scrollToBottom();
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _messages.add(
            ChatGuidanceMessage(
              id: DateTime.now().millisecondsSinceEpoch.toString(),
              text: 'Error en el enlace táctico con la IA. Consulta los manuales impresos o comunícate con la DIVINPD central.',
              isUser: false,
              timestamp: DateTime.now(),
            ),
          );
          _isLoading = false;
        });
        _scrollToBottom();
      }
    }
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent + 80,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOutQuad,
        );
      }
    });
  }

  Future<void> _launchCall(String phone) async {
    final clean = phone.replaceAll(RegExp(r'[^0-9]'), '');
    final uri = Uri(scheme: 'tel', path: clean);
    try {
      await launchUrl(uri);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('No se pudo marcar al número $phone')),
        );
      }
    }
  }

  Future<void> _launchMaps(ComisariaModel c) async {
    final query = Uri.encodeComponent(
      '${c.nombre}, ${c.distrito}, ${c.provincia}, Peru',
    );
    final url = Uri.parse('https://www.google.com/maps/search/?api=1&query=$query');
    try {
      await launchUrl(url, mode: LaunchMode.externalApplication);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('No se pudo abrir el mapa.')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        if (Navigator.of(context).canPop()) {
          Navigator.of(context).pop();
        }
      },
      child: Scaffold(
        backgroundColor: context.semantic.canvasBg,
        appBar: AppBar(
          elevation: 0,
          backgroundColor: AppColors.sidebarTop,
          foregroundColor: Colors.white,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back_ios_new_rounded, color: AppColors.goldLight, size: 20),
            tooltip: 'Volver',
            onPressed: () => Navigator.of(context).maybePop(),
          ),
          titleSpacing: 0,
          bottom: const PreferredSize(
            preferredSize: Size.fromHeight(1),
            child: Divider(height: 1, thickness: 1, color: AppColors.goldSoftBorder),
          ),
          title: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(7),
                decoration: BoxDecoration(
                  gradient: AppColors.loginGoldButtonGradient,
                  shape: BoxShape.circle,
                  border: Border.all(color: AppColors.goldSoftBorder),
                ),
                child: const FaIcon(
                  FontAwesomeIcons.shieldHalved,
                  size: 16,
                  color: AppColors.sidebarTop,
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text(
                      'Copiloto Táctico PNP',
                      style: TextStyle(
                        fontFamily: AppTheme.displayFontFamily,
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.3,
                        color: Colors.white,
                      ),
                    ),
                    Row(
                      children: [
                        Container(
                          width: 7,
                          height: 7,
                          decoration: const BoxDecoration(
                            color: AppColors.successColor,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 5),
                        const Text(
                          'Doctrina & Procedimientos PNP • D.L. 1428',
                          style: TextStyle(
                            fontSize: 11,
                            color: AppColors.goldLight,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        body: SafeArea(
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 860),
              child: Column(
                children: [
                  Expanded(
                    child: ListView.builder(
                      controller: _scrollController,
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.md,
                        vertical: AppSpacing.sm,
                      ),
                      itemCount: _messages.length + (_isLoading ? 1 : 0),
                      itemBuilder: (context, index) {
                        if (index == _messages.length && _isLoading) {
                          return _buildTypingIndicator();
                        }
                        final msg = _messages[index];
                        return _buildMessageItem(msg);
                      },
                    ),
                  ),
                  _buildQuickChipsBar(),
                  _buildInputArea(),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildMessageItem(ChatGuidanceMessage msg) {
    final sem = context.semantic;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    if (msg.isUser) {
      return Padding(
        padding: const EdgeInsets.only(bottom: AppSpacing.sm),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.end,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Flexible(
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.md,
                  vertical: AppSpacing.sm,
                ),
                decoration: BoxDecoration(
                  gradient: AppColors.policeCardGradient,
                  borderRadius: const BorderRadius.only(
                    topLeft: Radius.circular(AppRadii.modal),
                    topRight: Radius.circular(AppRadii.modal),
                    bottomLeft: Radius.circular(AppRadii.modal),
                    bottomRight: Radius.circular(AppRadii.xs),
                  ),
                  boxShadow: AppShadows.card(isDark: isDark),
                ),
                child: Text(
                  msg.text,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 14,
                    height: 1.35,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.xs),
            Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                color: sem.surfaceCard,
                shape: BoxShape.circle,
                border: Border.all(color: sem.borderHairline),
              ),
              child: Icon(Icons.badge_outlined, size: 17, color: sem.actionPrimary),
            ),
          ],
        ),
      );
    }

    // Respuesta del Copiloto Táctico
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  gradient: AppColors.loginGoldButtonGradient,
                  shape: BoxShape.circle,
                  border: Border.all(color: AppColors.goldSoftBorder),
                ),
                child: const Center(
                  child: Icon(Icons.local_police_rounded, size: 18, color: AppColors.sidebarTop),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Flexible(
                child: Container(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  decoration: BoxDecoration(
                    color: sem.surfaceCard,
                    borderRadius: const BorderRadius.only(
                      topLeft: Radius.circular(AppRadii.xs),
                      topRight: Radius.circular(AppRadii.modal),
                      bottomLeft: Radius.circular(AppRadii.modal),
                      bottomRight: Radius.circular(AppRadii.modal),
                    ),
                    border: Border.all(color: sem.borderHairline, width: AppBorders.hairline),
                    boxShadow: AppShadows.card(isDark: isDark),
                  ),
                  child: SelectableText(
                    msg.text,
                    style: TextStyle(
                      color: sem.textPrimary,
                      fontSize: 14,
                      height: 1.45,
                    ),
                  ),
                ),
              ),
            ],
          ),

          // Comisarías encontradas
          if (msg.comisarias.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.sm),
            Padding(
              padding: const EdgeInsets.only(left: 44),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '📍 Unidades Policiales encontradas para coordinación:',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: sem.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 6),
                  ...msg.comisarias.map((c) => _buildComisariaCard(c)),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildComisariaCard(ComisariaModel c) {
    final sem = context.semantic;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      margin: const EdgeInsets.only(bottom: AppSpacing.xs),
      padding: const EdgeInsets.all(AppSpacing.sm),
      decoration: BoxDecoration(
        color: sem.surfaceCard,
        borderRadius: AppRadii.cardRadius,
        border: Border.all(color: sem.borderHairline, width: AppBorders.hairline),
        boxShadow: AppShadows.card(isDark: isDark),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: AppColors.goldLight.withValues(alpha: 0.14),
                  borderRadius: AppRadii.badgeRadius,
                ),
                child: const Icon(Icons.local_police, color: AppColors.goldBrass, size: 18),
              ),
              const SizedBox(width: AppSpacing.xs),
              Expanded(
                child: Text(
                  c.nombre,
                  style: TextStyle(
                    fontFamily: AppTheme.displayFontFamily,
                    fontWeight: FontWeight.w800,
                    fontSize: 13.5,
                    color: sem.textPrimary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          if (c.direccion.isNotEmpty) ...[
            Text(
              '${c.direccion} • ${c.distrito} (${c.provincia})',
              style: TextStyle(fontSize: 12, color: sem.textSecondary),
            ),
            const SizedBox(height: 4),
          ],
          if (c.telefono.isNotEmpty) ...[
            Text(
              'Teléfono de Guardia: ${c.telefono}',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: sem.actionPrimary,
              ),
            ),
          ],
          const SizedBox(height: AppSpacing.sm),
          Row(
            children: [
              if (c.telefono.isNotEmpty)
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: () => _launchCall(c.telefono),
                    icon: const Icon(Icons.phone, size: 14),
                    label: const Text('Llamar Guardia', style: TextStyle(fontSize: 11.5)),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: sem.foundEmerald,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
                      shape: RoundedRectangleBorder(borderRadius: AppRadii.buttonRadius),
                    ),
                  ),
                ),
              if (c.telefono.isNotEmpty) const SizedBox(width: AppSpacing.xs),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => _launchMaps(c),
                  icon: const Icon(Icons.directions, size: 14),
                  label: const Text('Ubicación GPS', style: TextStyle(fontSize: 11.5)),
                  style: AppButtonStyles.secondaryButtonStyle(isDark: isDark).copyWith(
                    padding: const WidgetStatePropertyAll(
                      EdgeInsets.symmetric(vertical: AppSpacing.xs),
                    ),
                    minimumSize: const WidgetStatePropertyAll(Size.zero),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildTypingIndicator() {
    final sem = context.semantic;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm, left: 4),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.sm),
            decoration: BoxDecoration(
              color: sem.surfaceCard,
              borderRadius: AppRadii.modalRadius,
              border: Border.all(color: sem.borderHairline),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    valueColor: AlwaysStoppedAnimation<Color>(AppColors.goldBrass),
                  ),
                ),
                const SizedBox(width: AppSpacing.xs),
                Text(
                  'Copiloto Táctico analizando doctrina PNP...',
                  style: TextStyle(
                    fontSize: 12,
                    color: sem.textSecondary,
                    fontStyle: FontStyle.italic,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildQuickChipsBar() {
    final sem = context.semantic;
    final lastMsg = _messages.isNotEmpty ? _messages.last : null;
    final chips = lastMsg?.suggestedChips ?? [];

    if (chips.isEmpty) return const SizedBox.shrink();

    return Container(
      height: 40,
      margin: const EdgeInsets.only(bottom: 6),
      child: ListView.separated(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
        scrollDirection: Axis.horizontal,
        itemCount: chips.length,
        separatorBuilder: (_, __) => const SizedBox(width: AppSpacing.xs),
        itemBuilder: (context, index) {
          final chip = chips[index];
          return ActionChip(
            label: Text(
              chip,
              style: TextStyle(
                fontSize: 11.5,
                color: sem.textPrimary,
                fontWeight: FontWeight.w600,
              ),
            ),
            backgroundColor: sem.surfaceCard,
            side: BorderSide(color: sem.borderHairline, width: AppBorders.hairline),
            shape: RoundedRectangleBorder(borderRadius: AppRadii.pillRadius),
            onPressed: () => _handleSendMessage(chip),
          );
        },
      ),
    );
  }

  Widget _buildInputArea() {
    final sem = context.semantic;
    return Container(
      padding: const EdgeInsets.fromLTRB(AppSpacing.md, AppSpacing.xs, AppSpacing.md, AppSpacing.sm),
      decoration: BoxDecoration(
        color: sem.topbarBg,
        border: Border(top: BorderSide(color: sem.topbarBorder)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
              decoration: BoxDecoration(
                color: sem.inputFill,
                borderRadius: AppRadii.pillRadius,
                border: Border.all(color: sem.inputBorder),
              ),
              child: TextField(
                controller: _textController,
                textInputAction: TextInputAction.send,
                onSubmitted: _handleSendMessage,
                style: TextStyle(fontSize: 14, color: sem.textPrimary),
                decoration: InputDecoration(
                  hintText: 'Consulta procedimiento, DL 1428 o escribe una comisaría...',
                  hintStyle: TextStyle(fontSize: 12.5, color: sem.textMuted),
                  border: InputBorder.none,
                  contentPadding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
                ),
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.xs),
          Container(
            decoration: const BoxDecoration(
              gradient: AppColors.loginGoldButtonGradient,
              shape: BoxShape.circle,
            ),
            child: IconButton(
              icon: _isLoading
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        valueColor: AlwaysStoppedAnimation<Color>(AppColors.sidebarTop),
                      ),
                    )
                  : const Icon(Icons.send_rounded, color: AppColors.sidebarTop, size: 20),
              onPressed: _isLoading ? null : () => _handleSendMessage(_textController.text),
            ),
          ),
        ],
      ),
    );
  }
}
