import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme/app_colors_ext.dart';
import '../../../shared/widgets/video_player_widget.dart';
import '../../auth/auth_providers.dart';
import '../../streak/streak_providers.dart';
import '../../videos/videos_providers.dart';
import '../domain/daily_pick.dart';

class DailyPlayerPage extends ConsumerStatefulWidget {
  const DailyPlayerPage({super.key, required this.pick});
  final DailyPick pick;

  @override
  ConsumerState<DailyPlayerPage> createState() => _DailyPlayerPageState();
}

class _DailyPlayerPageState extends ConsumerState<DailyPlayerPage> {
  /// Parte actual de la secuencia (0 si la clase tiene vídeo propio).
  int _index = 0;
  int _watchedSeconds = 0;
  bool _completed = false;
  bool _saving = false;
  bool _resting = false;
  int _restRemaining = 0;
  Timer? _restTimer;
  String? _saveError;

  @override
  void dispose() {
    _restTimer?.cancel();
    super.dispose();
  }

  List<String> get _videoIds => widget.pick.videoIds;
  String get _currentId => _videoIds[_index];
  bool get _isLast => _index >= _videoIds.length - 1;

  /// Si el vídeo está descargado, se reproduce el archivo local.
  String? _localPath(String videoId) {
    if (kIsWeb) return null;
    for (final w in ref.read(offlineLibraryProvider).all().values) {
      final p = w.videoPaths[videoId];
      if (p != null && File(p).existsSync()) return p;
    }
    return null;
  }

