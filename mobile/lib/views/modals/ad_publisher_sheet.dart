import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:news_models/news_models.dart';
import 'package:provider/provider.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../../viewmodels/ads_viewmodel.dart';
import '../../viewmodels/auth_viewmodel.dart';
import 'auth_sheet.dart';

/// Manual SponsoredAd Publisher modal synced with backend `POST /api/ads`.
class AdPublisherSheet extends StatefulWidget {
  const AdPublisherSheet({super.key});

  static Future<void> show(BuildContext context) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const AdPublisherSheet(),
    );
  }

  @override
  State<AdPublisherSheet> createState() => _AdPublisherSheetState();
}

class _AdPublisherSheetState extends State<AdPublisherSheet> {
  final _titleController = TextEditingController();
  final _descController = TextEditingController();
  final _sponsorController = TextEditingController();
  final _urlController = TextEditingController(text: 'https://');
  final _ctaController = TextEditingController(text: 'Learn More');
  AdPlacement _placement = AdPlacement.inFeedNative;
  final String _category = 'all';
  String? _statusMessage;
  bool _statusIsError = false;

  @override
  void dispose() {
    _titleController.dispose();
    _descController.dispose();
    _sponsorController.dispose();
    _urlController.dispose();
    _ctaController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthViewModel>();
    final isDark = auth.isDarkMode;
    final adsVm = context.watch<AdsViewModel>();
    final ink = AppColors.ink(isDark);
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;

    return Container(
      decoration: BoxDecoration(
        color: AppColors.paper(isDark),
        border: Border(top: BorderSide(color: ink, width: 2)),
        borderRadius: BorderRadius.vertical(top: Radius.circular(6.r)),
      ),
      padding: EdgeInsets.fromLTRB(16.w, 14.h, 16.w, 20.h + bottomInset),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'PUBLISH MANUAL SPONSORED DISPATCH',
                  style: AppTypography.deskLabel(
                    fontSize: 11.5.sp.clamp(10.5, 13.5),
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
            SizedBox(height: 8.h),
            TextField(
              controller: _sponsorController,
              decoration: const InputDecoration(labelText: 'Sponsor / Brand'),
            ),
            SizedBox(height: 8.h),
            TextField(
              controller: _titleController,
              decoration: const InputDecoration(labelText: 'Campaign Headline'),
            ),
            SizedBox(height: 8.h),
            TextField(
              controller: _descController,
              maxLines: 2,
              decoration: const InputDecoration(labelText: 'Campaign Copy'),
            ),
            SizedBox(height: 8.h),
            TextField(
              controller: _urlController,
              decoration: const InputDecoration(labelText: 'Destination URL'),
            ),
            SizedBox(height: 10.h),
            Wrap(
              spacing: 8.w,
              children: AdPlacement.values.map((p) {
                final sel = _placement == p;
                return ChoiceChip(
                  selected: sel,
                  selectedColor: ink,
                  label: Text(
                    p.name,
                    style: AppTypography.deskLabel(
                      fontSize: 9.5.sp.clamp(9, 11.5),
                      color: sel
                          ? (isDark ? AppColors.inkBlack : AppColors.paperWhite)
                          : ink,
                    ),
                  ),
                  onSelected: (_) => setState(() => _placement = p),
                );
              }).toList(),
            ),
            SizedBox(height: 12.h),
            if (_statusMessage != null) ...[
              Text(
                _statusMessage!,
                style: AppTypography.uiSans(
                  fontSize: 12.sp.clamp(11, 14),
                  color: _statusIsError ? const Color(0xFFB3261E) : ink,
                ),
              ),
              SizedBox(height: 10.h),
            ],
            if (!auth.isAuthenticated) ...[
              Text(
                'Sign in to submit a sponsored campaign.',
                style: AppTypography.uiSans(
                  fontSize: 12.sp.clamp(11, 14),
                  color: AppColors.inkSecondary(isDark),
                ),
              ),
              SizedBox(height: 8.h),
            ],
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: ink,
                foregroundColor:
                    isDark ? AppColors.inkBlack : AppColors.paperWhite,
                padding: EdgeInsets.symmetric(vertical: 13.h),
              ),
              onPressed: adsVm.isPublishing
                  ? null
                  : () async {
                      if (!auth.isAuthenticated) {
                        await AuthSheet.show(context);
                        return;
                      }
                      final newAd = SponsoredAd(
                        id: 'ad-mob-${DateTime.now().millisecondsSinceEpoch}',
                        title: _titleController.text.trim().isNotEmpty
                            ? _titleController.text.trim()
                            : 'Broadsheet Partner Showcase',
                        description: _descController.text.trim().isNotEmpty
                            ? _descController.text.trim()
                            : 'Reach engaged ReadMore subscribers across desktop and mobile.',
                        sponsorName: _sponsorController.text.trim().isNotEmpty
                            ? _sponsorController.text.trim()
                            : 'Partner Desk',
                        targetUrl: _urlController.text.trim().isNotEmpty
                            ? _urlController.text.trim()
                            : '',
                        callToAction: _ctaController.text.trim(),
                        placement: _placement,
                        format: AdFormat.sponsoredStory,
                        targetCategory: _category,
                        createdAt: DateTime.now(),
                      );
                      final result = await adsVm.publishCampaign(newAd);
                      if (!context.mounted) return;
                      if (result.needsSignIn) {
                        await AuthSheet.show(context);
                        return;
                      }
                      if (!result.ok) {
                        setState(() {
                          _statusIsError = true;
                          _statusMessage = result.userMessage;
                        });
                        return;
                      }
                      final pending = result.value == 'pending_review';
                      final messenger = ScaffoldMessenger.maybeOf(context);
                      Navigator.of(context).pop();
                      messenger?.showSnackBar(
                        SnackBar(
                          content: Text(
                            pending
                                ? 'Submitted for review — it will go live once approved.'
                                : 'Campaign published.',
                          ),
                        ),
                      );
                    },
              child: Text(
                adsVm.isPublishing
                    ? 'SUBMITTING...'
                    : (auth.isAuthenticated
                        ? 'SUBMIT CAMPAIGN'
                        : 'SIGN IN TO SUBMIT'),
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
