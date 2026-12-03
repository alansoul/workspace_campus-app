import 'package:flutter/material.dart';
import '../../../../core/constants/app_colors.dart';

class _EmojiItem {
  final String char;
  final String keywords;
  final String category;

  const _EmojiItem(this.char, this.keywords, this.category);
}

class WhatsAppEmojiPicker extends StatefulWidget {
  final ValueChanged<String> onSelected;
  final VoidCallback? onClose;

  const WhatsAppEmojiPicker({
    super.key,
    required this.onSelected,
    this.onClose,
  });

  @override
  State<WhatsAppEmojiPicker> createState() => _WhatsAppEmojiPickerState();
}

class _WhatsAppEmojiPickerState extends State<WhatsAppEmojiPicker> {
  static const List<({String id, String label, IconData icon})> _categories = [
    (id: 'smileys', label: 'Smileys', icon: Icons.sentiment_satisfied_alt_rounded),
    (id: 'gestures', label: 'Gestures', icon: Icons.thumb_up_alt_rounded),
    (id: 'hearts', label: 'Celebrate', icon: Icons.favorite_rounded),
    (id: 'campus', label: 'Campus', icon: Icons.school_rounded),
    (id: 'symbols', label: 'Symbols', icon: Icons.auto_awesome_rounded),
  ];

  static const List<_EmojiItem> _catalog = [
    _EmojiItem('😀', 'grin happy smile', 'smileys'),
    _EmojiItem('😄', 'smile joy laugh', 'smileys'),
    _EmojiItem('😁', 'beaming grin', 'smileys'),
    _EmojiItem('😅', 'sweat relief', 'smileys'),
    _EmojiItem('😂', 'joy lol tears', 'smileys'),
    _EmojiItem('🤣', 'rofl laugh', 'smileys'),
    _EmojiItem('😊', 'blush warm smile', 'smileys'),
    _EmojiItem('😍', 'heart eyes love', 'smileys'),
    _EmojiItem('🤩', 'star struck wow', 'smileys'),
    _EmojiItem('😘', 'kiss love', 'smileys'),
    _EmojiItem('😎', 'cool chill sunglasses', 'smileys'),
    _EmojiItem('🤓', 'nerd study glasses', 'smileys'),
    _EmojiItem('🤔', 'thinking hmm', 'smileys'),
    _EmojiItem('🥳', 'party celebrate', 'smileys'),
    _EmojiItem('🤯', 'mind blown shocked', 'smileys'),
    _EmojiItem('😴', 'sleep tired', 'smileys'),
    _EmojiItem('😢', 'sad cry tear', 'smileys'),
    _EmojiItem('😭', 'sob cry', 'smileys'),
    _EmojiItem('🤝', 'handshake agree deal', 'smileys'),
    _EmojiItem('🫶', 'heart hands', 'smileys'),

    _EmojiItem('👍', 'thumbs up yes good', 'gestures'),
    _EmojiItem('👎', 'thumbs down no', 'gestures'),
    _EmojiItem('👏', 'clap bravo applause', 'gestures'),
    _EmojiItem('🙌', 'hands celebrate', 'gestures'),
    _EmojiItem('🙏', 'pray thanks namaste', 'gestures'),
    _EmojiItem('👋', 'wave hello hi', 'gestures'),
    _EmojiItem('✌️', 'peace victory', 'gestures'),
    _EmojiItem('🤞', 'luck crossed fingers', 'gestures'),
    _EmojiItem('👌', 'ok perfect', 'gestures'),
    _EmojiItem('🤙', 'call shaka', 'gestures'),
    _EmojiItem('💪', 'strong muscle', 'gestures'),
    _EmojiItem('✍️', 'write notes', 'gestures'),
    _EmojiItem('👀', 'eyes look', 'gestures'),

    _EmojiItem('❤️', 'red heart love', 'hearts'),
    _EmojiItem('💚', 'green heart emerald', 'hearts'),
    _EmojiItem('🧡', 'orange heart', 'hearts'),
    _EmojiItem('💛', 'yellow heart', 'hearts'),
    _EmojiItem('💜', 'purple heart', 'hearts'),
    _EmojiItem('🔥', 'fire lit hot', 'hearts'),
    _EmojiItem('✨', 'sparkles magic', 'hearts'),
    _EmojiItem('🎉', 'party confetti', 'hearts'),
    _EmojiItem('🏆', 'trophy winner', 'hearts'),
    _EmojiItem('🌟', 'star', 'hearts'),

    _EmojiItem('📚', 'books study library', 'campus'),
    _EmojiItem('🎓', 'graduation degree campus', 'campus'),
    _EmojiItem('💻', 'laptop code dev', 'campus'),
    _EmojiItem('🧠', 'brain idea smart', 'campus'),
    _EmojiItem('💡', 'bulb idea light', 'campus'),
    _EmojiItem('🚀', 'rocket launch deploy', 'campus'),
    _EmojiItem('📝', 'note memo assignment', 'campus'),
    _EmojiItem('📅', 'calendar schedule exam', 'campus'),
    _EmojiItem('🔬', 'science lab', 'campus'),
    _EmojiItem('☕', 'coffee cafe', 'campus'),
    _EmojiItem('🎧', 'headphones music focus', 'campus'),
    _EmojiItem('🎤', 'mic voice audio', 'campus'),
    _EmojiItem('📹', 'video call camera', 'campus'),
    _EmojiItem('📌', 'pin', 'campus'),
    _EmojiItem('📎', 'attach paperclip', 'campus'),

    _EmojiItem('✅', 'check done approved', 'symbols'),
    _EmojiItem('⚡', 'fast lightning zap', 'symbols'),
    _EmojiItem('💯', '100 perfect score', 'symbols'),
    _EmojiItem('🎯', 'target goal', 'symbols'),
    _EmojiItem('🔔', 'bell alert', 'symbols'),
    _EmojiItem('💬', 'chat speech bubble', 'symbols'),
    _EmojiItem('🔒', 'lock secure', 'symbols'),
    _EmojiItem('🌍', 'world globe', 'symbols'),
  ];

