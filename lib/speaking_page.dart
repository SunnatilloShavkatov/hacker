// This page intentionally uses Rive state-machine input APIs so the shipped
// asset can be driven without editor-side data binding changes.
// ignore_for_file: deprecated_member_use

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:rive/rive.dart' as rive;
import 'package:speech_to_text/speech_recognition_error.dart';
import 'package:speech_to_text/speech_recognition_result.dart';
import 'package:speech_to_text/speech_to_text.dart';

class SpeakingPage extends StatefulWidget {
  const SpeakingPage({super.key});

  @override
  State<SpeakingPage> createState() => _SpeakingPageState();
}

class _SpeakingPageState extends State<SpeakingPage> {
  static const _assetPath = 'assets/wave-hear-and-talk.riv';
  static const _backgroundColor = Color(0xFFF2F6F1);
  static const _talkingHoldDuration = Duration(seconds: 10);

  final SpeechToText _speech = SpeechToText();

  rive.File? _riveFile;
  rive.RiveWidgetController? _controller;
  rive.BooleanInput? _talkBool;
  rive.TriggerInput? _talkTrigger;
  rive.BooleanInput? _hearBool;
  rive.TriggerInput? _hearTrigger;
  rive.TriggerInput? _checkTrigger;

  Timer? _talkHoldTimer;

  bool _speechReady = false;
  bool _isLoading = true;
  bool _isListening = false;
  bool _isTalkingHold = false;
  bool _micPermissionDenied = false;

  double _soundLevel = 0;
  double _minSoundLevel = 50000;
  double _maxSoundLevel = -50000;

  String _recognizedWords = '';
  String _lastFinalWords = '';
  String _statusText = 'Mikrofon tayyor emas';
  String _errorText = '';

  @override
  void initState() {
    super.initState();
    unawaited(_initializePage());
  }

  Future<void> _initializePage() async {
    try {
      await _loadRive();
      await _initSpeech();
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _errorText = error.toString();
      });
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _loadRive() async {
    final file = await rive.File.asset(_assetPath, riveFactory: rive.Factory.flutter);

    if (!mounted) {
      file?.dispose();
      return;
    }

    if (file == null) {
      throw StateError('Rive faylni ochib bo‘lmadi: $_assetPath');
    }

    final controller = rive.RiveWidgetController(file);

    _riveFile?.dispose();
    _controller?.dispose();

    _riveFile = file;
    _controller = controller;
    _bindRiveInputs(controller.stateMachine);
  }

  Future<void> _initSpeech() async {
    final hasSpeech = await _speech.initialize(onError: _onSpeechError, onStatus: _onSpeechStatus);

    if (!mounted) {
      return;
    }

    setState(() {
      _speechReady = hasSpeech;
      _statusText = hasSpeech ? 'Mikrofon tayyor' : 'Speech service mavjud emas';
    });
  }

  void _bindRiveInputs(rive.StateMachine stateMachine) {
    _disposeRiveInputs();

    _talkBool = stateMachine.boolean('Talk');
    _talkTrigger = _talkBool == null ? stateMachine.trigger('Talk') : null;

    _hearBool = stateMachine.boolean('Hear');
    _hearTrigger = _hearBool == null ? stateMachine.trigger('Hear') : null;

    _checkTrigger = stateMachine.trigger('Check');
  }

  Future<void> _toggleListening() async {
    if (_isListening) {
      await _stopListening();
      return;
    }

    await _startListening();
  }

  Future<void> _startListening() async {
    _talkHoldTimer?.cancel();

    final micStatus = await Permission.microphone.request();
    if (!mounted) {
      return;
    }

    if (!micStatus.isGranted) {
      setState(() {
        _micPermissionDenied = true;
        _errorText = 'Mikrofon ruxsati berilmadi.';
        _statusText = 'Mikrofon ruxsati kerak';
      });
      return;
    }

    if (!_speechReady) {
      await _initSpeech();
      if (!_speechReady) {
        return;
      }
    }

    setState(() {
      _micPermissionDenied = false;
      _errorText = '';
      _isListening = true;
      _isTalkingHold = false;
      _recognizedWords = '';
      _statusText = 'Eshitayapman... gapiring';
      _soundLevel = 0;
    });

    _setHearActive(true);
    _setTalkActive(false);

    await _speech.listen(
      onResult: _onSpeechResult,
      onSoundLevelChange: _onSoundLevelChange,
      listenFor: const Duration(minutes: 1),
      pauseFor: const Duration(seconds: 4),
      listenOptions: SpeechListenOptions(autoPunctuation: true, cancelOnError: true, listenMode: ListenMode.dictation),
    );
  }

