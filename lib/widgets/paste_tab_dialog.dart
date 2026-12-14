import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../import/text_tab.dart';
import '../models/instrument.dart';
import '../models/tab_song.dart';
import '../theme/riffster_theme.dart';
import 'room.dart';
import 'segment_switch.dart';

/// Asks for a tab typed as text and returns it as a song for
/// [playing]. Null when the dialog is closed without one.
///
/// [text] and [name] fill the fields to start with, which is how a
/// `.txt` file picked from disk arrives here.
Future<TabSong?> showPasteTab(
  BuildContext context, {
  required Instrument playing,
  String text = '',
  String name = '',
}) {
  return showDialog<TabSong>(
    context: context,
    builder: (context) => _PasteTab(playing: playing, text: text, name: name),
  );
}

class _PasteTab extends StatefulWidget {
  const _PasteTab({
    required this.playing,
    required this.text,
    required this.name,
  });

  final Instrument playing;
  final String text;
  final String name;

  @override
  State<_PasteTab> createState() => _PasteTabState();
}

class _PasteTabState extends State<_PasteTab> {
  late final _text = TextEditingController(text: widget.text);
  late final _name = TextEditingController(text: widget.name);
  final _tempo = TextEditingController(text: '100');
  var _dash = DashWorth.fitBars;

  @override
  void dispose() {
    _text.dispose();
    _name.dispose();
    _tempo.dispose();
    super.dispose();
  }

  /// The tab as it reads right now, or why it does not. Read again on
  /// every keystroke, which is cheap: a tab is a few hundred lines.
  ({TabSong? song, String line}) get _read {
    if (_text.text.trim().isEmpty) {
      return (song: null, line: 'Paste a tab above.');
    }
    final tempo = int.tryParse(_tempo.text);
    if (tempo == null || tempo < 30 || tempo > 300) {
      return (song: null, line: 'The tempo is a number from 30 to 300.');
    }
    try {
      final song = readTextTab(
        _text.text,
        title: _name.text.trim(),
        tempoBpm: tempo,
        playing: widget.playing,
        dash: _dash,
      );
      final bars = song.bars.length;
      final notes = song.notes.length;
      final counted =
          '$bars ${bars == 1 ? 'bar' : 'bars'} · '
          '$notes ${notes == 1 ? 'note' : 'notes'}';
      return song.title.isEmpty
          ? (song: null, line: '$counted · give it a name')
          : (song: song, line: counted);
    } on FormatException catch (error) {
      return (song: null, line: error.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final read = _read;
    return Dialog(
      backgroundColor: Colors.transparent,
      child: GlassPanel(
        padding: const EdgeInsets.fromLTRB(24, 22, 24, 16),
        child: SizedBox(
          width: 620,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Paste a tab', style: RiffText.title),
              const SizedBox(height: 6),
              Text(
                '${widget.playing.stringCount} lines of dashes, top string '
                'first. The notes are exact. The rhythm is a best guess, '
                'because a text tab does not write one.',
                style: RiffText.label,
              ),
              const SizedBox(height: 12),
              TextField(
                key: const Key('paste-text'),
                controller: _text,
                onChanged: (_) => setState(() {}),
                minLines: 8,
                maxLines: 8,
                // A tab only lines up in a font where every letter is
                // the same width.
                style: RiffText.body.copyWith(
                  fontFamily: 'Consolas',
                  fontFamilyFallback: const ['Courier New', 'monospace'],
                  fontSize: 13,
                ),
                decoration: const InputDecoration(
                  hintText: 'G|-------2-----|\nD|---2-5---5---|',
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      key: const Key('paste-name'),
                      controller: _name,
                      onChanged: (_) => setState(() {}),
                      style: RiffText.body,
                      decoration: const InputDecoration(
                        labelText: 'Name',
                        isDense: true,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  SizedBox(
                    width: 90,
                    child: TextField(
                      key: const Key('paste-tempo'),
                      controller: _tempo,
                      onChanged: (_) => setState(() {}),
                      keyboardType: TextInputType.number,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      style: RiffText.body,
                      decoration: const InputDecoration(
                        labelText: 'Tempo',
                        isDense: true,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              SegmentSwitch<DashWorth>(
                choices: DashWorth.values,
                label: (dash) => dash.label,
                choiceKey: (dash) => Key('paste-dash-${dash.name}'),
                selected: _dash,
                onSelected: (dash) => setState(() => _dash = dash),
              ),
              const SizedBox(height: 12),
              Text(
                read.line,
                key: const Key('paste-line'),
                style: RiffText.label,
              ),
              const SizedBox(height: 10),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Cancel'),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    key: const Key('paste-open'),
                    onPressed: read.song == null
                        ? null
                        : () => Navigator.pop(context, read.song),
                    child: const Text('Open'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
