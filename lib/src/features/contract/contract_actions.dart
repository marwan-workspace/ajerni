import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_file_dialog/flutter_file_dialog.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers/connected_call.dart';
import '../../core/widgets/journey_widgets.dart';
import '../../data/repositories/connected_api.dart';
import '../../data/repositories/contract_review_repository.dart';

/// Signing in this project is simulated and only available in demo builds.
const simulatedSigningEnabled = localDemoBuild && bool.fromEnvironment('AJERNI_DEMO_SIGNING');

bool get canSaveFiles =>
    !kIsWeb && (defaultTargetPlatform == TargetPlatform.android || defaultTargetPlatform == TargetPlatform.iOS);

String signingErrorKey(Object error) => switch (error) {
  ConnectedApiException(status: 429) => 'simulatedSigningSlowDown',
  ConnectedApiException(status: 400) => 'simulatedSigningInvalidCode',
  ConnectedApiException(status: 409) => 'simulatedSigningChanged',
  _ => 'simulatedSigningError',
};

/// Saves the issued PDF where the person chooses. A draft with both
/// signatures is issued first; later downloads return that same file.
/// Returns an error key, or null when it was saved or cancelled.
Future<String?> saveSignedPdf(
  BuildContext context,
  WidgetRef ref, {
  required String contract,
  required String version,
  required String? issueDigest,
}) async {
  final repository = ref.read(contractReviewRepositoryProvider);
  try {
    final bytes = await ref.connected(() async {
      final issued = issueDigest == null ? null : await repository.issueSimulatedPdf(contract, version, issueDigest);
      return repository.downloadSimulatedPdf(contract, version, expectedPdfSha256: issued?.sha256);
    });
    final saved = await FlutterFileDialog.saveFile(
      params: SaveFileDialogParams(
        data: bytes,
        fileName: 'ajerni-agreement.pdf',
        mimeTypesFilter: ['application/pdf'],
        localOnly: true,
      ),
    );
    if (saved != null && context.mounted) showNotice(context, 'simulatedDocumentSaved');
    return null;
  } on ConnectedApiException catch (error) {
    return error.status == 404 ? 'simulatedDocumentUnavailable' : signingErrorKey(error);
  } catch (_) {
    return 'connectedAccountError';
  }
}
