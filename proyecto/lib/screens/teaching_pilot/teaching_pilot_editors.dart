part of 'teaching_pilot_app.dart';

typedef _Read = Future<PilotJson> Function(String path,
    {String method, PilotJson? body, String? cursor});

class _Editor extends StatefulWidget {
  final Widget Function(
      bool busy, Future<void> Function(Future<void> Function()) run) fields;
  const _Editor({required this.fields});

  @override
  State<_Editor> createState() => _EditorState();
}

class _EditorState extends State<_Editor> {
  bool _busy = false;
  Object? _error;

  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action();
    } catch (error) {
      if (mounted) setState(() => _error = error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) =>
      Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (_busy)
          const Padding(
              padding: EdgeInsets.only(bottom: 8),
              child: LinearProgressIndicator(semanticsLabel: 'Guardando')),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Semantics(
                liveRegion: true,
                child: Text(_message(_error!),
                    style: const TextStyle(
                        color: AppColors.error, fontWeight: FontWeight.w600))),
          ),
        widget.fields(_busy, _run),
      ]);
}

/// Tarjeta con el mismo lenguaje visual que profile_screen.dart
/// (`context.cardColor`, borde sutil, esquinas redondeadas).
Widget _card(BuildContext context, Widget child, {EdgeInsets? padding}) =>
    Container(
      padding: padding ?? const EdgeInsets.all(16),
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: context.cardColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: context.borderColor.withValues(alpha: 0.45)),
      ),
      child: child,
    );

/// Fila con icono teñido, igual al patron de `_buildActionTile` en
/// profile_screen.dart.
Widget _iconRow(BuildContext context,
        {required IconData icon,
        required String title,
        String? subtitle,
        Widget? trailing}) =>
    Row(children: [
      Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: AppColors.primary.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Icon(icon, color: AppColors.primary, size: 20),
      ),
      const SizedBox(width: 12),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title,
                style: TextStyle(
                    fontWeight: FontWeight.w600, color: context.textPrimary)),
            if (subtitle != null)
              Text(subtitle,
                  style: TextStyle(fontSize: 12, color: context.textSecondary)),
          ],
        ),
      ),
      if (trailing != null) trailing,
    ]);

Widget _select(String label, String value, Map<String, String> items,
        ValueChanged<String>? onChange) =>
    DropdownButtonFormField<String>(
      isExpanded: true,
      initialValue: value,
      decoration: InputDecoration(labelText: label),
      items: [
        for (final entry in items.entries)
          DropdownMenuItem(
              value: entry.key,
              child: Text(entry.value, overflow: TextOverflow.ellipsis))
      ],
      onChanged: onChange == null
          ? null
          : (value) {
              if (value != null) onChange(value);
            },
    );

class _AccountEditor extends StatefulWidget {
  final PilotJson row;
  final _Write write;
  final VoidCallback saved;
  const _AccountEditor(
      {required this.row, required this.write, required this.saved});
  @override
  State<_AccountEditor> createState() => _AccountEditorState();
}

class _AccountEditorState extends State<_AccountEditor> {
  late String _role = widget.row['role'] as String;
  late String _status = widget.row['status'] as String;

  @override
  Widget build(BuildContext context) => _Editor(
      fields: (busy, run) => _card(
          context,
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Editar cuenta · ${widget.row['id']}',
                  style: TextStyle(
                      fontWeight: FontWeight.w600, color: context.textPrimary)),
              const SizedBox(height: 12),
              _select(
                  'Rol',
                  _role,
                  const {
                    'student': 'Estudiante',
                    'teacher': 'Profesor',
                    'admin': 'Administrador'
                  },
                  busy ? null : (v) => setState(() => _role = v)),
              const SizedBox(height: 12),
              _select(
                  'Estado',
                  _status,
                  const {'active': 'Activa', 'inactive': 'Inactiva'},
                  busy ? null : (v) => setState(() => _status = v)),
              const SizedBox(height: 16),
              FilledButton(
                  onPressed: busy
                      ? null
                      : () => run(() async {
                            await widget.write(
                                '/admin/accounts/${widget.row['id']}',
                                'PATCH', {
                              'version': widget.row['version'],
                              'role': _role,
                              'status': _status
                            });
                            if (mounted) widget.saved();
                          }),
                  child: const Text('Guardar cuenta')),
            ],
          )));
}