  Future<void> _stopListening() async {
    await _speech.stop();
    _finalizeListeningSession();
  }

  void _finalizeListeningSession() {
    if (!_isListening && !_speech.isListening) {
      return;
    }

    _setHearActive(false);
    _checkTrigger?.fire();

    setState(() {
      _isListening = false;
      _statusText = _lastFinalWords.isEmpty ? 'Mikrofon o‘chdi' : 'Mikrofon o‘chdi, javob animatsiyasi ishlayapti';
      _soundLevel = 0;
    });

    _startTalkingHold();
  }

  void _startTalkingHold() {
    _talkHoldTimer?.cancel();
    _setTalkActive(true);

    setState(() {
      _isTalkingHold = true;
    });

    _talkHoldTimer = Timer(_talkingHoldDuration, () {
      if (!mounted) {
        return;
      }

      _setTalkActive(false);
      setState(() {
        _isTalkingHold = false;
        if (!_isListening) {
          _statusText = 'Qayta gapirish uchun mikrofonni yoqing';
        }
      });
    });
  }

  void _setHearActive(bool active) {
    if (_hearBool case final hearBool?) {
      hearBool.value = active;
      return;
    }

    if (active) {
      _hearTrigger?.fire();
    }
  }

  void _setTalkActive(bool active) {
    if (_talkBool case final talkBool?) {
      talkBool.value = active;
      return;
    }

    if (active) {
      _talkTrigger?.fire();
    }
  }

  void _onSpeechResult(SpeechRecognitionResult result) {
    if (!mounted) {
      return;
    }

    setState(() {
      _recognizedWords = result.recognizedWords.trim();
      if (result.finalResult && _recognizedWords.isNotEmpty) {
        _lastFinalWords = _recognizedWords;
      }
    });
  }

  void _onSoundLevelChange(double level) {
    _minSoundLevel = math.min(_minSoundLevel, level);
    _maxSoundLevel = math.max(_maxSoundLevel, level);

    if (!mounted) {
      return;
    }

    setState(() {
      _soundLevel = level;
    });
  }

  void _onSpeechStatus(String status) {
    if (!mounted) {
      return;
    }

    final normalized = status.toLowerCase();
    if (normalized == 'done' || normalized == 'notlistening') {
      _finalizeListeningSession();
      return;
    }

    setState(() {
      _statusText = switch (normalized) {
        'listening' => 'Eshitayapman... gapiring',
        _ => status,
      };
    });
  }

  void _onSpeechError(SpeechRecognitionError error) {
    if (!mounted) {
      return;
    }

    setState(() {
      _errorText = error.errorMsg;
      if (!error.permanent) {
        _statusText = 'Qayta urinib ko‘ring';
      }
    });

    _finalizeListeningSession();
  }

  double get _normalizedLevel {
    final range = (_maxSoundLevel - _minSoundLevel).abs();
    if (!_isListening || range < 1) {
      return 0;
    }

    return ((_soundLevel - _minSoundLevel) / range).clamp(0.0, 1.0);
  }

  void _disposeRiveInputs() {
    _talkBool?.dispose();
    _talkBool = null;
    _talkTrigger?.dispose();
    _talkTrigger = null;
    _hearBool?.dispose();
    _hearBool = null;
    _hearTrigger?.dispose();
    _hearTrigger = null;
    _checkTrigger?.dispose();
    _checkTrigger = null;
  }

  @override
  void dispose() {
    _talkHoldTimer?.cancel();
    _speech.cancel().ignore();
    _disposeRiveInputs();
    _controller?.dispose();
    _riveFile?.dispose();
    super.dispose();
  }

