import 'package:flutter/material.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_typography.dart';
import '../../../../l10n/l10n.dart';
import '../../../../app/theme/app_spacing.dart';

/// Small, crisp product illustrations drawn in Flutter (sample data, not stock imagery):
/// a member's gym pass, the owner's members list and the owner's insights. Used on the landing
/// page and the sign-in brand panel. Hidden from screen readers by [ProductPreviewFrame].

/// Scales a preview as a whole (not by system text size) and hides its sample data from
/// screen readers.
class ProductPreviewFrame extends StatelessWidget {
  final Widget child;
  const ProductPreviewFrame({super.key, required this.child});

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
        child: MediaQuery.withNoTextScaling(child: FittedBox(fit: BoxFit.contain, child: child)),
      );
}

const _previewWidth = 320.0;

TextStyle _t(double size, FontWeight weight, Color color) =>
    AppTypography.body.copyWith(fontSize: size, fontWeight: weight, color: color, height: 1.25);

class _PreviewCard extends StatelessWidget {
  final Widget child;
  final EdgeInsets padding;

  const _PreviewCard({required this.child, this.padding = const EdgeInsets.all(16)});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: _previewWidth,
      padding: padding,
      decoration: BoxDecoration(
        color: AppColors.inkSurface,
        borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
        border: Border.all(color: AppColors.inkBorder),
        boxShadow: const [BoxShadow(color: Color(0x66000000), blurRadius: 40, offset: Offset(0, 24))],
      ),
      child: child,
    );
  }
}

class _Chip extends StatelessWidget {
  final String label;
  final Color color;
  final IconData? icon;

  const _Chip(this.label, this.color, {this.icon});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(color: color.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(AppSpacing.radiusPill)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[Icon(icon, size: 12, color: color), const SizedBox(width: 4)],
          Text(label, style: _t(11, FontWeight.w600, color)),
        ],
      ),
    );
  }
}

class _Initials extends StatelessWidget {
  final String text;
  final Color tint;

  const _Initials(this.text, this.tint);

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 36,
      height: 36,
      alignment: Alignment.center,
      decoration: BoxDecoration(shape: BoxShape.circle, color: tint.withValues(alpha: 0.18)),
      child: Text(text, style: _t(13, FontWeight.w600, tint)),
    );
  }
}

