import 'package:flutter/material.dart';

import '../../models/band_chart.dart';
import '../../models/instrument.dart';
import '../../models/tab_song.dart';
import '../../music/create_riff.dart';
import '../../music/song_level.dart';
import '../../music/technique_line.dart';
import '../../theme/riffster_theme.dart';
import '../practice/practice_chip.dart';

/// The request, and the answer once it can be played.
///
/// [send] is how the words leave the machine. A test passes its own,
/// so this widget never decides to open a connection.
class CreateForm extends StatefulWidget {
  const CreateForm({
    super.key,
    required this.instrument,
    required this.send,
    required this.onSong,
  });

  final Instrument instrument;
  final Future<String> Function(String prompt) send;
  final ValueChanged<TabSong> onSong;

  @override
  State<CreateForm> createState() => _CreateFormState();
}

class _CreateFormState extends State<CreateForm> {
  var _kind = CreateKind.riff;
  var _keyName = 'E';
  var _tempo = 100;
  var _level = SongLevel.medium;
  var _bars = 4;
  var _feel = BandFeel.rock;
  final _techniques = <TechniqueKind>{};
  final _words = TextEditingController();
  var _busy = false;
  String? _message;

  static const _keys = ['C', 'G', 'D', 'A', 'E', 'Am', 'Em'];
  static const _tempos = [80, 100, 120];
  static const _barChoices = [2, 4, 8];

  @override
  void dispose() {
    _words.dispose();
    super.dispose();
  }

  Future<void> _make() async {
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      final checked = await askForRiff(
        send: widget.send,
        instrument: widget.instrument,
        ask: CreateAsk(
          kind: _kind,
          keyName: _keyName,
          tempoBpm: _tempo,
          level: _level,
          bars: _bars,
          feel: _feel,
          techniques: {..._techniques},
          words: _words.text,
        ),
      );
      if (!mounted) return;
      final song = checked.song;
      if (song != null) {
        widget.onSong(song);
        return;
      }
      setState(() => _message = checked.problem);
    } on StateError catch (error) {
      if (mounted) setState(() => _message = error.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(28, 22, 28, 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Create', style: RiffText.title),
          const SizedBox(height: 8),
          const Text(
            'An original line, placed on the neck and played with the band. A debug build only.',
            style: RiffText.label,
          ),
          const SizedBox(height: 16),
          _chips('KIND', [
            for (final kind in CreateKind.values)
              PracticeChip(
                key: Key('create-${kind.name}'),
                label: kind.label,
                selected: kind == _kind,
                onTap: () => setState(() => _kind = kind),
              ),
          ]),
          _chips('KEY', [
            for (final name in _keys)
              PracticeChip(
                key: Key('create-key-$name'),
                label: name,
                selected: name == _keyName,
                onTap: () => setState(() => _keyName = name),
              ),
          ]),
          _chips('TEMPO', [
            for (final tempo in _tempos)
              PracticeChip(
                key: Key('create-tempo-$tempo'),
                label: '$tempo',
                selected: tempo == _tempo,
                onTap: () => setState(() => _tempo = tempo),
              ),
          ]),
          _chips('LEVEL', [
            for (final level in SongLevel.values)
              PracticeChip(
                key: Key('create-level-${level.name}'),
                label: level.label,
                selected: level == _level,
                onTap: () => setState(() => _level = level),
              ),
          ]),
          _chips('BARS', [
            for (final bars in _barChoices)
              PracticeChip(
                key: Key('create-bars-$bars'),
                label: '$bars',
                selected: bars == _bars,
                onTap: () => setState(() => _bars = bars),
              ),
          ]),
          _chips('FEEL', [
            for (final feel in BandFeel.values)
              PracticeChip(
                key: Key('create-feel-${feel.name}'),
                label: _feelLabel(feel),
                selected: feel == _feel,
                onTap: () => setState(() => _feel = feel),
              ),
          ]),
          _chips('FEATURE', [
            for (final kind in TechniqueKind.values)
              PracticeChip(
                key: Key('create-tech-${kind.name}'),
                label: kind.label,
                selected: _techniques.contains(kind),
                onTap: () => setState(() {
                  if (!_techniques.add(kind)) _techniques.remove(kind);
                }),
              ),
          ]),
          const Text('SOUND', style: RiffText.caption),
          const SizedBox(height: 6),
          TextField(
            key: const Key('create-words'),
            controller: _words,
            style: RiffText.body,
            decoration: const InputDecoration(
              hintText: 'A short line about the sound you want',
            ),
          ),
          const SizedBox(height: 16),
          FilledButton(
            key: const Key('create-make'),
            onPressed: _busy ? null : _make,
            child: Text(_busy ? 'Writing…' : 'Make'),
          ),
          if (_message != null) ...[
            const SizedBox(height: 12),
            Text(
              _message!,
              key: const Key('create-message'),
              style: RiffText.label,
            ),
          ],
        ],
      ),
    );
  }

  Widget _chips(String caption, List<Widget> chips) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(caption, style: RiffText.caption),
          const SizedBox(height: 6),
          PracticeChips(children: chips),
        ],
      ),
    );
  }
}

String _feelLabel(BandFeel feel) {
  return switch (feel) {
    BandFeel.rock => 'Rock',
    BandFeel.shuffle => 'Shuffle',
    BandFeel.funk => 'Funk',
    BandFeel.reggae => 'Reggae',
    BandFeel.soul => 'Soul',
    BandFeel.swing => 'Swing',
    BandFeel.disco => 'Disco',
    BandFeel.gallop => 'Gallop',
    BandFeel.latin => 'Latin',
    BandFeel.ballad => 'Ballad',
    BandFeel.punk => 'Punk',
    BandFeel.hipHop => 'Hip-hop',
    BandFeel.waltz => 'Waltz',
  };
}
