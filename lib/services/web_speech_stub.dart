bool get webSpeechRecognitionSupported => false;

bool webSpeakTts(String text, String locale) => false;

Future<String> webListenOnce(String locale) async => '';

bool webStartContinuous(String locale, void Function(String sentence) onSentence) => false;

void webStopListening() {}
