import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;

import 'emergency_support.dart';
import 'voice_vocabulary.dart';

/// Voice for the CareLink assistant: continuous dictation and natural read-aloud.
///
/// Dictation keeps listening through short pauses. Android ends each
/// recognition session after about a second of silence, so the service
/// restarts recognition and appends the new words to what was already heard
/// (nothing is replaced). The turn ends when the patient taps the mic again or
/// stays silent for [pauseAllowance]. "Call 999" ends the turn at once.
class VoiceService {
  VoiceService._();
  static final VoiceService instance = VoiceService._();

  final FlutterTts _tts = FlutterTts();
  final stt.SpeechToText _speech = stt.SpeechToText();

  /// ID of the chat message currently being read aloud, or null.
  final ValueNotifier<String?> speakingId = ValueNotifier<String?>(null);

  /// True while the microphone is capturing speech (including short pauses).
  final ValueNotifier<bool> listening = ValueNotifier<bool>(false);

  /// Microphone input level (0–1) for the listening animation.
  final ValueNotifier<double> soundLevel = ValueNotifier<double>(0);

  /// Read every new assistant reply automatically.
  final ValueNotifier<bool> autoRead = ValueNotifier<bool>(false);

  /// Silence after the last spoken word that ends the turn.
  Duration pauseAllowance = const Duration(milliseconds: 3500);
  static const _initialSilence = Duration(seconds: 8);
  static const _maxCapture = Duration(seconds: 120);

  // ---------------------------------------------------------------- dictation state
  bool? _speechReady;
  bool _captureActive = false;
  bool _sessionOpen = false;
  bool _stopRequested = false;
  int _captureEpoch = 0;
  int _restartFailures = 0;
  String _locale = 'en_IN';
  String _committed = '';
  String _sessionWords = '';
  bool _alternateEmergency = false;
  DateTime _captureStart = DateTime.now();
  DateTime? _lastHeard;
  Timer? _idleTimer;
  Timer? _endCheck;
  Timer? _safetyTimer;
  ValueChanged<String>? _onText;
  void Function(String, bool)? _onFinal;

  String get _combined => [
    _committed,
    _sessionWords,
  ].where((s) => s.trim().isNotEmpty).join(' ').trim();

  /// Whether this device supports speech recognition (asks for microphone permission once).
  Future<bool> get speechAvailable async {
    if (_speechReady == true) return true;
    try {
      _speechReady = await _speech.initialize(
        onStatus: _onStatus,
        onError: (error) {
          if (!_captureActive) {
            listening.value = false;
            soundLevel.value = 0;
            return;
          }
          final code = error.errorMsg;
          // Silence / no match / client errors just end this short session;
          // the capture continues and earlier words are kept.
          const soft = {
            'error_speech_timeout',
            'error_no_match',
            'error_client',
            'error_busy',
            'error_recognizer_busy',
          };
          if (soft.contains(code) || !error.permanent) {
            if (code == 'error_busy' || code == 'error_recognizer_busy') {
              _restartFailures++;
            }
            _sessionEnded(_captureEpoch);
          } else {
            _finish();
          }
        },
      );
    } catch (_) {
      _speechReady = false;
    }
    return _speechReady!;
  }

  void _onStatus(String status) {
    if (!_captureActive) return;
    if (status == 'listening') {
      listening.value = true;
      return;
    }
    if (status == 'done' || status == 'notListening') {
      soundLevel.value = 0;
      final epoch = _captureEpoch;
      _endCheck?.cancel();
      // Give the final result a moment to arrive before closing the session.
      _endCheck = Timer(const Duration(milliseconds: 450), () {
        if (epoch == _captureEpoch && _sessionOpen && !_speech.isListening) {
          _sessionEnded(epoch);
        }
      });
    }
  }

