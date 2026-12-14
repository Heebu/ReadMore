import 'package:flartdart/flartdart.dart';
import '../theme/app_theme.dart';
import 'centered_shell.dart';

/// Black footer with a fire-red rule, brand, and feed links.
class AppFooter extends StatelessWidget {
  final bool isMobile;
  final bool isDarkMode;

  const AppFooter({
    required this.isMobile,
    this.isDarkMode = true,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    const muted = FlartColor('#8F8F8F');
    TextStyle link() => const TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w500,
          fontFamily: AppFonts.body,
          color: FlartColor('#D6D6D6'),
        );

    return FDContainer(
      width: double.infinity,
      margin: const EdgeInsets.only(top: 48),
      decoration: const BoxDecoration(
        color: FlartColor('#050505'),
        border: Border(top: BorderSide(color: FlartColor('#E8231A'), width: 3)),
      ),
      child: CenteredShell(
        padding: EdgeInsets.symmetric(horizontal: isMobile ? 18 : 28, vertical: isMobile ? 32 : 48),
        child: FDColumn(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            FDWrap(
              alignment: MainAxisAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.start,
              spacing: 32,
              runSpacing: 28,
              cssStyle: const {'width': '100%'},
              children: [
                FDColumn(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  spacing: 10,
                  children: [
                    FDRow(
                      mainAxisSize: MainAxisSize.min,
                      children: const [
                        FDText(
                          'ReadMore',
                          style: TextStyle(
                            fontSize: 30,
                            fontWeight: FontWeight.w700,
                            fontFamily: AppFonts.display,
                            letterSpacing: -0.03,
                            color: FlartColors.white,
                          ),
                        ),
                        FDText(
                          '.',
                          style: TextStyle(fontSize: 34, fontWeight: FontWeight.w800, color: FlartColor('#E8231A')),
                        ),
                      ],
                    ),
                    const FDContainer(
                      cssStyle: {'max-width': '360px'},
                      child: FDText(
                        'Stories from trusted publishers, ranked and grouped so you see the whole picture.',
                        style: TextStyle(fontSize: 14, fontFamily: AppFonts.body, color: muted, height: 1.6),
                      ),
                    ),
                  ],
                ),
                FDColumn(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  spacing: 10,
                  children: [
                    const FDText(
                      'FEEDS',
                      style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, fontFamily: AppFonts.display, letterSpacing: 0.12, color: FlartColor('#E8231A')),
                    ),
                    FDLinkText(text: 'RSS feed', url: '/rss.xml', style: link()),
                    FDLinkText(text: 'Sitemap', url: '/sitemap.xml', style: link()),
                    FDLinkText(text: 'News sitemap', url: '/sitemap_news.xml', style: link()),
                  ],
                ),
              ],
            ),
            const FDSizedBox(height: 32),
            const FDDivider(color: FlartColor('#1F1F1F')),
            const FDSizedBox(height: 18),
            FDText(
              '© ${DateTime.now().year} ReadMore. Headlines and summaries link to their original publishers.',
              style: const TextStyle(fontSize: 12, fontFamily: AppFonts.body, color: muted),
            ),
          ],
        ),
      ),
    );
  }
}
