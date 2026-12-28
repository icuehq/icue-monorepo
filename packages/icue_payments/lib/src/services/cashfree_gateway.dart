import 'dart:async';

import 'package:api_client/api_client.dart';
import 'package:flutter_cashfree_pg_sdk/api/cferrorresponse/cferrorresponse.dart';
import 'package:flutter_cashfree_pg_sdk/api/cfpayment/cfwebcheckoutpayment.dart';
import 'package:flutter_cashfree_pg_sdk/api/cfpaymentgateway/cfpaymentgatewayservice.dart';
import 'package:flutter_cashfree_pg_sdk/api/cfsession/cfsession.dart';
import 'package:flutter_cashfree_pg_sdk/utils/cfenums.dart';
import 'package:flutter_cashfree_pg_sdk/utils/cfexceptions.dart';
import 'package:icue_firebase/icue_firebase.dart';

/// Thin wrapper around the Cashfree Flutter SDK for web checkout.
class CashfreeGateway {
  final _service = CFPaymentGatewayService();

  void setCallbacks({
    required Future<void> Function(String orderId) onSuccess,
    required Future<void> Function(CFErrorResponse error, String orderId)
    onError,
  }) {
    _service.setCallback(onSuccess, onError);
  }

  /// Opens Cashfree web checkout; returns an error message if it failed to
  /// launch, or null once handed off to the SDK.
  String? startPayment({
    required String orderId,
    required String sessionId,
    required String fallbackErrorMessage,
  }) {
    try {
      final isProd = ApiEnvironment.fromEnvironment().isProd;
      final session = CFSessionBuilder()
          .setEnvironment(
            isProd ? CFEnvironment.PRODUCTION : CFEnvironment.SANDBOX,
          )
          .setOrderId(orderId)
          .setPaymentSessionId(sessionId)
          .build();
      final cfPayment = CFWebCheckoutPaymentBuilder()
          .setSession(session)
          .build();
      CrashlyticsService.instance.log('payment: start order=$orderId');
      _service.doPayment(cfPayment);
      return null;
    } on CFException catch (e, stack) {
      unawaited(
        CrashlyticsService.instance.recordError(
          e,
          stack,
          reason: 'payment.cfException',
        ),
      );
      return e.message;
    } on Object catch (e, stack) {
      unawaited(
        CrashlyticsService.instance.recordError(
          e,
          stack,
          reason: 'payment.doPayment',
        ),
      );
      return fallbackErrorMessage;
    }
  }
}