  /// Starts a dictation turn. [onText] receives the full text heard so far
  /// (earlier phrases included); [onFinal] the final text when the turn ends.
  Future<bool> startListening({
    required ValueChanged<String> onText,
    void Function(String, bool)? onFinal,
    bool bangla = false,
  }) async {
    final epoch = ++_captureEpoch;
    if (!await speechAvailable || epoch != _captureEpoch) return false;
    await stop();
    if (epoch != _captureEpoch) return false;
    _locale = await _pickLocale(bangla);
    if (epoch != _captureEpoch) return false;
    _cancelTimers();
    _committed = '';
    _sessionWords = '';
    _alternateEmergency = false;
    _stopRequested = false;
    _restartFailures = 0;
    _captureStart = DateTime.now();
    _lastHeard = null;
    _onText = onText;
    _onFinal = onFinal;
    _captureActive = true;
    listening.value = true;
    _armIdle(epoch, _initialSilence);
    final ok = await _listen(epoch);
    if (!ok && epoch == _captureEpoch) {
      _captureActive = false;
      listening.value = false;
      _onFinal = null;
    }
    return ok;
  }

  Future<String> _pickLocale(bool bangla) async {
    // Prefer the requested language and region; never switch silently to an
    // unrelated device language.
    final preferences = bangla
        ? const ['bn-bd', 'bn-in', 'bn']
        : const ['en-in', 'en-bd', 'en-gb', 'en-us', 'en'];
    var locale = bangla ? 'bn_BD' : 'en_IN';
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
    return locale;
  }

