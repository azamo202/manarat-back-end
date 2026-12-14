import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/api/api_client.dart';
import '../../core/api/api_exception.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/brand.dart';
import '../../core/widgets/feedback.dart';
import '../../core/widgets/forms.dart';
import '../../core/widgets/layout.dart';
import '../../core/widgets/states.dart';
import '../../data/admin_api.dart';
import '../../data/providers.dart';
import '../../models/course.dart';
import 'admin_providers.dart';
import 'widgets/admin_widgets.dart';

const courseSections = [('homepage', 'الصفحة الرئيسية (برنامج مميّز)'), ('general', 'عام (قائمة المقررات فقط)')];

class AdminCoursesScreen extends ConsumerStatefulWidget {
  const AdminCoursesScreen({super.key});

  @override
  ConsumerState<AdminCoursesScreen> createState() => _AdminCoursesScreenState();
}

class _AdminCoursesScreenState extends ConsumerState<AdminCoursesScreen> {
  int? _deleting;

  void _reload() {
    ref
      ..invalidate(adminCoursesProvider)
      ..invalidate(adminStatsProvider)
      ..invalidate(coursesProvider);
  }

  Future<void> _edit([Course? course]) async {
    final message = await showAdminDialog<String>(context, builder: (_) => _CourseForm(course: course));
    if (message == null || !mounted) return;
    showMessage(context, message);
    _reload();
    if (course != null) ref.invalidate(adminCourseProvider(course.id));
  }