/// Slide 1: a member's gym pass with a check-in confirmation.
class PassPreview extends StatelessWidget {
  const PassPreview({super.key});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: _previewWidth + 20,
      height: 340,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(
            left: 10,
            top: 0,
            child: _PreviewCard(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(context.l10n.gymPass, style: _t(13, FontWeight.w600, AppColors.inkTextSecondary)),
                      const Spacer(),
                      _Chip(context.l10n.commonActive, AppColors.darkSuccess, icon: Icons.check_circle_rounded),
                    ],
                  ),
                  const SizedBox(height: 18),
                  Center(
                    child: Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(AppSpacing.radiusLg)),
                      child: const SizedBox.square(dimension: 132, child: CustomPaint(painter: _QrPainter())),
                    ),
                  ),
                  const SizedBox(height: 18),
                  Text('Priya Sharma', style: _t(18, FontWeight.w700, AppColors.inkText)),
                  const SizedBox(height: 4),
                  Text('Quarterly plan · valid till 14 Jan',
                      style: _t(13, FontWeight.w400, AppColors.inkTextSecondary)),
                ],
              ),
            ),
          ),
          Positioned(
            right: 0,
            bottom: 8,
            child: Container(
              padding: const EdgeInsets.fromLTRB(10, 10, 14, 10),
              decoration: BoxDecoration(
                color: AppColors.inkSurface,
                borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
                border: Border.all(color: AppColors.inkBorder),
                boxShadow: const [BoxShadow(color: Color(0x80000000), blurRadius: 24, offset: Offset(0, 12))],
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(color: AppColors.primary, borderRadius: BorderRadius.circular(AppSpacing.radiusTile)),
                    child: const Icon(Icons.login_rounded, size: 18, color: AppColors.onPrimary),
                  ),
                  const SizedBox(width: 10),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(context.l10n.checkedIn, style: _t(13, FontWeight.w600, AppColors.inkText)),
                      Text('6:02 AM · Main branch', style: _t(11, FontWeight.w400, AppColors.inkTextSecondary)),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _QrPainter extends CustomPainter {
  const _QrPainter();

  @override
  void paint(Canvas canvas, Size size) {
    const n = 21;
    final cell = size.width / n;
    final paint = Paint()..color = AppColors.ink;
    bool finder(int x, int y) {
      bool inBox(int ox, int oy) {
        final dx = x - ox, dy = y - oy;
        if (dx < 0 || dy < 0 || dx > 6 || dy > 6) return false;
        return dx == 0 || dy == 0 || dx == 6 || dy == 6 || (dx >= 2 && dx <= 4 && dy >= 2 && dy <= 4);
      }

      return inBox(0, 0) || inBox(n - 7, 0) || inBox(0, n - 7);
    }

    bool reserved(int x, int y) => (x < 8 && y < 8) || (x >= n - 8 && y < 8) || (x < 8 && y >= n - 8);
    for (var y = 0; y < n; y++) {
      for (var x = 0; x < n; x++) {
        final on = reserved(x, y) ? finder(x, y) : (((x * 73856093) ^ (y * 19349663) ^ (x * y * 83492791)) & 0xff) < 112;
        if (on) canvas.drawRect(Rect.fromLTWH(x * cell, y * cell, cell + 0.4, cell + 0.4), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_QrPainter old) => false;
}

/// Slide 2: the member list with plan and status at a glance.
class MembersPreview extends StatelessWidget {
  const MembersPreview({super.key});

  static const _rows = [
    ('AK', 'Arjun Kumar', 'Monthly · 21 days left', 'Active', AppColors.darkSuccess, Color(0xFF60A5FA)),
    ('NS', 'Neha Singh', 'Quarterly · ends Friday', 'Expiring', Color(0xFFFACC15), Color(0xFFF472B6)),
    ('RV', 'Rahul Verma', 'Annual · ₹1,500 due', 'Payment due', Color(0xFFFF8A4C), Color(0xFFA78BFA)),
    ('SM', 'Sana Mirza', 'Monthly · 9 days left', 'Active', AppColors.darkSuccess, Color(0xFF2DD4BF)),
  ];

  @override
  Widget build(BuildContext context) {
    return _PreviewCard(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Text(context.l10n.commonMembers, style: _t(17, FontWeight.w700, AppColors.inkText)),
              const SizedBox(width: 8),
              Text('642', style: _t(13, FontWeight.w500, AppColors.inkTextSecondary)),
              const Spacer(),
              Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(color: AppColors.primary, borderRadius: BorderRadius.circular(AppSpacing.radiusTile)),
                child: const Icon(Icons.add_rounded, size: 18, color: AppColors.onPrimary),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            height: 38,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              color: AppColors.ink,
              borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
              border: Border.all(color: AppColors.inkBorder),
            ),
            child: Row(
              children: [
                const Icon(Icons.search_rounded, size: 16, color: AppColors.inkTextSecondary),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(context.l10n.searchNameOrPhone,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: _t(12, FontWeight.w400, AppColors.inkTextSecondary)),
                ),
              ],
            ),
          ),
          const SizedBox(height: 4),
          for (final (initials, name, plan, status, statusColor, tint) in _rows)
            Container(
              padding: const EdgeInsets.symmetric(vertical: 11),
              decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: AppColors.inkBorder))),
              child: Row(
                children: [
                  _Initials(initials, tint),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(name, style: _t(14, FontWeight.w600, AppColors.inkText)),
                        const SizedBox(height: 2),
                        Text(plan, style: _t(12, FontWeight.w400, AppColors.inkTextSecondary)),
                      ],
                    ),
                  ),
                  _Chip(status, statusColor),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// Slide 3: the owner dashboard with key numbers and a week of check-ins.
class InsightsPreview extends StatelessWidget {
  const InsightsPreview({super.key});

  static const _week = [0.46, 0.62, 0.55, 0.78, 0.7, 0.92, 0.38];
  static const _days = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];

  Widget _metric(String label, String value, String delta, {bool up = true}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: _t(12, FontWeight.w500, AppColors.inkTextSecondary)),
        const SizedBox(height: 6),
        Text(
          value,
          style: _t(22, FontWeight.w700, AppColors.inkText)
              .copyWith(fontFeatures: const [FontFeature.tabularFigures()], letterSpacing: -0.4),
        ),
        const SizedBox(height: 4),
        Row(
          children: [
            Icon(up ? Icons.arrow_upward_rounded : Icons.arrow_downward_rounded,
                size: 12, color: up ? AppColors.darkSuccess : const Color(0xFFFACC15)),
            const SizedBox(width: 2),
            Flexible(
              child: Text(
                delta,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: _t(11, FontWeight.w500, up ? AppColors.darkSuccess : const Color(0xFFFACC15)),
              ),
            ),
          ],
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return _PreviewCard(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Text(context.l10n.dashboard, style: _t(17, FontWeight.w700, AppColors.inkText)),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                    border: Border.all(color: AppColors.inkBorder), borderRadius: BorderRadius.circular(AppSpacing.radiusPill)),
                child: Text(context.l10n.commonThisWeek, style: _t(11, FontWeight.w500, AppColors.inkTextSecondary)),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              Expanded(child: _metric(context.l10n.checkIns, '1,284', '12% vs last week')),
              Container(width: 1, height: 64, color: AppColors.inkBorder),
              const SizedBox(width: 16),
              Expanded(child: _metric(context.l10n.revenue, '₹84,200', '8% vs last week')),
            ],
          ),
          const SizedBox(height: 16),
          const Divider(color: AppColors.inkBorder, height: 1),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(child: _metric(context.l10n.activeMembers, '642', '18 joined')),
              Container(width: 1, height: 64, color: AppColors.inkBorder),
              const SizedBox(width: 16),
              Expanded(child: _metric(context.l10n.renewalsDue, '23', 'next 7 days', up: false)),
            ],
          ),
          const SizedBox(height: 20),
          Text(context.l10n.dailyCheckins, style: _t(12, FontWeight.w500, AppColors.inkTextSecondary)),
          const SizedBox(height: 10),
          SizedBox(
            height: 92,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (var i = 0; i < _week.length; i++) ...[
                  if (i > 0) const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        Container(
                          height: 70 * _week[i],
                          decoration: BoxDecoration(
                            color: i == 5 ? AppColors.primaryBright : AppColors.primary.withValues(alpha: 0.38),
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(_days[i], style: _t(11, FontWeight.w500, AppColors.inkTextSecondary)),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
