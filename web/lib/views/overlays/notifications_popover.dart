import 'package:flartdart/flartdart.dart';
import 'package:news_models/news_models.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/motion_widgets.dart';
import '../../core/utils/web_dom_helper.dart';
import '../../viewmodels/news_app_viewmodel.dart';
import 'overlay_kit.dart';

/// Notifications popover displaying breaking alerts and live updates.
class NotificationsPopover extends StatefulWidget {
  final NewsAppViewModel vm;
  final bool isMobile;

  const NotificationsPopover({
    required this.vm,
    required this.isMobile,
    super.key,
  });

  @override
  State<NotificationsPopover> createState() => _NotificationsPopoverState();
}

class _NotificationsPopoverState extends State<NotificationsPopover> {
  Object? _keySub;

  @override
  void initState() {
    super.initState();
    _keySub = addWindowKeyDownListener((key, _) {
      if (key == 'Escape') {
        widget.vm.closeNotificationsModal();
      }
    });
  }

  @override
  void dispose() {
    removeWindowKeyDownListener(_keySub);
    _keySub = null;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final vm = widget.vm;
    final isMobile = widget.isMobile;
    final p = AppPalette.of(vm.isDarkMode);
    final notifications = vm.notifications;
    final unread = notifications.where((n) => !n.isRead).length;

    return FDContainer(
      onClick: () => vm.closeNotificationsModal(),
      cssStyle: const {
        'position': 'fixed',
        'top': '0',
        'left': '0',
        'right': '0',
        'bottom': '0',
        'z-index': '950',
        'background': 'transparent',
        'cursor': 'default',
      },
      child: FDStack(
        fit: StackFit.expand,
        clipBehavior: Clip.none,
        children: [
          FDPositioned(
            top: isMobile ? 96 : 104,
            right: isMobile ? 8 : 32,
            child: FDElement(
              tag: 'div',
              id: 'notifications-popover-dialog',
              attributes: const {
                'role': 'dialog',
                'aria-modal': 'false',
                'aria-label': 'Notifications',
              },
              styles: const {
                'box-sizing': 'border-box',
                'max-width': 'calc(100vw - 16px)',
                'cursor': 'default',
                'transform-origin': 'top right',
              },
              events: {
                'click': (dynamic e) => stopEventPropagation(e),
              },
              children: [
                FDContainer(
                  width: isMobile ? null : 380,
                  clipBehavior: Clip.antiAlias,
                  cssStyle: {
                    'width': isMobile ? 'calc(100vw - 16px)' : '380px',
                    'max-width': 'calc(100vw - 16px)',
                    'max-height': 'calc(100vh - 120px)',
                    'display': 'flex',
                    'flex-direction': 'column',
                    'box-sizing': 'border-box',
                  },
                  decoration: BoxDecoration(
                    color: p.elevated,
                    borderRadius: BorderRadius.circular(AppRadius.lg),
                    border: Border.all(color: p.border, width: 1),
                    boxShadow: p.liftShadow,
                  ),
                  child: FDColumn(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    cssStyle: const {'min-height': '0', 'flex': '1 1 auto'},
                    children: [
                      // Header
                      FDContainer(
                        padding: const EdgeInsets.only(left: 20, right: 12, top: 16, bottom: 14),
                        decoration: BoxDecoration(
                          border: Border(bottom: BorderSide(color: p.border, width: 1)),
                        ),
                        child: FDRow(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          crossAxisAlignment: CrossAxisAlignment.center,
                          spacing: 8,
                          children: [
                            Expanded(
                              child: FDRow(
                                crossAxisAlignment: CrossAxisAlignment.center,
                                spacing: 8,
                                children: [
                                  FDText(
                                    'Notifications',
                                    style: TextStyle(
                                      fontSize: 17,
                                      fontWeight: FontWeight.w700,
                                      fontFamily: AppFonts.display,
                                      letterSpacing: -0.02,
                                      color: p.text,
                                    ),
                                  ),
                                  if (unread > 0)
                                    FDContainer(
                                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                      decoration: BoxDecoration(
                                        color: p.accent,
                                        borderRadius: BorderRadius.circular(AppRadius.pill),
                                      ),
                                      child: FDText(
                                        '$unread',
                                        style: TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w700,
                                          fontFamily: AppFonts.display,
                                          color: p.onAccent,
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                            if (vm.hasAnyUnreadNotification)
                              TextAction(
                                'Mark all read',
                                key: const ValueKey('notifications-mark-all-read-btn'),
                                palette: p,
                                icon: 'done_all',
                                fontSize: 12,
                                color: p.accent,
                                hoverColor: p.accentHover,
                                onTap: () => vm.markAllNotificationsRead(),
                              ),
                            RoundIconButton(
                              key: const ValueKey('notifications-close-btn'),
                              palette: p,
                              size: 32,
                              onTap: () => vm.closeNotificationsModal(),
                              semanticLabel: 'Close notifications',
                            ),
                          ],
                        ),
                      ),

                      // List
                      FDContainer(
                        padding: const EdgeInsets.all(10),
                        cssStyle: const {'overflow-y': 'auto', 'min-height': '0', 'flex': '1 1 auto'},
                        child: notifications.isEmpty
                            ? _emptyState(p)
                            : FDColumn(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                spacing: 4,
                                children: [
                                  for (var i = 0; i < notifications.length; i++)
                                    Reveal(
                                      index: i,
                                      offsetY: 0,
                                      offsetX: 14,
                                      child: _NotificationRow(
                                        key: ValueKey('notif-${notifications[i].id}'),
                                        n: notifications[i],
                                        palette: p,
                                        onTap: () {
                                          final n = notifications[i];
                                          vm.markNotificationRead(n.id);
                                          vm.closeNotificationsModal();
                                          vm.openArticleById(n.articleId);
                                        },
                                      ),
                                    ),
                                ],
                              ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _emptyState(AppPalette p) {
    return FDContainer(
      padding: const EdgeInsets.symmetric(vertical: 32, horizontal: 16),
      child: FDColumn(
        crossAxisAlignment: CrossAxisAlignment.center,
        spacing: 10,
        children: [
          FDContainer(
            width: 48,
            height: 48,
            decoration: BoxDecoration(color: p.surfaceAlt, borderRadius: BorderRadius.circular(AppRadius.pill)),
            child: FDCenter(child: FDIcon(icon: 'notifications_none', size: 24, color: p.textMuted)),
          ),
          FDText(
            'You\'re all caught up',
            style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, fontFamily: AppFonts.display, color: p.text),
          ),
          FDText(
            'No notifications yet.',
            style: TextStyle(fontSize: 13, fontFamily: AppFonts.body, color: p.textMuted),
          ),
        ],
      ),
    );
  }
}

class _NotificationRow extends StatefulWidget {
  const _NotificationRow({
    required this.n,
    required this.palette,
    required this.onTap,
    super.key,
  });

  final AppNotification n;
  final AppPalette palette;
  final VoidCallback onTap;

  @override
  State<_NotificationRow> createState() => _NotificationRowState();
}

class _NotificationRowState extends State<_NotificationRow> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final p = widget.palette;
    final n = widget.n;
    return FDInkWell(
      onTap: widget.onTap,
      onHover: (h) {
        if (h != _hover) setState(() => _hover = h);
      },
      hoverColor: FlartColors.transparent,
      splashColor: p.accentSoft,
      borderRadius: BorderRadius.circular(AppRadius.md),
      child: FDAnimatedContainer(
        duration: AppMotion.fast,
        curve: Curves.easeOut,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        decoration: BoxDecoration(
          color: _hover ? p.surfaceAlt : (n.isRead ? FlartColors.transparent : p.accentSoft),
          borderRadius: BorderRadius.circular(AppRadius.md),
        ),
        child: FDRow(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 12,
          children: [
            FDContainer(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: n.isBreaking ? p.accent : p.surfaceAlt,
                borderRadius: BorderRadius.circular(AppRadius.pill),
              ),
              child: FDCenter(
                child: FDIcon(
                  icon: n.isBreaking ? 'bolt' : 'article',
                  size: 17,
                  color: n.isBreaking ? p.onAccent : p.textMuted,
                ),
              ),
            ),
            Expanded(
              child: FDColumn(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 5,
                children: [
                  FDRow(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    spacing: 8,
                    children: [
                      if (n.isBreaking) TagPill('Breaking', palette: p, solid: true),
                      FDText(
                        n.timeAgo,
                        style: TextStyle(fontSize: 12, fontFamily: AppFonts.body, color: p.textMuted),
                      ),
                    ],
                  ),
                  FDText(
                    n.title,
                    style: TextStyle(
                      fontSize: 14,
                      height: 1.4,
                      fontFamily: AppFonts.body,
                      fontWeight: n.isRead ? FontWeight.w500 : FontWeight.w700,
                      color: _hover ? p.accent : (n.isRead ? p.textSecondary : p.text),
                    ),
                  ),
                ],
              ),
            ),
            if (!n.isRead)
              FDContainer(
                margin: const EdgeInsets.only(top: 6),
                child: LiveDot(palette: p, size: 8),
              ),
          ],
        ),
      ),
    );
  }
}
