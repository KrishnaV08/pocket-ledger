import 'package:flutter/material.dart';
import 'package:flutter_edge_ai/flutter_edge_ai.dart';
import 'package:flutter_edge_ai_litertlm/flutter_edge_ai_litertlm.dart';

const _hfToken = String.fromEnvironment('HUGGINGFACE_TOKEN');

const _modelUrl =
    'https://huggingface.co/litert-community/Gemma3-1B-IT/resolve/'
    'd448835d84411a08f577e25f3afebe528402d73b/'
    'Gemma3-1B-IT_multi-prefill-seq_q4_ekv4096.litertlm';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await FlutterEdgeAi.initialize(
    inferenceEngines: const [LiteRtLmEngine()],
    huggingFaceToken: _hfToken.isEmpty ? null : _hfToken,
  );
  runApp(const MaterialApp(home: TestScreen()));
}

class TestScreen extends StatefulWidget {
  const TestScreen({super.key});
  @override
  State<TestScreen> createState() => _TestScreenState();
}

class _TestScreenState extends State<TestScreen> {
  double _progress = 0;
  bool _busy = false;
  String _status = 'Model not installed';
  String _output = '';
  InferenceModel? _model;

  Future<void> _install() async {
    setState(() { _busy = true; _status = 'Downloading...'; });
    debugPrint('HF token loaded: ${_hfToken.isNotEmpty}, starts with hf_: ${_hfToken.startsWith("hf_")}');
    try {
      await FlutterEdgeAi.installModel(
        modelType: ModelType.gemmaIt,
        fileType: ModelFileType.litertlm,
      )
          .fromNetwork(_modelUrl)
          .withProgress((p) => setState(() => _progress = p.toDouble()))
          .install();
      setState(() => _status = 'Model installed');
    } catch (e) {
      SnackBar(content: Text('Install failed: $e'));
      setState(() => _status = 'Install failed: $e');
    } finally {
      setState(() => _busy = false);
    }
  }

  Future<void> _generate() async {
    setState(() { _busy = true; _output = ''; _status = 'Loading model...'; });
    try {
      final sw = Stopwatch()..start();
      _model ??= await FlutterEdgeAi.getActiveModel(
        maxTokens: 1024,
        preferredBackend: PreferredBackend.gpu,
      );
      final loadMs = sw.elapsedMilliseconds;

      final chat = await _model!.openChat();
      await chat.addQueryChunk(Message.text(
        text: 'Reply with one short sentence: what is Flutter?',
        isUser: true, // without this you get an empty answer
      ));

      sw..reset()..start();
      int? firstTokenMs;
      var chunks = 0;
      await for (final r in chat.generateChatResponseAsync()) {
        if (r is TextResponse) {
          firstTokenMs ??= sw.elapsedMilliseconds;
          chunks++;
          setState(() => _output += r.token);
        }
      }
      final totalMs = sw.elapsedMilliseconds;
      await chat.close();

      setState(() => _status =
          'Load ${loadMs}ms | first token ${firstTokenMs}ms | '
          '$chunks chunks in ${totalMs}ms');
    } catch (e) {
      setState(() => _status = 'Generate failed: $e');
    } finally {
      setState(() => _busy = false);
    }
  }

  @override
  void dispose() {
    _model?.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      
      appBar: AppBar(title: const Text('PocketLedger: AI test')),
      
      body: Padding(
        
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(_status),
            const SizedBox(height: 8),
            LinearProgressIndicator(value: _progress / 100),
            const SizedBox(height: 16),
            Row(children: [
              ElevatedButton(
                  onPressed: _busy ? null : _install,
                  child: const Text('1. Download model')),
              const SizedBox(width: 12),
              ElevatedButton(
                  onPressed: _busy ? null : _generate,
                  child: const Text('2. Generate')),
            ]),
            const SizedBox(height: 24),
            Text(_output, style: const TextStyle(fontSize: 18)),
          ],
        ),
      ),
    );
  }
}