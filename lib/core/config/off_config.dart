import 'package:openfoodfacts/openfoodfacts.dart';

import 'app_config.dart';

class OpenFoodFactsConfig {
  static void initialize() {
    OpenFoodAPIConfiguration.userAgent = UserAgent(
      name: 'NutriCore',
      version: AppConfig.version,
      system: 'Flutter App',
      url: 'https://github.com/Spyou/NutriCheck',
    );

    OpenFoodAPIConfiguration.globalLanguages = <OpenFoodFactsLanguage>[
      OpenFoodFactsLanguage.ENGLISH,
    ];

    OpenFoodAPIConfiguration.globalCountry = OpenFoodFactsCountry.INDIA;
  }
}
