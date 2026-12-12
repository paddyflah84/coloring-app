import 'dart:typed_data';

import 'package:gal/gal.dart';
import 'package:material_ui/material_ui.dart';

import '../paint/page_store.dart';
import 'colouring_page.dart' show BigButton;
import 'gallery_page.dart' show HoldButton;

/// Copies a picture into the phone's Photos, in its own album.
Future<void> saveToPhotos(Uint8List png, String name) async {
  if (!await Gal.hasPermission(toAlbum: true)) {
    if (!await Gal.requestPermission(toAlbum: true)) {
      throw StateError('No permission to save to Photos');
    }
  }
  await Gal.putImageBytes(png, album: 'SquiggleWords', name: name);
}

/// One kept picture, big. Anyone can save it to the phone; deleting needs a
/// grown-up's three-second hold.
class KeptPage extends StatefulWidget {
  const KeptPage({
    super.key,
    required this.kept,
    required this.store,
    this.saveToPhone = saveToPhotos,
  });

  final KeptPicture kept;
  final PageStore store;
  final Future<void> Function(Uint8List png, String name) saveToPhone;

  @override
  State<KeptPage> createState() => _KeptPageState();
}

class _KeptPageState extends State<KeptPage> {
  Uint8List? _png;
  bool _saving = false;
  bool _saved = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final png = await widget.kept.file.readAsBytes();
      if (mounted) setState(() => _png = png);
    } catch (e) {
      debugPrint('Could not open ${widget.kept.id}: $e');
    }
  }

  Future<void> _save() async {
    final png = _png;
    if (png == null || _saving || _saved) return;
    setState(() => _saving = true);
    try {
      await widget.saveToPhone(png, widget.kept.id);
      if (mounted) setState(() => _saved = true);
    } catch (e) {
      debugPrint('Could not save ${widget.kept.id} to Photos: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("Couldn't save to the phone")),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _delete() async {
    await widget.store.deleteKept(widget.kept);
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final png = _png;
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            SizedBox(
              height: 72,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Row(
                  children: [
                    BigButton(
                      icon: Icons.home_rounded,
                      label: 'Home',
                      onTap: () => Navigator.of(context).pop(),
                    ),
                    const Spacer(),
                    BigButton(
                      icon: _saved ? Icons.check_rounded : Icons.download_rounded,
                      label: _saved ? 'Saved to phone' : 'Save to phone',
                      selected: _saved,
                      onTap: png == null || _saving || _saved ? null : _save,
                    ),
                    const SizedBox(width: 8),
                    HoldButton(
                      icon: Icons.delete_rounded,
                      label: 'Grown-ups: hold to delete',
                      onHeld: _delete,
                    ),
                  ],
                ),
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                child: Center(
                  child: AspectRatio(
                    aspectRatio: 1,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(18),
                        boxShadow: const [BoxShadow(color: Color(0x22000000), blurRadius: 10)],
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(18),
                        child: png == null
                            ? const Center(child: CircularProgressIndicator())
                            : Image.memory(png, gaplessPlayback: true),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
