import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../../core/theme/wolt_colors.dart';

class ProfileHeaderBlock extends StatelessWidget {
  final String displayName;
  final String displayPhone;

  const ProfileHeaderBlock({
    super.key,
    required this.displayName,
    required this.displayPhone,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          displayName.toUpperCase(),
          style: const TextStyle(
            fontSize: 26,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.3,
            color: WoltColors.textMain,
          ),
        ),
        if (displayPhone.isNotEmpty) ...[
          const SizedBox(height: 6),
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(
                  color: WoltColors.primary,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: const Text(
                  'DF ID',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                displayPhone,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: WoltColors.textSecondary,
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }
}

class ProfileFeatureCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final VoidCallback onTap;

  const ProfileFeatureCard({
    super.key,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: WoltColors.surface,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: () {
          HapticFeedback.selectionClick();
          onTap();
        },
        borderRadius: BorderRadius.circular(18),
        child: Container(
          height: 108,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: WoltColors.border),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                        height: 1.2,
                        color: WoltColors.textMain,
                      ),
                    ),
                    Text(
                      subtitle,
                      style: const TextStyle(
                        fontSize: 12,
                        color: WoltColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: WoltColors.primaryLight,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, size: 22, color: WoltColors.primary),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class ProfilePillButton extends StatelessWidget {
  final IconData? icon;
  final String label;
  final VoidCallback onTap;
  final bool isDanger;

  const ProfilePillButton({
    super.key,
    this.icon,
    required this.label,
    required this.onTap,
    this.isDanger = false,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: WoltColors.surface,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        onTap: () {
          HapticFeedback.selectionClick();
          onTap();
        },
        borderRadius: BorderRadius.circular(20),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: isDanger
                  ? WoltColors.statusOffText.withValues(alpha: 0.35)
                  : WoltColors.border,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon(
                  icon,
                  size: 16,
                  color:
                      isDanger ? WoltColors.statusOffText : WoltColors.textMain,
                ),
                const SizedBox(width: 6),
              ],
              Text(
                label,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color:
                      isDanger ? WoltColors.statusOffText : WoltColors.textMain,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class ProfileSectionTitle extends StatelessWidget {
  final String title;
  final Widget? trailing;

  const ProfileSectionTitle({
    super.key,
    required this.title,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Text(
          title,
          style: const TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.3,
            color: WoltColors.textMain,
          ),
        ),
        if (trailing != null) trailing!,
      ],
    );
  }
}

class ProfileLegalFooter extends StatelessWidget {
  const ProfileLegalFooter({super.key});

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.only(top: 8),
      child: Text(
        'Зона, время, товары и предложения доставки ограничены.\n'
        'Сервис экспресс-доставки Северокат • г. Мирный, Республика Саха (Якутия).\n'
        'Оставаясь в приложении, вы соглашаетесь с правилами сервиса и политикой конфиденциальности.',
        style: TextStyle(
          fontSize: 11,
          height: 1.45,
          color: WoltColors.textSecondary,
        ),
      ),
    );
  }
}
