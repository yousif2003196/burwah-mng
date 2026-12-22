import 'dart:async';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';
import 'package:video_player/video_player.dart';

import 'package:barwah_app/core/di/injection_container.dart';
import 'package:barwah_app/core/network/api_consumer.dart';
import 'package:barwah_app/core/realtime/realtime_hub.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/features/messaging/presentation/widgets/ad_owner_chat/chat_input_bars.dart';
import 'package:barwah_app/features/messaging/presentation/widgets/ad_owner_chat/chat_message.dart';
import 'package:barwah_app/features/messaging/presentation/widgets/ad_owner_chat/chat_message_bubble.dart';
import 'package:barwah_app/features/messaging/presentation/widgets/ad_owner_chat/chat_sheets.dart';
import 'package:barwah_app/features/messaging/presentation/widgets/ad_owner_chat/chat_thread_parts.dart';
import 'package:barwah_app/features/messaging/presentation/widgets/chat_media.dart';

const _kMaxImageBytes = 8 * 1024 * 1024;
const _kMaxVideoBytes = 50 * 1024 * 1024;
const _kMaxVideoSeconds = 120;
const _kMaxVoiceSeconds = 300;

/// Chat between the products supervisor and the ad owner. It closes
/// automatically once the supervisor decides on the ad (approve / reject /
/// hide). Supports text, images, video and voice messages.
class AdOwnerChatScreen extends StatefulWidget {
  const AdOwnerChatScreen({
    super.key,
    required this.adId,
    this.adTitle = '',
    this.requestId,
    this.complaintId,
    this.openPath,
    this.withRole = 'buyer',
    this.conversationId,
    this.title,
    this.subtitle,
  });

  final int adId;
  final String adTitle;

  /// When set, the chat is the used-goods supervisor's chat about this Wasalny
  /// request with its buyer or seller ([withRole]) instead of the ad owner's.
  final int? requestId;

  /// When set, the used-goods supervisor's chat about this complaint (ticket) with its buyer or seller ([withRole]).
  final int? complaintId;

  /// Any server endpoint that opens a supervisor chat (POST, body {'with': [withRole]}) and returns {id, closed}.
  final String? openPath;
  final String withRole;

  /// A conversation that already exists (from the chats list): it is opened as it is, nothing is created.
  final int? conversationId;

  /// The other side's name, when the chat is opened from the chats list.
  final String? title;

  /// What the chat is about (shown under the name), e.g. "Wasalny request".
  final String? subtitle;

  @override
  State<AdOwnerChatScreen> createState() => _AdOwnerChatScreenState();
}

class _AdOwnerChatScreenState extends State<AdOwnerChatScreen> {
  final _api = sl<ApiConsumer>(instanceName: 'berwah');
  final _input = TextEditingController();
  final _scroll = ScrollController();
  final _picker = ImagePicker();
  final _recorder = AudioRecorder();
  final List<ChatMessage> _msgs = [];
  int? _conversationId;
  bool _loading = true;
  bool _closed = false;
  bool _sending = false;
  bool _hasText = false;

  /// The last of my messages the other side has read (double tick).
  int _readUpTo = 0;
  String? _error;
  Timer? _poll;
  StreamSubscription<RealtimeChatMessage>? _sub;

  // Recording state.
  bool _recording = false;
  int _recSeconds = 0;
  Timer? _recTimer;
  StreamSubscription<Amplitude>? _ampSub;
  final List<double> _live = List<double>.filled(22, 6);

  String get _name =>
      widget.title ??
      (widget.adTitle.isEmpty ? 'صاحب الإعلان' : widget.adTitle);

  @override
  void initState() {
    super.initState();
    _input.addListener(() {
      final has = _input.text.trim().isNotEmpty;
      if (has != _hasText) setState(() => _hasText = has);
    });
    _open();
  }

