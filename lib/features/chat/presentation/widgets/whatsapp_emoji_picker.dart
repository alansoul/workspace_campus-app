import 'dart:async';

import 'package:flutter/material.dart';

import '../../../../core/constants/app_colors.dart';
import '../../data/models/chat_models.dart';

class _EmojiItem {
  final String char;
  final String keywords;
  final String category;

  const _EmojiItem(this.char, this.keywords, this.category);
}

class StickerPickData {
  final String id;
  final String label;
  final String? emoji;
  final String? imageUrl;
  final String? bgColor;
  final String? accentColor;
  final String packName;

  const StickerPickData({
    required this.id,
    required this.label,
    this.emoji,
    this.imageUrl,
    this.bgColor,
    this.accentColor,
    required this.packName,
  });
}

class WhatsAppEmojiPicker extends StatefulWidget {
  final ValueChanged<String> onSelected;
  final VoidCallback? onClose;
  final bool showRichTabs;
  final ValueChanged<CircleGifModel>? onGifSelected;
  final ValueChanged<StickerPickData>? onStickerSelected;
  final VoidCallback? onOpenCreateSticker;
  final Future<List<CircleGifModel>> Function(String query)? gifLoader;
  final Future<CircleStickersResponseModel> Function()? stickersLoader;

  const WhatsAppEmojiPicker({
    super.key,
    required this.onSelected,
    this.onClose,
    this.showRichTabs = false,
    this.onGifSelected,
    this.onStickerSelected,
    this.onOpenCreateSticker,
    this.gifLoader,
    this.stickersLoader,
  });

  @override
  State<WhatsAppEmojiPicker> createState() => _WhatsAppEmojiPickerState();
}

enum _PickerTab { emoji, gif, sticker }

class _WhatsAppEmojiPickerState extends State<WhatsAppEmojiPicker> {
  static final List<String> _recentSessionEmojis = [
    '😂',
    '❤️',
    '🔥',
    '👍',
    '🎉',
  ];

  static const List<({String id, String label, IconData icon})> _categories = [
    (id: 'recent', label: 'Recent', icon: Icons.access_time_rounded),
    (
      id: 'smileys',
      label: 'Smileys',
      icon: Icons.sentiment_satisfied_alt_rounded,
    ),
    (id: 'gestures', label: 'Gestures', icon: Icons.thumb_up_alt_rounded),
    (id: 'hearts', label: 'Hearts', icon: Icons.favorite_rounded),
    (id: 'animals', label: 'Animals', icon: Icons.pets_rounded),
    (id: 'food', label: 'Food', icon: Icons.local_cafe_rounded),
    (id: 'campus', label: 'Campus', icon: Icons.school_rounded),
    (id: 'symbols', label: 'Symbols', icon: Icons.auto_awesome_rounded),
    (id: 'flags', label: 'Flags', icon: Icons.flag_rounded),
  ];

  static const List<BuiltinStickerModel> _defaultStickers = [
    BuiltinStickerModel(
      id: 'st-hi',
      packId: 'campus-vibes',
      packName: 'Campus Vibes',
      label: 'Namaste!',
      emoji: '🙏',
      bgColor: '#ECF9F1',
      accentColor: '#008069',
    ),
    BuiltinStickerModel(
      id: 'st-gg',
      packId: 'campus-vibes',
      packName: 'Campus Vibes',
      label: 'GG Well Played',
      emoji: '🏆',
      bgColor: '#FEF3C7',
      accentColor: '#D97706',
    ),
    BuiltinStickerModel(
      id: 'st-ship',
      packId: 'campus-vibes',
      packName: 'Campus Vibes',
      label: 'Ship It!',
      emoji: '🚀',
      bgColor: '#EFF6FF',
      accentColor: '#2563EB',
    ),
    BuiltinStickerModel(
      id: 'st-chai',
      packId: 'campus-vibes',
      packName: 'Campus Vibes',
      label: 'Chai Break?',
      emoji: '☕',
      bgColor: '#FFF7ED',
      accentColor: '#C2410C',
    ),
    BuiltinStickerModel(
      id: 'st-noted',
      packId: 'campus-vibes',
      packName: 'Campus Vibes',
      label: 'Noted!',
      emoji: '📝',
      bgColor: '#F5F3FF',
      accentColor: '#7C3AED',
    ),
    BuiltinStickerModel(
      id: 'st-deadline',
      packId: 'campus-vibes',
      packName: 'Campus Vibes',
      label: 'Deadline Tonight!',
      emoji: '⏰',
      bgColor: '#FEF2F2',
      accentColor: '#DC2626',
    ),
  ];

