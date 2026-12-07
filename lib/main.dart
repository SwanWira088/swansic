import 'dart:async';
import 'dart:math' as math;
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:just_audio/just_audio.dart';
import 'package:just_audio_background/just_audio_background.dart';
import 'music.dart';

const ink = Color(0xff09090d),
    purple = Color(0xff6838a0),
    wine = Color(0xff6b2d3a),
    lilac = Color(0xffd5b9ff),
    muted = Color(0xffb8aebf);
const white = Color(0xfff9f4ff);
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await JustAudioBackground.init(
    androidNotificationChannelId: 'com.swan.swansic.playback',
    androidNotificationChannelName: 'SWANSIC Music',
    androidNotificationOngoing: true,
  );
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
      systemNavigationBarColor: ink,
      systemNavigationBarIconBrightness: Brightness.light,
    ),
  );
  runApp(const Swansic());
}

class Swansic extends StatelessWidget {
  const Swansic({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false,
    title: 'SWANSIC',
    theme: ThemeData(
      brightness: Brightness.dark,
      scaffoldBackgroundColor: ink,
      colorScheme: ColorScheme.fromSeed(
        seedColor: purple,
        brightness: Brightness.dark,
        surface: const Color(0xff1b1422),
      ),
      useMaterial3: true,
      fontFamily: 'sans-serif',
      textTheme: const TextTheme(
        bodyMedium: TextStyle(color: white),
        bodySmall: TextStyle(color: muted),
      ),
    ),
    home: const MusicShell(),
  );
}

class Glass extends StatelessWidget {
  const Glass({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.radius = 24,
    this.tint = Colors.white,
  });
  final Widget child;
  final EdgeInsetsGeometry padding;
  final double radius;
  final Color tint;
  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(radius),
      boxShadow: [
        BoxShadow(
          color: Colors.black.withValues(alpha: .35),
          blurRadius: 22,
          offset: const Offset(0, 10),
        ),
      ],
    ),
    child: ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
        child: Container(
          padding: padding,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(radius),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                tint.withValues(alpha: .19),
                tint.withValues(alpha: .045),
                wine.withValues(alpha: .13),
              ],
            ),
            border: Border.all(color: Colors.white.withValues(alpha: .19)),
          ),
          child: child,
        ),
      ),
    ),
  );
}

class Reveal extends StatelessWidget {
  const Reveal({super.key, required this.child, this.delay = 0});
  final Widget child;
  final int delay;
  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: 0, end: 1),
    duration: Duration(
      milliseconds: MediaQuery.disableAnimationsOf(context) ? 0 : 420 + delay,
    ),
    curve: Curves.easeOutCubic,
    builder: (context, v, child) => Opacity(
      opacity: v,
      child: Transform.translate(
        offset: Offset(0, 14 * (1 - v)),
        child: ImageFiltered(
          imageFilter: ImageFilter.blur(
            sigmaX: 3 * (1 - v),
            sigmaY: 3 * (1 - v),
          ),
          enabled: v < .98,
          child: child,
        ),
      ),
    ),
    child: child,
  );
}

class Atmosphere extends StatefulWidget {
  const Atmosphere({super.key, this.playing = false});
  final bool playing;
  @override
  State<Atmosphere> createState() => _AtmosphereState();
}

class _AtmosphereState extends State<Atmosphere>
    with SingleTickerProviderStateMixin {
  late final AnimationController motion = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 15),
  );
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      motion.stop();
    } else if (!motion.isAnimating) {
      motion.repeat();
    }
  }

  @override
  void dispose() {
    motion.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: AnimatedBuilder(
      animation: motion,
      builder: (context, _) => CustomPaint(
        painter: AtmospherePainter(motion.value, widget.playing),
        size: Size.infinite,
      ),
    ),
  );
}

class AtmospherePainter extends CustomPainter {
  AtmospherePainter(this.phase, this.playing);
  final double phase;
  final bool playing;
  @override
  void paint(Canvas c, Size s) {
    c.drawRect(Offset.zero & s, Paint()..color = ink);
    final a = phase * math.pi * 2;
    void glow(Offset o, double r, Color color) {
      c.drawCircle(
        o,
        r,
        Paint()
          ..shader = RadialGradient(
            colors: [color.withValues(alpha: .56), color.withValues(alpha: 0)],
          ).createShader(Rect.fromCircle(center: o, radius: r)),
      );
    }

    glow(
      Offset(s.width * (.18 + .14 * math.sin(a)), s.height * .16),
      s.width * .85,
      purple,
    );
    glow(
      Offset(s.width * (.86 + .13 * math.cos(a)), s.height * .65),
      s.width * .8,
      wine,
    );
    glow(
      Offset(s.width * .55, s.height * .98),
      s.width * .7,
      purple.withValues(alpha: playing ? 1 : .55),
    );
  }

