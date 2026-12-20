part of 'teaching_pilot_app.dart';

typedef _Write = Future<PilotJson> Function(
    String path, String method, PilotJson body);

class TeachingWorkspace extends StatefulWidget {
  final TeachingAccess access;
  final BackendSession session;
  final bool synthetic;
  const TeachingWorkspace(
      {super.key,
      required this.access,
      required this.session,
      this.synthetic = true});

  @override
  State<TeachingWorkspace> createState() => _TeachingWorkspaceState();
}

class _TeachingWorkspaceState extends State<TeachingWorkspace> {
  String? _role, _path, _cursor, _notice;
  Object? _error;
  List<PilotJson> _rows = [];
  WidgetBuilder? _editor;
  bool _busy = false;
  int _generation = 0;

  /// SDD-011: en la app real, quien no tiene rol (o pide cambiarlo) elige
  /// entre profesor y estudiante.
  bool _choosingRole = false;

  Map<String, String> get _sections => switch (_role) {
        'admin' => {
            'Cuentas': '/admin/accounts',
            'Grupos': '/admin/groups',
            'Auditoría': '/admin/audit'
          },
        'teacher' => {
            'Contenido': '/teacher/content',
            widget.synthetic ? 'Mis grupos' : 'Mis clases': '/teacher/groups'
          },
        'student' => {
            'Evaluaciones': '/student/assignments',
            if (!widget.synthetic) 'Mis clases': '/student/groups'
          },
        _ => {},
      };

  @override
  void initState() {
    super.initState();
    unawaited(_open());
  }

  Future<PilotJson> _request(String path,
          {String method = 'GET', PilotJson? body, String? cursor}) =>
      widget.access.request(widget.session, path,
          method: method, body: body, cursor: cursor);

  Future<void> _open() async {
    final generation = ++_generation;
    setState(() {
      _busy = true;
      _error = null;
      _role = null;
      _path = null;
      _rows = [];
      _editor = null;
    });
    try {
      final role = await widget.access.role(widget.session);
      if (!mounted || generation != _generation) return;
      _role = role;
      _choosingRole = false;
      await _load(_sections.values.first);
    } on BackendFailure catch (error) {
      if (!mounted || generation != _generation) return;
      // Cuenta sin inscribir: en la app real se ofrece elegir rol.
      setState(() {
        if (!widget.synthetic &&
            error.kind == BackendFailureKind.accountInactive) {
          _choosingRole = true;
        } else {
          _error = error;
        }
        _busy = false;
      });
    } catch (error) {
      if (mounted && generation == _generation) {
        setState(() {
          _error = error;
          _busy = false;
        });
      }
    }
  }

  Future<void> _load(String path, {bool more = false}) async {
    final generation = ++_generation;
    final after = more ? _cursor : null;
    setState(() {
      _path = path;
      _busy = true;
      _error = null;
      _editor = null;
      if (!more) {
        _rows = [];
        _cursor = null;
      }
    });
    try {
      final page = await _request(path, cursor: after);
      if (!mounted || generation != _generation) return;
      final rows = (page['data'] as List).cast<PilotJson>();
      setState(() {
        _rows = [..._rows, ...rows];
        _cursor = page['nextCursor'] as String?;
      });
    } catch (error) {
      if (!mounted || generation != _generation) return;
      setState(() {
        _error = error;
        if (error is PilotHttpError && {401, 403, 404}.contains(error.status)) {
          _rows = [];
          _cursor = null;
          if (error.status != 404) {
            _role = null;
            _path = null;
          }
        }
      });
    } finally {
      if (mounted && generation == _generation) setState(() => _busy = false);
    }
  }

  void _edit(WidgetBuilder editor) => setState(() {
        _editor = editor;
        _notice = null;
      });

