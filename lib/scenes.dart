import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'bible.dart';
import 'lock.dart';
import 'story.dart';

/// Wie sich ein Teil bewegt. Alles sehr langsam und klein.
enum Move { none, glow, sway, bob, drift }

enum Land { dunes, hills, sea, peaks, plain }

/// Eine Farbfläche. [path] ist SVG-Pfad (M L H V C Q T Z, gross und klein) oder
/// «O x y r» für Kreise. Nullpunkt ist die Mitte am Boden, 170 = Höhe der Szene.
class Shape {
  const Shape(this.color, this.path, [this.move = Move.none]);
  final int color;
  final String path;
  final Move move;

  static final _cache = <String, Path>{};
  Path get outline => _cache[path] ??= parsePath(path);
}

/// Eine Landschaft. Auf [sky] steht beim Lesen weisse Schrift, der Himmel
/// muss also dunkel genug sein (ein Test prüft es).
class Scene {
  const Scene(this.sky, this.far, this.near, this.land, this.motif,
      {this.stars = false, this.sun, this.sunColor = 0xFFFFC9A8, this.cloud, this.x = .64, this.behind = const []});
  final int sky;
  final int far;
  final int near;
  final Land land;
  final List<Shape> motif;
  final bool stars;

  /// Sonne oder Mond: Lage in Anteilen und Radius.
  final (double, double, double)? sun;
  final int sunColor;
  final int? cloud;

  /// Wo das Motiv steht, in Anteilen der Breite.
  final double x;

  /// Was hinter der Landschaft steht, z. B. der Regenbogen.
  final List<Shape> behind;
}

Path parsePath(String s) {
  final p = Path();
  final t = RegExp(r'[A-Za-z]|-?\d*\.?\d+').allMatches(s).map((m) => m[0]!).toList();
  var i = 0, x = 0.0, y = 0.0, sx = 0.0, sy = 0.0, qx = 0.0, qy = 0.0, c = 'M';
  var smooth = false;
  double n() => double.parse(t[i++]);
  while (i < t.length) {
    if (RegExp('[A-Za-z]').hasMatch(t[i])) c = t[i++];
    final wasSmooth = smooth;
    smooth = 'QT'.contains(c.toUpperCase());
    final rel = c == c.toLowerCase();
    final ox = rel ? x : 0.0, oy = rel ? y : 0.0;
    switch (c.toUpperCase()) {
      case 'M':
        p.moveTo(x = sx = ox + n(), y = sy = oy + n());
        c = rel ? 'l' : 'L';
      case 'L':
        p.lineTo(x = ox + n(), y = oy + n());
      case 'H':
        p.lineTo(x = ox + n(), y);
      case 'V':
        p.lineTo(x, y = oy + n());
      case 'Q':
        p.quadraticBezierTo(qx = ox + n(), qy = oy + n(), x = ox + n(), y = oy + n());
      case 'T':
        qx = wasSmooth ? 2 * x - qx : x;
        qy = wasSmooth ? 2 * y - qy : y;
        p.quadraticBezierTo(qx, qy, x = ox + n(), y = oy + n());
      case 'C':
        final a = ox + n(), b = oy + n(), d = ox + n(), e = oy + n();
        p.cubicTo(a, b, d, e, x = ox + n(), y = oy + n());
      case 'O':
        p.addOval(Rect.fromCircle(center: Offset(n(), n()), radius: n()));
      case 'Z':
        p.close();
        x = sx;
        y = sy;
      default:
        throw FormatException('Unbekannt: $c', s);
    }
  }
  return p;
}

const _tent = [
  Shape(0xFFF6D58B, 'M0 -52L-34 0H34Z'),
  Shape(0xFFC98527, 'M0 -52L10 0H34Z'),
  Shape(0xFF33397E, 'M0 -31L-10 0H10Z'),
  Shape(0xFFFFDF7A, 'M0 -24L-7 0H7Z', Move.glow),
];
const _boat = [
  Shape(0xFFE9D9B0, 'M-2 -74h4v60h-4z', Move.bob),
  Shape(0xFFFFFFFF, 'M4 -72q36 22 30 50H4z', Move.bob),
  Shape(0xFFCFE0DE, 'M4 -72q13 24 6 50H4z', Move.bob),
  Shape(0xFFA3543A, 'M-42 -16h84q-6 28 -26 28h-34q-18 0 -24 -28z', Move.bob),
  Shape(0xFFCF7850, 'M-42 -16h84l-2 8h-80z', Move.bob),
];
const _flame = 'q-16 -16 -4 -34q2 8 7 10q-2 -14 8 -24q0 14 8 22q8 14 -5 26z';

