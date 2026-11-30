import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:provider/provider.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../../viewmodels/auth_viewmodel.dart';

/// Broadsheet Authentication modal sheet supporting Sign In, Create Account,
/// Google Sign-In, and 6-digit Passphrase Recovery while preserving inputs on errors.
class AuthSheet extends StatefulWidget {
  final String initialTab;
  final String? initialResetCode;

  const AuthSheet({
    this.initialTab = 'signin',
    this.initialResetCode,
    super.key,
  });

  static Future<void> show(
    BuildContext context, {
    String initialTab = 'signin',
    String? initialResetCode,
  }) {
    context.read<AuthViewModel>().clearFeedback();
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => AuthSheet(
        initialTab: initialTab,
        initialResetCode: initialResetCode,
      ),
    );
  }

  @override
  State<AuthSheet> createState() => _AuthSheetState();
}

class _AuthSheetState extends State<AuthSheet> {
  late String _tab;
  bool _resetCodeSent = false;

  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _codeController = TextEditingController();
  final _newPassController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _tab = widget.initialTab;
    if (widget.initialResetCode != null &&
        widget.initialResetCode!.isNotEmpty) {
      _tab = 'forgot';
      _resetCodeSent = true;
      _codeController.text = widget.initialResetCode!;
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _codeController.dispose();
    _newPassController.dispose();
    super.dispose();
  }