  Future<void> _signOut() async {
    ++_generation;
    setState(() {
      _busy = true;
      _role = null;
      _path = null;
      _rows = [];
      _editor = null;
      _error = null;
    });
    try {
      await widget.access.signOut();
    } catch (_) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = 'No pudimos cerrar sesión.';
        });
      }
    }
  }

  Future<PilotJson> _write(String path, String method, PilotJson body) async {
    final generation = _generation;
    try {
      return await _request(path, method: method, body: body);
    } on PilotHttpError catch (error) {
      if (mounted &&
          generation == _generation &&
          {401, 403}.contains(error.status)) {
        ++_generation;
        setState(() {
          _role = null;
          _path = null;
          _rows = [];
          _editor = null;
          _error = error;
        });
      }
      rethrow;
    }
  }

  Future<void> _chooseRole(String role) async {
    setState(() {
      _busy = true;
      _error = null;
      _notice = null;
    });
    try {
      await _request('/me/role', method: 'POST', body: {'role': role});
      TeacherAccess().role = role;
      if (!mounted) return;
      _notice = role == 'teacher'
          ? 'Ahora eres profesor. Crea una clase y comparte su código.'
          : 'Ahora eres estudiante. Únete a una clase con el código de tu profesor.';
      await _open();
    } catch (error) {
      if (mounted) {
        setState(() {
          _error = error;
          _busy = false;
        });
      }
    }
  }

  Future<String?> _ask(String title, String label, String action,
      {int maxLength = 80, bool code = false}) async {
    final value = await showDialog<String>(
        context: context,
        useRootNavigator: false,
        builder: (_) => _PromptDialog(
            title: title,
            label: label,
            action: action,
            maxLength: maxLength,
            code: code));
    final trimmed = value?.trim();
    return trimmed == null || trimmed.isEmpty ? null : trimmed;
  }

  Future<void> _createClass() async {
    final name = await _ask('Nueva clase', 'Nombre de la clase', 'Crear');
    if (name == null || !mounted) return;
    try {
      final created =
          (await _write('/teacher/groups', 'POST', {'name': name}))['data']
              as PilotJson;
      if (!mounted) return;
      await _showCode(created['name'] as String, created['joinCode'] as String);
      _saved();
    } catch (error) {
      if (mounted) setState(() => _error = error);
    }
  }

  Future<void> _showCode(String name, String code) => showDialog<void>(
      context: context,
      useRootNavigator: false,
      builder: (context) => AlertDialog(
            title: Text('Clase «$name» creada'),
            content: Column(mainAxisSize: MainAxisSize.min, children: [
              const Text('Comparte este código con tus estudiantes:'),
              const SizedBox(height: 12),
              SelectableText(code,
                  style: AppFonts.monoMd.copyWith(
                      fontSize: 32,
                      letterSpacing: 6,
                      color: context.primaryAction)),
            ]),
            actions: [
              TextButton.icon(
                  onPressed: () => Clipboard.setData(ClipboardData(text: code)),
                  icon: const Icon(Icons.copy_rounded),
                  label: const Text('Copiar')),
              FilledButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Listo')),
            ],
          ));

  Future<void> _joinClass() async {
    final code = await _ask(
        'Unirme a una clase', 'Código de 6 caracteres', 'Unirme',
        maxLength: 6, code: true);
    if (code == null || !mounted) return;
    try {
      final joined = (await _write('/student/groups/join', 'POST',
          {'code': code.toUpperCase()}))['data'] as PilotJson;
      if (!mounted) return;
      setState(() => _notice = 'Te uniste a «${joined['name']}».');
      unawaited(_load(_path!));
    } on PilotHttpError catch (error) {
      if (mounted) {
        setState(() => _error = error.status == 404
            ? 'No encontramos una clase activa con ese código.'
            : error);
      }
    } catch (error) {
      if (mounted) setState(() => _error = error);
    }
  }

  void _saved() {
    setState(() => _notice = 'Cambio confirmado por el servidor.');
    unawaited(_load(_path!));
  }

  @override
  Widget build(BuildContext context) {
    final heading = switch (_role) {
      'admin' => 'Administración',
      'teacher' => 'Espacio docente',
      'student' => 'Mis evaluaciones',
      _ => widget.synthetic ? 'Piloto docente' : 'Clases de quechua',
    };
    final firstOpen = _busy && _role == null && _error == null;
    return Scaffold(
      backgroundColor: context.scaffoldBg,
      appBar: AppBar(
        backgroundColor: context.scaffoldBg,
        elevation: 0,
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(2),
          child: Container(height: 2, color: context.borderColor),
        ),
        title: Text(
            widget.synthetic ? 'ApuGO · Piloto docente' : 'ApuGO · Docente',
            style: TextStyle(color: context.textPrimary)),
        actions: [
          if (!widget.synthetic &&
              !_choosingRole &&
              (_role == 'teacher' || _role == 'student'))
            TextButton(
                onPressed: () => setState(() {
                      _choosingRole = true;
                      _notice = null;
                    }),
                child: Text('Cambiar rol',
                    style: TextStyle(color: context.primaryAction))),
          if (widget.synthetic)
            TextButton(
                onPressed: _signOut,
                child: Text('Cerrar sesión',
                    style: TextStyle(color: context.textSecondary))),
        ],
      ),
      body: SafeArea(
        child: firstOpen
            ? const LoadingMascot(message: 'Preparando el panel...')
            : Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 820),
                  child: ListView(padding: const EdgeInsets.all(20), children: [
                    _HeadingBanner(
                      role: _role,
                      title: heading,
                      subtitle: widget.synthetic
                          ? 'Entorno local · datos sintéticos'
                          : 'Tu cuenta real de ApuGO',
                    ),
                    const SizedBox(height: 18),
                    if (_sections.isNotEmpty)
                      Wrap(spacing: 8, runSpacing: 8, children: [
                        for (final entry in _sections.entries)
                          _SectionTab(
                              label: entry.key,
                              selected: _path == entry.value,
                              onTap: () {
                                _notice = null;
                                unawaited(_load(entry.value));
                              }),
                      ]),
                    const SizedBox(height: 12),
                    if (_notice != null)
                      Semantics(
                          liveRegion: true,
                          child: Text(_notice!,
                              style:
                                  const TextStyle(color: AppColors.primary))),
                    if (_busy)
                      const Padding(
                          padding: EdgeInsets.symmetric(vertical: 8),
                          child: LinearProgressIndicator(
                              semanticsLabel: 'Cargando')),
                    if (_error != null)
                      ErrorState(
                          message: _message(_error!),
                          onRetry: _busy
                              ? null
                              : () => _path == null ? _open() : _load(_path!)),
                    if (_choosingRole)
                      _RoleChooser(
                          current: _role,
                          busy: _busy,
                          onChoose: (role) => unawaited(_chooseRole(role)))
                    else if (_editor != null) ...[
                      TextButton(
                          onPressed: () => _load(_path!),
                          child: const Text('Volver a la lista')),
                      Builder(builder: _editor!),
                    ] else if (_path != null && !_busy && _error == null) ...[
                      if (_path == '/admin/groups')
                        FilledButton(
                            onPressed: () => _edit((_) => _GroupEditor(
                                write: _write,
                                saved: _saved,
                                request: _request)),
                            child: const Text('Nuevo grupo')),
                      if (_path == '/teacher/groups' && !widget.synthetic)
                        FilledButton.icon(
                            onPressed: _createClass,
                            icon: const Icon(Icons.add_rounded),
                            label: const Text('Nueva clase')),
                      if (_path == '/student/groups')
                        FilledButton.icon(
                            onPressed: _joinClass,
                            icon: const Icon(Icons.group_add_rounded),
                            label: const Text('Unirme a una clase')),
                      if (_path == '/teacher/content')
                        FilledButton(
                            onPressed: () => _edit((_) => _ContentEditor(
                                write: _write,
                                saved: _saved,
                                request: _request)),
                            child: const Text('Nuevo contenido')),
                      if (_rows.isEmpty)
                        const EmptyState(
                            title: 'Sin registros',
                            subtitle: 'No hay nada para mostrar todavía.',
                            icon: Icons.inbox_outlined),
                      for (final row in _rows) _row(row, context),
                      if (_cursor != null)
                        OutlinedButton(
                            onPressed: () => _load(_path!, more: true),
                            child: const Text('Cargar más')),
                    ],
                  ]),
                ),
              ),
      ),
    );
  }

  Widget _row(PilotJson row, BuildContext context) {
    final id = row['id'] as String? ?? row['studentId'] as String? ?? '';
    return Card(
        color: context.cardColor,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadii.md),
          side: BorderSide(color: context.borderColor, width: 2),
        ),
        clipBehavior: Clip.antiAlias,
        margin: const EdgeInsets.only(bottom: 10),
        child: switch (_path) {
          '/admin/accounts' => ListTile(
              title: Text('${row['role']} · ${row['status']}'),
              subtitle: Text(id),
              trailing: const Icon(Icons.edit_outlined),
              onTap: () => _edit((_) =>
                  _AccountEditor(row: row, write: _write, saved: _saved))),
          '/admin/groups' => ListTile(
              title: Text(row['name'] as String),
              subtitle:
                  Text('${(row['studentIds'] as List).length} estudiantes'),
              trailing: const Icon(Icons.edit_outlined),
              onTap: () => _edit((_) => _GroupEditor(
                  row: row, write: _write, saved: _saved, request: _request))),
          '/admin/audit' => ExpansionTile(
                title: Text(row['action'] as String),
                subtitle: Text(
                    '${row['occurredAt']}\nActor: ${row['actorId']}\nRecurso: ${row['resourceId']}'),
                children: [
                  for (final item in (row['changes'] as List).cast<PilotJson>())
                    ListTile(
                        title: Text(item['field'] as String),
                        subtitle: Text(
                            '${item['before'] ?? '—'} → ${item['after'] ?? '—'}'))
                ]),
          '/teacher/content' => ListTile(
              title: Text(row['title'] as String),
              subtitle: Text(row['archived'] == true
                  ? 'Archivado'
                  : 'Orden ${row['position']} · Versión ${row['version']}'),
              onTap: () => _edit((_) => _ContentEditor(
                  row: row, write: _write, saved: _saved, request: _request))),
          '/teacher/groups' => ListTile(
              title: Text(row['name'] as String),
              // Solo las clases con código (SDD-011) llevan subtítulo; los
              // grupos del administrador conservan su nombre accesible.
              subtitle: row['joinCode'] == null
                  ? null
                  : Text('Código ${row['joinCode']} · '
                      '${(row['studentIds'] as List?)?.length ?? 0} estudiantes'),
              trailing: Wrap(children: [
                if (row['joinCode'] != null)
                  IconButton(
                      tooltip: 'Copiar código',
                      icon: const Icon(Icons.copy_rounded),
                      onPressed: () => Clipboard.setData(
                          ClipboardData(text: row['joinCode'] as String))),
                const Icon(Icons.assessment_outlined),
              ]),
              onTap: () => _load('/teacher/groups/$id/report')),
          '/student/groups' => ListTile(
              leading: const Icon(Icons.groups_rounded),
              title: Text(row['name'] as String),
              subtitle: row['joinCode'] == null
                  ? null
                  : Text('Código ${row['joinCode']}')),
          '/student/assignments' => ListTile(
              title: Text(row['title'] as String),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => _edit((_) => _SubmissionEditor(
                  row: row, request: _request, write: _write))),
          _ => ExpansionTile(
                title: Text(row['displayName'] as String? ??
                    'Estudiante ${widget.synthetic || id.length <= 8 ? id : id.substring(0, 8)}'),
                subtitle: Text(row['sourceUpdatedAt'] == null
                    ? 'Sin datos de progreso'
                    : 'Corte: ${row['sourceUpdatedAt']}'),
                children: [
                  for (final l in (row['lessons'] as List).cast<PilotJson>())
                    ListTile(
                        title: Text('Lección ${l['lessonId']}'),
                        trailing: Text(
                            '${((l['progressPercent'] as num) * 100).toStringAsFixed(0)} %')),
                  for (final e
                      in (row['evaluations'] as List).cast<PilotJson>())
                    ListTile(
                        title: const Text('Evaluación'),
                        subtitle: Text('${e['assignmentId']}'),
                        trailing: Text('${e['correct']}/${e['total']}')),
                ]),
        });
  }
}