  void _startRest() {
    _restTimer?.cancel();
    setState(() {
      _resting = true;
      _restRemaining = widget.pick.restSeconds;
    });
    _restTimer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) {
        t.cancel();
        return;
      }
      if (_restRemaining <= 1) {
        _finishRest();
      } else {
        setState(() => _restRemaining--);
      }
    });
  }

  void _finishRest() {
    _restTimer?.cancel();
    _restTimer = null;
    if (!mounted) return;
    setState(() {
      _resting = false;
      _restRemaining = 0;
      if (!_isLast) _index++;
    });
  }

  /// Cada vídeo terminado suma y hace avanzar (con descanso si la clase lo define).
  /// Solo al terminar el ÚLTIMO se registra la sesión (racha).
  Future<void> _onPartCompleted(Duration total) async {
    if (_completed || _saving || _resting || !mounted) return;
    setState(() {
      _watchedSeconds += total.inSeconds;
      if (_isLast) {
        _saving = true;
        _saveError = null;
      }
    });
    if (!_isLast) {
      if (widget.pick.restSeconds > 0) {
        _startRest();
      } else {
        setState(() => _index++);
      }
      return;
    }
    await _persistSession();
  }

  Future<void> _persistSession() async {
    final user = ref.read(currentUserProvider);
    if (user == null) {
      if (mounted) setState(() => _saving = false);
      return;
    }
    setState(() {
      _saving = true;
      _saveError = null;
    });
    try {
      await ref.read(historyRepositoryProvider).completeSession(
            uid: user.uid,
            kind: widget.pick.kind,
            refId: widget.pick.id,
            seconds: _watchedSeconds,
          );
      if (!mounted) return;
      setState(() {
        _saving = false;
        _completed = true;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _saveError = 'No se pudo guardar la sesión. Comprueba tu conexión e inténtalo de nuevo.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final c = Theme.of(context).colorScheme;
    final ok = context.appColors.success;
    final pick = widget.pick;
    final parts = pick.partNames.length == _videoIds.length ? pick.partNames : null;

    final video = ref.watch(videoByIdProvider(_currentId));
    final loadingVideos = ref.watch(videosProvider).isLoading;
    final local = _localPath(_currentId);

    final Widget player = _resting
        ? Container(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 28),
            decoration: BoxDecoration(
              color: c.primaryContainer.withAlpha(140),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: c.primary.withAlpha(80)),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Tiempo de descanso',
                  style: t.titleMedium?.copyWith(
                    color: c.onPrimaryContainer,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: 96,
                  height: 96,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      CircularProgressIndicator(
                        value: widget.pick.restSeconds > 0
                            ? _restRemaining / widget.pick.restSeconds
                            : 0,
                        strokeWidth: 7,
                        backgroundColor: c.surface,
                      ),
                      Center(
                        child: Text(
                          '${_restRemaining}s',
                          style: t.headlineSmall?.copyWith(
                            fontWeight: FontWeight.w900,
                            color: c.onPrimaryContainer,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                if (parts != null && _index + 1 < parts.length) ...[
                  Text(
                    'Siguiente: ${parts[_index + 1]}',
                    textAlign: TextAlign.center,
                    style: t.bodyMedium?.copyWith(
                      color: c.onPrimaryContainer,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
                OutlinedButton.icon(
                  onPressed: _finishRest,
                  icon: const Icon(Icons.skip_next_rounded),
                  label: const Text('Saltar descanso'),
                ),
              ],
            ),
          )
        : (video == null && local == null)
            ? Container(
                height: 180,
                padding: const EdgeInsets.all(16),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: c.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: loadingVideos
                    ? const CircularProgressIndicator()
                    : Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Text('Vídeo no disponible en este momento'),
                          const SizedBox(height: 12),
                          if (!_isLast)
                            OutlinedButton(
                              onPressed: () {
                                if (widget.pick.restSeconds > 0) {
                                  _startRest();
                                } else {
                                  setState(() => _index++);
                                }
                              },
                              child: const Text('Saltar al siguiente'),
                            )
                          else
                            OutlinedButton(
                              onPressed: () => context.pop(),
                              child: const Text('Volver'),
                            ),
                        ],
                      ),
              )
            : ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: ColoredBox(
              color: c.surfaceContainerHighest,
              child: AppVideoPlayer(
                // La clave cambia de parte en parte: se recrea el reproductor y
                // arranca el siguiente vídeo automáticamente.
                key: ValueKey(_currentId),
                url: video?.downloadUrl,
                localPath: local,
                lockForward: true,
                autoPlay: true,
                forceAspectRatio: 16 / 9,
                maxHeight: 240,
                onCompleted: _onPartCompleted,
              ),
            ),
          );

    return Scaffold(
      appBar: AppBar(
        title: Text(pick.isWorkout ? 'Clase de hoy' : 'Ejercicio de hoy'),
      ),
      body: SafeArea(
        child: ListView(padding: const EdgeInsets.all(20), children: [
          Text(pick.name, style: t.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
          if (pick.description.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(pick.description,
                style: t.bodyMedium?.copyWith(color: c.onSurfaceVariant)),
          ],

          // Progreso de la secuencia: los vídeos se ven en orden y no se puede saltar.
          if (pick.isSequence) ...[
            const SizedBox(height: 16),
            Row(children: [
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: (_index + 1) / _videoIds.length,
                    minHeight: 6,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Text('${_index + 1}/${_videoIds.length}',
                  style: t.labelLarge?.copyWith(color: c.onSurfaceVariant)),
            ]),
            const SizedBox(height: 8),
            Text(
              'Sigue cada ejercicio en orden a tu ritmo.',
              style: t.bodySmall?.copyWith(color: c.onSurfaceVariant),
            ),
          ],

          const SizedBox(height: 16),
          player,
          const SizedBox(height: 16),

          // Lista de partes, marcando las ya vistas.
          if (parts != null) ...[
            Text('Ejercicios de la clase',
                style: t.titleSmall?.copyWith(fontWeight: FontWeight.w800)),
            const SizedBox(height: 8),
            for (var i = 0; i < parts.length; i++)
              ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                leading: Icon(
                  i < _index || _completed
                      ? Icons.check_circle
                      : (i == _index ? Icons.play_circle : Icons.circle_outlined),
                  color: (i < _index || _completed) ? ok : c.onSurfaceVariant,
                ),
                title: Text(parts[i],
                    style: t.bodyMedium?.copyWith(
                      fontWeight: i == _index ? FontWeight.w700 : FontWeight.w400,
                    )),
              ),
            const SizedBox(height: 8),
          ],

          if (_saving)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 12),
              child: Row(
                children: [
                  SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                  SizedBox(width: 12),
                  Text('Guardando tu sesión...'),
                ],
              ),
            )
          else if (_saveError != null)
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: c.errorContainer,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(
                  _saveError!,
                  style: t.bodyMedium?.copyWith(color: c.onErrorContainer),
                ),
                const SizedBox(height: 12),
                FilledButton(
                  onPressed: _persistSession,
                  child: const Text('Reintentar guardado'),
                ),
              ]),
            )
          else if (_completed)
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: ok.withAlpha(35),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: ok.withAlpha(120)),
              ),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Icon(Icons.check_circle_rounded, color: ok),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                        '¡Entrenamiento completado! Ya cuenta para tu racha de hoy.',
                        style: t.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
                  ),
                ]),
                const SizedBox(height: 12),
                FilledButton(
                  onPressed: () => context.pop(),
                  child: const Text('Volver'),
                ),
              ]),
            )
          else
            Text(
              pick.isSequence
                  ? 'Mira todos los vídeos de la clase para que cuente en tu racha.'
                  : 'Mira el vídeo completo para que cuente en tu racha.',
              style: t.bodySmall?.copyWith(color: c.onSurfaceVariant),
            ),
        ]),
      ),
    );
  }
}