  static const List<_EmojiItem> _catalog = [
    // Smileys
    _EmojiItem('😀', 'grin happy smile', 'smileys'),
    _EmojiItem('😃', 'smiley happy grin', 'smileys'),
    _EmojiItem('😄', 'smile joy laugh', 'smileys'),
    _EmojiItem('😁', 'beaming grin', 'smileys'),
    _EmojiItem('😅', 'sweat relief', 'smileys'),
    _EmojiItem('😂', 'joy lol tears', 'smileys'),
    _EmojiItem('🤣', 'rofl laugh', 'smileys'),
    _EmojiItem('😊', 'blush warm smile', 'smileys'),
    _EmojiItem('😇', 'angel innocent', 'smileys'),
    _EmojiItem('🙂', 'slightly smiling', 'smileys'),
    _EmojiItem('😉', 'wink playful', 'smileys'),
    _EmojiItem('😍', 'heart eyes love', 'smileys'),
    _EmojiItem('🥰', 'hearts love adore', 'smileys'),
    _EmojiItem('🤩', 'star struck wow', 'smileys'),
    _EmojiItem('😘', 'kiss love', 'smileys'),
    _EmojiItem('😋', 'yum delicious', 'smileys'),
    _EmojiItem('😜', 'wink tongue silly', 'smileys'),
    _EmojiItem('🤪', 'crazy goofy', 'smileys'),
    _EmojiItem('😎', 'cool sunglasses chill', 'smileys'),
    _EmojiItem('🥳', 'party celebrate birthday', 'smileys'),
    _EmojiItem('🤔', 'think hmm wonder', 'smileys'),
    _EmojiItem('🤯', 'mind blown shocked', 'smileys'),
    _EmojiItem('😭', 'cry sad sob', 'smileys'),
    _EmojiItem('😤', 'huff determined', 'smileys'),
    _EmojiItem('😡', 'angry mad', 'smileys'),
    _EmojiItem('🥹', 'holding back tears touched', 'smileys'),
    _EmojiItem('😴', 'sleep tired zzz', 'smileys'),
    _EmojiItem('🫣', 'peek shy', 'smileys'),
    // Gestures
    _EmojiItem('👍', 'thumbs up ok approve yes', 'gestures'),
    _EmojiItem('👎', 'thumbs down no', 'gestures'),
    _EmojiItem('👏', 'clap applause bravo', 'gestures'),
    _EmojiItem('🙌', 'celebrate hands up', 'gestures'),
    _EmojiItem('🙏', 'please thanks namaste pray', 'gestures'),
    _EmojiItem('🤝', 'handshake deal agree', 'gestures'),
    _EmojiItem('👌', 'ok perfect nice', 'gestures'),
    _EmojiItem('✌️', 'peace victory', 'gestures'),
    _EmojiItem('🤞', 'fingers crossed luck', 'gestures'),
    _EmojiItem('🫶', 'heart hands love', 'gestures'),
    _EmojiItem('💪', 'strong gym muscle', 'gestures'),
    _EmojiItem('👋', 'wave hello bye', 'gestures'),
    _EmojiItem('🫡', 'salute respect', 'gestures'),
    // Hearts & Celebrate
    _EmojiItem('❤️', 'red heart love', 'hearts'),
    _EmojiItem('🧡', 'orange heart', 'hearts'),
    _EmojiItem('💛', 'yellow heart', 'hearts'),
    _EmojiItem('💚', 'green heart', 'hearts'),
    _EmojiItem('💙', 'blue heart', 'hearts'),
    _EmojiItem('💜', 'purple heart', 'hearts'),
    _EmojiItem('💖', 'sparkle heart', 'hearts'),
    _EmojiItem('💯', 'hundred perfect score', 'hearts'),
    _EmojiItem('🔥', 'fire lit hot', 'hearts'),
    _EmojiItem('🎉', 'party confetti celebrate', 'hearts'),
    _EmojiItem('🎊', 'confetti party', 'hearts'),
    _EmojiItem('🏆', 'trophy winner award', 'hearts'),
    _EmojiItem('🥇', 'gold medal first', 'hearts'),
    // Animals & Nature
    _EmojiItem('🐶', 'dog puppy pet', 'animals'),
    _EmojiItem('🐱', 'cat kitty', 'animals'),
    _EmojiItem('🦊', 'fox clever', 'animals'),
    _EmojiItem('🐼', 'panda bear', 'animals'),
    _EmojiItem('🦁', 'lion king', 'animals'),
    _EmojiItem('🐸', 'frog', 'animals'),
    _EmojiItem('🦋', 'butterfly nature', 'animals'),
    _EmojiItem('🌸', 'cherry blossom flower', 'animals'),
    _EmojiItem('🌻', 'sunflower', 'animals'),
    _EmojiItem('🌈', 'rainbow', 'animals'),
    // Food & Chai
    _EmojiItem('☕', 'coffee chai tea break', 'food'),
    _EmojiItem('🍕', 'pizza slice food', 'food'),
    _EmojiItem('🍔', 'burger food', 'food'),
    _EmojiItem('🍟', 'fries', 'food'),
    _EmojiItem('🍜', 'noodles ramen maggi', 'food'),
    _EmojiItem('🍰', 'cake birthday dessert', 'food'),
    _EmojiItem('🍫', 'chocolate treat', 'food'),
    _EmojiItem('🥭', 'mango fruit', 'food'),
    _EmojiItem('🥤', 'drink soda', 'food'),
    // Campus & Tech
    _EmojiItem('📚', 'books study notes library', 'campus'),
    _EmojiItem('💻', 'laptop code dev', 'campus'),
    _EmojiItem('🧠', 'brain smart idea', 'campus'),
    _EmojiItem('📝', 'memo note exam', 'campus'),
    _EmojiItem('🎓', 'graduation cap degree', 'campus'),
    _EmojiItem('🔬', 'science lab research', 'campus'),
    _EmojiItem('🚀', 'rocket launch project', 'campus'),
    _EmojiItem('📅', 'calendar schedule date', 'campus'),
    _EmojiItem('📌', 'pin notice important', 'campus'),
    _EmojiItem('🎧', 'headphones music focus', 'campus'),
    _EmojiItem('📊', 'chart poll analytics', 'campus'),
    _EmojiItem('📍', 'location pin map', 'campus'),
    // Symbols
    _EmojiItem('✅', 'check done verified', 'symbols'),
    _EmojiItem('❌', 'cross cancel wrong', 'symbols'),
    _EmojiItem('⚡', 'lightning fast energy', 'symbols'),
    _EmojiItem('✨', 'sparkles magic clean', 'symbols'),
    _EmojiItem('💡', 'bulb idea tip', 'symbols'),
    _EmojiItem('🎯', 'target goal', 'symbols'),
    _EmojiItem('🔔', 'bell alert', 'symbols'),
    _EmojiItem('💬', 'chat speech bubble', 'symbols'),
    _EmojiItem('🔒', 'lock secure', 'symbols'),
    _EmojiItem('🌍', 'world globe', 'symbols'),
    // Flags
    _EmojiItem('🇮🇳', 'india flag bharat', 'flags'),
    _EmojiItem('🇺🇸', 'usa flag', 'flags'),
    _EmojiItem('🇬🇧', 'uk flag', 'flags'),
    _EmojiItem('🇯🇵', 'japan flag', 'flags'),
    _EmojiItem('🇩🇪', 'germany flag', 'flags'),
    _EmojiItem('🇫🇷', 'france flag', 'flags'),
    _EmojiItem('🏁', 'finish checkered flag', 'flags'),
    _EmojiItem('🚩', 'red flag alert', 'flags'),
  ];

