import 'package:flutter/material.dart';

/// App-themed CRUD Modals (Success / Error / Warning / Info / Confirm)
/// - Use instead of SnackBars for clearer feedback.
/// - Icons + friendly wording + consistent red theme.
class CrudModals {
  CrudModals._();

  // ---- Theme (matches your red UI) ----
  static const Color _accent = Color(0xFFB71C1C);
  static const Color _bg = Color(0xFFF6F7FB);
  static const Color _cardBorder = Color(0xFFE7E7EF);
  static const Color _textPrimary = Color(0xFF111827);
  static const Color _textBody = Color(0xFF374151);
  static const Color _textMuted = Color(0xFF667085);

  static const Color _success = Color(0xFF027A48);
  static const Color _warning = Color(0xFFB54708);
  static const Color _danger = Color(0xFFB42318);
  static const Color _info = Color(0xFF175CD3);

  static const Color _successBg = Color(0xFFECFDF3);
  static const Color _warningBg = Color(0xFFFFFAEB);
  static const Color _dangerBg = Color(0xFFFEF3F2);
  static const Color _infoBg = Color(0xFFEFF8FF);

  // =========================
  // Public Helpers
  // =========================

  static Future<void> success(
    BuildContext context, {
    String title = 'Success',
    required String message,
    String buttonText = 'Done',
    bool dismissible = true,
  }) {
    return _show(
      context,
      kind: _CrudKind.success,
      title: title,
      message: message,
      primaryText: buttonText,
      dismissible: dismissible,
    );
  }

  static Future<void> error(
    BuildContext context, {
    String title = 'Something went wrong',
    required String message,
    String buttonText = 'Okay',
    bool dismissible = true,
  }) {
    return _show(
      context,
      kind: _CrudKind.error,
      title: title,
      message: message,
      primaryText: buttonText,
      dismissible: dismissible,
    );
  }

  static Future<void> warning(
    BuildContext context, {
    String title = 'Please review',
    required String message,
    String buttonText = 'Got it',
    bool dismissible = true,
  }) {
    return _show(
      context,
      kind: _CrudKind.warning,
      title: title,
      message: message,
      primaryText: buttonText,
      dismissible: dismissible,
    );
  }

  static Future<void> info(
    BuildContext context, {
    String title = 'Heads up',
    required String message,
    String buttonText = 'Okay',
    bool dismissible = true,
  }) {
    return _show(
      context,
      kind: _CrudKind.info,
      title: title,
      message: message,
      primaryText: buttonText,
      dismissible: dismissible,
    );
  }

  /// Confirmation modal (returns true when user confirms)
  /// ✅ Use `destructive: true` for delete actions.
  static Future<bool> confirm(
    BuildContext context, {
    String title = 'Confirm action',
    required String message,
    String confirmText = 'Confirm',
    String cancelText = 'Cancel',
    bool destructive = false,
    bool dismissible = true,
  }) async {
    final res = await showDialog<bool>(
      context: context,
      barrierDismissible: dismissible,
      builder: (ctx) {
        final kind =
            destructive ? _CrudKind.destructiveConfirm : _CrudKind.info;
        final style = _kindStyle(kind);

        return _CrudDialog(
          title: title,
          message: message,
          icon: style.icon,
          iconBg: style.iconBg,
          iconColor: style.iconColor,
          accent: style.accent,
          primaryText: confirmText,
          secondaryText: cancelText,
          primaryIsDestructive: destructive,
          onPrimary: () => Navigator.pop(ctx, true),
          onSecondary: () => Navigator.pop(ctx, false),
        );
      },
    );

    return res ?? false;
  }

  /// Tiny non-blocking “toast modal” (overlay)
  static Future<void> quickToast(
    BuildContext context, {
    String title = 'Done',
    required String message,
    _CrudKind kind = _CrudKind.success,
    Duration duration = const Duration(seconds: 2),
  }) async {
    final style = _kindStyle(kind);

    if (!context.mounted) return;
    final overlay = Overlay.of(context);

    final entry = OverlayEntry(
      builder: (_) => _QuickToastOverlay(
        bg: _bg,
        border: _cardBorder,
        title: title,
        message: message,
        icon: style.icon,
        iconBg: style.iconBg,
        iconColor: style.iconColor,
        titleColor: _textPrimary,
        messageColor: _textBody,
      ),
    );

    overlay.insert(entry);
    await Future.delayed(duration);
    entry.remove();
  }

  // =========================
  // Internals
  // =========================

  static Future<void> _show(
    BuildContext context, {
    required _CrudKind kind,
    required String title,
    required String message,
    required String primaryText,
    bool dismissible = true,
  }) async {
    final style = _kindStyle(kind);

    await showDialog<void>(
      context: context,
      barrierDismissible: dismissible,
      builder: (ctx) {
        return _CrudDialog(
          title: title,
          message: message,
          icon: style.icon,
          iconBg: style.iconBg,
          iconColor: style.iconColor,
          accent: style.accent,
          primaryText: primaryText,
          secondaryText: dismissible ? 'Close' : null,
          onPrimary: () => Navigator.pop(ctx),
          onSecondary: dismissible ? () => Navigator.pop(ctx) : null,
        );
      },
    );
  }