  final TextEditingController _searchController = TextEditingController();
  String _selectedCategory = 'smileys';
  String _query = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = AppColors.isDark(context);
    final q = _query.trim().toLowerCase();
    final items = q.isNotEmpty
        ? _catalog
            .where(
              (e) =>
                  e.char.contains(q) ||
                  e.keywords.toLowerCase().contains(q) ||
                  e.category.toLowerCase().contains(q),
            )
            .toList()
        : _catalog.where((e) => e.category == _selectedCategory).toList();

    return Container(
      height: 248,
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1F2C34) : const Color(0xFFFAF9F6),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: isDark ? const Color(0xFF2A3942) : const Color(0xFFDFDBD2),
        ),
      ),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 8, 8, 4),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _searchController,
                    onChanged: (v) => setState(() => _query = v),
                    style: const TextStyle(fontSize: 12.5),
                    decoration: InputDecoration(
                      isDense: true,
                      filled: true,
                      fillColor: isDark ? const Color(0xFF111B21) : Colors.white,
                      prefixIcon: const Icon(Icons.search_rounded, size: 17),
                      hintText: 'Search emoji...',
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 7,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(20),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                ),
                if (widget.onClose != null)
                  IconButton(
                    tooltip: 'Close emoji picker',
                    icon: const Icon(Icons.close_rounded, size: 18),
                    onPressed: widget.onClose,
                  ),
              ],
            ),
          ),
          if (q.isEmpty)
            SizedBox(
              height: 36,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: _categories.map((cat) {
                  final active = _selectedCategory == cat.id;
                  return InkWell(
                    borderRadius: BorderRadius.circular(10),
                    onTap: () => setState(() => _selectedCategory = cat.id),
                    child: Tooltip(
                      message: cat.label,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: active
                              ? AppColors.accentEmerald.withValues(alpha: 0.14)
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Icon(
                          cat.icon,
                          size: 18,
                          color: active
                              ? AppColors.accentEmerald
                              : AppColors.textMuted(context),
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
            ),
          Expanded(
            child: items.isEmpty
                ? Center(
                    child: Text(
                      'No matching emojis',
                      style: TextStyle(
                        fontSize: 12,
                        color: AppColors.textMuted(context),
                      ),
                    ),
                  )
                : GridView.builder(
                    padding: const EdgeInsets.fromLTRB(10, 4, 10, 8),
                    gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                      maxCrossAxisExtent: 44,
                      mainAxisSpacing: 4,
                      crossAxisSpacing: 4,
                    ),
                    itemCount: items.length,
                    itemBuilder: (_, idx) {
                      final emoji = items[idx].char;
                      return InkWell(
                        borderRadius: BorderRadius.circular(10),
                        onTap: () => widget.onSelected(emoji),
                        child: Center(
                          child: Text(
                            emoji,
                            style: const TextStyle(fontSize: 22),
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
