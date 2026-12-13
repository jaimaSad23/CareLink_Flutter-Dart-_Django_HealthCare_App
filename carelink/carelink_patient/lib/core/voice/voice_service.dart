import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;

import 'emergency_support.dart';

/// Text-to-speech for assistant replies and speech-to-text for the chat composer.
///
/// One shared instance keeps a single voice playing at a time. Widgets listen to
/// [speakingId] (which message is being read) and [listening] (microphone state).
class VoiceService {
  VoiceService._();
  static final VoiceService instance = VoiceService._();

  final FlutterTts _tts = FlutterTts();
  final stt.SpeechToText _speech = stt.SpeechToText();

  /// ID of the chat message currently being read aloud, or null.
  final ValueNotifier<String?> speakingId = ValueNotifier<String?>(null);

  /// True while the microphone is capturing speech.
  final ValueNotifier<bool> listening = ValueNotifier<bool>(false);

  /// Microphone input level (0–1) for the listening animation.
  final ValueNotifier<double> soundLevel = ValueNotifier<double>(0);

  /// Read every new assistant reply automatically.
  final ValueNotifier<bool> autoRead = ValueNotifier<bool>(false);

  bool _ttsReady = false;
  bool? _speechReady;
  Set<String> _languages = {};
  Timer? _finalTimer;
  void Function(String, bool)? _finishCallback;
  bool _alternateEmergency = false;
  String _latestWords = '';
  bool _captureActive = false;
  int _captureEpoch = 0;

  // Settings of the current capture, kept so recognition can restart once
  // when the recognizer times out before the patient has started speaking.
  String _captureLocale = 'en_IN';
  ValueChanged<String>? _captureOnText;
  int _restartsLeft = 0;
  bool _restarting = false;

  void _finishCapture() {
    if (!_captureActive) return;
    _captureActive = false;
    _finalTimer?.cancel();
    final callback = _finishCallback;
    _finishCallback = null;
    listening.value = false;
    soundLevel.value = 0;
    callback?.call(_latestWords.trim(), _alternateEmergency);
  }

  void _scheduleFinish() {
    if (!_captureActive) return;
    final epoch = _captureEpoch;
    _finalTimer?.cancel();
    _finalTimer = Timer(const Duration(milliseconds: 1200), () {
      if (epoch == _captureEpoch && !_speech.isListening) _finishCapture();
    });
  }

  Future<void> _initTts() async {
    if (_ttsReady) return;
    _ttsReady = true;
    try {
      await _tts.awaitSpeakCompletion(false);
      await _tts.setSpeechRate(
        defaultTargetPlatform == TargetPlatform.iOS ? .48 : .5,
      );
      await _tts.setPitch(1.0);
      await _tts.setVolume(1.0);
      final langs = await _tts.getLanguages;
      if (langs is List) {
        _languages = langs.map((e) => e.toString().toLowerCase()).toSet();
      }
    } catch (_) {
      // Some platforms do not report languages; speaking still works.
    }
    _tts.setCompletionHandler(() => speakingId.value = null);
    _tts.setCancelHandler(() => speakingId.value = null);
    _tts.setErrorHandler((_) => speakingId.value = null);
  }

  /// Bengali text is read with a Bangla voice when the device has one.
  Future<void> _chooseLanguage(String text) async {
    final bangla = RegExp(r'[ঀ-৿]').hasMatch(text);
    final wanted = bangla
        ? ['bn-bd', 'bn-in', 'bn']
        : ['en-us', 'en-gb', 'en-in', 'en'];
    for (final code in wanted) {
      if (_languages.isEmpty || _languages.contains(code)) {
        try {
          await _tts.setLanguage(
            code.length > 2
                ? '${code.substring(0, 2)}-${code.substring(3).toUpperCase()}'
                : code,
          );
          return;
        } catch (_) {}
      }
    }
  }

  /// Turns chat formatting into natural speech.
  static String speakable(String text) => text
      .replaceAll(RegExp(r'[*_#`>]+'), '')
      .replaceAll('৳', ' taka ')
      .replaceAll('•', ',')
      .replaceAll('→', ' to ')
      .replaceAll('★', ' rating ')
      .replaceAll(RegExp(r'✅|✓|⚠️|⚠|❗|🔔'), '')
      .replaceAll(RegExp(r'“|”'), '"')
      .replaceAll(RegExp(r'\n{2,}'), '. ')
      .replaceAll('\n', ', ')
      .replaceAll(RegExp(r'\s{2,}'), ' ')
      .trim();

  /// Reads [text] aloud. Tapping the same message again stops it.
  Future<void> toggleSpeak(String id, String text) async {
    if (speakingId.value == id) {
      await stop();
      return;
    }
    await speak(id, text);
  }

  Future<void> speak(String id, String text) async {
    final words = speakable(text);
    if (words.isEmpty) return;
    await _initTts();
    if (listening.value || _captureActive) return;
    try {
      await _tts.stop();
      await _chooseLanguage(words);
      speakingId.value = id;
      await _tts.speak(words);
    } catch (_) {
      speakingId.value = null;
    }
  }

  Future<void> stop() async {
    speakingId.value = null;
    try {
      await _tts.stop();
    } catch (_) {}
  }