  static _KindStyle _kindStyle(_CrudKind kind) {
    switch (kind) {
      case _CrudKind.success:
        return const _KindStyle(
          accent: _success,
          iconBg: _successBg,
          iconColor: _success,
          icon: Icons.check_circle_rounded,
        );
      case _CrudKind.warning:
        return const _KindStyle(
          accent: _warning,
          iconBg: _warningBg,
          iconColor: _warning,
          icon: Icons.warning_rounded,
        );
      case _CrudKind.error:
        return const _KindStyle(
          accent: _danger,
          iconBg: _dangerBg,
          iconColor: _danger,
          icon: Icons.error_rounded,
        );
      case _CrudKind.info:
        return const _KindStyle(
          accent: _info,
          iconBg: _infoBg,
          iconColor: _info,
          icon: Icons.info_rounded,
        );
      case _CrudKind.destructiveConfirm:
        return const _KindStyle(
          accent: _danger,
          iconBg: _dangerBg,
          iconColor: _danger,
          icon: Icons.delete_forever_rounded,
        );
    }
  }
}

enum _CrudKind { success, error, warning, info, destructiveConfirm }

class _KindStyle {
  final Color accent;
  final Color iconBg;
  final Color iconColor;
  final IconData icon;

  const _KindStyle({
    required this.accent,
    required this.iconBg,
    required this.iconColor,
    required this.icon,
  });
}

class _CrudDialog extends StatelessWidget {
  final String title;
  final String message;

  final IconData icon;
  final Color iconBg;
  final Color iconColor;
  final Color accent;

  final String primaryText;
  final String? secondaryText;

  final VoidCallback onPrimary;
  final VoidCallback? onSecondary;

  final bool primaryIsDestructive;

  const _CrudDialog({
    required this.title,
    required this.message,
    required this.icon,
    required this.iconBg,
    required this.iconColor,
    required this.accent,
    required this.primaryText,
    required this.secondaryText,
    required this.onPrimary,
    required this.onSecondary,
    this.primaryIsDestructive = false,
  });

  static const Color _bg = Color(0xFFF6F7FB);
  static const Color _border = Color(0xFFE7E7EF);
  static const Color _textPrimary = Color(0xFF111827);
  static const Color _textBody = Color(0xFF374151);
  static const Color _textMuted = Color(0xFF667085);
  static const Color _red = Color(0xFFB71C1C);

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: _bg,
      surfaceTintColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 18),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: const BorderSide(color: _border),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 44,
              height: 5,
              decoration: BoxDecoration(
                color: Colors.black.withOpacity(0.10),
                borderRadius: BorderRadius.circular(999),
              ),
            ),
            const SizedBox(height: 14),
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                color: iconBg,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: accent.withOpacity(0.25)),
              ),
              child: Icon(icon, color: iconColor, size: 30),
            ),
            const SizedBox(height: 14),
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontWeight: FontWeight.w900,
                fontSize: 16.5,
                color: _textPrimary,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontWeight: FontWeight.w600,
                fontSize: 13.5,
                height: 1.35,
                color: _textBody,
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                if (secondaryText != null && onSecondary != null) ...[
                  Expanded(
                    child: OutlinedButton(
                      onPressed: onSecondary,
                      style: OutlinedButton.styleFrom(
                        foregroundColor: _textMuted,
                        side: const BorderSide(color: _border),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        textStyle: const TextStyle(fontWeight: FontWeight.w900),
                      ),
                      child: Text(secondaryText!),
                    ),
                  ),
                  const SizedBox(width: 10),
                ],
                Expanded(
                  child: FilledButton(
                    onPressed: onPrimary,
                    style: FilledButton.styleFrom(
                      backgroundColor: primaryIsDestructive ? accent : _red,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      textStyle: const TextStyle(fontWeight: FontWeight.w900),
                    ),
                    child: Text(primaryText),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Lightweight overlay “toast”
class _QuickToastOverlay extends StatelessWidget {
  final Color bg;
  final Color border;

  final String title;
  final String message;

  final IconData icon;
  final Color iconBg;
  final Color iconColor;

  final Color titleColor;
  final Color messageColor;

  const _QuickToastOverlay({
    required this.bg,
    required this.border,
    required this.title,
    required this.message,
    required this.icon,
    required this.iconBg,
    required this.iconColor,
    required this.titleColor,
    required this.messageColor,
  });

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      ignoring: true,
      child: Align(
        alignment: Alignment.bottomCenter,
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
            child: Material(
              color: Colors.transparent,
              child: Container(
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                decoration: BoxDecoration(
                  color: bg,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: border),
                  boxShadow: const [
                    BoxShadow(
                      blurRadius: 18,
                      offset: Offset(0, 8),
                      color: Color(0x14000000),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: iconBg,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(icon, color: iconColor),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontWeight: FontWeight.w900,
                              fontSize: 13.5,
                              color: titleColor,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            message,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 12.5,
                              height: 1.2,
                              color: messageColor,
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
        ),
      ),
    );
  }
}
