import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'registration_service.dart';

class FullRegistrationGate extends StatefulWidget {
  final RegistrationService service;
  final Future<RegistrationProfile?> Function() loadProfile;
  final Future<void> Function(RegistrationProfile) saveProfile;
  final SmsSettings settings;
  final VoidCallback onVerified;
  final VoidCallback onExit;
  final VoidCallback? onDragStart;

  const FullRegistrationGate(
      {Key? key,
      required this.service,
      required this.loadProfile,
      required this.saveProfile,
      required this.settings,
      required this.onVerified,
      required this.onExit,
      this.onDragStart})
      : super(key: key);

  @override
  State<FullRegistrationGate> createState() => _FullRegistrationGateState();
}

class _FullRegistrationGateState extends State<FullRegistrationGate> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _mobile = TextEditingController();
  final _captcha = TextEditingController();
  final _otp = TextEditingController();
  bool _busy = true;
  bool _awaitingOtp = false;
  bool _loaded = false;
  String? _error;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _start();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    for (final controller in [_name, _mobile, _captcha, _otp]) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _start() => _run(() async {
        final profile = await widget.loadProfile();
        if (!mounted) return;
        if (profile != null) {
          widget.onVerified();
          return;
        }
        if (mounted) setState(() => _loaded = true);
      });

  Future<void> _run(Future<void> Function() action) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action();
    } on RegistrationException catch (e) {
      if (mounted) setState(() => _error = _errorText(e.code));
    } catch (_) {
      if (mounted) {
        setState(() =>
            _error = 'ذخیره یا دریافت اطلاعات ممکن نشد. دوباره تلاش کنید.');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _send() async {
    if (_form.currentState?.validate() != true) return;
    await _run(() async {
      try {
        await widget.service.send(
            widget.settings,
            _name.text.trim(),
            '0${registrationDigits(_mobile.text.trim())}',
            registrationDigits(_captcha.text.trim()));
      } finally {
        _captcha.clear();
      }
      if (mounted) {
        setState(() {
          _awaitingOtp = true;
          _otp.clear();
        });
      }
    });
  }

  Future<void> _verify() async {
    if (_form.currentState?.validate() != true) return;
    await _run(() async {
      final profile = widget.service.verify(_otp.text);
      await widget.saveProfile(profile);
      if (mounted) widget.onVerified();
    });
  }

  void _edit() => setState(() {
        widget.service.cancel();
        widget.service.refreshCaptcha();
        _captcha.clear();
        _otp.clear();
        _error = null;
        _awaitingOtp = false;
      });

  String _errorText(String code) {
    switch (code) {
      case 'captcha':
        return 'کد تصویر اشتباه است. تصویر جدید را وارد کنید.';
      case 'otp':
        return 'کد تأیید اشتباه یا منقضی شده است. پس از پنج خطا، کد جدید بگیرید.';
      case 'rate_limit':
        return 'برای ارسال مجدد یک دقیقه صبر کنید.';
      case 'sms':
        return 'ارسال پیامک تأیید نشد. اتصال اینترنت را بررسی کنید یا با پشتیبانی تماس بگیرید.';
      case 'configuration':
        return 'سرویس ارسال پیامک آماده نیست. با پشتیبانی تماس بگیرید.';
      default:
        return 'نام و شماره موبایل معتبر وارد کنید.';
    }
  }

  Widget _field(TextEditingController controller, String label,
          {TextInputType? keyboard,
          List<String>? autofill,
          bool digits = false,
          String? countryCode,
          String? Function(String?)? validator,
          int? maxLength}) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 16),
        child: TextFormField(
          controller: controller,
          enabled: !_busy,
          decoration: InputDecoration(
              labelText: label,
              border: const OutlineInputBorder(),
              suffixIcon: countryCode == null
                  ? null
                  : SizedBox(
                      width: 64,
                      child: Center(
                        child:
                            Text(countryCode, textDirection: TextDirection.ltr),
                      ),
                    )),
          keyboardType: keyboard,
          autofillHints: autofill,
          textDirection: digits ? TextDirection.ltr : null,
          maxLength: maxLength,
          inputFormatters: digits
              ? [
                  TextInputFormatter.withFunction((old, value) =>
                      value.copyWith(text: registrationDigits(value.text))),
                  FilteringTextInputFormatter.digitsOnly
                ]
              : null,
          validator: validator,
          onFieldSubmitted: (_) {
            if (!_busy) {
              _awaitingOtp ? _verify() : _send();
            }
          },
        ),
      );

  @override
  Widget build(BuildContext context) {
    final remaining = widget.service.retryAfter;
    return Directionality(
      textDirection: TextDirection.rtl,
      child: PopScope(
          canPop: false,
          child: Scaffold(
            appBar: AppBar(
                title: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onPanStart: (_) => widget.onDragStart?.call(),
                  child: const Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: Text('DolphinDesk'),
                  ),
                ),
                actions: [
                  IconButton(
                      onPressed: widget.onExit,
                      icon: const Icon(Icons.close),
                      tooltip: 'خروج'),
                ]),
            body: Center(
                child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: AutofillGroup(
                    child: Form(
                        key: _form,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.verified_user_outlined,
                                size: 48,
                                color: Theme.of(context).colorScheme.primary),
                            const SizedBox(height: 16),
                            Text('تأیید شماره موبایل',
                                textAlign: TextAlign.center,
                                style:
                                    Theme.of(context).textTheme.headlineSmall),
                            const SizedBox(height: 8),
                            Text(
                                !_awaitingOtp
                                    ? 'برای استفاده از نسخه کامل، نام و شماره موبایل خود را وارد کنید.'
                                    : 'کد شش‌رقمی پیامک‌شده به \u2066+98${_mobile.text}\u2069 را وارد کنید. کد تا ۳ دقیقه معتبر است.',
                                textAlign: TextAlign.center),
                            const SizedBox(height: 24),
                            if (!_awaitingOtp) ...[
                              _field(_name, 'نام و نام خانوادگی',
                                  autofill: const [AutofillHints.name],
                                  maxLength: 100,
                                  validator: (v) => (v?.trim().length ?? 0) < 2
                                      ? 'نام خود را وارد کنید.'
                                      : null),
                              _field(_mobile, 'شماره موبایل',
                                  keyboard: TextInputType.phone,
                                  digits: true,
                                  countryCode: '+98',
                                  autofill: const [
                                    AutofillHints.telephoneNumberNational
                                  ],
                                  maxLength: 10, validator: (v) {
                                final number = v ?? '';
                                if (number.length != 10) {
                                  return 'شماره موبایل باید دقیقاً ۱۰ رقم باشد.';
                                }
                                if (!number.startsWith('9')) {
                                  return 'شماره باید با ۹ شروع شود؛ صفر اول را وارد نکنید.';
                                }
                                return null;
                              }),
                              Row(children: [
                                Expanded(
                                    child: Center(
                                        child: Semantics(
                                            label: 'تصویر کد امنیتی',
                                            image: true,
                                            child: CustomPaint(
                                                size: const Size(240, 72),
                                                painter: _CaptchaPainter(
                                                    widget.service.captcha))))),
                                IconButton(
                                    onPressed: _busy
                                        ? null
                                        : () => setState(() {
                                              widget.service.refreshCaptcha();
                                              _captcha.clear();
                                            }),
                                    icon: const Icon(Icons.refresh),
                                    tooltip: 'تصویر جدید'),
                              ]),
                              const SizedBox(height: 12),
                              _field(_captcha, 'حروف و اعداد تصویر',
                                  maxLength: 6,
                                  validator: (v) => (v?.trim().length ?? 0) != 6
                                      ? 'شش نویسه تصویر را وارد کنید.'
                                      : null),
                            ] else
                              _field(_otp, 'کد تأیید شش‌رقمی',
                                  keyboard: TextInputType.number,
                                  digits: true,
                                  autofill: const [AutofillHints.oneTimeCode],
                                  maxLength: 6,
                                  validator: (v) =>
                                      !RegExp(r'^[0-9]{6}$').hasMatch(v ?? '')
                                          ? 'کد شش‌رقمی را وارد کنید.'
                                          : null),
                            if (_error != null)
                              Padding(
                                  padding: const EdgeInsets.only(bottom: 16),
                                  child: Semantics(
                                      liveRegion: true,
                                      child: Text(_error!,
                                          style: TextStyle(
                                              color: Theme.of(context)
                                                  .colorScheme
                                                  .error)))),
                            if (_busy) const LinearProgressIndicator(),
                            const SizedBox(height: 12),
                            ElevatedButton(
                                onPressed: _busy ||
                                        !_loaded ||
                                        (!_awaitingOtp && remaining > 0)
                                    ? null
                                    : (_awaitingOtp ? _verify : _send),
                                child: Padding(
                                    padding: const EdgeInsets.all(12),
                                    child: Text(_awaitingOtp
                                        ? 'تأیید و ورود'
                                        : remaining > 0
                                            ? 'ارسال مجدد پس از $remaining ثانیه'
                                            : 'دریافت کد تأیید'))),
                            if (!_busy && !_loaded)
                              TextButton(
                                  onPressed: _start, child: Text('تلاش مجدد')),
                            if (_awaitingOtp) ...[
                              TextButton(
                                  onPressed:
                                      _busy || remaining > 0 ? null : _edit,
                                  child: Text(remaining > 0
                                      ? 'ارسال مجدد پس از $remaining ثانیه'
                                      : 'ارسال مجدد کد')),
                              TextButton(
                                  onPressed: _busy ? null : _edit,
                                  child: Text('ویرایش نام یا شماره موبایل')),
                            ],
                          ],
                        ))),
              ),
            )),
          )),
    );
  }
}

class _CaptchaPainter extends CustomPainter {
  final String code;
  _CaptchaPainter(this.code);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(
        Offset.zero & size, Paint()..color = const Color(0xfff3f6fa));
    final random = Random(code.hashCode);
    final paint = Paint()..color = const Color(0xffb0bfd0);
    for (var i = 0; i < 10; i++) {
      canvas.drawLine(
          Offset(random.nextDouble() * size.width,
              random.nextDouble() * size.height),
          Offset(random.nextDouble() * size.width,
              random.nextDouble() * size.height),
          paint);
    }
    for (var i = 0; i < code.length; i++) {
      canvas.save();
      canvas.translate(12 + i * 36, 16 + random.nextDouble() * 8);
      canvas.rotate((random.nextDouble() - .5) * .35);
      final text = TextPainter(
          text: TextSpan(
              text: code[i],
              style: const TextStyle(
                  fontSize: 32,
                  fontWeight: FontWeight.w700,
                  color: Color(0xff163c68))),
          textDirection: TextDirection.ltr)
        ..layout();
      text.paint(canvas, Offset.zero);
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_CaptchaPainter oldDelegate) => oldDelegate.code != code;
}
