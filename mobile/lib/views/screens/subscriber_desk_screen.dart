import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:provider/provider.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../../core/utils/responsive_helper.dart';
import '../../viewmodels/auth_viewmodel.dart';
import '../../viewmodels/news_feed_viewmodel.dart';

/// Guest Reader Desk & Authenticated Subscriber Desk with editable preferences,
/// passphrase updates, ReadMore Pro, Ad-Free controls, and Manual Ad Publisher entry.
class SubscriberDeskScreen extends StatefulWidget {
  final VoidCallback onOpenAuth;
  final VoidCallback onOpenSubscription;
  final VoidCallback onOpenAdPublisher;
  final VoidCallback onOpenInterests;
  final VoidCallback onOpenNotifications;

  const SubscriberDeskScreen({
    required this.onOpenAuth,
    required this.onOpenSubscription,
    required this.onOpenAdPublisher,
    required this.onOpenInterests,
    required this.onOpenNotifications,
    super.key,
  });

  @override
  State<SubscriberDeskScreen> createState() => _SubscriberDeskScreenState();
}

class _SubscriberDeskScreenState extends State<SubscriberDeskScreen> {
  final _nameController = TextEditingController();
  final _currentPassController = TextEditingController();
  final _newPassController = TextEditingController();
  String? _seededUserId;

  @override
  void dispose() {
    _nameController.dispose();
    _currentPassController.dispose();
    _newPassController.dispose();
    super.dispose();
  }

