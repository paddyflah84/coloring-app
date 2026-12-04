import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app_settings.dart';
import 'celebrate/cheer.dart';
import 'pages/gallery_page.dart';
import 'paint/page_store.dart';
import 'paint/patterns.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  final settings = AppSettings(await SharedPreferences.getInstance());
  await PatternLibrary.load();
  runApp(ColouringApp(
    settings: settings,
    store: await PageStore.open(),
    cheer: Cheer(settings),
  ));
}

class ColouringApp extends StatelessWidget {
  const ColouringApp({
    super.key,
    required this.settings,
    required this.store,
    required this.cheer,
  });

  final AppSettings settings;
  final PageStore store;
  final Cheer cheer;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'SquiggleWords',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF6C5CE7)),
        scaffoldBackgroundColor: const Color(0xFFFFF6E5),
      ),
      home: GalleryPage(settings: settings, store: store, cheer: cheer),
    );
  }
}