/// Color de cada rol del módulo de clases.
Color _roleColor(String? role) => switch (role) {
      'admin' => const Color(0xFF7A5AC8),
      'student' => const Color(0xFFE8892B),
      _ => const Color(0xFFD9608C),
    };

/// Encabezado de color del espacio de clases, con el ícono del rol.
class _HeadingBanner extends StatelessWidget {
  const _HeadingBanner(
      {required this.role, required this.title, required this.subtitle});

  final String? role;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final color = _roleColor(role);
    final icon = switch (role) {
      'admin' => Icons.admin_panel_settings_rounded,
      'student' => Icons.backpack_rounded,
      _ => Icons.school_rounded,
    };
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 18, 16, 18),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(AppRadii.lg),
        boxShadow: [
          BoxShadow(color: AppColors.depth(color), offset: const Offset(0, 5)),
        ],
      ),
      child: Row(children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(subtitle.toUpperCase(),
                  semanticsLabel: subtitle,
                  style: AppFonts.caps.copyWith(
                      fontSize: 12,
                      color: Colors.white.withValues(alpha: 0.85))),
              const SizedBox(height: 4),
              Text(title,
                  style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                      color: Colors.white, fontWeight: FontWeight.w700)),
            ],
          ),
        ),
        Container(
          width: 60,
          height: 60,
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.2),
            borderRadius: BorderRadius.circular(18),
          ),
          child: Icon(icon, color: Colors.white, size: 34),
        ),
      ]),
    );
  }
}

