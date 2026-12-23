import 'package:flutter/material.dart';

import '../auth/auth_policy.dart';
import '../theme/app_theme.dart';

class KsnPasswordRequirements extends StatelessWidget {
  const KsnPasswordRequirements({
    super.key,
    required this.password,
    this.email = '',
    this.name = '',
    this.showStrength = true,
  });

  final String password;
  final String email;
  final String name;
  final bool showStrength;

  @override
  Widget build(BuildContext context) {
    final checks = passwordChecks(password, email: email, name: name);
    final strength = passwordStrength(password, email: email, name: name);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (showStrength) ...[
          Row(
            children: [
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(KsnRadius.full),
                  child: SizedBox(
                    height: 6,
                    child: Row(
                      children: List.generate(4, (i) {
                        final active = i < strength.score;
                        final color = strength.score <= 1
                            ? KsnColors.secondary
                            : strength.score == 2
                            ? KsnColors.warmSand
                            : strength.score == 3
                            ? KsnColors.primary.withValues(alpha: .7)
                            : KsnColors.primary;
                        return Expanded(
                          child: Container(
                            margin: EdgeInsets.only(right: i == 3 ? 0 : 4),
                            color: active ? color : KsnColors.surfaceContainer,
                          ),
                        );
                      }),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Text(strength.label, style: KsnText.labelSm.variant),
            ],
          ),
          const SizedBox(height: 10),
        ],
        for (final check in checks)
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  check.met ? Icons.check_circle : Icons.radio_button_unchecked,
                  size: 16,
                  color: check.met
                      ? KsnColors.primary
                      : KsnColors.onSurfaceVariant,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    check.label,
                    style: KsnText.labelSm.colored(
                      check.met
                          ? KsnColors.onSurface
                          : KsnColors.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
