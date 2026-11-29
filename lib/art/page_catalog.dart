import 'package:flutter/services.dart';

/// One colouring picture. The word to trace comes from the file name:
/// `lion.svg` is "Lion", `ice_cream.png` is "Ice cream".
class ArtPage {
  ArtPage(this.asset);

  final String asset;

  String get fileName => asset.split('/').last;
  String get id => fileName.substring(0, fileName.lastIndexOf('.'));

  /// The section folder it is in, or null for the top folder.
  String? get section {
    final parts = asset.substring(kPagesFolder.length).split('/');
    return parts.length > 1 ? parts.first : null;
  }

  bool get isSvg => asset.toLowerCase().endsWith('.svg');

  String get word {
    final words = id.replaceAll(RegExp('[_-]+'), ' ').trim().toLowerCase();
    return words.isEmpty ? '' : words[0].toUpperCase() + words.substring(1);
  }
}

const String kPagesFolder = 'assets/pages/';

/// Every picture in [kPagesFolder] and its sections, alphabetically. Adding a
/// file there is
/// all that is needed to add a picture.
Future<List<ArtPage>> loadCatalog() async {
  final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
  final pages = manifest
      .listAssets()
      .where((a) => a.startsWith(kPagesFolder))
      .where((a) => RegExp(r'\.(svg|png|jpe?g|webp)$').hasMatch(a.toLowerCase()))
      .map(ArtPage.new)
      .toList();
  pages.sort((a, b) => a.id.compareTo(b.id));
  return pages;
}