/// Die Landschaften nach Kennung der Geschichte, dazu einige für die Bücher.
const scenes = <String, Scene>{
  'schoepfung': Scene(0xFF17576B, 0xFF1F7F86, 0xFF0A3A45, Land.sea, [
    Shape(0xFFFFFFFF, 'M-62 -86q10 -9 16 0q7 -9 17 -1q-10 -2 -16 6q-7 -7 -17 -5z', Move.drift),
    Shape(0xFFFFFFFF, 'M-20 -104q8 -7 13 0q5 -7 13 -1q-8 -1 -13 5q-5 -6 -13 -4z', Move.drift),
  ], sun: (.62, .56, 34), sunColor: 0xFFFFD27A),
  'eden': Scene(0xFF1E5E4A, 0xFF2F8560, 0xFF123F35, Land.hills, [
    Shape(0xFF6B3F2A, 'M-6 4q4 -30 -2 -46h16q-6 18 2 46z'),
    Shape(0xFF5DB075, 'O0 -66 28O-26 -50 20O27 -52 21', Move.sway),
    Shape(0xFF7CCB8B, 'O-8 -74 16O-30 -54 10', Move.sway),
    Shape(0xFFE0245F, 'O-22 -44 4O6 -58 4O26 -46 4O16 -78 4O-10 -80 4', Move.sway),
  ], sun: (.2, .3, 17), sunColor: 0xFFFFE2A0),
  'noah': Scene(0xFF2C5C86, 0xFF3D7FA6, 0xFF163E5E, Land.sea, [
    Shape(0xFFD9A066, 'M-30 -46h60v24h-60z', Move.bob),
    Shape(0xFF7A3F2A, 'M-38 -46L0 -64L38 -46z', Move.bob),
    Shape(0xFF3B2418, 'M-20 -38h9v9h-9zM-4 -38h9v9h-9zM12 -38h9v9h-9z', Move.bob),
    Shape(0xFFA8623C, 'M-58 -24h116q-8 34 -30 34h-56q-24 0 -30 -34z', Move.bob),
    Shape(0xFFC57F52, 'M-58 -24h116l-3 8h-110z', Move.bob),
  ], x: .5, behind: [
    Shape(0xFFE8697D, 'O0 10 122'),
    Shape(0xFFF2B84B, 'O0 10 113'),
    Shape(0xFF7CC9A0, 'O0 10 104'),
    Shape(0xFF7DB8E0, 'O0 10 95'),
    Shape(0xFF2C5C86, 'O0 10 86'),
  ]),
  'babel': Scene(0xFF8A4526, 0xFFB5673F, 0xFF4E2418, Land.plain, [
    Shape(0xFFF0C48A, 'M-46 0v-26h92v26zM-36 -26v-24h72v24zM-26 -50v-22h52v22zM-16 -72v-18h32v18z'),
    Shape(0xFFC98A55, 'M14 0v-26h32v26zM12 -26v-24h24v24zM9 -50v-22h17v22zM5 -72v-18h11v18z'),
    Shape(0xFF6E3620, 'M-36 0v-12q5 -8 10 0v12zM-14 0v-12q5 -8 10 0v12zM-26 -26v-10q4 -7 8 0v10zM-8 -26v-10q4 -7 8 0v10zM-15 -50v-9q3 -6 7 0v9z'),
  ], sun: (.22, .36, 18), cloud: 0xFFC07A54),
  'abraham': Scene(0xFF2A2A66, 0xFF4A4690, 0xFF7A5230, Land.hills, [
    Shape(0xFF3B2A22, 'M-5 4q3 -26 -8 -40l6 -3l7 12l8 -18l7 3q-12 20 -8 46z'),
    Shape(0xFF3E7A5E, 'O-18 -46 17O4 -62 22O24 -48 16', Move.sway),
    Shape(0xFF569A76, 'O-20 -52 9O0 -70 12', Move.sway),
  ], stars: true, x: .74),
  'rebekka': Scene(0xFF7A3E52, 0xFFB56A5E, 0xFFDDA35A, Land.dunes, [
    Shape(0xFF6B4028, 'M39 2q8 -34 -1 -66l6 -1q8 34 3 67z'),
    Shape(0xFF3F8C6C, 'M41 -66q-26 -14 -36 8q20 -10 36 -8zM41 -66q-8 -22 -28 -18q18 4 28 18zM41 -66q26 -14 36 8q-20 -10 -36 -8zM41 -66q10 -22 30 -16q-20 2 -30 16z', Move.sway),
    Shape(0xFF7E5A48, 'M-40 0v-22h44v22z'),
    Shape(0xFFA57B62, 'M-44 -22h52v-7h-52z'),
    Shape(0xFF5B3A2C, 'M-38 -29v-26h4v26zM-2 -29v-26h4v26zM-42 -55h48v-5h-48z'),
    Shape(0xFFF0E0C0, 'M-19 -55h2v14h-2zM-23 -41h10l-2 10h-6z'),
  ], sun: (.24, .36, 18)),
  'jakob': Scene(0xFF28346E, 0xFF45549B, 0xFF1B2350, Land.hills, [
    Shape(0xFFFFE6A3, 'M-14 0L4 -118h5L-8 0zM14 0L20 -118h5L20 0zM-9 -14h26v4h-26zM-7 -32h25v4h-25zM-4 -50h23v4h-23zM-1 -68h21v4h-21zM2 -86h19v3h-19zM4 -103h18v3h-18z', Move.glow),
    Shape(0xFF8A8FB8, 'M-46 4q-2 -18 14 -18q14 0 14 18z'),
  ], stars: true, x: .6),
  'josef': Scene(0xFF33397E, 0xFF5B55A3, 0xFFE0A43A, Land.dunes, _tent, stars: true),
  'mose': Scene(0xFF5A2A5E, 0xFF8A4470, 0xFF3A1B42, Land.peaks, [
    Shape(0xFFF2A03D, 'M-22 -4$_flame', Move.glow),
    Shape(0xFFFF7A45, 'M2 -12$_flame', Move.glow),
    Shape(0xFFF2A03D, 'M22 -4$_flame', Move.glow),
    Shape(0xFFFFE08A, 'M0 0q-12 -14 0 -30q10 16 0 30z', Move.glow),
    Shape(0xFF2B5A48, 'M-34 4q-6 -26 8 -30q4 -12 16 -4q10 -12 20 2q16 -6 18 10q12 8 4 22z'),
    Shape(0xFFFFC65C, 'O-18 -12 3O-4 -20 3O10 -10 3O20 -18 3', Move.glow),
  ]),
  'auszug': Scene(0xFF9A5030, 0xFFB5673F, 0xFFD9935C, Land.plain, [
    Shape(0xFFF6D9B0, 'M-30 30q22 -70 30 -72q8 2 30 72z'),
    Shape(0xFF9AD2D0, 'M-260 30v-140h190q34 60 14 140z', Move.sway),
    Shape(0xFF17707C, 'M-260 30v-140h178q34 60 14 140z', Move.sway),
    Shape(0xFF9AD2D0, 'M260 30v-140h-190q-34 60 -14 140z', Move.sway),
    Shape(0xFF0F5562, 'M260 30v-140h-178q-34 60 -14 140z', Move.sway),
  ], sun: (.5, .42, 17), sunColor: 0xFFFFF3DC, x: .5),
  'manna': Scene(0xFF2F6470, 0xFFC98F62, 0xFFE8C48C, Land.dunes, [
    Shape(0xFFFFFFFF, 'O-120 6 3O-96 -2 3O-78 8 3O-58 0 3O-40 8 3O50 2 3O66 10 3O84 4 3O-108 14 3O-66 16 3O-22 14 3O38 14 3O98 14 3', Move.glow),
    Shape(0xFFB5673F, 'M-14 4q-14 -24 6 -36v-8h20v8q20 12 6 36z'),
    Shape(0xFF8A4526, 'M8 4q10 -20 4 -36v-8v8q20 12 6 36z'),
    Shape(0xFFF6E3C0, 'M-12 -40h28v-5h-28z'),
  ], sun: (.24, .42, 18), sunColor: 0xFFFFE9B8),
  'gebote': Scene(0xFF3B3F55, 0xFF5D6280, 0xFF262A3D, Land.peaks, [
    Shape(0xFFD9D3C4, 'M-32 4v-44q14 -16 28 0v44z'),
    Shape(0xFFF3EEDF, 'M2 4v-44q14 -16 28 0v44z'),
    Shape(0xFF8E8A80, 'M-26 -36h16v3h-16zM-26 -28h16v3h-16zM-26 -20h16v3h-16zM-26 -12h16v3h-16zM8 -36h16v3h-16zM8 -28h16v3h-16zM8 -20h16v3h-16zM8 -12h16v3h-16z'),
  ], cloud: 0xFF7A7F9C, behind: [Shape(0xFFFFE08A, 'M-60 -128l-14 34h12l-10 30l28 -40h-13l11 -24z', Move.glow)]),
  'jericho': Scene(0xFF6E3B24, 0xFF9E5C36, 0xFF3C2016, Land.plain, [
    Shape(0xFFD9A066, 'M-84 2v-44h8v-7h10v7h10v-7h10v7h10v-7h10v7h10v-7h10v7h10v-7h10v7h10v-7h10v7h10v-7h10v7h8v44z'),
    Shape(0xFFF0C48A, 'M-94 2v-66h8v-8h9v8h8v-8h9v8h6v66zM54 2v-66h6v-8h9v8h8v-8h9v8h8v66z'),
    Shape(0xFF5B2F1C, 'M-16 2v-22q16 -20 32 0v22zM-78 -46h8v12h-8zM70 -46h8v12h-8z'),
    Shape(0xFFE0245F, 'M75 -34q3 14 -1 30h-3q3 -16 1 -30z', Move.sway),
  ], cloud: 0xFF8E5236, sun: (.2, .3, 17), x: .56),
  'gideon': Scene(0xFF1F2A55, 0xFF35427C, 0xFF121A3A, Land.hills, [
    Shape(0xFFB5673F, 'M-68 6q-12 -20 4 -28h16q16 8 4 28zM-10 0q-12 -20 4 -28h16q16 8 4 28zM46 8q-12 -20 4 -28h16q16 8 4 28z'),
    Shape(0xFFFF9A3D, 'M-60 -22$_flame M-2 -28$_flame M54 -20$_flame', Move.glow),
    Shape(0xFFFFE08A, 'M-55 -22q-9 -12 0 -24q8 12 0 24zM3 -28q-9 -12 0 -24q8 12 0 24zM59 -20q-9 -12 0 -24q8 12 0 24z', Move.glow),
  ], stars: true, x: .54),
  'simson': Scene(0xFF5A2342, 0xFF86385A, 0xFF32122A, Land.plain, [
    Shape(0xFFE8C9A8, 'M-46 0v-8h30v8zM-42 -8v-62h22v62zM-46 -70h30v-8h-30zM16 0v-8h30v8z'),
    Shape(0xFFE8C9A8, 'M20 -8l5 -62h22l-5 62zM21 -70h30v-8h-30z', Move.sway),
    Shape(0xFFC79A7C, 'M-28 -8v-62h8v62z'),
    Shape(0xFFF3DDC4, 'M-58 -78l116 -6v-12l-116 6z', Move.sway),
    Shape(0xFF86385A, 'M-34 -70l5 18l-6 10l7 20l-4 -20l6 -10l-5 -18z'),
  ], cloud: 0xFF7A3F60, x: .56),
  'rut': Scene(0xFF7D4A1C, 0xFFC98A2E, 0xFFE8B445, Land.hills, [
    Shape(0xFFF6D67A, 'M-52 8q6 -20 -10 -46q10 4 13 14q0 -14 6 -22q4 10 4 22q4 -10 13 -14q-16 26 -10 46z', Move.sway),
    Shape(0xFFF6D67A, 'M36 6q6 -20 -10 -46q10 4 13 14q0 -14 6 -22q4 10 4 22q4 -10 13 -14q-16 26 -10 46z', Move.sway),
    Shape(0xFFFFE7A0, 'M-10 14q8 -26 -13 -58q13 5 17 18q0 -18 8 -28q5 12 5 28q5 -13 17 -18q-21 32 -13 58z', Move.sway),
    Shape(0xFFA3543A, 'M-54 -10h19v5h-19zM-12 -8h25v6h-25zM34 -12h19v5h-19z'),
  ], sun: (.2, .28, 19), sunColor: 0xFFFFE7B0),
  'samuel': Scene(0xFF2B2350, 0xFF43387A, 0xFF1A1436, Land.plain, [
    Shape(0xFF6B2F57, 'M-110 4v-120h34q8 60 -4 120zM110 4v-120h-34q-8 60 4 120z', Move.sway),
    Shape(0xFFC98527, 'M-16 2h32v-6h-12v-34h-8v34h-12z'),
    Shape(0xFFE0A43A, 'M-30 -52h52l14 -5q-4 20 -28 20h-14q-20 0 -24 -15z'),
    Shape(0xFFFFB84D, 'M30 -56q-10 -12 2 -30q12 16 2 30z', Move.glow),
    Shape(0xFFFFF0B0, 'M31 -56q-5 -7 1 -16q6 9 1 16z', Move.glow),
  ], x: .5),
  'david': Scene(0xFF24563F, 0xFF3F7F55, 0xFFB08A4E, Land.hills, [
    Shape(0xFF6B4028, 'M-50 6L-26 -104l4 1L-46 7z'),
    Shape(0xFFDDE4E2, 'M-28 -100l3 -22l9 21l-6 6z'),
    Shape(0xFFC98527, 'O12 -24 32'),
    Shape(0xFFE8B445, 'O12 -24 25'),
    Shape(0xFF9A5030, 'O12 -24 9'),
    Shape(0xFFE4E8E6, 'O-84 8 5O-74 12 5O-94 13 5O-83 17 5O-72 20 5'),
  ], sun: (.2, .3, 17), sunColor: 0xFFFFE2A0),
  'salomo': Scene(0xFF4A2D6B, 0xFF6E4796, 0xFF2C1945, Land.plain, [
    Shape(0xFFF3D27A, 'M-60 -60L0 -96L60 -60z'),
    Shape(0xFFE0A43A, 'M-60 -60h120v9h-120zM-54 -51h12v44h-12zM-25 -51h12v44h-12zM13 -51h12v44h-12zM42 -51h12v44h-12zM-66 -7h132v9h-132z'),
    Shape(0xFFFFF0B0, 'M-9 -7v-30q9 -12 18 0v30z', Move.glow),
  ], stars: true, x: .56),
  'elia': Scene(0xFF454A57, 0xFF656C7D, 0xFF2B2F3A, Land.peaks, [
    Shape(0xFFFF8A3D, 'M-16 -28q-26 -26 -6 -58q3 12 11 16q-3 -24 13 -40q0 24 13 36q13 24 -8 46z', Move.glow),
    Shape(0xFFFFE08A, 'M-4 -28q-13 -16 2 -40q14 20 4 40z', Move.glow),
    Shape(0xFFB9B4A8, 'M-34 4v-15h21v15zM-11 4v-15h22v15zM13 4v-15h21v15zM-28 -13v-14h27v14zM1 -13v-14h27v14z'),
  ], cloud: 0xFF7D8496, x: .6),
  'jona': Scene(0xFF123F5C, 0xFF1D6A85, 0xFF0A2A40, Land.sea, [
    Shape(0xFF8FC4D6, 'M-70 0q-4 -44 44 -46q44 0 66 34q10 -2 14 -14q-12 -2 -16 -14q14 -2 21 8q8 -9 20 -5q-3 13 -17 16q-2 24 -22 33h-90q-16 0 -20 -12z', Move.bob),
    Shape(0xFFDDEFF3, 'M-70 0q24 12 60 4l-8 12h-32q-16 0 -20 -16z', Move.bob),
    Shape(0xFF0A2A40, 'O-46 -14 3', Move.bob),
    Shape(0xFFFFFFFF, 'M-28 -50q-2 -14 -16 -16q12 -6 17 5q5 -11 17 -5q-14 2 -14 16z', Move.glow),
  ], x: .54, sun: (.82, .22, 14), sunColor: 0xFFE8F2F5),
  'feuerofen': Scene(0xFF4A1A2A, 0xFF7A2C36, 0xFF2A0E18, Land.plain, [
    Shape(0xFF8E4A3C, 'M-62 4v-74q62 -50 124 0v74z'),
    Shape(0xFFB5674F, 'M-62 -70q62 -50 124 0v8q-62 -48 -124 0z'),
    Shape(0xFFFF8A3D, 'M-42 4v-50q42 -36 84 0v50z', Move.glow),
    Shape(0xFFFFE08A, 'M-34 4v-28q10 -8 14 -26q8 14 12 22q4 -20 14 -30q4 18 10 28q6 -6 8 -16q8 12 10 24v26z', Move.glow),
    Shape(0xFF5A1F2A, 'O-23 -23 4M-28 4v-16q5 -8 10 0v16zO-8 -24 4M-13 4v-17q5 -8 10 0v17zO8 -23 4M3 4v-16q5 -8 10 0v16z'),
    Shape(0xFFFFFFFF, 'O24 -26 5M18 4v-19q6 -9 12 0v19z', Move.glow),
  ], x: .54),
  'daniel': Scene(0xFF3A2C4E, 0xFF54416E, 0xFF1F162E, Land.plain, [
    Shape(0xFFFFF0C8, 'M-26 -170h40l40 172h-112z', Move.glow),
    Shape(0xFFE0A43A, 'M-6 2q-2 -34 34 -34q36 0 38 34z'),
    Shape(0xFFC98527, 'M62 2q18 -2 18 -22l5 -1q2 25 -18 29zO85 -24 5'),
    Shape(0xFF9A5030, 'O-6 -30 25'),
    Shape(0xFFF2BE5C, 'O-6 -28 16M-26 2v-9h28v9z'),
    Shape(0xFF3B2418, 'M-14 -31q3 4 6 0v2q-3 4 -6 0zM-3 -31q3 4 6 0v2q-3 4 -6 0zM-9 -23h7l-3.500 5z'),
  ], x: .5),
  'ester': Scene(0xFF7A2050, 0xFFA63C6C, 0xFF46102F, Land.plain, [
    Shape(0xFFE0A43A, 'M-46 -18l-10 -48l26 20L0 -80l30 34l26 -20l-10 48z'),
    Shape(0xFFF6D67A, 'M-46 -18l-10 -48l26 20L0 -80v62z'),
    Shape(0xFFFFF0B0, 'O-56 -69 5O0 -84 6O56 -69 5', Move.glow),
    Shape(0xFF7CC9C0, 'O-24 -30 4O24 -30 4'),
    Shape(0xFFFFFFFF, 'O0 -32 6'),
    Shape(0xFF5B2A78, 'M-66 6q-8 -14 4 -24h124q12 10 4 24z'),
    Shape(0xFFE0A43A, 'O-66 6 4O66 6 4'),
  ], x: .56),
  'weihnachten': Scene(0xFF1C2B5E, 0xFF33468A, 0xFF101A3E, Land.hills, [
    Shape(0xFFFFE08A, 'M0 -134l4 14l14 4l-14 4l-4 26l-4 -26l-14 -4l14 -4z', Move.glow),
    Shape(0xFF8A5230, 'M-54 -36L0 -68L54 -36l-4 7L0 -58L-50 -29z'),
    Shape(0xFFFFD27A, 'M-42 4v-37L0 -58L42 -33V4z', Move.glow),
    Shape(0xFF6B3F22, 'M-46 4v-38h7v38zM39 4v-38h7v38z'),
    Shape(0xFF8A5230, 'M-17 -14h34l-6 11h-22zM-15 4l22 -8h6l-22 8zM15 4l-22 -8h-6l22 8z'),
    Shape(0xFFFFFFFF, 'M-13 -14q13 -12 26 0z'),
  ], stars: true, x: .56),
  'fischer': Scene(0xFF8A3F4E, 0xFFB5615C, 0xFF3E2A50, Land.sea, [
    Shape(0xFF5B3A2C, 'M18 -74h3v58h-3zM20 -74l34 40l-2 2L20 -69z', Move.bob),
    Shape(0xFFF3DDC4, 'M53 -33q14 24 -8 44l-6 -6q12 -16 11 -36z', Move.bob),
    Shape(0xFF7A3F2A, 'M-56 -18q20 8 50 8t50 -8q-8 30 -28 30h-44q-20 0 -28 -30z', Move.bob),
    Shape(0xFFB9704A, 'M-56 -18q20 8 50 8t50 -8l-2 7q-20 8 -48 8t-48 -8z', Move.bob),
    Shape(0xFFDDEFF3, 'M-26 -14q8 -12 18 -4l7 -5v12l-7 -4q-10 6 -18 1z', Move.bob),
  ], sun: (.26, .5, 22), sunColor: 0xFFFFD9A0, x: .58),
  'kana': Scene(0xFF6B2A4A, 0xFF94456A, 0xFF3E152B, Land.plain, [
    Shape(0xFFE8C48C, 'M-88 2q-14 -26 2 -38v-8h18v8q16 12 2 38zM-50 2q-14 -26 2 -38v-8h18v8q16 12 2 38zM-12 2q-14 -26 2 -38v-8h18v8q16 12 2 38zM26 2q-14 -26 2 -38v-8h18v8q16 12 2 38zM64 2q-14 -26 2 -38v-8h18v8q16 12 2 38z'),
    Shape(0xFFC79A62, 'M-74 2q12 -26 6 -38q16 12 2 38zM-36 2q12 -26 6 -38q16 12 2 38zM2 2q12 -26 6 -38q16 12 2 38zM40 2q12 -26 6 -38q16 12 2 38zM78 2q12 -26 6 -38q16 12 2 38z'),
    Shape(0xFFF3DDC4, 'M-31 14q-14 -26 2 -38v-8h18v8q16 12 2 38z'),
    Shape(0xFFE0245F, 'M-29 -32h18v-3h-18z'),
    Shape(0xFFFFE08A, 'O-90 -92 4O-60 -80 4O-30 -74 4O0 -73 4O30 -76 4O60 -84 4O88 -96 4', Move.glow),
  ], x: .5),
  'sturm': Scene(0xFF0E4A57, 0xFF1B6875, 0xFF0A3A45, Land.sea, _boat, cloud: 0xFF2E6A78, x: .52),
  'bergpredigt': Scene(0xFF1F6273, 0xFF3F8F6A, 0xFF1C5A40, Land.hills, [
    Shape(0xFF9AD8A0, 'M-61 8q4 -24 -1 -40l3 -1q6 18 2 41zM-9 12q-4 -30 1 -52h3q-4 26 0 52zM41 8q4 -22 0 -36l3 -1q5 16 1 37z', Move.sway),
    Shape(0xFFFFFFFF, 'M-60 -30q-14 -6 -12 -20q7 2 10 9q0 -9 3 -14q5 5 4 14q4 -7 11 -8q0 14 -16 19zM-7 -38q-16 -7 -14 -23q8 2 12 10q0 -10 3 -16q6 6 5 16q5 -8 13 -9q0 16 -19 22zM42 -27q-13 -6 -11 -18q6 2 9 8q0 -8 3 -13q5 5 4 13q4 -6 10 -7q0 12 -15 17z', Move.sway),
    Shape(0xFFF2B84B, 'O-60 -36 3O-7 -45 3.500O42 -33 3', Move.sway),
  ], sun: (.2, .28, 18), sunColor: 0xFFFFE9B8, cloud: 0xFF4B8896, x: .6),
  'brote': Scene(0xFF2F6B4F, 0xFF4E9168, 0xFF1F4A38, Land.hills, [
    Shape(0xFFE8B66A, 'O-30 -34 15O0 -42 17O30 -34 15O-14 -28 14O16 -28 14'),
    Shape(0xFFC98A42, 'M-36 -38l12 -5l1 3l-12 5zM-7 -47l14 -3l1 3l-14 3zM24 -39l13 -1v3l-13 1z'),
    Shape(0xFFB9DCE4, 'M30 -36q12 -26 30 -20l7 -10l3 16l-9 0q-8 16 -28 18z'),
    Shape(0xFF1F4A38, 'O42 -45 2'),
    Shape(0xFF8A5230, 'M-54 -26h108q-4 34 -26 34h-56q-22 0 -26 -34z'),
    Shape(0xFFB57A48, 'M-54 -26h108l-1 8h-106zM-50 -10h100l-3 6h-94z'),
  ], sun: (.2, .28, 17), sunColor: 0xFFFFE2A0, x: .56),
  'zachaeus': Scene(0xFF5B4A1E, 0xFF8C7A35, 0xFF3A3014, Land.hills, [
    Shape(0xFF7A4A2A, 'M-7 6q6 -24 -2 -40l-26 -12l3 -5l26 9l4 -14h8l3 14l24 -10l3 5l-24 14q-8 16 0 39z'),
    Shape(0xFF6F9E48, 'O-44 -62 21O-16 -78 25O18 -78 25O44 -60 20O0 -62 20', Move.sway),
    Shape(0xFF8DBB5E, 'O-48 -68 10O-20 -88 13O16 -88 11', Move.sway),
    Shape(0xFFF3C9A0, 'O24 -53 5.500'),
    Shape(0xFFE0245F, 'M17 -34q1 -14 7 -14t7 14z'),
  ], sun: (.18, .3, 17), sunColor: 0xFFFFE7B0, x: .6),
  'lazarus': Scene(0xFF37506B, 0xFF5A7693, 0xFF22344A, Land.plain, [
    Shape(0xFF8597A8, 'M-90 4q0 -60 36 -78q50 -26 92 6q40 28 44 72z'),
    Shape(0xFFA5B5C2, 'M-90 4q0 -60 36 -78q24 -12 46 -12q-50 26 -52 90z'),
    Shape(0xFF16222F, 'M-24 4v-36q22 -24 44 0v36z'),
    Shape(0xFFFFE9B8, 'M-12 4v-28q10 -12 20 0v28z', Move.glow),
    Shape(0xFFC5D0D8, 'O48 -18 22'),
    Shape(0xFF9FAEBB, 'M48 -40q22 2 22 22t-22 22q12 -22 0 -44z'),
  ], cloud: 0xFF5A7693, x: .54),
  'kreuz': Scene(0xFF3D1A36, 0xFF652C50, 0xFF1F0B1D, Land.hills, [
    Shape(0xFF1F0B1D, 'M-120 14q60 -36 120 -36t120 36z'),
    Shape(0xFF1F0B1D, 'M-3 -16v-90h7v90zM-26 -84h53v7h-53zM-56 -6v-66h5v66zM-72 -56h37v5h-37zM52 -6v-66h5v66zM36 -56h37v5h-37z'),
  ], sun: (.56, .42, 30), sunColor: 0xFFD9705F, x: .56),
  'ostern': Scene(0xFF7A4468, 0xFFB9708A, 0xFF35604C, Land.hills, [
    Shape(0xFFC9B8A8, 'M-66 6q0 -58 50 -62q58 -2 66 62z'),
    Shape(0xFFE3D6C8, 'M-66 6q0 -58 50 -62q10 0 18 3q-40 10 -42 59z'),
    Shape(0xFF4A3340, 'M-30 6v-26q18 -20 36 0v26z'),
    Shape(0xFFFFE9B8, 'M-24 6v-22q12 -14 24 0v22z', Move.glow),
    Shape(0xFFAA9686, 'O40 -14 20'),
    Shape(0xFFD9CABB, 'O36 -16 14'),
    Shape(0xFFFFFFFF, 'M-86 8q-3 -18 -10 -24q8 0 11 8q1 -8 5 -11q4 5 2 13q5 -5 10 -4q-8 6 -14 18z', Move.sway),
  ], sun: (.36, .46, 30), sunColor: 0xFFFFE2A0, x: .6),
  'saemann': Scene(0xFF2D5A2E, 0xFF5B8A3C, 0xFF5B3A22, Land.hills, [
    Shape(0xFF8ED06A, 'M-86 4q3 -14 0 -22q-14 0 -15 -11q13 -1 16 9q2 -13 15 -12q0 13 -13 14q2 10 0 22zM-32 8q4 -20 0 -32q-18 0 -20 -15q17 -1 21 12q3 -17 20 -16q0 17 -17 19q3 14 0 32zM32 6q3 -16 0 -26q-15 0 -17 -13q15 -1 18 10q2 -14 17 -13q0 14 -14 16q2 12 0 26z', Move.sway),
    Shape(0xFFF6D67A, 'M80 6q4 -30 0 -46h3q4 18 0 46zO81 -46 4O77 -38 4O86 -38 4O77 -30 4O86 -30 4', Move.sway),
    Shape(0xFF7A5232, 'M-130 10h260v4h-260zM-130 22h260v4h-260z'),
  ], sun: (.2, .28, 18), sunColor: 0xFFFFE7B0, x: .52),
  'samariter': Scene(0xFF2A3B5C, 0xFF7A5A4A, 0xFF3B2A2A, Land.dunes, [
    Shape(0xFFE8C9A0, 'M-34 2v-46h68v46z'),
    Shape(0xFFC79A72, 'M12 2v-46h22v46z'),
    Shape(0xFF8A4A32, 'M-42 -44L-30 -62h60L42 -44z'),
    Shape(0xFFFFD27A, 'M-10 2v-24q8 -9 16 0v24zM-28 -34h11v11h-11zM17 -34h11v11h-11z', Move.glow),
    Shape(0xFFFFD27A, 'M-44 -36h7v10h-7z', Move.glow),
    Shape(0xFFC98A62, 'M-10 2h16q-10 14 -44 18t-62 24h-60q40 -30 90 -30t60 -12z'),
  ], stars: true, x: .66),
  'schaf': Scene(0xFF215B5E, 0xFF3F8A74, 0xFF174540, Land.hills, [
    Shape(0xFF24343A, 'M-20 4v-16h5v16zM-8 4v-16h5v16zM10 4v-16h5v16zM20 4v-16h5v16z'),
    Shape(0xFFFFFFFF, 'O-18 -24 12O-6 -32 13O10 -32 13O22 -24 12O2 -20 14O14 -18 11O-10 -18 11'),
    Shape(0xFF24343A, 'M22 -36q14 -8 20 4q2 12 -8 14q-12 0 -12 -18zM20 -36l-6 -6q8 -3 10 4z'),
    Shape(0xFFFFFFFF, 'O35 -31 1.800'),
  ], sun: (.22, .3, 17), sunColor: 0xFFFFE2A0, x: .62),
  'sohn': Scene(0xFFA93B5B, 0xFF7A2650, 0xFF4D1740, Land.hills, [
    Shape(0xFFF3C9A8, 'M10 -22v-26h34v26z'),
    Shape(0xFFFFE08A, 'M23 -22v-14q4 -5 8 0v14z', Move.glow),
    Shape(0xFFCF6A5A, 'M4 -48L16 -62h22L50 -48z'),
    Shape(0xFFF0A58C, 'M22 -22h10q6 12 -18 18t-26 12q-4 8 -36 18h-34q50 -16 50 -26t30 -14t24 -8z'),
  ], sun: (.24, .34, 18), cloud: 0xFFCF6A7F, x: .62),
  'pfingsten': Scene(0xFF24497A, 0xFF3F6CA3, 0xFF142C4E, Land.plain, [
    Shape(0xFFF0D2A8, 'M-60 4v-48h120v48z'),
    Shape(0xFFD0A478, 'M22 4v-48h38v48z'),
    Shape(0xFFF8E3C4, 'M-66 -44h132v-7h-132z'),
    Shape(0xFFFFD27A, 'M-44 -30h14v16h-14zM-16 -30h14v16h-14zM34 -30h14v16h-14z', Move.glow),
    Shape(0xFF7A4A32, 'M6 4v-24q7 -8 14 0v24z'),
    Shape(0xFFFF9A3D, 'M-46 -62$_flame M-6 -72$_flame M36 -62$_flame', Move.glow),
    Shape(0xFFFFE9A0, 'M-41 -62q-9 -12 0 -24q8 12 0 24zM-1 -72q-9 -12 0 -24q8 12 0 24zM41 -62q-9 -12 0 -24q8 12 0 24z', Move.glow),
  ], x: .54),
  'saulus': Scene(0xFF5A3E1C, 0xFF9A7236, 0xFFD9A55A, Land.dunes, [
    Shape(0xFFF3DDB0, 'M20 -16v-30h70v30zM30 -46v-16h16v16zM66 -46v-22h14v22z'),
    Shape(0xFFC98F52, 'M46 -46q8 -18 18 0zM28 -62q10 -16 20 0zM64 -68q9 -14 18 0z'),
    Shape(0xFF6B4420, 'M48 -16v-14q6 -8 12 0v14z'),
    Shape(0xFFFFF3C4, 'M-66 -190h34l24 196h-92z', Move.glow),
  ], x: .5),
  'gefaengnis': Scene(0xFF2E3350, 0xFF454C75, 0xFF1A1D33, Land.plain, [
    Shape(0xFF7C84A6, 'M-64 4v-84q64 -44 128 0v84z'),
    Shape(0xFF9AA2C0, 'M-64 -80q64 -44 128 0v9q-64 -42 -128 0z'),
    Shape(0xFFFFE08A, 'M-36 4v-64q36 -26 72 0v64z', Move.glow),
    Shape(0xFF1A1D33, 'M-36 4v-64l6 -4v68zM-24 4v-71h5v71zM-12 4v-75h5v75z'),
    Shape(0xFF1A1D33, 'M36 4v-64l26 -10v84zM42 -4v-52l14 -6v66z'),
    Shape(0xFF5A6188, 'M42 -4v-52l3 -1v54zM49 -2v-57l3 -1v60z'),
  ], stars: true, x: .54),
  'schiffbruch': Scene(0xFF2B4450, 0xFF3F6472, 0xFF152A33, Land.sea, [
    Shape(0xFF7A5236, 'M-12 -96l6 -2l22 76l-6 2z', Move.bob),
    Shape(0xFFE4DDCB, 'M-6 -90q42 0 54 30l-12 6l-4 -8l-8 14l-12 4z', Move.bob),
    Shape(0xFF7A3F2A, 'M-58 -34l98 28q-12 24 -34 20l-34 -8q-22 -8 -30 -40z', Move.bob),
    Shape(0xFFB9704A, 'M-58 -34l98 28l-4 7l-93 -27z', Move.bob),
    Shape(0xFFB9704A, 'M58 -4l30 -8l2 6l-30 8zM-98 -2l22 6l-2 5l-22 -6z', Move.bob),
  ], cloud: 0xFF58737E, x: .5, behind: [Shape(0xFFFFE9A0, 'M60 -118l-12 32h11l-9 28l26 -38h-12l10 -22z', Move.glow)]),
  'trost': Scene(0xFF24605A, 0xFF3E8A72, 0xFF173F42, Land.hills, [
    Shape(0xFF8FCBD0, 'M-150 26q60 -26 130 -18t110 -4l60 0v40h-300z'),
    Shape(0xFFC9E8E8, 'M-70 14h40v2h-40zM-20 20h54v2h-54zM-110 22h30v2h-30z', Move.drift),
    Shape(0xFFE8C48C, 'M38 4l-4 -76q-2 -20 14 -20q15 0 14 16l-6 -1q0 -9 -8 -9q-9 0 -8 14l4 76z'),
  ], sun: (.24, .3, 18), sunColor: 0xFFFFE9B8, x: .62),
  'dank': Scene(0xFF8A3A2E, 0xFFB95F3E, 0xFF52201F, Land.hills, [
    Shape(0xFFFFE9B8, 'M-15 -70h1.500v58h-1.500zM-5 -72h1.500v60h-1.500zM5 -72h1.500v60h-1.500zM15 -70h1.500v58h-1.500z', Move.glow),
    Shape(0xFFF2B84B, 'M-26 -4q-22 -46 -6 -88l9 2q-13 40 6 78h34q19 -38 6 -78l9 -2q16 42 -6 88z'),
    Shape(0xFFF8D88A, 'M-33 -76h66v7h-66z'),
    Shape(0xFFC98527, 'M-30 -4h60v8h-60z'),
  ], sun: (.22, .32, 19), sunColor: 0xFFFFD9A0, x: .62),
  'abend': Scene(0xFF1D2452, 0xFF333C7A, 0xFF111636, Land.hills, [
    Shape(0xFF4A5296, 'M-22 0v-28h44v28z'),
    Shape(0xFF6C74B4, 'M-30 -28L0 -50L30 -28z'),
    Shape(0xFFFFDF7A, 'M-8 -20h13v13h-13z', Move.glow),
  ], stars: true, x: .66, behind: [
    Shape(0xFFF6EBC4, 'O-120 -92 19'),
    Shape(0xFF1D2452, 'O-111 -97 17'),
  ]),
  // Für die Bücher der Bibel
  'gesetz': Scene(0xFF6B3424, 0xFFA3583A, 0xFFDD9F55, Land.dunes, _tent, sun: (.26, .34, 18)),
  'propheten': Scene(0xFF3F3560, 0xFF5E5088, 0xFF241C3D, Land.peaks, [
    Shape(0xFFF3E3C0, 'M-34 0v-46h68v46z'),
    Shape(0xFFC9A87A, 'M-42 2v-50h9v50zM33 2v-50h9v50z'),
    Shape(0xFF8E7A5C, 'M-26 -38h44v3h-44zM-26 -30h50v3h-50zM-26 -22h40v3h-40zM-26 -14h48v3h-48z'),
  ], stars: true, cloud: 0xFF55497A),
  'briefe': Scene(0xFF1F4F78, 0xFF3A78A6, 0xFF12314E, Land.hills, [
    Shape(0xFFF6EBD4, 'M-38 -34l60 -14l10 42l-60 14z'),
    Shape(0xFFD9C8A4, 'M-38 -34l36 22l24 -36z'),
    Shape(0xFFE0245F, 'O-1 -13 6'),
  ], cloud: 0xFF4F86AE, sun: (.22, .3, 16), sunColor: 0xFFFFE9B8, x: .6),
};

