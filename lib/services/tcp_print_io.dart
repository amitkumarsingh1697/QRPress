import 'dart:io';

/// Print raw ESC/POS bytes to a network printer over a TCP socket.
Future<void> tcpPrint(String ip, int port, List<int> bytes) async {
  final socket =
      await Socket.connect(ip, port, timeout: const Duration(seconds: 10));
  try {
    const chunkSize = 4096;
    for (var i = 0; i < bytes.length; i += chunkSize) {
      final end = i + chunkSize > bytes.length ? bytes.length : i + chunkSize;
      socket.add(bytes.sublist(i, end));
    }
    await socket.flush();
  } finally {
    socket.destroy();
  }
}
