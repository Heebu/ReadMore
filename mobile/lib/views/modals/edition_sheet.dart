import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:provider/provider.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../../viewmodels/auth_viewmodel.dart';
import '../../viewmodels/news_feed_viewmodel.dart';

/// Broadsheet regional edition selector modal.
class EditionSheet extends StatelessWidget {
  const EditionSheet({super.key});

  static const _editions = [
    {'name': 'United States', 'desc': 'New York, Washington & Silicon Valley'},
    {'name': 'United Kingdom', 'desc': 'London, Whitehall & City Finance'},
    {'name': 'Nigeria', 'desc': 'Lagos, Abuja & West African Tech'},
    {'name': 'Japan', 'desc': 'Tokyo, Osaka & APAC Markets'},
    {'name': 'France', 'desc': 'Paris, Brussels & EU Diplomacy'},
  ];

  static Future<void> show(BuildContext context) {
    return showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (_) => const EditionSheet(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = context.watch<AuthViewModel>().isDarkMode;
    final feed = context.watch<NewsFeedViewModel>();
    final ink = AppColors.ink(isDark);
    final subInk = AppColors.inkSecondary(isDark);

    return Material(
      color: AppColors.paper(isDark),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(6.r)),
        side: BorderSide(color: ink, width: 1.5),
      ),
      child: Padding(
        padding: EdgeInsets.fromLTRB(16.w, 14.h, 16.w, 20.h),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'SELECT REGIONAL EDITION',
                  style: AppTypography.deskLabel(
                    fontSize: 11.5.sp.clamp(11, 14),
                    color: ink,
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: Icon(Icons.close, color: ink),
                ),
              ],
            ),
            Divider(color: AppColors.rule(isDark)),
            ..._editions.map((ed) {
              final name = ed['name']!;
              final selected = feed.selectedEdition == name;
              return ListTile(
                title: Text(
                  name,
                  style: AppTypography.displayHeadline(
                    fontSize: 16.sp.clamp(15, 19),
                    color: ink,
                  ),
                ),
                subtitle: Text(
                  ed['desc']!,
                  style: AppTypography.uiSans(
                    fontSize: 11.5.sp.clamp(10.5, 13),
                    color: subInk,
                  ),
                ),
                trailing: selected
                    ? Icon(Icons.check_circle, color: ink)
                    : Icon(Icons.circle_outlined, color: AppColors.rule(isDark)),
                onTap: () {
                  feed.setEdition(name);
                  Navigator.of(context).pop();
                },
              );
            }),
          ],
        ),
      ),
    );
  }
}
