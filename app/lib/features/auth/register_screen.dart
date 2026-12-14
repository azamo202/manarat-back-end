import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/api/api_exception.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/feedback.dart';
import '../../core/widgets/forms.dart';
import 'auth_controller.dart';
import 'auth_scaffold.dart';

class RegisterScreen extends ConsumerStatefulWidget {
  const RegisterScreen({super.key, this.from});

  final String? from;

  @override
  ConsumerState<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends ConsumerState<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _phone = TextEditingController();
  final _city = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();

  bool _busy = false;
  String? _error;
  Map<String, String> _fieldErrors = const {};

  @override
  void dispose() {
    for (final controller in [_name, _email, _phone, _city, _password, _confirm]) {
      controller.dispose();
    }
    super.dispose();
  }

  void _clear(String field) {
    if (_fieldErrors.containsKey(field)) {
      setState(() => _fieldErrors = {..._fieldErrors}..remove(field));
    }
  }

  Future<void> _submit() async {
    if (_busy || !_formKey.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
      _fieldErrors = const {};
    });
    try {
      await ref.read(authProvider.notifier).register(
            fullName: _name.text,
            email: _email.text,
            phoneNumber: _phone.text,
            city: _city.text,
            password: _password.text,
            passwordConfirmation: _confirm.text,
          );
    } catch (error) {
      final failure = ApiException.from(error);
      if (mounted) {
        setState(() {
          _fieldErrors = failure.fieldErrors;
          _error = failure.fieldErrors.isEmpty ? failure.message : null;
        });
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final loginPath = Uri(path: '/login', queryParameters: {if (widget.from != null) 'from': widget.from}).toString();

    return AuthScaffold(
      title: 'إنشاء حساب',
      subtitle: 'سجّل مجاناً وابدأ رحلتك في طلب العلم.',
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
                label: 'الاسم الكامل',
                controller: _name,
                textInputAction: TextInputAction.next,
                autofillHints: const [AutofillHints.name],
                serverError: _fieldErrors['full_name'],
                onChanged: (_) => _clear('full_name'),
                validator: Validators.minLength(3, 'أدخل اسمك الكامل (3 أحرف على الأقل).'),
              ),
              const SizedBox(height: 16),
              AppTextField(
                label: 'البريد الإلكتروني',
                controller: _email,
                hint: 'name@example.com',
                ltr: true,
                keyboardType: TextInputType.emailAddress,
                textInputAction: TextInputAction.next,
                autofillHints: const [AutofillHints.email],
                serverError: _fieldErrors['email'],
                onChanged: (_) => _clear('email'),
                validator: Validators.email,
              ),
              const SizedBox(height: 16),
              AppTextField(
                label: 'رقم الجوال',
                controller: _phone,
                hint: '05xxxxxxxx',
                ltr: true,
                keyboardType: TextInputType.phone,
                textInputAction: TextInputAction.next,
                autofillHints: const [AutofillHints.telephoneNumber],
                serverError: _fieldErrors['phone_number'],
                onChanged: (_) => _clear('phone_number'),
                validator: Validators.phone,
              ),
              const SizedBox(height: 16),
              AppTextField(
                label: 'المدينة',
                controller: _city,
                textInputAction: TextInputAction.next,
                autofillHints: const [AutofillHints.addressCity],
                serverError: _fieldErrors['city'],
                onChanged: (_) => _clear('city'),
                validator: Validators.required('أدخل مدينتك.'),
              ),
              const SizedBox(height: 16),
              PasswordField(
                label: 'كلمة المرور',
                controller: _password,
                isNew: true,
                helper: '8 أحرف على الأقل.',
                textInputAction: TextInputAction.next,
                serverError: _fieldErrors['password'],
                onChanged: (_) => _clear('password'),
                validator: Validators.password,
              ),
              const SizedBox(height: 16),
              PasswordField(
                label: 'تأكيد كلمة المرور',
                controller: _confirm,
                isNew: true,
                textInputAction: TextInputAction.done,
                onSubmitted: (_) => _submit(),
                validator: (value) => value != _password.text ? 'كلمتا المرور غير متطابقتين.' : null,
              ),
              const SizedBox(height: 24),
              BusyButton(label: 'إنشاء الحساب', busy: _busy, onPressed: _submit),
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text('لديك حساب بالفعل؟', style: context.text.bodyMedium),
                  TextButton(onPressed: () => context.go(loginPath), child: const Text('سجّل الدخول')),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