Scene sceneOf(Story story) {
  final book = bookOf(story.id);
  if (book < 0) return scenes[slugOf(story.id)]!;
  final key = switch (book) {
    < 5 => 'gesetz',
    < 17 => 'jericho',
    < 22 => 'dank',
    < 39 => 'propheten',
    < 43 => 'sturm',
    43 => 'pfingsten',
    65 => 'schoepfung',
    _ => 'briefe',
  };
  return scenes[key]!;
}

/// Steht die Landschaft gerade still?
bool isStill(BuildContext context, LockInfo info) => switch (info.motion) {
      1 => false,
      2 => true,
      _ => info.powerSave || MediaQuery.disableAnimationsOf(context),
    };

/// Zeichnet eine Landschaft. Bewusst nur wenige Bilder pro Sekunde, das schont den Akku.
class SceneView extends StatefulWidget {
  const SceneView(this.scene, {super.key, this.still = false});
  final Scene scene;
  final bool still;

  @override
  State<SceneView> createState() => _SceneViewState();
}

class _SceneViewState extends State<SceneView> {
  final _time = ValueNotifier<double>(0);
  Timer? _timer;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _update();
  }

  @override
  void didUpdateWidget(SceneView old) {
    super.didUpdateWidget(old);
    _update();
  }

  void _update() {
    final move = !widget.still && TickerMode.valuesOf(context).enabled;
    if (!move) {
      _timer?.cancel();
      _timer = null;
    } else {
      _timer ??= Timer.periodic(const Duration(milliseconds: 66), (_) => _time.value += 0.066);
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _time.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
        child: CustomPaint(painter: ScenePainter(widget.scene, _time), size: Size.infinite),
      );
}

