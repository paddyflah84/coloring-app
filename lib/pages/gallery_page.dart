import 'dart:typed_data';

import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';

import '../app_settings.dart';
import '../art/page_catalog.dart';
import '../celebrate/cheer.dart';
import '../paint/page_store.dart';
import 'colouring_page.dart';
import 'settings_page.dart';

class _Section {
  const _Section(this.folder, this.label, this.cover, this.colour);

  /// Null shows every picture.
  final String? folder;
  final String label;
  final String? cover;
  final Color colour;
}

const _sections = [
  _Section(null, 'All', null, Color(0xFFFFD166)),
  _Section('farm', 'Farm', 'cow', Color(0xFFFFD6A5)),
  _Section('zoo', 'Zoo', 'lion', Color(0xFFFFB4A2)),
  _Section('pond', 'Pond', 'duck', Color(0xFF9EE6E0)),
  _Section('trains', 'Trains', 'train', Color(0xFFA0C4FF)),
  _Section('machines', 'Machines', 'digger', Color(0xFFB9E4A6)),
];

class GalleryPage extends StatefulWidget {
  const GalleryPage({
    super.key,
    required this.settings,
    required this.store,
    required this.cheer,
  });

  final AppSettings settings;
  final PageStore store;
  final Cheer cheer;

  @override
  State<GalleryPage> createState() => _GalleryPageState();
}

class _GalleryPageState extends State<GalleryPage> {
  List<ArtPage> _pages = [];
  _Section _section = _sections.first;
  Map<String, Uint8List> _thumbs = {};

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<void> _refresh() async {
    if (_pages.isEmpty) {
      final pages = await loadCatalog();
      if (!mounted) return;
      setState(() => _pages = pages);
    }
    // Pictures show at once; saved colouring drops in when it has loaded.
    final pages = _pages;
    final loaded = await Future.wait([
      for (final p in pages) widget.store.loadThumb(p.id),
    ]);
    if (!mounted) return;
    setState(() {
      _thumbs = {
        for (final (i, p) in pages.indexed) p.id: ?loaded[i],
      };
    });
  }

  Future<void> _open(ArtPage page) async {
    await Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => ColouringPage(
        page: page,
        settings: widget.settings,
        store: widget.store,
        cheer: widget.cheer,
      ),
    ));
    await _refresh();
  }

  @override
  Widget build(BuildContext context) {
    final folder = _section.folder;
    final shown = folder == null
        ? _pages
        : _pages.where((p) => p.section == folder).toList();
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            SizedBox(
              height: 72,
              child: Row(
                children: [
                  const SizedBox(width: 72),
                  const Expanded(
                    child: Text(
                      'Pick a picture!',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 28, fontWeight: FontWeight.w800),
                    ),
                  ),
                  HoldButton(
                    onHeld: () => Navigator.of(context).push(MaterialPageRoute<void>(
                      builder: (_) => SettingsPage(settings: widget.settings),
                    )),
                  ),
                ],
              ),
            ),
            // A ribbon that scrolls sideways. On a phone the last tab peeks
            // in at the edge, which shows there are more.
            SizedBox(
              height: 108,
              child: LayoutBuilder(builder: (context, box) {
                const gutter = 10.0;
                final fitAll = (box.maxWidth - 2 * gutter) / _sections.length;
                final width = fitAll >= 96 ? fitAll : 92.0;
                return SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: gutter),
                  child: Row(
                    children: [
                      for (final s in _sections) SizedBox(width: width, child: _tab(s)),
                    ],
                  ),
                );
              }),
            ),
            Expanded(
              child: GridView.builder(
                // A new key per section starts each one at the top.
                key: ValueKey(_section.label),
                padding: const EdgeInsets.fromLTRB(14, 8, 14, 24),
                gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                  maxCrossAxisExtent: 240,
                  mainAxisSpacing: 14,
                  crossAxisSpacing: 14,
                ),
                itemCount: shown.length,
                itemBuilder: (context, i) => _tile(shown[i]),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _tab(_Section section) {
    final selected = section == _section;
    final cover = section.cover;
    return Semantics(
      label: '${section.label} pictures',
      button: true,
      selected: selected,
      excludeSemantics: true,
      child: Padding(
        padding: const EdgeInsets.all(4),
        child: Material(
          color: selected ? section.colour : Colors.white,
          elevation: selected ? 4 : 1,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: selected
                ? const BorderSide(color: Color(0xFF2B2B3D), width: 3)
                : BorderSide.none,
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => setState(() => _section = section),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                SizedBox.square(
                  dimension: 66,
                  child: cover == null
                      ? const Icon(Icons.apps_rounded, size: 52)
                      : ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: SvgPicture.asset('$kPagesFolder${section.folder}/$cover.svg'),
                        ),
                ),
                Text(
                  section.label,
                  maxLines: 1,
                  style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _tile(ArtPage page) {
    final thumb = _thumbs[page.id];
    return Semantics(
      label: page.word,
      button: true,
      child: Material(
        color: Colors.white,
        elevation: 3,
        borderRadius: BorderRadius.circular(22),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => _open(page),
          child: Padding(
            padding: const EdgeInsets.all(8),
            // The tile's radius less the padding, so both curves run parallel.
            child: ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: thumb != null
                  ? Image.memory(thumb, gaplessPlayback: true)
                  : page.isSvg
                  ? SvgPicture.asset(page.asset)
                  : Image.asset(page.asset, cacheWidth: 500),
            ),
          ),
        ),
      ),
    );
  }
}

/// The grown-ups' gear: only opens after being held for three seconds.
class HoldButton extends StatefulWidget {
  const HoldButton({super.key, required this.onHeld});

  final VoidCallback onHeld;

  @override
  State<HoldButton> createState() => _HoldButtonState();
}

class _HoldButtonState extends State<HoldButton> with SingleTickerProviderStateMixin {
  late final AnimationController _hold = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 3),
  )..addStatusListener((s) {
      if (s != AnimationStatus.completed) return;
      _hold.reset();
      widget.onHeld();
    });

  @override
  void dispose() {
    _hold.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Grown-ups: hold for settings',
      button: true,
      child: Listener(
        onPointerDown: (_) => _hold.forward(from: 0),
        onPointerUp: (_) => _hold.reset(),
        onPointerCancel: (_) => _hold.reset(),
        child: SizedBox.square(
          dimension: 72,
          child: Stack(
            alignment: Alignment.center,
            children: [
              const Icon(Icons.settings_rounded, size: 30, color: Color(0xFF9A93A8)),
              SizedBox.square(
                dimension: 52,
                child: AnimatedBuilder(
                  animation: _hold,
                  builder: (context, _) =>
                      CircularProgressIndicator(value: _hold.value, strokeWidth: 5),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
