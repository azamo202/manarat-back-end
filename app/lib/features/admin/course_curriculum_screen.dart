import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/api/api_client.dart';
import '../../core/api/api_exception.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/feedback.dart';
import '../../core/widgets/forms.dart';
import '../../core/widgets/layout.dart';
import '../../core/widgets/states.dart';
import '../../data/admin_api.dart';
import '../../data/providers.dart';
import '../../models/course.dart';
import 'admin_providers.dart';
import 'widgets/admin_widgets.dart';

/// Pulls the 11-character video id out of a YouTube link (or accepts a bare
/// id). Returns `null` when [input] is neither.
String? youtubeIdFrom(String input) {
  final text = input.trim();
  final bare = RegExp(r'^[A-Za-z0-9_-]{11}$');
  if (bare.hasMatch(text)) return text;
  final match = RegExp(
    r'(?:youtu\.be/|youtube(?:-nocookie)?\.com/(?:watch\?(?:.*&)?v=|embed/|shorts/|live/|v/))([A-Za-z0-9_-]{11})',
  ).firstMatch(text);
  return match?.group(1);
}

/// Curriculum editor of one course: lesson groups, lessons and their order.
class CourseCurriculumScreen extends ConsumerStatefulWidget {
  const CourseCurriculumScreen({super.key, required this.courseId});

  final int courseId;

  @override
  ConsumerState<CourseCurriculumScreen> createState() => _CourseCurriculumScreenState();
}

class _CourseCurriculumScreenState extends ConsumerState<CourseCurriculumScreen> {
  bool _busy = false;

  void _reload() {
    ref
      ..invalidate(adminCourseProvider(widget.courseId))
      ..invalidate(adminCoursesProvider)
      ..invalidate(adminStatsProvider)
      ..invalidate(courseProvider(widget.courseId))
      ..invalidate(coursesProvider);
  }