  @override
  void dispose() {
    _poll?.cancel();
    _sub?.cancel();
    _recTimer?.cancel();
    _ampSub?.cancel();
    _recorder.dispose();
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _open() async {
    try {
      final requestId = widget.requestId;
      if (widget.conversationId != null) {
        _conversationId = widget.conversationId;
      } else {
        final complaintId = widget.complaintId;
        final openPath = widget.openPath;
        final r = openPath != null
            ? await _api.post<Object>(openPath, data: {'with': widget.withRole})
            : complaintId != null
            ? await _api.post<Object>(
                'api/SupervisorUsed/complaints/$complaintId/chat',
                data: {'with': widget.withRole},
              )
            : requestId != null
            ? await _api.post<Object>(
                'api/WasalnyRequest/supervisor/$requestId/chat',
                data: {'with': widget.withRole},
              )
            : await _api.post<Object>('api/Chat/open', data: {
                'kind': 4,
                'refId': widget.adId,
                'otherUserId': 0,
              });
        final body = r.data;
        final data = body is Map ? body['data'] : null;
        if (data is! Map) throw const FormatException('bad open');
        _conversationId = (data['id'] as num).toInt();
        _closed = data['closed'] == true;
      }
      await _fetch();
      _sub = RealtimeHub.instance.chats
          .where((m) => m.conversationId == _conversationId)
          .listen((_) => _fetch());
      _poll = Timer.periodic(const Duration(seconds: 10), (_) => _fetch());
      if (mounted) setState(() => _loading = false);
    } catch (e) {
      // The server message, if any (e.g. the complainant isn't registered in
      // the app).
      final body = e is DioException ? e.response?.data : null;
      final message = body is Map ? '${body['message'] ?? ''}'.trim() : '';
      if (mounted) {
        setState(() {
          _loading = false;
          _error = message.isEmpty ? 'تعذر فتح المحادثة' : message;
        });
      }
    }
  }

  Future<void> _fetch() async {
    final id = _conversationId;
    if (id == null) return;
    try {
      final after = _msgs.isEmpty ? 0 : _msgs.last.id;
      final r = await _api.get<Object>('api/Chat/$id/messages',
          queryParameters: {'afterId': after});
      final body = r.data;
      if (body is! Map) return;
      final list = body['data'];
      final fresh = <ChatMessage>[
        if (list is List)
          for (final m in list)
            if (m is Map)
              ChatMessage(
                id: (m['id'] as num).toInt(),
                text: '${m['text'] ?? ''}',
                mine: m['mine'] == true,
                at: _utc(m['createdAt'])?.toLocal() ?? DateTime.now(),
                imageUrl: _str(m['imageUrl']),
                videoUrl: _str(m['videoUrl']),
                audioUrl: _str(m['audioUrl']),
                seconds: ((m['videoSeconds'] ?? m['audioSeconds'] ?? 0) as num)
                    .toInt(),
                latitude: (m['latitude'] as num?)?.toDouble(),
                longitude: (m['longitude'] as num?)?.toDouble(),
              ),
      ];
      if (!mounted) return;
      setState(() {
        _msgs.addAll(fresh.where((m) => !_msgs.any((x) => x.id == m.id)));
        _closed = body['closed'] == true;
        _readUpTo = (body['readUpTo'] as num?)?.toInt() ?? _readUpTo;
      });
      if (fresh.isNotEmpty) _toEnd();
    } catch (_) {}
  }

  /// The server sends times in UTC without a Z.
  static DateTime? _utc(Object? raw) {
    final t = '${raw ?? ''}'.trim();
    if (t.isEmpty || t == 'null') return null;
    final zoned = t.endsWith('Z') || RegExp(r'[+-]\d\d:?\d\d$').hasMatch(t);
    return DateTime.tryParse(zoned ? t : '${t}Z');
  }

  String? _str(Object? v) {
    final s = v?.toString() ?? '';
    return s.isEmpty ? null : s;
  }

  void _toEnd() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) {
        _scroll.animateTo(_scroll.position.maxScrollExtent,
            duration: const Duration(milliseconds: 200), curve: Curves.easeOut);
      }
    });
  }

  void _toast(String m) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));
  }

  String _errMsg(Object e, String fallback) {
    if (e is DioException) {
      final d = e.response?.data;
      if (d is Map && d['message'] is String) return d['message'] as String;
    }
    return fallback;
  }

  // ───────────────────────── sending ─────────────────────────

  Future<void> _send() async {
    final text = _input.text.trim();
    final id = _conversationId;
    if (text.isEmpty || id == null || _sending || _closed) return;
    setState(() => _sending = true);
    try {
      await _api.post<Object>('api/Chat/$id/messages', data: {'text': text});
      _input.clear();
      await _fetch();
    } catch (_) {
      _toast('تعذر إرسال الرسالة');
      await _fetch();
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _upload(String path, FormData form, String fallback) async {
    final id = _conversationId;
    if (id == null) return;
    setState(() => _sending = true);
    try {
      await _api.dio.post<Object>(
        'api/Chat/$id/$path',
        data: form,
        options: Options(
          contentType: 'multipart/form-data',
          sendTimeout: const Duration(minutes: 3),
          receiveTimeout: const Duration(minutes: 3),
        ),
      );
      await _fetch();
    } catch (e) {
      _toast(_errMsg(e, fallback));
      await _fetch();
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _openAttach() async {
    if (_closed || _sending) return;
    final choice = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (_) => const ChatAttachSheet(),
    );
    switch (choice) {
      case 'camera':
        await _pickImage(ImageSource.camera);
      case 'image':
        await _pickImage(ImageSource.gallery);
      case 'video':
        await _pickVideo();
      case 'reply':
        await _openQuickReplies();
    }
  }

  Future<void> _pickImage(ImageSource src) async {
    try {
      final x = await _picker.pickImage(
          source: src, imageQuality: 82, maxWidth: 1920, maxHeight: 1920);
      if (x == null) return;
      final file = File(x.path);
      if (await file.length() > _kMaxImageBytes) {
        _toast('الصورة كبيرة جدًا (الحد ٨ ميجا)');
        return;
      }
      if (!mounted) return;
      final caption =
          await Navigator.of(context).push<String>(MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) =>
            ChatMediaPreviewScreen(file: file, isVideo: false, toName: _name),
      ));
      if (caption == null) return;
      final form = FormData.fromMap({
        'Image': await MultipartFile.fromFile(
          file.path,
          filename: x.name.isEmpty ? 'photo.jpg' : x.name,
          contentType: DioMediaType('image', _imageSubtype(x.name)),
        ),
        if (caption.isNotEmpty) 'Text': caption,
      });
      await _upload('image', form, 'تعذر إرسال الصورة');
    } catch (_) {
      _toast('تعذر فتح الصورة');
    }
  }

  String _imageSubtype(String name) {
    final n = name.toLowerCase();
    if (n.endsWith('.png')) return 'png';
    if (n.endsWith('.webp')) return 'webp';
    return 'jpeg';
  }

  Future<void> _pickVideo() async {
    try {
      final x = await _picker.pickVideo(
        source: ImageSource.gallery,
        maxDuration: const Duration(seconds: _kMaxVideoSeconds),
      );
      if (x == null) return;
      final file = File(x.path);
      if (await file.length() > _kMaxVideoBytes) {
        _toast('الفيديو كبير جدًا (الحد ٥٠ ميجا)');
        return;
      }
      var seconds = 0;
      final probe = VideoPlayerController.file(file);
      try {
        await probe.initialize();
        seconds = probe.value.duration.inSeconds;
      } catch (_) {
      } finally {
        await probe.dispose();
      }
      if (seconds > _kMaxVideoSeconds) {
        _toast('الفيديو لا يتجاوز دقيقتين');
        return;
      }
      if (!mounted) return;
      final caption =
          await Navigator.of(context).push<String>(MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => ChatMediaPreviewScreen(
            file: file, isVideo: true, toName: _name, seconds: seconds),
      ));
      if (caption == null) return;
      final name = x.name.isEmpty ? 'video.mp4' : x.name;
      final form = FormData.fromMap({
        'Video': await MultipartFile.fromFile(
          file.path,
          filename: name,
          contentType: DioMediaType('video',
              name.toLowerCase().endsWith('.mov') ? 'quicktime' : 'mp4'),
        ),
        'Seconds': seconds,
        if (caption.isNotEmpty) 'Text': caption,
      });
      await _upload('video', form, 'تعذر إرسال الفيديو');
    } catch (_) {
      _toast('تعذر فتح الفيديو');
    }
  }

  // ───────────────────────── voice ─────────────────────────

  Future<void> _startRecording() async {
    if (_closed || _sending || _recording) return;
    try {
      if (!await _recorder.hasPermission()) {
        _toast('اسمح للتطبيق باستخدام الميكروفون من الإعدادات');
        return;
      }
      final dir = await getTemporaryDirectory();
      final path =
          '${dir.path}/voice_${DateTime.now().millisecondsSinceEpoch}.m4a';
      await _recorder.start(
        const RecordConfig(encoder: AudioEncoder.aacLc, bitRate: 64000),
        path: path,
      );
      for (var i = 0; i < _live.length; i++) {
        _live[i] = 6;
      }
      setState(() {
        _recording = true;
        _recSeconds = 0;
      });
      _recTimer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (!mounted) return;
        setState(() => _recSeconds++);
        if (_recSeconds >= _kMaxVoiceSeconds) _finishRecording(send: true);
      });
      _ampSub = _recorder
          .onAmplitudeChanged(const Duration(milliseconds: 120))
          .listen((a) {
        // current is in dB (-45 … 0): map to a 6…26 px bar.
        final level = ((a.current + 45) / 45).clamp(0.0, 1.0);
        if (!mounted) return;
        setState(() {
          _live.removeAt(0);
          _live.add(6 + level * 20);
        });
      });
    } catch (_) {
      _toast('تعذر بدء التسجيل');
    }
  }

  Future<void> _finishRecording({required bool send}) async {
    if (!_recording) return;
    final secs = _recSeconds;
    _recTimer?.cancel();
    await _ampSub?.cancel();
    _ampSub = null;
    String? path;
    try {
      if (send && secs >= 1) {
        path = await _recorder.stop();
      } else {
        await _recorder.cancel();
      }
    } catch (_) {}
    if (mounted) setState(() => _recording = false);
    if (!send) return;
    if (secs < 1 || path == null) {
      _toast('التسجيل قصير جدًا');
      return;
    }
    final form = FormData.fromMap({
      'Audio': await MultipartFile.fromFile(
        path,
        filename: 'voice.m4a',
        contentType: DioMediaType('audio', 'mp4'),
      ),
      'Seconds': secs,
    });
    await _upload('voice', form, 'تعذر إرسال الرسالة الصوتية');
    try {
      await File(path).delete();
    } catch (_) {}
  }

  // ───────────────────────── UI ─────────────────────────

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: AppColors.surfaceMuted,
        appBar: AppBar(
          backgroundColor: AppColors.surface,
          foregroundColor: AppColors.ink,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          scrolledUnderElevation: 0,
          titleSpacing: 0,
          shape: Border(bottom: BorderSide(color: AppColors.cardBorder)),
          title: ChatAppBarTitle(
            name: _name,
            closed: _closed,
            subtitle: widget.subtitle,
          ),
        ),
        body: _loading
            ? const Center(child: CircularProgressIndicator())
            : _error != null
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.forum_outlined,
                              size: 42, color: AppColors.textMuted),
                          const SizedBox(height: 10),
                          Text(_error!,
                              textAlign: TextAlign.center,
                              style:
                                  TextStyle(color: AppColors.textSecondary)),
                        ],
                      ),
                    ),
                  )
                : Column(
                    children: [
                      if (widget.adTitle.isNotEmpty)
                        ChatContextCard(
                          title: widget.adTitle,
                          subtitle: widget.subtitle,
                        ),
                      Expanded(
                        child: _msgs.isEmpty
                            ? ChatEmptyThread(
                                headline: widget.conversationId != null
                                    ? 'ابدأ المحادثة'
                                    : 'ابدأ المحادثة مع ${_name.trim().isEmpty ? 'الطرف التاني' : _name}',
                              )
                            : ListView(
                                controller: _scroll,
                                padding:
                                    const EdgeInsets.fromLTRB(12, 10, 12, 10),
                                children: _threadItems(),
                              ),
                      ),
                      if (_sending) const LinearProgressIndicator(minHeight: 2),
                      if (_closed)
                        const ChatClosedBar()
                      else if (_recording)
                        ChatRecordingBar(
                          seconds: _recSeconds,
                          levels: _live,
                          onCancel: () => _finishRecording(send: false),
                          onSend: () => _finishRecording(send: true),
                        )
                      else ...[
                        ChatQuickRepliesRow(
                          replies: _quickReplies,
                          enabled: !_sending,
                          onPick: _useReply,
                        ),
                        ChatComposer(
                          controller: _input,
                          hasText: _hasText,
                          sending: _sending,
                          onAttach: _openAttach,
                          onSend: _send,
                          onStartRecording: _startRecording,
                        ),
                      ],
                    ],
                  ),
      ),
    );
  }

  // ───────────────────────── thread layout ─────────────────────────

  static bool _sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  static String _dayLabel(DateTime d) {
    final now = DateTime.now();
    if (_sameDay(d, now)) return 'النهارده';
    if (_sameDay(d, now.subtract(const Duration(days: 1)))) return 'امبارح';
    const days = ['الاتنين', 'التلات', 'الأربع', 'الخميس', 'الجمعة', 'السبت', 'الحد'];
    if (now.difference(d).inDays < 7) return days[d.weekday - 1];
    return '${d.day}/${d.month}/${d.year}';
  }

  /// Day separators + messages; consecutive messages from the same person
  /// (within 3 minutes) are grouped.
  List<Widget> _threadItems() {
    final items = <Widget>[];
    for (var i = 0; i < _msgs.length; i++) {
      final m = _msgs[i];
      final prev = i > 0 ? _msgs[i - 1] : null;
      final next = i + 1 < _msgs.length ? _msgs[i + 1] : null;
      if (prev == null || !_sameDay(prev.at, m.at)) {
        items.add(ChatDaySeparator(label: _dayLabel(m.at)));
      }
      final groupedWithNext = next != null &&
          next.mine == m.mine &&
          _sameDay(next.at, m.at) &&
          next.at.difference(m.at).inMinutes < 3;
      items.add(ChatMessageBubble(
        message: m,
        read: m.mine && m.id <= _readUpTo,
        tail: !groupedWithNext,
      ));
    }
    return items;
  }

  // ───────────────────────── quick replies ─────────────────────────

  static const _quickReplies = <String>[
    'أهلًا بيك، معاك المشرف من برواح',
    'بنراجع الموضوع حالًا وهرجعلك',
    'ممكن تبعت صورة أوضح؟',
    'محتاجين بيانات أكتر عشان نكمّل',
    'تم حل المشكلة، شكرًا لصبرك',
    'شكرًا لتواصلك معانا',
  ];

  /// A quick reply is put in the input so the supervisor can edit it before
  /// sending.
  void _useReply(String text) {
    _input.text = text;
    _input.selection = TextSelection.collapsed(offset: text.length);
  }

  Future<void> _openQuickReplies() async {
    final picked = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: AppColors.surface,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (_) => const ChatQuickRepliesSheet(replies: _quickReplies),
    );
    if (picked != null && mounted) _useReply(picked);
  }

}
