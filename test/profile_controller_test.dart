import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:nutri_check/presentation/controllers/profile_controller.dart';

import 'support/fakes.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(fakeStorage);
  tearDown(Get.reset);

  test('a profile that did not load is never saved over', () async {
    final w = startWorld(before: (w) => w.users.offline = true);
    final profile = Get.find<ProfileController>();
    await profile.reloadUserProfile();
    expect(await profile.updateProfile(name: 'Asha'), false);
    expect(w.users.profile.displayName, 'Rohan');

    w.users.offline = false;
    expect(await profile.updateProfile(currentWeight: 72), true);
    expect(w.users.profile.currentWeight, 72);
    expect(w.users.profile.height, 176);
    expect(w.users.profile.age, 27);
    expect(profile.currentWeight.value, 72);
  });
}