  /// Runs a server action with a page-level busy state and feedback.
  Future<void> _run(Future<String> Function(AdminApi api) action) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final message = await action(ref.read(adminApiProvider));
      if (!mounted) return;
      showMessage(context, message);
      _reload();
    } catch (error) {
      if (mounted) showError(context, error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _editGroup(Course course, [LessonGroup? group]) async {
    final message = await showAdminDialog<String>(
      context,
      maxWidth: 520,
      builder: (_) => _GroupForm(courseId: course.id, group: group),
    );
    if (message == null || !mounted) return;
    showMessage(context, message);
    _reload();
  }

  Future<void> _deleteGroup(LessonGroup group) async {
    final sure = await confirm(
      context,
      title: 'حذف المجموعة',
      message: 'ستُحذف مجموعة «${group.title}» فقط؛ دروسها تبقى وتنتقل إلى «دروس بلا مجموعة».',
      confirmLabel: 'حذف المجموعة',
      destructive: true,
    );
    if (sure) await _run((api) => api.deleteGroup(group.id));
  }

  Future<void> _editLesson(Course course, {Lesson? lesson, int? groupId}) async {
    final message = await showAdminDialog<String>(
      context,
      maxWidth: 560,
      builder: (_) => _LessonForm(course: course, lesson: lesson, initialGroupId: lesson?.groupId ?? groupId),
    );
    if (message == null || !mounted) return;
    showMessage(context, message);
    _reload();
  }

  Future<void> _deleteLesson(Lesson lesson) async {
    final sure = await confirm(
      context,
      title: 'حذف الدرس',
      message: 'سيُحذف «${lesson.title}» مع تقدّم الطلاب فيه وملاحظاتهم عليه. لا يمكن التراجع.',
      confirmLabel: 'حذف الدرس',
      destructive: true,
    );
    if (sure) await _run((api) => api.deleteLesson(lesson.id));
  }

  /// The whole course as ordered sections: every group, then the ungrouped
  /// lessons (group id `null`).
  List<({int? groupId, List<Lesson> lessons})> _sections(Course course) => [
        for (final group in course.groups) (groupId: group.id, lessons: [...group.lessons]),
        (groupId: null, lessons: [...course.ungroupedLessons]),
      ];

  Future<void> _saveOrder(Course course, List<({int? groupId, List<Lesson> lessons})> sections) => _run(
        (api) => api.reorderLessons(course.id, [
          for (final section in sections)
            for (final lesson in section.lessons) (id: lesson.id, groupId: section.groupId),
        ]),
      );

  Future<void> _move(Course course, Lesson lesson, int delta) async {
    final sections = _sections(course);
    final section = sections.firstWhere((s) => s.groupId == lesson.groupId);
    final index = section.lessons.indexWhere((l) => l.id == lesson.id);
    final target = index + delta;
    if (index == -1 || target < 0 || target >= section.lessons.length) return;
    final moved = section.lessons.removeAt(index);
    section.lessons.insert(target, moved);
    await _saveOrder(course, sections);
  }

  Future<void> _moveToGroup(Course course, Lesson lesson, int? groupId) async {
    if (lesson.groupId == groupId) return;
    final sections = _sections(course);
    for (final section in sections) {
      section.lessons.removeWhere((l) => l.id == lesson.id);
    }
    sections.firstWhere((s) => s.groupId == groupId).lessons.add(lesson);
    await _saveOrder(course, sections);
  }

  @override
  Widget build(BuildContext context) {
    final course = ref.watch(adminCourseProvider(widget.courseId));

    return PageScroll(
      onRefresh: () async {
        ref.invalidate(adminCourseProvider(widget.courseId));
        try {
          await ref.read(adminCourseProvider(widget.courseId).future);
        } catch (_) {
          // Shown by the error state.
        }
      },
      topPadding: 12,
      children: [
        BackLink(label: 'كل المقررات', onTap: () => context.go('/admin/courses')),
        AsyncView<Course>(
          value: course,
          onRetry: () => ref.invalidate(adminCourseProvider(widget.courseId)),
          data: _content,
        ),
      ],
    );
  }

  Widget _content(Course course) {
    final empty = course.groups.isEmpty && course.ungroupedLessons.isEmpty;
    final groupChoices = <(int?, String)>[
      for (final group in course.groups) (group.id, group.title),
      (null, 'بلا مجموعة'),
    ];

    Widget lessonsOf(List<Lesson> lessons, int offset) => Column(
          children: [
            for (var i = 0; i < lessons.length; i++)
              _LessonRow(
                number: offset + i + 1,
                lesson: lessons[i],
                enabled: !_busy,
                canMoveUp: i > 0,
                canMoveDown: i < lessons.length - 1,
                groupChoices: groupChoices,
                onMoveUp: () => _move(course, lessons[i], -1),
                onMoveDown: () => _move(course, lessons[i], 1),
                onMoveToGroup: (groupId) => _moveToGroup(course, lessons[i], groupId),
                onEdit: () => _editLesson(course, lesson: lessons[i]),
                onDelete: () => _deleteLesson(lessons[i]),
              ),
          ],
        );

    var offset = 0;
    final groupPanels = <Widget>[];
    for (final group in course.groups) {
      groupPanels.add(
        _GroupPanel(
          title: group.title,
          subtitle: group.lessons.isEmpty ? 'لا دروس في هذه المجموعة بعد' : Fmt.lessons(group.lessons.length),
          hasPdf: group.pdfUrl != null,
          enabled: !_busy,
          onAddLesson: () => _editLesson(course, groupId: group.id),
          onEdit: () => _editGroup(course, group),
          onDelete: () => _deleteGroup(group),
          child: lessonsOf(group.lessons, offset),
        ),
      );
      offset += group.lessons.length;
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PageHeader(
          title: course.title,
          subtitle: [
            course.lessonsCount == 0 ? 'بلا دروس' : Fmt.lessons(course.lessonsCount),
            if (course.totalDurationSeconds > 0) Fmt.duration(course.totalDurationSeconds),
            course.isActive ? 'ظاهر للطلاب' : 'مخفي عن الطلاب',
          ].join(' · '),
          actions: [
            OutlinedButton.icon(
              onPressed: _busy ? null : () => _editGroup(course),
              icon: const Icon(Icons.create_new_folder_outlined, size: 18),
              label: const Text('مجموعة جديدة'),
            ),
            FilledButton.icon(
              onPressed: _busy ? null : () => _editLesson(course),
              icon: const Icon(Icons.add_rounded, size: 20),
              label: const Text('درس جديد'),
            ),
          ],
        ),
        if (_busy) const Padding(padding: EdgeInsets.only(bottom: 12), child: LinearProgressIndicator(minHeight: 3)),
        const NoticeBanner(
          tone: Tone.neutral,
          message:
              'يدرس الطالب الدروس بهذا الترتيب: المجموعات من الأعلى إلى الأسفل ثم الدروس التي بلا مجموعة. ولا يُفتح الدرس حتى يُتمّ ما قبله.',
        ),
        const SizedBox(height: 16),
        if (empty)
          EmptyState(
            icon: Icons.playlist_add_rounded,
            title: 'لا توجد دروس بعد',
            message: 'أضف أول درس، ويمكنك تنظيم الدروس في مجموعات (وحدات) إن شئت.',
            actionLabel: 'درس جديد',
            onAction: () => _editLesson(course),
          )
        else ...[
          for (final panel in groupPanels) ...[panel, const SizedBox(height: 16)],
          if (course.ungroupedLessons.isNotEmpty || course.groups.isEmpty)
            _GroupPanel(
              title: course.groups.isEmpty ? 'الدروس' : 'دروس بلا مجموعة',
              subtitle: Fmt.lessons(course.ungroupedLessons.length),
              hasPdf: false,
              enabled: !_busy,
              onAddLesson: () => _editLesson(course),
              child: lessonsOf(course.ungroupedLessons, offset),
            ),
        ],
      ],
    );
  }
}

