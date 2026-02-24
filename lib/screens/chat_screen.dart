import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../services/esp32_service.dart';
import '../services/gemini_service.dart';
import '../theme/app_theme.dart';

class ChatScreen extends StatefulWidget {
  const ChatScreen({super.key});
  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final _msgCtrl = TextEditingController();
  final _scrollCtrl = ScrollController();
  final _ai = AiChatService();
  bool _isTyping = false;

  final List<_ChatMsg> _messages = [
    _ChatMsg(
      text: 'Hi there! 👋 I\'m HealthGuard, your personal AI health assistant. I\'m connected to your Smart Arm Band and can see your live sensor data in real-time. How can I help you today?',
      isUser: false,
      time: '—',
    ),
  ];

  void _sendMessage() async {
    final text = _msgCtrl.text.trim();
    if (text.isEmpty || _isTyping) return;

    setState(() {
      _messages.add(_ChatMsg(text: text, isUser: true, time: _nowTime()));
      _isTyping = true;
    });
    _msgCtrl.clear();
    _scrollToBottom();

    // Get current health data for context
    final esp = Provider.of<Esp32Service>(context, listen: false);

    // Call AI with live sensor data
    final reply = await _ai.sendMessage(text, esp.data);

    if (mounted) {
      setState(() {
        _messages.add(_ChatMsg(text: reply, isUser: false, time: _nowTime()));
        _isTyping = false;
      });
      _scrollToBottom();
    }
  }

