import 'package:flutter/foundation.dart' show kDebugMode;

// A synthetic value compiled into a demo binary is public. Never use a real
// password here. This flag has no role in connected staff authorization.
const kDevAdminEmail = 'admin@ajerni.test';
const kDevAdminPassword = String.fromEnvironment('AJERNI_MOCK_ADMIN_PASSWORD');
const kDevAdminEnabled = kDebugMode && kDevAdminPassword != '';
