import 'package:flutter/material.dart';

import '../../models/band_chart.dart';
import '../../models/tab_song.dart';
import '../../music/create_riff.dart';
import '../../music/song_assist.dart';
import '../../music/song_by_name.dart';
import '../../music/song_level.dart';
import '../../music/technique_line.dart';
import '../../theme/riffster_theme.dart';
import '../practice/practice_chip.dart';
import 'assist_button.dart';

/// What to ask the AI for: something new, or something done with the
/// song that is open.
///
/// The form only holds the choices. Whoever owns it sends the request,
/// so this widget never decides to open a connection, and it is told
/// how that went through [busy] and [message].
class CreateForm extends StatefulWidget {
  const CreateForm({
    super.key,
    required this.openSong,
    required this.missedBars,
    required this.signedIn,
    required this.left,
    required this.busy,
    required this.message,
    required this.onSignIn,
    required this.onMake,
    required this.onMakeNamed,
    required this.onAssist,
  });

  /// The song on the stage, which the assists work on.
  final TabSong openSong;

  /// The bars of [openSong] with a miss in the last run, from zero.
  final List<int> missedBars;
  final bool signedIn;

  /// Generations left this month, or null when that is not known.
  final int? left;

  /// True while the AI is writing.
  final bool busy;

  /// Why the last request came back with nothing, or null.
  final String? message;
  final VoidCallback onSignIn;
  final ValueChanged<CreateAsk> onMake;
  final ValueChanged<NamedSongAsk> onMakeNamed;
  final void Function(SongAssist assist, AssistAsk ask) onAssist;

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

  /// True when the kind is By name: a song the player names, which is
  /// asked for with its own few choices.
  var _byName = false;
  final _namedSong = TextEditingController();
  final _namedArtist = TextEditingController();
  var _line = NamedLine.version;

  static const _keys = ['C', 'G', 'D', 'A', 'E', 'Am', 'Em'];
  static const _tempos = [80, 100, 120];

  @override
  void dispose() {
    _words.dispose();
    _namedSong.dispose();
    _namedArtist.dispose();
    super.dispose();
  }

  void _chooseKind(CreateKind kind) {
    setState(() {
      _byName = false;
      _kind = kind;
      // A song and a riff come in different lengths.
      if (!kind.barChoices.contains(_bars)) _bars = kind.barChoices.first;
    });
  }

  /// A song by name needs the name.
  bool get _canMake {
    if (_blocked != null) return false;
    return !_byName || _namedSong.text.trim().isNotEmpty;
  }