class ScenePainter extends CustomPainter {
  ScenePainter(this.scene, this.time) : super(repaint: time);
  final Scene scene;
  final ValueNotifier<double> time;

  // Lage in Anteilen der Breite und Höhe
  static const _stars = [
    (.08, .16, 2.2), (.21, .34, 1.4), (.34, .1, 1.5), (.45, .27, 2.4), (.55, .12, 1.3),
    (.66, .3, 1.5), (.78, .08, 2.2), (.9, .24, 1.4), (.14, .5, 1.3), (.72, .44, 1.2),
  ];

  double _wave(double seconds, [double shift = 0]) => math.sin(time.value * 2 * math.pi / seconds + shift);

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height, k = h / 170;
    Paint fill(int c, [double alpha = 1]) => Paint()..color = Color(c).withValues(alpha: alpha);
    canvas.clipRect(Offset.zero & size);
    canvas.drawRect(Offset.zero & size, fill(scene.sky));
    if (scene.stars) {
      for (final (i, (x, y, r)) in _stars.indexed) {
        canvas.drawCircle(Offset(x * w, y * h), r, fill(0xFFFFFFFF, .62 + .38 * _wave(5 + i * .6, i * 1.7)));
      }
    }
    if (scene.sun case (final x, final y, final r)) {
      canvas.drawCircle(Offset(x * w, y * h), r * k, fill(scene.sunColor));
    }
    // Wolken ziehen durch das ganze Bild und kommen auf der anderen Seite wieder.
    // Es gibt sie fast immer, nachts ganz zart; nicht in Innenräumen und auf dem Meer.
    final sky = Color(scene.sky);
    final soft = scene.land != Land.plain && scene.land != Land.sea ? Color.lerp(sky, Colors.white, scene.stars ? .08 : .13)!.toARGB32() : null;
    if (scene.cloud ?? soft case final c?) {
      final way = w + 100 * k;
      for (final (x, y, s, speed) in const [(.16, .22, 1.0, 5.0), (.8, .14, .8, 3.5)]) {
        canvas.save();
        canvas.translate((x * w + 50 * k + time.value * speed * k) % way - 50 * k, y * h);
        canvas.scale(k * s);
        canvas.drawPath(_cloud, fill(c));
        canvas.restore();
      }
    }
    _motif(canvas, scene.behind, w, h, k, fill);
    switch (scene.land) {
      case Land.sea:
        _sea(canvas, w, h, .6, .05, 1.0, 20, fill(scene.far));
        _motif(canvas, scene.motif, w, h, k, fill);
        _sea(canvas, w, h, .86, .055, .8, -15, fill(scene.near));
      case Land.dunes || Land.hills:
        final flat = scene.land == Land.hills;
        _dune(canvas, w, h, flat ? .66 : .68, flat ? .1 : .15, flat ? .6 : .56, fill(scene.far));
        _dune(canvas, w, h, .84, flat ? .06 : .12, .8, fill(scene.near));
        _motif(canvas, scene.motif, w, h, k, fill);
      case Land.peaks:
        canvas.drawPath(
          Path()
            ..moveTo(0, .7 * h)
            ..lineTo(w * .16, .46 * h)
            ..lineTo(w * .3, .62 * h)
            ..lineTo(w * .52, .3 * h)
            ..lineTo(w * .74, .6 * h)
            ..lineTo(w * .88, .48 * h)
            ..lineTo(w, .62 * h)
            ..lineTo(w, h)
            ..lineTo(0, h)
            ..close(),
          fill(scene.far),
        );
        _dune(canvas, w, h, .84, .05, .82, fill(scene.near));
        _motif(canvas, scene.motif, w, h, k, fill);
      case Land.plain:
        _dune(canvas, w, h, .74, .03, .73, fill(scene.far));
        canvas.drawRect(Rect.fromLTRB(0, .85 * h, w, h), fill(scene.near));
        _motif(canvas, scene.motif, w, h, k, fill);
    }
  }

  static final _cloud = parsePath('M-34 0q2 -11 15 -10q8 -13 22 -5q17 -3 17 15z');

  void _dune(Canvas canvas, double w, double h, double left, double up, double right, Paint paint) => canvas.drawPath(
        Path()
          ..moveTo(0, left * h)
          ..cubicTo(w * .22, (left - up) * h, w * .4, (left - up) * h, w * .58, (left - up * .1) * h)
          ..quadraticBezierTo(w * .82, (left + up * .7) * h, w, right * h)
          ..lineTo(w, h)
          ..lineTo(0, h)
          ..close(),
        paint,
      );

  /// Wellen, die in [seconds] um eine Wellenlänge wandern.
  void _sea(Canvas canvas, double w, double h, double top, double up, double length, double seconds, Paint paint) {
    final l = h * length, y = top * h, a = up * h * 2;
    var x = -l * 2 + l * ((time.value / seconds) % 1);
    final p = Path()..moveTo(x, y);
    while (x < w + l) {
      p
        ..quadraticBezierTo(x + l / 4, y - a, x + l / 2, y)
        ..quadraticBezierTo(x + l * .75, y + a, x + l, y);
      x += l;
    }
    canvas.drawPath(
      p
        ..lineTo(x, h)
        ..lineTo(-l * 2, h)
        ..close(),
      paint,
    );
  }

  void _motif(Canvas canvas, List<Shape> shapes, double w, double h, double k, Paint Function(int, [double]) fill) {
    if (shapes.isEmpty) return;
    canvas.save();
    canvas.translate(w * scene.x, h * (scene.land == Land.sea ? .8 : .86));
    canvas.scale(k);
    for (final s in shapes) {
      canvas.save();
      var alpha = 1.0;
      switch (s.move) {
        case Move.none:
          break;
        case Move.glow:
          alpha = .8 + .2 * _wave(5, s.color % 7);
        case Move.sway:
          canvas.rotate(.025 * _wave(8));
        case Move.bob:
          canvas.translate(0, 3 * _wave(7));
          canvas.rotate(.045 * _wave(9));
        case Move.drift:
          canvas.translate(26 * _wave(24), 4 * _wave(7));
      }
      final paint = fill(s.color, alpha);
      if (_beam(s)) paint.shader = _light(s.color, alpha);
      canvas.drawPath(s.outline, paint);
      canvas.restore();
    }
    canvas.restore();
  }

  /// Lichtstrahlen beginnen oben unsichtbar, damit sie beim Lesen nicht in den Text ragen.
  bool _beam(Shape s) => s.move == Move.glow && s.outline.getBounds().height > 160;

  Shader _light(int color, double alpha) => LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(color).withValues(alpha: 0), Color(color).withValues(alpha: .5 * alpha)],
      ).createShader(const Rect.fromLTRB(-100, -140, 100, 0));

  @override
  bool shouldRepaint(ScenePainter old) => old.scene != scene || old.time != time;
}
