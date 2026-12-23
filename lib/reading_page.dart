import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'lock.dart';
import 'story.dart';
import 'theme.dart';
import 'widgets.dart';

/// Ein Vers pro Bildschirm, nach oben wischen für den nächsten.
class ReadingPage extends StatefulWidget {
  const ReadingPage({super.key, required this.lock, required this.story});
  final Lock lock;
  final Story story;

  @override
  State<ReadingPage> createState() => _ReadingPageState();
}

class _ReadingPageState extends State<ReadingPage> {
  late final PageController _pages;
  late final AppLifecycleListener _life;
  late final Timer _timer;
  final _clock = ReadingClock();
  final _waiting = ValueNotifier(false);
  bool _visible = true;

  List<Verse> get _verses => widget.story.verses;

  @override
  void initState() {
    super.initState();
    final start = widget.lock.value.position.clamp(0, _verses.length - 1);
    _pages = PageController(initialPage: start);
    _clock.show(_verses[start].text);
    _life = AppLifecycleListener(onStateChange: (s) => _visible = s == AppLifecycleState.resumed);
    _timer = Timer.periodic(const Duration(seconds: 1), (_) => _second());
  }

  void _second() {
    if (!_visible || !mounted || ModalRoute.of(context)?.isCurrent == false) return;
    if (_clock.tick()) widget.lock.read(1);
    _waiting.value = _clock.waiting;
  }

  void _turned(int page) {
    if (page < _verses.length) {
      _clock.show(_verses[page].text);
      widget.lock.savePosition(page);
    } else {
      _clock.show('');
    }
    _waiting.value = false;
  }

  @override
  void dispose() {
    _timer.cancel();
    _life.dispose();
    _pages.dispose();
    _waiting.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.light,
        child: Scaffold(
          backgroundColor: MannaColors.night,
          body: ValueListenableBuilder(
            valueListenable: widget.lock,
            builder: (context, info, _) => LayoutBuilder(
              builder: (context, box) {
                final scene = (box.maxHeight * .24).clamp(120.0, 220.0);
                return Stack(
                  children: [
                    Positioned(left: 0, right: 0, bottom: 0, height: scene, child: NightScene(still: info.powerSave)),
                    Positioned.fill(
                      bottom: scene,
                      child: PageView.builder(
                        controller: _pages,
                        scrollDirection: Axis.vertical,
                        itemCount: _verses.length + 1,
                        onPageChanged: _turned,
                        itemBuilder: (context, i) => i < _verses.length ? _verse(_verses[i]) : _end(),
                      ),
                    ),
                    Ribbon(progress: info.progress),
                    Positioned(
                      left: 4,
                      top: MediaQuery.viewPaddingOf(context).top + 4,
                      child: IconButton(
                        icon: const Icon(Icons.close, color: Colors.white),
                        tooltip: 'Schliessen',
                        onPressed: () => Navigator.pop(context),
                      ),
                    ),
                    Positioned(
                      left: 24,
                      right: 60,
                      bottom: MediaQuery.viewPaddingOf(context).bottom + 20,
                      child: info.free && info.enabled ? _done(info) : _hint(info),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      );

  Widget _verse(Verse v) => SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 56, 64, 16),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (v.first) ...[
                Text(
                  'Teil ${v.part + 1}: ${widget.story.parts[v.part]}',
                  style: sans(16, color: const Color(0xFFD9DAF2)),
                ),
                const SizedBox(height: 16),
              ],
              Flexible(child: FittedVerse(v.text)),
              const SizedBox(height: 16),
              Text(widget.story.reference(v), style: sans(15, color: const Color(0xFFD9DAF2))),
            ],
          ),
        ),
      );

  Widget _end() => Padding(
        padding: const EdgeInsets.fromLTRB(24, 56, 64, 16),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Du hast ${widget.story.title} ganz gelesen', style: serif(28, color: Colors.white)),
            const SizedBox(height: 20),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: Colors.white, foregroundColor: MannaColors.ink),
              onPressed: () => _pages.jumpToPage(0),
              child: const Text('Von vorne lesen'),
            ),
          ],
        ),
      );

  Widget _done(LockInfo info) => FilledButton(
        style: FilledButton.styleFrom(backgroundColor: Colors.white, foregroundColor: MannaColors.ink),
        onPressed: () {
          final app = info.blockedApp;
          Navigator.pop(context);
          if (app != null) widget.lock.openBlocked();
        },
        child: Text(info.blockedApp == null ? 'Fertig für jetzt' : '${info.blockedApp} öffnen'),
      );

  Widget _hint(LockInfo info) => ValueListenableBuilder(
        valueListenable: _waiting,
        builder: (context, waiting, _) => waiting
            ? DecoratedBox(
                decoration: BoxDecoration(color: MannaColors.ink, borderRadius: BorderRadius.circular(10)),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  child: Text('Die Zeit läuft weiter, sobald du wischst', style: sans(15, color: Colors.white)),
                ),
              )
            : const SizedBox.shrink(),
      );
}

/// Schreibt den Vers so gross, wie er in den Platz passt.
class FittedVerse extends StatelessWidget {
  const FittedVerse(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, box) {
          final scaler = MediaQuery.textScalerOf(context);
          // Genau so messen, wie Text unten zeichnet (samt geerbtem Stil).
          final base = DefaultTextStyle.of(context).style;
          var size = 30.0;
          while (scaler.scale(size) > 13) {
            final p = TextPainter(
              text: TextSpan(text: text, style: base.merge(serif(size, height: 1.42))),
              textDirection: TextDirection.ltr,
              textScaler: scaler,
            )..layout(maxWidth: box.maxWidth);
            final fits = p.height <= box.maxHeight;
            p.dispose();
            if (fits) break;
            size -= 1;
          }
          return SingleChildScrollView(
            physics: const NeverScrollableScrollPhysics(),
            child: Text(text, style: serif(size, color: Colors.white, height: 1.42)),
          );
        },
      );
}