Future<List<PilotJson>> _collect(_Read request, String path) async {
  final rows = <PilotJson>[];
  String? cursor;
  final seen = <String>{};
  do {
    final page = await request(path, cursor: cursor);
    rows.addAll((page['data'] as List).cast<PilotJson>());
    cursor = page['nextCursor'] as String?;
    if (cursor != null && !seen.add(cursor)) {
      throw const BackendFailure(BackendFailureKind.invalidResponse);
    }
  } while (cursor != null);
  return rows;
}

class _GroupEditor extends StatefulWidget {
  final PilotJson? row;
  final _Write write;
  final _Read request;
  final VoidCallback saved;
  const _GroupEditor(
      {this.row,
      required this.write,
      required this.request,
      required this.saved});
  @override
  State<_GroupEditor> createState() => _GroupEditorState();
}

class _GroupEditorState extends State<_GroupEditor> {
  late final _name =
      TextEditingController(text: widget.row?['name'] as String?);
  late String _teacher = widget.row?['teacherId'] as String? ?? '';
  late final _members =
      Set<String>.from(widget.row?['studentIds'] as List? ?? []);
  late bool _active = widget.row?['active'] as bool? ?? true;
  late var _accounts = _collect(widget.request, '/admin/accounts');

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FutureBuilder(
        future: _accounts,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return ErrorState(
                message: _message(snapshot.error!),
                onRetry: () => setState(() =>
                    _accounts = _collect(widget.request, '/admin/accounts')));
          }
          if (!snapshot.hasData) {
            return const Center(child: LoadingMascot());
          }
          final rows = snapshot.data!;
          final teachers = {
            '': 'Selecciona un profesor',
            for (final r in rows)
              if (r['role'] == 'teacher' && r['status'] == 'active')
                r['id'] as String: r['id'] as String
          };
          if (_teacher.isNotEmpty && !teachers.containsKey(_teacher)) {
            teachers[_teacher] = 'Responsable no disponible';
          }
          final students = {
            for (final r in rows)
              if (r['role'] == 'student' && r['status'] == 'active' ||
                  _members.contains(r['id']))
                r['id'] as String: r
          };
          return _Editor(
              fields: (busy, run) => Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _card(
                            context,
                            Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  TextField(
                                      controller: _name,
                                      enabled: !busy,
                                      maxLength: 80,
                                      decoration: const InputDecoration(
                                          labelText: 'Nombre del grupo')),
                                  const SizedBox(height: 12),
                                  _select(
                                      'Profesor responsable',
                                      _teacher,
                                      teachers,
                                      busy
                                          ? null
                                          : (v) =>
                                              setState(() => _teacher = v)),
                                  SwitchListTile(
                                      contentPadding: EdgeInsets.zero,
                                      title: Text('Grupo activo',
                                          style: TextStyle(
                                              color: context.textPrimary)),
                                      value: _active,
                                      onChanged: busy
                                          ? null
                                          : (v) => setState(() => _active = v)),
                                ])),
                        Text('Estudiantes',
                            style: TextStyle(
                                fontWeight: FontWeight.w600,
                                color: context.textPrimary)),
                        const SizedBox(height: 8),
                        if (students.isEmpty)
                          const EmptyState(
                              title: 'Sin estudiantes',
                              subtitle: 'No hay estudiantes disponibles.',
                              icon: Icons.people_outline),
                        for (final s in students.entries)
                          _card(
                              context,
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 12, vertical: 4),
                              CheckboxListTile(
                                contentPadding: EdgeInsets.zero,
                                title: Text(s.key,
                                    style:
                                        TextStyle(color: context.textPrimary)),
                                subtitle: s.value['status'] == 'active' &&
                                        s.value['role'] == 'student'
                                    ? null
                                    : Text('Ya no está disponible',
                                        style: TextStyle(
                                            color: context.textSecondary)),
                                value: _members.contains(s.key),
                                onChanged: busy
                                    ? null
                                    : (checked) => setState(() {
                                          if (checked == true) {
                                            _members.add(s.key);
                                          } else {
                                            _members.remove(s.key);
                                          }
                                        }),
                              )),
                        const SizedBox(height: 8),
                        FilledButton(
                            onPressed: busy
                                ? null
                                : () => run(() async {
                                      if (_teacher.isEmpty ||
                                          _name.text.trim().isEmpty ||
                                          _members.length > 50) {
                                        throw 'Indica nombre, profesor y hasta 50 estudiantes.';
                                      }
                                      final id = widget.row?['id'];
                                      await widget.write(
                                          id == null
                                              ? '/admin/groups'
                                              : '/admin/groups/$id',
                                          id == null ? 'POST' : 'PUT',
                                          {
                                            'version':
                                                widget.row?['version'] ?? 0,
                                            'name': _name.text.trim(),
                                            'teacherId': _teacher,
                                            'studentIds': _members.toList(),
                                            'active': _active
                                          });
                                      if (mounted) widget.saved();
                                    }),
                            child: const Text('Guardar grupo')),
                      ]));
        },
      );
}

