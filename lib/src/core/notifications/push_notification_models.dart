import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

import '../l10n/translations_ar.dart';
import '../l10n/translations_en.dart';
import '../../data/repositories/tenancy_repository.dart';

/// Supported Android notification channels mapped by event category.
enum PushChannel {
  messages(
    id: 'ajerni_messages',
    nameEn: 'Messages & viewings',
    nameAr: 'الرسائل والمعاينات',
    descriptionEn: 'New private messages and viewing appointment updates.',
    descriptionAr: 'الرسائل الخاصة الجديدة وتحديثات مواعيد المعاينة.',
  ),
  agreements(
    id: 'ajerni_agreements',
    nameEn: 'Offers & agreements',
    nameAr: 'العروض والعقود',
    descriptionEn: 'Rental offers, agreement reviews, signing, and renewals.',
    descriptionAr: 'عروض الإيجار ومراجعة العقود والتوقيع والتجديد.',
  ),
  rentals(
    id: 'ajerni_rentals',
    nameEn: 'Rent & maintenance',
    nameAr: 'الإيجار والصيانة',
    descriptionEn: 'Rent payment reminders and maintenance request updates.',
    descriptionAr: 'تذكيرات دفعات الإيجار وتحديثات طلبات الصيانة.',
  ),
  alerts(
    id: 'ajerni_alerts',
    nameEn: 'Saved search alerts',
    nameAr: 'تنبيهات البحث المحفوظ',
    descriptionEn: 'New listings matching your saved searches.',
    descriptionAr: 'إعلانات جديدة تطابق عمليات البحث المحفوظة.',
  ),
  updates(
    id: 'ajerni_updates',
    nameEn: 'General updates',
    nameAr: 'التحديثات العامة',
    descriptionEn: 'General account and marketplace notifications.',
    descriptionAr: 'إشعارات الحساب والسوق العامة.',
  );

  const PushChannel({
    required this.id,
    required this.nameEn,
    required this.nameAr,
    required this.descriptionEn,
    required this.descriptionAr,
  });

  final String id;
  final String nameEn;
  final String nameAr;
  final String descriptionEn;
  final String descriptionAr;

  String localizedName(String languageCode) =>
      languageCode == 'ar' ? nameAr : nameEn;

  String localizedDescription(String languageCode) =>
      languageCode == 'ar' ? descriptionAr : descriptionEn;
}

PushChannel pushChannelForKind(String kind) {
  if (kind == 'message_received' || kind.startsWith('viewing_')) {
    return PushChannel.messages;
  }
  if (kind.startsWith('offer_') ||
      kind == 'contract_version_reviewed' ||
      kind == 'demo_tenancy_active' ||
      kind == 'demo_renewal_draft' ||
      kind == 'tenancy_active' ||
      kind == 'renewal_draft' ||
      kind == 'renewal_proposed' ||
      kind == 'renewal_responded' ||
      kind == 'lease_expiry_reminder') {
    return PushChannel.agreements;
  }
  if (kind == 'payment_due_reminder' || kind.startsWith('maintenance_')) {
    return PushChannel.rentals;
  }
  if (kind == 'saved_search_match') {
    return PushChannel.alerts;
  }
  return PushChannel.updates;
}

String notificationKindL10nKey(String kind) => switch (kind) {
  'offer_received' ||
  'offer_countered' ||
  'offer_accepted' ||
  'offer_rejected' ||
  'offer_withdrawn' ||
  'message_received' ||
  'viewing_requested' ||
  'viewing_confirmed' ||
  'viewing_declined' ||
  'viewing_cancelled' ||
  'viewing_reminder' ||
  'contract_version_reviewed' ||
  'maintenance_requested' ||
  'maintenance_acknowledged' ||
  'maintenance_scheduled' ||
  'maintenance_completed' ||
  'saved_search_match' ||
  'demo_tenancy_active' ||
  'demo_renewal_draft' ||
  'renewal_proposed' ||
  'renewal_responded' ||
  'payment_due_reminder' ||
  'lease_expiry_reminder' => 'inbox_$kind',
  'tenancy_active' => 'inbox_demo_tenancy_active',
  'renewal_draft' => 'inbox_demo_renewal_draft',
  _ => 'inboxUnknown',
};

final _safeResourceId = RegExp(r'^[A-Za-z0-9_-]{1,128}$');

/// Maps an Ajerni notification kind + resource identifier to an internal
/// GoRouter route. Never accepts raw URLs or unvalidated path segments.
String? notificationRouteFor(String kind, String resourceId) {
  final trimmed = resourceId.trim();
  if (!_safeResourceId.hasMatch(trimmed)) return null;
  final id = Uri.encodeComponent(trimmed);
  if (kind.startsWith('viewing_')) {
    return '/browse/account/notifications/viewings/$id';
  }
  if (kind.startsWith('offer_')) {
    return '/browse/account/offers/$id';
  }
  if (kind == 'message_received') {
    return '/browse/account/messages/$id';
  }
  if (kind == 'contract_version_reviewed' ||
      kind == 'demo_tenancy_active' ||
      kind == 'demo_renewal_draft' ||
      kind == 'tenancy_active' ||
      kind == 'renewal_draft' ||
      kind == 'renewal_proposed' ||
      kind == 'renewal_responded' ||
      kind == 'lease_expiry_reminder') {
    return '/browse/account/contracts/$id';
  }
  if (kind == 'saved_search_match') {
    return '/browse/$id';
  }
  if (kind == 'payment_due_reminder') {
    return '/browse/account/tenancy/${TenancyArea.rent.name}/$id';
  }
  if (kind.startsWith('maintenance_')) {
    return '/browse/account/tenancy/${TenancyArea.maintenance.name}/$id';
  }
  return '/browse/account/notifications';
}

