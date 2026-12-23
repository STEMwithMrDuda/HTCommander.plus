import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:htcommander/services/data_broker.dart';
import 'package:htcommander/services/data_broker_client.dart';
import 'package:htcommander/radio/radio_models.dart' as radio;
import 'package:htcommander/widgets/vero_basic_view.dart';

void main() {
  test('Plus power writes resolve memory and keypad VFO channel records', () {
    final memories = List.generate(
      4,
      (index) => radio.RadioChannelInfo(
        channelId: index,
        name: 'Memory $index',
      ),
    );
    final vfoA = radio.RadioChannelInfo(channelId: 252, name: 'VFO A');
    final vfoB = radio.RadioChannelInfo(channelId: 253, name: 'VFO B');
    expect(
      resolveVeroPowerChannel(
        channelIndex: 3,
        channelCount: 32,
        channels: memories,
        vfoChannels: [vfoA, vfoB],
      )?.channelId,
      3,
    );
    expect(
      resolveVeroPowerChannel(
        channelIndex: 0,
        channelCount: 32,
        channels: memories,
        vfoChannels: [vfoA, vfoB],
      )?.channelId,
      0,
    );
    expect(
      resolveVeroPowerChannel(
        channelIndex: 252,
        channelCount: 32,
        channels: memories,
        vfoChannels: [vfoA, vfoB],
      )?.channelId,
      252,
    );
    expect(
      resolveVeroPowerChannel(
        channelIndex: 253,
        channelCount: 32,
        channels: memories,
        vfoChannels: [vfoA],
      ),
      isNull,
    );
    expect(
      resolveVeroPowerChannel(
        channelIndex: 252,
        channelCount: 0,
        channels: const [],
        vfoChannels: [vfoA],
      )?.channelId,
      252,
    );
  });

  test('Plus Talk Around is limited to supported memory channels', () {
    expect(
      isVeroTalkAroundAvailable(isMemoryChannel: true, channelName: 'Local'),
      isTrue,
    );
    expect(
      isVeroTalkAroundAvailable(isMemoryChannel: false, channelName: 'Local'),
      isFalse,
    );
    expect(
      isVeroTalkAroundAvailable(isMemoryChannel: true, channelName: 'APRS'),
      isFalse,
    );
  });

  test('Plus wattage labels are limited to the verified VR-N7500 model', () {
    expect(hasVeroN7500PowerRatings({'productId': 0x0001}), isTrue);
    expect(hasVeroN7500PowerRatings({'productId': 0x0002}), isFalse);
    expect(hasVeroN7500PowerRatings(null), isFalse);
  });

  test('Plus power modes respect the radio-reported capability', () {
    expect(supportsVeroMediumPower({'supportMediumPower': true}), isTrue);
    expect(supportsVeroMediumPower({'supportMediumPower': false}), isFalse);
    expect(supportsVeroMediumPower(<String, Object?>{}), isFalse);
    expect(supportsVeroMediumPower(null), isFalse);
  });

  test('Plus WebView trusts only the bundled local HTML asset', () {
    expect(
      isBundledVeroAssetUrl(
        'file:///android_asset/flutter_assets/assets/vero/vero-basic-radio.html',
        platform: TargetPlatform.android,
      ),
      isTrue,
    );
    expect(
      isBundledVeroAssetUrl(
        'file:///android_asset/flutter_assets/assets/vero/other.html',
        platform: TargetPlatform.android,
      ),
      isFalse,
    );
    expect(
      isBundledVeroAssetUrl(
        'file:///tmp/flutter_assets/assets/vero/vero-basic-radio.html',
        platform: TargetPlatform.android,
      ),
      isFalse,
    );
    expect(
      isBundledVeroAssetUrl(
        'file://attacker.invalid/android_asset/flutter_assets/assets/vero/vero-basic-radio.html',
        platform: TargetPlatform.android,
      ),
      isFalse,
    );
    expect(
      isBundledVeroAssetUrl(
        'file:///private/var/Containers/Runner.app/Frameworks/App.framework/flutter_assets/assets/vero/vero-basic-radio.html',
        platform: TargetPlatform.iOS,
      ),
      isTrue,
    );
    expect(
      isBundledVeroAssetUrl(
        'https://attacker.invalid/flutter_assets/assets/vero/vero-basic-radio.html',
        platform: TargetPlatform.android,
      ),
      isFalse,
    );
  });

  test('bundled Plus HTML contains the initial screen and native bridge', () async {
    final html = await rootBundle.loadString(
      'assets/vero/vero-basic-radio.html',
    );

    expect(html, contains('<section class="page active" id="page-home">'));
    expect(html, contains('<section class="page" id="page-radio">'));
    expect(html, contains('window.veroApplyNativeState=function(s)'));
    expect(html, contains('s.supportsMediumPower'));
    expect(html, contains('s.showVrn7500Wattage'));
    expect(html, contains('powerRatingsKnown?'));
    expect(html, contains('txFreqA=s.txFreqA'));
    expect(html, contains("v==='A'?txFreqA:txFreqB"));
    expect(html, contains('mediumPowerSupported?[0,1,2]:[0,2]'));
    expect(html, contains("send('selectVfo',{vfo:v})"));
    expect(html, contains('s.radioMode'));
    expect(html, contains('Radio memories'));
    expect(html, contains('title="Bluetooth radio connection">BT</button>'));
    expect(html, contains('id="talkAroundA"'));
    expect(html, contains('id="talkAroundB"'));
    expect(html, contains("send('setTalkAround',{vfo:v,enabled:!talkAroundState[v]})"));
    expect(html, contains('window.__veroPendingDiagnostics'));
    expect(html, contains('Content-Security-Policy'));
    expect(html, contains('connect-src \'none\''));
    expect(html, contains(r"function renderInbox(){const host=$('inbox');if(!host)return;host.replaceChildren()"));
    expect(html, contains("title.textContent=String(x.title??'')"));
    expect(html, contains("body.textContent=String(x.body??'')"));
    expect(html, contains("stationInfoName').textContent=String(name??'')"));
    expect(html, contains('window.__veroFlushDiagnostics'));
    expect(html, contains("action:'webviewDiagnostic'"));
    expect(html, contains("window.addEventListener('unhandledrejection'"));
    expect(html, contains("data-page=\"radio\""));
    expect(html, contains('id="page-settings"'));
    expect(html, contains('id="themeSelect"'));
    expect(html, contains("function fmt(n){return Number(n).toFixed(5)"));
    expect(html, contains("fmt(hz/1000000)"));
    expect(html, contains('fmt(s.aprsDefaultFrequency)'));
    expect(html, contains("window.veroOpenAprsDraft('EMAIL-2',draft,'internet')"));
    expect(html, contains("new TextEncoder().encode(draft).length"));
    expect(html, contains("0 / 67 bytes"));
    expect(html, contains("67-byte message limit"));
    expect(html, contains("window.openComms=function(){send('openDtmf');}"));
    expect(html, contains("send('openGuidedAprs')"));
    expect(html, contains('Guided APRS message'));
    expect(html, contains("send('openTab',{tab:'APRS'})"));
    expect(html, contains("send('openTab',{tab:'Comms'})"));
    expect(html, contains("b.textContent='Tune '+vfo"));
    expect(html, contains("send('selectVfo',{vfo})"));
    expect(html, contains("send('tune',{freqHz:Math.round(p.freq*1000000),vfo})"));
    expect(html, contains("save.textContent='Save to radio'"));
    expect(html, contains("send('savePreset',{name:p.name,freqHz:Math.round(p.freq*1000000)})"));
    expect(html, contains('background:#8d3037'));
    expect(html, isNot(contains('id="page-sstv"')));
    expect(html, isNot(contains('simulateSSTVReceive')));
    expect(html, isNot(contains('sstv-preview')));
    expect(html, isNot(contains('sendSstvImage')));
    expect(html, isNot(contains('renderBandPlan')));
    expect(html, isNot(contains('145.800')));
    expect(html, isNot(contains('145.825')));
    expect(html, contains("go('settings')"));
    expect(html, contains('@media(max-width:1199px),(pointer:coarse)'));
    expect(html, contains('header{padding:2px 8px}'));
    expect(html, contains('main{width:100%;max-width:1100px;margin:4px auto 0'));
    expect(html, contains('.bottomnav{min-height:44px'));
    expect(html, contains('.bottomnav .ptt-slot'));
    expect(html, contains('.bottomnav .inner{width:100%;height:40px'));
    expect(html, isNot(contains('.bottomnav .ptt-btn{width:38px')));
    expect(html, isNot(contains('.bottomnav .inner>button:nth-child(3){margin-right:22px}')));
    expect(html, isNot(contains('.bottomnav .inner>button:nth-child(5){margin-left:22px}')));
    expect(html, contains('id="pttSlot"'));
    expect(html, contains('id="pttHomeSlot"'));
    expect(html, contains('window.matchMedia(\'(max-width:899px)\')'));
    expect(html, contains('placePersistentPtt'));
    expect(html, contains('holdSeconds=savedHold'));
    expect(html, contains('value=String(holdSeconds)'));
    expect(html, isNot(contains("value='0.5';")));
    expect(html, contains('.bottomnav .ico{font-size:21px'));
    expect(html, contains('onpointercancel="stopPtt(event)"'));
    expect(html, contains('onlostpointercapture="stopPtt(event)"'));
    final bottomNavStart = html.indexOf('<div class="bottomnav">');
    final bottomNavEnd = html.indexOf('</div></div>', bottomNavStart);
    final bottomNav = html.substring(bottomNavStart, bottomNavEnd);
    expect(bottomNavStart, greaterThanOrEqualTo(0));
    expect(bottomNav, isNot(contains('data-page="settings"')));
    expect(bottomNav, contains('data-page="radio"'));
    expect(bottomNav, contains('class="classic-nav"'));
    expect(bottomNav, contains('id="pttSlot"'));
    expect(bottomNav, contains('onclick="send(\'classic\')"'));
    expect(html, contains('aria-label="Settings"'));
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
  });
}