  Widget _buildStatusPill() {
    final color = _isListening
        ? const Color(0xFF0F9D58)
        : _isTalkingHold
        ? const Color(0xFFEE8B2D)
        : const Color(0xFF6B7280);

    final label = _isListening
        ? 'LISTENING'
        : _isTalkingHold
        ? 'TALKING 10S'
        : 'READY';

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(999)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(Icons.circle, size: 10, color: color),
          const SizedBox(width: 8),
          Text(
            label,
            style: TextStyle(color: color, fontWeight: FontWeight.w700, letterSpacing: 0.5),
          ),
        ],
      ),
    );
  }

  Widget _buildRiveScene() {
    if (_controller == null) {
      return const SizedBox.shrink();
    }

    return Expanded(
      child: Stack(
        children: <Widget>[
          Positioned.fill(
            child: DecoratedBox(
              decoration: const BoxDecoration(
                gradient: RadialGradient(colors: <Color>[Color(0xFFF7FBF7), _backgroundColor], radius: 0.9),
              ),
              child: rive.RiveWidget(controller: _controller!, fit: rive.Fit.cover),
            ),
          ),
          Positioned(
            left: 20,
            right: 20,
            top: 12,
            child: SafeArea(
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: <Widget>[
                  IconButton.filledTonal(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.arrow_back),
                  ),
                  _buildStatusPill(),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTranscriptPanel() {
    final liveText = _recognizedWords.isNotEmpty
        ? _recognizedWords
        : (_isListening
              ? 'Gapiring, matn shu yerda chiqadi...'
              : 'Mikrofonni yoqsangiz, app sizning gaplaringizni yozib boradi.');

    final displayLevel = (_normalizedLevel * 100).round();

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
      decoration: const BoxDecoration(
        color: _backgroundColor,
        borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Text(
            'Speaking Assistant',
            style: Theme.of(
              context,
            ).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800, color: const Color(0xFF172026)),
          ),
          const SizedBox(height: 8),
          Text(_statusText, style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: const Color(0xFF4C5B63))),
          const SizedBox(height: 18),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.72),
              borderRadius: BorderRadius.circular(24),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  'Live transcript',
                  style: Theme.of(
                    context,
                  ).textTheme.labelLarge?.copyWith(letterSpacing: 0.3, color: const Color(0xFF60717A)),
                ),
                const SizedBox(height: 10),
                Text(
                  liveText,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    height: 1.35,
                    fontWeight: FontWeight.w600,
                    color: const Color(0xFF172026),
                  ),
                ),
                if (_lastFinalWords.isNotEmpty && _lastFinalWords != _recognizedWords) ...<Widget>[
                  const SizedBox(height: 14),
                  Text(
                    'Oxirgi yakuniy matn: $_lastFinalWords',
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: const Color(0xFF60717A)),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: <Widget>[
              Expanded(
                child: _InfoChip(icon: Icons.multitrack_audio, title: 'Signal', value: '$displayLevel%'),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _InfoChip(
                  icon: Icons.timer_outlined,
                  title: 'Talk hold',
                  value: _isTalkingHold ? '10 sec active' : 'Idle',
                ),
              ),
            ],
          ),
          if (_errorText.isNotEmpty) ...<Widget>[
            const SizedBox(height: 16),
            Text(
              _errorText,
              style: Theme.of(
                context,
              ).textTheme.bodyMedium?.copyWith(color: const Color(0xFFB42318), fontWeight: FontWeight.w600),
            ),
          ],
          if (_micPermissionDenied) ...<Widget>[
            const SizedBox(height: 12),
            TextButton.icon(
              onPressed: openAppSettings,
              icon: const Icon(Icons.settings_outlined),
              label: const Text('Open settings'),
            ),
          ],
          const SizedBox(height: 18),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: _isLoading ? null : _toggleListening,
              style: FilledButton.styleFrom(
                backgroundColor: _isListening ? const Color(0xFFC53434) : const Color(0xFF0F766E),
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 18),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
              ),
              icon: Icon(_isListening ? Icons.mic_off_rounded : Icons.mic_rounded),
              label: Text(
                _isListening ? 'Stop microphone' : 'Start speaking',
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: _backgroundColor,
    body: SafeArea(
      top: false,
      child: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : Column(children: <Widget>[_buildRiveScene(), _buildTranscriptPanel()]),
    ),
  );
}

class _InfoChip extends StatelessWidget {
  const _InfoChip({required this.icon, required this.title, required this.value});

  final IconData icon;
  final String title;
  final String value;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.72), borderRadius: BorderRadius.circular(22)),
    child: Row(
      children: <Widget>[
        Icon(icon, color: const Color(0xFF0F766E)),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(title, style: Theme.of(context).textTheme.labelMedium?.copyWith(color: const Color(0xFF60717A))),
              const SizedBox(height: 2),
              Text(
                value,
                style: Theme.of(
                  context,
                ).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700, color: const Color(0xFF172026)),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}
