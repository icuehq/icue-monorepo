import 'package:injectable/injectable.dart';

@InjectableInit.microPackage(
  ignoreUnregisteredTypesInPackages: ['api_client', 'auth', 'local_storage'],
)
void initMicroPackage() {}
