// Settings (015 decisions 5, 6, 25-26, 29): the chat model (installed, offered, your own), the
// tone with change prompts, Export, first run again, and Delete everything, which asks once,
// naming what goes, and then stops the engine and removes it all. Opened from the gear in the top bar.

import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'journal.dart' show SaveNote;
import 'monitor_parts.dart';
import 'monitor_state.dart';
import 'theme.dart';

/// What the window can ask of the engine and of itself; every one is optional.
class MonitorActions {
  const MonitorActions({
    this.chime,
    this.setTone,
    this.watchModel,
    this.fetchModel,
    this.useModel,
    this.export,
    this.forget,
    this.finishFirstRun,
    this.showFirstRun,
    this.openFolder,
    this.writeNote,
    this.day,
    this.session,
  });

  final Future<String?> Function()? chime;
  final Future<String?> Function(bool on)? setTone;
  final void Function(bool on)? watchModel; // poll `model` each second while a page shows it
  final Future<String?> Function({bool small})? fetchModel;
  final Future<String?> Function(String file)? useModel;
  final Future<(String?, String?)> Function()? export; // the reason it failed, or the folder
  final Future<String?> Function()? forget;
  final VoidCallback? finishFirstRun;
  final VoidCallback? showFirstRun;
  final void Function(String path)? openFolder; // in the system's file manager
  final SaveNote? writeNote; // `journal_add`: the reason it failed, and the crisis reply if any (019)
  final Future<String?> Function(String? date)? day; // Look back's Day: that date, or today (019)
  final Future<String?> Function(int session)? session; // one sitting, in Look back
}

/// What Delete everything removes, named in its one confirm (decision 5).
const deleteWhat = 'Every recording and every check-in, mark, journal note and chat; your settings, '
    'logs and usual range; and the key that encrypts them. Downloaded chat models are kept. '
    'This cannot be undone.';

const deletingText = 'Deleting… the engine stops and removes everything.';

class SettingsSheet extends StatefulWidget {
  const SettingsSheet({super.key, required this.state, required this.actions, required this.onClose, this.connected = true});
  final MonitorState state;
  final MonitorActions actions;
  final VoidCallback onClose;
  final bool connected;

  @override
  State<SettingsSheet> createState() => _SettingsSheetState();
}

class _SettingsSheetState extends State<SettingsSheet> {
  String? _folder;
  String? _exportError;
  bool _exporting = false;
  String? _modelError;

  @override
  void initState() {
    super.initState();
    widget.actions.watchModel?.call(true);
  }

  @override
  void dispose() {
    widget.actions.watchModel?.call(false);
    super.dispose();
  }

  Future<void> _export() async {
    setState(() => _exporting = true);
    final (error, folder) = await (widget.actions.export?.call() ?? Future<(String?, String?)>.value(('not connected', null)));
    if (!mounted) return;
    setState(() {
      _exporting = false;
      _exportError = error;
      _folder = folder;
    });
  }

  Future<void> _fetch() async {
    final error = await widget.actions.fetchModel?.call(small: false);
    if (mounted) setState(() => _modelError = error);
  }

  Future<void> _use(String file) async {
    final error = await widget.actions.useModel?.call(file);
    if (mounted) setState(() => _modelError = error);
  }