class _SubmissionEditor extends StatefulWidget {
  final PilotJson row;
  final _Read request;
  final _Write write;
  const _SubmissionEditor(
      {required this.row, required this.request, required this.write});
  @override
  State<_SubmissionEditor> createState() => _SubmissionEditorState();
}

class _SubmissionEditorState extends State<_SubmissionEditor> {
  final _answers = <String, String>{};
  int _current = 0;
  PilotJson? _receipt;
  String get _path => '/student/assignments/${widget.row['id']}/submission';
  late var _existing = _load();

  Future<PilotJson?> _load() async {
    try {
      return (await widget.request(_path))['data'] as PilotJson;
    } on PilotHttpError catch (error) {
      if (error.status == 404) {
        await widget.request('/student/assignments/${widget.row['id']}');
        return null;
      }
      rethrow;
    }
  }

  @override
  Widget build(BuildContext context) => FutureBuilder(
        future: _existing,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return ErrorState(
                message: _message(snapshot.error!),
                onRetry: () => setState(() => _existing = _load()));
          }
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: LoadingMascot());
          }
          final result = _receipt ?? snapshot.data;
          if (result != null) return _result(context, result);
          final questions = (widget.row['questions'] as List).cast<PilotJson>();
          if (questions.isEmpty) {
            return const EmptyState(
                title: 'Sin preguntas',
                subtitle: 'Esta evaluación no tiene preguntas.',
                icon: Icons.inbox_outlined);
          }
          return _Editor(
              fields: (busy, run) => _question(context, questions, busy, run));
        },
      );

  /// Una pregunta por pantalla, con el mismo formato que las lecciones.
  Widget _question(BuildContext context, List<PilotJson> questions, bool busy,
      Future<void> Function(Future<void> Function()) run) {
    final text = Theme.of(context).textTheme;
    final index = _current.clamp(0, questions.length - 1);
    final q = questions[index];
    final id = q['id'] as String;
    final image = q['image'] as String?;
    final last = index == questions.length - 1;
    final options = (q['options'] as List).cast<PilotJson>();

    Future<void> submit() => run(() async {
          final result = await widget.write(_path, 'PUT', {
            'answers': [
              for (final a in _answers.entries)
                {'questionId': a.key, 'optionId': a.value},
            ]
          });
          if (mounted) setState(() => _receipt = result['data'] as PilotJson);
        });

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(widget.row['title'] as String, style: text.titleLarge),
      const SizedBox(height: AppSpacing.sm),
      ApuProgressBar(value: _answers.length / questions.length),
      const SizedBox(height: AppSpacing.lg),
      Text(
          'Pregunta ${index + 1} de ${questions.length} · '
          'Elige la respuesta correcta',
          style: text.labelMedium?.copyWith(color: context.primaryAction)),
      const SizedBox(height: AppSpacing.xs),
      Text(q['prompt'] as String, style: text.headlineMedium),
      if (image != null && image.isNotEmpty) ...[
        const SizedBox(height: AppSpacing.lg),
        Center(
          child: Container(
            width: 148,
            height: 148,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: context.subtleBg,
              borderRadius: BorderRadius.circular(AppRadii.xl),
              border: Border.all(color: context.borderColor),
            ),
            child: Text(image, style: const TextStyle(fontSize: 84)),
          ),
        ),
      ],
      const SizedBox(height: AppSpacing.xl),
      for (final o in options)
        _option(context, o['text'] as String,
            selected: _answers[id] == o['id'],
            onTap: busy
                ? null
                : () {
                    HapticFeedback.selectionClick();
                    setState(() => _answers[id] = o['id'] as String);
                  }),
      const SizedBox(height: AppSpacing.md),
      Row(children: [
        if (index > 0) ...[
          OutlinedButton.icon(
              onPressed: busy ? null : () => setState(() => _current--),
              icon: const Icon(Icons.arrow_back_rounded),
              label: const Text('Anterior')),
          const SizedBox(width: AppSpacing.md),
        ],
        Expanded(
          child: SizedBox(
            height: 50,
            child: Button3D(
              text: last ? 'Entregar evaluación' : 'Siguiente',
              color: AppColors.primary,
              isLoading: busy,
              onPressed: busy
                  ? null
                  : last
                      ? (_answers.length == questions.length ? submit : null)
                      : (_answers.containsKey(id)
                          ? () => setState(() => _current++)
                          : null),
            ),
          ),
        ),
      ]),
      if (last && _answers.length < questions.length) ...[
        const SizedBox(height: AppSpacing.sm),
        Text('Responde todas las preguntas para entregar.',
            textAlign: TextAlign.center, style: text.bodySmall),
      ],
    ]);
  }

  Widget _option(BuildContext context, String label,
      {required bool selected, VoidCallback? onTap}) {
    final border = selected ? AppColors.brand : context.borderColor;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.md),
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: AppMotion.stateChange,
          padding: const EdgeInsets.all(AppSpacing.md),
          decoration: BoxDecoration(
            color: selected ? context.selectedBg : context.cardColor,
            borderRadius: BorderRadius.circular(AppRadii.md),
            border: Border.all(color: border, width: 1.5),
            boxShadow: [
              BoxShadow(
                  color:
                      context.isDark ? border.withValues(alpha: 0.4) : border,
                  offset: const Offset(0, 2))
            ],
          ),
          child: Row(children: [
            GestureDetector(
              onTap: () => PronunciationService().speak(label),
              child: Container(
                padding: const EdgeInsets.all(6),
                margin: const EdgeInsets.only(right: 10),
                decoration: BoxDecoration(
                    color: context.selectedBg, shape: BoxShape.circle),
                child: Icon(Icons.volume_up_rounded,
                    color: context.primaryAction, size: 20),
              ),
            ),
            Expanded(
              child: Text(label,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      color: selected
                          ? context.primaryAction
                          : context.textPrimary)),
            ),
            if (selected)
              const Icon(Icons.check_circle_rounded, color: AppColors.brand),
          ]),
        ),
      ),
    );
  }

  /// Resultado con la misma celebración que al terminar una lección.
  Widget _result(BuildContext context, PilotJson result) {
    final correct = result['correct'] as int? ?? 0;
    final total = result['total'] as int? ?? 0;
    final ratio = total == 0 ? 0.0 : correct / total;
    final (title, color) = ratio == 1
        ? ('¡Perfecto! Allinmi', AppColors.success)
        : ratio >= 0.6
            ? ('¡Buen trabajo!', AppColors.brand)
            : ('Sigue practicando', AppColors.warning);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const SizedBox(height: AppSpacing.md),
      const Center(child: ApuMascot(size: 112)),
      const SizedBox(height: AppSpacing.md),
      Text(title,
          textAlign: TextAlign.center,
          style: Theme.of(context)
              .textTheme
              .headlineMedium
              ?.copyWith(color: color)),
      const SizedBox(height: AppSpacing.sm),
      Text('${(ratio * 100).round()}% de aciertos',
          textAlign: TextAlign.center,
          style: AppFonts.monoMd.copyWith(fontSize: 18, color: color)),
      const SizedBox(height: AppSpacing.md),
      ApuProgressBar(value: ratio),
      const SizedBox(height: AppSpacing.lg),
      _card(
          context,
          _iconRow(context,
              icon: Icons.check_circle_outline,
              title: 'Resultado: $correct/$total',
              subtitle: 'Entrega confirmada. Esta evaluación no otorga XP.')),
    ]);
  }
}

