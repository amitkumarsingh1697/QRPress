/// Web stub: browsers cannot open raw TCP sockets.
Future<void> tcpPrint(String ip, int port, List<int> bytes) async {
  throw UnsupportedError(
    'Wi-Fi (TCP) thermal printing is not available in the browser. '
    'Use the Android/iOS app, or a Bluetooth/system printer.',
  );
}