  Future<void> _delete() async {
    // Cancel holds the focus, so Enter keeps everything; the delete is a plain ink outline, never
    // the amber of a page's one primary action (ux pass Se3).
    final sure = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: sheet,
        title: const Text('Delete everything?', style: TextStyle(fontSize: 20, color: ink)),
        content: const SizedBox(width: 420, child: Text(deleteWhat, key: Key('delete-what'), style: bodyText)),
        actions: [
          MButton('Cancel', key: const Key('cancel-delete'), autofocus: true, onPressed: () => Navigator.of(context).pop(false)),
          MButton('Delete everything now', key: const Key('confirm-delete'), strong: true, onPressed: () => Navigator.of(context).pop(true)),
        ],
      ),
    );
    if (sure != true || !mounted) return;
    await widget.actions.forget?.call();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.state;
    return Material(
      key: const Key('settings-sheet'),
      color: sheetRaised,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18), side: const BorderSide(color: hairline)),
      elevation: 2,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(22, 14, 10, 4),
          child: Row(children: [
            const Expanded(child: Text('Settings', style: TextStyle(fontSize: 20, letterSpacing: -.2))),
            IconButton(key: const Key('settings-close'), onPressed: widget.onClose, tooltip: 'Close', icon: const Icon(Icons.close, size: 18, color: inkSoft)),
          ]),
        ),
        Expanded(
          child: s.forgetting
              ? const Center(child: Text(deletingText, style: TextStyle(fontSize: 14, color: inkSoft)))
              : SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  _model(s.model),
                  const SizedBox(height: 12),
                  _section('Check-in prompts', [
                    Row(children: [
                      const Expanded(child: Text('A soft tone when a change prompt appears', style: TextStyle(fontSize: 13.5))),
                      Switch(key: const Key('settings-tone'), value: s.tone, onChanged: widget.connected ? widget.actions.setTone : null),
                    ]),
                    const Text('Never in quiet times. The prompt itself shows on the strip.', style: smallCaption),
                  ]),
                  const SizedBox(height: 12),
                  _section('Export', [
                    const Text(
                      'Writes everything as plain files to a new folder in Documents: every measure per minute and per '
                      'second, the raw samples, your notes and check-ins, and a README. The copies are not encrypted, so '
                      'keep them somewhere private.',
                      style: bodyText,
                    ),
                    const SizedBox(height: 10),
                    Row(children: [
                      MButton(_exporting ? 'Exporting…' : 'Export', key: const Key('export'), onPressed: widget.connected && !_exporting ? _export : null),
                    ]),
                    if (_folder != null) ...[
                      // where it went, and the way there (ux pass Se2)
                      const SizedBox(height: 10),
                      const Text('Exported to', style: smallCaption),
                      const SizedBox(height: 2),
                      SelectableText(_folder!, key: const Key('export-folder'), style: const TextStyle(fontFamily: mono, fontSize: 12, color: ink)),
                      if (widget.actions.openFolder != null) ...[
                        const SizedBox(height: 8),
                        Row(children: [
                          MButton('Open folder', key: const Key('open-export'), ghost: true, onPressed: () => widget.actions.openFolder!(_folder!)),
                        ]),
                      ],
                    ],
                    if (_exportError != null) ...[const SizedBox(height: 8), Text('Export did not finish: $_exportError', style: smallCaption)],
                  ]),
                  const SizedBox(height: 12),
                  _section('First run', [
                    const Text('The welcome, privacy, chat model and headband pages.', style: smallCaption),
                    const SizedBox(height: 8),
                    Row(children: [
                      MButton('Show them again', ghost: true, onPressed: () {
                        widget.actions.showFirstRun?.call();
                        widget.onClose();
                      }),
                    ]),
                  ]),
                  const SizedBox(height: 12),
                  _section('Delete everything', [
                    const Text(
                      'Removes everything MuFuse keeps on this computer, and the key that encrypts it, in one go.',
                      style: bodyText,
                    ),
                    const SizedBox(height: 10),
                    Row(children: [
                      MButton('Delete everything…', key: const Key('delete-everything'), strong: true, onPressed: widget.connected ? _delete : null),
                    ]),
                    if (!widget.connected) ...[
                      const SizedBox(height: 6),
                      const Text('Needs the engine running: it stops itself, then deletes.', style: smallCaption),
                    ],
                  ]),
                ]),
                ),
        ),
      ]),
    );
  }

  Widget _section(String title, List<Widget> children) => MCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [Cap(title), const SizedBox(height: 8), ...children]),
      );

  Widget _model(ModelStatus? m) {
    if (m == null) {
      return _section('Chat model', [
        Text(widget.connected ? 'Asking the engine…' : noEngineText, style: muted),
      ]);
    }
    final progress = m.progress;
    final installed = m.installed;
    // friendly names first; the file names small, where they help (ux pass G4, Se1)
    return _section('Chat model', [
      Text(
        installed != null
            ? 'In use: ${modelName(installed)}'
            : m.own.isEmpty
                ? 'No chat model yet. Chat answers from its notes until there is one.'
                : 'No chat model chosen yet. Pick one below, or download the recommended one.',
        key: const Key('model-installed'),
        style: const TextStyle(fontSize: 13.5, height: 1.45),
      ),
      if (installed != null) Text(installed, style: const TextStyle(fontFamily: mono, fontSize: minMono, color: caption)),
      const SizedBox(height: 8),
      Tooltip(
        message: 'Licence: ${m.licence}',
        child: Text('Recommended: ${m.offerTitle} · about ${m.offerGb} GB', key: const Key('model-offer'), style: smallCaption),
      ),
      if (m.fetching) ...[
        const SizedBox(height: 10),
        ThinBar(progress ?? 0),
        const SizedBox(height: 4),
        Text(progress == null ? 'Starting the download…' : 'Downloading · ${m.progressText}', style: smallCaption),
      ] else if (m.installed == null || m.installed != m.offerName) ...[
        const SizedBox(height: 10),
        Row(children: [MButton(m.error == null ? 'Download' : 'Try again', key: const Key('model-download'), onPressed: _fetch)]),
      ],
      if ((m.error ?? _modelError) != null) ...[
        const SizedBox(height: 6),
        Text('The download stopped: ${m.error ?? _modelError}', style: const TextStyle(fontSize: 12, color: inkSoft)),
      ],
      const SizedBox(height: 12),
      Row(children: [
        const Expanded(child: Cap('In the models folder')),
        if (m.folder != null && widget.actions.openFolder != null)
          MButton('Open the models folder', key: const Key('open-models'), ghost: true, small: true, onPressed: () => widget.actions.openFolder!(m.folder!)),
      ]),
      if (m.own.isEmpty)
        const Padding(padding: EdgeInsets.only(top: 6), child: Text('Nothing there yet.', style: smallCaption)),
      for (final file in m.own)
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(modelName(file), key: Key('own-$file'), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13)),
                Text(file, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontFamily: mono, fontSize: minMono, color: caption)),
              ]),
            ),
            const SizedBox(width: 8),
            m.installed == file
                ? const Text('in use', style: smallCaption)
                : MButton('Use', key: Key('use-$file'), ghost: true, onPressed: () => unawaited(_use(file))),
          ]),
        ),
      const SizedBox(height: 6),
      const Text('Any .gguf file you put in the models folder is listed here, with the same rules.', style: smallCaption),
    ]);
  }
}