  @override
  bool shouldRepaint(covariant AtmospherePainter old) =>
      old.phase != phase || old.playing != playing;
}

class Cover extends StatelessWidget {
  const Cover({super.key, required this.track, this.radius = 16});
  final Track? track;
  final double radius;
  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(radius),
    child: track != null && track!.art.startsWith('https://')
        ? Image.network(
            track!.art,
            fit: BoxFit.cover,
            errorBuilder: (_, __, ___) => fallback(),
            loadingBuilder: (context, child, progress) =>
                progress == null ? child : fallback(),
          )
        : fallback(),
  );
  Widget fallback() => Container(
    decoration: const BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [purple, ink, wine],
      ),
    ),
    child: const Center(
      child: Icon(Icons.album_outlined, color: lilac, size: 38),
    ),
  );
}

String stamp(Duration d) {
  final n = d.inSeconds;
  return '${n ~/ 60}:${(n % 60).toString().padLeft(2, '0')}';
}

class MusicShell extends StatefulWidget {
  const MusicShell({super.key});
  @override
  State<MusicShell> createState() => _MusicShellState();
}

class _MusicShellState extends State<MusicShell> {
  final music = Music();
  final search = TextEditingController();
  Timer? debounce;
  int tab = 0;
  @override
  void initState() {
    super.initState();
    unawaited(music.init());
  }

  @override
  void dispose() {
    debounce?.cancel();
    search.dispose();
    music.dispose();
    super.dispose();
  }

  void selectTab(int n) {
    setState(() => tab = n);
  }

  void openPlayer() {
    if (music.current == null) return;
    Navigator.of(context).push(
      PageRouteBuilder(
        pageBuilder: (_, __, ___) =>
            PlayerScreen(music: music, onPlaylist: addToPlaylist),
        transitionsBuilder: (_, a, __, child) => FadeTransition(
          opacity: a,
          child: SlideTransition(
            position: Tween(
              begin: const Offset(0, .08),
              end: Offset.zero,
            ).animate(CurvedAnimation(parent: a, curve: Curves.easeOutCubic)),
            child: child,
          ),
        ),
      ),
    );
  }

