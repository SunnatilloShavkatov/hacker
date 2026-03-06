import 'package:card_scanner/card_scanner.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class CardScannerPage extends StatefulWidget {
  const CardScannerPage({super.key});

  @override
  State<CardScannerPage> createState() => _CardScannerPageState();
}

class _CardScannerPageState extends State<CardScannerPage> {
  static const CardScanOptions _scanOptions = CardScanOptions(
    validCardsToScanBeforeFinishingScan: 8,
    cardScannerTimeOut: 12,
  );

  final TextEditingController _cardNumberController = TextEditingController();
  final TextEditingController _expiryController = TextEditingController();

  bool _isScanning = false;
  CardDetails? _cardDetails;
  String _statusText = 'Tap the button to open the native card scanner.';
  String? _errorText;

  @override
  void dispose() {
    _cardNumberController.dispose();
    _expiryController.dispose();
    super.dispose();
  }

  Future<void> _scanCard() async {
    if (_isScanning) {
      return;
    }

    setState(() {
      _isScanning = true;
      _errorText = null;
      _statusText = 'Opening native scanner...';
    });

    try {
      final cardDetails = await CardScanner.scanCard(scanOptions: _scanOptions);
      if (!mounted) {
        return;
      }

      if (cardDetails == null) {
        setState(() {
          _isScanning = false;
          _statusText = 'Scan canceled.';
        });
        return;
      }

      _cardNumberController.text = _formatCardNumber(cardDetails.cardNumber);
      _expiryController.text = cardDetails.expiryDate;

      setState(() {
        _cardDetails = cardDetails;
        _isScanning = false;
        _statusText = 'Scan complete. Review the extracted fields.';
      });
    } on PlatformException catch (error) {
      if (!mounted) {
        return;
      }

      setState(() {
        _isScanning = false;
        _errorText = error.message ?? error.code;
        _statusText = 'Scanner could not be opened.';
      });
    } catch (error) {
      if (!mounted) {
        return;
      }

      setState(() {
        _isScanning = false;
        _errorText = error.toString();
        _statusText = 'Unexpected scanner error.';
      });
    }
  }

  String _formatCardNumber(String value) {
    final digitsOnly = value.replaceAll(RegExp(r'\s+'), '');
    final buffer = StringBuffer();

    for (var index = 0; index < digitsOnly.length; index += 1) {
      if (index > 0 && index % 4 == 0) {
        buffer.write(' ');
      }
      buffer.write(digitsOnly[index]);
    }

    return buffer.toString();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Card Scanner')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: <Widget>[
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(color: const Color(0xFF101417), borderRadius: BorderRadius.circular(24)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  'Native card_scanner flow',
                  style: theme.textTheme.headlineSmall?.copyWith(color: Colors.white, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 12),
                Text(_statusText, style: theme.textTheme.bodyMedium?.copyWith(color: Colors.white70)),
                const SizedBox(height: 20),
                FilledButton.icon(
                  onPressed: _isScanning ? null : _scanCard,
                  icon: _isScanning
                      ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                      : const Icon(Icons.document_scanner_outlined),
                  label: Text(_isScanning ? 'Opening scanner...' : 'Start scan'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _cardNumberController,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(
              labelText: 'Card number',
              hintText: '8600 1234 5678 9012',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _expiryController,
            keyboardType: TextInputType.datetime,
            decoration: const InputDecoration(
              labelText: 'Expiry date',
              hintText: 'MM/YY',
              border: OutlineInputBorder(),
            ),
          ),
          if (_cardDetails != null) ...<Widget>[
            const SizedBox(height: 12),
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Card issuer'),
              subtitle: Text(_cardDetails!.cardIssuer.isEmpty ? '-' : _cardDetails!.cardIssuer),
            ),
          ],
          if (_errorText case final errorText?) ...<Widget>[
            const SizedBox(height: 12),
            Text(errorText, style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.error)),
          ],
        ],
      ),
    );
  }
}