class _ContentEditor extends StatefulWidget {
  final PilotJson? row;
  final _Write write;
  final _Read request;
  final VoidCallback saved;
  const _ContentEditor(
      {this.row,
      required this.write,
      required this.request,
      required this.saved});
  @override
  State<_ContentEditor> createState() => _ContentEditorState();
}

class _ContentEditorState extends State<_ContentEditor> {
  late final _title =
      TextEditingController(text: widget.row?['title'] as String?);
  late final _position =
      TextEditingController(text: '${widget.row?['position'] ?? 0}');
  late final _elements =
      (widget.row?['elements'] as List? ?? []).cast<PilotJson>().toList();
  late String _kind = widget.row?['kind'] as String? ?? 'lesson';
  bool _assigning = false;
  bool _dirty = false;
  String get _path => '/teacher/content/${widget.row?['id']}';

  @override
  void dispose() {
    _title.dispose();
    _position.dispose();
    super.dispose();
  }

  void _move(int index, int delta) => setState(() {
        _elements.insert(index + delta, _elements.removeAt(index));
        _dirty = true;
      });

  Future<void> _element(String kind, [int? index]) async {
    final next = await showDialog<PilotJson>(
        context: context,
        useRootNavigator: false,
        builder: (_) => _ElementDialog(
            kind: kind, element: index == null ? null : _elements[index]));
    if (!mounted || next == null) return;
    setState(() {
      if (index == null) {
        _elements.add(next);
      } else {
        _elements[index] = next;
      }
      _dirty = true;
    });
  }

