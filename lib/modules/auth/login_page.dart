import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:get/get.dart';
import 'package:sign_in_with_apple/sign_in_with_apple.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../app/config.dart';
import '../../app/theme.dart';
import '../../services/auth_service.dart';
import '../../services/theme_controller.dart';
import '../../widgets/common.dart';
import '../../widgets/country_picker.dart';

/// Sign in or create an account: the same Nestiy accounts as the website.
class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _auth = Get.find<AuthService>();
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _register = false;
  bool _busy = false;
  bool _hidePassword = true;
  bool _showEmail = false;
  String? _error;
  String? _country = deviceCountry();
  bool _countryMissing = false;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _run(Future<void> Function() task) async {
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await task();
    } catch (e) {
      if (mounted) setState(() => _error = e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _submit() {
    final formOk = _form.currentState!.validate();
    setState(() => _countryMissing = _register && (_country ?? '').isEmpty);
    if (!formOk || _countryMissing) return;
    _run(
      () => _register
          ? _auth.register(name: _name.text, email: _email.text, password: _password.text, country: _country!)
          : _auth.login(_email.text, _password.text),
    );
  }

  void _forgotPassword() {
    launchUrl(
      Uri(
        scheme: 'mailto',
        path: AppConfig.supportEmail,
        queryParameters: {'subject': 'Nestiy password reset', 'body': 'Please help me reset the password for my Nestiy account: ${_email.text.trim()}'},
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SkyPanel(
                    padding: const EdgeInsets.fromLTRB(20, 14, 8, 12),
                    child: Column(
                      children: [
                        Row(
                          children: [
                            // The official Nestiy logo stays the brand mark; Nestiy the character is the guide.
                            SvgPicture.asset('assets/images/logo.svg', height: 30),
                            const SizedBox(width: 8),
                            Text('nestiy', style: heading(20)),
                            const Spacer(),
                            const ThemeButton(),
                          ],
                        ),
                        const Nestiy(NestiyPose.hello, size: 210),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                          decoration: BoxDecoration(color: AppColors.card, borderRadius: BorderRadius.circular(99), boxShadow: cardShadow()),
                          child: Text('Hi, I’m Nestiy! Let’s plan a trip.', style: body(14, weight: FontWeight.w800)),
                        ),
                        const SizedBox(height: 8),
                      ],
                    ),
                  ),
                  const SizedBox(height: 22),
                  Text('Smart Holiday', textAlign: TextAlign.center, style: heading(34)),
                  const SizedBox(height: 4),
                  Text('Tell Nestiy a little. Get the whole trip.', textAlign: TextAlign.center, style: body(16, color: AppColors.muted)),
                  const SizedBox(height: 20),
                  if (AppConfig.appleSignInAvailable) ...[
                    SignInWithAppleButton(
                      onPressed: _busy ? () {} : () => _run(() => _auth.signInWithApple()),
                      height: 52,
                      style: AppColors.dark ? SignInWithAppleButtonStyle.white : SignInWithAppleButtonStyle.black,
                      borderRadius: const BorderRadius.all(Radius.circular(16)),
                    ),
                    const SizedBox(height: 10),
                  ],
                  Row(
                    children: [
                      if (AppConfig.googleSignInAvailable) ...[
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: _busy ? null : () => _run(() => _auth.signInWithGoogle()),
                            icon: SvgPicture.asset('assets/images/google.svg', width: 20, height: 20),
                            label: const Text('Google'),
                          ),
                        ),
                        const SizedBox(width: 10),
                      ],
                      Expanded(
                        child: FilledButton.icon(
                          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))),
                          onPressed: _busy ? null : () => setState(() => _showEmail = !_showEmail),
                          icon: const Icon(Icons.mail_outline_rounded),
                          label: const Text('Email'),
                        ),
                      ),
                    ],
                  ),
                  if (_showEmail) ...[const SizedBox(height: 14), _emailForm()],
                  if (_error != null && !_showEmail) _errorBox(),
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(color: AppColors.mint, borderRadius: BorderRadius.circular(16)),
                    child: Row(
                      children: [
                        Icon(Icons.cloud_done_outlined, color: AppColors.mintText, size: 26),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            'One Nestiy account for the app and nestiy.com. Start a trip here, finish it on the web.',
                            style: body(13, color: AppColors.mintText, weight: FontWeight.w800),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),
                  Text.rich(
                    TextSpan(
                      style: body(12, color: AppColors.muted, weight: FontWeight.w700),
                      children: [
                        const TextSpan(text: 'By continuing you accept the '),
                        _link('Terms of Use', AppConfig.termsUrl),
                        const TextSpan(text: ' and '),
                        _link('Privacy Policy', AppConfig.privacyUrl),
                        const TextSpan(text: '.'),
                      ],
                    ),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  TextSpan _link(String text, String url) => TextSpan(
    text: text,
    style: TextStyle(color: AppColors.accent, decoration: TextDecoration.underline),
    recognizer: TapGestureRecognizer()..onTap = () => launchUrl(Uri.parse(url)),
  );

  Widget _errorBox() => Container(
    margin: const EdgeInsets.only(top: 14),
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(color: AppColors.errorFill, borderRadius: BorderRadius.circular(14)),
    child: Text(_error!, style: body(14, color: AppColors.danger)),
  );

  Widget _emailForm() {
    return AppCard(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 16),
      child: Form(
        key: _form,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (_register) ...[
              TextFormField(
                controller: _name,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(labelText: 'Your name (optional)'),
                textInputAction: TextInputAction.next,
                maxLength: 40,
              ),
              CountryField(
                value: _country,
                errorText: _countryMissing ? 'Please choose your country.' : null,
                onChanged: (c) => setState(() {
                  _country = c;
                  _countryMissing = false;
                }),
              ),
              const SizedBox(height: 14),
            ],
            TextFormField(
              controller: _email,
              keyboardType: TextInputType.emailAddress,
              autofillHints: const [AutofillHints.email],
              autocorrect: false,
              decoration: const InputDecoration(labelText: 'Email'),
              textInputAction: TextInputAction.next,
              validator: (v) => (v ?? '').contains('@') ? null : 'Please enter a valid email address.',
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _password,
              obscureText: _hidePassword,
              autofillHints: [_register ? AutofillHints.newPassword : AutofillHints.password],
              decoration: InputDecoration(
                labelText: 'Password',
                helperText: _register ? 'At least 6 characters.' : null,
                suffixIcon: IconButton(
                  tooltip: _hidePassword ? 'Show password' : 'Hide password',
                  icon: Icon(_hidePassword ? Icons.visibility_outlined : Icons.visibility_off_outlined),
                  onPressed: () => setState(() => _hidePassword = !_hidePassword),
                ),
              ),
              onFieldSubmitted: (_) => _submit(),
              validator: (v) => (v ?? '').length < 6 ? 'Password must be at least 6 characters.' : null,
            ),
            if (!_register)
              Align(alignment: Alignment.centerRight, child: TextButton(onPressed: _forgotPassword, child: const Text('Forgot password?')))
            else
              const SizedBox(height: 16),
            if (_error != null) Padding(padding: const EdgeInsets.only(bottom: 14), child: _errorBox()),
            FilledButton(
              onPressed: _busy ? null : _submit,
              child: _busy
                  ? SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5, color: AppColors.onPrimary))
                  : Text(_register ? 'Create account' : 'Sign in'),
            ),
            const SizedBox(height: 10),
            TextButton(
              onPressed: () => setState(() {
                _register = !_register;
                _error = null;
              }),
              child: Text(_register ? 'Already have an account? Sign in' : 'New to Nestiy? Create an account'),
            ),
          ],
        ),
      ),
    );
  }
}
