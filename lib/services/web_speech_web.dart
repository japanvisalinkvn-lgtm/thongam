import 'dart:js_interop';

@JS('thongAmSpeech.canRecognize')
external JSBoolean _canRecognize();

@JS('thongAmSpeech.speak')
external JSBoolean _speak(JSString text, JSString locale);

@JS('thongAmSpeech.listenOnce')
external JSPromise<JSString> _listenOnce(JSString locale);

@JS('thongAmSpeech.startContinuous')
external JSBoolean _startContinuous(JSString locale, JSFunction onSentence);

@JS('thongAmSpeech.stopListening')
external void _stopListening();

bool get webSpeechRecognitionSupported {
  try {
    return _canRecognize().toDart;
  } catch (_) {
    return false;
  }
}

bool webSpeakTts(String text, String locale) {
  try {
    return _speak(text.toJS, locale.toJS).toDart;
  } catch (_) {
    return false;
  }
}

Future<String> webListenOnce(String locale) async {
  try {
    final jsStr = await _listenOnce(locale.toJS).toDart;
    return jsStr.toDart.trim();
  } catch (_) {
    return '';
  }
}

bool webStartContinuous(String locale, void Function(String sentence) onSentence) {
  try {
    final cb = ((JSString text) {
      final clean = text.toDart.trim();
      if (clean.isNotEmpty) onSentence(clean);
    }).toJS;
    return _startContinuous(locale.toJS, cb).toDart;
  } catch (_) {
    return false;
  }
}

void webStopListening() {
  try {
    _stopListening();
  } catch (_) {}
}
