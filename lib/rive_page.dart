// Rive 0.14 generic state-machine input inspection still depends on deprecated
// runtime input APIs. This page keeps them enabled intentionally so the loaded
// .riv file can expose all available controls without hardcoding bindings.
// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:rive/rive.dart' as rive;

class RivePage extends StatefulWidget {
  const RivePage({super.key});

  @override
  State<RivePage> createState() => _RivePageState();
}

class _RivePageState extends State<RivePage> {
  static const _assetPath = 'assets/wave-hear-and-talk.riv';

  rive.File? _file;
  rive.RiveWidgetController? _controller;
  rive.Artboard? _animationArtboard;
  rive.SingleAnimationPainter? _animationPainter;

  bool _isLoading = true;
  bool _isPlaying = true;
  String? _error;

  List<_ArtboardDetails> _artboards = const <_ArtboardDetails>[];
  String? _selectedArtboard;
  String? _selectedStateMachine;
  String? _selectedAnimation;
  _PreviewMode _previewMode = _PreviewMode.stateMachine;

  final List<_InputBinding> _inputs = <_InputBinding>[];
  final List<_RiveEventLog> _events = <_RiveEventLog>[];

  @override
  void initState() {
    super.initState();
    _loadRiveFile().ignore();
  }

  Future<void> _loadRiveFile() async {
    _disposePreview();
    _file?.dispose();

    setState(() {
      _isLoading = true;
      _error = null;
      _events.clear();
      _artboards = const <_ArtboardDetails>[];
    });

    try {
      final file = await rive.File.asset(_assetPath, riveFactory: rive.Factory.flutter);

      if (!mounted) {
        file?.dispose();
        return;
      }

      if (file == null) {
        throw StateError('Rive faylni ochib bo‘lmadi: $_assetPath');
      }

      final artboards = _inspectArtboards(file);
      if (artboards.isEmpty) {
        throw StateError('Rive faylda artboard topilmadi.');
      }

      final defaultArtboard = file.defaultArtboard();
      final selectedArtboard = defaultArtboard?.name ?? artboards.first.name;
      defaultArtboard?.dispose();

      _file = file;
      _artboards = artboards;
      _selectedArtboard = selectedArtboard;
      _syncSelectionWithArtboard();
      _buildPreview();

      setState(() {
        _isLoading = false;
      });
    } catch (error) {
      _disposePreview();
      _file?.dispose();
      _file = null;

      if (!mounted) {
        return;
      }

      setState(() {
        _isLoading = false;
        _error = error.toString();
      });
    }
  }

  List<_ArtboardDetails> _inspectArtboards(rive.File file) {
    final artboards = <_ArtboardDetails>[];

    for (var index = 0; ; index += 1) {
      final artboard = file.artboardAt(index);
      if (artboard == null) {
        break;
      }

      final stateMachines = <String>[];
      for (var stateMachineIndex = 0; stateMachineIndex < artboard.stateMachineCount(); stateMachineIndex += 1) {
        final stateMachine = artboard.stateMachineAt(stateMachineIndex);
        if (stateMachine != null) {
          stateMachines.add(stateMachine.name);
          stateMachine.dispose();
        }
      }

      final animations = <String>[];
      for (var animationIndex = 0; animationIndex < artboard.animationCount(); animationIndex += 1) {
        animations.add(artboard.animationAt(animationIndex).name);
      }

      final defaultStateMachine = artboard.defaultStateMachine();
      final defaultStateMachineName = defaultStateMachine?.name;
      defaultStateMachine?.dispose();

      artboards.add(
        _ArtboardDetails(
          name: artboard.name,
          stateMachines: stateMachines,
          animations: animations,
          defaultStateMachine: defaultStateMachineName,
        ),
      );

      artboard.dispose();
    }

    return artboards;
  }

  _ArtboardDetails? get _currentArtboardDetails {
    for (final artboard in _artboards) {
      if (artboard.name == _selectedArtboard) {
        return artboard;
      }
    }
    return null;
  }