  void _switchTab(String tab) {
    context.read<AuthViewModel>().clearFeedback();
    setState(() {
      _tab = tab;
      if (tab != 'forgot') {
        _resetCodeSent = false;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthViewModel>();
    final isDark = auth.isDarkMode;
    final ink = AppColors.ink(isDark);
    final subInk = AppColors.inkSecondary(isDark);
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;

    return Container(
      decoration: BoxDecoration(
        color: AppColors.paper(isDark),
        border: Border(top: BorderSide(color: ink, width: 2)),
        borderRadius: BorderRadius.vertical(top: Radius.circular(6.r)),
      ),
      padding: EdgeInsets.fromLTRB(18.w, 16.h, 18.w, 20.h + bottomInset),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  _tab == 'forgot'
                      ? 'RECOVER SUBSCRIBER ACCESS'
                      : _tab == 'signup'
                          ? 'SUBSCRIBER REGISTRATION'
                          : 'SIGN IN TO READMORE',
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
            Divider(color: AppColors.rule(isDark)),
            SizedBox(height: 10.h),
            if (auth.errorMessage != null) ...[
              Container(
                padding: EdgeInsets.all(10.w),
                decoration: BoxDecoration(
                  color: AppColors.ribbonBg(isDark),
                  border: Border.all(color: ink),
                ),
                child: Text(
                  '⚠ ${auth.errorMessage}',
                  style: AppTypography.uiSans(
                    fontSize: 12.sp.clamp(11, 14),
                    color: ink,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              SizedBox(height: 10.h),
            ],
            if (auth.successMessage != null) ...[
              Container(
                padding: EdgeInsets.all(10.w),
                decoration: BoxDecoration(
                  color: AppColors.ribbonBg(isDark),
                  border: Border.all(color: AppColors.rule(isDark)),
                ),
                child: Text(
                  '✓ ${auth.successMessage}',
                  style: AppTypography.uiSans(
                    fontSize: 12.sp.clamp(11, 14),
                    color: ink,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              SizedBox(height: 10.h),
            ],
            if (_tab != 'forgot') ...[
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: ink,
                  side: BorderSide(color: AppColors.rule(isDark)),
                  padding: EdgeInsets.symmetric(vertical: 11.h),
                ),
                onPressed: auth.isLoading
                    ? null
                    : () async {
                        final ok = await auth.signInWithGoogle();
                        if (ok && context.mounted) Navigator.of(context).pop();
                      },
                icon: const Icon(Icons.g_mobiledata, size: 22),
                label: Text(
                  'Continue with Google',
                  style: AppTypography.deskLabel(
                    fontSize: 11.sp.clamp(10, 13),
                    color: ink,
                  ),
                ),
              ),
              SizedBox(height: 12.h),
              Row(
                children: [
                  Expanded(
                    child: _TabPill(
                      label: 'Sign In',
                      selected: _tab == 'signin',
                      isDark: isDark,
                      onTap: () => _switchTab('signin'),
                    ),
                  ),
                  SizedBox(width: 8.w),
                  Expanded(
                    child: _TabPill(
                      label: 'Create Account',
                      selected: _tab == 'signup',
                      isDark: isDark,
                      onTap: () => _switchTab('signup'),
                    ),
                  ),
                ],
              ),
              SizedBox(height: 14.h),
            ],
            if (_tab == 'signup') ...[
              TextField(
                controller: _nameController,
                decoration: const InputDecoration(
                  labelText: 'Full Name',
                  hintText: 'Ada Lovelace',
                ),
              ),
              SizedBox(height: 10.h),
            ],
            TextField(
              controller: _emailController,
              keyboardType: TextInputType.emailAddress,
              decoration: InputDecoration(
                labelText: 'Email Address',
                hintText: _tab == 'signup'
                    ? 'name@example.com'
                    : 'reader@readmore.news',
              ),
            ),
            if (_tab == 'signin') ...[
              SizedBox(height: 6.h),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  TextButton(
                    onPressed: () {
                      _emailController.text = 'demo@readmore.com';
                      _passwordController.text = 'Password123!';
                    },
                    child: Text(
                      'Use Demo Reader',
                      style: AppTypography.deskLabel(
                        fontSize: 10.sp.clamp(9, 12),
                        color: subInk,
                        decoration: TextDecoration.underline,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: () => _switchTab('forgot'),
                    child: Text(
                      'Forgot password?',
                      style: AppTypography.deskLabel(
                        fontSize: 10.sp.clamp(9, 12),
                        color: ink,
                        decoration: TextDecoration.underline,
                      ),
                    ),
                  ),
                ],
              ),
            ] else
              SizedBox(height: 10.h),
            if (_tab != 'forgot') ...[
              TextField(
                controller: _passwordController,
                obscureText: true,
                decoration: const InputDecoration(
                  labelText: 'Passphrase',
                  hintText: 'At least 6 characters',
                ),
              ),
              SizedBox(height: 16.h),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: ink,
                  foregroundColor:
                      isDark ? AppColors.inkBlack : AppColors.paperWhite,
                  padding: EdgeInsets.symmetric(vertical: 13.h),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(2.r),
                  ),
                ),
                onPressed: auth.isLoading
                    ? null
                    : () async {
                        final ok = _tab == 'signup'
                            ? await auth.registerWithEmail(
                                _emailController.text,
                                _passwordController.text,
                                _nameController.text,
                              )
                            : await auth.signInWithEmail(
                                _emailController.text,
                                _passwordController.text,
                              );
                        if (ok && context.mounted) Navigator.of(context).pop();
                      },
                child: Text(
                  auth.isLoading
                      ? 'AUTHENTICATING...'
                      : (_tab == 'signup'
                          ? 'CREATE SUBSCRIBER ACCOUNT'
                          : 'SIGN IN'),
                  style: AppTypography.deskLabel(
                    fontSize: 11.5.sp.clamp(11, 13.5),
                    color: isDark ? AppColors.inkBlack : AppColors.paperWhite,
                  ),
                ),
              ),
            ] else ...[
              if (auth.devResetCodeHint != null)
                Padding(
                  padding: EdgeInsets.only(bottom: 8.h),
                  child: Text(
                    'Verification code dispatched: ${auth.devResetCodeHint}',
                    style: AppTypography.deskLabel(
                      fontSize: 10.5.sp.clamp(10, 13),
                      color: ink,
                    ),
                  ),
                ),
              if (_resetCodeSent) ...[
                TextField(
                  controller: _codeController,
                  decoration: const InputDecoration(
                    labelText: '6-Digit Reset Code',
                    hintText: '123456',
                  ),
                ),
                SizedBox(height: 10.h),
                TextField(
                  controller: _newPassController,
                  obscureText: true,
                  decoration: const InputDecoration(
                    labelText: 'New Passphrase',
                  ),
                ),
                SizedBox(height: 14.h),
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
                          final ok = await auth.resetPassword(
                            code: _codeController.text,
                            newPassword: _newPassController.text,
                          );
                          if (ok) {
                            setState(() {
                              _resetCodeSent = false;
                              _tab = 'signin';
                            });
                          }
                        },
                  child: Text(
                    'RESET PASSPHRASE',
                    style: AppTypography.deskLabel(
                      fontSize: 11.5.sp.clamp(11, 13),
                      color:
                          isDark ? AppColors.inkBlack : AppColors.paperWhite,
                    ),
                  ),
                ),
              ] else ...[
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
                          final ok = await auth
                              .requestPasswordReset(_emailController.text);
                          if (ok) {
                            setState(() {
                              _resetCodeSent = true;
                              if (auth.devResetCodeHint != null) {
                                _codeController.text = auth.devResetCodeHint!;
                              }
                            });
                          }
                        },
                  child: Text(
                    'SEND RESET CODE',
                    style: AppTypography.deskLabel(
                      fontSize: 11.5.sp.clamp(11, 13),
                      color:
                          isDark ? AppColors.inkBlack : AppColors.paperWhite,
                    ),
                  ),
                ),
              ],
              SizedBox(height: 8.h),
              TextButton(
                onPressed: () => _switchTab('signin'),
                child: Text(
                  '← Back to Sign In',
                  style: AppTypography.deskLabel(
                    fontSize: 11.sp.clamp(10, 13),
                    color: ink,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _TabPill extends StatelessWidget {
  final String label;
  final bool selected;
  final bool isDark;
  final VoidCallback onTap;

  const _TabPill({
    required this.label,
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
        padding: EdgeInsets.symmetric(vertical: 9.h),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? ink : AppColors.paperSecondary(isDark),
          border: Border.all(color: selected ? ink : AppColors.rule(isDark)),
          borderRadius: BorderRadius.circular(2.r),
        ),
        child: Text(
          label.toUpperCase(),
          style: AppTypography.deskLabel(
            fontSize: 10.5.sp.clamp(9.5, 12.5),
            color: selected
                ? (isDark ? AppColors.inkBlack : AppColors.paperWhite)
                : ink,
          ),
        ),
      ),
    );
  }
}
