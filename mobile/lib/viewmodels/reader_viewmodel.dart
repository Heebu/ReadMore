import 'package:flutter/foundation.dart';
import 'package:news_models/news_models.dart';
import '../data/services/audio_briefing_service.dart';
import '../data/services/news_repository.dart';
import 'safe_change_notifier.dart';

/// Result of a comment action for the UI: open sign-in, show [message], or
/// nothing.
class CommentOutcome {
  final bool ok;
  final bool needsSignIn;
  final String? message;

  const CommentOutcome({
    required this.ok,
    this.needsSignIn = false,
    this.message,
  });
}

/// Provider ViewModel managing the Newspaper Page-Flip / Tablet Open-Book Spread Reader:
/// page stack progression, font scaling, TTS dispatch narration, comments, and likes.
class ReaderViewModel extends ChangeNotifier with SafeChangeNotifier {
  final NewsRepository _repository;
  final AudioBriefingService _audioService;

  List<Article> _deck = const [];
  int _currentIndex = 0;
  double _fontSize = 17.0;
  bool _isNarrating = false;
  double _narrationSpeed = 1.0;

  List<ArticleComment> _comments = const [];
  bool _isLoadingComments = false;
  final Set<String> _likedArticleIds = {};
  final Set<String> _likedCommentIds = {};

  ReaderViewModel({
    required this._repository,
    AudioBriefingService? audioService,
  }) : _audioService = audioService ?? AudioBriefingService();

  List<Article> get deck => _deck;
  int get currentIndex => _currentIndex;
  Article? get activeArticle =>
      (_deck.isNotEmpty && _currentIndex >= 0 && _currentIndex < _deck.length)
          ? _deck[_currentIndex]
          : null;

  /// Companion page for open two-page tablet/foldable book spreads.
  Article? get companionArticle =>
      (_deck.isNotEmpty && _currentIndex + 1 < _deck.length)
          ? _deck[_currentIndex + 1]
          : null;

  double get fontSize => _fontSize;
  bool get isNarrating => _isNarrating;
  double get narrationSpeed => _narrationSpeed;
  List<ArticleComment> get comments => _comments;
  bool get isLoadingComments => _isLoadingComments;

  bool isArticleLiked(String id) => _likedArticleIds.contains(id);

  /// Opens an edition deck starting at [article], optionally honoring user [audioAutoplay].
  Future<void> openArticle(
    Article article, {
    List<Article>? deck,
    bool audioAutoplay = false,
  }) async {
    final sourceDeck = (deck != null && deck.isNotEmpty)
        ? deck
        : _repository.getCachedArticles();
    final combined = <Article>[
      if (!sourceDeck.any((a) => a.id == article.id)) article,
      ...sourceDeck,
    ];
    _deck = combined;
    _currentIndex = _deck.indexWhere((a) => a.id == article.id);
    if (_currentIndex < 0) _currentIndex = 0;

    await _onPageActivated(autoPlay: audioAutoplay);
  }

  /// Resolves an article by ID (used by Deep Links & Notification taps).
  Future<Article?> openArticleById(
    String articleId, {
    List<Article>? deck,
    bool audioAutoplay = false,
  }) async {
    var match = _repository.getCachedArticleById(articleId);
    match ??= await _repository.fetchArticleByIdAsync(articleId);
    if (match != null) {
      await openArticle(match, deck: deck, audioAutoplay: audioAutoplay);
    }
    return match;
  }

  Future<void> goToPage(int index, {bool autoPlay = false}) async {
    if (_deck.isEmpty) return;
    final clamped = index.clamp(0, _deck.length - 1);
    if (clamped == _currentIndex && _comments.isNotEmpty) return;
    _currentIndex = clamped;
    await _onPageActivated(autoPlay: autoPlay);
  }

  Future<void> nextPage({bool spreadStep = false}) async {
    if (_deck.isEmpty) return;
    final step = spreadStep && _currentIndex + 2 < _deck.length ? 2 : 1;
    if (_currentIndex + step < _deck.length) {
      await goToPage(_currentIndex + step);
    }
  }

