import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/services/food_lookup_service.dart';
import '../../../core/services/meal_photo_service.dart';
import '../../../domain/entities/food.dart';
import '../../controllers/nutrition_controller.dart';
import '../../widgets/ui.dart';
import '../today/today_page.dart';
import 'barcode_camera.dart';
import 'by_hand_page.dart';
import 'check_food_page.dart';
import 'quick_add_sheet.dart';

enum _Scan { meal, barcode }

/// Every way to add food: photo, barcode, search, a food eaten before, or
/// typed in by hand.
class AddFoodPage extends StatefulWidget {
  const AddFoodPage({super.key});

  static void open() =>
      Get.to<void>(() => const AddFoodPage(), transition: Transition.downToUp);

  @override
  State<AddFoodPage> createState() => _AddFoodPageState();
}

class _AddFoodPageState extends State<AddFoodPage> {
  final _log = Get.find<NutritionController>();
  final _lookup = Get.find<FoodLookupService>();
  final _photos = Get.find<MealPhotoService>();
  final _picker = ImagePicker();
  final _query = TextEditingController();

  _Scan _scan = _Scan.meal;
  Uint8List? _photo; // Being worked out right now.
  bool _finding = false;
  String? _problem;
  bool _favourites = false;

  Timer? _typing;
  int _search = 0; // Answers to older searches are ignored.
  bool _searching = false;
  bool _searchFailed = false;
  bool _more = false;
  int _page = 1;
  List<Food> _found = const [];
  String? _category;

  String get _text => _query.text.trim();
  bool get _isNumber => RegExp(r'^\d{4,}$').hasMatch(_text);

  @override
  void dispose() {
    _typing?.cancel();
    _query.dispose();
    super.dispose();
  }

  // Scanning ---------------------------------------------------------------

  Future<void> _takePhoto(ImageSource source) async {
    if (_photo != null) return;
    final XFile? file;
    try {
      file = await _picker.pickImage(
        source: source,
        maxWidth: 1024,
        maxHeight: 1024,
        imageQuality: 85,
      );
    } catch (_) {
      if (!mounted) return;
      return setState(
        () => _problem = source == ImageSource.camera
            ? 'NutriCore needs camera access. Allow it in your phone settings.'
            : 'Could not open your photos.',
      );
    }
    if (file == null || !mounted) return;
    final bytes = await file.readAsBytes();
    if (!mounted) return;
    setState(() {
      _photo = bytes;
      _problem = null;
    });
    try {
      final (:food, :confidence) = await _photos.analyze(bytes);
      final path = await MealPhotoService.keep(bytes);
      // Closed while waiting: don't open anything over another page.
      if (!mounted || _photo != bytes) return;
      setState(() => _photo = null);
      final parts = food.ingredients;
      await _check(
        Food.fromJson({...food.toJson(), 'imageUrl': path}),
        note:
            '${parts == null ? '' : '$parts. '}'
            '${confidence.capitalizeFirst} confidence.',
        alternative: _matchFor(food),
      );
    } on MealPhotoException catch (e) {
      if (mounted) setState(() => _problem = e.message);
    } catch (_) {
      if (mounted) setState(() => _problem = 'Could not read that photo.');
    } finally {
      if (mounted) setState(() => _photo = null);
    }
  }

  /// The photographed portion with values from OpenFoodFacts.
  Future<Food?> _matchFor(Food food) async {
    final grams = food.grams;
    if (grams == null) return null;
    final result = await _lookup.search(food.name, size: 5);
    final match = result.foods.firstWhereOrNull((f) => f.calories > 0);
    return match?.scaled(grams / match.grams!);
  }

