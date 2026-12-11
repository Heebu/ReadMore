import 'package:flutter/foundation.dart';
import 'package:news_models/news_models.dart';
import '../data/mock/mock_data.dart';
import '../data/services/news_repository.dart';
import '../data/services/token_storage_service.dart';
import 'safe_change_notifier.dart';

/// Provider ViewModel managing Guest vs Authenticated reader state, JWT session restore,
/// bookmarks, read-later queue, personalized topics, subscriptions, and Broadsheet/Noir mode.
class AuthViewModel extends ChangeNotifier with SafeChangeNotifier {
  final NewsRepository _repository;
  final TokenStorageService _storage;

  User? _authenticatedUser;
  bool _isAuthenticated = false;
  bool _isDarkMode = false;
  bool _isLoading = false;
  String? _errorMessage;
  String? _successMessage;
  String? _devResetCodeHint;

  final List<String> _bookmarkedIds = [];
  final List<String> _readLaterIds = [];
  final List<String> _readingHistoryIds = [];
  final Set<String> _followedTopics = {
    'Artificial Intelligence',
    'Clean Energy',
    'Wall Street',
    'Global Diplomacy',
  };

  AuthViewModel({
    required this._repository,
    required this._storage,
    bool autoBootstrap = true,
  }) {
    _isDarkMode = _storage.getDarkMode() ?? false;
    _bookmarkedIds.addAll(_storage.getGuestBookmarks());
    _readLaterIds.addAll(_storage.getGuestReadLater());
    final savedTopics = _storage.getGuestInterests();
    if (savedTopics.isNotEmpty) {
      _followedTopics
        ..clear()
        ..addAll(savedTopics);
    }
    if (autoBootstrap) {
      bootstrapSession();
    }
  }

  bool get isAuthenticated => _isAuthenticated;
  User get currentUser => _authenticatedUser ?? MobileMockData.guestUser;
  bool get isDarkMode => _isDarkMode;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;
  String? get successMessage => _successMessage;
  String? get devResetCodeHint => _devResetCodeHint;

  List<String> get bookmarkedIds => List.unmodifiable(_bookmarkedIds);
  List<String> get readLaterIds => List.unmodifiable(_readLaterIds);
  List<String> get readingHistoryIds => List.unmodifiable(_readingHistoryIds);
  Set<String> get followedTopics => Set.unmodifiable(_followedTopics);

  bool get isAdFree => _isAuthenticated && currentUser.adFreeEnabled;
  bool get isPro => _isAuthenticated && currentUser.isPro;
  String get commentAuthorLabel =>
      _isAuthenticated ? currentUser.displayName : 'Guest Reader';
  String get firstNameInitial => currentUser.displayName.trim().isNotEmpty
      ? currentUser.displayName.trim()[0].toUpperCase()
      : 'G';

  bool isBookmarked(String articleId) => _bookmarkedIds.contains(articleId);
  bool isReadLater(String articleId) => _readLaterIds.contains(articleId);

  void clearFeedback() {
    _errorMessage = null;
    _successMessage = null;
    _devResetCodeHint = null;
    notifyListeners();
  }

  Future<void> bootstrapSession() async {
    if (_repository.wasExplicitlySignedOut) return;
    final token = _repository.authToken;
    if (token == null || token.isEmpty) return;

    final user = await _repository.fetchCurrentUserAsync();
    if (user != null) {
      _applyAuthenticatedUser(user);
      await _syncUserCollections();
    }
  }

  void _applyAuthenticatedUser(User user) {
    _authenticatedUser = user;
    _isAuthenticated = true;
    _isDarkMode = user.preferences.darkMode;
    _storage.saveDarkMode(_isDarkMode);
    if (user.preferences.followedTopics.isNotEmpty) {
      _followedTopics
        ..clear()
        ..addAll(user.preferences.followedTopics);
    }
    notifyListeners();
  }