  /// Whether this device supports speech recognition (asks for microphone permission once).
  Future<bool> get speechAvailable async {
    if (_speechReady == true) return true;
    try {
      _speechReady = await _speech.initialize(
        onStatus: (status) {
          if (status == 'listening') {
            _finalTimer?.cancel();
            if (_captureActive) listening.value = true;
          }
          if (status == 'done' || status == 'notListening') {
            listening.value = false;
            soundLevel.value = 0;
            _scheduleFinish();
          }
        },
        onError: (error) {
          if (!_captureActive) {
            listening.value = false;
            soundLevel.value = 0;
            return;
          }
          final code = error.errorMsg;
          final silence =
              code == 'error_speech_timeout' || code == 'error_no_match';
          // The recognizer often gives up if the patient pauses before
          // speaking. Listen again once instead of losing the turn.
          if (silence && _latestWords.isEmpty && _restartsLeft > 0) {
            _restartsLeft--;
            _restartCapture();
            return;
          }
          listening.value = false;
          soundLevel.value = 0;
          // Android commonly reports error_no_match / error_client right
          // after a phrase was recognised. Keep the words heard so far
          // instead of discarding them; only clear them on a hard failure.
          if (!silence && error.permanent && code != 'error_client') {
            _latestWords = '';
            _alternateEmergency = false;
          }
          _finishCapture();
        },
      );
    } catch (_) {
      _speechReady = false;
    }
    return _speechReady!;
  }

  /// Starts dictation. [onText] receives live partial text; [onFinal] the final text.
  Future<bool> startListening({
    required ValueChanged<String> onText,
    void Function(String, bool)? onFinal,
    bool bangla = false,
  }) async {
    final epoch = ++_captureEpoch;
    if (!await speechAvailable || epoch != _captureEpoch) return false;
    await stop();
    if (epoch != _captureEpoch) return false;
    // Prefer the requested language and region; do not silently switch
    // to the device's unrelated default language when no locale is listed.
    final preferences = bangla
        ? const ['bn-bd', 'bn-in', 'bn']
        : const ['en-bd', 'en-in', 'en-gb', 'en-us', 'en'];
    String locale = bangla ? 'bn_BD' : 'en_IN';
    try {
      final locales = await _speech.locales();
      String key(String id) => id.toLowerCase().replaceAll('_', '-');
      final language = bangla ? 'bn' : 'en';
      final matches = locales.where((l) {
        final id = key(l.localeId);
        return id == language || id.startsWith('$language-');
      }).toList();
      if (matches.isNotEmpty) {
        locale = matches.first.localeId;
        for (final preference in preferences) {
          final preferred = matches.where((l) => key(l.localeId) == preference);
          if (preferred.isNotEmpty) {
            locale = preferred.first.localeId;
            break;
          }
        }
      }
    } catch (_) {}
    if (epoch != _captureEpoch) return false;
    _finalTimer?.cancel();
    _latestWords = '';
    _alternateEmergency = false;
    _finishCallback = onFinal;
    _captureLocale = locale;
    _captureOnText = onText;
    _restartsLeft = 1;
    _captureActive = true;
    listening.value = true;
    return _listen(epoch);
  }

  /// Restarts recognition in the same capture after a silent timeout.
  void _restartCapture() {
    if (_restarting) return;
    _restarting = true;
    final epoch = _captureEpoch;
    _finalTimer?.cancel();
    Future<void>.delayed(const Duration(milliseconds: 250), () async {
      _restarting = false;
      if (!_captureActive || epoch != _captureEpoch) return;
      final ok = await _listen(epoch);
      if (!ok && epoch == _captureEpoch) _finishCapture();
    });
  }

  Future<bool> _listen(int epoch) async {
    final onText = _captureOnText;
    try {
      await _speech.listen(
        localeId: _captureLocale,
        listenFor: const Duration(seconds: 60),
        // Give patients time to think between phrases.
        pauseFor: const Duration(seconds: 5),
        listenOptions: stt.SpeechListenOptions(
          partialResults: true,
          cancelOnError: true,
          listenMode: stt.ListenMode.dictation,
        ),
        onSoundLevelChange: (level) {
          if (!_captureActive || epoch != _captureEpoch) return;
          // Platform levels are roughly -2..10 dB; normalise for the UI.
          soundLevel.value = ((level + 2) / 12).clamp(0.0, 1.0);
        },
        onResult: (result) {
          if (!_captureActive || epoch != _captureEpoch) return;
          final words = result.recognizedWords.trim();
          // Alternate hypotheses can suggest a possible emergency, but must
          // never be promoted to a confirmed call instruction.
          _alternateEmergency = result.alternates.any(
            (candidate) =>
                EmergencySupport.wantsCall(candidate.recognizedWords) ||
                EmergencySupport.resemblesEmergencyNumber(
                  candidate.recognizedWords,
                ),
          );
          if (words.isNotEmpty) {
            _latestWords = words;
            onText?.call(words);
          }
          if (result.finalResult) _finishCapture();
        },
      );
      return true;
    } catch (_) {
      if (epoch == _captureEpoch) {
        _captureActive = false;
        _finishCallback = null;
        _finalTimer?.cancel();
        listening.value = false;
      }
      return false;
    }
  }

  Future<void> stopListening() async {
    listening.value = false;
    soundLevel.value = 0;
    try {
      await _speech.stop();
    } catch (_) {}
    _scheduleFinish();
  }

  Future<void> cancelListening() async {
    ++_captureEpoch;
    _captureActive = false;
    _finishCallback = null;
    _finalTimer?.cancel();
    listening.value = false;
    soundLevel.value = 0;
    try {
      await _speech.cancel();
    } catch (_) {}
  }
}