class _GroupPanel extends StatelessWidget {
  const _GroupPanel({
    required this.title,
    required this.subtitle,
    required this.hasPdf,
    required this.enabled,
    required this.onAddLesson,
    required this.child,
    this.onEdit,
    this.onDelete,
  });

  final String title;
  final String subtitle;
  final bool hasPdf;
  final bool enabled;
  final VoidCallback onAddLesson;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            color: colors.surfaceContainerLow,
            padding: const EdgeInsetsDirectional.fromSTEB(16, 10, 6, 10),
            child: Row(
              children: [
                Icon(Icons.folder_outlined, size: 20, color: colors.secondary),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title, style: context.text.titleMedium, maxLines: 2, overflow: TextOverflow.ellipsis),
                      Text(
                        hasPdf ? '$subtitle · مرفق PDF' : subtitle,
                        style: context.text.bodySmall,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'إضافة درس هنا',
                  onPressed: enabled ? onAddLesson : null,
                  icon: const Icon(Icons.add_circle_outline_rounded),
                ),
                if (onEdit != null)
                  IconButton(
                    tooltip: 'تعديل المجموعة',
                    onPressed: enabled ? onEdit : null,
                    icon: const Icon(Icons.edit_outlined),
                  ),
                if (onDelete != null)
                  IconButton(
                    tooltip: 'حذف المجموعة',
                    onPressed: enabled ? onDelete : null,
                    icon: Icon(Icons.delete_outline_rounded, color: enabled ? colors.error : null),
                  ),
              ],
            ),
          ),
          const Divider(),
          child,
        ],
      ),
    );
  }
}

class _LessonRow extends StatelessWidget {
  const _LessonRow({
    required this.number,
    required this.lesson,
    required this.enabled,
    required this.canMoveUp,
    required this.canMoveDown,
    required this.groupChoices,
    required this.onMoveUp,
    required this.onMoveDown,
    required this.onMoveToGroup,
    required this.onEdit,
    required this.onDelete,
  });

  final int number;
  final Lesson lesson;
  final bool enabled;
  final bool canMoveUp;
  final bool canMoveDown;
  final List<(int?, String)> groupChoices;
  final VoidCallback onMoveUp;
  final VoidCallback onMoveDown;
  final ValueChanged<int?> onMoveToGroup;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final otherGroups = groupChoices.where((choice) => choice.$1 != lesson.groupId).toList();