  void _syncSelectionWithArtboard() {
    final details = _currentArtboardDetails;
    if (details == null) {
      return;
    }

    if (details.hasStateMachines) {
      _selectedStateMachine = details.stateMachines.contains(_selectedStateMachine)
          ? _selectedStateMachine
          : details.defaultStateMachine ?? details.stateMachines.first;
      if (_previewMode == _PreviewMode.animation && !details.hasAnimations) {
        _previewMode = _PreviewMode.stateMachine;
      }
    } else {
      _selectedStateMachine = null;
    }

    if (details.hasAnimations) {
      _selectedAnimation = details.animations.contains(_selectedAnimation)
          ? _selectedAnimation
          : details.animations.first;
      if (_previewMode == _PreviewMode.stateMachine && !details.hasStateMachines) {
        _previewMode = _PreviewMode.animation;
      }
    } else {
      _selectedAnimation = null;
    }
  }

  void _buildPreview() {
    _disposePreview();

    final file = _file;
    final details = _currentArtboardDetails;
    if (file == null || details == null) {
      return;
    }

    if (_previewMode == _PreviewMode.stateMachine && details.hasStateMachines) {
      final controller = rive.RiveWidgetController(
        file,
        artboardSelector: rive.ArtboardSelector.byName(details.name),
        stateMachineSelector: rive.StateMachineSelector.byName(_selectedStateMachine!),
      )..active = _isPlaying;
      controller.stateMachine.addEventListener(_onRiveEvent);
      _controller = controller;
      _inputs.addAll(_createInputs(controller.stateMachine));
      return;
    }

    if (_previewMode == _PreviewMode.animation && details.hasAnimations) {
      final artboard = file.artboard(details.name);
      if (artboard == null) {
        _error = 'Artboard ochilmadi: ${details.name}';
        return;
      }

      _animationArtboard = artboard;
      _animationPainter = rive.SingleAnimationPainter(_selectedAnimation!);
    }
  }

  List<_InputBinding> _createInputs(rive.StateMachine stateMachine) {
    final inputs = <_InputBinding>[];

    for (var index = 0; ; index += 1) {
      final input = stateMachine.inputAt(index);
      if (input == null) {
        break;
      }

      if (input is rive.NumberInput) {
        inputs.add(_InputBinding.number(input));
      } else if (input is rive.BooleanInput) {
        inputs.add(_InputBinding.boolean(input));
      } else if (input is rive.TriggerInput) {
        inputs.add(_InputBinding.trigger(input));
      } else {
        input.dispose();
      }
    }

    return inputs;
  }

  void _onRiveEvent(rive.Event event) {
    final properties = event.properties.entries.map((entry) => '${entry.key}: ${entry.value.value}').join(', ');

    final details = switch (event) {
      rive.OpenUrlEvent() => '${event.type.name} • ${event.url}',
      _ => event.type.name,
    };

    if (!mounted) {
      event.dispose();
      return;
    }

    setState(() {
      _events.insert(
        0,
        _RiveEventLog(name: event.name, details: properties.isEmpty ? details : '$details • $properties'),
      );
      if (_events.length > 8) {
        _events.removeRange(8, _events.length);
      }
    });

    event.dispose();
  }

  void _disposePreview() {
    if (_controller != null) {
      _controller!.stateMachine.removeEventListener(_onRiveEvent);
      _controller!.dispose();
      _controller = null;
    }

    for (final input in _inputs) {
      input.dispose();
    }
    _inputs.clear();

    _animationPainter?.dispose();
    _animationPainter = null;

    _animationArtboard?.dispose();
    _animationArtboard = null;
  }

  @override
  void dispose() {
    _disposePreview();
    _file?.dispose();
    super.dispose();
  }

  void _changeArtboard(String? value) {
    if (value == null || value == _selectedArtboard) {
      return;
    }

    setState(() {
      _selectedArtboard = value;
      _events.clear();
      _syncSelectionWithArtboard();
      _buildPreview();
    });
  }

  void _changeStateMachine(String? value) {
    if (value == null || value == _selectedStateMachine) {
      return;
    }

    setState(() {
      _selectedStateMachine = value;
      _events.clear();
      _buildPreview();
    });
  }

  void _changeAnimation(String? value) {
    if (value == null || value == _selectedAnimation) {
      return;
    }

    setState(() {
      _selectedAnimation = value;
      _buildPreview();
    });
  }

  void _changePreviewMode(_PreviewMode mode) {
    if (mode == _previewMode) {
      return;
    }

    setState(() {
      _previewMode = mode;
      _events.clear();
      _buildPreview();
    });
  }

