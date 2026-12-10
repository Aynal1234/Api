import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:gal/gal.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';

void main() {
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData(useMaterial3: true, colorSchemeSeed: Colors.deepPurple),
      home: const PhotoEnhancerScreen(),
    );
  }
}

class PhotoEnhancerScreen extends StatefulWidget {
  const PhotoEnhancerScreen({super.key});

  @override
  State<PhotoEnhancerScreen> createState() => _PhotoEnhancerScreenState();
}

class _PhotoEnhancerScreenState extends State<PhotoEnhancerScreen> {
  // GitHub Secrets থেকে অথবা সরাসরি এখানে আপনার Replicate API Token দিন
  static const String _apiToken = String.fromEnvironment(
    'REPLICATE_API_TOKEN',
    defaultValue: 'YOUR_REPLICATE_API_TOKEN',
  );

  File? _selectedImage;
  String? _enhancedImageUrl;
  double _scaleFactor = 2.0;
  bool _isLoading = false;

  final ImagePicker _picker = ImagePicker();

  Future<void> _pickImage() async {
    final XFile? picked = await _picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 85,
    );
    if (picked != null) {
      setState(() {
        _selectedImage = File(picked.path);
        _enhancedImageUrl = null;
      });
    }
  }

  Future<void> _enhancePhoto() async {
    if (_selectedImage == null) return;
    if (_apiToken.isEmpty || _apiToken == 'YOUR_REPLICATE_API_TOKEN') {
      _showMessage('প্রথমে আপনার Replicate API Token সেট করুন।');
      return;
    }

    setState(() => _isLoading = true);

    try {
      final bytes = await _selectedImage!.readAsBytes();
      final base64Image = base64Encode(bytes);
      final dataUri = 'data:image/jpeg;base64,$base64Image';

      final createRes = await http.post(
        Uri.parse(
          'https://api.replicate.com/v1/models/nightmareai/real-esrgan/predictions',
        ),
        headers: {
          'Authorization': 'Bearer $_apiToken',
          'Content-Type': 'application/json',
        },
        body: jsonEncode({
          'input': {
            'image': dataUri,
            'scale': _scaleFactor.round(),
            'face_enhance': true,
          },
        }),
      );

      if (createRes.statusCode != 201 && createRes.statusCode != 200) {
        throw Exception('API Error: ${createRes.body}');
      }

      var prediction = jsonDecode(createRes.body);
      final String pollUrl = prediction['urls']['get'];

      while (prediction['status'] == 'starting' ||
          prediction['status'] == 'processing') {
        await Future.delayed(const Duration(seconds: 2));
        final pollRes = await http.get(
          Uri.parse(pollUrl),
          headers: {'Authorization': 'Bearer $_apiToken'},
        );
        prediction = jsonDecode(pollRes.body);
      }

      if (prediction['status'] == 'succeeded') {
        setState(() {
          _enhancedImageUrl = prediction['output'] as String;
        });
      } else {
        throw Exception('Enhance ব্যর্থ হয়েছে: ${prediction['error']}');
      }
    } catch (e) {
      _showMessage('সমস্যা হয়েছে: $e');
    } finally {
      setState(() => _isLoading = false);
    }
  }

  Future<void> _saveToGallery() async {
    if (_enhancedImageUrl == null) return;
    try {
      final imageBytes = await http.readBytes(Uri.parse(_enhancedImageUrl!));
      await Gal.putImageBytes(imageBytes, name: 'enhanced_photo');
      _showMessage('ছবি গ্যালারিতে সেভ হয়েছে!');
    } catch (e) {
      _showMessage('সেভ করা যায়নি: $e');
    }
  }

  void _showMessage(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('AI Photo Enhancer')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Expanded(
              child: Container(
                width: double.infinity,
                decoration: BoxDecoration(
                  color: Colors.grey.shade200,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: _isLoading
                    ? const Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            CircularProgressIndicator(),
                            SizedBox(height: 12),
                            Text('ছবি এনহ্যান্স হচ্ছে...'),
                          ],
                        ),
                      )
                    : _enhancedImageUrl != null
                        ? ClipRRect(
                            borderRadius: BorderRadius.circular(12),
                            child: Image.network(
                              _enhancedImageUrl!,
                              fit: BoxFit.contain,
                            ),
                          )
                        : _selectedImage != null
                            ? ClipRRect(
                                borderRadius: BorderRadius.circular(12),
                                child: Image.file(
                                  _selectedImage!,
                                  fit: BoxFit.contain,
                                ),
                              )
                            : const Center(
                                child: Text('গ্যালারি থেকে একটি ছবি সিলেক্ট করুন'),
                              ),
              ),
            ),
            const SizedBox(height: 16),
            Text('Upscale: ${_scaleFactor.round()}x'),
            Slider(
              value: _scaleFactor,
              min: 2,
              max: 4,
              divisions: 2,
              label: '${_scaleFactor.round()}x',
              onChanged: _isLoading
                  ? null
                  : (value) => setState(() => _scaleFactor = value),
            ),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _isLoading ? null : _pickImage,
                    icon: const Icon(Icons.photo_library),
                    label: const Text('Pick Photo'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: (_isLoading || _selectedImage == null)
                        ? null
                        : _enhancePhoto,
                    icon: const Icon(Icons.auto_fix_high),
                    label: const Text('Enhance'),
                  ),
                ),
              ],
            ),
            if (_enhancedImageUrl != null) ...[
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: _saveToGallery,
                  icon: const Icon(Icons.download),
                  label: const Text('Save to Gallery'),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