  Future<void> _syncUserCollections() async {
    final results = await Future.wait([
      _repository.fetchBookmarksAsync(),
      _repository.fetchReadLaterAsync(),
    ]);
    final bookmarks = results[0];
    final readLater = results[1];
    _bookmarkedIds
      ..clear()
      ..addAll(bookmarks.map((a) => a.id));
    _readLaterIds
      ..clear()
      ..addAll(readLater.map((a) => a.id));
    notifyListeners();
  }

  Future<bool> signInWithEmail(String email, String password) async {
    if (email.trim().isEmpty || password.isEmpty) {
      _errorMessage = 'Please enter both email and passphrase.';
      notifyListeners();
      return false;
    }

    _isLoading = true;
    _errorMessage = null;
    _successMessage = null;
    notifyListeners();

    final res = await _repository.loginAsync(email.trim(), password);
    _isLoading = false;

    if (res['token'] != null && res['user'] is Map<String, dynamic>) {
      _applyAuthenticatedUser(
        User.fromJson(res['user'] as Map<String, dynamic>),
      );
      _successMessage = 'Signed in to Subscriber Desk.';
      notifyListeners();
      await _syncUserCollections();
      return true;
    }

    _errorMessage =
        res['error']?.toString() ?? 'Invalid email or passphrase.';
    notifyListeners();
    return false;
  }

  Future<bool> registerWithEmail(
    String email,
    String password,
    String displayName,
  ) async {
    if (displayName.trim().isEmpty ||
        email.trim().isEmpty ||
        password.length < 8) {
      _errorMessage =
          'Enter your name, valid email, and an 8+ character passphrase.';
      notifyListeners();
      return false;
    }

    _isLoading = true;
    _errorMessage = null;
    _successMessage = null;
    notifyListeners();

    final res = await _repository.registerAsync(
      email.trim(),
      password,
      displayName.trim(),
    );
    _isLoading = false;

    if (res['token'] != null && res['user'] is Map<String, dynamic>) {
      _applyAuthenticatedUser(
        User.fromJson(res['user'] as Map<String, dynamic>),
      );
      _successMessage = 'Subscriber account created.';
      notifyListeners();
      return true;
    }

    _errorMessage =
        res['error']?.toString() ?? 'Could not create subscriber account.';
    notifyListeners();
    return false;
  }

  Future<bool> signInWithGoogle({
    String? idToken,
    String? email,
    String? displayName,
  }) async {
    _isLoading = true;
    _errorMessage = null;
    _successMessage = null;
    notifyListeners();

    final res = await _repository.loginWithGoogleAsync(
      idToken: idToken,
      email: email ?? 'demo@readmore.com',
      displayName: displayName ?? 'News Reader',
    );
    _isLoading = false;

    if (res['token'] != null && res['user'] is Map<String, dynamic>) {
      _applyAuthenticatedUser(
        User.fromJson(res['user'] as Map<String, dynamic>),
      );
      _successMessage = 'Signed in via Google.';
      notifyListeners();
      await _syncUserCollections();
      return true;
    }

    _errorMessage =
        res['error']?.toString() ?? 'Google sign-in is unavailable offline.';
    notifyListeners();
    return false;
  }

  String _resetEmail = '';

  Future<bool> requestPasswordReset(String email) async {
    if (email.trim().isEmpty) {
      _errorMessage = 'Please enter your subscriber email.';
      notifyListeners();
      return false;
    }
    _isLoading = true;
    _errorMessage = null;
    _devResetCodeHint = null;
    notifyListeners();

    _resetEmail = email.trim();
    final res = await _repository.requestPasswordResetAsync(email.trim());
    _isLoading = false;

    if (res['error'] != null) {
      _errorMessage = res['error'].toString();
      notifyListeners();
      return false;
    }

    _devResetCodeHint = res['devResetCode']?.toString();
    _successMessage =
        res['message']?.toString() ?? 'Reset instructions dispatched.';
    notifyListeners();
    return true;
  }

