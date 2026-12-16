/// Raw TCP (port 9100) ESC/POS printing, native platforms only.
export 'tcp_print_stub.dart' if (dart.library.io) 'tcp_print_io.dart';
