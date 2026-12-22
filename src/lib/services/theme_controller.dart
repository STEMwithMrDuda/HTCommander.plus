import 'package:flutter/material.dart';

import 'data_broker.dart';

/// Manages the application's display mode and visual theme preset.
///
/// Display mode (system/light/dark) remains independent from the selected
/// visual palette. This lets Classic's familiar brightness choices coexist
/// with the Plus visual themes without changing any radio or data behavior.
class ThemeController {
  ThemeController._();

  static final ThemeController instance = ThemeController._();

  static const String storageKey = 'ThemeMode';
  static const String presetStorageKey = 'AppThemePreset';

  static const String systemTag = 'system';
  static const String lightTag = 'light';
  static const String darkTag = 'dark';

  static const String modernTag = 'modern';
  static const String traditionalTag = 'traditional';
  static const String timeCircuitsTag = 'time-circuits';
  static const String tacticalTag = 'tactical';
  static const String cyberpunkTag = 'cyberpunk';
  static const String industrialTag = 'industrial';
  static const String spacecraftTag = 'spacecraft';

  /// Existing Classic brightness selection.
  final ValueNotifier<ThemeMode> themeMode =
      ValueNotifier<ThemeMode>(ThemeMode.system);

  /// Plus palette selection, applied to every native app window.
  final ValueNotifier<String> themePreset =
      ValueNotifier<String>(modernTag);

  /// Human-readable palette labels used by Settings.
  static const Map<String, String> presetLabels = {
    modernTag: 'Modern Radio',
    traditionalTag: 'Traditional Amateur Radio',
    timeCircuitsTag: 'Time Circuits',
    tacticalTag: 'Modern Tactical',
    cyberpunkTag: 'Cyberpunk Radio',
    industrialTag: 'Industrial Hardware',
    spacecraftTag: 'Modern Spacecraft',
  };

  /// Accent colors adapted from the Plus interface palettes.
  static const Map<String, Color> presetAccents = {
    modernTag: Color(0xFF52B7A5),
    traditionalTag: Color(0xFFE0A94B),
    timeCircuitsTag: Color(0xFFEF493F),
    tacticalTag: Color(0xFF9BB66A),
    cyberpunkTag: Color(0xFF35E0DF),
    industrialTag: Color(0xFFDF8745),
    spacecraftTag: Color(0xFF70A9FF),
  };

  /// Dark palette backgrounds and raised surfaces from the Plus design.
  static const Map<String, Color> presetBackgrounds = {
    modernTag: Color(0xFF0D1117),
    traditionalTag: Color(0xFF10151D),
    timeCircuitsTag: Color(0xFF090B10),
    tacticalTag: Color(0xFF111610),
    cyberpunkTag: Color(0xFF090816),
    industrialTag: Color(0xFF171A1D),
    spacecraftTag: Color(0xFF080F20),
  };

  static const Map<String, Color> presetSurfaces = {
    modernTag: Color(0xFF161D27),
    traditionalTag: Color(0xFF1A222D),
    timeCircuitsTag: Color(0xFF151923),
    tacticalTag: Color(0xFF1C241B),
    cyberpunkTag: Color(0xFF17142A),
    industrialTag: Color(0xFF242A2E),
    spacecraftTag: Color(0xFF111D32),
  };

  static const Map<String, Color> presetRaisedSurfaces = {
    modernTag: Color(0xFF1D2734),
    traditionalTag: Color(0xFF252F3C),
    timeCircuitsTag: Color(0xFF202632),
    tacticalTag: Color(0xFF293329),
    cyberpunkTag: Color(0xFF24203C),
    industrialTag: Color(0xFF30383D),
    spacecraftTag: Color(0xFF1A2A43),
  };