    return Container(
      decoration: BoxDecoration(border: Border(bottom: BorderSide(color: colors.outlineVariant.withValues(alpha: 0.6)))),
      padding: const EdgeInsetsDirectional.fromSTEB(16, 8, 4, 8),
      child: Row(
        children: [
          SizedBox(
            width: 28,
            child: Text(
              '$number',
              style: context.text.labelLarge?.copyWith(color: colors.onSurfaceVariant),
            ),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(lesson.title, style: context.text.titleSmall, maxLines: 2, overflow: TextOverflow.ellipsis),
                const SizedBox(height: 4),
                Wrap(
                  spacing: 10,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    MetaItem(Icons.schedule_rounded, Fmt.clock(lesson.durationSeconds)),
                    for (final quiz in lesson.quizzes)
                      ActionChip(
                        visualDensity: VisualDensity.compact,
                        avatar: const Icon(Icons.fact_check_outlined, size: 16),
                        label: Text(quiz.title, overflow: TextOverflow.ellipsis),
                        tooltip: 'فتح الاختبار',
                        onPressed: () => context.go('/admin/quizzes/${quiz.id}'),
                      ),
                  ],
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'تحريك لأعلى',
            visualDensity: VisualDensity.compact,
            onPressed: enabled && canMoveUp ? onMoveUp : null,
            icon: const Icon(Icons.arrow_upward_rounded, size: 20),
          ),
          IconButton(
            tooltip: 'تحريك لأسفل',
            visualDensity: VisualDensity.compact,
            onPressed: enabled && canMoveDown ? onMoveDown : null,
            icon: const Icon(Icons.arrow_downward_rounded, size: 20),
          ),
          PopupMenuButton<String>(
            tooltip: 'خيارات الدرس',
            enabled: enabled,
            onSelected: (value) {
              if (value == 'edit') {
                onEdit();
              } else if (value == 'delete') {
                onDelete();
              } else if (value.startsWith('group:')) {
                onMoveToGroup(int.tryParse(value.substring(6)));
              }
            },
            itemBuilder: (context) => [
              const PopupMenuItem(value: 'edit', child: Text('تعديل الدرس')),
              if (otherGroups.isNotEmpty) const PopupMenuDivider(),
              for (final (groupId, title) in otherGroups)
                PopupMenuItem(
                  value: 'group:${groupId ?? ''}',
                  child: Text(
                    groupId == null ? 'إخراج من المجموعة' : 'نقل إلى: $title',
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              const PopupMenuDivider(),
              PopupMenuItem(
                value: 'delete',
                child: Text('حذف الدرس', style: TextStyle(color: colors.error)),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Create / rename a lesson group. Pops with the success message.
class _GroupForm extends ConsumerStatefulWidget {
  const _GroupForm({required this.courseId, this.group});

  final int courseId;
  final LessonGroup? group;

  @override
  ConsumerState<_GroupForm> createState() => _GroupFormState();
}

class _GroupFormState extends ConsumerState<_GroupForm> {
  final _formKey = GlobalKey<FormState>();
  late final _title = TextEditingController(text: widget.group?.title ?? '');
  UploadFile? _pdf;
  bool _removePdf = false;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _title.dispose();
    super.dispose();
  }

  Future<void> _pick() async {
    try {
      final file = await pickUpload(extensions: pdfExtensions, maxMegabytes: 20);
      if (file == null || !mounted) return;
      setState(() {
        _pdf = file;
        _removePdf = false;
        _error = null;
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
    });
    try {
      final message = await ref.read(adminApiProvider).saveGroup(
            id: widget.group?.id,
            courseId: widget.courseId,
            title: _title.text.trim(),
            pdf: _pdf,
            deletePdf: _removePdf && _pdf == null,
          );
      if (mounted) Navigator.of(context).pop(message);
    } catch (error) {
      if (mounted) {
        setState(() {
          _error = ApiException.from(error).display;
          _busy = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return DialogFrame(
      title: widget.group == null ? 'مجموعة جديدة' : 'تعديل المجموعة',
      busy: _busy,
      actions: [
        TextButton(onPressed: _busy ? null : () => Navigator.of(context).pop(), child: const Text('إلغاء')),
        BusyButton(label: 'حفظ', busy: _busy, onPressed: _save),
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
              label: 'اسم المجموعة',
              controller: _title,
              hint: 'مثال: الوحدة الأولى',
              maxLength: 255,
              onSubmitted: (_) => _save(),
              validator: Validators.required('أدخل اسم المجموعة.'),
            ),
            const SizedBox(height: 16),
            FileField(
              label: 'مذكرة المجموعة (PDF)',
              icon: Icons.picture_as_pdf_outlined,
              helper: 'اختيارية — ملف PDF حتى 20 ميغابايت يظهر للطالب مع دروس المجموعة.',
              picked: _pdf,
              hasExisting: widget.group?.pdfUrl != null,
              removeExisting: _removePdf,
              onPick: _pick,
              onClearPicked: () => setState(() => _pdf = null),
              onToggleRemove: (value) => setState(() => _removePdf = value),
            ),
          ],
        ),
      ),
    );
  }
}

/// Create / edit a lesson. Pops with the success message.
class _LessonForm extends ConsumerStatefulWidget {
  const _LessonForm({required this.course, this.lesson, this.initialGroupId});

  final Course course;
  final Lesson? lesson;
  final int? initialGroupId;

  @override
  ConsumerState<_LessonForm> createState() => _LessonFormState();
}

class _LessonFormState extends ConsumerState<_LessonForm> {
  final _formKey = GlobalKey<FormState>();
  late final _title = TextEditingController(text: widget.lesson?.title ?? '');
  late final _youtube = TextEditingController(text: widget.lesson?.youtubeVideoId ?? '');
  late final _minutes = TextEditingController(
    text: widget.lesson == null ? '' : '${widget.lesson!.durationSeconds ~/ 60}',
  );
  late final _seconds = TextEditingController(
    text: widget.lesson == null ? '' : '${widget.lesson!.durationSeconds % 60}',
  );

  /// 0 stands for "no group" (drop-down values cannot be null).
  late int _groupId = widget.initialGroupId ?? 0;
  bool _busy = false;
  String? _error;
  Map<String, String> _fieldErrors = const {};

  @override
  void dispose() {
    _title.dispose();
    _youtube.dispose();
    _minutes.dispose();
    _seconds.dispose();
    super.dispose();
  }

  int get _duration => (int.tryParse(_minutes.text) ?? 0) * 60 + (int.tryParse(_seconds.text) ?? 0);

  Future<void> _save() async {
    if (_busy || !_formKey.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
      _fieldErrors = const {};
    });
    try {
      final message = await ref.read(adminApiProvider).saveLesson(
            id: widget.lesson?.id,
            courseId: widget.course.id,
            title: _title.text.trim(),
            youtube: youtubeIdFrom(_youtube.text) ?? _youtube.text.trim(),
            durationSeconds: _duration,
            groupId: _groupId == 0 ? null : _groupId,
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
    final groups = widget.course.groups;
    return DialogFrame(
      title: widget.lesson == null ? 'درس جديد' : 'تعديل الدرس',
      busy: _busy,
      actions: [
        TextButton(onPressed: _busy ? null : () => Navigator.of(context).pop(), child: const Text('إلغاء')),
        BusyButton(label: widget.lesson == null ? 'إضافة الدرس' : 'حفظ التعديلات', busy: _busy, onPressed: _save),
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
              label: 'عنوان الدرس',
              controller: _title,
              maxLength: 255,
              textInputAction: TextInputAction.next,
              serverError: _fieldErrors['title'],
              validator: Validators.required('أدخل عنوان الدرس.'),
            ),
            const SizedBox(height: 16),
            AppTextField(
              label: 'رابط فيديو يوتيوب',
              controller: _youtube,
              hint: 'https://www.youtube.com/watch?v=…',
              helper: 'الصق رابط الفيديو كاملاً أو معرّفه المكوّن من 11 حرفاً.',
              ltr: true,
              keyboardType: TextInputType.url,
              textInputAction: TextInputAction.next,
              serverError: _fieldErrors['youtube_video_id'],
              validator: (value) =>
                  youtubeIdFrom(value ?? '') == null ? 'رابط أو معرّف فيديو يوتيوب غير صحيح.' : null,
            ),
            const SizedBox(height: 16),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: AppTextField(
                    label: 'المدة: دقائق',
                    controller: _minutes,
                    hint: '0',
                    ltr: true,
                    maxLength: 4,
                    keyboardType: TextInputType.number,
                    inputFormatters: digitsOnly,
                    textInputAction: TextInputAction.next,
                    serverError: _fieldErrors['duration_in_seconds'],
                    validator: (_) {
                      if (_duration < 1) return 'أدخل مدة الفيديو.';
                      if (_duration > 86400) return 'المدة أطول من 24 ساعة.';
                      return null;
                    },
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: AppTextField(
                    label: 'ثوانٍ',
                    controller: _seconds,
                    hint: '0',
                    ltr: true,
                    maxLength: 2,
                    keyboardType: TextInputType.number,
                    inputFormatters: digitsOnly,
                    validator: (value) => (int.tryParse(value ?? '') ?? 0) > 59 ? 'من 0 إلى 59.' : null,
                  ),
                ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                'تُستخدم المدة لحساب نسبة المشاهدة التي يُعدّ بعدها الدرس مكتملاً، فأدخلها كما تظهر في يوتيوب.',
                style: context.text.bodySmall,
              ),
            ),
            if (groups.isNotEmpty) ...[
              const SizedBox(height: 16),
              AppDropdown<int>(
                label: 'المجموعة',
                value: _groupId,
                errorText: _fieldErrors['lesson_group_id'],
                items: [
                  (0, 'بلا مجموعة'),
                  for (final group in groups) (group.id, group.title),
                ],
                onChanged: (value) => setState(() => _groupId = value),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