  void _scrollToBottom() {
    Future.delayed(const Duration(milliseconds: 100), () {
      if (_scrollCtrl.hasClients) {
        _scrollCtrl.animateTo(_scrollCtrl.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300), curve: Curves.easeOut);
      }
    });
  }

  String _nowTime() {
    final now = TimeOfDay.now();
    final h = now.hourOfPeriod == 0 ? 12 : now.hourOfPeriod;
    final m = now.minute.toString().padLeft(2, '0');
    final ap = now.period == DayPeriod.am ? 'AM' : 'PM';
    return '$h:$m $ap';
  }

  void _quickAction(String action) {
    _msgCtrl.text = action;
    _sendMessage();
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<Esp32Service>(
      builder: (context, esp, _) {
        return SafeArea(
          child: Column(
            children: [
              // ── Header ──
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                decoration: const BoxDecoration(
                  color: AppTheme.cardBg,
                  border: Border(bottom: BorderSide(color: AppTheme.cardBorder)),
                ),
                child: Row(children: [
                  Container(
                    width: 40, height: 40,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [AppTheme.primary, AppTheme.primary.withValues(alpha: 0.6)],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.health_and_safety, color: Colors.black, size: 22),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      const Text('HealthGuard AI', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                      Row(children: [
                        Container(width: 7, height: 7,
                          decoration: BoxDecoration(
                            color: esp.connected ? AppTheme.primary : AppTheme.danger,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 5),
                        Text(
                          esp.connected
                            ? 'Live sensor data • ${esp.modeLabel}'
                            : 'Sensor offline',
                          style: TextStyle(
                            color: esp.connected ? AppTheme.primary : AppTheme.danger,
                            fontSize: 12,
                          ),
                        ),
                      ]),
                    ]),
                  ),
                  // Clear chat button
                  IconButton(
                    onPressed: () {
                      setState(() {
                        _messages.clear();
                        _messages.add(_ChatMsg(
                          text: 'Chat cleared! I\'m still connected to your Smart Arm Band. What would you like to know about your health?',
                          isUser: false, time: _nowTime(),
                        ));
                        _ai.clearHistory();
                      });
                    },
                    icon: const Icon(Icons.refresh, color: AppTheme.mutedGrey, size: 20),
                    tooltip: 'Clear chat',
                  ),
                ]),
              ),

              // ── Sensor Status Banner (only if connected) ──
              if (esp.connected)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                  color: AppTheme.primary.withValues(alpha: 0.08),
                  child: Row(
                    children: [
                      const Icon(Icons.sensors, color: AppTheme.primary, size: 14),
                      const SizedBox(width: 8),
                      Text(
                        '❤️ ${esp.data.bpm} BPM  •  💧 ${esp.data.spo2}%  •  🌡️ ${esp.data.temp.toStringAsFixed(1)}°C',
                        style: const TextStyle(color: AppTheme.primary, fontSize: 11, fontWeight: FontWeight.w600),
                      ),
                    ],
                  ),
                ),

              // ── Messages ──
              Expanded(
                child: ListView.builder(
                  controller: _scrollCtrl,
                  padding: const EdgeInsets.all(16),
                  itemCount: _messages.length + (_isTyping ? 1 : 0),
                  itemBuilder: (_, i) {
                    if (i == _messages.length && _isTyping) {
                      return _buildTypingIndicator();
                    }
                    return _buildBubble(_messages[i]);
                  },
                ),
              ),

              // ── Quick Actions ──
              SizedBox(
                height: 40,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  children: [
                    _quickChip('📊 Health Summary'),
                    _quickChip('❤️ Heart Rate Check'),
                    _quickChip('😰 Am I Stressed?'),
                    _quickChip('💧 Check SpO2'),
                    _quickChip('🌡️ Temperature'),
                    _quickChip('💡 Health Tips'),
                  ],
                ),
              ),
              const SizedBox(height: 8),

              // ── Input ──
              Container(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
                decoration: const BoxDecoration(
                  color: AppTheme.cardBg,
                  border: Border(top: BorderSide(color: AppTheme.cardBorder)),
                ),
                child: Row(children: [
                  Expanded(
                    child: TextField(
                      controller: _msgCtrl,
                      style: const TextStyle(color: Colors.white, fontSize: 14),
                      decoration: InputDecoration(
                        hintText: 'Ask HealthGuard anything...',
                        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(24),
                          borderSide: const BorderSide(color: AppTheme.cardBorder),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(24),
                          borderSide: const BorderSide(color: AppTheme.cardBorder),
                        ),
                      ),
                      onSubmitted: (_) => _sendMessage(),
                    ),
                  ),
                  const SizedBox(width: 8),
                  GestureDetector(
                    onTap: _isTyping ? null : _sendMessage,
                    child: Container(
                      width: 44, height: 44,
                      decoration: BoxDecoration(
                        color: _isTyping ? AppTheme.inputBg : AppTheme.primary,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(Icons.send, color: _isTyping ? AppTheme.mutedGrey : Colors.black, size: 20),
                    ),
                  ),
                ]),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildTypingIndicator() {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Row(
        children: [
          Container(
            width: 30, height: 30,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [AppTheme.primary, AppTheme.primary.withValues(alpha: 0.6)],
              ),
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.health_and_safety, color: Colors.black, size: 16),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: const Color(0xFF1A1A1A),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _dot(0), const SizedBox(width: 4),
                _dot(200), const SizedBox(width: 4),
                _dot(400),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _dot(int delayMs) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: 600 + delayMs),
      builder: (_, value, child) => Opacity(opacity: 0.4 + 0.6 * value, child: child),
      child: Container(
        width: 8, height: 8,
        decoration: const BoxDecoration(color: AppTheme.mutedGrey, shape: BoxShape.circle),
      ),
    );
  }

  Widget _buildBubble(_ChatMsg msg) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Row(
        mainAxisAlignment: msg.isUser ? MainAxisAlignment.end : MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          if (!msg.isUser) ...[
            Container(
              width: 30, height: 30,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [AppTheme.primary, AppTheme.primary.withValues(alpha: 0.6)],
                ),
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.health_and_safety, color: Colors.black, size: 16),
            ),
            const SizedBox(width: 8),
          ],
          Flexible(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: msg.isUser ? AppTheme.primary : const Color(0xFF1A1A1A),
                borderRadius: BorderRadius.only(
                  topLeft: const Radius.circular(16),
                  topRight: const Radius.circular(16),
                  bottomLeft: Radius.circular(msg.isUser ? 16 : 4),
                  bottomRight: Radius.circular(msg.isUser ? 4 : 16),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(msg.text,
                    style: TextStyle(
                      color: msg.isUser ? Colors.black : Colors.white,
                      fontSize: 14, height: 1.4)),
                  const SizedBox(height: 4),
                  Text(msg.time,
                    style: TextStyle(
                      color: msg.isUser ? Colors.black54 : const Color(0xFF6B7280),
                      fontSize: 10)),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _quickChip(String label) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ActionChip(
        label: Text(label, style: const TextStyle(color: Colors.white, fontSize: 12)),
        backgroundColor: AppTheme.cardBg,
        side: const BorderSide(color: AppTheme.cardBorder),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        onPressed: () => _quickAction(label),
      ),
    );
  }
}

class _ChatMsg {
  final String text;
  final bool isUser;
  final String time;
  _ChatMsg({required this.text, required this.isUser, required this.time});
}
