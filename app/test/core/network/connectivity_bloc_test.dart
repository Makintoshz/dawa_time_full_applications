import 'package:app/src/core/network/connectivity_bloc.dart';
import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/mocks.dart';

void main() {
  test('starts online so no banner flashes', () async {
    final bloc = ConnectivityBloc(
      source: FakeConnectivitySource(online: false),
    );
    expect(bloc.state, const ConnectivityState());
    await bloc.close();
  });

  late FakeConnectivitySource source;

  blocTest<ConnectivityBloc, ConnectivityState>(
    'follows the source: offline, then online again',
    setUp: () => source = FakeConnectivitySource(online: false),
    build: () => ConnectivityBloc(source: source),
    act: (bloc) async {
      await Future<void>.delayed(Duration.zero);
      source.set(true);
    },
    expect: () => const [ConnectivityState(online: false), ConnectivityState()],
  );
}
