import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';

/// Region of every icue Cloud Function.
const functionsRegion = 'asia-south1';

const _transient = {'unavailable', 'deadline-exceeded'};

/// A new idempotency key (Firestore auto-ID; generated locally). Keep it for
/// the whole user action and pass it again when the user retries.
String newRequestId() => FirebaseFirestore.instance.collection('_').doc().id;

/// Calls the callable [name] (e.g. `session-sync`) with a `requestId`.
///
/// Transient failures are retried with the same `requestId`, so the server
/// applies the operation at most once. [timeout] overrides the client's 70-second wait for long
/// callables. Returns the callable's raw result.
Future<Object?> callFunction(
  String name, {
  Map<String, Object?> data = const {},
  String? requestId,
  int retries = 2,
  Duration? timeout,
}) async {
  final callable = FirebaseFunctions.instanceFor(region: functionsRegion)
      .httpsCallable(
        name,
        options: timeout == null
            ? null
            : HttpsCallableOptions(timeout: timeout),
      );
  final payload = {...data, 'requestId': requestId ?? newRequestId()};
  for (var attempt = 0; ; attempt++) {
    try {
      return (await callable.call<Object?>(payload)).data;
    } on FirebaseFunctionsException catch (e) {
      if (attempt >= retries || !_transient.contains(e.code)) rethrow;
      await Future<void>.delayed(Duration(milliseconds: 500 << attempt));
    }
  }
}
