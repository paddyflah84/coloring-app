import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../app_settings.dart';
import '../art/line_art.dart';
import '../art/page_catalog.dart';
import '../celebrate/celebration.dart';
import '../celebrate/cheer.dart';
import '../paint/brush.dart';
import '../paint/canvas_controller.dart';
import '../paint/canvas_view.dart';
import '../paint/page_store.dart';
import '../trace/letters.dart';
import '../trace/trace_controller.dart';
import '../trace/word_bank.dart';
import '../trace/word_strip.dart';
import 'palette.dart';

class ColouringPage extends StatefulWidget {
  const ColouringPage({
    super.key,
    required this.page,
    required this.settings,
    required this.store,
    required this.cheer,
  });

  final ArtPage page;
  final AppSettings settings;
  final PageStore store;
  final Cheer cheer;

  @override
  State<ColouringPage> createState() => _ColouringPageState();
}

class _ColouringPageState extends State<ColouringPage> with WidgetsBindingObserver {
  final _party = GlobalKey<CelebrationOverlayState>();
  /// The picture's word, then related words, traced one after another.
  late List<String> _words = [widget.page.word];
  int _wordIndex = 0;
  int _round = 0;
  late TraceController _trace = _tracer(_words.first);
  final List<TraceController> _oldTracers = [];
  Timer? _nextWord;

  /// Pause after the hooray before the next word arrives.
  static const Duration kNextWordDelay = Duration(milliseconds: 3400);

