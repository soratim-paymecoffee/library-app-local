import 'package:flutter/foundation.dart'; // kDebugMode
import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:google_fonts/google_fonts.dart';

import '../theme/app_theme.dart';

/// ---------------------------------------------------------------------------
/// BOOK COVER — network cover image with graceful degradation.
///
/// Render order:
///   1. Cover image (cached, tap-to-retry on failure)
///   2. No/empty URL or load error → [title] monogram ("HP" for Harry Potter),
///      deterministically tinted so each book keeps its color
///   3. No title either → neutral book glyph
///
/// Additive API: existing call sites (url/width/height/borderRadius) are
/// unaffected; [title] and [heroTag] simply unlock nicer behavior.
/// ---------------------------------------------------------------------------
class BookCover extends StatefulWidget {
  final String? url;

  /// Enables the initials-monogram fallback. Decorative only — never the sole
  /// source of the book's identity.
  final String? title;

  final double width;
  final double height;
  final double borderRadius;

  /// Set to enable a Hero flight (e.g. catalog grid → detail page).
  /// Must match the tag on the destination screen's BookCover.
  final Object? heroTag;

  const BookCover({
    super.key,
    required this.url,
    required this.width,
    required this.height,
    this.borderRadius = 8,
    this.title,
    this.heroTag,
  });

  @override
  State<BookCover> createState() => _BookCoverState();
}

class _BookCoverState extends State<BookCover> {
  int _attempt = 0;
  bool _failed = false;

  /// Monogram tints built ENTIRELY from existing AppColors pairs — no new
  /// tokens, no inline hex. Red-on-redLight is ~3.3:1, fine here because
  /// monograms are large bold decorative text (WCAG large-text threshold).
  static const List<(Color, Color)> _monoTints = [
    (AppColors.greenLight, AppColors.green),
    (AppColors.amberLight, AppColors.amberDark),
    (AppColors.redLight, AppColors.red),
  ];

  // Common title filler words skipped when picking initials.
  static const _stopwords = {'the', 'a', 'an', 'of', 'and'};

  @override
  Widget build(BuildContext context) {
    Widget cover = SizedBox(
      width: widget.width,
      height: widget.height,
      child: _buildInner(),
    );

    final heroTag = widget.heroTag;
    if (heroTag != null) {
      cover = Hero(tag: heroTag, child: cover);
    }

    // Tap-to-retry only arms itself after a real failure, so tapping a
    // healthy cover never triggers a pointless refetch/flicker.
    return GestureDetector(
      onTap: _failed
          ? () => setState(() {
              _failed = false;
              _attempt++;
            })
          : null,
      child: cover,
    );
  }

  Widget _buildInner() {
    final url = widget.url;

    if (url == null || url.isEmpty) return _fallback();

    return ClipRRect(
      borderRadius: BorderRadius.circular(widget.borderRadius),
      child: CachedNetworkImage(
        // Key bump forces a fresh fetch after a retry tap.
        key: ValueKey('$url#$_attempt'),
        imageUrl: url,
        width: double.infinity,
        height: double.infinity,
        fit: BoxFit.cover,
        placeholder: (_, _) => _placeholder(),
        errorWidget: (_, _, error) {
          if (kDebugMode) {
            debugPrint('BookCover failed to load: $url — $error');
          }
          // Flag failure AFTER this frame — errorWidget builds mid-build,
          // and setState() during build throws.
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted && !_failed) setState(() => _failed = true);
          });
          return _fallback(broken: true);
        },
      ),
    );
  }

  // -- States --------------------------------------------------------------

  Widget _placeholder() {
    return Container(
      color: AppColors.cardBorder.withValues(alpha: 0.4),
      alignment: Alignment.center,
      // Spinner only earns its keep on larger covers; in a scrolling grid
      // full of 60px thumbnails, twenty spinners look busier than the tint.
      child: widget.height >= 80
          ? const SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.navy),
            )
          : null,
    );
  }

  Widget _fallback({bool broken = false}) {
    final initials = _initials;

    return Container(
      color: AppColors.background,
      alignment: Alignment.center,
      padding: const EdgeInsets.all(6),
      child: broken || initials == null
          ? Icon(
              broken ? Icons.broken_image_outlined : Icons.menu_book_outlined,
              color: AppColors.textSecondary,
              // Scales with the cover: a thumbnail and a detail-page
              // hero no longer share one hardcoded 24px icon.
              size: (widget.height * 0.22).clamp(16.0, 36.0).toDouble(),
            )
          : _Monogram(initials: initials, size: widget.height),
    );
  }

  /// First letters of the first two meaningful words, uppercased.
  /// Null when no usable title exists → caller falls back to the glyph.
  String? get _initials {
    final t = widget.title?.trim();
    if (t == null || t.isEmpty) return null;

    final words = t.split(RegExp(r'\s+'))
      ..removeWhere((w) => _stopwords.contains(w.toLowerCase()));
    final source = words.isEmpty ? [t] : words;

    final buf = StringBuffer();
    for (final w in source.take(2)) {
      buf.write(w[0].toUpperCase());
    }
    final out = buf.toString();
    return out.isEmpty ? null : out;
  }
}

/// Colored block with title initials. Tint is chosen by folding the title's
/// characters — stable for a given book across sessions and devices
/// (unlike String.hashCode, whose algorithm isn't contractual).
class _Monogram extends StatelessWidget {
  final String initials;
  final double size;

  const _Monogram({required this.initials, required this.size});

  @override
  Widget build(BuildContext context) {
    var hash = 0;
    for (final unit in initials.codeUnits) {
      hash = (hash * 31 + unit) & 0x7FFFFFFF;
    }
    final (bg, fg) = _BookCoverState._monoTints[hash % _BookCoverState._monoTints.length];

    return Container(
      width: double.infinity,
      height: double.infinity,
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(8)),
      alignment: Alignment.center,
      child: Text(
        initials,
        maxLines: 1,
        overflow: TextOverflow.clip,
        style: GoogleFonts.manrope(
          fontSize: (size * 0.22).clamp(14.0, 44.0).toDouble(),
          fontWeight: FontWeight.w800,
          color: fg,
          letterSpacing: 0.5,
        ),
      ),
    );
  }
}