import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app.dart';
import '../../core/api/api_exception.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/feedback.dart';
import '../../core/widgets/forms.dart';
import '../../core/widgets/layout.dart';
import '../../models/user.dart';
import '../auth/auth_controller.dart';
import '../home/student_shell.dart';

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authProvider.select((auth) => auth.user));
    if (user == null) return const SizedBox.shrink();
    final mode = ref.watch(themeModeProvider);

    return PageScroll(
      maxWidth: 760,
      children: [
        const PageHeader(title: 'حسابي'),
        Panel(
          child: Row(
            children: [
              UserAvatar(user: user, radius: 30),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(user.fullName, style: context.text.titleLarge),
                    Text(user.email, style: context.text.bodySmall, textDirection: TextDirection.ltr),
                    if (user.createdAt != null)
                      Text('عضو منذ ${Fmt.date(user.createdAt)}', style: context.text.bodySmall),
                  ],
                ),
              ),
              if (user.isAdmin) const StatusPill('مدير', tone: Tone.info, icon: Icons.verified_user_outlined),
            ],
          ),
        ),
        const SizedBox(height: 24),
        const SectionTitle('البيانات الشخصية'),
        // Re-created when the stored profile changes so the fields follow it.
        _ProfileForm(key: ValueKey('${user.fullName}|${user.phoneNumber}|${user.city}'), user: user),
        const SizedBox(height: 24),
        const SectionTitle('كلمة المرور'),
        const _PasswordForm(),
        const SizedBox(height: 24),
        const SectionTitle('المظهر'),
        Panel(
          child: SizedBox(
            width: double.infinity,
            child: SegmentedButton<ThemeMode>(
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(value: ThemeMode.system, label: Text('تلقائي'), icon: Icon(Icons.brightness_auto_outlined)),
                ButtonSegment(value: ThemeMode.light, label: Text('فاتح'), icon: Icon(Icons.light_mode_outlined)),
                ButtonSegment(value: ThemeMode.dark, label: Text('داكن'), icon: Icon(Icons.dark_mode_outlined)),
              ],
              selected: {mode},
              onSelectionChanged: (selection) => ref.read(themeModeProvider.notifier).set(selection.first),
            ),
          ),
        ),
        const SizedBox(height: 24),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              foregroundColor: context.colors.error,
              side: BorderSide(color: context.colors.error.withValues(alpha: 0.5)),
            ),
            onPressed: () async {
              final sure = await confirm(
                context,
                title: 'تسجيل الخروج',
                message: 'هل تريد تسجيل الخروج من حسابك؟',
                confirmLabel: 'خروج',
              );
              if (sure) await ref.read(authProvider.notifier).logout();
            },
            icon: const Icon(Icons.logout_rounded, size: 18),
            label: const Text('تسجيل الخروج'),
          ),
        ),
      ],
    );
  }
}

class _ProfileForm extends ConsumerStatefulWidget {
  const _ProfileForm({super.key, required this.user});

  final AppUser user;

  @override
  ConsumerState<_ProfileForm> createState() => _ProfileFormState();
}

class _ProfileFormState extends ConsumerState<_ProfileForm> {
  final _formKey = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.user.fullName);
  late final _phone = TextEditingController(text: widget.user.phoneNumber);
  late final _city = TextEditingController(text: widget.user.city);
  bool _busy = false;
  Map<String, String> _errors = const {};

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _city.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_busy || !_formKey.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _errors = const {};
    });
    try {
      final message = await ref
          .read(authProvider.notifier)
          .updateProfile(fullName: _name.text, phoneNumber: _phone.text, city: _city.text);
      if (mounted) showMessage(context, message);
    } catch (error) {
      final failure = ApiException.from(error);
      if (mounted) {
        setState(() => _errors = failure.fieldErrors);
        if (failure.fieldErrors.isEmpty) showError(context, failure);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Panel(
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AppTextField(
              label: 'الاسم الكامل',
              controller: _name,
              serverError: _errors['full_name'],
              validator: Validators.minLength(3, 'أدخل اسمك الكامل (3 أحرف على الأقل).'),
            ),
            const SizedBox(height: 16),
            AppTextField(
              label: 'رقم الجوال',
              controller: _phone,
              ltr: true,
              keyboardType: TextInputType.phone,
              serverError: _errors['phone_number'],
              validator: Validators.phone,
            ),
            const SizedBox(height: 16),
            AppTextField(
              label: 'المدينة',
              controller: _city,
              serverError: _errors['city'],
              validator: Validators.required('أدخل مدينتك.'),
            ),
            const SizedBox(height: 20),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: BusyButton(label: 'حفظ التغييرات', busy: _busy, onPressed: _save),
            ),
          ],
        ),
      ),
    );
  }
}

class _PasswordForm extends ConsumerStatefulWidget {
  const _PasswordForm();

  @override
  ConsumerState<_PasswordForm> createState() => _PasswordFormState();
}

class _PasswordFormState extends ConsumerState<_PasswordForm> {
  final _formKey = GlobalKey<FormState>();
  final _current = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  bool _busy = false;
  Map<String, String> _errors = const {};

  @override
  void dispose() {
    _current.dispose();
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_busy || !_formKey.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _errors = const {};
    });
    try {
      final message = await ref.read(authProvider.notifier).updatePassword(
            current: _current.text,
            password: _password.text,
            confirmation: _confirm.text,
          );
      if (!mounted) return;
      _current.clear();
      _password.clear();
      _confirm.clear();
      showMessage(context, message);
    } catch (error) {
      final failure = ApiException.from(error);
      if (mounted) {
        setState(() => _errors = failure.fieldErrors);
        if (failure.fieldErrors.isEmpty) showError(context, failure);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Panel(
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            PasswordField(
              label: 'كلمة المرور الحالية',
              controller: _current,
              serverError: _errors['current_password'],
              validator: Validators.required('أدخل كلمة المرور الحالية.'),
            ),
            const SizedBox(height: 16),
            PasswordField(
              label: 'كلمة المرور الجديدة',
              controller: _password,
              isNew: true,
              helper: '8 أحرف على الأقل. سيُسجَّل خروجك من الأجهزة الأخرى.',
              serverError: _errors['password'],
              validator: Validators.password,
            ),
            const SizedBox(height: 16),
            PasswordField(
              label: 'تأكيد كلمة المرور الجديدة',
              controller: _confirm,
              isNew: true,
              validator: (value) => value != _password.text ? 'كلمتا المرور غير متطابقتين.' : null,
            ),
            const SizedBox(height: 20),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: BusyButton(label: 'تغيير كلمة المرور', busy: _busy, onPressed: _save),
            ),
          ],
        ),
      ),
    );
  }
}