/// Pestaña de sección: mayúsculas, borde de 2 px y relleno al elegirla.
class _SectionTab extends StatelessWidget {
  const _SectionTab(
      {required this.label, required this.selected, required this.onTap});

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final accent = context.isDark ? AppColors.darkPrimary : AppColors.primary;
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: selected ? context.selectedBg : context.cardColor,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadii.base),
          side: BorderSide(
              color: selected ? accent : context.borderColor, width: 2),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(AppRadii.base),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
            child: Text(label,
                style: AppFonts.caps.copyWith(
                    fontSize: 13,
                    letterSpacing: 0.4,
                    color: selected ? accent : context.textPrimary)),
          ),
        ),
      ),
    );
  }
}

/// SDD-011: elección de rol. Un rol a la vez; cambiarlo conserva las clases.
class _RoleChooser extends StatelessWidget {
  final String? current;
  final bool busy;
  final ValueChanged<String> onChoose;
  const _RoleChooser(
      {required this.current, required this.busy, required this.onChoose});

  @override
  Widget build(BuildContext context) {
    Widget option(String role, IconData icon, String title, String body) {
      final selected = current == role;
      final color = _roleColor(role);
      return Padding(
        padding: const EdgeInsets.only(bottom: AppSpacing.md),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(AppRadii.lg),
            onTap: busy ? null : () => onChoose(role),
            child: ApuCard(
              highlighted: selected,
              child: Row(children: [
                Container(
                  width: 56,
                  height: 56,
                  margin: const EdgeInsets.only(bottom: 4),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Color.lerp(color, Colors.white, 0.2)!, color],
                    ),
                    borderRadius: BorderRadius.circular(16),
                    boxShadow: [
                      BoxShadow(
                          color: AppColors.depth(color),
                          offset: const Offset(0, 4)),
                    ],
                  ),
                  child: Icon(icon, color: Colors.white, size: 30),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                      Text(title,
                          style: Theme.of(context).textTheme.titleLarge),
                      const SizedBox(height: 2),
                      Text(body, style: Theme.of(context).textTheme.bodyMedium),
                    ])),
                if (selected)
                  const Icon(Icons.check_circle_rounded,
                      color: AppColors.brand),
              ]),
            ),
          ),
        ),
      );
    }

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text('¿Cómo quieres usar las clases?',
          style: Theme.of(context).textTheme.titleLarge),
      const SizedBox(height: 4),
      Text('Puedes cambiarlo cuando quieras; tus clases se conservan.',
          style: Theme.of(context).textTheme.bodyMedium),
      const SizedBox(height: AppSpacing.md),
      option('teacher', Icons.school_rounded, 'Soy profesor',
          'Crea clases y evaluaciones con tus preguntas o las del curso, y comparte un código.'),
      option('student', Icons.backpack_rounded, 'Soy estudiante',
          'Únete a la clase de tu profesor con su código y resuelve sus evaluaciones.'),
    ]);
  }
}