  final TextEditingController _searchController = TextEditingController();
  _PickerTab _activeTab = _PickerTab.emoji;
  String _selectedCategory = 'smileys';
  String _query = '';

  Timer? _gifDebounce;
  bool _gifsLoading = false;
  List<CircleGifModel> _gifs = const [];

  bool _stickersLoading = false;
  List<BuiltinStickerModel> _builtinStickers = _defaultStickers;
  List<CustomStickerModel> _customStickers = const [];

  @override
  void dispose() {
    _gifDebounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  void _recordAndSelectEmoji(String emoji) {
    _recentSessionEmojis.remove(emoji);
    _recentSessionEmojis.insert(0, emoji);
    if (_recentSessionEmojis.length > 24) {
      _recentSessionEmojis.removeLast();
    }
    widget.onSelected(emoji);
  }

  void _loadGifs(String query) {
    final loader = widget.gifLoader;
    if (loader == null) return;
    _gifDebounce?.cancel();
    _gifDebounce = Timer(const Duration(milliseconds: 220), () async {
      if (!mounted) return;
      setState(() => _gifsLoading = true);
      try {
        final results = await loader(query);
        if (mounted) setState(() => _gifs = results);
      } finally {
        if (mounted) setState(() => _gifsLoading = false);
      }
    });
  }

  Future<void> _loadStickers() async {
    final loader = widget.stickersLoader;
    if (loader == null) return;
    setState(() => _stickersLoading = true);
    try {
      final res = await loader();
      final packs = res.builtinPacks.expand((p) => p.stickers).toList();
      if (mounted) {
        setState(() {
          if (packs.isNotEmpty) _builtinStickers = packs;
          _customStickers = res.customStickers;
        });
      }
    } finally {
      if (mounted) setState(() => _stickersLoading = false);
    }
  }

  void _switchTab(_PickerTab tab) {
    setState(() {
      _activeTab = tab;
      _searchController.clear();
      _query = '';
    });
    if (tab == _PickerTab.gif && _gifs.isEmpty) {
      _loadGifs('');
    } else if (tab == _PickerTab.sticker) {
      unawaited(_loadStickers());
    }
  }

  Color _hexColor(String hex, Color fallback) {
    final clean = hex.replaceFirst('#', '').trim();
    if (clean.length == 6) {
      final parsed = int.tryParse('FF$clean', radix: 16);
      if (parsed != null) return Color(parsed);
    }
    return fallback;
  }

  @override
  Widget build(BuildContext context) {
    final isDark = AppColors.isDark(context);
    final q = _query.trim().toLowerCase();

    return Container(
      height: widget.showRichTabs ? 304 : 248,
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
          if (widget.showRichTabs)
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 8, 8, 2),
              child: Row(
                children: [
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.all(3),
                      decoration: BoxDecoration(
                        color: isDark
                            ? const Color(0xFF111B21)
                            : const Color(0xFFECEAE4),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Row(
                        children: [
                          _buildTabPill(
                            'Emoji',
                            Icons.sentiment_satisfied_alt_rounded,
                            _PickerTab.emoji,
                            isDark,
                          ),
                          _buildTabPill(
                            'GIF',
                            Icons.gif_box_rounded,
                            _PickerTab.gif,
                            isDark,
                          ),
                          _buildTabPill(
                            'Stickers',
                            Icons.sticky_note_2_rounded,
                            _PickerTab.sticker,
                            isDark,
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (widget.onClose != null)
                    IconButton(
                      tooltip: 'Close tray',
                      icon: const Icon(Icons.close_rounded, size: 18),
                      onPressed: widget.onClose,
                    ),
                ],
              ),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 6, 8, 4),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _searchController,
                    onChanged: (v) {
                      setState(() => _query = v);
                      if (_activeTab == _PickerTab.gif) {
                        _loadGifs(v);
                      }
                    },
                    style: const TextStyle(fontSize: 12.5),
                    decoration: InputDecoration(
                      isDense: true,
                      filled: true,
                      fillColor: isDark
                          ? const Color(0xFF111B21)
                          : Colors.white,
                      prefixIcon: const Icon(Icons.search_rounded, size: 17),
                      hintText: _activeTab == _PickerTab.gif
                          ? 'Search GIFs...'
                          : _activeTab == _PickerTab.sticker
                          ? 'Filter stickers...'
                          : 'Search emoji...',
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
                if (!widget.showRichTabs && widget.onClose != null)
                  IconButton(
                    tooltip: 'Close emoji picker',
                    icon: const Icon(Icons.close_rounded, size: 18),
                    onPressed: widget.onClose,
                  ),
              ],
            ),
          ),
          if (_activeTab == _PickerTab.emoji) ...[
            if (q.isEmpty)
              SizedBox(
                height: 36,
                child: ListView.separated(
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  scrollDirection: Axis.horizontal,
                  itemCount: _categories.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 4),
                  itemBuilder: (_, idx) {
                    final cat = _categories[idx];
                    final active = _selectedCategory == cat.id;
                    return InkWell(
                      borderRadius: BorderRadius.circular(10),
                      onTap: () => setState(() => _selectedCategory = cat.id),
                      child: Tooltip(
                        message: cat.label,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: active
                                ? AppColors.accentEmerald.withValues(
                                    alpha: 0.14,
                                  )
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
                  },
                ),
              ),
            Expanded(child: _buildEmojiGrid(q)),
          ] else if (_activeTab == _PickerTab.gif) ...[
            Expanded(child: _buildGifGrid()),
          ] else ...[
            Expanded(child: _buildStickerGrid(q, isDark)),
          ],
        ],
      ),
    );
  }

