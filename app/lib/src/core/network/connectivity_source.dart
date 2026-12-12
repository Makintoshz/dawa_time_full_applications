abstract interface class ConnectivitySource {
  Stream<bool> watch();

  Future<bool> isOnline();
}