/// Diálogo de un campo de texto. Es dueño de su controlador y lo libera al
/// desmontarse, después de la animación de cierre.
class _PromptDialog extends StatefulWidget {
  final String title, label, action;
  final int maxLength;
  final bool code;
  const _PromptDialog(
      {required this.title,
      required this.label,
      required this.action,
      required this.maxLength,
      required this.code});
  @override
  State<_PromptDialog> createState() => _PromptDialogState();
}

class _PromptDialogState extends State<_PromptDialog> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Text(widget.title),
        content: TextField(
            controller: _controller,
            autofocus: true,
            maxLength: widget.maxLength,
            textCapitalization: widget.code
                ? TextCapitalization.characters
                : TextCapitalization.sentences,
            decoration: InputDecoration(labelText: widget.label),
            onSubmitted: (v) => Navigator.pop(context, v)),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancelar')),
          FilledButton(
              onPressed: () => Navigator.pop(context, _controller.text),
              child: Text(widget.action)),
        ],
      );
}

String _message(Object error) => switch (error) {
      BackendFailure(:final message) => message,
      PilotHttpError(status: 400) => 'Revisa los campos antes de enviar.',
      PilotHttpError(status: 401) => 'La sesión expiró. Vuelve a entrar.',
      PilotHttpError(status: 403) => 'Esta cuenta no tiene permiso.',
      PilotHttpError(status: 404) => 'El recurso no está disponible.',
      PilotHttpError(status: 409) =>
        'El estado cambió o ya existe un registro. Actualiza antes de continuar.',
      PilotHttpError(status: 413) => 'El contenido supera el tamaño permitido.',
      String() => error,
      _ => 'No pudimos completar la solicitud. Intenta nuevamente.',
    };
