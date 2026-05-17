import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_easyloading/flutter_easyloading.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:trax_admin_portal/controller/auth_controller/auth_controller.dart';
import 'package:trax_admin_portal/controller/common_controllers/event_controller.dart';
import 'package:trax_admin_portal/controller/global_controllers/inactivity_controller.dart';
import 'package:trax_admin_portal/controller/common_controllers/event_list_controller.dart';
import 'package:trax_admin_portal/controller/global_controllers/snackbar_message_controller.dart';
import 'package:trax_admin_portal/firebase_options.dart';
import 'package:trax_admin_portal/services/shared_pref_services.dart';
import 'package:trax_admin_portal/services/storage_services.dart';
import 'package:trax_admin_portal/services/cloud_functions_services.dart';
import 'package:trax_admin_portal/theme/app_theme.dart';
import 'package:trax_admin_portal/utils/navigation/app_router.dart';
import 'package:trax_admin_portal/widgets/inactivity_listener.dart';
import 'package:url_strategy/url_strategy.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:nominatim_geocoding/nominatim_geocoding.dart';

final GlobalKey<ScaffoldMessengerState> rootScaffoldMessengerKey =
    GlobalKey<ScaffoldMessengerState>();

Future<void> _loadConfiguredEnv() async {
  const envCandidates = <String>[
    '.env',
    'dotenv',
    'assets/.env',
    'assets/dotenv',
  ];

  Set<String> availableAssets = const <String>{};
  try {
    final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
    availableAssets = manifest.listAssets().toSet();
  } catch (_) {
    // Fall back to the known current asset path if the manifest is unavailable.
    availableAssets = const {'.env'};
  }

  final existingCandidates = envCandidates
      .where((path) => availableAssets.contains(path))
      .toList(growable: false);

  for (final path in existingCandidates) {
    try {
      await dotenv.load(fileName: path);
      return;
    } catch (_) {
      // Try the next known-good bundled path.
    }
  }
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Initialize date formatting for table_calendar locale support
  await initializeDateFormatting();

  tzdata.initializeTimeZones();
  setPathUrlStrategy();
  GoRouter.optionURLReflectsImperativeAPIs = true;

  await _loadConfiguredEnv();
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );

  // Initialize Nominatim Geocoding (works on web)
  await NominatimGeocoding.init(reqCacheNum: 50);

  Get.lazyPut<AuthController>(() => AuthController(), fenix: true);
  Get.lazyPut<SharedPrefServices>(() => SharedPrefServices(), fenix: true);
  Get.lazyPut<StorageServices>(() => StorageServices(), fenix: true);
  Get.lazyPut<CloudFunctionsService>(() => CloudFunctionsService(),
      fenix: true);
  Get.lazyPut<EventListController>(() => EventListController(), fenix: true);

  Get.put<EventController>(EventController(), permanent: true);
  Get.put<InactivityController>(InactivityController(), permanent: true);

  final authController = Get.find<AuthController>();

  // Load user profile to determine role (super admin or sales person)
  await authController.loadUserProfile();

  runApp(MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    Get.put(SnackbarMessageController());

    return MaterialApp.router(
      scaffoldMessengerKey: rootScaffoldMessengerKey,
      debugShowCheckedModeBanner: false,
      title: 'Trax Admin Portal',
      builder: (context, child) {
        final builtChild = EasyLoading.init()(context, child);
        return InactivityListener(
          child: builtChild,
        );
      },
      theme: AppTheme.light,
      routerConfig: buildRouter(),
    );
  }
}