  Future<void> prevPage({bool spreadStep = false}) async {
    if (_deck.isEmpty) return;
    final step = spreadStep && _currentIndex - 2 >= 0 ? 2 : 1;
    if (_currentIndex - step >= 0) {
      await goToPage(_currentIndex - step);
    }
  }

  Future<void> _onPageActivated({required bool autoPlay}) async {
    final current = activeArticle;
    if (current == null) return;

    _isNarrating = autoPlay;
    _comments = const [];
    _isLoadingComments = true;
    notifyListeners();

    if (_isNarrating) {
      _speakArticle(current);
    } else {
      await _audioService.stop();
    }

    final targetId = current.id;
    final fresh = await _repository.fetchArticleByIdAsync(targetId);
    if (fresh != null && _currentIndex < _deck.length && _deck[_currentIndex].id == targetId) {
      final copy = List<Article>.from(_deck);
      copy[_currentIndex] = fresh;
      _deck = copy;
    }

    final fetchedComments = await _repository.fetchCommentsAsync(targetId);
    if (activeArticle?.id == targetId) {
      final sessionPosted = _comments
          .where((c) => c.articleId == targetId && (c.id.startsWith('c-') || c.id.startsWith('cmt_')))
          .toList();
      _comments = _dedupeComments([...sessionPosted, ...fetchedComments]);
      _isLoadingComments = false;
      notifyListeners();
    }
  }

  void increaseFontSize() {
    if (_fontSize < 24.0) {
      _fontSize += 1.5;
      notifyListeners();
    }
  }

  void decreaseFontSize() {
    if (_fontSize > 13.0) {
      _fontSize -= 1.5;
      notifyListeners();
    }
  }

  Future<void> toggleNarration() async {
    final article = activeArticle;
    if (article == null) return;
    _isNarrating = !_isNarrating;
    notifyListeners();
    if (_isNarrating) {
      await _speakArticle(article);
    } else {
      await _audioService.stop();
    }
  }

  Future<void> cycleNarrationSpeed() async {
    if (_narrationSpeed == 1.0) {
      _narrationSpeed = 1.25;
    } else if (_narrationSpeed == 1.25) {
      _narrationSpeed = 1.5;
    } else {
      _narrationSpeed = 1.0;
    }
    notifyListeners();
    if (_isNarrating && activeArticle != null) {
      await _speakArticle(activeArticle!);
    }
  }

  Future<void> _speakArticle(Article article) async {
    final text =
        '${article.title}. Reported by ${article.source.name}. ${article.content ?? article.summary}';
    await _audioService.speak(text, rate: _narrationSpeed);
  }

  Future<void> stopNarration() async {
    _isNarrating = false;
    await _audioService.stop();
    notifyListeners();
  }

  Future<void> toggleLikeActiveArticle() async {
    final article = activeArticle;
    if (article == null) return;
    final liked = _likedArticleIds.add(article.id);
    if (!liked) {
      _likedArticleIds.remove(article.id);
    }
    final delta = liked ? 1 : -1;
    final copy = List<Article>.from(_deck);
    copy[_currentIndex] = article.copyWith(
      likeCount: (article.likeCount + delta).clamp(0, 9999999),
    );
    _deck = copy;
    notifyListeners();

    await _repository.recordInteractionAsync(article.id, 'like');
  }

