import 'package:flutter/material.dart';
import '../../common/styles/styles.dart';

/// ============================================================================
/// 📱 SEALED UI STATE MACHINE & REACTIVE BUILDER (DART 3 PATTERNS)
/// ============================================================================
/// Reemplaza la dispersión de variables booleanas de estado en las vistas
/// (`_isLoading`, `_hasError`, `_empty`) con una máquina de estados sellada
/// que garantiza cobertura exhaustiva en tiempo de compilación.

sealed class UiState<T> {
  const UiState();

  const factory UiState.initial() = UiInitial<T>;

  const factory UiState.loading({
    String? message,
    double? progress,
  }) = UiLoading<T>;

  const factory UiState.success(T data) = UiSuccess<T>;

  const factory UiState.empty({
    String? message,
    String? actionLabel,
    VoidCallback? onAction,
  }) = UiEmpty<T>;

  const factory UiState.error(
    String message, {
    VoidCallback? onRetry,
    Object? error,
  }) = UiError<T>;

  /// Helpers rápidos
  bool get isInitial => this is UiInitial<T>;
  bool get isLoading => this is UiLoading<T>;
  bool get isSuccess => this is UiSuccess<T>;
  bool get isEmpty => this is UiEmpty<T>;
  bool get isError => this is UiError<T>;

  T? get dataOrNull => switch (this) {
    UiSuccess(:final data) => data,
    _ => null,
  };
}

final class UiInitial<T> extends UiState<T> {
  const UiInitial();
}

final class UiLoading<T> extends UiState<T> {
  final String? message;
  final double? progress;
  const UiLoading({this.message, this.progress});
}

final class UiSuccess<T> extends UiState<T> {
  final T data;
  const UiSuccess(this.data);
}

final class UiEmpty<T> extends UiState<T> {
  final String? message;
  final String? actionLabel;
  final VoidCallback? onAction;
  const UiEmpty({this.message, this.actionLabel, this.onAction});
}

final class UiError<T> extends UiState<T> {
  final String message;
  final VoidCallback? onRetry;
  final Object? error;
  const UiError(this.message, {this.onRetry, this.error});
}

/// ============================================================================
/// 🎨 WIDGET BUILDER DECLARATIVO PARA UISTATE
/// ============================================================================
/// Renderiza de forma elegante, con animación y soporte táctil accesible,
/// el estado actual de la pantalla o componente.
class UiStateBuilder<T> extends StatelessWidget {
  final UiState<T> state;
  final Widget Function(BuildContext context, T data) onSuccess;
  final Widget Function(BuildContext context, String? message)? onLoading;
  final Widget Function(BuildContext context, String message, VoidCallback? onRetry)? onError;
  final Widget Function(BuildContext context, String? message)? onEmpty;
  final Widget Function(BuildContext context)? onInitial;

  const UiStateBuilder({
    super.key,
    required this.state,
    required this.onSuccess,
    this.onLoading,
    this.onError,
    this.onEmpty,
    this.onInitial,
  });

  @override
  Widget build(BuildContext context) {
    final sem = context.semantic;

    return AnimatedSwitcher(
      duration: AppDurations.fast,
      child: switch (state) {
        UiInitial() => onInitial != null
            ? onInitial!(context)
            : const SizedBox.shrink(),

        UiLoading(:final message) => onLoading != null
            ? onLoading!(context, message)
            : _buildDefaultLoading(sem, message),

        UiSuccess(:final data) => onSuccess(context, data),

        UiEmpty(:final message, :final actionLabel, :final onAction) => onEmpty != null
            ? onEmpty!(context, message)
            : _buildDefaultEmpty(sem, message, actionLabel, onAction),

        UiError(:final message, :final onRetry) => onError != null
            ? onError!(context, message, onRetry)
            : _buildDefaultError(sem, message, onRetry),
      },
    );
  }

  Widget _buildDefaultLoading(AppSemanticTheme sem, String? message) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(
              strokeWidth: 3,
              color: sem.actionPrimary,
            ),
            if (message != null && message.isNotEmpty) ...[
              const SizedBox(height: 14),
              Text(
                message,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: sem.textSecondary,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildDefaultEmpty(
    AppSemanticTheme sem,
    String? message,
    String? actionLabel,
    VoidCallback? onAction,
  ) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(AppSpacing.md),
              decoration: BoxDecoration(
                color: sem.surfaceSubtle,
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.inbox_outlined,
                size: 40,
                color: sem.textMuted,
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            Text(
              message ?? 'No hay elementos registrados por el momento.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: sem.textSecondary,
              ),
            ),
            if (actionLabel != null && onAction != null) ...[
              const SizedBox(height: AppSpacing.md),
              ElevatedButton(
                onPressed: onAction,
                style: AppButtonStyles.primaryButtonStyle,
                child: Text(
                  actionLabel,
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildDefaultError(
    AppSemanticTheme sem,
    String message,
    VoidCallback? onRetry,
  ) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: Container(
          padding: const EdgeInsets.all(AppSpacing.lg),
          decoration: BoxDecoration(
            color: sem.emergencyCrimson.withValues(alpha: 0.08),
            borderRadius: AppRadii.heroRadius,
            border: Border.all(
              color: sem.emergencyCrimson.withValues(alpha: 0.35),
              width: AppBorders.hairline,
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.error_outline_rounded,
                color: sem.emergencyCrimson,
                size: 36,
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                message,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: sem.emergencyCrimson,
                ),
              ),
              if (onRetry != null) ...[
                const SizedBox(height: AppSpacing.md),
                OutlinedButton.icon(
                  onPressed: onRetry,
                  icon: const Icon(Icons.refresh_rounded, size: 18),
                  label: const Text(
                    'Reintentar',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: sem.emergencyCrimson,
                    side: BorderSide(
                      color: sem.emergencyCrimson,
                      width: AppBorders.hairline,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: AppRadii.inputRadius,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
