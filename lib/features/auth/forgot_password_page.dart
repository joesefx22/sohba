import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'auth_provider.dart';
import 'package:sohba/core/theme/app_theme.dart';
import 'package:sohba/core/widgets/app_button.dart';
import 'package:sohba/core/widgets/error_state.dart';
import 'package:sohba/core/widgets/glass_scaffold.dart';
import 'package:sohba/core/widgets/sohba_card.dart';

class ForgotPasswordPage extends StatefulWidget {
  const ForgotPasswordPage({super.key});

  @override
  State<ForgotPasswordPage> createState() => _ForgotPasswordPageState();
}

class _ForgotPasswordPageState extends State<ForgotPasswordPage> {
  final _formKey = GlobalKey<FormState>();
  final _emailCtrl = TextEditingController();
  bool _loading = false;
  bool _sent = false;

  @override
  void dispose() {
    _emailCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _loading = true);

    final ok = await context
        .read<AuthProvider>()
        .sendPasswordReset(_emailCtrl.text.trim());

    if (!mounted) return;
    setState(() {
      _loading = false;
      if (ok) _sent = true;
    });

    if (!ok) {
      final err = context.read<AuthProvider>().error;
      AppSnackbar.error(context, err ?? 'تعذّر الإرسال');
    }
  }

  @override
  Widget build(BuildContext context) {
    return GlassScaffold(
      appBar: AppBar(
        title: const Text('استرجاع كلمة المرور'),
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: _sent ? _sentState(context) : _formState(context),
        ),
      ),
    );
  }

  Widget _formState(BuildContext context) {
    final p = context.sohba;
    return Form(
      key: _formKey,
      child: SohbaCard.featured(
        accent: p.gold,
        showRibbon: false,
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.lock_reset, size: 56, color: p.gold),
            const SizedBox(height: 16),
            Text(
              'نسيت كلمة المرور؟',
              style: AppText.section.copyWith(
                fontSize: 22,
                color: p.textPrimary,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              'أدخل بريدك الإلكتروني وسنرسل لك رابطًا لإعادة تعيين كلمة المرور.',
              style: AppText.caption.copyWith(
                height: 1.6,
                color: p.textSecondary,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
            TextFormField(
              controller: _emailCtrl,
              keyboardType: TextInputType.emailAddress,
              textInputAction: TextInputAction.done,
              autofillHints: const [AutofillHints.email],
              onFieldSubmitted: (_) => _loading ? null : _submit(),
              decoration: const InputDecoration(
                labelText: 'البريد الإلكتروني',
                prefixIcon: Icon(Icons.email_outlined),
              ),
              validator: (v) {
                if (v == null || v.trim().isEmpty) {
                  return 'أدخل بريدك الإلكتروني';
                }
                if (!v.contains('@') || !v.contains('.')) {
                  return 'بريد غير صالح';
                }
                return null;
              },
            ),
            const SizedBox(height: 24),
            AppButton.primary(
              onPressed: _loading ? null : _submit,
              label: _loading ? 'جارٍ الإرسال...' : 'أرسل الرابط',
              expanded: true,
              isLoading: _loading,
              icon: Icons.send,
            ),
          ],
        ),
      ),
    );
  }

  Widget _sentState(BuildContext context) {
    final p = context.sohba;
    return SohbaCard.featured(
      accent: p.emerald,
      showRibbon: false,
      padding: const EdgeInsets.all(28),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 72,
            height: 72,
            decoration: BoxDecoration(
              color: p.emerald.withValues(alpha: 0.14),
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.mark_email_read_outlined,
              size: 38,
              color: p.isDark ? p.mint : p.emerald,
            ),
          ),
          const SizedBox(height: 20),
          Text(
            'تم الإرسال',
            style: AppText.section.copyWith(
              fontSize: 22,
              color: p.textPrimary,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'إن كان البريد مسجّلًا، فسيصلك رابط استرجاع خلال دقائق.\n'
            'راجع مجلد الـ Spam إن لم تجده.',
            style: AppText.caption.copyWith(
              height: 1.6,
              color: p.textSecondary,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(
              color: p.surfaceElevated,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: p.borderAccent),
            ),
            child: SelectableText(
              _emailCtrl.text.trim(),
              style: AppText.body.copyWith(
                color: p.goldBright,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          const SizedBox(height: 24),
          AppButton.secondary(
            onPressed: () => Navigator.of(context).pop(),
            label: 'رجوع لتسجيل الدخول',
            expanded: true,
            icon: Icons.arrow_back,
          ),
        ],
      ),
    );
  }
}
