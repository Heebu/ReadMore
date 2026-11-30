import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:provider/provider.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../../viewmodels/auth_viewmodel.dart';
import 'auth_sheet.dart';

/// ReadMore Pro & Ad-Free Broadsheet Subscription upgrade modal.
class SubscriptionSheet extends StatefulWidget {
  const SubscriptionSheet({super.key});

  static Future<void> show(BuildContext context) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const SubscriptionSheet(),
    );
  }

  @override
  State<SubscriptionSheet> createState() => _SubscriptionSheetState();
}

class _SubscriptionSheetState extends State<SubscriptionSheet> {
  String _plan = 'annual';
  String _payment = 'Google Pay';

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthViewModel>();
    final isDark = auth.isDarkMode;
    final ink = AppColors.ink(isDark);
    final subInk = AppColors.inkSecondary(isDark);

    return Container(
      decoration: BoxDecoration(
        color: AppColors.paper(isDark),
        border: Border(top: BorderSide(color: ink, width: 2)),
        borderRadius: BorderRadius.vertical(top: Radius.circular(6.r)),
      ),
      padding: EdgeInsets.fromLTRB(16.w, 14.h, 16.w, 22.h),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'READMORE PRO ✦ SUBSCRIPTION',
                  style: AppTypography.deskLabel(
                    fontSize: 12.sp.clamp(11, 14),
                    color: ink,
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: Icon(Icons.close, color: ink),
                ),
              ],
            ),
            Text(
              'Unlock Ad-Free Broadsheet editions, unlimited full-coverage dossiers, and Priority Dispatch audio narration.',
              style: AppTypography.editorialBody(
                fontSize: 14.sp.clamp(13, 16),
                color: subInk,
              ),
            ),
            SizedBox(height: 14.h),
            Row(
              children: [
                Expanded(
                  child: _PlanCard(
                    title: 'Annual Folio',
                    price: '\$49/yr',
                    subtitle: 'Save 18%',
                    selected: _plan == 'annual',
                    isDark: isDark,
                    onTap: () => setState(() => _plan = 'annual'),
                  ),
                ),
                SizedBox(width: 10.w),
                Expanded(
                  child: _PlanCard(
                    title: 'Monthly Press',
                    price: '\$4.99/mo',
                    subtitle: 'Cancel anytime',
                    selected: _plan == 'monthly',
                    isDark: isDark,
                    onTap: () => setState(() => _plan = 'monthly'),
                  ),
                ),
              ],
            ),
            SizedBox(height: 12.h),
            Wrap(
              spacing: 8.w,
              children: ['Google Pay', 'Apple Pay', 'Credit Card'].map((m) {
                final sel = _payment == m;
                return ChoiceChip(
                  selected: sel,
                  selectedColor: ink,
                  label: Text(
                    m,
                    style: AppTypography.deskLabel(
                      fontSize: 10.sp.clamp(9, 12),
                      color: sel
                          ? (isDark ? AppColors.inkBlack : AppColors.paperWhite)
                          : ink,
                    ),
                  ),
                  onSelected: (_) => setState(() => _payment = m),
                );
              }).toList(),
            ),
            SizedBox(height: 16.h),
            if (!auth.isAuthenticated)
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: ink,
                  foregroundColor:
                      isDark ? AppColors.inkBlack : AppColors.paperWhite,
                  padding: EdgeInsets.symmetric(vertical: 13.h),
                ),
                onPressed: () {
                  Navigator.of(context).pop();
                  AuthSheet.show(context);
                },
                child: Text(
                  'SIGN IN TO UPGRADE TO PRO',
                  style: AppTypography.deskLabel(
                    fontSize: 11.sp.clamp(10, 13),
                    color: isDark ? AppColors.inkBlack : AppColors.paperWhite,
                  ),
                ),
              )
            else if (auth.isPro) ...[
              SwitchListTile(
                title: Text(
                  'Ad-Free Reading Experience',
                  style: AppTypography.uiSans(
                    fontSize: 13.sp.clamp(12, 15),
                    color: ink,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                value: auth.isAdFree,
                onChanged: (_) => auth.toggleAdFree(),
              ),
              OutlinedButton(
                onPressed: () async {
                  await auth.cancelSubscription();
                  if (context.mounted) Navigator.of(context).pop();
                },
                child: Text(
                  'CANCEL PRO MEMBERSHIP',
                  style: AppTypography.deskLabel(
                    fontSize: 10.5.sp.clamp(10, 12.5),
                    color: subInk,
                  ),
                ),
              ),
            ] else
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: ink,
                  foregroundColor:
                      isDark ? AppColors.inkBlack : AppColors.paperWhite,
                  padding: EdgeInsets.symmetric(vertical: 13.h),
                ),
                onPressed: auth.isLoading
                    ? null
                    : () async {
                        await auth.upgradeToPro(
                          plan: _plan,
                          paymentMethod: _payment,
                        );
                        if (context.mounted) Navigator.of(context).pop();
                      },
                child: Text(
                  auth.isLoading
                      ? 'PROCESSING...'
                      : 'ACTIVATE READMORE PRO ($_payment)',
                  style: AppTypography.deskLabel(
                    fontSize: 11.sp.clamp(10, 13),
                    color: isDark ? AppColors.inkBlack : AppColors.paperWhite,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _PlanCard extends StatelessWidget {
  final String title;
  final String price;
  final String subtitle;
  final bool selected;
  final bool isDark;
  final VoidCallback onTap;

  const _PlanCard({
    required this.title,
    required this.price,
    required this.subtitle,
    required this.selected,
    required this.isDark,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final ink = AppColors.ink(isDark);
    return InkWell(
      onTap: onTap,
      child: Container(
        padding: EdgeInsets.all(12.w),
        decoration: BoxDecoration(
          color: AppColors.paperSecondary(isDark),
          border: Border.all(
            color: selected ? ink : AppColors.rule(isDark),
            width: selected ? 2 : 1,
          ),
          borderRadius: BorderRadius.circular(2.r),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title.toUpperCase(),
              style: AppTypography.deskLabel(
                fontSize: 10.sp.clamp(9, 12),
                color: ink,
              ),
            ),
            SizedBox(height: 4.h),
            Text(
              price,
              style: AppTypography.displayHeadline(
                fontSize: 19.sp.clamp(17, 22),
                color: ink,
              ),
            ),
            Text(
              subtitle,
              style: AppTypography.uiSans(
                fontSize: 11.sp.clamp(10, 13),
                color: AppColors.textMuted,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