  Widget _buildTabPill(
    String label,
    IconData icon,
    _PickerTab tab,
    bool isDark,
  ) {
    final active = _activeTab == tab;
    return Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => _switchTab(tab),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
          decoration: BoxDecoration(
            color: active
                ? (isDark ? const Color(0xFF005C4B) : Colors.white)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(16),
          ),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  icon,
                  size: 13.5,
                  color: active
                      ? AppColors.accentEmerald
                      : AppColors.textMuted(context),
                ),
                const SizedBox(width: 4),
                Text(
                  label,
                  maxLines: 1,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: active ? FontWeight.w800 : FontWeight.w600,
                    color: active
                        ? AppColors.accentEmerald
                        : AppColors.textMuted(context),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildEmojiGrid(String q) {
    final List<String> chars;
    if (q.isNotEmpty) {
      chars = _catalog
          .where(
            (e) =>
                e.char.contains(q) ||
                e.keywords.toLowerCase().contains(q) ||
                e.category.toLowerCase().contains(q),
          )
          .map((e) => e.char)
          .toList();
    } else if (_selectedCategory == 'recent') {
      chars = List<String>.from(_recentSessionEmojis);
    } else {
      chars = _catalog
          .where((e) => e.category == _selectedCategory)
          .map((e) => e.char)
          .toList();
    }

    if (chars.isEmpty) {
      return Center(
        child: Text(
          'No matching emojis',
          style: TextStyle(fontSize: 12, color: AppColors.textMuted(context)),
        ),
      );
    }

    return GridView.builder(
      padding: const EdgeInsets.fromLTRB(10, 4, 10, 8),
      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: 44,
        mainAxisSpacing: 4,
        crossAxisSpacing: 4,
      ),
      itemCount: chars.length,
      itemBuilder: (_, idx) {
        final emoji = chars[idx];
        return InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: () => _recordAndSelectEmoji(emoji),
          child: Center(
            child: Text(emoji, style: const TextStyle(fontSize: 22)),
          ),
        );
      },
    );
  }

  Widget _buildGifGrid() {
    if (_gifsLoading) {
      return const Center(child: CircularProgressIndicator(strokeWidth: 2));
    }
    if (_gifs.isEmpty) {
      return Center(
        child: Text(
          'No GIFs found for this query.',
          style: TextStyle(fontSize: 12, color: AppColors.textMuted(context)),
        ),
      );
    }
    return GridView.builder(
      padding: const EdgeInsets.fromLTRB(10, 4, 10, 10),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        crossAxisSpacing: 6,
        mainAxisSpacing: 6,
        childAspectRatio: 1.3,
      ),
      itemCount: _gifs.length,
      itemBuilder: (_, idx) {
        final gif = _gifs[idx];
        return InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () => widget.onGifSelected?.call(gif),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: Stack(
              fit: StackFit.expand,
              children: [
                Image.network(
                  gif.previewUrl,
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) => Container(
                    color: AppColors.inputFill,
                    alignment: Alignment.center,
                    child: Text(
                      gif.title,
                      maxLines: 2,
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 10),
                    ),
                  ),
                ),
                Positioned(
                  left: 4,
                  bottom: 4,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 5,
                      vertical: 1,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.65),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: const Text(
                      'GIF',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 9,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildStickerGrid(String q, bool isDark) {
    if (_stickersLoading) {
      return const Center(child: CircularProgressIndicator(strokeWidth: 2));
    }

    final filteredCustom = _customStickers
        .where((s) => q.isEmpty || s.label.toLowerCase().contains(q))
        .toList();
    final filteredBuiltin = _builtinStickers
        .where(
          (s) =>
              q.isEmpty ||
              s.label.toLowerCase().contains(q) ||
              s.packName.toLowerCase().contains(q),
        )
        .toList();

    final hasCreateTile = widget.onOpenCreateSticker != null;
    final totalCount =
        (hasCreateTile ? 1 : 0) +
        filteredCustom.length +
        filteredBuiltin.length;

    return GridView.builder(
      padding: const EdgeInsets.fromLTRB(10, 4, 10, 10),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        crossAxisSpacing: 8,
        mainAxisSpacing: 8,
        childAspectRatio: 1.05,
      ),
      itemCount: totalCount,
      itemBuilder: (_, idx) {
        int cursor = idx;
        if (hasCreateTile) {
          if (cursor == 0) {
            return InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: widget.onOpenCreateSticker,
              child: Container(
                decoration: BoxDecoration(
                  color: AppColors.accentEmerald.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: AppColors.accentEmerald.withValues(alpha: 0.45),
                  ),
                ),
                padding: const EdgeInsets.all(6),
                child: const Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.add_reaction_outlined,
                      size: 24,
                      color: AppColors.accentEmerald,
                    ),
                    SizedBox(height: 4),
                    Text(
                      'Create sticker',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.accentEmerald,
                      ),
                    ),
                  ],
                ),
              ),
            );
          }
          cursor -= 1;
        }

        if (cursor < filteredCustom.length) {
          final custom = filteredCustom[cursor];
          return InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: () => widget.onStickerSelected?.call(
              StickerPickData(
                id: custom.id,
                label: custom.label,
                emoji: custom.emoji,
                imageUrl: custom.imageUrl,
                packName: custom.packName,
              ),
            ),
            child: Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF111B21) : Colors.white,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppColors.cardBorder(context)),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Expanded(
                    child: Image.network(
                      custom.imageUrl,
                      fit: BoxFit.contain,
                      errorBuilder: (_, _, _) =>
                          const Icon(Icons.sticky_note_2_outlined),
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    custom.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          );
        }

        final builtin = filteredBuiltin[cursor - filteredCustom.length];
        final bg = _hexColor(builtin.bgColor, const Color(0xFFECF9F1));
        final accent = _hexColor(builtin.accentColor, AppColors.accentEmerald);

        return InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: () => widget.onStickerSelected?.call(
            StickerPickData(
              id: builtin.id,
              label: builtin.label,
              emoji: builtin.emoji,
              bgColor: builtin.bgColor,
              accentColor: builtin.accentColor,
              packName: builtin.packName,
            ),
          ),
          child: Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: bg,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: accent.withValues(alpha: 0.35)),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(builtin.emoji, style: const TextStyle(fontSize: 26)),
                const SizedBox(height: 4),
                Text(
                  builtin.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    color: accent,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