  static const Map<String, Color> presetAccentSecondaries = {
    modernTag: Color(0xFF83D6C7),
    traditionalTag: Color(0xFFFFD27A),
    timeCircuitsTag: Color(0xFFFFB64C),
    tacticalTag: Color(0xFFC4D98A),
    cyberpunkTag: Color(0xFFFF63D8),
    industrialTag: Color(0xFFFFB16E),
    spacecraftTag: Color(0xFF9CE7FF),
  };

  static const Map<String, Color> presetForegrounds = {
    modernTag: Color(0xFFEEF3FA),
    traditionalTag: Color(0xFFF0F4F8),
    timeCircuitsTag: Color(0xFFF5F2E9),
    tacticalTag: Color(0xFFEDF1E5),
    cyberpunkTag: Color(0xFFF5F0FF),
    industrialTag: Color(0xFFF0F2F2),
    spacecraftTag: Color(0xFFEAF2FF),
  };

  static const Map<String, Color> presetMutedForegrounds = {
    modernTag: Color(0xFF9AA9BB),
    traditionalTag: Color(0xFFA4B1C0),
    timeCircuitsTag: Color(0xFFA9A99F),
    tacticalTag: Color(0xFFAAB39F),
    cyberpunkTag: Color(0xFFB6AFD0),
    industrialTag: Color(0xFFB0B9BC),
    spacecraftTag: Color(0xFF9EAFC9),
  };

  static const Map<String, Color> presetOutlines = {
    modernTag: Color(0xFF2B394A),
    traditionalTag: Color(0xFF3A4858),
    timeCircuitsTag: Color(0xFF45464A),
    tacticalTag: Color(0xFF46513F),
    cyberpunkTag: Color(0xFF494064),
    industrialTag: Color(0xFF515D62),
    spacecraftTag: Color(0xFF344B6A),
  };

  static const Map<String, Color> presetSuccessColors = {
    modernTag: Color(0xFF69C58D),
    traditionalTag: Color(0xFF70C58B),
    timeCircuitsTag: Color(0xFF7BDC77),
    tacticalTag: Color(0xFF91C77A),
    cyberpunkTag: Color(0xFF68F0AD),
    industrialTag: Color(0xFF83BD8A),
    spacecraftTag: Color(0xFF76DDB0),
  };

  static const Map<String, Color> presetErrorColors = {
    modernTag: Color(0xFFE46E6E),
    traditionalTag: Color(0xFFE56B6B),
    timeCircuitsTag: Color(0xFFFF514B),
    tacticalTag: Color(0xFFD96E63),
    cyberpunkTag: Color(0xFFFF547C),
    industrialTag: Color(0xFFDF625D),
    spacecraftTag: Color(0xFFFF7189),
  };

  void load() {
    final mode = DataBroker.getValue<String>(0, storageKey, systemTag) ??
        systemTag;
    themeMode.value = _modeForTag(mode);
    final savedPreset = DataBroker.getValue<String>(
          0,
          presetStorageKey,
          modernTag,
        ) ??
        modernTag;
    themePreset.value = presetLabels.containsKey(savedPreset)
        ? savedPreset
        : modernTag;
  }

  String get themeTag => _tagForMode(themeMode.value);

  void setThemeMode(String tag) {
    themeMode.value = _modeForTag(tag);
    DataBroker.dispatch(deviceId: 0, name: storageKey, data: tag);
  }

  void setThemePreset(String tag) {
    if (!presetLabels.containsKey(tag)) return;
    themePreset.value = tag;
    DataBroker.dispatch(deviceId: 0, name: presetStorageKey, data: tag);
  }

  ThemeMode _modeForTag(String tag) {
    switch (tag) {
      case lightTag:
        return ThemeMode.light;
      case darkTag:
        return ThemeMode.dark;
      default:
        return ThemeMode.system;
    }
  }

  String _tagForMode(ThemeMode mode) {
    switch (mode) {
      case ThemeMode.light:
        return lightTag;
      case ThemeMode.dark:
        return darkTag;
      case ThemeMode.system:
        return systemTag;
    }
  }
}
