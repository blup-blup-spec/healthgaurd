import 'dart:convert';
import 'package:http/http.dart' as http;
import '../models/health_data.dart';

class AiChatService {
  static const String _apiKey = 'YOUR_GROQ_API_KEY_HERE';
  static const String _model = 'llama-3.3-70b-versatile';
  static const String _baseUrl = 'https://api.groq.com/openai/v1/chat/completions';

  final List<Map<String, String>> _history = [];

  /// Build system prompt with live health data
  String _buildSystemPrompt(HealthData data) {
    return '''
You are HealthGuard AI — a friendly, professional health assistant integrated into a wearable health monitoring app (Smart Arm Band).

CURRENT LIVE SENSOR DATA FROM THE USER'S WEARABLE:
- Heart Rate: ${data.bpm} BPM
- Blood Oxygen (SpO2): ${data.spo2}%
- Body Temperature: ${data.temp.toStringAsFixed(1)}°C
- Posture: ${data.posture}
- Finger on Sensor: ${data.fingerPresent ? "Yes" : "No"}
- Fall Detected: ${data.fallDetected ? "Yes" : "No"}
- Hypertension Assessment: ${data.hyperStatus}
- Sleep Apnea Assessment: ${data.apneaStatus}
- Stress/Anxiety Assessment: ${data.stressStatus}
- Fall Risk Assessment: ${data.fallRiskStatus}

INSTRUCTIONS:
- Use the live sensor data above to give personalized health advice.
- If sensor values are 0 or missing, mention the sensor may not be active.
- Give clear, actionable health tips.
- Always recommend consulting a doctor for serious concerns.
- Be warm, supportive, and concise.
- Use emojis sparingly to keep it friendly.
- Keep responses under 150 words.
''';
  }

  /// Send a message with health context
  Future<String> sendMessage(String userMessage, HealthData currentData) async {
    _history.add({'role': 'user', 'content': userMessage});

    // Build messages array with system prompt + history
    final messages = <Map<String, String>>[
      {'role': 'system', 'content': _buildSystemPrompt(currentData)},
      ..._history,
    ];

    final body = {
      'model': _model,
      'messages': messages,
      'max_tokens': 300,
      'temperature': 0.7,
    };

    try {
      final response = await http.post(
        Uri.parse(_baseUrl),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $_apiKey',
        },
        body: jsonEncode(body),
      ).timeout(const Duration(seconds: 15));

      if (response.statusCode == 200) {
        final json = jsonDecode(response.body);
        final reply = json['choices'][0]['message']['content'] as String;

        _history.add({'role': 'assistant', 'content': reply});

        // Keep history manageable
        if (_history.length > 20) {
          _history.removeRange(0, _history.length - 20);
        }

        return reply.trim();
      } else if (response.statusCode == 429) {
        return '⏳ Too many requests — please wait a few seconds and try again.';
      } else {
        return 'Sorry, I couldn\'t process that. (Error ${response.statusCode})';
      }
    } catch (e) {
      return 'Connection issue — please check your internet and try again.';
    }
  }

  void clearHistory() {
    _history.clear();
  }
}