  Widget _buildPreviewCard() {
    final details = _currentArtboardDetails;
    final hasStateMachinePreview = _previewMode == _PreviewMode.stateMachine && _controller != null;
    final hasAnimationPreview =
        _previewMode == _PreviewMode.animation && _animationArtboard != null && _animationPainter != null;

    Widget child;
    if (hasStateMachinePreview) {
      child = rive.RiveWidget(controller: _controller!);
    } else if (hasAnimationPreview) {
      child = TickerMode(
        enabled: _isPlaying,
        child: rive.RiveArtboardWidget(artboard: _animationArtboard!, painter: _animationPainter!),
      );
    } else if (details == null) {
      child = const Center(child: Text('Artboard topilmadi'));
    } else {
      child = Center(
        child: Text(
          'Bu artboard uchun preview topilmadi.\nState machine yoki animation yo‘q.',
          style: Theme.of(context).textTheme.bodyMedium,
          textAlign: TextAlign.center,
        ),
      );
    }

    return Container(
      height: 320,
      width: double.infinity,
      decoration: BoxDecoration(
        color: const Color(0xFFF6F8FB),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFD9E0EA)),
      ),
      padding: const EdgeInsets.all(12),
      child: ClipRRect(borderRadius: BorderRadius.circular(16), child: child),
    );
  }

  Widget _buildToolbar() {
    final details = _currentArtboardDetails;
    final theme = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text('Rive Controls', style: theme.textTheme.titleLarge),
        const SizedBox(height: 16),
        DropdownButtonFormField<String>(
          initialValue: _selectedArtboard,
          decoration: const InputDecoration(labelText: 'Artboard', border: OutlineInputBorder()),
          items: _artboards
              .map((artboard) => DropdownMenuItem<String>(value: artboard.name, child: Text(artboard.name)))
              .toList(),
          onChanged: _changeArtboard,
        ),
        if (details != null) ...<Widget>[
          const SizedBox(height: 16),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: <Widget>[
              if (details.hasStateMachines)
                ChoiceChip(
                  label: const Text('State machine'),
                  selected: _previewMode == _PreviewMode.stateMachine,
                  onSelected: (_) => _changePreviewMode(_PreviewMode.stateMachine),
                ),
              if (details.hasAnimations)
                ChoiceChip(
                  label: const Text('Animation'),
                  selected: _previewMode == _PreviewMode.animation,
                  onSelected: (_) => _changePreviewMode(_PreviewMode.animation),
                ),
            ],
          ),
          const SizedBox(height: 16),
          if (_previewMode == _PreviewMode.stateMachine && details.hasStateMachines)
            DropdownButtonFormField<String>(
              initialValue: _selectedStateMachine,
              decoration: const InputDecoration(labelText: 'State machine', border: OutlineInputBorder()),
              items: details.stateMachines
                  .map((machine) => DropdownMenuItem<String>(value: machine, child: Text(machine)))
                  .toList(),
              onChanged: _changeStateMachine,
            ),
          if (_previewMode == _PreviewMode.animation && details.hasAnimations)
            DropdownButtonFormField<String>(
              initialValue: _selectedAnimation,
              decoration: const InputDecoration(labelText: 'Animation', border: OutlineInputBorder()),
              items: details.animations
                  .map((animation) => DropdownMenuItem<String>(value: animation, child: Text(animation)))
                  .toList(),
              onChanged: _changeAnimation,
            ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: <Widget>[
              FilledButton.icon(
                onPressed: () {
                  setState(() {
                    _isPlaying = !_isPlaying;
                    _controller?.active = _isPlaying;
                  });
                },
                icon: Icon(_isPlaying ? Icons.pause : Icons.play_arrow),
                label: Text(_isPlaying ? 'Pause' : 'Play'),
              ),
              OutlinedButton.icon(
                onPressed: _loadRiveFile,
                icon: const Icon(Icons.refresh),
                label: const Text('Reload'),
              ),
            ],
          ),
        ],
      ],
    );
  }

  Widget _buildInputs() {
    if (_previewMode != _PreviewMode.stateMachine) {
      return const _InfoCard(title: 'Inputs', child: Text('Animation rejimida state machine inputlari ko‘rinmaydi.'));
    }

    if (_inputs.isEmpty) {
      return const _InfoCard(title: 'Inputs', child: Text('Tanlangan state machine uchun input topilmadi.'));
    }

    return _InfoCard(
      title: 'Inputs',
      child: Column(children: _inputs.map(_buildInputControl).toList()),
    );
  }

  Widget _buildInputControl(_InputBinding binding) {
    switch (binding.kind) {
      case _InputKind.number:
        return Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xFFD9E0EA)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(binding.name, style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 8),
                Text('Qiymat: ${binding.numberValue.toStringAsFixed(2)}'),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: <Widget>[
                    OutlinedButton(
                      onPressed: () {
                        setState(() {
                          binding.numberValue -= 1;
                        });
                      },
                      child: const Text('-1'),
                    ),
                    OutlinedButton(
                      onPressed: () {
                        setState(() {
                          binding.numberValue = 0;
                        });
                      },
                      child: const Text('0'),
                    ),
                    OutlinedButton(
                      onPressed: () {
                        setState(() {
                          binding.numberValue += 1;
                        });
                      },
                      child: const Text('+1'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      case _InputKind.boolean:
        return SwitchListTile(
          value: binding.boolValue,
          title: Text(binding.name),
          contentPadding: EdgeInsets.zero,
          onChanged: (value) {
            setState(() {
              binding.boolValue = value;
            });
          },
        );
      case _InputKind.trigger:
        return Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: () {
                binding.fire();
                setState(() {});
              },
              child: Text('${binding.name} trigger'),
            ),
          ),
        );
    }
  }

  Widget _buildMeta() {
    final details = _currentArtboardDetails;

    return _InfoCard(
      title: 'Metadata',
      child: details == null
          ? const Text('Metadata mavjud emas.')
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                const Text('Asset: $_assetPath'),
                const SizedBox(height: 8),
                Text('Artboard: ${details.name}'),
                const SizedBox(height: 8),
                Text('State machines: ${details.stateMachines.length}'),
                const SizedBox(height: 8),
                Text('Animations: ${details.animations.length}'),
              ],
            ),
    );
  }

  Widget _buildEvents() => _InfoCard(
    title: 'Events',
    child: _events.isEmpty
        ? const Text('Hozircha event yo‘q.')
        : Column(
            children: _events
                .map(
                  (event) => ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    title: Text(event.name),
                    subtitle: Text(event.details),
                  ),
                )
                .toList(),
          ),
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Rive Page')),
    body: SafeArea(
      child: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Text(_error!, textAlign: TextAlign.center),
                    const SizedBox(height: 16),
                    FilledButton(onPressed: _loadRiveFile, child: const Text('Qayta urinish')),
                  ],
                ),
              ),
            )
          : ListView(
              padding: const EdgeInsets.all(16),
              children: <Widget>[
                _buildPreviewCard(),
                const SizedBox(height: 20),
                _buildToolbar(),
                const SizedBox(height: 20),
                _buildInputs(),
                const SizedBox(height: 16),
                _buildMeta(),
                const SizedBox(height: 16),
                _buildEvents(),
              ],
            ),
    ),
  );
}

