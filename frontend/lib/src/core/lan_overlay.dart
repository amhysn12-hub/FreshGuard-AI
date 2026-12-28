import 'dart:async';

import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import 'lan.dart';

class LanOverlay extends StatefulWidget {
  const LanOverlay({required this.child, super.key});
  final Widget child;
  @override
  State<LanOverlay> createState() => _LanOverlayState();
}

class _LanOverlayState extends State<LanOverlay> {
  late final Timer timer;
  late final AppLifecycleListener listener;
  bool camera = false, busy = false, active = true, invalid = false;
  @override
  void initState() {
    super.initState();
    listener = AppLifecycleListener(
      onPause: () {
        active = false;
      },
      onResume: () {
        active = true;
        if (!camera) unawaited(Lan.check());
      },
    );
    unawaited(Lan.discover());
    timer = Timer.periodic(const Duration(seconds: 10), (_) {
      if (active && !camera && !busy) unawaited(Lan.check());
    });
  }

  @override
  void dispose() {
    timer.cancel();
    listener.dispose();
    super.dispose();
  }

  Future<void> retry([String? code]) async {
    if (busy) return;
    setState(() {
      camera = false;
      busy = true;
      invalid = false;
    });
    final ok = await Lan.discover(qr: code);
    if (mounted) {
      setState(() {
        busy = false;
        invalid = !ok && code != null;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final ar = Localizations.localeOf(context).languageCode == 'ar';
    return ValueListenableBuilder<LanState>(
      valueListenable: Lan.state,
      builder: (context, status, child) {
        return Stack(
          fit: StackFit.expand,
          children: [
            ExcludeFocus(
              excluding: status != LanState.online,
              child: widget.child,
            ),
            if (status != LanState.online)
              Material(
                color: Theme.of(context).scaffoldBackgroundColor,
                child: SafeArea(
                  child: Center(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            camera
                                ? Icons.qr_code_scanner
                                : Icons.wifi_find_rounded,
                            size: 62,
                            color: const Color(0xff11856e),
                          ),
                          const SizedBox(height: 18),
                          Text(
                            camera
                                ? (ar
                                      ? 'امسح رمز اللابتوب'
                                      : 'Scan the laptop QR code')
                                : status == LanState.searching
                                ? (ar
                                      ? 'جارٍ البحث عن خادم Fresh Guard'
                                      : 'Finding Fresh Guard')
                                : (ar
                                      ? 'تعذّر الاتصال بالخادم'
                                      : 'Server unavailable'),
                            textAlign: TextAlign.center,
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                          const SizedBox(height: 14),
                          if (camera) ...[
                            SizedBox(
                              width: 285,
                              height: 285,
                              child: MobileScanner(
                                onDetect: (capture) {
                                  for (final barcode in capture.barcodes) {
                                    final code = barcode.rawValue;
                                    if (Lan.parseQr(code) != null) {
                                      retry(code);
                                      return;
                                    }
                                  }
                                  if (!invalid) setState(() => invalid = true);
                                },
                                errorBuilder: (context, error) => Center(
                                  child: Text(
                                    ar
                                        ? 'تحقق من إذن الكاميرا'
                                        : 'Check camera permission',
                                  ),
                                ),
                              ),
                            ),
                            TextButton(
                              onPressed: () => setState(() {
                                camera = false;
                                invalid = false;
                              }),
                              child: Text(ar ? 'رجوع' : 'Back'),
                            ),
                          ] else if (status == LanState.searching || busy)
                            const CircularProgressIndicator()
                          else ...[
                            Text(
                              ar
                                  ? 'تأكد من تشغيل الخادم واتصالك بشبكة المشروع. سنعيد المحاولة تلقائيًا.'
                                  : 'Check the server and project Wi-Fi. We will retry automatically.',
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: 18),
                            FilledButton.icon(
                              onPressed: () => retry(),
                              icon: const Icon(Icons.refresh),
                              label: Text(ar ? 'إعادة المحاولة' : 'Retry'),
                            ),
                            TextButton.icon(
                              onPressed: () => setState(() {
                                camera = true;
                                invalid = false;
                              }),
                              icon: const Icon(Icons.qr_code_scanner),
                              label: Text(ar ? 'مسح رمز QR' : 'Scan QR code'),
                            ),
                          ],
                          if (invalid)
                            Text(
                              ar
                                  ? 'تعذّر التحقق من الرمز أو الخادم'
                                  : 'Could not verify the code or server',
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}