  /// Posts a comment. Guests should be sent to sign-in by the UI before
  /// calling this; if the server still answers 401 the outcome says so.
  Future<CommentOutcome> postComment(
    String text, {
    required String author,
    String avatarUrl = '',
  }) async {
    final article = activeArticle;
    final cleaned = text.trim();
    if (article == null || cleaned.isEmpty) {
      return const CommentOutcome(ok: false);
    }

    final optimistic = ArticleComment(
      id: 'c-${DateTime.now().millisecondsSinceEpoch}',
      articleId: article.id,
      author: author,
      avatarUrl: avatarUrl,
      text: cleaned,
      timeAgo: 'Just now',
      canDelete: true,
    );
    _comments = _dedupeComments([optimistic, ..._comments]);
    notifyListeners();

    final result = await _repository.postCommentAsync(
      article.id,
      author: author,
      avatarUrl: avatarUrl,
      text: cleaned,
    );
    final created = result.value;
    if (result.ok && created != null) {
      if (activeArticle?.id == article.id) {
        _comments = _dedupeComments([
          created,
          ..._comments.where((c) => c.id != optimistic.id),
        ]);
        notifyListeners();
      }
      return const CommentOutcome(ok: true);
    }

    // Offline in sample/demo mode: keep the local-only comment.
    if (result.isNetworkError && _repository.isShowingSampleData) {
      return const CommentOutcome(ok: true);
    }

    _comments = _comments.where((c) => c.id != optimistic.id).toList();
    notifyListeners();
    return CommentOutcome(
      ok: false,
      needsSignIn: result.needsSignIn,
      message: result.needsSignIn ? null : result.userMessage,
    );
  }

  Future<CommentOutcome> toggleCommentLike(String commentId) async {
    final idx = _comments.indexWhere((c) => c.id == commentId);
    if (idx == -1) return const CommentOutcome(ok: false);
    final old = _comments[idx];
    final wasLiked = _likedCommentIds.contains(commentId) || old.isLiked;
    _applyLike(commentId, liked: !wasLiked);

    final result = await _repository.toggleCommentLikeAsync(commentId);
    if (result.ok) return const CommentOutcome(ok: true);
    if (result.isNetworkError && _repository.isShowingSampleData) {
      return const CommentOutcome(ok: true);
    }
    // Roll back the optimistic like.
    _applyLike(commentId, liked: wasLiked);
    return CommentOutcome(
      ok: false,
      needsSignIn: result.needsSignIn,
      message: result.needsSignIn ? null : result.userMessage,
    );
  }

  void _applyLike(String commentId, {required bool liked}) {
    final idx = _comments.indexWhere((c) => c.id == commentId);
    if (idx == -1) return;
    final old = _comments[idx];
    final currentlyLiked = _likedCommentIds.contains(commentId) || old.isLiked;
    if (liked) {
      _likedCommentIds.add(commentId);
    } else {
      _likedCommentIds.remove(commentId);
    }
    final delta = liked == currentlyLiked ? 0 : (liked ? 1 : -1);
    final updated = old.copyWith(
      likes: (old.likes + delta).clamp(0, 999999),
      isLiked: liked,
    );
    _comments = [
      ..._comments.sublist(0, idx),
      updated,
      ..._comments.sublist(idx + 1),
    ];
    notifyListeners();
  }

  /// Deletes a comment the reader wrote (or any, for moderators).
  Future<CommentOutcome> deleteComment(String commentId) async {
    final result = await _repository.deleteCommentAsync(commentId);
    if (result.ok) {
      _comments = _comments.where((c) => c.id != commentId).toList();
      notifyListeners();
      return CommentOutcome(ok: true, message: result.message);
    }
    return CommentOutcome(
      ok: false,
      needsSignIn: result.needsSignIn,
      message: result.needsSignIn ? null : result.userMessage,
    );
  }

  /// Reports another reader's comment. [reason] is spam, abuse or other.
  Future<CommentOutcome> reportComment(String commentId, String reason) async {
    final result = await _repository.reportCommentAsync(commentId, reason);
    if (result.ok) {
      if (result.value == true) {
        _comments = _comments.where((c) => c.id != commentId).toList();
        notifyListeners();
      }
      return CommentOutcome(
        ok: true,
        message: result.message ??
            'Thanks, our moderators will review this comment.',
      );
    }
    return CommentOutcome(
      ok: false,
      needsSignIn: result.needsSignIn,
      message: result.needsSignIn ? null : result.userMessage,
    );
  }

  List<ArticleComment> _dedupeComments(List<ArticleComment> items) {
    final seen = <String>{};
    final result = <ArticleComment>[];
    for (final c in items) {
      final key = '${c.author.toLowerCase()}|${c.text.trim()}';
      if (seen.add(key)) {
        result.add(c);
      }
    }
    return result;
  }
}