  Future<void> _fromCourse() async {
    final picked = await showDialog<List<PilotJson>>(
        context: context,
        useRootNavigator: false,
        builder: (_) =>
            _CourseQuestionPicker(remaining: 30 - _elements.length));
    if (!mounted || picked == null || picked.isEmpty) return;
    setState(() {
      _elements.addAll(picked.take(30 - _elements.length));
      _dirty = true;
    });
  }

  Future<bool> _confirm(String action) async =>
      await showDialog<bool>(
          context: context,
          useRootNavigator: false,
          builder: (context) => AlertDialog(
                title: Text(action == 'publish'
                    ? '¿Publicar esta revisión?'
                    : '¿Archivar este contenido?'),
                content: Text(action == 'publish'
                    ? 'Se publicará el borrador guardado, sin modificar el catálogo normal.'
                    : 'No podrás editarlo ni crear nuevas asignaciones. Se conservará su historial.'),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(context),
                      child: const Text('Cancelar')),
                  FilledButton(
                      onPressed: () => Navigator.pop(context, true),
                      child: const Text('Confirmar')),
                ],
              )) ??
      false;

  @override
  Widget build(BuildContext context) {
    final row = widget.row;
    final archived = row?['archived'] == true;
    if (_assigning) {
      return _AssignmentEditor(
        revision: row!['publishedRevisionId'] as String,
        write: widget.write,
        request: widget.request,
        saved: widget.saved,
      );
    }
    return _Editor(fields: (busy, run) {
      final editable = !busy && !archived;
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        _card(
            context,
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text(archived ? 'Contenido archivado' : 'Borrador docente',
                  style: TextStyle(
                      fontWeight: FontWeight.w600, color: context.textPrimary)),
              const SizedBox(height: 12),
              _select(
                  'Tipo',
                  _kind,
                  const {'lesson': 'Lección', 'evaluation': 'Evaluación'},
                  row != null || !editable || _elements.isNotEmpty
                      ? null
                      : (value) => setState(() => _kind = value)),
              const SizedBox(height: 12),
              TextField(
                  controller: _title,
                  enabled: editable,
                  maxLength: 120,
                  onChanged: (_) => setState(() => _dirty = true),
                  decoration: const InputDecoration(labelText: 'Título')),
              const SizedBox(height: 12),
              TextField(
                  controller: _position,
                  enabled: editable,
                  keyboardType: TextInputType.number,
                  onChanged: (_) => setState(() => _dirty = true),
                  decoration:
                      const InputDecoration(labelText: 'Orden (0 a 10000)')),
            ])),
        for (var i = 0; i < _elements.length; i++)
          _card(
              context,
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              ListTile(
                title: Text(
                    (_elements[i]['prompt'] ?? _elements[i]['value']) as String,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: context.textPrimary)),
                onTap: editable
                    ? () => _element(_elements[i]['kind'] as String, i)
                    : null,
                trailing: Wrap(children: [
                  IconButton(
                      tooltip: 'Subir',
                      onPressed: editable && i > 0 ? () => _move(i, -1) : null,
                      icon: const Icon(Icons.arrow_upward)),
                  IconButton(
                      tooltip: 'Bajar',
                      onPressed: editable && i + 1 < _elements.length
                          ? () => _move(i, 1)
                          : null,
                      icon: const Icon(Icons.arrow_downward)),
                  IconButton(
                      tooltip: 'Quitar',
                      onPressed: editable
                          ? () => setState(() {
                                _elements.removeAt(i);
                                _dirty = true;
                              })
                          : null,
                      icon: const Icon(Icons.delete_outline)),
                ]),
              )),
        if (editable && _elements.length < 30) ...[
          const SizedBox(height: 4),
          Wrap(spacing: 8, children: [
            if (_kind == 'lesson') ...[
              OutlinedButton(
                  onPressed: () => _element('text'),
                  child: const Text('Agregar texto')),
              OutlinedButton(
                  onPressed: () => _element('link'),
                  child: const Text('Agregar enlace')),
            ],
            OutlinedButton(
                onPressed: () => _element('question'),
                child: const Text('Agregar pregunta')),
            OutlinedButton.icon(
                onPressed: _fromCourse,
                icon: const Icon(Icons.library_add_outlined),
                label: const Text('Agregar del curso')),
          ]),
          const SizedBox(height: 12),
        ],
        if (!archived)
          FilledButton(
              onPressed: !editable
                  ? null
                  : () => run(() async {
                        final position = int.tryParse(_position.text);
                        if (_title.text.trim().isEmpty ||
                            position == null ||
                            position < 0 ||
                            position > 10000) {
                          throw 'Completa el título e indica un orden válido.';
                        }
                        await widget.write(
                            row == null ? '/teacher/content' : _path,
                            row == null ? 'POST' : 'PUT', {
                          'version': row?['version'] ?? 0,
                          'kind': _kind,
                          'title': _title.text.trim(),
                          'position': position,
                          'elements': _elements
                        });
                        if (mounted) widget.saved();
                      }),
              child: const Text('Guardar borrador')),
        if (row != null && !archived) ...[
          if (_dirty)
            const Text('Guarda el borrador antes de publicar o archivar.'),
          Wrap(spacing: 8, children: [
            for (final (action, label) in [
              ('publish', 'Publicar'),
              ('archive', 'Archivar')
            ])
              OutlinedButton(
                  onPressed: busy ||
                          _dirty ||
                          (action == 'publish' && _elements.isEmpty)
                      ? null
                      : () => run(() async {
                            if (!await _confirm(action) || !mounted) return;
                            await widget.write('$_path/state', 'POST',
                                {'version': row['version'], 'action': action});
                            if (mounted) widget.saved();
                          }),
                  child: Text(label)),
            if (_kind == 'evaluation' && row['publishedRevisionId'] != null)
              OutlinedButton(
                  onPressed: busy || _dirty
                      ? null
                      : () => setState(() => _assigning = true),
                  child: const Text('Asignar revisión')),
          ]),
        ],
      ]);
    });
  }
}

