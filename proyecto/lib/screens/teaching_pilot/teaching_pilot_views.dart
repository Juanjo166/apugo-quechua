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

  Map<String, String> get _sections => switch (_role) {
        'admin' => {
            'Cuentas': '/admin/accounts',
            'Grupos': '/admin/groups',
            'Auditoría': '/admin/audit'
          },
        'teacher' => {
            'Contenido': '/teacher/content',
            'Mis grupos': '/teacher/groups'
          },
        'student' => {'Evaluaciones': '/student/assignments'},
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
      await _load(_sections.values.first);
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
      _ => 'Piloto docente',
    };
    final firstOpen = _busy && _role == null && _error == null;
    return Scaffold(
      backgroundColor: context.scaffoldBg,
      appBar: AppBar(
        backgroundColor: context.surfaceColor,
        elevation: 0,
        title: Text(
            widget.synthetic ? 'ApuGO · Piloto docente' : 'ApuGO · Docente',
            style: TextStyle(color: context.textPrimary)),
        actions: [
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
                    Text(heading,
                        style: Theme.of(context)
                            .textTheme
                            .headlineMedium
                            ?.copyWith(color: context.textPrimary)),
                    Text(
                        widget.synthetic
                            ? 'Entorno local · datos sintéticos'
                            : 'Tu cuenta real de ApuGO',
                        style: TextStyle(color: context.textSecondary)),
                    const SizedBox(height: 16),
                    if (_sections.isNotEmpty)
                      Wrap(spacing: 8, runSpacing: 8, children: [
                        for (final entry in _sections.entries)
                          ChoiceChip(
                              label: Text(entry.key),
                              selected: _path == entry.value,
                              selectedColor: AppColors.primary,
                              labelStyle: TextStyle(
                                  color: _path == entry.value
                                      ? Colors.white
                                      : context.textPrimary,
                                  fontWeight: FontWeight.w600),
                              backgroundColor: context.subtleBg,
                              side: BorderSide.none,
                              onSelected: (_) {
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
                    if (_editor != null) ...[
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
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: context.borderColor.withValues(alpha: 0.45)),
        ),
        margin: const EdgeInsets.only(bottom: 10),
        child: switch (_path) {
      '/admin/accounts' => ListTile(
          title: Text('${row['role']} · ${row['status']}'),
          subtitle: Text(id),
          trailing: const Icon(Icons.edit_outlined),
          onTap: () => _edit(
              (_) => _AccountEditor(row: row, write: _write, saved: _saved))),
      '/admin/groups' => ListTile(
          title: Text(row['name'] as String),
          subtitle: Text('${(row['studentIds'] as List).length} estudiantes'),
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
          trailing: const Icon(Icons.assessment_outlined),
          onTap: () => _load('/teacher/groups/$id/report')),
      '/student/assignments' => ListTile(
          title: Text(row['title'] as String),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => _edit((_) =>
              _SubmissionEditor(row: row, request: _request, write: _write))),
      _ => ExpansionTile(
            title: Text('Estudiante $id'),
            subtitle: Text(row['sourceUpdatedAt'] == null
                ? 'Sin datos de progreso'
                : 'Corte: ${row['sourceUpdatedAt']}'),
            children: [
              for (final l in (row['lessons'] as List).cast<PilotJson>())
                ListTile(
                    title: Text('Lección ${l['lessonId']}'),
                    trailing: Text(
                        '${((l['progressPercent'] as num) * 100).toStringAsFixed(0)} %')),
              for (final e in (row['evaluations'] as List).cast<PilotJson>())
                ListTile(
                    title: const Text('Evaluación'),
                    subtitle: Text('${e['assignmentId']}'),
                    trailing: Text('${e['correct']}/${e['total']}')),
            ]),
    });
  }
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
