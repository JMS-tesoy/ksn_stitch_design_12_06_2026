import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

import '../router/navigation.dart';
import '../theme/app_theme.dart';

/// Shared surface motion: 250ms fade with a short rise, on the design curve.
/// Full-screen pushes and modal overlays both go through this so the app has a
/// single transition language instead of Material's 300ms zoom.
Widget ksnSurfaceTransition(
  BuildContext context,
  Animation<double> animation,
  Animation<double> secondaryAnimation,
  Widget child, {
  double slide = .04,
}) {
  // transitionsBuilder runs every frame; CurveTween adds no status listener to
  // the route controller (unlike CurvedAnimation) and needs no dispose().
  final curved = animation.drive(
    CurveTween(curve: KsnMotion.surfaceCurve),
  );
  return FadeTransition(
    opacity: curved,
    child: SlideTransition(
      position: curved.drive(Tween(begin: Offset(0, slide), end: Offset.zero)),
      child: child,
    ),
  );
}

/// Page for pop-out overlays (modal over the previous screen).
class KsnOverlayPage<T> extends CustomTransitionPage<T> {
  KsnOverlayPage({super.key, required super.child})
      : super(
          opaque: false,
          barrierDismissible: true,
          barrierColor: Colors.black54,
          transitionDuration: KsnMotion.surface,
          reverseTransitionDuration: KsnMotion.surface,
          transitionsBuilder: (context, animation, secondary, child) =>
              ksnSurfaceTransition(context, animation, secondary, child, slide: .08),
        );
}

/// Overlay body: bottom sheet or centred dialog card with a dismiss scrim.
class KsnOverlay extends StatelessWidget {
  const KsnOverlay({super.key, required this.child, this.bottom = false, this.maxHeightFactor = .92, this.onDismiss});
  final Widget child;
  final bool bottom;
  final double maxHeightFactor;
  final VoidCallback? onDismiss;

  @override
  Widget build(BuildContext context) {
    final h = MediaQuery.of(context).size.height;
    // A deep link or process restore can land straight on an overlay with no
    // page underneath; ksnPop falls back to the role's home shell instead.
    final dismiss = onDismiss ?? () => ksnPop(context);
    final card = Container(
      constraints: BoxConstraints(maxHeight: h * maxHeightFactor),
      decoration: BoxDecoration(
        color: KsnColors.surface,
        borderRadius: bottom
            ? const BorderRadius.vertical(top: Radius.circular(KsnRadius.xl))
            : BorderRadius.circular(KsnRadius.xl),
        border: Border.all(color: KsnColors.outlineVariant),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: .15), blurRadius: 24, offset: const Offset(0, 10))],
      ),
      child: child,
    );
    return Material(
      type: MaterialType.transparency,
      child: Stack(children: [
        Positioned.fill(child: GestureDetector(behavior: HitTestBehavior.opaque, onTap: dismiss)),
        Align(
          alignment: bottom ? Alignment.bottomCenter : Alignment.center,
          child: Padding(
            padding: bottom ? EdgeInsets.zero : const EdgeInsets.symmetric(horizontal: 20),
            child: card,
          ),
        ),
      ]),
    );
  }
}

/// Six-box OTP entry backed by a hidden text field.
class KsnOtpField extends StatefulWidget {
  const KsnOtpField({super.key, this.onChanged});
  final ValueChanged<String>? onChanged;

  @override
  State<KsnOtpField> createState() => _KsnOtpFieldState();
}

class _KsnOtpFieldState extends State<KsnOtpField> {
  final _c = TextEditingController();
  final _f = FocusNode();

  @override
  void dispose() {
    _c.dispose();
    _f.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: _f.requestFocus,
        child: Stack(children: [
          Opacity(
            opacity: 0,
            child: SizedBox(
              height: 1,
              child: TextField(
                controller: _c,
                focusNode: _f,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(6)],
                onChanged: (v) {
                  setState(() {});
                  widget.onChanged?.call(v);
                },
              ),
            ),
          ),
          AnimatedBuilder(
            animation: Listenable.merge([_c, _f]),
            builder: (context, _) => Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                for (var i = 0; i < 6; i++)
                  Container(
                    width: 46,
                    height: 56,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: KsnColors.surfaceContainer,
                      borderRadius: BorderRadius.circular(KsnRadius.md),
                      border: Border.all(
                        color: _f.hasFocus && _c.text.length == i ? KsnColors.primary : Colors.transparent,
                        width: 2,
                      ),
                    ),
                    child: Text(i < _c.text.length ? _c.text[i] : '', style: KsnText.headlineSm.tabular),
                  ),
              ],
            ),
          ),
        ]),
      );
}