  Future<void> _delete(Course course) async {
    final sure = await confirm(
      context,
      title: 'حذف المقرر',
      message: 'سيُحذف «${course.title}» مع جميع مجموعاته ودروسه وتقدّم الطلاب فيه. لا يمكن التراجع عن هذا الإجراء.',
      confirmLabel: 'حذف نهائي',
      destructive: true,
    );
    if (!sure || !mounted) return;
    setState(() => _deleting = course.id);
    try {
      final message = await ref.read(adminApiProvider).deleteCourse(course.id);
      if (!mounted) return;
      showMessage(context, message);
      _reload();
    } catch (error) {
      if (mounted) showError(context, error);
    } finally {
      if (mounted) setState(() => _deleting = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final courses = ref.watch(adminCoursesProvider);

    return PageScroll(
      onRefresh: () async {
        ref.invalidate(adminCoursesProvider);
        try {
          await ref.read(adminCoursesProvider.future);
        } catch (_) {
          // Shown by the error state.
        }
      },
      children: [
        PageHeader(
          title: 'المقررات',
          subtitle: 'أنشئ المقررات ورتّب دروسها.',
          actions: [
            FilledButton.icon(
              onPressed: _edit,
              icon: const Icon(Icons.add_rounded, size: 20),
              label: const Text('مقرر جديد'),
            ),
          ],
        ),
        AsyncView<List<Course>>(
          value: courses,
          onRetry: () => ref.invalidate(adminCoursesProvider),
          data: (all) {
            if (all.isEmpty) {
              return EmptyState(
                icon: Icons.menu_book_outlined,
                title: 'لا توجد مقررات بعد',
                message: 'أنشئ أول مقرر ثم أضف إليه الدروس.',
                actionLabel: 'مقرر جديد',
                onAction: _edit,
              );
            }
            return ResponsiveGrid(
              minItemWidth: 300,
              maxColumns: 3,
              children: [
                for (final course in all)
                  _CourseTile(
                    course: course,
                    deleting: _deleting == course.id,
                    onEdit: () => _edit(course),
                    onDelete: () => _delete(course),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }
}

class _CourseTile extends StatelessWidget {
  const _CourseTile({required this.course, required this.deleting, required this.onEdit, required this.onDelete});

  final Course course;
  final bool deleting;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final details = [?course.teacher, ?course.level].join(' · ');
    return Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            onTap: () => context.go('/admin/courses/${course.id}'),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                CourseCover(title: course.title, imageUrl: course.coverUrl, seed: course.id, aspectRatio: 2.2),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(course.title, style: context.text.titleMedium, maxLines: 2, overflow: TextOverflow.ellipsis),
                      if (details.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(details, style: context.text.bodySmall, maxLines: 1, overflow: TextOverflow.ellipsis),
                      ],
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          StatusPill(
                            course.isActive ? 'ظاهر للطلاب' : 'مخفي',
                            tone: course.isActive ? Tone.success : Tone.neutral,
                            icon: course.isActive ? Icons.visibility_outlined : Icons.visibility_off_outlined,
                          ),
                          if (course.section == 'homepage') const StatusPill('في الرئيسية', tone: Tone.info),
                          MetaItem(
                            Icons.play_circle_outline_rounded,
                            course.lessonsCount == 0 ? 'بلا دروس' : Fmt.lessons(course.lessonsCount),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 4, 8, 8),
            child: Row(
              children: [
                Expanded(
                  child: Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: TextButton.icon(
                      onPressed: () => context.go('/admin/courses/${course.id}'),
                      icon: const Icon(Icons.format_list_numbered_rtl_rounded, size: 18),
                      label: const Text('الدروس والمنهج'),
                    ),
                  ),
                ),
                IconButton(tooltip: 'تعديل بيانات المقرر', onPressed: onEdit, icon: const Icon(Icons.edit_outlined)),
                if (deleting)
                  const Padding(
                    padding: EdgeInsets.all(12),
                    child: SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2.4)),
                  )
                else
                  IconButton(
                    tooltip: 'حذف المقرر',
                    onPressed: onDelete,
                    icon: Icon(Icons.delete_outline_rounded, color: context.colors.error),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Create / edit form of a course. Pops with the server's success message.
class _CourseForm extends ConsumerStatefulWidget {
  const _CourseForm({this.course});

  final Course? course;

  @override
  ConsumerState<_CourseForm> createState() => _CourseFormState();
}

class _CourseFormState extends ConsumerState<_CourseForm> {
  final _formKey = GlobalKey<FormState>();
  late final _title = TextEditingController(text: widget.course?.title ?? '');
  late final _description = TextEditingController(text: widget.course?.description ?? '');
  late final _teacher = TextEditingController(text: widget.course?.teacher ?? '');
  late final _level = TextEditingController(text: widget.course?.level ?? '');
  late String _section = widget.course?.section == 'general' ? 'general' : 'homepage';
  late bool _active = widget.course?.isActive ?? true;

  UploadFile? _cover;
  UploadFile? _plan;
  bool _removeCover = false;
  bool _removePlan = false;

  bool _busy = false;
  String? _error;
  Map<String, String> _fieldErrors = const {};

  @override
  void dispose() {
    _title.dispose();
    _description.dispose();
    _teacher.dispose();
    _level.dispose();
    super.dispose();
  }

  Future<void> _pick({required bool cover}) async {
    try {
      final file = await pickUpload(
        extensions: cover ? imageExtensions : pdfExtensions,
        maxMegabytes: cover ? 4 : 20,
      );
      if (file == null || !mounted) return;
      setState(() {
        _error = null;
        if (cover) {
          _cover = file;
          _removeCover = false;
        } else {
          _plan = file;
          _removePlan = false;
        }
      });
    } catch (error) {
      if (mounted) setState(() => _error = fileProblemText(error));
    }
  }

  Future<void> _save() async {
    if (_busy || !_formKey.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
      _fieldErrors = const {};
    });
    try {
      final message = await ref.read(adminApiProvider).saveCourse(
            id: widget.course?.id,
            title: _title.text.trim(),
            description: _description.text.trim(),
            teacher: _teacher.text.trim(),
            level: _level.text.trim(),
            section: _section,
            isActive: _active,
            cover: _cover,
            plan: _plan,
            deleteCover: _removeCover && _cover == null,
            deletePlan: _removePlan && _plan == null,
          );
      if (mounted) Navigator.of(context).pop(message);
    } catch (error) {
      final failure = ApiException.from(error);
      if (mounted) {
        setState(() {
          _fieldErrors = failure.fieldErrors;
          _error = failure.display;
          _busy = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final course = widget.course;
    return DialogFrame(
      title: course == null ? 'مقرر جديد' : 'تعديل المقرر',
      busy: _busy,
      actions: [
        TextButton(onPressed: _busy ? null : () => Navigator.of(context).pop(), child: const Text('إلغاء')),
        BusyButton(label: course == null ? 'إنشاء المقرر' : 'حفظ التعديلات', busy: _busy, onPressed: _save),
      ],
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
              label: 'عنوان المقرر',
              controller: _title,
              maxLength: 255,
              textInputAction: TextInputAction.next,
              serverError: _fieldErrors['title'],
              validator: Validators.required('أدخل عنوان المقرر.'),
            ),
            const SizedBox(height: 16),
            AppTextField(
              label: 'الوصف',
              controller: _description,
              hint: 'نبذة قصيرة تظهر في صفحة المقرر.',
              maxLines: 5,
              minLines: 3,
              maxLength: 5000,
              serverError: _fieldErrors['description'],
            ),
            const SizedBox(height: 16),
            AppTextField(
              label: 'المعلّم',
              controller: _teacher,
              maxLength: 255,
              textInputAction: TextInputAction.next,
              serverError: _fieldErrors['teacher'],
            ),
            const SizedBox(height: 16),
            AppTextField(
              label: 'المستوى',
              controller: _level,
              hint: 'مثال: مبتدئ',
              maxLength: 100,
              serverError: _fieldErrors['level'],
            ),
            const SizedBox(height: 16),
            AppDropdown<String>(
              label: 'مكان الظهور',
              value: _section,
              items: courseSections,
              onChanged: (value) => setState(() => _section = value),
            ),
            const SizedBox(height: 8),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: _active,
              onChanged: (value) => setState(() => _active = value),
              title: const Text('ظاهر للطلاب'),
              subtitle: const Text('المقرر المخفي لا يظهر في الموقع ولا يمكن فتح دروسه.'),
            ),
            const SizedBox(height: 12),
            FileField(
              label: 'صورة الغلاف',
              icon: Icons.image_outlined,
              helper: 'اختيارية — JPG أو PNG أو WebP حتى 4 ميغابايت.',
              picked: _cover,
              hasExisting: course?.coverUrl != null,
              removeExisting: _removeCover,
              onPick: () => _pick(cover: true),
              onClearPicked: () => setState(() => _cover = null),
              onToggleRemove: (value) => setState(() => _removeCover = value),
            ),
            if (_fieldErrors['cover_image'] != null) _FieldError(_fieldErrors['cover_image']!),
            const SizedBox(height: 16),
            FileField(
              label: 'خطة المقرر (PDF)',
              icon: Icons.picture_as_pdf_outlined,
              helper: 'اختيارية — ملف PDF حتى 20 ميغابايت يستطيع الطالب تنزيله.',
              picked: _plan,
              hasExisting: course?.planUrl != null,
              removeExisting: _removePlan,
              onPick: () => _pick(cover: false),
              onClearPicked: () => setState(() => _plan = null),
              onToggleRemove: (value) => setState(() => _removePlan = value),
            ),
            if (_fieldErrors['plan_file'] != null) _FieldError(_fieldErrors['plan_file']!),
          ],
        ),
      ),
    );
  }
}

class _FieldError extends StatelessWidget {
  const _FieldError(this.message);

  final String message;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Text(message, style: context.text.bodySmall?.copyWith(color: context.colors.error)),
    );
  }
}
