import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'package:sohba/core/theme/sohba_palette.dart';

/// Global error handling for the app.
class ErrorBoundary extends StatefulWidget {
  final Widget child;
  final void Function(Object error, StackTrace? stack)? onError;

  const ErrorBoundary({super.key, required this.child, this.onError});

  static void install({
    void Function(Object error, StackTrace? stack)? onError,
  }) {
    FlutterError.onError = (details) {
      FlutterError.presentError(details);
      debugPrint('FlutterError: ${details.exception}\n${details.stack}');
      onError?.call(details.exception, details.stack);
    };

    PlatformDispatcher.instance.onError = (error, stack) {
      debugPrint('PlatformError: $error\n$stack');
      onError?.call(error, stack);
      return true;
    };

    ErrorWidget.builder = (details) => _FriendlyErrorWidget(
          exception: details.exception,
        );
  }

  @override
  State<ErrorBoundary> createState() => _ErrorBoundaryState();
}

class _ErrorBoundaryState extends State<ErrorBoundary> {
  Object? _error;
  ErrorWidgetBuilder? _previousBuilder;
  int _retryKey = 0;

  @override
  void initState() {
    super.initState();
    _previousBuilder = ErrorWidget.builder;
    ErrorWidget.builder = (details) {
      widget.onError?.call(details.exception, details.stack);
      _scheduleError(details.exception);
      return _previousBuilder?.call(details) ??
          _FriendlyErrorWidget(exception: details.exception);
    };
  }

  @override
  void dispose() {
    if (_previousBuilder != null) {
      ErrorWidget.builder = _previousBuilder!;
    }
    super.dispose();
  }

  void _scheduleError(Object error) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _error != null) return;
      setState(() => _error = error);
    });
  }

  void _retry() {
    setState(() {
      _error = null;
      _retryKey++;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_error != null) {
      return _ErrorFallback(error: _error, onRetry: _retry);
    }
    return KeyedSubtree(key: ValueKey(_retryKey), child: widget.child);
  }
}

SohbaPalette _safePalette(BuildContext context) {
  final ext = Theme.of(context).extension<SohbaPalette>();
  if (ext != null) return ext;
  final platformDark =
      PlatformDispatcher.instance.platformBrightness == Brightness.dark;
  return platformDark ? SohbaPalette.dark : SohbaPalette.light;
}

class _ErrorFallback extends StatelessWidget {
  final Object? error;
  final VoidCallback onRetry;

  const _ErrorFallback({this.error, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    final p = _safePalette(context);

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: p.background,
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.error_outline, size: 64, color: p.error),
                const SizedBox(height: 16),
                Text(
                  'حدث خطأ غير متوقع',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: p.textPrimary,
                  ),
                ),
                const SizedBox(height: 8),
                if (error != null)
                  Text(
                    error.toString(),
                    style: TextStyle(
                      fontSize: 12,
                      color: p.textSecondary,
                    ),
                    textAlign: TextAlign.center,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                  ),
                const SizedBox(height: 24),
                FilledButton(
                  onPressed: onRetry,
                  style: FilledButton.styleFrom(
                    backgroundColor: p.emerald,
                    foregroundColor: p.textOnAccent,
                  ),
                  child: const Text('إعادة المحاولة'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _FriendlyErrorWidget extends StatelessWidget {
  final Object? exception;
  const _FriendlyErrorWidget({this.exception});

  @override
  Widget build(BuildContext context) {
    final p = _safePalette(context);

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Container(
        color: p.surface.withValues(alpha: 0.92),
        padding: const EdgeInsets.all(12),
        alignment: Alignment.center,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.warning_amber_rounded, color: p.error, size: 28),
            const SizedBox(height: 6),
            Text(
              'خطأ في هذا العنصر',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.bold,
                color: p.textPrimary,
              ),
            ),
            if (kDebugMode && exception != null) ...[
              const SizedBox(height: 4),
              Text(
                exception.toString(),
                style: TextStyle(
                  fontSize: 10,
                  color: p.textSecondary,
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