  /// Below this height a picture beside the word would be smaller than one
  /// above it, and the tool column would not fit.
  static const double kMinSideBySideHeight = 560;
  LineArt? _art;
  CanvasController? _canvas;
  Object? _error;
  Tool _tool = Tool.marker;
  Brush _brush = kColourBrushes.first;
  double _width = 64;
  bool _leaving = false;
  bool _keeping = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _load();
    _loadWords();
  }

  Future<void> _loadWords() async {
    final words = (await WordBank.load()).wordsFor(widget.page);
    if (mounted) setState(() => _words = words);
  }

  TraceController _tracer(String word) =>
      TraceController(word, tolerance: widget.settings.traceTolerance);

  void _showWord(int index, {bool say = true}) {
    _nextWord?.cancel();
    setState(() {
      // The old strip may still be sliding out, so its controller is kept
      // until the page closes.
      _oldTracers.add(_trace);
      _wordIndex = index;
      _round++;
      _trace = _tracer(_words[index]);
    });
    if (say) widget.cheer.say(_words[index]);
  }

  Future<void> _load() async {
    try {
      final art = await LineArt.load(widget.page);
      if (!mounted) return art.dispose();
      final canvas = CanvasController(art, store: widget.store, pageId: widget.page.id);
      _art = art;
      _canvas = canvas;
      await canvas.restore();
      if (mounted) setState(() {});
    } catch (e) {
      debugPrint('Could not open ${widget.page.asset}: $e');
      if (mounted) setState(() => _error = e);
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Android may close the app at any time once it is in the background.
    if (state != AppLifecycleState.resumed) _canvas?.save();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _canvas?.dispose();
    _art?.dispose();
    _nextWord?.cancel();
    _trace.dispose();
    for (final t in _oldTracers) {
      t.dispose();
    }
    super.dispose();
  }

  Future<void> _goHome() async {
    if (_leaving) return;
    _leaving = true;
    _canvas?.end();
    await _canvas?.save();
    if (mounted) Navigator.of(context).pop();
  }

  /// Keeps a finished copy in My pictures, then gives a fresh page. Undo can
  /// still bring the colouring back.
  Future<void> _keep() async {
    final canvas = _canvas;
    if (canvas == null || _keeping) return;
    setState(() => _keeping = true);
    try {
      final pngs = await canvas.finished();
      if (pngs == null || !mounted) return;
      await widget.store.keep(widget.page.id, pngs.$1, pngs.$2);
      if (!mounted) return;
      _party.currentState?.word('Saved!');
      widget.cheer.saved();
      canvas.clear();
    } catch (e) {
      debugPrint('Could not keep ${widget.page.id}: $e');
    } finally {
      if (mounted) setState(() => _keeping = false);
    }
  }

  void _letterDone(String character, Offset at) {
    _party.currentState?.letter(at);
    // The last letter hands over to the whole-word celebration.
    if (!_trace.isDone) widget.cheer.letter(character);
  }

  void _wordDone() {
    _party.currentState?.word('Hooray!');
    widget.cheer.word(_trace.word);
    if (_wordIndex + 1 < _words.length) {
      _nextWord = Timer(kNextWordDelay, () {
        if (mounted) _showWord(_wordIndex + 1);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      // Swiping in from the edge while colouring must not close the picture.
      canPop: false,
      child: Scaffold(
        body: CelebrationOverlay(
          key: _party,
          child: SafeArea(
            child: LayoutBuilder(builder: (context, box) {
              final wide = box.maxWidth >= box.maxHeight * 1.3 &&
                  box.maxHeight >= kMinSideBySideHeight;
              return wide ? _sideBySide(box) : _stacked(box);
            }),
          ),
        ),
      ),
    );
  }

  /// Phones, and tablets held upright: everything in one column.
  Widget _stacked(BoxConstraints box) {
    // Words on two lines need more room, so the picture gives some
    // up. Decided for the whole list, so it does not jump between words.
    final twoLines = _words.any((w) => splitWord(w).length > 1);
    final share = twoLines ? 0.39 : 0.46;
    final side = math.min(box.maxWidth - 16, box.maxHeight * share);
    return Column(
      children: [
        _topBar(),
        SizedBox.square(dimension: side, child: _picture()),
        Expanded(child: _wordRow()),
        _tools(Axis.horizontal),
        _palette(),
        const SizedBox(height: 4),
      ],
    );
  }

  /// Tablets on their side: the picture with its paints on the left, the
  /// word on the right. A square picture in one column would be tiny there.
  Widget _sideBySide(BoxConstraints box) {
    const toolColumn = 72.0;
    final side = math.min(
      box.maxHeight - Palette.height - 20,
      box.maxWidth * 0.6 - toolColumn,
    );
    return Row(
      children: [
        SizedBox(
          width: toolColumn + side,
          child: Column(
            children: [
              const SizedBox(height: 8),
              Row(
                children: [
                  SizedBox(width: toolColumn, height: side, child: _tools(Axis.vertical)),
                  SizedBox.square(dimension: side, child: _picture()),
                ],
              ),
              const Spacer(),
              _palette(),
              const SizedBox(height: 4),
            ],
          ),
        ),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(left: 12),
            child: Column(
              children: [
                _topBar(),
                Expanded(child: _wordRow()),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _palette() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6),
      child: Palette(
        selected: _brush,
        onSelect: (b) => setState(() {
          _brush = b;
          // Choosing a colour means wanting to use it.
          if (_tool == Tool.eraser) _tool = Tool.marker;
        }),
      ),
    );
  }

  Widget _picture() {
    final canvas = _canvas;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        boxShadow: const [BoxShadow(color: Color(0x22000000), blurRadius: 10)],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(18),
        child: _error != null
            ? const Center(child: Icon(Icons.broken_image_rounded, size: 80))
            : canvas == null
            ? const Center(child: CircularProgressIndicator())
            : CanvasView(
                controller: canvas,
                tool: _tool,
                brush: _brush,
                brushWidth: _width,
                stayInside: widget.settings.stayInside,
              ),
      ),
    );
  }

  Widget _topBar() {
    final canvas = _canvas;
    return SizedBox(
      height: 60,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8),
        child: Row(
          children: [
            BigButton(icon: Icons.home_rounded, label: 'Home', onTap: _goHome),
            const Spacer(),
            if (canvas != null)
              ListenableBuilder(
                listenable: canvas,
                builder: (context, _) => BigButton(
                  icon: Icons.undo_rounded,
                  label: 'Undo',
                  onTap: canvas.canUndo ? canvas.undo : null,
                ),
              ),
            const SizedBox(width: 8),
            if (canvas != null)
              ListenableBuilder(
                listenable: canvas,
                builder: (context, _) => BigButton(
                  icon: Icons.star_rounded,
                  label: 'Done',
                  onTap: canvas.base != null && !_keeping ? _keep : null,
                ),
              ),
            const SizedBox(width: 8),
            BigButton(
              icon: Icons.delete_rounded,
              label: 'Start again',
              onTap: canvas?.clear,
            ),
          ],
        ),
      ),
    );
  }

  Widget _wordRow() {
    if (_trace.letters.isEmpty) return const SizedBox();
    final last = _wordIndex == _words.length - 1;
    return Stack(
      children: [
        Positioned.fill(
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 500),
            transitionBuilder: (child, animation) => SlideTransition(
              position: Tween(begin: const Offset(1, 0), end: Offset.zero).animate(
                CurvedAnimation(parent: animation, curve: Curves.easeOutBack),
              ),
              child: FadeTransition(opacity: animation, child: child),
            ),
            child: WordStrip(
              key: ValueKey(_round),
              controller: _trace,
              onLetterDone: _letterDone,
              onWordDone: _wordDone,
            ),
          ),
        ),
        if (_words.length > 1)
          Positioned(left: 10, bottom: 8, child: _progressDots()),
        Positioned(
          right: 4,
          bottom: 4,
          child: ListenableBuilder(
            listenable: _trace,
            builder: (context, _) => _trace.isDone && last
                ? BigButton(
                    icon: Icons.replay_rounded,
                    label: 'Trace again',
                    onTap: () => _showWord(0),
                  )
                : const SizedBox(),
          ),
        ),
      ],
    );
  }

  /// One dot per word; the finished ones are filled in.
  Widget _progressDots() {
    return Semantics(
      label: 'Word ${_wordIndex + 1} of ${_words.length}',
      excludeSemantics: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < _words.length; i++)
            AnimatedContainer(
              duration: const Duration(milliseconds: 300),
              margin: const EdgeInsets.only(right: 5),
              width: i == _wordIndex ? 14 : 9,
              height: 9,
              decoration: BoxDecoration(
                color: i < _wordIndex ? const Color(0xFF2ECC71) : const Color(0xFFD5D8E2),
                borderRadius: BorderRadius.circular(5),
                border: i == _wordIndex
                    ? Border.all(color: const Color(0xFF2ECC71), width: 2)
                    : null,
              ),
            ),
        ],
      ),
    );
  }

  /// Marker, bucket, rubber and brush sizes: a row under the picture, or a
  /// column beside it.
  Widget _tools(Axis direction) {
    Widget tool(Tool t, IconData icon, String label) => BigButton(
      icon: icon,
      label: label,
      selected: _tool == t,
      onTap: () => setState(() => _tool = t),
    );
    return SizedBox(
      height: direction == Axis.horizontal ? 64 : null,
      child: Flex(
        direction: direction,
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          tool(Tool.marker, Icons.brush_rounded, 'Marker'),
          if (widget.settings.fillBucket)
            tool(Tool.bucket, Icons.format_color_fill_rounded, 'Fill'),
          tool(Tool.eraser, Icons.auto_fix_normal_rounded, 'Rubber'),
          for (final (w, name) in const [(36.0, 'Small'), (64.0, 'Medium'), (104.0, 'Large')])
            BigButton(
              label: name,
              selected: _width == w,
              onTap: () => setState(() {
                _width = w;
                if (_tool == Tool.bucket) _tool = Tool.marker;
              }),
              child: Container(
                width: w * 0.32,
                height: w * 0.32,
                decoration: const BoxDecoration(
                  color: Color(0xFF2B2B3D), shape: BoxShape.circle),
              ),
            ),
        ],
      ),
    );
  }
}

/// Round button sized for small hands.
class BigButton extends StatelessWidget {
  const BigButton({
    super.key,
    this.icon,
    this.child,
    required this.label,
    this.onTap,
    this.selected = false,
  });

  final IconData? icon;
  final Widget? child;
  final String label;
  final VoidCallback? onTap;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    return Semantics(
      label: label,
      button: true,
      selected: selected,
      child: Material(
        color: selected ? const Color(0xFFFFD166) : Colors.white,
        shape: CircleBorder(
          side: selected
              ? const BorderSide(color: Color(0xFF2B2B3D), width: 3)
              : BorderSide.none,
        ),
        elevation: enabled ? 2 : 0,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: SizedBox.square(
            dimension: 56,
            child: Center(
              child: child ??
                  Icon(
                    icon,
                    size: 32,
                    color: enabled ? const Color(0xFF2B2B3D) : const Color(0xFFC9C9D3),
                  ),
            ),
          ),
        ),
      ),
    );
  }
}
