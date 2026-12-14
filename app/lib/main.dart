import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_web_plugins/url_strategy.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';

import 'app.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Clean URLs on the web (/courses/3 instead of /#/courses/3).
  usePathUrlStrategy();
  await initializeDateFormatting('ar');

  runApp(
    // Automatic retries are off: a failed request shows its error and a
    // "retry" button instead of silently hammering the server.
    ProviderScope(retry: (_, _) => null, child: const ManaratApp()),
  );
}