String _id() {
  final rng = Random.secure();
  final bytes = List<int>.generate(16, (_) => rng.nextInt(256));
  bytes[6] = (bytes[6] & 15) | 64;
  bytes[8] = (bytes[8] & 63) | 128;
  final hex = bytes.map((n) => n.toRadixString(16).padLeft(2, '0')).join();
  return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-${hex.substring(12, 16)}-${hex.substring(16, 20)}-${hex.substring(20)}';
}

class _ElementDialog extends StatefulWidget {
  final String kind;
  final PilotJson? element;
  const _ElementDialog({required this.kind, this.element});
  @override
  State<_ElementDialog> createState() => _ElementDialogState();
}

class _ElementDialogState extends State<_ElementDialog> {
  late final _text = TextEditingController(
      text: (widget.element?['prompt'] ?? widget.element?['value']) as String?);
  late final _options = (widget.element?['options'] as List? ??
          [
            {'id': _id(), 'text': ''},
            {'id': _id(), 'text': ''},
          ])
      .cast<PilotJson>()
      .map((o) =>
          (o['id'] as String, TextEditingController(text: o['text'] as String)))
      .toList();
  late String _correct =
      widget.element?['correctOptionId'] as String? ?? _options.first.$1;
  late final _image =
      TextEditingController(text: widget.element?['image'] as String?);
  String? _error;

  @override
  void dispose() {
    _text.dispose();
    _image.dispose();
    for (final option in _options) {
      option.$2.dispose();
    }
    super.dispose();
  }

  void _save() {
    final value = _text.text.trim();
    final question = widget.kind == 'question';
    final uri = widget.kind == 'link' ? Uri.tryParse(value) : null;
    if (value.isEmpty ||
        (question && _options.any((o) => o.$2.text.trim().isEmpty)) ||
        (widget.kind == 'link' &&
            (uri == null ||
                uri.scheme != 'https' ||
                uri.host.isEmpty ||
                uri.userInfo.isNotEmpty))) {
      setState(() => _error =
          'Completa todos los campos. Los enlaces deben usar HTTPS sin credenciales.');
      return;
    }
    Navigator.pop(
        context,
        question
            ? {
                'kind': 'question',
                'id': widget.element?['id'] ?? _id(),
                'prompt': value,
                if (_image.text.trim().isNotEmpty) 'image': _image.text.trim(),
                'correctOptionId': _correct,
                'options': [
                  for (final option in _options)
                    {'id': option.$1, 'text': option.$2.text.trim()}
                ]
              }
            : {'kind': widget.kind, 'value': value});
  }

