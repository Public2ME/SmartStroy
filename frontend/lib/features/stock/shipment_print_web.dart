import 'dart:async';
import 'dart:js_interop';

import 'package:web/web.dart' as web;

void openPrintDocument(String content) {
  final blob = web.Blob(
    [content.toJS].toJS,
    web.BlobPropertyBag(type: 'text/html;charset=utf-8'),
  );
  final url = web.URL.createObjectURL(blob);
  final printWindow = web.window.open(url, '_blank');
  if (printWindow == null) {
    web.URL.revokeObjectURL(url);
    throw StateError(
      'Браузер заблокировал окно печати. Разрешите всплывающие окна и повторите.',
    );
  }
  Timer(const Duration(minutes: 2), () => web.URL.revokeObjectURL(url));
}
