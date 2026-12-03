import 'dart:developer';

import 'package:api_client/src/auth/token_provider.dart';
import 'package:api_client/src/client/cors_warning.dart'
    if (dart.library.js_interop) 'package:api_client/src/client/cors_warning_web.dart';
import 'package:api_client/src/config/api_environment.dart';
import 'package:api_client/src/errors/api_exception.dart';
import 'package:api_client/src/interceptors/auth_interceptor.dart';
import 'package:api_client/src/interceptors/error_interceptor.dart';
import 'package:api_client/src/interceptors/logging_interceptor.dart';
import 'package:dio/dio.dart';
import 'package:get_it/get_it.dart';

/// Centralized API Client wrapping [Dio] for all icue apps,
/// enforcing session metadata injection, user-friendly error formatting,
/// and strongly-typed API exceptions.
class ApiClient {
  ApiClient({
    ApiEnvironment? environment,
    TokenProvider? tokenProvider,
    Dio? dio,
    Duration connectTimeout = const Duration(seconds: 20),
    Duration receiveTimeout = const Duration(seconds: 20),
    bool enableLogging = true,
    bool enableAuth = true,
    void Function(String message)? logPrint,
    String source = defaultSourceValue,
    this.branchIdProvider,
    this.onShowErrorMessage,
    this.onSessionExpired,
  }) : environment = environment ?? ApiEnvironment.fromEnvironment(),
       dio =
           dio ??
           Dio(
             BaseOptions(
               baseUrl:
                   '${(environment ?? ApiEnvironment.fromEnvironment()).baseUrl}/api',
               connectTimeout: connectTimeout,
               receiveTimeout: receiveTimeout,
               headers: {
                 'Content-Type': 'application/json',
                 'Accept': 'application/json',
               },
             ),
           ) {
    _tokenProvider = tokenProvider;
    disableCorsWarning(this.dio);

    void expireSession() {
      invalidateSessionCache();
      onSessionExpired?.call();
    }

    final auth = enableAuth
        ? AuthInterceptor(
            tokenProvider: _tokenProvider,
            dio: this.dio,
            source: source,
            branchIdProvider: () => currentBranchId,
            onSessionExpired: expireSession,
          )
        : null;
    _authInterceptor = auth;
    // Fail fast when offline instead of waiting out the connect timeout.
    this.dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          if (isOnline?.call() == false) {
            handler.reject(
              DioException.connectionError(
                requestOptions: options,
                reason: 'No internet connection',
              ),
              true,
            );
          } else {
            handler.next(options);
          }
        },
      ),
    );
    if (auth != null) {
      this.dio.interceptors.add(auth);
    }

    if (enableLogging) {
      this.dio.interceptors.add(LoggingInterceptor(logPrint: logPrint));
    }

    this.dio.interceptors.add(
      ErrorInterceptor(
        onLogCrash: (path, error, stack, {fatal = true, message}) {
          log(
            'ERROR in $path: $message',
            name: 'ApiClient',
            error: error,
            stackTrace: stack,
          );
          onLogCrash?.call(path, error, stack, fatal: fatal, message: message);
        },
        // Read at call time so apps can assign the field after construction.
        onShowErrorMessage: (message) => onShowErrorMessage?.call(message),
        onSessionExpired: enableAuth ? expireSession : null,
      ),
    );
  }

  /// Client for the serverless location API (uses the subscription key header
  /// and optional Bearer token instead of Node auth/context headers).
  factory ApiClient.location({
    ApiEnvironment? environment,
    String? subscriptionKey,
    TokenProvider? tokenProvider,
    Duration connectTimeout = const Duration(seconds: 20),
    Duration receiveTimeout = const Duration(seconds: 20),
    bool enableLogging = true,
    void Function(String message)? logPrint,
  }) {
    final resolved = environment ?? ApiEnvironment.fromEnvironment();
    final client = ApiClient(
      environment: resolved,
      tokenProvider: tokenProvider,
      enableAuth: false,
      enableLogging: enableLogging,
      logPrint: logPrint,
      dio: Dio(
        BaseOptions(
          baseUrl: resolved.locationBaseUrl,
          connectTimeout: connectTimeout,
          receiveTimeout: receiveTimeout,
          headers: <String, dynamic>{
            'Content-Type': 'application/json',
            'Ocp-Apim-Subscription-Key':
                subscriptionKey ?? resolved.locationApiKey,
          },
        ),
      ),
    );
    client.dio.interceptors.insert(
      0,
      InterceptorsWrapper(
        onRequest: (options, handler) async {
          try {
            final token = await client
                ._resolveTokenProvider()
                ?.getAccessToken();
            if (token != null && token.isNotEmpty) {
              options.headers['Authorization'] = 'Bearer $token';
            }
          } catch (_) {
            // Optional bearer token; let unauthenticated/offline requests proceed.
          }
          handler.next(options);
        },
      ),
    );
    return client;
  }

  /// Client for the HRMS backend: same session token and error handling, but
  /// no Node context fields (Source, BranchId...) in request bodies.
  factory ApiClient.hrms({ApiEnvironment? environment, Dio? dio}) {
    final resolved = environment ?? ApiEnvironment.fromEnvironment();
    final client = ApiClient(
      environment: resolved,
      dio:
          dio ??
          Dio(
            BaseOptions(
              baseUrl: resolved.hrmsBaseUrl,
              connectTimeout: const Duration(seconds: 30),
              receiveTimeout: const Duration(seconds: 30),
              headers: <String, dynamic>{
                'Content-Type': 'application/json',
                'Accept': 'application/json',
              },
            ),
          ),
    );
    client.dio.interceptors.insert(
      0,
      InterceptorsWrapper(
        onRequest: (options, handler) {
          options.extra['no_context'] = true;
          handler.next(options);
        },
      ),
    );
    return client;
  }

  final Dio dio;
  final ApiEnvironment environment;

  /// `Source` sent with every request (web apps set `'web'` at startup).
  String get source => _authInterceptor?.source ?? defaultSourceValue;
  set source(String value) => _authInterceptor?.source = value;
  final dynamic Function()? branchIdProvider;
  void Function(String message)? onShowErrorMessage;
  void Function()? onSessionExpired;

  /// When set and returning false, requests fail immediately with a
  /// [NetworkException] (wire to `IcueConnectivityService.isOnline`).
  bool Function()? isOnline;

  /// Receives unexpected API failures (5xx, 404, parse errors; not 4xx
  /// validation/auth or connectivity) so apps can forward them to a crash reporter.
  CrashLoggerCallback? onLogCrash;

  /// Runs [fromJson] on [response]'s body. A body that does not match the
  /// expected shape (cast or format error) is reported through [onLogCrash]
  /// with the endpoint path, shown like any other API failure, and thrown as
  /// an [UnknownApiException]. Use it for every `response.data` conversion.
  T parse<T>(Response<dynamic> response, T Function(dynamic data) fromJson) {
    try {
      return fromJson(response.data);
    } catch (error, stack) {
      final path = response.requestOptions.path;
      log(
        'PARSE ERROR in $path: $error',
        name: 'ApiClient',
        error: error,
        stackTrace: stack,
      );
      onLogCrash?.call(
        path,
        error,
        stack,
        fatal: false,
        message: 'Unexpected response format',
      );
      const fallback = UnknownApiException();
      onShowErrorMessage?.call(fallback.message);
      throw UnknownApiException(
        statusCode: response.statusCode,
        originalError: error,
      );
    }
  }

  TokenProvider? _tokenProvider;
  AuthInterceptor? _authInterceptor;

  TokenProvider? _resolveTokenProvider() {
    if (_tokenProvider != null) return _tokenProvider;
    if (GetIt.I.isRegistered<TokenProvider>()) {
      return GetIt.I<TokenProvider>();
    }
    return null;
  }

  /// Sets or updates the token provider used by the authentication interceptor.
  void setTokenProvider(TokenProvider provider) {
    _tokenProvider = provider;
    _authInterceptor?.tokenProvider = provider;
  }

  /// Current active branch ID, resolved live so branch switches take effect.
  dynamic get currentBranchId =>
      branchIdProvider?.call() ?? _resolveTokenProvider()?.getBranchId();

  /// Clears in-memory session and branch cache on logout or credential change.
  void invalidateSessionCache() {
    _resolveTokenProvider()?.invalidateSessionCache();
  }

  Future<Response<T>> _send<T>(
    String method,
    String path, {
    dynamic data,
    Map<String, dynamic>? headers,
    Map<String, dynamic>? queryParameters,
    Options? options,
    CancelToken? cancelToken,
  }) async {
    try {
      return await dio.request<T>(
        path,
        data: data,
        queryParameters: queryParameters,
        options: (options ?? Options()).copyWith(
          method: method,
          headers: {...?options?.headers, ...?headers},
        ),
        cancelToken: cancelToken,
      );
    } on DioException catch (e) {
      // Surface the typed [ApiException] set by [ErrorInterceptor].
      final error = e.error;
      if (error is ApiException) throw error;
      rethrow;
    }
  }

  /// Sends a GET request and handles typed exception re-throwing.
  Future<Response<T>> get<T>(
    String path, {
    Map<String, dynamic>? headers,
    Map<String, dynamic>? queryParameters,
    Options? options,
    CancelToken? cancelToken,
  }) => _send<T>(
    'GET',
    path,
    headers: headers,
    queryParameters: queryParameters,
    options: options,
    cancelToken: cancelToken,
  );

  /// Sends a POST request and handles typed exception re-throwing.
  Future<Response<T>> post<T>(
    String path, {
    dynamic data,
    Map<String, dynamic>? headers,
    Map<String, dynamic>? queryParameters,
    Options? options,
    CancelToken? cancelToken,
  }) => _send<T>(
    'POST',
    path,
    data: data,
    headers: headers,
    queryParameters: queryParameters,
    options: options,
    cancelToken: cancelToken,
  );

  /// Sends a PUT request and handles typed exception re-throwing.
  Future<Response<T>> put<T>(
    String path, {
    dynamic data,
    Map<String, dynamic>? headers,
    Map<String, dynamic>? queryParameters,
    Options? options,
    CancelToken? cancelToken,
  }) => _send<T>(
    'PUT',
    path,
    data: data,
    headers: headers,
    queryParameters: queryParameters,
    options: options,
    cancelToken: cancelToken,
  );

  /// Sends a PATCH request and handles typed exception re-throwing.
  Future<Response<T>> patch<T>(
    String path, {
    dynamic data,
    Map<String, dynamic>? headers,
    Map<String, dynamic>? queryParameters,
    Options? options,
    CancelToken? cancelToken,
  }) => _send<T>(
    'PATCH',
    path,
    data: data,
    headers: headers,
    queryParameters: queryParameters,
    options: options,
    cancelToken: cancelToken,
  );

  /// Sends a DELETE request and handles typed exception re-throwing.
  Future<Response<T>> delete<T>(
    String path, {
    dynamic data,
    Map<String, dynamic>? headers,
    Map<String, dynamic>? queryParameters,
    Options? options,
    CancelToken? cancelToken,
  }) => _send<T>(
    'DELETE',
    path,
    data: data,
    headers: headers,
    queryParameters: queryParameters,
    options: options,
    cancelToken: cancelToken,
  );
}
