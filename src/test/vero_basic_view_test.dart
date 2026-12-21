import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:htcommander/services/data_broker.dart';
import 'package:htcommander/services/data_broker_client.dart';
import 'package:htcommander/widgets/vero_basic_view.dart';

void main() {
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
