import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/api/api_exception.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/feedback.dart';
import '../../core/widgets/forms.dart';
import 'auth_controller.dart';
import 'auth_scaffold.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key, this.from});

  /// Where to return after a successful sign-in.
  final String? from;

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy || !_formKey.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(authProvider.notifier).login(email: _email.text, password: _password.text);
      // The router redirects away from this screen once the session exists.
    } catch (error) {
      if (mounted) setState(() => _error = ApiException.from(error).display);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final registerPath = Uri(path: '/register', queryParameters: {if (widget.from != null) 'from': widget.from}).toString();

    return AuthScaffold(
      title: 'تسجيل الدخول',
      subtitle: 'أهلاً بعودتك. أدخل بياناتك لمتابعة دروسك.',
      form: AutofillGroup(
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (_error != null) ...[
                NoticeBanner(message: _error!, tone: Tone.danger),
                const SizedBox(height: 16),
              ],
              AppTextField(
                label: 'البريد الإلكتروني',
                controller: _email,
                hint: 'name@example.com',
                ltr: true,
                keyboardType: TextInputType.emailAddress,
                textInputAction: TextInputAction.next,
                autofillHints: const [AutofillHints.username, AutofillHints.email],
                validator: Validators.email,
              ),
              const SizedBox(height: 16),
              PasswordField(
                label: 'كلمة المرور',
                controller: _password,
                textInputAction: TextInputAction.done,
                onSubmitted: (_) => _submit(),
                validator: Validators.required('أدخل كلمة المرور.'),
              ),
              const SizedBox(height: 24),
              BusyButton(label: 'دخول', busy: _busy, onPressed: _submit),
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text('ليس لديك حساب؟', style: context.text.bodyMedium),
                  TextButton(onPressed: () => context.go(registerPath), child: const Text('أنشئ حساباً')),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
