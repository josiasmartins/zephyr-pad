import 'package:integration_test/integration_test_driver.dart';

/// Host side of `flutter drive` (only needed to run the end-to-end tests on a real device).
Future<void> main() => integrationDriver();
