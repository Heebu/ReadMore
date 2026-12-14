import 'package:flartdart/flartdart.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/motion_widgets.dart';
import '../../core/utils/web_dom_helper.dart';
import '../../viewmodels/news_app_viewmodel.dart';
import 'overlay_kit.dart';

/// Modal for choosing edition and geographic region.
class EditionModal extends StatefulWidget {
  final NewsAppViewModel vm;
  final bool isMobile;

  const EditionModal({
    required this.vm,
    required this.isMobile,
    super.key,
  });

  @override
  State<EditionModal> createState() => _EditionModalState();
}

class _EditionModalState extends State<EditionModal> {
  Object? _keySub;

  @override
  void initState() {
    super.initState();
    _keySub = addWindowKeyDownListener((key, _) {
      if (key == 'Escape') {
        widget.vm.closeEditionModal();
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
    final p = AppPalette.of(vm.isDarkMode);
    final editions = [
      {'name': 'United States', 'code': 'US', 'flag': '🇺🇸'},
      {'name': 'United Kingdom', 'code': 'UK', 'flag': '🇬🇧'},
      {'name': 'Global International', 'code': 'GL', 'flag': '🌐'},
      {'name': 'Nigeria', 'code': 'NG', 'flag': '🇳🇬'},
      {'name': 'Japan', 'code': 'JP', 'flag': '🇯🇵'},
      {'name': 'European Union', 'code': 'EU', 'flag': '🇪🇺'},
    ];

    return ModalShell(
      palette: p,
      dialogId: 'edition-modal-dialog',
      ariaLabel: 'Choose your edition',
      onDismiss: () => vm.closeEditionModal(),
      maxWidth: 440,
      isMobile: widget.isMobile,
      padding: EdgeInsets.all(widget.isMobile ? 20 : 28),
      child: FDColumn(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        cssStyle: const {'width': '100%', 'min-width': '0', 'max-width': '100%'},
        children: [
          DialogHeader(
            palette: p,
            isMobile: widget.isMobile,
            eyebrow: Eyebrow('Edition', palette: p, accent: true),
            title: 'Choose your edition',
            subtitle: 'Pick the region whose news you want to see first.',
            onClose: () => vm.closeEditionModal(),
            closeLabel: 'Close edition selector',
            closeKey: const ValueKey('edition-close-btn'),
          ),
          const FDSizedBox(height: 22),
          FDColumn(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 10,
            children: [
              for (var i = 0; i < editions.length; i++)
                Reveal(
                  index: i,
                  offsetY: 12,
                  child: _editionTile(vm, p, editions[i]),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _editionTile(NewsAppViewModel vm, AppPalette p, Map<String, String> ed) {
    final isSelected = vm.selectedEdition == ed['name'];
    return SelectableTile(
      palette: p,
      selected: isSelected,
      onTap: () => vm.setSelectedEdition(ed['name']!),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: FDRow(
        crossAxisAlignment: CrossAxisAlignment.center,
        spacing: 12,
        children: [
          FDContainer(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: p.surfaceAlt,
              borderRadius: BorderRadius.circular(AppRadius.pill),
            ),
            child: FDCenter(child: FDText(ed['flag']!, style: const TextStyle(fontSize: 19))),
          ),
          Expanded(
            child: FDColumn(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 2,
              children: [
                FDText(
                  ed['name']!,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    fontFamily: AppFonts.display,
                    letterSpacing: -0.01,
                    color: isSelected ? p.accent : p.text,
                  ),
                ),
                FDText(
                  ed['code']!,
                  style: TextStyle(fontSize: 12, fontFamily: AppFonts.body, color: p.textMuted),
                ),
              ],
            ),
          ),
          CheckBadge(palette: p, checked: isSelected),
        ],
      ),
    );
  }
}
