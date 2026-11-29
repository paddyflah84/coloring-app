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
import '../trace/trace_controller.dart';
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
  late final TraceController _trace = TraceController(
    widget.page.word,
    tolerance: widget.settings.traceTolerance,
  );
  LineArt? _art;
  CanvasController? _canvas;
  Object? _error;
  Tool _tool = Tool.marker;
  Brush _brush = kColourBrushes.first;
  double _width = 64;
  bool _leaving = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _load();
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
    _trace.dispose();
    super.dispose();
  }

  Future<void> _goHome() async {
    if (_leaving) return;
    _leaving = true;
    _canvas?.end();
    await _canvas?.save();
    if (mounted) Navigator.of(context).pop();
  }

  void _letterDone(String character, Offset at) {
    _party.currentState?.letter(at);
    // The last letter hands over to the whole-word celebration.
    if (!_trace.isDone) widget.cheer.letter(character);
  }

  void _wordDone() {
    _party.currentState?.word('Hooray!');
    widget.cheer.word(widget.page.word);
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
              // Words on two lines need more room, so the picture gives some up.
              final share = _trace.lineCount > 1 ? 0.39 : 0.46;
              final side = math.min(box.maxWidth - 16, box.maxHeight * share);
              return Column(
                children: [
                  _topBar(),
                  SizedBox.square(dimension: side, child: _picture()),
                  Expanded(child: _wordRow()),
                  _toolRow(),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    child: Palette(
                      selected: _brush,
                      onSelect: (b) => setState(() {
                        _brush = b;
                        // Choosing a colour means wanting to use it.
                        if (_tool == Tool.eraser) _tool = Tool.marker;
                      }),
                    ),
                  ),
                  const SizedBox(height: 4),
                ],
              );
            }),
          ),
        ),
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
            BigButton(
              icon: Icons.delete_rounded,
              label: 'Hold to start again',
              onTap: () {},
              onLongPress: canvas?.clear,
            ),
          ],
        ),
      ),
    );
  }

  Widget _wordRow() {
    if (_trace.letters.isEmpty) return const SizedBox();
    return Stack(
      children: [
        Positioned.fill(
          child: WordStrip(
            controller: _trace,
            onLetterDone: _letterDone,
            onWordDone: _wordDone,
          ),
        ),
        Positioned(
          right: 4,
          bottom: 4,
          child: ListenableBuilder(
            listenable: _trace,
            builder: (context, _) => _trace.isDone
                ? BigButton(
                    icon: Icons.replay_rounded,
                    label: 'Trace again',
                    onTap: _trace.reset,
                  )
                : const SizedBox(),
          ),
        ),
      ],
    );
  }

  Widget _toolRow() {
    Widget tool(Tool t, IconData icon, String label) => BigButton(
      icon: icon,
      label: label,
      selected: _tool == t,
      onTap: () => setState(() => _tool = t),
    );
    return SizedBox(
      height: 64,
      child: Row(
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
    this.onLongPress,
    this.selected = false,
  });

  final IconData? icon;
  final Widget? child;
  final String label;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null || onLongPress != null;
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
          onLongPress: onLongPress,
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