  Future<void> createPlaylist() async {
    final input = TextEditingController();
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Playlist baru'),
        content: TextField(
          controller: input,
          autofocus: true,
          maxLength: 40,
          decoration: const InputDecoration(hintText: 'Nama playlist'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, input.text),
            child: const Text('Buat'),
          ),
        ],
      ),
    );
    Future<void>.delayed(const Duration(milliseconds: 350), input.dispose);
    if (name != null) music.createPlaylist(name);
  }

  Future<void> addToPlaylist(Track t) async {
    if (music.playlists.isEmpty) {
      await createPlaylist();
      if (!mounted || music.playlists.isEmpty) return;
    }
    if (!mounted) return;
    final name = await showModalBottomSheet<String>(
      context: context,
      builder: (ctx) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            const Padding(
              padding: EdgeInsets.all(20),
              child: Text(
                'Tambahkan ke playlist',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
              ),
            ),
            for (final key in music.playlists.keys)
              ListTile(
                leading: const Icon(Icons.queue_music),
                title: Text(key),
                onTap: () => Navigator.pop(ctx, key),
              ),
          ],
        ),
      ),
    );
    if (name != null) {
      music.addToPlaylist(name, t);
      if (mounted)
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Disimpan ke $name')));
    }
  }

  void showCollection(
    String title,
    List<Track> Function() tracks, {
    String? playlist,
  }) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => Scaffold(
          appBar: AppBar(title: Text(title)),
          body: ListenableBuilder(
            listenable: music,
            builder: (context, _) => Stack(
              children: [
                const Positioned.fill(child: Atmosphere()),
                ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    if (tracks().isEmpty) const Text('Belum ada lagu.'),
                    for (final t in tracks())
                      trackRow(t, tracks(), playlist: playlist),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget heading(String title, String desc) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        title,
        style: const TextStyle(
          fontSize: 27,
          fontWeight: FontWeight.w700,
          letterSpacing: -.8,
        ),
      ),
      const SizedBox(height: 4),
      Text(desc, style: const TextStyle(color: muted, fontSize: 13)),
    ],
  );
  Widget notice(String text, {VoidCallback? retry}) => Glass(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Icon(Icons.info_outline, color: lilac),
        const SizedBox(height: 8),
        Text(text),
        if (retry != null)
          TextButton(onPressed: retry, child: const Text('Coba lagi')),
      ],
    ),
  );
  Widget trackRow(Track t, List<Track> list, {String? playlist}) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Material(
      color: Colors.white.withValues(alpha: .045),
      borderRadius: BorderRadius.circular(17),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => music.play(t, list),
        child: Padding(
          padding: const EdgeInsets.all(9),
          child: Row(
            children: [
              SizedBox(
                width: 54,
                height: 54,
                child: Cover(track: t, radius: 12),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      t.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        color: music.current?.id == t.id ? lilac : white,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      t.artist,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: muted, fontSize: 12),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Favorit',
                onPressed: () => music.favorite(t),
                icon: Icon(
                  music.liked(t) ? Icons.favorite : Icons.favorite_border,
                  color: music.liked(t) ? lilac : muted,
                  size: 20,
                ),
              ),
              PopupMenuButton<String>(
                onSelected: (value) {
                  if (value == 'add') addToPlaylist(t);
                  if (value == 'remove' && playlist != null)
                    music.removeFromPlaylist(playlist, t);
                },
                itemBuilder: (_) => [
                  const PopupMenuItem(
                    value: 'add',
                    child: Text('Tambahkan ke playlist'),
                  ),
                  if (playlist != null)
                    const PopupMenuItem(
                      value: 'remove',
                      child: Text('Hapus dari playlist'),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    ),
  );
  Widget home() {
    final tracks = music.trending;
    return RefreshIndicator(
      onRefresh: music.loadTrending,
      child: ListView(
        key: const PageStorageKey('home'),
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
        children: [
          Reveal(
            child: Glass(
              tint: purple,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'THE ART OF LISTENING',
                    style: TextStyle(
                      color: lilac,
                      fontSize: 10,
                      letterSpacing: 3,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 14),
                  const Text(
                    'Sound beyond\nthe ordinary.',
                    style: TextStyle(
                      fontSize: 34,
                      height: 1.05,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -1.8,
                    ),
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'Temukan suara baru. Nikmati setiap momen.',
                    style: TextStyle(color: muted),
                  ),
                  const SizedBox(height: 20),
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: lilac,
                      foregroundColor: ink,
                    ),
                    onPressed: () => selectTab(1),
                    icon: const Icon(Icons.search),
                    label: const Text('Jelajahi musik'),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 28),
          heading(
            'On rotation',
            'Trending di Audius · katalog musik independen',
          ),
          const SizedBox(height: 15),
          if (music.loading && tracks.isEmpty)
            const Center(
              child: Padding(
                padding: EdgeInsets.all(32),
                child: CircularProgressIndicator(),
              ),
            ),
          if (music.error != null)
            notice(music.error!, retry: music.loadTrending),
          if (!music.loading && music.error == null && tracks.isEmpty)
            notice(
              'Belum ada lagu publik yang tersedia.',
              retry: music.loadTrending,
            ),
          if (tracks.isNotEmpty)
            SizedBox(
              height: 208,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: math.min(8, tracks.length),
                separatorBuilder: (_, __) => const SizedBox(width: 12),
                itemBuilder: (context, i) {
                  final t = tracks[i];
                  return Reveal(
                    delay: i * 50,
                    child: SizedBox(
                      width: 154,
                      child: InkWell(
                        borderRadius: BorderRadius.circular(22),
                        onTap: () => music.play(t, tracks),
                        child: Glass(
                          padding: const EdgeInsets.all(9),
                          radius: 22,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              SizedBox(
                                height: 130,
                                width: 136,
                                child: Cover(track: t),
                              ),
                              const SizedBox(height: 10),
                              Text(
                                t.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              Text(
                                t.artist,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: muted,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          if (tracks.isNotEmpty) ...[
            const SizedBox(height: 24),
            heading('Discover', 'Putar lagu langsung dari daftar'),
            const SizedBox(height: 12),
            for (final t in tracks.skip(math.min(8, tracks.length)))
              trackRow(t, tracks),
          ],
          const SizedBox(height: 10),
          const Text(
            'Music catalog powered by Audius. Ketersediaan lagu mengikuti izin kreator.',
            style: TextStyle(color: muted, fontSize: 11),
          ),
        ],
      ),
    );
  }

  Widget searchPage() => ListView(
    key: const PageStorageKey('search'),
    padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
    children: [
      Reveal(child: heading('Search', 'Cari judul lagu atau nama artis')),
      const SizedBox(height: 16),
      Glass(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
        child: TextField(
          controller: search,
          textInputAction: TextInputAction.search,
          onChanged: (q) {
            debounce?.cancel();
            debounce = Timer(
              const Duration(milliseconds: 450),
              () => music.search(q),
            );
            setState(() {});
          },
          onSubmitted: (q) {
            debounce?.cancel();
            music.search(q);
          },
          decoration: InputDecoration(
            border: InputBorder.none,
            hintText: 'What do you want to hear?',
            prefixIcon: const Icon(Icons.search, color: lilac),
            suffixIcon: search.text.isEmpty
                ? null
                : IconButton(
                    onPressed: () {
                      debounce?.cancel();
                      search.clear();
                      music.search('');
                      setState(() {});
                    },
                    icon: const Icon(Icons.close),
                  ),
          ),
        ),
      ),
      const SizedBox(height: 20),
      if (search.text.isEmpty) ...[
        const Text(
          'Explore genres',
          style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final g in [
              'Lo-fi',
              'Jazz',
              'Electronic',
              'Pop',
              'Hip Hop',
              'Ambient',
              'Indie',
              'Rock',
            ])
              ActionChip(
                label: Text(g),
                onPressed: () {
                  search.text = g;
                  music.search(g);
                  setState(() {});
                },
              ),
          ],
        ),
      ],
      if (music.searching) const Center(child: CircularProgressIndicator()),
      if (music.searchError != null)
        notice(music.searchError!, retry: () => music.search(search.text)),
      if (search.text.isNotEmpty &&
          !music.searching &&
          music.searchError == null &&
          music.results.isEmpty)
        const Text(
          'Tidak ada hasil. Coba kata kunci lain.',
          style: TextStyle(color: muted),
        ),
      for (final t in music.results) trackRow(t, music.results),
    ],
  );
  Widget library() => ListView(
    key: const PageStorageKey('library'),
    padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
    children: [
      Reveal(child: heading('Your library', 'Koleksi musik yang kamu simpan')),
      const SizedBox(height: 18),
      Glass(
        child: Column(
          children: [
            ListTile(
              leading: const Icon(Icons.favorite, color: lilac),
              title: const Text('Liked songs'),
              subtitle: Text('${music.favorites.length} lagu'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => showCollection('Liked songs', () => music.favorites),
            ),
            const Divider(height: 1),
            ListTile(
              leading: const Icon(Icons.history, color: lilac),
              title: const Text('Recently played'),
              subtitle: Text('${music.history.length} lagu'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () =>
                  showCollection('Recently played', () => music.history),
            ),
          ],
        ),
      ),
      const SizedBox(height: 24),
      Row(
        children: [
          const Expanded(
            child: Text(
              'Playlists',
              style: TextStyle(fontSize: 23, fontWeight: FontWeight.bold),
            ),
          ),
          IconButton(
            onPressed: createPlaylist,
            tooltip: 'Playlist baru',
            icon: const Icon(Icons.add_circle_outline, color: lilac),
          ),
        ],
      ),
      const SizedBox(height: 10),
      if (music.playlists.isEmpty)
        notice('Buat playlist pertamamu dengan tombol +.'),
      for (final entry in music.playlists.entries)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Glass(
            padding: const EdgeInsets.all(7),
            child: ListTile(
              leading: const Icon(Icons.queue_music, color: lilac),
              title: Text(entry.key),
              subtitle: Text('${entry.value.length} lagu'),
              onTap: () => showCollection(
                entry.key,
                () => music.playlists[entry.key] ?? [],
                playlist: entry.key,
              ),
              trailing: IconButton(
                tooltip: 'Hapus playlist',
                icon: const Icon(Icons.delete_outline),
                onPressed: () async {
                  final yes = await showDialog<bool>(
                    context: context,
                    builder: (ctx) => AlertDialog(
                      title: Text('Hapus ${entry.key}?'),
                      content: const Text('Playlist lokal ini akan dihapus.'),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(ctx, false),
                          child: const Text('Batal'),
                        ),
                        TextButton(
                          onPressed: () => Navigator.pop(ctx, true),
                          child: const Text('Hapus'),
                        ),
                      ],
                    ),
                  );
                  if (yes == true) music.deletePlaylist(entry.key);
                },
              ),
            ),
          ),
        ),
    ],
  );
  Widget mini() => Padding(
    padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
    child: Glass(
      radius: 20,
      padding: const EdgeInsets.all(8),
      tint: purple,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Expanded(
                child: InkWell(
                  onTap: openPlayer,
                  child: Row(
                    children: [
                      SizedBox(
                        width: 48,
                        height: 48,
                        child: Cover(track: music.current, radius: 10),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              music.current!.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            Text(
                              music.current!.artist,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: muted,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              IconButton(
                onPressed: music.toggle,
                icon: Icon(
                  music.player.playing &&
                          music.player.processingState !=
                              ProcessingState.completed
                      ? Icons.pause_rounded
                      : Icons.play_arrow_rounded,
                ),
              ),
              IconButton(
                onPressed: music.player.hasNext ? music.next : null,
                icon: const Icon(Icons.skip_next_rounded),
              ),
            ],
          ),
          const SizedBox(height: 5),
          StreamBuilder<Duration>(
            stream: music.player.positionStream,
            builder: (_, s) {
              final max = music.player.duration?.inMilliseconds ?? 0;
              return LinearProgressIndicator(
                minHeight: 2,
                value: max > 0
                    ? ((s.data?.inMilliseconds ?? 0) / max)
                          .clamp(0.0, 1.0)
                          .toDouble()
                    : 0,
                color: lilac,
                backgroundColor: Colors.white12,
              );
            },
          ),
        ],
      ),
    ),
  );
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: music,
    builder: (context, _) => Scaffold(
      body: Stack(
        children: [
          Positioned.fill(child: Atmosphere(playing: music.player.playing)),
          SafeArea(
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(22, 12, 22, 4),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.graphic_eq_rounded,
                        color: lilac,
                        size: 29,
                      ),
                      const SizedBox(width: 9),
                      const Text(
                        'SWANSIC',
                        style: TextStyle(
                          fontSize: 23,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 3,
                        ),
                      ),
                      const Spacer(),
                      const Text(
                        'V.01',
                        style: TextStyle(
                          color: muted,
                          fontSize: 11,
                          letterSpacing: 2,
                        ),
                      ),
                      const SizedBox(width: 8),
                      IconButton(
                        tooltip: 'Tentang SWANSIC',
                        onPressed: () => showAboutDialog(
                          context: context,
                          applicationName: 'SWANSIC',
                          applicationVersion: '0.1.0',
                          applicationLegalese:
                              'Music source: Audius. Streaming publik sesuai ketersediaan dan izin kreator. Tidak ada iklan tambahan dari SWANSIC.',
                        ),
                        icon: const Icon(
                          Icons.info_outline,
                          size: 21,
                          color: muted,
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: AnimatedSwitcher(
                    duration: Duration(
                      milliseconds: MediaQuery.disableAnimationsOf(context)
                          ? 0
                          : 280,
                    ),
                    child: KeyedSubtree(
                      key: ValueKey(tab),
                      child: switch (tab) {
                        0 => home(),
                        1 => searchPage(),
                        _ => library(),
                      },
                    ),
                  ),
                ),
                if (music.playbackError != null)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            music.playbackError!,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Color(0xffffb4bf),
                              fontSize: 11,
                            ),
                          ),
                        ),
                        IconButton(
                          onPressed: () {
                            music.playbackError = null;
                            music.refresh();
                          },
                          icon: const Icon(Icons.close, size: 16),
                        ),
                      ],
                    ),
                  ),
                if (music.current != null) mini(),
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
                  child: Glass(
                    radius: 30,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 5,
                    ),
                    child: Row(
                      children: [
                        for (final (i, icon, label) in [
                          (0, Icons.home_rounded, 'Home'),
                          (1, Icons.search_rounded, 'Search'),
                          (2, Icons.library_music_rounded, 'Library'),
                        ])
                          Expanded(
                            child: InkWell(
                              borderRadius: BorderRadius.circular(24),
                              onTap: () => selectTab(i),
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 220),
                                padding: const EdgeInsets.symmetric(
                                  vertical: 9,
                                ),
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(24),
                                  color: tab == i
                                      ? purple.withValues(alpha: .40)
                                      : Colors.transparent,
                                ),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(icon, color: tab == i ? lilac : muted),
                                    const SizedBox(height: 3),
                                    Text(
                                      label,
                                      style: TextStyle(
                                        fontSize: 11,
                                        color: tab == i ? white : muted,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

class PlayerScreen extends StatelessWidget {
  const PlayerScreen({
    super.key,
    required this.music,
    required this.onPlaylist,
  });
  final Music music;
  final Future<void> Function(Track) onPlaylist;
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: music,
    builder: (context, _) {
      final t = music.current;
      return Scaffold(
        body: Stack(
          children: [
            Positioned.fill(child: Atmosphere(playing: music.player.playing)),
            if (t != null)
              Positioned.fill(
                child: Opacity(
                  opacity: .23,
                  child: ImageFiltered(
                    imageFilter: ImageFilter.blur(sigmaX: 65, sigmaY: 65),
                    child: Cover(track: t, radius: 0),
                  ),
                ),
              ),
            SafeArea(
              child: LayoutBuilder(
                builder: (context, limits) => SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      minHeight: math.max(0.0, limits.maxHeight - 32),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            IconButton(
                              onPressed: () => Navigator.pop(context),
                              icon: const Icon(
                                Icons.keyboard_arrow_down_rounded,
                                size: 32,
                              ),
                            ),
                            const Expanded(
                              child: Text(
                                'NOW PLAYING',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  letterSpacing: 3,
                                  fontSize: 11,
                                  color: lilac,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                            IconButton(
                              onPressed: t == null ? null : () => onPlaylist(t),
                              icon: const Icon(Icons.playlist_add_rounded),
                              tooltip: 'Tambahkan ke playlist',
                            ),
                          ],
                        ),
                        const SizedBox(height: 22),
                        Reveal(
                          child: Glass(
                            radius: 32,
                            padding: const EdgeInsets.all(10),
                            tint: purple,
                            child: AspectRatio(
                              aspectRatio: 1,
                              child: AnimatedSwitcher(
                                duration: const Duration(milliseconds: 350),
                                child: SizedBox.expand(
                                  key: ValueKey(t?.id),
                                  child: Cover(track: t, radius: 24),
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 24),
                        Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    t?.title ?? 'No track',
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 26,
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: -.6,
                                    ),
                                  ),
                                  const SizedBox(height: 5),
                                  Text(
                                    t?.artist ?? '',
                                    style: const TextStyle(
                                      color: muted,
                                      fontSize: 16,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            IconButton(
                              onPressed: t == null
                                  ? null
                                  : () => music.favorite(t),
                              icon: Icon(
                                t != null && music.liked(t)
                                    ? Icons.favorite_rounded
                                    : Icons.favorite_border_rounded,
                                color: lilac,
                                size: 29,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        StreamBuilder<Duration?>(
                          stream: music.player.durationStream,
                          builder: (_, durationSnap) => StreamBuilder<Duration>(
                            stream: music.player.positionStream,
                            builder: (_, posSnap) {
                              final total =
                                  durationSnap.data ??
                                  Duration(seconds: t?.seconds ?? 0);
                              final position = posSnap.data ?? Duration.zero;
                              final max = math
                                  .max(1, total.inMilliseconds)
                                  .toDouble();
                              return Column(
                                children: [
                                  SliderTheme(
                                    data: SliderTheme.of(context).copyWith(
                                      activeTrackColor: lilac,
                                      inactiveTrackColor: Colors.white24,
                                      thumbColor: white,
                                      trackHeight: 4,
                                      thumbShape: const RoundSliderThumbShape(
                                        enabledThumbRadius: 6,
                                      ),
                                    ),
                                    child: Slider(
                                      min: 0,
                                      max: max,
                                      value: position.inMilliseconds
                                          .clamp(0, max)
                                          .toDouble(),
                                      onChanged: total.inMilliseconds <= 0
                                          ? null
                                          : (v) => music.player.seek(
                                              Duration(milliseconds: v.round()),
                                            ),
                                    ),
                                  ),
                                  Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      Text(
                                        stamp(position),
                                        style: const TextStyle(
                                          color: muted,
                                          fontSize: 12,
                                        ),
                                      ),
                                      Text(
                                        stamp(total),
                                        style: const TextStyle(
                                          color: muted,
                                          fontSize: 12,
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              );
                            },
                          ),
                        ),
                        const SizedBox(height: 14),
                        Glass(
                          tint: purple,
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                IconButton(
                                  tooltip: 'Shuffle',
                                  onPressed: music.shuffle,
                                  icon: Icon(
                                    Icons.shuffle,
                                    color: music.player.shuffleModeEnabled
                                        ? lilac
                                        : muted,
                                  ),
                                ),
                                IconButton(
                                  tooltip: 'Previous',
                                  onPressed: music.previous,
                                  icon: const Icon(
                                    Icons.skip_previous_rounded,
                                    size: 31,
                                  ),
                                ),
                                FilledButton(
                                  onPressed: music.changing
                                      ? null
                                      : music.toggle,
                                  style: FilledButton.styleFrom(
                                    backgroundColor: lilac,
                                    foregroundColor: ink,
                                    shape: const CircleBorder(),
                                    minimumSize: const Size(70, 70),
                                    padding: EdgeInsets.zero,
                                  ),
                                  child:
                                      music.changing ||
                                          music.player.processingState ==
                                              ProcessingState.buffering ||
                                          music.player.processingState ==
                                              ProcessingState.loading
                                      ? const SizedBox(
                                          width: 24,
                                          height: 24,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                          ),
                                        )
                                      : Icon(
                                          music.player.playing &&
                                                  music
                                                          .player
                                                          .processingState !=
                                                      ProcessingState.completed
                                              ? Icons.pause_rounded
                                              : Icons.play_arrow_rounded,
                                          size: 38,
                                        ),
                                ),
                                IconButton(
                                  tooltip: 'Next',
                                  onPressed: music.player.hasNext
                                      ? music.next
                                      : null,
                                  icon: const Icon(
                                    Icons.skip_next_rounded,
                                    size: 31,
                                  ),
                                ),
                                IconButton(
                                  tooltip: 'Repeat',
                                  onPressed: music.repeat,
                                  icon: Icon(
                                    music.player.loopMode == LoopMode.one
                                        ? Icons.repeat_one
                                        : Icons.repeat,
                                    color: music.player.loopMode == LoopMode.off
                                        ? muted
                                        : lilac,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),
                        if (music.playbackError != null)
                          Text(
                            music.playbackError!,
                            style: const TextStyle(
                              color: Color(0xffffb4bf),
                              fontSize: 12,
                            ),
                          ),
                        TextButton.icon(
                          onPressed: () => showModalBottomSheet(
                            context: context,
                            builder: (ctx) => SafeArea(
                              child: ListView(
                                shrinkWrap: true,
                                children: [
                                  const Padding(
                                    padding: EdgeInsets.all(20),
                                    child: Text(
                                      'Up next',
                                      style: TextStyle(
                                        fontSize: 21,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                                  for (final (i, track) in music.queue.indexed)
                                    ListTile(
                                      leading: SizedBox(
                                        width: 42,
                                        height: 42,
                                        child: Cover(track: track, radius: 9),
                                      ),
                                      title: Text(
                                        track.title,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                      subtitle: Text(
                                        track.artist,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                      trailing: music.current?.id == track.id
                                          ? const Icon(
                                              Icons.graphic_eq,
                                              color: lilac,
                                            )
                                          : null,
                                      onTap: () async {
                                        Navigator.pop(ctx);
                                        await music.player.seek(
                                          Duration.zero,
                                          index: i,
                                        );
                                        if (!music.player.playing)
                                          await music.toggle();
                                      },
                                    ),
                                ],
                              ),
                            ),
                          ),
                          icon: const Icon(Icons.queue_music),
                          label: const Text('Up next'),
                        ),
                        const Text(
                          'STREAMING VIA AUDIUS',
                          style: TextStyle(
                            color: muted,
                            fontSize: 10,
                            letterSpacing: 2,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    },
  );
}
