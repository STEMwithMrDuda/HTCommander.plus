import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:htcommander/services/data_broker.dart';
import 'package:htcommander/services/data_broker_client.dart';
import 'package:htcommander/widgets/vero_basic_view.dart';
import 'package:htcommander/models/radio_models.dart';

void main() {
  test('NOAA transition requires a complete matching radio readback', () {
    const expected = <String, int>{
      'channelA': 254,
      'doubleChannel': 1,
      'wxMode': 1,
      'noaaCh': 4,
    };
    expect(
      veroNoaaSettingsMatch(
        RadioSettings(
          channelA: 254,
          doubleChannel: 1,
          wxMode: 1,
          noaaCh: 4,
        ),
        expected,
      ),
      isTrue,
    );
    expect(
      veroNoaaSettingsMatch(
        RadioSettings(
          channelA: 254,
          doubleChannel: 1,
          wxMode: 1,
          noaaCh: 3,
        ),
        expected,
      ),
      isFalse,
    );
    expect(veroNoaaSettingsMatch(null, expected), isFalse);
  });

  test('bundled Plus HTML contains the initial screen and native bridge', () async {
    final html = await rootBundle.loadString(
      'assets/vero/vero-basic-radio.html',
    );

    expect(html, contains('<section class="page active" id="page-home">'));
    expect(html, contains('<section class="page" id="page-radio">'));
    expect(html, contains('<section class="page" id="page-weather">'));
    expect(html, contains('<section class="page" id="page-messages">'));
    expect(html, contains("{id:'weather',name:'Weather'}"));
    expect(html, contains("{id:'messages',name:'Messages'}"));
    expect(html, contains("id:'home-contacts',name:'APRS contacts'"));
    expect(html, contains("id:'aprs-map',name:'APRS station map'"));
    expect(html, contains("id:'aprs-radio-settings',name:'APRS radio settings'"));
    expect(html, contains('onclick="openDtmf()"'));
    expect(html, contains("window.openDtmf=function(){send('openDtmf');}"));
    expect(html, contains('window.veroApplyNativeState=function(s)'));
    expect(html, contains('window.__veroPendingDiagnostics'));
    expect(html, contains('window.__veroFlushDiagnostics'));
    expect(html, contains("action:'webviewDiagnostic'"));
    expect(html, contains("window.addEventListener('unhandledrejection'"));
    expect(html, contains("data-page=\"radio\""));
    // APRS Channel B remains directly editable, with a user-configurable
    // regional default that is only offered while APRS is assigned to B.
    expect(html, contains('id="freqEntryB"'));
    expect(html, contains('function fmt(n){const value=Number(n)'));
    expect(html, contains("value.toFixed(5)"));
    expect(html, contains("field.value=fmt(s.aprsDefaultFrequency)"));
    expect(html, contains('aria-label="VFO B frequency in MHz"'));
    expect(html, contains('id="aprsDefaultB"'));
    expect(html, contains('Set to default frequency'));
    final pageIds = RegExp(
      r'<section class="page(?: active)?" id="page-([^"]+)">',
    ).allMatches(html).map((match) => match.group(1)!);
    final pageRegistry = RegExp(
      r'const defaults=\[(.*?)\];',
      dotAll: true,
    ).firstMatch(html)?.group(1);
    expect(pageRegistry, isNotNull);
    for (final pageId in pageIds) {
      expect(pageRegistry, contains("id:'$pageId'"), reason: 'Missing layout page: $pageId');
    }
    for (final selector in [
      '#homeWeatherCard',
      '#homeMapCard',
      '#homeActivityCard',
      '#homeMessagesCard',
      '#homeContactsCard',
      '#page-weather > .card',
      '#aprsMapCard',
      '#aprsActivityCard',
      '#aprsMessagesCard',
      '#aprsRadioSettingsCard',
      '#aprsWeatherCard',
      '#page-messages > .card',
    ]) {
      expect(html, contains("selector:'$selector'"), reason: 'Missing layout widget: $selector');
    }
    expect(html, contains('reset.hidden=!aprsOnB'));
    expect(html, contains("window.applyFrequencyFor=function(v)"));
    expect(html, contains("else if(aprsOnB)send('tuneAprsB',{freqHz})"));
    expect(html, contains('id="aprsDefaultFrequency"'));
    expect(html, contains("window.setAprsDefaultFrequency=function()"));
    expect(html, contains("send('setAprsDefaultFrequency')"));
    expect(html, contains("send('saveAprsDefaultFrequencySetting'"));
    final nativeView = await File('lib/widgets/vero_basic_view.dart').readAsString();
    expect(
      nativeView,
      contains("requestName: 'RequestVoiceTransmitMode'"),
    );
    final commsView = await File('lib/widgets/comms_tab.dart').readAsString();
    expect(commsView, contains("name: 'RequestVoiceTransmitMode'"));
    expect(commsView, contains("_setMode(_modeFromName(requested))"));
    expect(nativeView, isNot(contains('if (channel.fixedFreq)')));
    expect(nativeView, contains('fixedFreq: false'));
    expect(nativeView, contains('isAprsFrequencyWithinRadioCapability'));
    expect(
      nativeView,
      contains("'powerA': a == null || isVfoSlot(channelAIndex)"),
    );
    expect(
      nativeView,
      contains("'powerB': b == null || isVfoSlot(channelBIndex)"),
    );
    expect(nativeView, contains("'supportMediumPower': state == 'Connected'"));
    expect(nativeView, contains("info['supportMediumPower'] != true"));
    expect(html, contains('nativePower.supportMediumPower=s.supportMediumPower===true'));
    expect(html, contains('current===0?2:0'));
    expect(html, contains("button.disabled=!!fixed;button.innerHTML='M<small>Unsupported</small>'"));
    expect(nativeView, contains('_confirmNoaaSettingsReadback();'));
    expect(
      nativeView,
      contains('Your saved normal-channel restore data was retained.'),
    );
    expect(nativeView, contains('..remove(radioKey)'));
    expect(
      nativeView,
      contains('Radio disconnected before confirming the NOAA setting change.'),
    );
    expect(nativeView, contains("child: const Text('Retry Plus interface')"));
    expect(
      nativeView,
      contains("channel.name.trim().toUpperCase() != 'APRS'"),
    );
  });

  testWidgets('Plus requests cached APRS history without a connected radio', (
    tester,
  ) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.linux;
    DataBroker.clearDevice(1);
    final observer = DataBrokerClient();
    final requests = <Object?>[];
    observer.subscribe(
      deviceId: 1,
      name: 'RequestAprsPackets',
      callback: (_, __, data) => requests.add(data),
    );
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox.shrink());
      observer.dispose();
      DataBroker.clearDevice(1);
      debugDefaultTargetPlatformOverride = null;
    });

    await tester.pumpWidget(
      MaterialApp(
        home: VeroBasicView(deviceId: 0, onClassic: () {}),
      ),
    );

    expect(requests, hasLength(1));
    expect(requests.single, isNull);
    // Unsupported platforms have no WebView controller to retry; offer only
    // the working Classic fallback instead of a dead-end retry action.
    expect(find.text('Retry Plus interface'), findsNothing);
    expect(find.text('Open Classic interface'), findsOneWidget);
  });
}
