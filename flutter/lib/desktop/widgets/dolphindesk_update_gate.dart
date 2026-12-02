import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_hbb/common.dart';

import 'dolphindesk_update.dart';
import 'dolphindesk_update_manifest.dart';

class DolphinDeskUpdateGate extends StatefulWidget {
  final Widget child;

  const DolphinDeskUpdateGate({Key? key, required this.child})
      : super(key: key);

  @override
  State<DolphinDeskUpdateGate> createState() => _DolphinDeskUpdateGateState();
}

class _DolphinDeskUpdateGateState extends State<DolphinDeskUpdateGate> {
  late Future<DolphinUpdateManifest> _release;
  bool _updating = false;

  @override
  void initState() {
    super.initState();
    _release = requiredDolphinDeskRelease();
  }

  Future<void> _update(DolphinUpdateManifest manifest) async {
    setState(() => _updating = true);
    try {
      await installRequiredDolphinDeskRelease(manifest, () => mounted);
    } finally {
      if (mounted) setState(() => _updating = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<DolphinUpdateManifest>(
      future: _release,
      builder: (context, snapshot) {
        final ready = snapshot.connectionState == ConnectionState.done;
        final manifest = ready && !snapshot.hasError ? snapshot.data : null;
        if (manifest != null && !manifest.isNewerThan(version)) {
          return widget.child;
        }
        final checking = !ready;
        return PopScope(
          canPop: false,
          child: Scaffold(
            body: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(32),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 520),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (checking)
                        const CircularProgressIndicator()
                      else
                        Icon(Icons.system_update,
                            size: 56,
                            color: Theme.of(context).colorScheme.primary),
                      const SizedBox(height: 24),
                      Text(
                          dolphinUpdateText(
                            checking
                                ? 'Checking DolphinDesk version'
                                : 'DolphinDesk update required',
                            checking
                                ? 'در حال بررسی نسخهٔ DolphinDesk'
                                : 'به‌روزرسانی DolphinDesk الزامی است',
                          ),
                          style: Theme.of(context).textTheme.titleLarge,
                          textAlign: TextAlign.center),
                      const SizedBox(height: 16),
                      Text(
                          dolphinUpdateText(
                            manifest != null
                                ? 'Version ${manifest.version} must be installed before you can use DolphinDesk.'
                                : 'DolphinDesk can only be used after the update server confirms your version. Check your internet connection and try again.',
                            manifest != null
                                ? 'برای استفاده از DolphinDesk باید نسخهٔ ${manifest.version} را نصب کنید.'
                                : 'استفاده از DolphinDesk فقط پس از تأیید نسخه توسط سرور امکان‌پذیر است. اتصال اینترنت را بررسی کنید و دوباره تلاش کنید.',
                          ),
                          textAlign: TextAlign.center),
                      if (snapshot.hasError) ...[
                        const SizedBox(height: 12),
                        SelectableText(snapshot.error.toString(),
                            textAlign: TextAlign.center),
                      ],
                      const SizedBox(height: 24),
                      Wrap(
                        spacing: 12,
                        runSpacing: 12,
                        alignment: WrapAlignment.center,
                        children: [
                          if (manifest != null)
                            ElevatedButton(
                              onPressed:
                                  _updating ? null : () => _update(manifest),
                              child: Text(dolphinUpdateText(
                                  'Download and update',
                                  'دانلود و به‌روزرسانی')),
                            ),
                          if (!checking)
                            OutlinedButton(
                              onPressed: _updating
                                  ? null
                                  : () => setState(() {
                                        _release = requiredDolphinDeskRelease();
                                      }),
                              child:
                                  Text(dolphinUpdateText('Retry', 'تلاش مجدد')),
                            ),
                          TextButton(
                            onPressed: () => exit(0),
                            child: Text(dolphinUpdateText('Exit', 'خروج')),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
