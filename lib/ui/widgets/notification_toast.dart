import 'package:material_ui/material_ui.dart';

import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
import 'nova_icons.dart';

class NotificationToastBanner extends StatelessWidget {
  final ToastNotification? toast;
  final VoidCallback onDismiss;

  const NotificationToastBanner({
    super.key,
    required this.toast,
    required this.onDismiss,
  });

  @override
  Widget build(BuildContext context) {
    final nova = AppPalette.of(context);
    final topPad = MediaQuery.paddingOf(context).top;

    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 260),
      switchInCurve: MotionCurves.easeOutBack,
      switchOutCurve: Curves.easeInCubic,
      transitionBuilder: (child, anim) {
        return FadeTransition(
          opacity: anim,
          child: SlideTransition(
            position: Tween<Offset>(
              begin: const Offset(0, -0.35),
              end: Offset.zero,
            ).animate(anim),
            child: ScaleTransition(
              scale: Tween<double>(begin: 0.94, end: 1.0).animate(anim),
              child: child,
            ),
          ),
        );
      },
      child: toast == null
          ? const SizedBox.shrink()
          : Padding(
              key: ValueKey(toast!.id),
              padding: EdgeInsets.fromLTRB(16, topPad + 10, 16, 0),
              child: Align(
                alignment: Alignment.topCenter,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 420),
                  child: GestureDetector(
                    onVerticalDragEnd: (details) {
                      if ((details.primaryVelocity ?? 0) < -80) {
                        onDismiss();
                      }
                    },
                    onTap: onDismiss,
                    child: GlassSurface(
                      borderRadius: BorderRadius.circular(999),
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: nova.isDark ? 0.45 : 0.14),
                          blurRadius: 22,
                          offset: const Offset(0, 8),
                        ),
                      ],
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          _ToastIcon(type: toast!.type, nova: nova),
                          const SizedBox(width: 10),
                          Flexible(
                            child: Text(
                              toast!.message,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: nova.textPrimary,
                                fontSize: 13.5,
                                fontWeight: FontWeight.w600,
                              ),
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

class _ToastIcon extends StatelessWidget {
  final String type;
  final NovaColors nova;

  const _ToastIcon({required this.type, required this.nova});

  @override
  Widget build(BuildContext context) {
    final color = switch (type) {
      'error' => AppPalette.danger(context),
      'success' => AppPalette.success(context),
      _ => nova.accent,
    };
    final icon = switch (type) {
      'error' => Icons.error_outline_rounded,
      'success' => Icons.check_circle_outline_rounded,
      _ => Icons.info_outline_rounded,
    };
    return Container(
      width: 28,
      height: 28,
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        shape: BoxShape.circle,
      ),
      child: Icon(icon, color: color, size: 17),
    );
  }
}
