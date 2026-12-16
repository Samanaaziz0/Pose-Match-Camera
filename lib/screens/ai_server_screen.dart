import 'package:flutter/material.dart';

import '../services/ai_photo_service.dart';
import '../shared/widgets.dart';

class AiServerScreen extends StatefulWidget {
  const AiServerScreen({super.key});

  @override
  State<AiServerScreen> createState() => _AiServerScreenState();
}

class _AiServerScreenState extends State<AiServerScreen> {
  final _url = TextEditingController();
  final _token = TextEditingController();
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    AiPhotoService.load().then((_) {
      if (!mounted) return;
      _url.text = AiPhotoService.serverUrl;
      _token.text = AiPhotoService.serverToken;
    });
  }

  @override
  void dispose() {
    _url.dispose();
    _token.dispose();
    super.dispose();
  }

  Future<void> _test() async {
    setState(() => _busy = true);
    await AiPhotoService.saveServer(_url.text, _token.text);
    final problem = await AiPhotoService.ping();
    if (!mounted) return;
    setState(() => _busy = false);
    showMessage(context, problem ?? 'Saved. The AI server is ready.');
  }

  Future<void> _clear() async {
    await AiPhotoService.saveServer('', '');
    _url.clear();
    _token.clear();
    if (mounted) showMessage(context, 'AI server removed.');
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('AI server')),
      body: ListView(padding: const EdgeInsets.all(20), children: [
        Text(
          'Run Step 6 in the Colab notebook, then paste the SERVER URL and the TOKEN '
              'it prints. The link changes each time you restart Colab, so paste the new '
              'one then. Keep the Colab tab open while you take photos.',
          style: theme.textTheme.bodyMedium,
        ),
        const SizedBox(height: 16),
        TextField(
          controller: _url,
          keyboardType: TextInputType.url,
          autocorrect: false,
          enableSuggestions: false,
          decoration: const InputDecoration(
            labelText: 'Server link',
            hintText: 'https://something.trycloudflare.com',
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _token,
          autocorrect: false,
          enableSuggestions: false,
          decoration: const InputDecoration(labelText: 'Token'),
        ),
        const SizedBox(height: 20),
        FilledButton(
          onPressed: _busy ? null : _test,
          child: Text(_busy ? 'Checking…' : 'Save and test'),
        ),
        const SizedBox(height: 8),
        TextButton(onPressed: _busy ? null : _clear, child: const Text('Remove server')),
        const SizedBox(height: 8),
        Text(
          'The test checks that the server is reachable. The token is checked when '
              'the first photo is sent.',
          style: theme.textTheme.bodySmall,
        ),
      ]),
    );
  }
}