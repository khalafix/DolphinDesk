import 'package:flutter/material.dart';
import 'package:flutter_hbb/desktop/lite/lite_config.dart';
import 'package:flutter_hbb/desktop/lite/lite_news_panel.dart';

class FullNewsPane extends StatelessWidget {
  final String lang;
  final Widget child;

  const FullNewsPane({Key? key, required this.lang, required this.child})
      : super(key: key);

  Widget _newsPanel() => Directionality(
        textDirection: liteDirection(lang),
        child: LiteNewsPanel(lang: lang),
      );

  void _openNews(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (context) => Dialog(
        clipBehavior: Clip.antiAlias,
        child: SizedBox(
          width: 380,
          height: 600,
          child: Column(
            children: [
              Align(
                alignment: AlignmentDirectional.centerEnd,
                child: CloseButton(
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ),
              Expanded(child: _newsPanel()),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, constraints) {
      final showPanel = constraints.maxWidth >= 900;
      return Column(
        children: [
          SizedBox(
            height: showPanel ? 0 : 44,
            child: showPanel
                ? null
                : Align(
                    alignment: AlignmentDirectional.centerEnd,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      child: TextButton.icon(
                        onPressed: () => _openNews(context),
                        icon: const Icon(Icons.campaign_rounded, size: 20),
                        label: Text(liteText(lang, 'news')),
                      ),
                    ),
                  ),
          ),
          Expanded(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(child: child),
                if (showPanel)
                  SizedBox(
                    width: constraints.maxWidth >= 1100 ? 380 : 330,
                    child: _newsPanel(),
                  ),
              ],
            ),
          ),
        ],
      );
    });
  }
}