/// Minimal privacy-safe push payload.
///
/// Only extracts event kind, resource identifier, and optional notification ID.
/// Deliberately ignores any free-text body, terms, payment figures, addresses,
/// national IDs, or private messages so lock-screen alerts never expose PII.
class MinimalPushPayload {
  const MinimalPushPayload({
    required this.kind,
    required this.resourceId,
    this.notificationId,
  });

  static MinimalPushPayload? tryParse(Map<String, Object?> data) {
    String? pick(List<String> keys) {
      for (final key in keys) {
        final raw = data[key];
        if (raw is String && raw.trim().isNotEmpty) {
          return raw.trim();
        }
      }
      return null;
    }

    final kind = pick(const ['kind', 'eventKind', 'type']);
    final resourceId = pick(const ['resourceId', 'resource_id']);
    final notificationId = pick(const ['notificationId', 'notification_id', 'id']);
    if (kind == null || resourceId == null) return null;
    if (!_safeResourceId.hasMatch(resourceId)) return null;
    return MinimalPushPayload(
      kind: kind,
      resourceId: resourceId,
      notificationId: notificationId,
    );
  }

  final String kind;
  final String resourceId;
  final String? notificationId;

  String get dedupKey =>
      notificationId != null && notificationId!.isNotEmpty
      ? 'id:$notificationId'
      : 'evt:$kind:$resourceId';

  PushChannel get channel => pushChannelForKind(kind);

  String? get route => notificationRouteFor(kind, resourceId);

  /// Encodes only minimal non-sensitive fields for local notification tap handoff.
  String encodeTapPayload() =>
      '${Uri.encodeComponent(kind)}|${Uri.encodeComponent(resourceId)}|${Uri.encodeComponent(notificationId ?? '')}';

  static MinimalPushPayload? decodeTapPayload(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    final parts = raw.split('|');
    if (parts.length < 2) return null;
    try {
      final kind = Uri.decodeComponent(parts[0]).trim();
      final resourceId = Uri.decodeComponent(parts[1]).trim();
      final notificationId = parts.length > 2
          ? Uri.decodeComponent(parts[2]).trim()
          : '';
      if (kind.isEmpty || !_safeResourceId.hasMatch(resourceId)) return null;
      return MinimalPushPayload(
        kind: kind,
        resourceId: resourceId,
        notificationId: notificationId.isEmpty ? null : notificationId,
      );
    } on ArgumentError {
      return null;
    }
  }

  /// Generates a privacy-safe title/body in English or Arabic strictly from [kind].
  ({String title, String body}) localizedAlert(String languageCode) {
    final map = languageCode == 'ar' ? arStrings : enStrings;
    final key = notificationKindL10nKey(kind);
    return (
      title: map['appName'] ?? 'Ajerni',
      body: map[key] ?? map['inboxUnknown'] ?? 'Account update',
    );
  }
}

/// Bounded LRU deduplicator that suppresses duplicate deliveries and tap routes.
class PushDeduplicator {
  PushDeduplicator({this.capacity = 128});

  final int capacity;
  final _seen = <String>{};

  bool recordIfNew(String key) {
    if (_seen.contains(key)) return false;
    if (_seen.length >= capacity) {
      _seen.remove(_seen.first);
    }
    _seen.add(key);
    return true;
  }

  void clear() => _seen.clear();
}

/// Explicit, optional push configuration.
///
/// Missing Firebase configuration keeps the app fully functional without errors.
class PushConfig {
  const PushConfig({
    required this.enabled,
    this.useNativeConfig = false,
    this.apiKey = '',
    this.appId = '',
    this.messagingSenderId = '',
    this.projectId = '',
    this.iosBundleId = '',
  });

  factory PushConfig.fromEnvironment() => const PushConfig(
    enabled: bool.fromEnvironment('AJERNI_PUSH_ENABLED'),
    useNativeConfig: bool.fromEnvironment('AJERNI_PUSH_USE_NATIVE_CONFIG'),
    apiKey: String.fromEnvironment('AJERNI_FIREBASE_API_KEY'),
    appId: String.fromEnvironment('AJERNI_FIREBASE_APP_ID'),
    messagingSenderId: String.fromEnvironment(
      'AJERNI_FIREBASE_MESSAGING_SENDER_ID',
    ),
    projectId: String.fromEnvironment('AJERNI_FIREBASE_PROJECT_ID'),
    iosBundleId: String.fromEnvironment('AJERNI_FIREBASE_IOS_BUNDLE_ID'),
  );

  final bool enabled;
  final bool useNativeConfig;
  final String apiKey;
  final String appId;
  final String messagingSenderId;
  final String projectId;
  final String iosBundleId;

  bool get hasExplicitOptions =>
      apiKey.isNotEmpty &&
      appId.isNotEmpty &&
      messagingSenderId.isNotEmpty &&
      projectId.isNotEmpty;

  bool get isConfigured => enabled && (useNativeConfig || hasExplicitOptions);

  FirebaseOptions? toFirebaseOptions() {
    if (!hasExplicitOptions) return null;
    return FirebaseOptions(
      apiKey: apiKey,
      appId: appId,
      messagingSenderId: messagingSenderId,
      projectId: projectId,
      iosBundleId: iosBundleId.isNotEmpty ? iosBundleId : null,
    );
  }
}

String? currentPushPlatformName() {
  if (kIsWeb) return null;
  return switch (defaultTargetPlatform) {
    TargetPlatform.android => 'android',
    TargetPlatform.iOS => 'ios',
    _ => null,
  };
}