  @override
  Widget build(BuildContext context) {
    final question = widget.kind == 'question';
    return AlertDialog(
      title: Text(question
          ? 'Pregunta'
          : widget.kind == 'link'
              ? 'Enlace HTTPS'
              : 'Recurso de texto'),
      content: SizedBox(
          width: 420,
          child: SingleChildScrollView(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(
                controller: _text,
                maxLength: question ? 500 : 2000,
                maxLines: question ? 2 : 3,
                decoration: InputDecoration(
                    labelText: question ? 'Enunciado' : 'Contenido')),
            if (question) ...[
              TextField(
                  controller: _image,
                  maxLength: 8,
                  decoration: const InputDecoration(
                      labelText: 'Imagen (emoji, opcional)', hintText: '👋')),
              const SizedBox(height: 8),
              for (var i = 0; i < _options.length; i++)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(key: ValueKey(_options[i].$1), children: [
                    Expanded(
                        child: TextField(
                            controller: _options[i].$2,
                            maxLength: 200,
                            decoration:
                                InputDecoration(labelText: 'Opción ${i + 1}'))),
                    if (_options.length > 2)
                      IconButton(
                          tooltip: 'Quitar opción',
                          icon: const Icon(Icons.remove_circle_outline),
                          onPressed: () {
                            final removed = _options[i];
                            setState(() {
                              _options.removeAt(i);
                              if (_correct == removed.$1) {
                                _correct = _options.first.$1;
                              }
                            });
                            WidgetsBinding.instance.addPostFrameCallback(
                                (_) => removed.$2.dispose());
                          }),
                  ]),
                ),
              if (_options.length < 6) ...[
                TextButton(
                    onPressed: () => setState(
                        () => _options.add((_id(), TextEditingController()))),
                    child: const Text('Agregar opción')),
                const SizedBox(height: 8),
              ],
              KeyedSubtree(
                  key: const ValueKey('correct-answer-selector'),
                  child: _select(
                      'Respuesta correcta',
                      _correct,
                      {
                        for (var i = 0; i < _options.length; i++)
                          _options[i].$1: 'Opción ${i + 1}',
                      },
                      (v) => setState(() => _correct = v))),
            ],
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(_error!,
                  style: const TextStyle(
                      color: AppColors.error, fontWeight: FontWeight.w600)),
            ],
          ]))),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancelar')),
        FilledButton(onPressed: _save, child: const Text('Aplicar')),
      ],
    );
  }
}

class _AssignmentEditor extends StatefulWidget {
  final String revision;
  final _Write write;
  final _Read request;
  final VoidCallback saved;
  const _AssignmentEditor(
      {required this.revision,
      required this.write,
      required this.request,
      required this.saved});
  @override
  State<_AssignmentEditor> createState() => _AssignmentEditorState();
}

class _AssignmentEditorState extends State<_AssignmentEditor> {
  late var _groups = _collect(widget.request, '/teacher/groups');
  String _group = '';
  @override
  Widget build(BuildContext context) => FutureBuilder(
        future: _groups,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return ErrorState(
                message: _message(snapshot.error!),
                onRetry: () => setState(() =>
                    _groups = _collect(widget.request, '/teacher/groups')));
          }
          if (!snapshot.hasData) {
            return const Center(child: LoadingMascot());
          }
          final groups = snapshot.data!;
          if (groups.isEmpty) {
            return const EmptyState(
                title: 'Sin grupos',
                subtitle: 'No tienes grupos activos.',
                icon: Icons.groups_outlined);
          }
          return _Editor(
              fields: (busy, run) => Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _select(
                            'Grupo',
                            _group,
                            {
                              '': 'Selecciona un grupo',
                              for (final row in groups)
                                row['id'] as String: row['name'] as String
                            },
                            busy ? null : (v) => setState(() => _group = v)),
                        const SizedBox(height: 12),
                        FilledButton(
                            onPressed: busy || _group.isEmpty
                                ? null
                                : () => run(() async {
                                      await widget.write(
                                          '/teacher/assignments', 'POST', {
                                        'groupId': _group,
                                        'revisionId': widget.revision
                                      });
                                      if (mounted) widget.saved();
                                    }),
                            child: const Text('Asignar evaluación')),
                      ]));
        },
      );
}