  void _syncNameFromAuth(AuthViewModel auth) {
    if (_seededUserId != auth.currentUser.id) {
      _seededUserId = auth.currentUser.id;
      _nameController.text = auth.currentUser.displayName;
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthViewModel>();
    final feed = context.watch<NewsFeedViewModel>();
    final isDark = auth.isDarkMode;
    final ink = AppColors.ink(isDark);
    final subInk = AppColors.inkSecondary(isDark);
    _syncNameFromAuth(auth);

    return ListView(
      padding: EdgeInsets.fromLTRB(
        ResponsiveHelper.pagePadding(context),
        12.h,
        ResponsiveHelper.pagePadding(context),
        84.h,
      ),
      children: [
        if (!auth.isAuthenticated) ...[
          Container(
            padding: EdgeInsets.all(16.w),
            decoration: BoxDecoration(
              color: AppColors.paper(isDark),
              border: Border.all(color: ink, width: 1.2),
              borderRadius: BorderRadius.circular(2.r),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '✦ GUEST READER DESK',
                  style: AppTypography.deskLabel(
                    fontSize: 10.sp.clamp(9, 12),
                    color: ink,
                  ),
                ),
                SizedBox(height: 6.h),
                Text(
                  'Browsing as Guest Reader',
                  style: AppTypography.displayHeadline(
                    fontSize: 20.sp.clamp(18, 24),
                    color: ink,
                  ),
                ),
                SizedBox(height: 6.h),
                Text(
                  'Sign in or register to unlock synced reading streaks, cross-device archives, ad-free membership, and campaign publishing.',
                  style: AppTypography.editorialBody(
                    fontSize: 14.sp.clamp(13, 16),
                    color: subInk,
                  ),
                ),
                SizedBox(height: 14.h),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: ink,
                    foregroundColor:
                        isDark ? AppColors.inkBlack : AppColors.paperWhite,
                    padding: EdgeInsets.symmetric(vertical: 12.h),
                  ),
                  onPressed: widget.onOpenAuth,
                  child: Text(
                    'SIGN IN OR REGISTER ACCOUNT',
                    style: AppTypography.deskLabel(
                      fontSize: 11.sp.clamp(10, 13),
                      color: isDark ? AppColors.inkBlack : AppColors.paperWhite,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ] else ...[
          // Authenticated Subscriber Identity & Stats
          Container(
            padding: EdgeInsets.all(16.w),
            decoration: BoxDecoration(
              color: AppColors.paper(isDark),
              border: Border.all(color: ink, width: 1.2),
              borderRadius: BorderRadius.circular(2.r),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    CircleAvatar(
                      backgroundColor: ink,
                      child: Text(
                        auth.firstNameInitial,
                        style: AppTypography.deskLabel(
                          fontSize: 14,
                          color: isDark
                              ? AppColors.inkBlack
                              : AppColors.paperWhite,
                        ),
                      ),
                    ),
                    SizedBox(width: 12.w),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            auth.currentUser.displayName,
                            style: AppTypography.displayHeadline(
                              fontSize: 18.sp.clamp(16, 22),
                              color: ink,
                            ),
                          ),
                          Text(
                            '${auth.currentUser.email} • ${auth.isPro ? 'READMORE PRO ✦' : 'STANDARD EDITION'}',
                            style: AppTypography.uiSans(
                              fontSize: 11.sp.clamp(10, 13),
                              color: subInk,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                SizedBox(height: 12.h),
                Divider(color: AppColors.rule(isDark)),
                SizedBox(height: 8.h),
                Row(
                  children: [
                    _StatBox(
                      label: 'STREAK',
                      value:
                          '${auth.currentUser.readingStreakDays} ${auth.currentUser.readingStreakDays == 1 ? 'Day' : 'Days'}',
                      isDark: isDark,
                    ),
                    SizedBox(width: 8.w),
                    _StatBox(
                      label: 'READS',
                      value: '${auth.currentUser.articlesReadCount}',
                      isDark: isDark,
                    ),
                    SizedBox(width: 8.w),
                    _StatBox(
                      label: 'ARCHIVED',
                      value: '${auth.bookmarkedIds.length}',
                      isDark: isDark,
                    ),
                  ],
                ),
                SizedBox(height: 14.h),
                TextField(
                  controller: _nameController,
                  decoration: const InputDecoration(labelText: 'Display Name'),
                ),
                SizedBox(height: 10.h),
                DropdownButtonFormField<String>(
                  initialValue: NewsFeedViewModel.availableCities
                          .contains(feed.selectedCity)
                      ? feed.selectedCity
                      : 'New York',
                  decoration:
                      const InputDecoration(labelText: 'Home Bureau City'),
                  items: NewsFeedViewModel.availableCities
                      .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                      .toList(),
                  onChanged: (city) {
                    if (city != null) {
                      feed.setCity(city);
                    }
                  },
                ),
                SizedBox(height: 10.h),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: ink,
                    foregroundColor:
                        isDark ? AppColors.inkBlack : AppColors.paperWhite,
                  ),
                  onPressed: () async {
                    await auth.updateProfile(
                      displayName: _nameController.text,
                      locationCity: feed.selectedCity,
                      locationCountry: feed.selectedEdition,
                    );
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Profile & preferences saved.'),
                        ),
                      );
                    }
                  },
                  child: Text(
                    'SAVE SUBSCRIBER PROFILE',
                    style: AppTypography.deskLabel(
                      fontSize: 10.5.sp.clamp(9.5, 12.5),
                      color:
                          isDark ? AppColors.inkBlack : AppColors.paperWhite,
                    ),
                  ),
                ),
              ],
            ),
          ),
          SizedBox(height: 12.h),

          // Passphrase Rotation
          Container(
            padding: EdgeInsets.all(14.w),
            decoration: BoxDecoration(
              color: AppColors.paper(isDark),
              border: Border.all(color: AppColors.rule(isDark)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'SECURITY & PASSPHRASE',
                  style: AppTypography.deskLabel(
                    fontSize: 10.5.sp.clamp(9.5, 12.5),
                    color: ink,
                  ),
                ),
                SizedBox(height: 8.h),
                TextField(
                  controller: _currentPassController,
                  obscureText: true,
                  decoration:
                      const InputDecoration(labelText: 'Current Passphrase'),
                ),
                SizedBox(height: 8.h),
                TextField(
                  controller: _newPassController,
                  obscureText: true,
                  decoration:
                      const InputDecoration(labelText: 'New Passphrase'),
                ),
                SizedBox(height: 10.h),
                OutlinedButton(
                  onPressed: () async {
                    final ok = await auth.changePassword(
                      currentPassword: _currentPassController.text,
                      newPassword: _newPassController.text,
                    );
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            ok
                                ? 'Passphrase updated.'
                                : (auth.errorMessage ??
                                    'Could not update passphrase.'),
                          ),
                        ),
                      );
                    }
                  },
                  child: Text(
                    'UPDATE PASSPHRASE',
                    style: AppTypography.deskLabel(
                      fontSize: 10.5.sp.clamp(9.5, 12.5),
                      color: ink,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
        SizedBox(height: 12.h),

        // Reading, Membership, Alerts & Ad Controls
        Material(
          color: AppColors.paper(isDark),
          shape: RoundedRectangleBorder(
            side: BorderSide(color: AppColors.rule(isDark)),
          ),
          child: Column(
            children: [
              ListTile(
                leading: Icon(Icons.tune, color: ink),
                title: Text('Topic Intelligence Interests',
                    style: AppTypography.uiSans(fontSize: 13.5, color: ink)),
                trailing: Icon(Icons.chevron_right, color: subInk),
                onTap: widget.onOpenInterests,
              ),
              Divider(color: AppColors.rule(isDark)),
              ListTile(
                leading: Icon(Icons.workspace_premium_outlined, color: ink),
                title: Text(
                  auth.isPro
                      ? 'ReadMore Pro Membership (Active ✦)'
                      : 'Upgrade to ReadMore Pro (Ad-Free)',
                  style: AppTypography.uiSans(fontSize: 13.5, color: ink),
                ),
                trailing: Icon(Icons.chevron_right, color: subInk),
                onTap: widget.onOpenSubscription,
              ),
              Divider(color: AppColors.rule(isDark)),
              ListTile(
                leading: Icon(Icons.notifications_active_outlined, color: ink),
                title: Text('Dispatch Bulletins & Push Alerts',
                    style: AppTypography.uiSans(fontSize: 13.5, color: ink)),
                trailing: Icon(Icons.chevron_right, color: subInk),
                onTap: widget.onOpenNotifications,
              ),
              if (auth.isAuthenticated) ...[
                Divider(color: AppColors.rule(isDark)),
                ListTile(
                  leading: Icon(Icons.campaign_outlined, color: ink),
                  title: Text('Publish Manual Sponsored Dispatch',
                      style: AppTypography.uiSans(fontSize: 13.5, color: ink)),
                  trailing: Icon(Icons.chevron_right, color: subInk),
                  onTap: widget.onOpenAdPublisher,
                ),
                Divider(color: AppColors.rule(isDark)),
                SwitchListTile(
                  title: Text('Autoplay Spoken Dispatch',
                      style: AppTypography.uiSans(fontSize: 13.5, color: ink)),
                  value: auth.currentUser.preferences.audioAutoplay,
                  onChanged: (val) => auth.updateProfile(audioAutoplay: val),
                ),
              ],
            ],
          ),
        ),
        if (auth.isAuthenticated) ...[
          SizedBox(height: 14.h),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              foregroundColor: ink,
              side: BorderSide(color: ink),
              padding: EdgeInsets.symmetric(vertical: 12.h),
            ),
            onPressed: auth.signOut,
            icon: const Icon(Icons.logout, size: 18),
            label: Text(
              'SIGN OUT OF SUBSCRIBER DESK',
              style: AppTypography.deskLabel(
                fontSize: 11.sp.clamp(10, 13),
                color: ink,
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _StatBox extends StatelessWidget {
  final String label;
  final String value;
  final bool isDark;

  const _StatBox({
    required this.label,
    required this.value,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    final ink = AppColors.ink(isDark);
    return Expanded(
      child: Container(
        padding: EdgeInsets.symmetric(vertical: 10.h, horizontal: 8.w),
        decoration: BoxDecoration(
          color: AppColors.paperSecondary(isDark),
          border: Border.all(color: AppColors.rule(isDark)),
        ),
        child: Column(
          children: [
            Text(
              value,
              style: AppTypography.displayHeadline(
                fontSize: 17.sp.clamp(15, 20),
                color: ink,
              ),
            ),
            Text(
              label,
              style: AppTypography.deskLabel(
                fontSize: 8.5.sp.clamp(8, 10.5),
                color: AppColors.textMuted,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