  Future<bool> _listen(int epoch) async {
    if (!_captureActive || epoch != _captureEpoch) return false;
    _sessionOpen = true;
    _sessionWords = '';
    try {
      await _speech.listen(
        localeId: _locale,
        listenFor: const Duration(seconds: 45),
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
          var heard = result.recognizedWords.trim();
          // On the final result, choose the guess that best fits CareLink's
          // vocabulary (doctor names, tests, commands), then fix near-misses.
          if (result.finalResult && result.alternates.length > 1) {
            heard = VoiceVocabulary.best([
              for (final a in result.alternates)
                (words: a.recognizedWords, confidence: a.confidence),
            ]).trim();
          }
          final words = VoiceVocabulary.correct(heard);
          // Alternate hypotheses can suggest a possible emergency, but are
          // never promoted to a confirmed call instruction.
          if (result.alternates.any(
            (c) =>
                EmergencySupport.wantsCall(c.recognizedWords) ||
                EmergencySupport.resemblesEmergencyNumber(c.recognizedWords),
          )) {
            _alternateEmergency = true;
          }
          if (words.isNotEmpty && words != _sessionWords) {
            _sessionWords = words;
            _lastHeard = DateTime.now();
            _restartFailures = 0;
            _armIdle(epoch, pauseAllowance);
            _onText?.call(_combined);
            // An explicit emergency command must not wait for a pause.
            if (EmergencySupport.wantsCall(_combined)) {
              _stopRequested = true;
              _finish();
              _speech.stop().catchError((_) {});
              return;
            }
          }
          if (result.finalResult) _sessionEnded(epoch);
        },
      );
      return true;
    } catch (_) {
      _sessionOpen = false;
      return false;
    }
  }

  /// One recognition session ended (final result, silence or soft error).
  void _sessionEnded(int epoch) {
    if (epoch != _captureEpoch || !_sessionOpen) return;
    _sessionOpen = false;
    _endCheck?.cancel();
    _commitSession();
    if (!_captureActive) return;
    if (_stopRequested || _restartFailures > 3) {
      _finish();
      return;
    }
    final now = DateTime.now();
    final heard = _committed.isNotEmpty;
    final silence = now.difference(_lastHeard ?? _captureStart);
    final limit = heard ? pauseAllowance : _initialSilence;
    if (now.difference(_captureStart) > _maxCapture || silence >= limit) {
      _finish();
      return;
    }
    // Keep listening through the pause and append whatever comes next.
    final delay = Duration(milliseconds: _restartFailures > 0 ? 400 : 120);
    Timer(delay, () async {
      if (!_captureActive || epoch != _captureEpoch || _sessionOpen) return;
      final ok = await _listen(epoch);
      if (!ok && epoch == _captureEpoch) {
        _restartFailures++;
        if (_restartFailures > 3) {
          _finish();
        } else {
          _sessionEnded(epoch);
        }
      }
    });
  }

  void _commitSession() {
    final words = _sessionWords.trim();
    if (words.isNotEmpty) {
      _committed = _committed.isEmpty ? words : '$_committed $words';
    }
    _sessionWords = '';
  }

  /// Ends the turn after [after] of silence unless new words reset the timer.
  void _armIdle(int epoch, Duration after) {
    _idleTimer?.cancel();
    _idleTimer = Timer(after, () {
      if (epoch != _captureEpoch || !_captureActive) return;
      _requestStop(epoch);
    });
  }

  void _requestStop(int epoch) {
    _stopRequested = true;
    if (!_sessionOpen) {
      _finish();
      return;
    }
    _speech.stop().catchError((_) {});
    // If the platform never reports the end, finish anyway.
    _safetyTimer?.cancel();
    _safetyTimer = Timer(const Duration(milliseconds: 1500), () {
      if (epoch == _captureEpoch && _captureActive) {
        _sessionOpen = false;
        _commitSession();
        _finish();
      }
    });
  }

  void _finish() {
    if (!_captureActive) return;
    _captureActive = false;
    _cancelTimers();
    if (_sessionOpen) {
      _sessionOpen = false;
      _commitSession();
    }
    listening.value = false;
    soundLevel.value = 0;
    final callback = _onFinal;
    _onFinal = null;
    _onText = null;
    callback?.call(_combined, _alternateEmergency);
  }

  void _cancelTimers() {
    _idleTimer?.cancel();
    _endCheck?.cancel();
    _safetyTimer?.cancel();
  }

  /// Ends the turn now and delivers what was heard (the mic button).
  Future<void> stopListening() async {
    if (!_captureActive) {
      listening.value = false;
      return;
    }
    _requestStop(_captureEpoch);
  }

  /// Abandons the turn without delivering text.
  Future<void> cancelListening() async {
    ++_captureEpoch;
    _captureActive = false;
    _sessionOpen = false;
    _onFinal = null;
    _onText = null;
    _cancelTimers();
    listening.value = false;
    soundLevel.value = 0;
    try {
      await _speech.cancel();
    } catch (_) {}
  }

  // ---------------------------------------------------------------- read-aloud

  bool _ttsReady = false;
  Set<String> _languages = {};
  int _speechToken = 0;

  Future<void> _initTts() async {
    if (_ttsReady) return;
    _ttsReady = true;
    try {
      // Sentences are queued one by one so long replies are not cut off.
      await _tts.awaitSpeakCompletion(true);
      await _tts.setSpeechRate(
        defaultTargetPlatform == TargetPlatform.iOS ? .5 : .46,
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
    _tts.setCancelHandler(() => speakingId.value = null);
    _tts.setErrorHandler((_) => speakingId.value = null);
  }

  String? _currentLanguage;

  /// Bengali text is read with a Bangla voice when the device has one.
  Future<void> _chooseLanguage(String text) async {
    final bangla = RegExp(r'[ঀ-৿]').hasMatch(text);
    final wanted = bangla
        ? const ['bn-bd', 'bn-in', 'bn']
        : const ['en-in', 'en-gb', 'en-us', 'en'];
    for (final code in wanted) {
      if (_languages.isEmpty ||
          _languages.contains(code) ||
          _languages.contains(code.replaceAll('-', '_'))) {
        final tag = code.length > 2
            ? '${code.substring(0, 2)}-${code.substring(3).toUpperCase()}'
            : code;
        if (_currentLanguage == tag) return;
        try {
          await _tts.setLanguage(tag);
          _currentLanguage = tag;
          return;
        } catch (_) {}
      }
    }
  }

  /// Turns chat formatting into natural speech.
  static String speakable(String text) {
    final s = text
        .replaceAll(RegExp(r'https?://\S+'), 'the link on screen')
        .replaceAll(
          RegExp(
            r'[\u{1F300}-\u{1FAFF}\u{2600}-\u{27BF}\u{2B00}-\u{2BFF}\u{FE0F}]',
            unicode: true,
          ),
          '',
        )
        .replaceAllMapped(RegExp(r'#(\d+)'), (m) => 'number ${m[1]}')
        .replaceAll(RegExp(r'[*_#`>|]+'), '')
        .replaceAllMapped(
          RegExp(r'৳\s?([\d,]+(?:\.\d+)?)'),
          (m) => '${m[1]!.replaceAll(',', '').replaceAll(RegExp(r'\.0+$'), '')} taka',
        )
        // Prescription dose patterns: 1+0+1 -> morning and night.
        .replaceAllMapped(
          RegExp(r'\b([0-2])\s*\+\s*([0-2])\s*\+\s*([0-2])\b'),
          (m) => _dosePattern(m[1]!, m[2]!, m[3]!),
        )
        // Clock times: 17:00:00 -> 5 PM, 09:30 -> 9:30 AM.
        .replaceAllMapped(
          RegExp(
            r'\b([01]?\d|2[0-3]):([0-5]\d)(?::[0-5]\d)?(?:\s*([AaPp])\.?[Mm]\.?)?',
          ),
          (m) => _spokenTime(m[1]!, m[2]!, m[3]),
        )
        .replaceAll(RegExp(r'\bBD time\b'), 'Bangladesh time')
        .replaceAll(RegExp(r'\btabs?\b', caseSensitive: false), 'tablet')
        .replaceAll(RegExp(r'\bcaps?\b', caseSensitive: false), 'capsule')
        .replaceAll('৳', ' taka ')
        .replaceAll(RegExp(r'\bDr\.\s?'), 'Doctor ')
        .replaceAll(RegExp(r'\bProf\.\s?'), 'Professor ')
        .replaceAll(RegExp(r'\be\.g\.', caseSensitive: false), 'for example')
        .replaceAll(RegExp(r'\bi\.e\.', caseSensitive: false), 'that is')
        .replaceAll(RegExp(r'\bmg\b'), ' milligrams')
        .replaceAll(RegExp(r'\bml\b'), ' millilitres')
        .replaceAll(' & ', ' and ')
        .replaceAll('→', ' to ')
        .replaceAll('★', ' rating ')
        .replaceAll(RegExp(r'“|”'), '"')
        .replaceAll(RegExp(r'^\s*(?:•|-|\d+[.)])\s*', multiLine: true), '')
        .replaceAll(RegExp(r'\n{2,}'), '. ')
        .replaceAll('\n', '. ')
        .replaceAllMapped(RegExp(r'\s+([.,])'), (m) => m[1]!)
        .replaceAllMapped(RegExp(r'([.!?])\.'), (m) => m[1]!)
        .replaceAll(RegExp(r'\s{2,}'), ' ')
        .trim();
    return s;
  }

  static String _spokenTime(String h, String m, String? meridiem) {
    var hour = int.parse(h);
    final minutes = m == '00' ? '' : ':$m';
    if (meridiem != null) {
      return '${hour == 0 ? 12 : hour}$minutes ${meridiem.toUpperCase()}M';
    }
    final pm = hour >= 12;
    hour = hour % 12 == 0 ? 12 : hour % 12;
    return '$hour$minutes ${pm ? 'PM' : 'AM'}';
  }

  static String _dosePattern(String morning, String noon, String night) {
    String part(String count, String when) => count == '0'
        ? ''
        : count == '1'
        ? when
        : '$count in the $when';
    final parts = [
      part(morning, 'morning'),
      part(noon, 'afternoon'),
      part(night, 'night'),
    ].where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return 'none';
    if (parts.length == 1) return '${parts.first} only';
    return '${parts.sublist(0, parts.length - 1).join(', ')} and ${parts.last}';
  }

  /// Short sentence chunks; Android TTS refuses very long utterances.
  static List<String> _chunks(String text) {
    final sentences = text
        .split(RegExp(r'(?<=[.!?।])\s+'))
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty);
    final out = <String>[];
    var current = '';
    for (final sentence in sentences) {
      if (current.isEmpty) {
        current = sentence;
      } else if (current.length + sentence.length < 280) {
        current = '$current $sentence';
      } else {
        out.add(current);
        current = sentence;
      }
    }
    if (current.isNotEmpty) out.add(current);
    return out;
  }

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
    final token = ++_speechToken;
    try {
      await _tts.stop();
      speakingId.value = id;
      for (final chunk in _chunks(words)) {
        if (token != _speechToken) return;
        await _chooseLanguage(chunk);
        if (token != _speechToken) return;
        await _tts.speak(chunk);
      }
    } catch (_) {
      // Ignore: the UI simply stops showing the speaker as active.
    } finally {
      if (token == _speechToken) speakingId.value = null;
    }
  }

  bool get isSpeaking => speakingId.value != null;

  Future<void> stop() async {
    ++_speechToken;
    speakingId.value = null;
    try {
      await _tts.stop();
    } catch (_) {}
  }
}