  Future<bool> resetPassword({
    required String code,
    required String newPassword,
  }) async {
    if (code.trim().isEmpty || newPassword.length < 8) {
      _errorMessage = 'Enter the 6-digit code and an 8+ character passphrase.';
      notifyListeners();
      return false;
    }
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    final res = await _repository.resetPasswordAsync(
      email: _resetEmail,
      token: code.trim(),
      newPassword: newPassword,
    );
    _isLoading = false;

    if (res['error'] != null) {
      _errorMessage = res['error'].toString();
      notifyListeners();
      return false;
    }

    _devResetCodeHint = null;
    _successMessage = 'Passphrase updated. Please sign in.';
    notifyListeners();
    return true;
  }

  Future<bool> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    if (!_isAuthenticated) return false;
    _isLoading = true;
    _errorMessage = null;
    _successMessage = null;
    notifyListeners();

    final res = await _repository.changePasswordAsync(
      currentPassword: currentPassword,
      newPassword: newPassword,
    );
    _isLoading = false;

    if (res['error'] != null) {
      _errorMessage = res['error'].toString();
      notifyListeners();
      return false;
    }
    _successMessage = 'Passphrase changed successfully.';
    notifyListeners();
    return true;
  }

  Future<void> signOut() async {
    await _repository.markSignedOut();
    _authenticatedUser = null;
    _isAuthenticated = false;
    _bookmarkedIds
      ..clear()
      ..addAll(_storage.getGuestBookmarks());
    _readLaterIds
      ..clear()
      ..addAll(_storage.getGuestReadLater());
    _readingHistoryIds.clear();
    _errorMessage = null;
    _successMessage = null;
    _devResetCodeHint = null;
    notifyListeners();
  }

  Future<void> toggleDarkMode() async {
    _isDarkMode = !_isDarkMode;
    await _storage.saveDarkMode(_isDarkMode);
    if (_authenticatedUser != null) {
      _authenticatedUser = _authenticatedUser!.copyWith(
        preferences:
            _authenticatedUser!.preferences.copyWith(darkMode: _isDarkMode),
      );
      notifyListeners();
      final updated =
          await _repository.updatePreferencesAsync(darkMode: _isDarkMode);
      if (updated != null) {
        _authenticatedUser = updated;
      }
    }
    notifyListeners();
  }

  Future<bool> toggleBookmark(String articleId) async {
    final added = !_bookmarkedIds.contains(articleId);
    if (added) {
      _bookmarkedIds.insert(0, articleId);
    } else {
      _bookmarkedIds.remove(articleId);
    }
    notifyListeners();

    if (_isAuthenticated) {
      if (added) {
        await _repository.saveBookmarkAsync(articleId);
        await _repository.recordInteractionAsync(articleId, 'bookmark');
      } else {
        await _repository.removeBookmarkAsync(articleId);
      }
    } else {
      await _storage.saveGuestBookmarks(_bookmarkedIds);
    }
    return added;
  }

  Future<bool> toggleReadLater(String articleId) async {
    final added = !_readLaterIds.contains(articleId);
    if (added) {
      _readLaterIds.insert(0, articleId);
    } else {
      _readLaterIds.remove(articleId);
    }
    notifyListeners();

    if (_isAuthenticated) {
      if (added) {
        await _repository.saveReadLaterAsync(articleId);
      } else {
        await _repository.removeReadLaterAsync(articleId);
      }
    } else {
      await _storage.saveGuestReadLater(_readLaterIds);
    }
    return added;
  }

  void recordHistoryVisit(String articleId) {
    _readingHistoryIds.remove(articleId);
    _readingHistoryIds.insert(0, articleId);
    notifyListeners();

    if (_isAuthenticated) {
      _repository
          .recordInteractionAsync(articleId, 'click', dwellTimeSeconds: 30)
          .then((updatedUser) {
        if (updatedUser != null && _isAuthenticated) {
          _authenticatedUser = updatedUser;
          notifyListeners();
        }
      });
    }
  }

  Future<void> toggleFollowedTopic(String topic) async {
    if (_followedTopics.contains(topic)) {
      if (_followedTopics.length > 1) {
        _followedTopics.remove(topic);
      }
    } else {
      _followedTopics.add(topic);
    }
    notifyListeners();

    if (_isAuthenticated) {
      final updated = await _repository.updatePreferencesAsync(
        followedTopics: _followedTopics.toList(),
      );
      if (updated != null) {
        _authenticatedUser = updated;
        notifyListeners();
      }
    } else {
      await _storage.saveGuestInterests(_followedTopics.toList());
    }
  }

  Future<bool> updateProfile({
    String? displayName,
    String? locationCity,
    String? locationCountry,
    bool? audioAutoplay,
    bool? breakingAlerts,
    bool? dailyBriefing,
  }) async {
    if (!_isAuthenticated || _authenticatedUser == null) return false;
    final cleanName = displayName?.trim();
    _authenticatedUser = _authenticatedUser!.copyWith(
      displayName: (cleanName != null && cleanName.isNotEmpty)
          ? cleanName
          : _authenticatedUser!.displayName,
      preferences: _authenticatedUser!.preferences.copyWith(
        locationCity: locationCity ?? _authenticatedUser!.preferences.locationCity,
        locationCountry:
            locationCountry ?? _authenticatedUser!.preferences.locationCountry,
        audioAutoplay:
            audioAutoplay ?? _authenticatedUser!.preferences.audioAutoplay,
        enableBreakingAlerts: breakingAlerts ??
            _authenticatedUser!.preferences.enableBreakingAlerts,
        enableDailyBriefing:
            dailyBriefing ?? _authenticatedUser!.preferences.enableDailyBriefing,
      ),
    );
    _successMessage = 'Profile & preferences saved.';
    notifyListeners();

    final updated = await _repository.updatePreferencesAsync(
      displayName: cleanName,
      locationCity: locationCity,
      locationCountry: locationCountry,
      audioAutoplay: audioAutoplay,
      enableBreakingAlerts: breakingAlerts,
      enableDailyBriefing: dailyBriefing,
    );
    if (updated != null) {
      _authenticatedUser = updated;
      notifyListeners();
    }
    return true;
  }

  Future<bool> upgradeToPro({
    String plan = 'annual',
    String paymentMethod = 'Google Pay',
  }) async {
    if (!_isAuthenticated) return false;
    _isLoading = true;
    notifyListeners();
    final updated = await _repository.upgradeSubscriptionAsync(
      plan: plan,
      paymentMethod: paymentMethod,
    );
    _isLoading = false;
    if (updated != null) {
      _authenticatedUser = updated;
    } else if (_authenticatedUser != null) {
      _authenticatedUser = _authenticatedUser!.copyWith(
        subscriptionTier: 'pro',
        adFreeEnabled: true,
      );
    }
    _successMessage = 'ReadMore Pro membership active.';
    notifyListeners();
    return true;
  }

  Future<bool> toggleAdFree() async {
    if (!_isAuthenticated || _authenticatedUser == null) return false;
    final updated = await _repository.toggleAdFreeAsync();
    if (updated != null) {
      _authenticatedUser = updated;
    } else {
      _authenticatedUser = _authenticatedUser!.copyWith(
        adFreeEnabled: !_authenticatedUser!.adFreeEnabled,
      );
    }
    notifyListeners();
    return true;
  }

  Future<bool> cancelSubscription() async {
    if (!_isAuthenticated || _authenticatedUser == null) return false;
    final updated = await _repository.cancelSubscriptionAsync();
    if (updated != null) {
      _authenticatedUser = updated;
    } else {
      _authenticatedUser = _authenticatedUser!.copyWith(
        subscriptionTier: 'free',
        adFreeEnabled: false,
      );
    }
    notifyListeners();
    return true;
  }
}