  Future<void> _barcode(String code) async {
    if (_finding) return;
    setState(() {
      _finding = true;
      _problem = null;
    });
    try {
      final food = await _lookup.byBarcode(code);
      if (!mounted) return;
      if (food == null) {
        setState(
          () => _problem =
              'No nutrition values for $code yet. Add it by hand instead.',
        );
      } else {
        _log.rememberScan(food);
        await _check(food, note: _servingNote(food));
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => _problem =
              'Could not look that up. Check your internet or try again.',
        );
      }
    } finally {
      if (mounted) setState(() => _finding = false);
    }
  }

  // Searching --------------------------------------------------------------

  void _onType(String _) {
    _typing?.cancel();
    _search++;
    setState(() {
      _problem = null;
      _found = const [];
      _category = null;
      _more = false;
      _searchFailed = false;
      _searching = _text.length >= 2 && !_isNumber;
    });
    if (_searching) {
      _typing = Timer(const Duration(milliseconds: 450), () => _load(1));
    }
  }

  Future<void> _load(int page) async {
    final id = ++_search;
    setState(() {
      _searching = true;
      _searchFailed = false;
    });
    try {
      final result = await _lookup.search(_text, page: page);
      if (!mounted || id != _search) return;
      setState(() {
        _page = page;
        _more = result.more;
        _found = {..._found, ...result.foods}.toList();
      });
    } catch (_) {
      if (mounted && id == _search) setState(() => _searchFailed = true);
    } finally {
      if (mounted && id == _search) setState(() => _searching = false);
    }
  }

  // Results ----------------------------------------------------------------

  Future<void> _check(Food food, {String? note, Future<Food?>? alternative}) {
    FocusScope.of(context).unfocus();
    return Get.to<void>(
          () => CheckFoodPage(food: food, note: note, alternative: alternative),
        ) ??
        Future.value();
  }

  String _servingNote(Food f) => f.grams == null
      ? 'Values are for one serving.'
      : 'One serving is ${fmt(f.grams!)} g.';

  void _byHand() =>
      Get.to<void>(() => ByHandPage(name: _isNumber ? '' : _text));

  String get _title {
    if (_log.isShowingToday) return 'Add food';
    final day = dayName(_log.selectedDate.value);
    return 'Add to ${day == 'Yesterday' ? 'yesterday' : day}';
  }

  @override
  Widget build(BuildContext context) {
    return AppPage(
      title: _title,
      close: true,
      children: [
        // The camera makes room for results while searching. It stays one
        // child either way, so the text field below keeps its focus.
        AnimatedSize(
          duration: motion(context, 220),
          curve: Curves.easeOutCubic,
          alignment: Alignment.topCenter,
          child: _text.isEmpty
              ? _scanner(context)
              : const SizedBox(width: double.infinity),
        ),
        Semantics(
          label: 'Food name or barcode number',
          child: TextField(
            controller: _query,
            onChanged: _onType,
            textInputAction: TextInputAction.search,
            style: context.text.bodyLarge,
            decoration:
                fieldLook(
                  context,
                  hint: 'Food name or barcode number',
                  icon: Icon(Icons.search_rounded, color: context.muted),
                ).copyWith(
                  suffixIcon: _text.isEmpty
                      ? null
                      : IconButton(
                          tooltip: 'Clear',
                          icon: const Icon(Icons.close_rounded),
                          onPressed: () {
                            _query.clear();
                            _onType('');
                          },
                        ),
                ),
          ),
        ),
        if (_isNumber)
          ..._number(context)
        else if (_text.isNotEmpty)
          ..._results(context)
        else
          _known(context),
      ],
    );
  }

  Widget _scanner(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Segments(
        options: const {_Scan.meal: 'Scan meal', _Scan.barcode: 'Scan barcode'},
        value: _scan,
        onChanged: (s) => setState(() {
          _scan = s;
          _problem = null;
        }),
      ),
      const SizedBox(height: 12),
      ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: SizedBox(
          height: 220,
          child: _scan == _Scan.barcode
              ? BarcodeCamera(busy: _finding, onCode: _barcode)
              : _mealTile(context),
        ),
      ),
      if (_problem != null) _problemText(context),
      const SizedBox(height: 14),
    ],
  );

  Widget _mealTile(BuildContext context) {
    final photo = _photo;
    if (photo != null) {
      return Stack(
        fit: StackFit.expand,
        children: [
          Image.memory(photo, fit: BoxFit.cover),
          const ColoredBox(color: Colors.black45),
          const Center(child: CameraLabel('Working out nutrition', busy: true)),
        ],
      );
    }
    return ColoredBox(
      color: context.fill,
      child: Stack(
        fit: StackFit.expand,
        children: [
          Pressable(
            label: 'Take a photo of your meal',
            onTap: () => _takePhoto(ImageSource.camera),
            child: ExcludeSemantics(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    width: 72,
                    height: 72,
                    decoration: BoxDecoration(
                      color: context.colors.primary,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Icons.photo_camera_rounded,
                      size: 32,
                      color: context.colors.onPrimary,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    'Take a photo of your meal',
                    style: context.text.titleMedium,
                  ),
                ],
              ),
            ),
          ),
          Positioned(
            left: 12,
            bottom: 12,
            child: RoundButton(
              Icons.photo_library_outlined,
              label: 'Choose from gallery',
              background: context.colors.surface,
              onTap: () => _takePhoto(ImageSource.gallery),
            ),
          ),
        ],
      ),
    );
  }

  Widget _problemText(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 12),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(liveRegion: true, child: Text(_problem!)),
        TextButton(onPressed: _byHand, child: const Text('Add by hand')),
      ],
    ),
  );

  List<Widget> _number(BuildContext context) {
    final valid = RegExp(r'^\d{8,14}$').hasMatch(_text);
    return [
      ListRow(
        title: _finding ? 'Finding product' : 'Look up barcode',
        subtitle: valid ? _text : 'A barcode has 8 to 14 digits.',
        leading: const IconTile(Icons.qr_code_scanner_rounded),
        trailing: Icon(Icons.chevron_right_rounded, color: context.muted),
        onTap: valid && !_finding ? () => _barcode(_text) : null,
      ),
      if (_problem != null) _problemText(context),
    ];
  }

  /// Foods already eaten that match come first, then OpenFoodFacts.
  List<Widget> _results(BuildContext context) {
    final words = _text.toLowerCase();
    final mine = {
      ..._log.recentFoods,
      ..._log.favourites,
    }.where((f) => f.key.contains(words));
    final all = {...mine, ..._found}.toList();
    final categories = {for (final f in all) ?f.category}.toList()..sort();
    final shown = _category == null
        ? all
        : all.where((f) => f.category == _category).toList();
    final quiet = context.text.bodyMedium?.copyWith(color: context.muted);
    return [
      if (categories.length > 1)
        Padding(
          padding: const EdgeInsets.only(top: 12),
          child: SizedBox(
            height: 44,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                _chip(context, 'All', null),
                for (final c in categories) _chip(context, c, c),
              ],
            ),
          ),
        ),
      for (final f in shown) _foodRow(context, f),
      if (_searching)
        const Padding(
          padding: EdgeInsets.all(24),
          child: Center(child: CircularProgressIndicator(strokeWidth: 2.5)),
        )
      else if (_searchFailed) ...[
        Padding(
          padding: const EdgeInsets.only(top: 20),
          child: Text(
            'Search is not working right now. Check your internet or try again.',
            style: quiet,
          ),
        ),
        _link('Try again', () => _load(_found.isEmpty ? 1 : _page + 1)),
      ] else if (_more)
        _link('Show more', () => _load(_page + 1))
      else if (all.isEmpty && _text.length >= 2)
        Padding(
          padding: const EdgeInsets.only(top: 20),
          child: Text('No match for "$_text".', style: quiet),
        ),
      _link('Add "$_text" by hand', _byHand),
    ];
  }

  Widget _link(String label, VoidCallback onTap) => Align(
    alignment: Alignment.centerLeft,
    child: TextButton(onPressed: onTap, child: Text(label)),
  );

  Widget _chip(BuildContext context, String name, String? value) {
    final on = _category == value;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: Semantics(
        selected: on,
        child: Pressable(
          onTap: () => setState(() => _category = value),
          child: Container(
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            decoration: BoxDecoration(
              color: on ? context.colors.onSurface : context.fill,
              borderRadius: BorderRadius.circular(22),
            ),
            child: Text(
              name,
              style: context.text.labelMedium?.copyWith(
                color: on ? context.colors.surface : null,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _known(BuildContext context) => Obx(() {
    final foods = _favourites ? _log.favourites.toList() : _log.recentFoods;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 14),
        Segments(
          options: const {false: 'Recent', true: 'Favourites'},
          value: _favourites,
          onChanged: (v) => setState(() => _favourites = v),
        ),
        for (final f in foods) _foodRow(context, f),
        if (foods.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 28),
            child: Text(
              _favourites
                  ? 'Tap the heart on a food to keep it here.'
                  : 'Foods you log show up here, ready to add again.',
              textAlign: TextAlign.center,
              style: context.text.bodyMedium?.copyWith(color: context.muted),
            ),
          ),
      ],
    );
  });

  Widget _foodRow(BuildContext context, Food f) => ListRow(
    key: ValueKey(f.key),
    title: f.name,
    subtitle:
        '${fmt(f.calories)} calories'
        '${f.grams == null ? '' : ', ${fmt(f.grams!)} g'}',
    leading: FoodImage(f.imageUrl),
    onTap: () => _check(f, note: _servingNote(f)),
    trailing: RoundButton(
      Icons.add_rounded,
      label: 'Add ${f.name}',
      onTap: () => QuickAddSheet.open(context, f),
    ),
  );
}