enum _PreviewMode { stateMachine, animation }

enum _InputKind { number, boolean, trigger }

class _ArtboardDetails {
  const _ArtboardDetails({
    required this.name,
    required this.stateMachines,
    required this.animations,
    required this.defaultStateMachine,
  });

  final String name;
  final List<String> stateMachines;
  final List<String> animations;
  final String? defaultStateMachine;

  bool get hasStateMachines => stateMachines.isNotEmpty;

  bool get hasAnimations => animations.isNotEmpty;
}

class _RiveEventLog {
  const _RiveEventLog({required this.name, required this.details});

  final String name;
  final String details;
}

class _InputBinding {
  _InputBinding.number(this._input) : kind = _InputKind.number, name = _input.name;

  _InputBinding.boolean(this._input) : kind = _InputKind.boolean, name = _input.name;

  _InputBinding.trigger(this._input) : kind = _InputKind.trigger, name = _input.name;

  final rive.Input _input;
  final _InputKind kind;
  final String name;

  double get numberValue => (_input as rive.NumberInput).value;

  set numberValue(double value) {
    (_input as rive.NumberInput).value = value;
  }

  bool get boolValue => (_input as rive.BooleanInput).value;

  set boolValue(bool value) {
    (_input as rive.BooleanInput).value = value;
  }

  void fire() {
    (_input as rive.TriggerInput).fire();
  }

  void dispose() {
    _input.dispose();
  }
}

class _InfoCard extends StatelessWidget {
  const _InfoCard({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: const Color(0xFFD9E0EA)),
    ),
    padding: const EdgeInsets.all(16),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(title, style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 12),
        child,
      ],
    ),
  );
}