  void _make() {
    if (_byName) {
      widget.onMakeNamed(
        NamedSongAsk(
          song: _namedSong.text,
          artist: _namedArtist.text,
          line: _line,
          level: _level,
          words: _words.text,
        ),
      );
      return;
    }
    widget.onMake(
      CreateAsk(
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
  }

  /// Why nothing can be asked for right now, or null when it can.
  String? get _blocked {
    if (!widget.signedIn) return 'Sign in to use this.';
    if (widget.busy) return 'The AI is writing.';
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final message = widget.message;
    final song = widget.openSong;
    final ask = AssistAsk(
      song: song,
      level: _level,
      bars: _bars,
      missedBars: widget.missedBars,
    );
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(28, 22, 28, 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Create', style: RiffText.title),
          const SizedBox(height: 8),
          const Text(
            'The AI writes it, and it is placed on the neck and played '
            'with the band. Each one costs one generation.',
            style: RiffText.label,
          ),
          const SizedBox(height: 10),
          _accountLine(),
          const SizedBox(height: 16),
          _chips('KIND', [
            for (final kind in CreateKind.values)
              PracticeChip(
                key: Key('create-${kind.name}'),
                label: kind.label,
                selected: !_byName && kind == _kind,
                onTap: () => _chooseKind(kind),
              ),
            PracticeChip(
              key: const Key('create-by-name'),
              label: 'By name',
              selected: _byName,
              onTap: () => setState(() => _byName = true),
            ),
          ]),
          if (_byName) ..._namedSongChoices() else ..._newLineChoices(),
          const Text('SOUND', style: RiffText.caption),
          const SizedBox(height: 6),
          TextField(
            key: const Key('create-words'),
            controller: _words,
            style: RiffText.body,
            decoration: InputDecoration(
              hintText: _byName
                  ? 'Anything else, such as "just the chorus"'
                  : 'A short line about the sound you want',
            ),
          ),
          const SizedBox(height: 16),
          FilledButton(
            key: const Key('create-make'),
            onPressed: _canMake ? _make : null,
            child: Text(widget.busy ? 'Writing…' : 'Make'),
          ),
          const SizedBox(height: 22),
          const Text('WITH THE OPEN SONG', style: RiffText.caption),
          const SizedBox(height: 6),
          Text(
            song.title,
            key: const Key('create-open-song'),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: RiffText.body,
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final assist in SongAssist.values)
                AssistButton(
                  assist: assist,
                  blocked: _blocked ?? whyNot(assist, ask),
                  onPressed: () => widget.onAssist(assist, ask),
                ),
            ],
          ),
          if (message != null) ...[
            const SizedBox(height: 14),
            Text(
              message,
              key: const Key('create-message'),
              style: RiffText.label,
            ),
          ],
        ],
      ),
    );
  }

  /// What a new line is made of. The AI is told all of it.
  List<Widget> _newLineChoices() {
    return [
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
      _levelChips(),
      _chips('BARS', [
        for (final bars in _kind.barChoices)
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
            label: feel.label,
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
    ];
  }

  /// What a song by name is made of. The key, the tempo, the length,
  /// and the feel are the song's own, so they are not asked for.
  List<Widget> _namedSongChoices() {
    final instrument = widget.openSong.instrument;
    return [
      Row(
        children: [
          Expanded(
            child: _field(
              'SONG',
              key: const Key('create-named-song'),
              controller: _namedSong,
              hint: 'The name of the song',
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: _field(
              'ARTIST',
              key: const Key('create-named-artist'),
              controller: _namedArtist,
              hint: 'Who plays it',
            ),
          ),
        ],
      ),
      _chips('WHAT TO PLAY', [
        for (final line in NamedLine.values)
          PracticeChip(
            key: Key('create-line-${line.name}'),
            label: line.labelFor(instrument),
            selected: line == _line,
            onTap: () => setState(() => _line = line),
          ),
      ]),
      _levelChips(),
    ];
  }

  Widget _levelChips() {
    return _chips('LEVEL', [
      for (final level in SongLevel.values)
        PracticeChip(
          key: Key('create-level-${level.name}'),
          label: level.label,
          selected: level == _level,
          onTap: () => setState(() => _level = level),
        ),
    ]);
  }

  Widget _field(
    String caption, {
    required Key key,
    required TextEditingController controller,
    required String hint,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(caption, style: RiffText.caption),
          const SizedBox(height: 6),
          TextField(
            key: key,
            controller: controller,
            // Make lights up once the song has a name.
            onChanged: (_) => setState(() {}),
            style: RiffText.body,
            decoration: InputDecoration(hintText: hint, isDense: true),
          ),
        ],
      ),
    );
  }

  /// Who is paying for this: a way to sign in, or what the login has
  /// left.
  Widget _accountLine() {
    if (!widget.signedIn) {
      return Row(
        children: [
          const Text('Sign in to use Create.', style: RiffText.label),
          const SizedBox(width: 12),
          OutlinedButton(
            key: const Key('create-sign-in'),
            onPressed: widget.onSignIn,
            child: const Text('Sign in'),
          ),
        ],
      );
    }
    final left = widget.left;
    return Text(
      left == null
          ? 'Generations come back on the 1st of each month.'
          : '$left ${left == 1 ? 'generation' : 'generations'} left this month.',
      key: const Key('create-left'),
      style: RiffText.label,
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
