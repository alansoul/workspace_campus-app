// ============================================================================
// whatsapp_emoji_picker.dart
// Purpose: WhatsApp-style emoji, GIF, and sticker picker tray widget.
// Role in app: Mounted below the chat composer to insert emojis (with session
//              recents and search), search/send GIFs, and pick or create
//              custom and built-in campus stickers.
// ============================================================================

import 'dart:async';

import 'package:flutter/material.dart';

import '../../../../core/constants/app_colors.dart';
import '../../data/models/chat_models.dart';

/// Searchable emoji catalog entry storing a glyph, keywords, and category ID.
class _EmojiItem {
  /// Unicode emoji character rendered in the picker grid.
  final String char;

  /// Space-separated search keywords matched against the user's filter query.
  final String keywords;

  /// Category identifier matching an entry in `_categories`.
  final String category;

  /// Creates an emoji catalog entry.
  const _EmojiItem(this.char, this.keywords, this.category);
}

/// Sticker payload emitted when the user selects a custom or built-in sticker.
class StickerPickData {
  /// Unique sticker identifier.
  final String id;

  /// Display caption associated with the sticker.
  final String label;

  /// Optional Unicode emoji rendered when no custom image URL is present.
  final String? emoji;

  /// Optional network image URL for user-uploaded custom stickers.
  final String? imageUrl;

  /// Optional hex background color for built-in styled sticker cards.
  final String? bgColor;

  /// Optional hex accent color for built-in sticker text and borders.
  final String? accentColor;

  /// Name of the sticker pack this item belongs to.
  final String packName;

  /// Creates a sticker selection payload.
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

/// Expandable composer tray supporting searchable emojis, GIFs, and stickers.
class WhatsAppEmojiPicker extends StatefulWidget {
  /// Callback invoked with the selected emoji string.
  final ValueChanged<String> onSelected;

  /// Optional callback invoked when the user taps the tray close button.
  final VoidCallback? onClose;

  /// Whether to show the top `Emoji` / `GIF` / `Stickers` segmented tab bar.
  final bool showRichTabs;

  /// Callback invoked when a GIF tile is tapped.
  final ValueChanged<CircleGifModel>? onGifSelected;

  /// Callback invoked when a built-in or custom sticker tile is tapped.
  final ValueChanged<StickerPickData>? onStickerSelected;

  /// Optional callback invoked when tapping the "Create sticker" tile.
  final VoidCallback? onOpenCreateSticker;

  /// Async loader used to search GIFs for a query string.
  final Future<List<CircleGifModel>> Function(String query)? gifLoader;

  /// Async loader returning built-in packs and user custom stickers.
  final Future<CircleStickersResponseModel> Function()? stickersLoader;

  /// Creates a WhatsApp-style emoji/GIF/sticker picker tray.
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

  /// Creates mutable state for `WhatsAppEmojiPicker`.
  @override
  State<WhatsAppEmojiPicker> createState() => _WhatsAppEmojiPickerState();
}

/// Active tab inside `WhatsAppEmojiPicker` when rich tabs are enabled.
enum _PickerTab { emoji, gif, sticker }

/// State controller managing search filtering, session recents, and tab loaders.
class _WhatsAppEmojiPickerState extends State<WhatsAppEmojiPicker> {
  /// In-memory list of recently picked emojis shared across picker opens in this session.
  static final List<String> _recentSessionEmojis = [
    '😂',
    '❤️',
    '🔥',
    '👍',
    '🎉',
  ];

  /// Ordered category tabs rendered in the horizontal emoji strip.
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

  /// Offline/default Campus Vibes sticker pack used before or if remote packs are empty.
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

  /// Curated searchable catalog of emojis grouped by category.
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

  /// Controller for the shared search/filter field across tabs.
  final TextEditingController _searchController = TextEditingController();

  /// Currently selected top-level tab (`emoji`, `gif`, or `sticker`).
  _PickerTab _activeTab = _PickerTab.emoji;

  /// Active emoji category ID when the search query is empty.
  String _selectedCategory = 'smileys';

  /// Current search/filter text entered by the user.
  String _query = '';

  /// Debounce timer delaying remote GIF fetches while the user types.
  Timer? _gifDebounce;

  /// Whether a GIF query request is currently in flight.
  bool _gifsLoading = false;

  /// Latest GIF results returned by `widget.gifLoader`.
  List<CircleGifModel> _gifs = const [];

  /// Whether sticker packs are currently loading from `widget.stickersLoader`.
  bool _stickersLoading = false;

  /// Built-in sticker list (defaults to `_defaultStickers` until loaded from backend).
  List<BuiltinStickerModel> _builtinStickers = _defaultStickers;

  /// User-uploaded custom stickers loaded from backend.
  List<CustomStickerModel> _customStickers = const [];

  /// Cancels any active GIF debounce timer and disposes the search controller.
  @override
  void dispose() {
    _gifDebounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  /// Moves `emoji` to the front of session recents (capped at 24) and notifies `onSelected`.
  void _recordAndSelectEmoji(String emoji) {
    _recentSessionEmojis.remove(emoji);
    _recentSessionEmojis.insert(0, emoji);
    if (_recentSessionEmojis.length > 24) {
      _recentSessionEmojis.removeLast();
    }
    widget.onSelected(emoji);
  }

  /// Debounces GIF queries by 220 ms and fetches matching results via `widget.gifLoader`.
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

  /// Loads built-in sticker packs and user custom stickers via `widget.stickersLoader`.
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

  /// Switches between Emoji, GIF, and Stickers tabs, clearing search and triggering lazy loads.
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

  /// Parses a `#RRGGBB` hex string into an opaque `Color`, falling back to `fallback`.
  Color _hexColor(String hex, Color fallback) {
    final clean = hex.replaceFirst('#', '').trim();
    if (clean.length == 6) {
      final parsed = int.tryParse('FF$clean', radix: 16);
      if (parsed != null) return Color(parsed);
    }
    return fallback;
  }

  /// Builds the themed tray with optional rich tabs, search bar, category strip, and content grid.
  @override
  Widget build(BuildContext context) {
    final isDark = AppColors.isDark(context);
    final q = _query.trim().toLowerCase();

    // Expand height from 248px (emoji-only) to 304px when the top tab bar is visible.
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
          // Optional segmented Emoji / GIF / Stickers header bar when showRichTabs is enabled.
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
          // Search/filter input bar (also hosts the close button in emoji-only mode).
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
          // Active tab body: emoji category strip + grid, GIF grid, or sticker grid.
          if (_activeTab == _PickerTab.emoji) ...[
            // Hide category tabs while searching so matching emojis get more vertical room.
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

  /// Builds a segmented pill tab button inside the rich-tabs header bar.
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

  /// Builds the emoji grid filtered by search query `q`, session recents, or selected category.
  Widget _buildEmojiGrid(String q) {
    // Filter priority: search query across full catalog > session recents > selected category.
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

    // Responsive emoji grid: fits as many 44px tiles per row as the tray width allows.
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

  /// Builds the 3-column GIF grid with loading indicator and empty-results fallback.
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
                  // Fall back to displaying the GIF title when the thumbnail fails to load.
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

  /// Builds the 3-column sticker grid combining create button, custom stickers, and built-in packs.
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
        // Slot 0 (when enabled): "Create sticker" action tile.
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

        // Next slots: user-created custom image stickers matching the filter query.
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

        // Remaining slots: built-in emoji stickers styled with pack background/accent colors.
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