/// SDD-011: convierte una pregunta del curso (lib/data/lesson_data.dart) en
/// una pregunta de evaluación. Solo admite las que tienen opciones y una
/// respuesta correcta entre ellas (múltiple, emparejar y completar); las de
/// ordenar la frase no encajan en el formato de opciones.
PilotJson? courseQuestionElement(Map<String, dynamic> question) {
  if (question['type'] == 'sentence') return null;
  final prompt = (question['question'] as String?)?.trim() ?? '';
  final correct = question['correct'];
  final raw = question['options'];
  if (prompt.isEmpty || correct is! String || raw is! List) return null;
  final texts = <String>[];
  for (final option in raw) {
    if (option is String &&
        option.trim().isNotEmpty &&
        option.length <= 200 &&
        !texts.contains(option.trim())) {
      texts.add(option.trim());
    }
  }
  if (texts.length < 2 || texts.length > 6 || !texts.contains(correct.trim())) {
    return null;
  }
  final options = [
    for (final text in texts) {'id': _id(), 'text': text}
  ];
  final image = (question['image'] as String?)?.trim();
  return {
    'kind': 'question',
    'id': _id(),
    if (image != null && image.isNotEmpty && image.runes.length <= 8)
      'image': image,
    'prompt': prompt.length > 500 ? prompt.substring(0, 500) : prompt,
    'correctOptionId':
        options.firstWhere((o) => o['text'] == correct.trim())['id'],
    'options': options,
  };
}

/// Diálogo para elegir preguntas de cualquiera de las 30 lecciones.
class _CourseQuestionPicker extends StatefulWidget {
  final int remaining;
  const _CourseQuestionPicker({required this.remaining});
  @override
  State<_CourseQuestionPicker> createState() => _CourseQuestionPickerState();
}

class _CourseQuestionPickerState extends State<_CourseQuestionPicker> {
  int _lesson = 1;
  late List<Map<String, dynamic>> _questions = _load(1);
  final _chosen = <int>{};

  static List<Map<String, dynamic>> _load(int lesson) => [
        for (final q in LessonData.getQuestions(lesson))
          if (courseQuestionElement(q) != null) q
      ];

  @override
  Widget build(BuildContext context) {
    final full = _chosen.length >= widget.remaining;
    return AlertDialog(
      title: const Text('Preguntas del curso'),
      content: SizedBox(
        width: 480,
        height: 440,
        child:
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          DropdownButtonFormField<int>(
            initialValue: _lesson,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Lección'),
            items: [
              for (final lesson in LessonData.lessons)
                DropdownMenuItem(
                    value: lesson['id'] as int,
                    child: Text('${lesson['id']}. ${lesson['title']}',
                        overflow: TextOverflow.ellipsis)),
            ],
            onChanged: (value) => setState(() {
              _lesson = value ?? 1;
              _questions = _load(_lesson);
              _chosen.clear();
            }),
          ),
          const SizedBox(height: 8),
          Text(
              'Marca las preguntas que quieres agregar '
              '(quedan ${widget.remaining - _chosen.length} espacios).',
              style: Theme.of(context).textTheme.bodySmall),
          const SizedBox(height: 4),
          Expanded(
            child: _questions.isEmpty
                ? const Center(
                    child:
                        Text('Esta lección no tiene preguntas con opciones.'))
                : ListView(children: [
                    for (var i = 0; i < _questions.length; i++)
                      CheckboxListTile(
                        value: _chosen.contains(i),
                        dense: true,
                        controlAffinity: ListTileControlAffinity.leading,
                        title: Text(_questions[i]['question'] as String),
                        subtitle:
                            Text('Respuesta: ${_questions[i]['correct']}'),
                        onChanged: !_chosen.contains(i) && full
                            ? null
                            : (checked) => setState(() => checked == true
                                ? _chosen.add(i)
                                : _chosen.remove(i)),
                      ),
                  ]),
          ),
        ]),
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancelar')),
        FilledButton(
            onPressed: _chosen.isEmpty
                ? null
                : () => Navigator.pop(context, [
                      for (final i in _chosen.toList()..sort())
                        courseQuestionElement(_questions[i])!,
                    ]),
            child: Text('Agregar ${_chosen.length}')),
      ],
    );
  }
}
