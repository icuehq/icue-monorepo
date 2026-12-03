import 'package:api_client/src/client/api_client.dart';
import 'package:injectable/injectable.dart';

@microPackageInit
void initMicroPackage() {}

/// Injectable module that registers the centralized [ApiClient] singletons.
@module
abstract class ApiClientModule {
  @lazySingleton
  ApiClient apiClient() => ApiClient();

  @Named('hrms')
  @lazySingleton
  ApiClient hrmsClient() => ApiClient.hrms();

  @Named('location')
  @lazySingleton
  ApiClient locationClient() => ApiClient.location();
}
