import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:file_picker/file_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:ffmpeg_kit_flutter_new_audio/ffmpeg_kit.dart';
import 'package:audioplayers/audioplayers.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const MaterialApp(
    debugShowCheckedModeBanner: false,
    home: AutoMusicStudioScreen(),
  ));
}

class AutoMusicStudioScreen extends StatefulWidget {
  const AutoMusicStudioScreen({super.key});

  @override
  State<AutoMusicStudioScreen> createState() => _AutoMusicStudioScreenState();
}

class _AutoMusicStudioScreenState extends State<AutoMusicStudioScreen> {
  final String hfToken = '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';

  final String emotionModelUrl =
      'https://huggingface.co';
  final String musicGenModelUrl =
      'https://huggingface.co';

  File? _vocalFile;
  String? _finalTrackPath;
  bool _isProcessing = false;
  String _currentStep = 'جاهز لاستقبال الفوكال';
  final AudioPlayer _audioPlayer = AudioPlayer();

  Future<void> _pickVocalFile() async {
    FilePickerResult? result = await FilePicker.pickFiles(
      type: FileType.audio,
    );

    if (result != null && result.files.single.path != null) {
      setState(() {
        _vocalFile = File(result.files.single.path!);
        _currentStep = 'تم تحميل الفوكال بنجاح';
      });
    }
  }

  Future<void> _generateFullTrack() async {
    if (_vocalFile == null) return;

    setState(() {
      _isProcessing = true;
      _currentStep = 'جاري تحليل نبرة الصوت والإحساس والإيقاع تلقائياً...';
    });

    try {
      final vocalBytes = await _vocalFile!.readAsBytes();
      final tempDir = await getTemporaryDirectory();

      final emotionResponse = await http.post(
        Uri.parse(emotionModelUrl),
        headers: {
          'Authorization': 'Bearer $hfToken',
          'Content-Type': 'audio/wav',
        },
        body: vocalBytes,
      );

      String detectedVibe = 'musical accompaniment matching vocal melody';
      if (emotionResponse.statusCode == 200) {
        final List<dynamic> emotions = jsonDecode(emotionResponse.body);
        if (emotions.isNotEmpty) {
          detectedVibe = emotions[0]['label'].toString();
        }
      }

      setState(() {
        _currentStep = 'جاري بناء البيت المتطابق مع صوتك ووقفاتك...';
      });

      final String base64Vocal = base64Encode(vocalBytes);
      final musicResponse = await http.post(
        Uri.parse(musicGenModelUrl),
        headers: {
          'Authorization': 'Bearer $hfToken',
          'Content-Type': 'application/json',
        },
        body: jsonEncode({
          'inputs': {
            'audio': base64Vocal,
            'text': detectedVibe,
          }
        }),
      );

      final String generatedBeatPath = '${tempDir.path}/generated_beat.wav';
      final File beatFile = File(generatedBeatPath);
      await beatFile.writeAsBytes(musicResponse.bodyBytes);

      setState(() {
        _currentStep = 'جاري تنفيذ الهندسة الصوتية والميكس والماستر النهائي...';
      });

      final String outputMasterPath = '${tempDir.path}/final_master_track.mp3';
      final String ffmpegCommand =
          '-i "${_vocalFile!.path}" -i "$generatedBeatPath" '
          '-filter_complex "'
          '[0:a]highpass=f=80,acompressor=threshold=-18dB:ratio=3:attack=5:release=50,aecho=0.8:0.88:40:0.25,volume=1.3[vocal];'
          '[1:a]volume=0.85[beat];'
          '[vocal][beat]amix=inputs=2:duration=first:dropout_transition=2,loudnorm=I=-14:TP=-1.0:LRA=11[out]" '
          '-map "[out]" -b:a 320k -y "$outputMasterPath"';

      await FFmpegKit.execute(ffmpegCommand);

      setState(() {
        _finalTrackPath = outputMasterPath;
        _isProcessing = false;
        _currentStep = 'التراك جاهز للنشر بجودة الماستر النهائية';
      });
    } catch (e) {
      setState(() {
        _isProcessing = false;
        _currentStep = 'حدث خطأ أثناء المعالجة: $e';
      });
    }
  }

  @override
  void dispose() {
    _audioPlayer.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0D0D12),
      appBar: AppBar(
        title: const Text('استوديو الذكاء الاصطناعي الصوتي'),
        backgroundColor: const Color(0xFF16161E),
        centerTitle: true,
      ),
      body: Padding(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: const Color(0xFF1E1E28),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: Colors.deepPurpleAccent.withValues(alpha: 0.5),
                ),
              ),
              child: Column(
                children: [
                  Icon(
                    _isProcessing ? Icons.graphic_eq : Icons.mic,
                    size: 48,
                    color: Colors.deepPurpleAccent,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    _currentStep,
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.white, fontSize: 16),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 30),
            ElevatedButton.icon(
              onPressed: _isProcessing ? null : _pickVocalFile,
              icon: const Icon(Icons.upload_file),
              label: const Text('رفع ملف الفوكال (صوتك فقط)'),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF2A2A38),
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 16),
              ),
            ),
            const SizedBox(height: 16),
            ElevatedButton.icon(
              onPressed: (_vocalFile == null || _isProcessing)
                  ? null
                  : _generateFullTrack,
              icon: const Icon(Icons.auto_awesome),
              label: const Text('اصنع التراك بالكامل (تحليل + بيت + ماستر)'),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.deepPurpleAccent,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 18),
              ),
            ),
            const SizedBox(height: 24),
            if (_finalTrackPath != null)
              ElevatedButton.icon(
                onPressed: () async {
                  await _audioPlayer.play(DeviceFileSource(_finalTrackPath!));
                },
                icon: const Icon(Icons.play_arrow),
                label: const Text('تشغيل التراك النهائي الجاهز للنشر'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.green,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                ),
              ),
            const Spacer(),
            const Text(
              'ممنوع منعا باتا يستخدم حاجه غلط يا اما هشتكي',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Colors.redAccent,
                fontWeight: FontWeight.bold,
                fontSize: 14,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

