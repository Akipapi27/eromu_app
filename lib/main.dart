import 'dart:convert';
import 'dart:async';
import 'dart:math' as math;
import 'dart:ui_web' as ui;
import 'package:universal_html/html.dart' as html;
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

const String kAppVersion = 'v4.11';
const String kVersionStorageKey = 'eromu_app_version';
const String kThemeModeStorageKey = 'eromu_tema_mod';
const String kHistoryStorageKey = 'eromu_keresesi_elozmenyek';

void main() {
  runApp(const EromuKeresoApp());
}

enum TemaMod { auto, light, dark }

class _NapHoldIkon extends StatelessWidget {
  final bool sotet;
  final double meret;
  final Color szin;

  const _NapHoldIkon({
    required this.sotet,
    this.meret = 20,
    this.szin = Colors.white,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: meret,
      height: meret,
      child: CustomPaint(
        painter: sotet ? _HoldPainter(szin) : _NapPainter(szin),
      ),
    );
  }
}

class _NapPainter extends CustomPainter {
  final Color szin;
  _NapPainter(this.szin);

  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(size.width / 2, size.height / 2);
    final r = size.width * 0.24;
    final paint = Paint()
      ..color = szin
      ..style = PaintingStyle.stroke
      ..strokeWidth = size.width * 0.10
      ..strokeCap = StrokeCap.round;

    canvas.drawCircle(c, r, Paint()..color = szin);
    for (int i = 0; i < 8; i++) {
      final angle = i * math.pi / 4;
      final p1 = Offset(
        c.dx + math.cos(angle) * (r + size.width * 0.10),
        c.dy + math.sin(angle) * (r + size.width * 0.10),
      );
      final p2 = Offset(
        c.dx + math.cos(angle) * (size.width * 0.45),
        c.dy + math.sin(angle) * (size.width * 0.45),
      );
      canvas.drawLine(p1, p2, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _NapPainter oldDelegate) =>
      oldDelegate.szin != szin;
}

class _HoldPainter extends CustomPainter {
  final Color szin;
  _HoldPainter(this.szin);

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.saveLayer(rect, Paint());
    final center = Offset(size.width * 0.52, size.height * 0.50);
    canvas.drawCircle(center, size.width * 0.38, Paint()..color = szin);

    final cutCenter = Offset(size.width * 0.74, size.height * 0.34);
    canvas.drawCircle(
      cutCenter,
      size.width * 0.32,
      Paint()..blendMode = BlendMode.clear,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _HoldPainter oldDelegate) =>
      oldDelegate.szin != szin;
}

class _MappaFulPainter extends CustomPainter {
  final Color fillColor;
  final Color borderColor;
  final bool aktiv;

  _MappaFulPainter({
    required this.fillColor,
    required this.borderColor,
    required this.aktiv,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final r = 13.0;
    final flare = 10.0;

    final path = Path()
      ..moveTo(0, h)
      ..lineTo(flare * 0.45, r + 4)
      ..quadraticBezierTo(flare * 0.85, 0, flare + r, 0)
      ..lineTo(w - flare - r, 0)
      ..quadraticBezierTo(w - flare * 0.85, 0, w - flare * 0.45, r + 4)
      ..lineTo(w, h);

    if (aktiv) {
      path.lineTo(w, h + 3);
      path.lineTo(0, h + 3);
      path.close();

      canvas.drawShadow(path, borderColor.withValues(alpha: 0.35), 6, true);
    }

    canvas.drawPath(path, Paint()..color = fillColor);

    final strokePath = Path()
      ..moveTo(0, h)
      ..lineTo(flare * 0.45, r + 4)
      ..quadraticBezierTo(flare * 0.85, 0, flare + r, 0)
      ..lineTo(w - flare - r, 0)
      ..quadraticBezierTo(w - flare * 0.85, 0, w - flare * 0.45, r + 4)
      ..lineTo(w, h);

    canvas.drawPath(
      strokePath,
      Paint()
        ..color = borderColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = aktiv ? 2.2 : 1.3
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(covariant _MappaFulPainter oldDelegate) =>
      oldDelegate.fillColor != fillColor ||
      oldDelegate.borderColor != borderColor ||
      oldDelegate.aktiv != aktiv;
}

class EromuKeresoApp extends StatefulWidget {
  const EromuKeresoApp({super.key});

  @override
  State<EromuKeresoApp> createState() => _EromuKeresoAppState();
}

class _EromuKeresoAppState extends State<EromuKeresoApp> {
  static const double _lat = 46.07;
  static const double _lon = 18.23;

  TemaMod _temaMod = TemaMod.auto;
  bool _sotetAktiv = false;
  Timer? _temaTimer;

  @override
  void initState() {
    super.initState();
    _initTemaVezerles();
  }

  @override
  void dispose() {
    _temaTimer?.cancel();
    super.dispose();
  }

  void _initTemaVezerles() {
    try {
      final mentett = html.window.localStorage[kThemeModeStorageKey];
      if (mentett == 'light') {
        _temaMod = TemaMod.light;
      } else if (mentett == 'dark') {
        _temaMod = TemaMod.dark;
      } else {
        _temaMod = TemaMod.auto;
      }
    } catch (_) {
      _temaMod = TemaMod.auto;
    }

    _sotetAktiv = _kiszamitSotetAllapotot(DateTime.now());

    _temaTimer?.cancel();
    _temaTimer = Timer.periodic(const Duration(minutes: 1), (_) {
      if (_temaMod == TemaMod.auto) {
        _frissitTemaAllapotot();
      }
    });
  }

  bool _kiszamitSotetAllapotot(DateTime now) {
    if (_temaMod == TemaMod.light) return false;
    if (_temaMod == TemaMod.dark) return true;
    return _isNaplementeUtan(now);
  }

  void _frissitTemaAllapotot() {
    final ujSotet = _kiszamitSotetAllapotot(DateTime.now());
    if (ujSotet != _sotetAktiv && mounted) {
      setState(() => _sotetAktiv = ujSotet);
    }
  }

  void _beallitTemaModot(TemaMod mod, {BuildContext? context}) {
    _temaMod = mod;
    try {
      if (mod == TemaMod.auto) {
        html.window.localStorage.remove(kThemeModeStorageKey);
      } else {
        html.window.localStorage[kThemeModeStorageKey] = mod.name;
      }
    } catch (_) {}

    _sotetAktiv = _kiszamitSotetAllapotot(DateTime.now());
    setState(() {});

    if (context != null) {
      final uzenet = switch (mod) {
        TemaMod.auto => 'Automatikus téma (helyi napkelte/napnyugta) aktív.',
        TemaMod.light => 'Világos mód kiválasztva.',
        TemaMod.dark => 'Sötét mód kiválasztva.',
      };
      ScaffoldMessenger.of(context).removeCurrentSnackBar();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(uzenet), duration: const Duration(seconds: 2)),
      );
    }
  }

  ({double sunrise, double sunset}) _szamolNapkelteNapnyugta(DateTime now) {
    final local = now.toLocal();
    final startOfYear = DateTime(local.year, 1, 1);
    final dayOfYear = local.difference(startOfYear).inDays + 1;

    final gamma = 2 * math.pi / 365.0 * (dayOfYear - 1);
    final eqTime =
        229.18 *
        (0.000075 +
            0.001868 * math.cos(gamma) -
            0.032077 * math.sin(gamma) -
            0.014615 * math.cos(2 * gamma) -
            0.040849 * math.sin(2 * gamma));

    final decl =
        0.006918 -
        0.399912 * math.cos(gamma) +
        0.070257 * math.sin(gamma) -
        0.006758 * math.cos(2 * gamma) +
        0.000907 * math.sin(2 * gamma) -
        0.002697 * math.cos(3 * gamma) +
        0.00148 * math.sin(3 * gamma);

    final latRad = _lat * math.pi / 180.0;
    final zenithRad = 90.833 * math.pi / 180.0;

    final cosHa =
        (math.cos(zenithRad) / (math.cos(latRad) * math.cos(decl)) -
                math.tan(latRad) * math.tan(decl))
            .clamp(-1.0, 1.0);
    final haDeg = math.acos(cosHa) * 180.0 / math.pi;

    final offsetMinutes = local.timeZoneOffset.inMinutes.toDouble();
    final sunriseUtcMin = 720.0 - 4.0 * (_lon + haDeg) - eqTime;
    final sunsetUtcMin = 720.0 - 4.0 * (_lon - haDeg) - eqTime;

    return (
      sunrise: (sunriseUtcMin + offsetMinutes) / 60.0,
      sunset: (sunsetUtcMin + offsetMinutes) / 60.0,
    );
  }

  bool _isNaplementeUtan(DateTime now) {
    final local = now.toLocal();
    final idok = _szamolNapkelteNapnyugta(local);
    final currentHour = local.hour + local.minute / 60.0;
    return currentHour < idok.sunrise || currentHour >= idok.sunset;
  }

  String _formatOraPerc(double decHours) {
    final totalMinutes = (decHours * 60).round() % (24 * 60);
    final ora = (totalMinutes ~/ 60).toString().padLeft(2, '0');
    final perc = (totalMinutes % 60).toString().padLeft(2, '0');
    return '$ora:$perc';
  }

  @override
  Widget build(BuildContext context) {
    final lightTheme = ThemeData(
      brightness: Brightness.light,
      colorScheme: ColorScheme.fromSeed(
        seedColor: const Color(0xFF2563EB),
        primary: const Color(0xFF2563EB),
        secondary: const Color(0xFFF59E0B),
        brightness: Brightness.light,
      ),
      scaffoldBackgroundColor: const Color(0xFFEFF6FF),
      cardColor: Colors.white,
      dividerColor: const Color(0xFFBFDBFE),
      useMaterial3: true,
    );

    final darkTheme = ThemeData(
      brightness: Brightness.dark,
      colorScheme: ColorScheme.fromSeed(
        seedColor: const Color(0xFF38BDF8),
        primary: const Color(0xFF38BDF8),
        secondary: const Color(0xFFFBBF24),
        brightness: Brightness.dark,
      ),
      scaffoldBackgroundColor: const Color(0xFF070C18),
      cardColor: const Color(0xFF111827),
      dividerColor: const Color(0xFF334155),
      useMaterial3: true,
    );

    final maiNap = _szamolNapkelteNapnyugta(DateTime.now());

    return MaterialApp(
      title: 'Erőmű - Szakaszolás segédlet',
      debugShowCheckedModeBanner: false,
      theme: lightTheme,
      darkTheme: darkTheme,
      themeMode: _sotetAktiv ? ThemeMode.dark : ThemeMode.light,
      home: KeresoPanel(
        temaMod: _temaMod,
        sotetAktiv: _sotetAktiv,
        maiNapkelte: _formatOraPerc(maiNap.sunrise),
        maiNapnyugta: _formatOraPerc(maiNap.sunset),
        onTemaModKivalasztas: _beallitTemaModot,
      ),
    );
  }
}

class BerendezesAdat {
  final String kod;
  final String megnevezes;
  final String helyszin;
  final String elosztoNev;
  final String leagazasJel;
  final String elosztoHelye;
  final String feljegyzes;
  final int verzio;

  BerendezesAdat({
    required this.kod,
    required this.megnevezes,
    required this.helyszin,
    required this.elosztoNev,
    required this.leagazasJel,
    required this.elosztoHelye,
    required this.feljegyzes,
    required this.verzio,
  });

  bool get megszunt => feljegyzes.trim().toLowerCase().contains('megszűnt');

  factory BerendezesAdat.fromJson(Map json) {
    dynamic v = json['verzio'];
    int intVerzio = 0;
    if (v != null) {
      if (v is int) intVerzio = v;
      if (v is String) intVerzio = int.tryParse(v) ?? 0;
    }

    return BerendezesAdat(
      kod: json['kod'] ?? '',
      megnevezes: json['megnevezes'] ?? '',
      helyszin: json['helyszin'] ?? '',
      elosztoNev: json['elosztoNev'] ?? '',
      leagazasJel: json['leagazasJel'] ?? '',
      elosztoHelye: json['elosztoHelye'] ?? '',
      feljegyzes: json['feljegyzes'] ?? '',
      verzio: intVerzio,
    );
  }
}

class _ElozmenyElem {
  final String tipus; // 'berendezes' | 'eloszto'
  final String azonosito; // kod vagy elosztoNev
  final String cim;

  const _ElozmenyElem({
    required this.tipus,
    required this.azonosito,
    required this.cim,
  });

  Map<String, dynamic> toJson() => {
    'tipus': tipus,
    'azonosito': azonosito,
    'cim': cim,
  };

  factory _ElozmenyElem.fromJson(Map<String, dynamic> json) => _ElozmenyElem(
    tipus: (json['tipus'] ?? 'berendezes').toString(),
    azonosito: (json['azonosito'] ?? '').toString(),
    cim: (json['cim'] ?? '').toString(),
  );
}

enum NezetTipus { kereso, berendezesAdatlap, elosztoAdatlap }

enum KeresoFul { berendezes, eloszto }

class KeresoPanel extends StatefulWidget {
  final TemaMod temaMod;
  final bool sotetAktiv;
  final String maiNapkelte;
  final String maiNapnyugta;
  final void Function(TemaMod mod, {BuildContext? context})
  onTemaModKivalasztas;

  const KeresoPanel({
    super.key,
    required this.temaMod,
    required this.sotetAktiv,
    required this.maiNapkelte,
    required this.maiNapnyugta,
    required this.onTemaModKivalasztas,
  });

  @override
  State createState() => _KeresoPanelState();
}

class _KeresoPanelState extends State<KeresoPanel> {
  List<BerendezesAdat> _mindenAdat = [];
  List<BerendezesAdat> _szurtBerendezesLista = [];
  List<String> _szurtElosztoLista = [];
  List<_ElozmenyElem> _elozmenyek = [];

  BerendezesAdat? _kivalasztottBerendezes;
  String? _kivalasztottElosztoNev;
  String? _visszaElosztoNev;
  String? _berendezesKepUrl;
  String? _elosztoKepUrl;

  NezetTipus _aktualisNezet = NezetTipus.kereso;
  KeresoFul _aktivFul = KeresoFul.berendezes;

  final _berendezesKeresoCtrl = TextEditingController();
  final _elosztoKeresoCtrl = TextEditingController();

  bool _isLoading = true;
  String _hibaUzenet = '';
  String _utolsoFrissites = 'Betöltés...';

  bool _vanBerendezesKep = false;
  bool _vanElosztoKep = false;
  bool _vanLeagazasKep = false;

  bool _berendezesKepToltodik = false;
  bool _elosztoKepToltodik = false;
  bool _leagazasKepToltodik = false;

  int get _szamoltBerendezesDb {
    return _mindenAdat.where((item) {
      final k = item.kod.trim();
      if (k.isEmpty || k.toUpperCase() == 'NULL') return false;
      return k.length > 5;
    }).length;
  }

  @override
  void initState() {
    super.initState();
    _betoltElozmenyeket();
    _ellenorizVerzioValtast();
    _adatbazisBetoltese();
    _berendezesKeresoCtrl.addListener(_berendezesSzuresVegrehajtasa);
    _elosztoKeresoCtrl.addListener(_elosztoSzuresVegrehajtasa);
  }

  @override
  void dispose() {
    _berendezesKeresoCtrl.dispose();
    _elosztoKeresoCtrl.dispose();
    super.dispose();
  }

  void _betoltElozmenyeket() {
    try {
      final raw = html.window.localStorage[kHistoryStorageKey];
      if (raw == null || raw.isEmpty) return;
      final decoded = jsonDecode(raw);
      if (decoded is List) {
        _elozmenyek = decoded
            .whereType()
            .map((e) => _ElozmenyElem.fromJson(Map<String, dynamic>.from(e)))
            .where((e) => e.azonosito.trim().isNotEmpty)
            .take(12)
            .toList();
      }
    } catch (_) {}
  }

  void _mentElozmenyeket() {
    try {
      html.window.localStorage[kHistoryStorageKey] = jsonEncode(
        _elozmenyek.take(12).map((e) => e.toJson()).toList(),
      );
    } catch (_) {}
  }

  void _hozzaadElozmenyhez(_ElozmenyElem elem) {
    final ujLista = [
      elem,
      ..._elozmenyek.where(
        (e) => !(e.tipus == elem.tipus && e.azonosito == elem.azonosito),
      ),
    ].take(12).toList();
    setState(() => _elozmenyek = ujLista);
    _mentElozmenyeket();
  }

  void _torolElozmenyeket() {
    setState(() => _elozmenyek = []);
    try {
      html.window.localStorage.remove(kHistoryStorageKey);
    } catch (_) {}
  }

  void _megnyitElozmenyElemet(_ElozmenyElem elem) {
    if (elem.tipus == 'eloszto') {
      _elosztoKivalasztasa(elem.azonosito);
      return;
    }

    BerendezesAdat? talalat;
    for (final item in _mindenAdat) {
      if (item.kod.trim() == elem.azonosito.trim()) {
        talalat = item;
        break;
      }
    }
    if (talalat != null) {
      _berendezesKivalasztasa(talalat);
    } else {
      _valtsKeresoFulat(KeresoFul.berendezes);
      _berendezesKeresoCtrl.text = elem.azonosito;
    }
  }

  void _valtsKeresoFulat(KeresoFul ful) {
    if (_aktivFul == ful) return;
    setState(() {
      _aktivFul = ful;
      if (ful == KeresoFul.berendezes) {
        _elosztoKeresoCtrl.clear();
        _szurtElosztoLista = [];
      } else {
        _berendezesKeresoCtrl.clear();
        _szurtBerendezesLista = [];
      }
    });
  }

  void _ellenorizVerzioValtast() {
    try {
      final elozoVerzio = html.window.localStorage[kVersionStorageKey];
      if (elozoVerzio != kAppVersion) {
        html.window.localStorage[kVersionStorageKey] = kAppVersion;
        if (elozoVerzio != null && mounted) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (!mounted) return;
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text('Frissítve: $elozoVerzio → $kAppVersion'),
                duration: const Duration(seconds: 3),
              ),
            );
          });
        }
      }
    } catch (_) {}
  }

  Future<void> _szuperFrissites() async {
    setState(() {
      _isLoading = true;
    });

    try {
      if (html.window.navigator.serviceWorker != null) {
        final registrations = await html.window.navigator.serviceWorker!
            .getRegistrations();
        for (var reg in registrations) {
          await reg.unregister();
        }
      }
    } catch (_) {}

    try {
      html.window.localStorage[kVersionStorageKey] = kAppVersion;
      final currentUrl = html.window.location.href.split('?').first;
      html.window.location.href =
          '$currentUrl?v=$kAppVersion&cb=${DateTime.now().millisecondsSinceEpoch}';
    } catch (_) {
      _adatbazisBetoltese();
    }
  }

  String _keresHelyszin(String kod) {
    if (kod.trim().isEmpty) return '';
    final tisztaKeresett = kod.trim().toUpperCase();

    for (var item in _mindenAdat) {
      if (item.elosztoNev.trim().toUpperCase() == tisztaKeresett) {
        if (item.elosztoHelye.trim().isNotEmpty) {
          return item.elosztoHelye.trim();
        }
      }
    }

    return '';
  }

  String _getCacheBuster() {
    return '${kAppVersion}_${DateTime.now().millisecondsSinceEpoch}';
  }

  DateTime? _parseHttpDate(String dateStr) {
    try {
      return DateTime.parse(dateStr);
    } catch (_) {
      try {
        final parts = dateStr.split(' ');
        if (parts.length >= 5) {
          final nap = parts[1];
          final honapNev = parts[2].toLowerCase();
          final ev = parts[3];
          final ido = parts[4];

          final honapok = {
            'jan': '01',
            'feb': '02',
            'mar': '03',
            'apr': '04',
            'may': '05',
            'jun': '06',
            'jul': '07',
            'aug': '08',
            'sep': '09',
            'oct': '10',
            'nov': '11',
            'dec': '12',
          };
          final honap = honapok[honapNev.substring(0, 3)] ?? '01';
          final napPad = nap.length == 1 ? '0$nap' : nap;

          return DateTime.parse('$ev-$honap-${napPad}T${ido}Z');
        }
      } catch (_) {}
    }
    return null;
  }

  Future<void> _adatbazisBetoltese() async {
    try {
      final alapUrl = Uri.base
          .resolve('assets/eromu_adatbazis.json')
          .toString();
      final urlKenszeritve = Uri.parse('$alapUrl?v=${_getCacheBuster()}');

      final response = await http.get(urlKenszeritve);

      if (response.statusCode != 200) {
        throw Exception('Szerver hiba: ${response.statusCode}');
      }

      if (response.headers['last-modified'] != null) {
        final parsedDate = _parseHttpDate(response.headers['last-modified']!);
        if (parsedDate != null) {
          final helyiIdo = parsedDate.toLocal();
          final evStr = helyiIdo.year.toString();
          final honapStr = helyiIdo.month.toString().padLeft(2, '0');
          final napStr = helyiIdo.day.toString().padLeft(2, '0');
          final oraStr = helyiIdo.hour.toString().padLeft(2, '0');
          final percStr = helyiIdo.minute.toString().padLeft(2, '0');
          _utolsoFrissites = '$evStr. $honapStr. $napStr. $oraStr:$percStr';
        } else {
          _utolsoFrissites = 'Ismeretlen dátumformátum';
        }
      } else {
        _utolsoFrissites = 'Nem meghatározható';
      }

      final jsonLista = jsonDecode(utf8.decode(response.bodyBytes));
      final list = (jsonLista as List)
          .map((item) => BerendezesAdat.fromJson(item as Map))
          .toList();

      setState(() {
        _mindenAdat = list;
        _szurtBerendezesLista = [];
        _szurtElosztoLista = [];
        _isLoading = false;
        _hibaUzenet = '';
      });
    } catch (e) {
      setState(() {
        _hibaUzenet = 'Nem sikerült betölteni az adatbázist!\nHiba: $e';
        _isLoading = false;
      });
    }
  }

  void _berendezesSzuresVegrehajtasa() {
    final szo = _berendezesKeresoCtrl.text.trim().toLowerCase();
    if (szo.isEmpty) {
      setState(() {
        _szurtBerendezesLista = [];
      });
      return;
    }

    setState(() {
      _szurtBerendezesLista = _mindenAdat.where((item) {
        return item.kod.toLowerCase().contains(szo) ||
            item.megnevezes.toLowerCase().contains(szo) ||
            item.elosztoNev.toLowerCase().contains(szo) ||
            item.leagazasJel.toLowerCase().contains(szo) ||
            item.helyszin.toLowerCase().contains(szo) ||
            item.feljegyzes.toLowerCase().contains(szo);
      }).toList();
    });
  }

  void _elosztoSzuresVegrehajtasa() {
    final szo = _elosztoKeresoCtrl.text.trim().toLowerCase();
    if (szo.isEmpty) {
      setState(() {
        _szurtElosztoLista = [];
      });
      return;
    }

    final egyediElosztok = <String>[];
    for (var e in _mindenAdat) {
      if (e.kod.trim().isNotEmpty && !egyediElosztok.contains(e.kod.trim())) {
        egyediElosztok.add(e.kod.trim());
      }
      if (e.elosztoNev.trim().isNotEmpty &&
          !egyediElosztok.contains(e.elosztoNev.trim())) {
        egyediElosztok.add(e.elosztoNev.trim());
      }
    }

    setState(() {
      _szurtElosztoLista = egyediElosztok.where((e) {
        return !e.contains('_') && e.toLowerCase().startsWith(szo);
      }).toList();
      _szurtElosztoLista.sort();
    });
  }

  void _berendezesKivalasztasa(
    BerendezesAdat berendezes, {
    String? honnanEloszto,
  }) {
    _hozzaadElozmenyhez(
      _ElozmenyElem(
        tipus: 'berendezes',
        azonosito: berendezes.kod.trim(),
        cim: berendezes.megnevezes.trim().isNotEmpty
            ? berendezes.megnevezes.trim()
            : berendezes.kod.trim(),
      ),
    );

    setState(() {
      _kivalasztottBerendezes = berendezes;
      _visszaElosztoNev = honnanEloszto;
      _aktualisNezet = NezetTipus.berendezesAdatlap;
      _szurtBerendezesLista = [];

      _vanBerendezesKep = false;
      _vanElosztoKep = false;
      _vanLeagazasKep = false;
      _berendezesKepUrl = null;

      _berendezesKepToltodik = true;
      _elosztoKepToltodik = true;
      _leagazasKepToltodik = true;
    });

    _pahrhuzamosKepStatuszEllenorzes(berendezes);
  }

  void _elosztoKivalasztasa(String elosztoNev) {
    _hozzaadElozmenyhez(
      _ElozmenyElem(
        tipus: 'eloszto',
        azonosito: elosztoNev.trim(),
        cim: 'Elosztó: ${elosztoNev.trim()}',
      ),
    );

    setState(() {
      _kivalasztottElosztoNev = elosztoNev;
      _aktualisNezet = NezetTipus.elosztoAdatlap;
      _szurtElosztoLista = [];
      _vanElosztoKep = false;
      _elosztoKepUrl = null;
      _elosztoKepToltodik = true;
    });

    _elerhetoKepekKeresese(elosztoNev.trim()).then((kepek) {
      if (mounted && _kivalasztottElosztoNev == elosztoNev) {
        if (kepek.isNotEmpty) {
          final tiszta = elosztoNev.trim().toUpperCase();
          ui.platformViewRegistry.registerViewFactory('eloszto-thumb-$tiszta', (
            int viewId,
          ) {
            final img = html.ImageElement()
              ..src = kepek.first
              ..style.objectFit = 'cover'
              ..style.width = '100%'
              ..style.height = '100%'
              ..style.cursor = 'pointer';

            img.onClick.listen((_) {
              if (mounted) {
                _galeriaInditasa(tiszta, 'Elosztó: $elosztoNev');
              }
            });
            return img;
          });
        }
        setState(() {
          _vanElosztoKep = kepek.isNotEmpty;
          _elosztoKepUrl = kepek.isNotEmpty ? kepek.first : null;
          _elosztoKepToltodik = false;
        });
      }
    });
  }

  void _pahrhuzamosKepStatuszEllenorzes(BerendezesAdat item) async {
    final kodNev = item.kod.trim().toUpperCase();
    final elosztoNev = item.elosztoNev.trim().toUpperCase();
    final leagazasNev = item.leagazasJel.trim().toUpperCase();

    _elerhetoKepekKeresese(kodNev).then((kepek) {
      if (mounted && _kivalasztottBerendezes?.kod == item.kod) {
        if (kepek.isNotEmpty) {
          ui.platformViewRegistry.registerViewFactory(
            'berendezes-thumb-$kodNev',
            (int viewId) {
              final img = html.ImageElement()
                ..src = kepek.first
                ..style.objectFit = 'cover'
                ..style.width = '100%'
                ..style.height = '100%'
                ..style.cursor = 'pointer';

              img.onClick.listen((_) {
                if (mounted) {
                  _galeriaInditasa(kodNev, 'Berendezés: ${item.megnevezes}');
                }
              });
              return img;
            },
          );
        }
        setState(() {
          _vanBerendezesKep = kepek.isNotEmpty;
          _berendezesKepUrl = kepek.isNotEmpty ? kepek.first : null;
          _berendezesKepToltodik = false;
        });
      }
    });

    _elerhetoKepekKeresese(elosztoNev).then((kepek) {
      if (mounted && _kivalasztottBerendezes?.kod == item.kod) {
        setState(() {
          _vanElosztoKep = kepek.isNotEmpty;
          _elosztoKepToltodik = false;
        });
      }
    });

    if (leagazasNev.isNotEmpty) {
      _elerhetoKepekKeresese(leagazasNev).then((kepek) {
        if (mounted && _kivalasztottBerendezes?.kod == item.kod) {
          setState(() {
            _vanLeagazasKep = kepek.isNotEmpty;
            _leagazasKepToltodik = false;
          });
        }
      });
    } else {
      setState(() {
        _vanLeagazasKep = false;
        _leagazasKepToltodik = false;
      });
    }
  }

  void _visszaAKeresohoz() {
    setState(() {
      _kivalasztottBerendezes = null;
      _kivalasztottElosztoNev = null;
      _visszaElosztoNev = null;
      _aktualisNezet = NezetTipus.kereso;
      _berendezesKeresoCtrl.clear();
      _elosztoKeresoCtrl.clear();
      _szurtBerendezesLista = [];
      _szurtElosztoLista = [];
    });
  }

  Future<bool> _kepLetezikE(String url) async {
    try {
      final response = await http.get(Uri.parse(url));
      return response.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  Future<String?> _keresElerhetoKepet(
    String alapMappaUrl,
    String fajlNev,
  ) async {
    final verziok = [
      '$alapMappaUrl$fajlNev.jpg',
      '$alapMappaUrl$fajlNev.JPG',
      '$alapMappaUrl${fajlNev.toLowerCase()}.jpg',
      '$alapMappaUrl${fajlNev.toLowerCase()}.JPG',
      '$alapMappaUrl${fajlNev.toLowerCase()}.webp',
      '$alapMappaUrl${fajlNev.toLowerCase()}.png',
    ];

    for (var url in verziok) {
      if (await _kepLetezikE(url)) {
        return url;
      }
    }
    return null;
  }

  Future<List<String>> _elerhetoKepekKeresese(String alapNev) async {
    if (alapNev.isEmpty) return [];

    final tisztaAlapNev = alapNev.trim().toUpperCase();
    if (tisztaAlapNev.isEmpty) return [];

    final talalatok = <String>[];
    final buster = _getCacheBuster();
    final alapMappaUrl = Uri.base.resolve('assets/').toString();

    final elsoTalalatUrl = await _keresElerhetoKepet(
      alapMappaUrl,
      tisztaAlapNev,
    );
    if (elsoTalalatUrl != null) {
      talalatok.add('$elsoTalalatUrl?v=$buster');
    }

    for (int i = 1; i <= 9; i++) {
      final sorszamosUrl = await _keresElerhetoKepet(
        alapMappaUrl,
        '$tisztaAlapNev-$i',
      );
      if (sorszamosUrl != null) {
        final teljesUrl = '$sorszamosUrl?v=$buster';
        if (!talalatok.contains(teljesUrl)) {
          talalatok.add(teljesUrl);
        }
      }
    }

    return talalatok;
  }

  void _galeriaInditasa(String alapNev, String cim) async {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => const Center(child: CircularProgressIndicator()),
    );

    final letoltottUrlLista = await _elerhetoKepekKeresese(alapNev);
    if (!mounted) return;
    Navigator.pop(context);

    if (letoltottUrlLista.isEmpty) {
      _nincsKepUzenet(context);
      return;
    }

    _galeriaMegnyitasa(letoltottUrlLista, cim, alapNev);
  }

  void _galeriaMegnyitasa(
    List<String> kepurlEk,
    String cim,
    String egyediAzonosito,
  ) {
    int aktualisIndex = 0;
    final TransformationController transformCtrl = TransformationController();

    void regisztralKepatmero(String url, int index) {
      ui.platformViewRegistry.registerViewFactory(
        'html-image-$egyediAzonosito-$index',
        (int viewId) => html.ImageElement()
          ..src = url
          ..style.objectFit = 'contain'
          ..style.width = '100%'
          ..style.height = '100%',
      );
    }

    regisztralKepatmero(kepurlEk[aktualisIndex], aktualisIndex);

    showGeneralDialog(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Bezárás',
      barrierColor: Colors.black.withValues(alpha: 0.85),
      pageBuilder: (context, anim1, anim2) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            return SafeArea(
              child: Scaffold(
                backgroundColor: Colors.transparent,
                body: Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16.0,
                        vertical: 10.0,
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              cim,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          if (kepurlEk.length > 1)
                            Container(
                              margin: const EdgeInsets.symmetric(
                                horizontal: 10,
                              ),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFF2563EB),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Text(
                                '${aktualisIndex + 1} / ${kepurlEk.length}',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                  fontFeatures: [FontFeature.tabularFigures()],
                                ),
                              ),
                            ),
                          IconButton(
                            icon: const Icon(
                              Icons.close,
                              color: Colors.white,
                              size: 28,
                            ),
                            onPressed: () => Navigator.pop(context),
                          ),
                        ],
                      ),
                    ),
                    const Text(
                      'Két ujjal / egérrel extra nagyra (10x) nagyítható',
                      style: TextStyle(fontSize: 11, color: Colors.grey),
                    ),
                    const SizedBox(height: 10),
                    Expanded(
                      child: Center(
                        child: Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(horizontal: 8.0),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(4.0),
                            child: InteractiveViewer(
                              transformationController: transformCtrl,
                              clipBehavior: Clip.none,
                              minScale: 1.0,
                              maxScale: 10.0,
                              child: HtmlElementView(
                                key: ValueKey(
                                  'view-$egyediAzonosito-$aktualisIndex',
                                ),
                                viewType:
                                    'html-image-$egyediAzonosito-$aktualisIndex',
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    if (kepurlEk.length > 1)
                      Padding(
                        padding: const EdgeInsets.only(
                          bottom: 20.0,
                          left: 30,
                          right: 30,
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            ElevatedButton.icon(
                              onPressed: aktualisIndex > 0
                                  ? () {
                                      setModalState(() {
                                        aktualisIndex--;
                                        transformCtrl.value =
                                            Matrix4.identity();
                                        regisztralKepatmero(
                                          kepurlEk[aktualisIndex],
                                          aktualisIndex,
                                        );
                                      });
                                    }
                                  : null,
                              icon: const Icon(Icons.arrow_back, size: 16),
                              label: const Text('Vissza'),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.white24,
                                foregroundColor: Colors.white,
                              ),
                            ),
                            ElevatedButton.icon(
                              onPressed: aktualisIndex < kepurlEk.length - 1
                                  ? () {
                                      setModalState(() {
                                        aktualisIndex++;
                                        transformCtrl.value =
                                            Matrix4.identity();
                                        regisztralKepatmero(
                                          kepurlEk[aktualisIndex],
                                          aktualisIndex,
                                        );
                                      });
                                    }
                                  : null,
                              icon: const Icon(Icons.arrow_forward, size: 16),
                              label: const Text('Előre'),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.white24,
                                foregroundColor: Colors.white,
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  void _nincsKepUzenet(BuildContext context) {
    ScaffoldMessenger.of(context).removeCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Nincs még kép feltöltve'),
        duration: Duration(seconds: 2),
        backgroundColor: Color(0xFFF97316),
      ),
    );
  }

  Widget _buildMegszuntJelveny(bool isDark) {
    final bg = isDark ? const Color(0xFF4C0519) : const Color(0xFFFFE4E6);
    final border = isDark ? const Color(0xFFFB7185) : const Color(0xFFF43F5E);
    final fg = isDark ? const Color(0xFFFECDD3) : const Color(0xFF9F1239);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(5),
        border: Border.all(color: border, width: 0.9),
      ),
      child: Text(
        'Megszűnt',
        style: TextStyle(
          fontSize: 10.5,
          fontWeight: FontWeight.w800,
          color: fg,
          letterSpacing: 0.2,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    if (_hibaUzenet.isNotEmpty) {
      return Scaffold(
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  _hibaUzenet,
                  style: const TextStyle(color: Colors.red),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 20),
                ElevatedButton.icon(
                  onPressed: _szuperFrissites,
                  icon: const Icon(Icons.refresh),
                  label: const Text('Újrapróbálkozás'),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final isDark = widget.sotetAktiv;
    final appBarColor = isDark
        ? const Color(0xFF0B152B)
        : const Color(0xFF1D4ED8);

    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 74,
        backgroundColor: appBarColor,
        foregroundColor: Colors.white,
        iconTheme: const IconThemeData(color: Colors.white),
        actionsIconTheme: const IconThemeData(color: Colors.white),
        elevation: 2,
        titleSpacing: 16,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Text(
              'Erőmű - Szakaszolás segédlet',
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w800,
                fontSize: 17.5,
                letterSpacing: 0.2,
              ),
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 3),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1.5),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.18),
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: Colors.white.withValues(alpha: 0.30)),
              ),
              child: const Text(
                kAppVersion,
                style: TextStyle(
                  color: Color(0xFFBAE6FD),
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.4,
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Adatbázis és app frissítése',
            icon: const Icon(Icons.refresh, color: Colors.white),
            onPressed: _szuperFrissites,
          ),
          PopupMenuButton<TemaMod>(
            tooltip: 'Téma mód választása',
            color: isDark ? const Color(0xFF1E293B) : Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: BorderSide(
                color: isDark
                    ? const Color(0xFF475569)
                    : const Color(0xFFCBD5E1),
              ),
            ),
            icon: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _NapHoldIkon(sotet: isDark, meret: 20, szin: Colors.white),
                if (widget.temaMod == TemaMod.auto) ...[
                  const SizedBox(width: 2),
                  const Text(
                    'A',
                    style: TextStyle(
                      color: Colors.white70,
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ],
            ),
            onSelected: (mod) =>
                widget.onTemaModKivalasztas(mod, context: context),
            itemBuilder: (context) => [
              PopupMenuItem<TemaMod>(
                enabled: false,
                height: 36,
                child: Text(
                  'Mai napkelte: ${widget.maiNapkelte}  ·  Napnyugta: ${widget.maiNapnyugta}',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: isDark
                        ? const Color(0xFF94A3B8)
                        : const Color(0xFF475569),
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
              const PopupMenuDivider(height: 1),
              PopupMenuItem<TemaMod>(
                value: TemaMod.auto,
                child: Row(
                  children: [
                    Text(widget.temaMod == TemaMod.auto ? '✓' : ' '),
                    const SizedBox(width: 10),
                    const Text('Automatikus (napkelte/napnyugta)'),
                  ],
                ),
              ),
              PopupMenuItem<TemaMod>(
                value: TemaMod.light,
                child: Row(
                  children: [
                    Text(widget.temaMod == TemaMod.light ? '✓' : ' '),
                    const SizedBox(width: 10),
                    _NapHoldIkon(
                      sotet: false,
                      meret: 16,
                      szin: isDark ? Colors.amber[300]! : Colors.amber[800]!,
                    ),
                    const SizedBox(width: 8),
                    const Text('Világos'),
                  ],
                ),
              ),
              PopupMenuItem<TemaMod>(
                value: TemaMod.dark,
                child: Row(
                  children: [
                    Text(widget.temaMod == TemaMod.dark ? '✓' : ' '),
                    const SizedBox(width: 10),
                    _NapHoldIkon(
                      sotet: true,
                      meret: 16,
                      szin: isDark ? Colors.blue[200]! : Colors.blue[900]!,
                    ),
                    const SizedBox(width: 8),
                    const Text('Sötét'),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(width: 6),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(28),
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Flexible(
                  child: Text(
                    '$_szamoltBerendezesDb db berendezés',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: 12),
                Text(
                  'Utolsó frissítés: $_utolsoFrissites',
                  style: const TextStyle(
                    color: Color(0xFFDBEAFE),
                    fontSize: 12,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ),
      ),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: _buildBodyContent(),
      ),
    );
  }

  Widget _buildBodyContent() {
    switch (_aktualisNezet) {
      case NezetTipus.berendezesAdatlap:
        return _buildBerendezesAdatlapView();
      case NezetTipus.elosztoAdatlap:
        return _buildElosztoAdatlapView();
      case NezetTipus.kereso:
        return _buildKeresoView();
    }
  }

  Widget _buildMappaFul({
    required String cim,
    required IconData ikon,
    required bool aktiv,
    required Color aktivBg,
    required Color aktivFg,
    required Color aktivBorder,
    required Color inaktivBg,
    required Color inaktivFg,
    required Color inaktivBorder,
    required VoidCallback onTap,
  }) {
    final fill = aktiv ? aktivBg : inaktivBg;
    final border = aktiv ? aktivBorder : inaktivBorder;
    final fg = aktiv ? aktivFg : inaktivFg;

    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          height: aktiv ? 52 : 45,
          child: CustomPaint(
            painter: _MappaFulPainter(
              fillColor: fill,
              borderColor: border,
              aktiv: aktiv,
            ),
            child: Padding(
              padding: EdgeInsets.fromLTRB(12, aktiv ? 8 : 6, 12, 0),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(ikon, size: 18, color: fg),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      cim,
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: aktiv ? FontWeight.w800 : FontWeight.w600,
                        color: fg,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildElozmenyekKartya(bool isDark) {
    final cardBg = isDark ? const Color(0xFF111827) : Colors.white;
    final cardBorder = isDark
        ? const Color(0xFF334155)
        : const Color(0xFFBFDBFE);
    final titleColor = isDark
        ? const Color(0xFFE2E8F0)
        : const Color(0xFF1E3A8A);
    final mutedColor = isDark
        ? const Color(0xFF94A3B8)
        : const Color(0xFF475569);

    return Card(
      elevation: 0,
      color: cardBg,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: cardBorder, width: 1.2),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.history, size: 18, color: titleColor),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'Keresési előzmények',
                    style: TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w700,
                      color: titleColor,
                    ),
                  ),
                ),
                TextButton.icon(
                  onPressed: _torolElozmenyeket,
                  icon: Icon(Icons.delete_outline, size: 16, color: mutedColor),
                  label: Text(
                    'Törlés',
                    style: TextStyle(fontSize: 12, color: mutedColor),
                  ),
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: _elozmenyek.map((elem) {
                final isEloszto = elem.tipus == 'eloszto';
                final chipBg = isEloszto
                    ? (isDark
                          ? const Color(0xFF281D0A)
                          : const Color(0xFFFEF3C7))
                    : (isDark
                          ? const Color(0xFF0E1D38)
                          : const Color(0xFFEFF6FF));
                final chipBorder = isEloszto
                    ? (isDark
                          ? const Color(0xFFF59E0B)
                          : const Color(0xFFD97706))
                    : (isDark
                          ? const Color(0xFF38BDF8)
                          : const Color(0xFF2563EB));
                final chipFg = isEloszto
                    ? (isDark
                          ? const Color(0xFFFDE68A)
                          : const Color(0xFF78350F))
                    : (isDark
                          ? const Color(0xFF7DD3FC)
                          : const Color(0xFF1D4ED8));

                return ActionChip(
                  backgroundColor: chipBg,
                  side: BorderSide(color: chipBorder, width: 1),
                  avatar: Icon(
                    isEloszto ? Icons.bolt : Icons.precision_manufacturing,
                    size: 16,
                    color: chipFg,
                  ),
                  label: Text(
                    elem.azonosito,
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 12.5,
                      color: chipFg,
                    ),
                  ),
                  tooltip: elem.cim,
                  onPressed: () => _megnyitElozmenyElemet(elem),
                );
              }).toList(),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildKeresoView() {
    final isDark = widget.sotetAktiv;
    final isBerendezes = _aktivFul == KeresoFul.berendezes;
    final aktivSzoveg = isBerendezes
        ? _berendezesKeresoCtrl.text.trim()
        : _elosztoKeresoCtrl.text.trim();
    final mutasdElozmenyeket = aktivSzoveg.isEmpty && _elozmenyek.isNotEmpty;

    final elosztoCardBg = isDark
        ? const Color(0xFF281D0A)
        : const Color(0xFFFEF3C7);
    final elosztoCardBorder = isDark
        ? const Color(0xFFF59E0B)
        : const Color(0xFFD97706);
    final elosztoTitleColor = isDark
        ? const Color(0xFFFDE68A)
        : const Color(0xFF78350F);
    final elosztoIconColor = isDark
        ? const Color(0xFFFBBF24)
        : const Color(0xFFEA580C);

    final berendezesCardBg = isDark
        ? const Color(0xFF0E1D38)
        : const Color(0xFFEFF6FF);
    final berendezesCardBorder = isDark
        ? const Color(0xFF38BDF8)
        : const Color(0xFF2563EB);
    final berendezesTitleColor = isDark
        ? const Color(0xFFE0F2FE)
        : const Color(0xFF1E3A8A);
    final berendezesIconColor = isDark
        ? const Color(0xFF38BDF8)
        : const Color(0xFF2563EB);

    final fieldFill = isDark ? const Color(0xFF091122) : Colors.white;
    final fieldBorder = isDark
        ? const Color(0xFF475569)
        : const Color(0xFF93C5FD);

    final inaktivBg = isDark
        ? const Color(0xFF111827)
        : const Color(0xFFDBEAFE);
    final inaktivFg = isDark
        ? const Color(0xFF94A3B8)
        : const Color(0xFF334155);
    final inaktivBorder = isDark
        ? const Color(0xFF334155)
        : const Color(0xFF93C5FD);

    final aktivLapBg = isBerendezes ? berendezesCardBg : elosztoCardBg;
    final aktivLapBorder = isBerendezes
        ? berendezesCardBorder
        : elosztoCardBorder;

    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 6),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              _buildMappaFul(
                cim: 'AK kód / berendezés',
                ikon: Icons.precision_manufacturing,
                aktiv: isBerendezes,
                aktivBg: berendezesCardBg,
                aktivFg: berendezesTitleColor,
                aktivBorder: berendezesCardBorder,
                inaktivBg: inaktivBg,
                inaktivFg: inaktivFg,
                inaktivBorder: inaktivBorder,
                onTap: () => _valtsKeresoFulat(KeresoFul.berendezes),
              ),
              const SizedBox(width: 6),
              _buildMappaFul(
                cim: 'Elosztó neve',
                ikon: Icons.bolt,
                aktiv: !isBerendezes,
                aktivBg: elosztoCardBg,
                aktivFg: elosztoTitleColor,
                aktivBorder: elosztoCardBorder,
                inaktivBg: isDark
                    ? const Color(0xFF1A160D)
                    : const Color(0xFFFEF9C3),
                inaktivFg: inaktivFg,
                inaktivBorder: isDark
                    ? const Color(0xFF57441B)
                    : const Color(0xFFFCD34D),
                onTap: () => _valtsKeresoFulat(KeresoFul.eloszto),
              ),
            ],
          ),
          Transform.translate(
            offset: const Offset(0, -1.5),
            child: Container(
              decoration: BoxDecoration(
                color: aktivLapBg,
                borderRadius: BorderRadius.only(
                  topLeft: Radius.circular(isBerendezes ? 2 : 16),
                  topRight: Radius.circular(isBerendezes ? 16 : 2),
                  bottomLeft: const Radius.circular(16),
                  bottomRight: const Radius.circular(16),
                ),
                border: Border.all(color: aktivLapBorder, width: 2.2),
                boxShadow: [
                  BoxShadow(
                    color: aktivLapBorder.withValues(alpha: 0.14),
                    blurRadius: 12,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              padding: const EdgeInsets.all(18),
              child: isBerendezes
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(
                              Icons.precision_manufacturing,
                              color: berendezesIconColor,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'Keresés berendezés / AK kód alapján:',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w800,
                                  color: berendezesTitleColor,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: _berendezesKeresoCtrl,
                          decoration: InputDecoration(
                            hintText: 'AK kód vagy a berendezés neve...',
                            filled: true,
                            fillColor: fieldFill,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10),
                              borderSide: BorderSide(color: fieldBorder),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10),
                              borderSide: BorderSide(color: fieldBorder),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10),
                              borderSide: BorderSide(
                                color: berendezesIconColor,
                                width: 2,
                              ),
                            ),
                            prefixIcon: const Icon(Icons.search),
                            suffixIcon: _berendezesKeresoCtrl.text.isNotEmpty
                                ? IconButton(
                                    icon: const Icon(Icons.clear),
                                    onPressed: () =>
                                        _berendezesKeresoCtrl.clear(),
                                  )
                                : null,
                          ),
                        ),
                        if (_szurtBerendezesLista.isNotEmpty)
                          Container(
                            margin: const EdgeInsets.only(top: 10),
                            constraints: const BoxConstraints(maxHeight: 340),
                            decoration: BoxDecoration(
                              color: fieldFill,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: berendezesCardBorder),
                            ),
                            child: ListView.separated(
                              shrinkWrap: true,
                              itemCount: _szurtBerendezesLista.length,
                              separatorBuilder: (context, index) =>
                                  const Divider(height: 1),
                              itemBuilder: (context, index) {
                                final item = _szurtBerendezesLista[index];
                                final isMegszunt = item.megszunt;
                                return ListTile(
                                  leading: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 4,
                                    ),
                                    decoration: BoxDecoration(
                                      color: isDark
                                          ? const Color(
                                              0xFF0284C7,
                                            ).withValues(alpha: 0.25)
                                          : const Color(0xFFDBEAFE),
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: Text(
                                      item.kod,
                                      style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                        color: isDark
                                            ? const Color(0xFF7DD3FC)
                                            : const Color(0xFF1D4ED8),
                                      ),
                                    ),
                                  ),
                                  title: Wrap(
                                    crossAxisAlignment:
                                        WrapCrossAlignment.center,
                                    spacing: 6,
                                    runSpacing: 4,
                                    children: [
                                      Text(
                                        item.megnevezes,
                                        style: TextStyle(
                                          fontWeight: FontWeight.w600,
                                          fontSize: 14,
                                          decoration: isMegszunt
                                              ? TextDecoration.lineThrough
                                              : null,
                                          color: isMegszunt
                                              ? (isDark
                                                    ? Colors.white60
                                                    : Colors.black54)
                                              : null,
                                        ),
                                      ),
                                      if (isMegszunt)
                                        _buildMegszuntJelveny(isDark),
                                    ],
                                  ),
                                  subtitle: Text('Elosztó: ${item.elosztoNev}'),
                                  trailing: const Icon(
                                    Icons.arrow_forward_ios,
                                    size: 14,
                                  ),
                                  onTap: () => _berendezesKivalasztasa(item),
                                );
                              },
                            ),
                          ),
                      ],
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(Icons.bolt, color: elosztoIconColor),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'Keresés elosztó alapján:',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w800,
                                  color: elosztoTitleColor,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: _elosztoKeresoCtrl,
                          decoration: InputDecoration(
                            hintText: 'Az elosztó neve (pl. 3BA)...',
                            filled: true,
                            fillColor: fieldFill,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10),
                              borderSide: BorderSide(color: fieldBorder),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10),
                              borderSide: BorderSide(color: fieldBorder),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10),
                              borderSide: BorderSide(
                                color: elosztoIconColor,
                                width: 2,
                              ),
                            ),
                            prefixIcon: const Icon(Icons.search),
                            suffixIcon: _elosztoKeresoCtrl.text.isNotEmpty
                                ? IconButton(
                                    icon: const Icon(Icons.clear),
                                    onPressed: () => _elosztoKeresoCtrl.clear(),
                                  )
                                : null,
                          ),
                        ),
                        if (_szurtElosztoLista.isNotEmpty)
                          Container(
                            margin: const EdgeInsets.only(top: 10),
                            constraints: const BoxConstraints(maxHeight: 280),
                            decoration: BoxDecoration(
                              color: fieldFill,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: elosztoCardBorder),
                            ),
                            child: ListView.separated(
                              shrinkWrap: true,
                              itemCount: _szurtElosztoLista.length,
                              separatorBuilder: (context, index) =>
                                  const Divider(height: 1),
                              itemBuilder: (context, index) {
                                final elosztoNev = _szurtElosztoLista[index];
                                final db = _mindenAdat
                                    .where(
                                      (e) =>
                                          e.elosztoNev.trim().toLowerCase() ==
                                          elosztoNev.toLowerCase(),
                                    )
                                    .length;
                                return ListTile(
                                  leading: Icon(
                                    Icons.bolt,
                                    color: elosztoIconColor,
                                  ),
                                  title: Text(
                                    elosztoNev,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  subtitle: Text(
                                    '$db db leágazás található benne',
                                  ),
                                  trailing: const Icon(
                                    Icons.arrow_forward_ios,
                                    size: 14,
                                  ),
                                  onTap: () => _elosztoKivalasztasa(elosztoNev),
                                );
                              },
                            ),
                          ),
                      ],
                    ),
            ),
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeOutCubic,
            child: mutasdElozmenyeket
                ? Padding(
                    padding: const EdgeInsets.only(top: 14),
                    child: _buildElozmenyekKartya(isDark),
                  )
                : const SizedBox.shrink(),
          ),
        ],
      ),
    );
  }

  Widget _buildBerendezesAdatlapView() {
    final isDark = widget.sotetAktiv;
    final item = _kivalasztottBerendezes!;
    final kodNev = item.kod.trim().toUpperCase();
    final elosztoNev = item.elosztoNev.trim().toUpperCase();
    final leagazasNev = item.leagazasJel.trim().toUpperCase();

    final cardBg = isDark ? const Color(0xFF111827) : Colors.white;
    final cardBorder = isDark
        ? const Color(0xFF38BDF8)
        : const Color(0xFF93C5FD);
    final bodyText = isDark ? const Color(0xFFE2E8F0) : Colors.black87;
    final mutedText = isDark ? const Color(0xFF94A3B8) : Colors.grey[800]!;
    final codeColor = isDark
        ? const Color(0xFF7DD3FC)
        : const Color(0xFF1D4ED8);
    final navNeutralBg = isDark ? const Color(0xFF1E293B) : Colors.grey[200]!;
    final navAmberBg = isDark
        ? const Color(0xFF452C08)
        : const Color(0xFFFEF3C7);
    final navAmberFg = isDark
        ? const Color(0xFFFDE68A)
        : const Color(0xFFB45309);
    final noteBg = isDark ? const Color(0xFF3B0D14) : const Color(0xFFFFE4E6);
    final noteBorder = isDark
        ? const Color(0xFFFB7185)
        : const Color(0xFFFDA4AF);
    final noteText = isDark ? const Color(0xFFFECDD3) : const Color(0xFF9F1239);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _visszaElosztoNev != null
            ? Row(
                children: [
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: _visszaAKeresohoz,
                      icon: const Icon(Icons.home, size: 16),
                      label: const Text(
                        'Kezdőlap',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 13,
                        ),
                        overflow: TextOverflow.ellipsis,
                        maxLines: 1,
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: navNeutralBg,
                        foregroundColor: bodyText,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 12,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: () => _elosztoKivalasztasa(_visszaElosztoNev!),
                      icon: const Icon(Icons.arrow_back, size: 16),
                      label: Text(
                        'Elosztó [${_visszaElosztoNev!}]',
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 13,
                        ),
                        overflow: TextOverflow.ellipsis,
                        maxLines: 1,
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: navAmberBg,
                        foregroundColor: navAmberFg,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 12,
                        ),
                      ),
                    ),
                  ),
                ],
              )
            : ElevatedButton.icon(
                onPressed: _visszaAKeresohoz,
                icon: const Icon(Icons.home, size: 18),
                label: const Text(
                  'Kezdőlap',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: navNeutralBg,
                  foregroundColor: bodyText,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                ),
              ),
        const SizedBox(height: 15),
        Card(
          elevation: 0,
          color: cardBg,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: BorderSide(color: cardBorder, width: 1.5),
          ),
          child: Padding(
            padding: const EdgeInsets.all(20.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Text(
                    item.kod,
                    style: TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                      color: codeColor,
                    ),
                  ),
                ),
                const SizedBox(height: 15),
                Center(
                  child: _berendezesKepToltodik
                      ? const SizedBox(
                          width: 30,
                          height: 30,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : (_vanBerendezesKep && _berendezesKepUrl != null
                            ? Container(
                                width: 150,
                                height: 150,
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(
                                    color: codeColor,
                                    width: 2,
                                  ),
                                ),
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(8),
                                  child: HtmlElementView(
                                    key: ValueKey('thumb-$kodNev'),
                                    viewType: 'berendezes-thumb-$kodNev',
                                  ),
                                ),
                              )
                            : GestureDetector(
                                onTap: () => _nincsKepUzenet(context),
                                child: Container(
                                  width: 150,
                                  height: 150,
                                  decoration: BoxDecoration(
                                    color: isDark
                                        ? const Color(0xFF1E293B)
                                        : Colors.grey[100],
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(
                                      color: cardBorder,
                                      width: 2,
                                    ),
                                  ),
                                  child: Center(
                                    child: Icon(
                                      Icons.camera_alt,
                                      size: 40,
                                      color: mutedText,
                                    ),
                                  ),
                                ),
                              )),
                ),
                const SizedBox(height: 15),
                Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    item.megnevezes,
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: bodyText,
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    const Text('📍 ', style: TextStyle(fontSize: 15)),
                    Expanded(
                      child: item.helyszin.trim().isEmpty
                          ? const Text(
                              '?',
                              style: TextStyle(
                                color: Colors.red,
                                fontWeight: FontWeight.bold,
                                fontSize: 16,
                              ),
                            )
                          : Text(
                              item.helyszin,
                              style: TextStyle(fontSize: 15, color: bodyText),
                            ),
                    ),
                  ],
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12.0),
                  child: Divider(color: cardBorder),
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: InkWell(
                        onTap: () => _elosztoKivalasztasa(item.elosztoNev),
                        child: Text(
                          'Tápláló elosztó: ${item.elosztoNev} 🔗',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 15,
                            color: codeColor,
                            decoration: TextDecoration.underline,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Tooltip(
                      message: _elosztoKepToltodik
                          ? 'Képkeresés...'
                          : (_vanElosztoKep
                                ? 'Elosztó fotójának megtekintése'
                                : 'Nincs még kép feltöltve'),
                      child: ElevatedButton.icon(
                        onPressed: _elosztoKepToltodik
                            ? null
                            : (_vanElosztoKep
                                  ? () => _galeriaInditasa(
                                      elosztoNev,
                                      'Elosztó: ${item.elosztoNev}',
                                    )
                                  : () => _nincsKepUzenet(context)),
                        icon: _elosztoKepToltodik
                            ? const SizedBox(
                                width: 14,
                                height: 14,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : Icon(
                                Icons.bolt,
                                size: 18,
                                color: _vanElosztoKep ? navAmberFg : mutedText,
                              ),
                        label: Text(
                          'Elosztó fotó',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                            color: _vanElosztoKep ? navAmberFg : mutedText,
                          ),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: _vanElosztoKep
                              ? navAmberBg
                              : navNeutralBg,
                          elevation: 0,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 10,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    const Text('📍 ', style: TextStyle(fontSize: 14)),
                    Expanded(
                      child: _keresHelyszin(item.elosztoNev).isEmpty
                          ? const Text(
                              '?',
                              style: TextStyle(
                                color: Colors.red,
                                fontWeight: FontWeight.bold,
                                fontSize: 16,
                              ),
                            )
                          : Text(
                              _keresHelyszin(item.elosztoNev),
                              style: TextStyle(color: mutedText, fontSize: 14),
                            ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                if (item.leagazasJel.isNotEmpty) ...[
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          'Leágazás: ${item.leagazasJel}',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: mutedText,
                            fontSize: 14,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Tooltip(
                        message: _leagazasKepToltodik
                            ? 'Képkeresés...'
                            : (_vanLeagazasKep
                                  ? 'Leágazás fotójának megtekintése'
                                  : 'Nincs még kép feltöltve'),
                        child: ElevatedButton.icon(
                          onPressed: _leagazasKepToltodik
                              ? null
                              : (_vanLeagazasKep
                                    ? () => _galeriaInditasa(
                                        leagazasNev,
                                        'Leágazás: ${item.leagazasJel}',
                                      )
                                    : () => _nincsKepUzenet(context)),
                          icon: _leagazasKepToltodik
                              ? const SizedBox(
                                  width: 14,
                                  height: 14,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : Icon(
                                  Icons.camera_alt_outlined,
                                  size: 18,
                                  color: _vanLeagazasKep
                                      ? codeColor
                                      : mutedText,
                                ),
                          label: Text(
                            'Leágazás fotó',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.bold,
                              color: _vanLeagazasKep ? codeColor : mutedText,
                            ),
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: _vanLeagazasKep
                                ? (isDark
                                      ? const Color(0xFF0C4A6E)
                                      : const Color(0xFFDBEAFE))
                                : navNeutralBg,
                            elevation: 0,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 10,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                ],
                if (item.feljegyzes.isNotEmpty) ...[
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: noteBg,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: noteBorder),
                    ),
                    child: Text(
                      'Szívás / Feljegyzés: ${item.feljegyzes}',
                      style: TextStyle(
                        color: noteText,
                        fontStyle: FontStyle.italic,
                        fontSize: 14,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildElosztoAdatlapView() {
    final isDark = widget.sotetAktiv;
    final elosztoNev = _kivalasztottElosztoNev!;
    final tisztaEloszto = elosztoNev.trim().toUpperCase();

    String elosztoHelye = '';

    for (var item in _mindenAdat) {
      if (item.elosztoNev.trim().toUpperCase() == tisztaEloszto) {
        if (item.elosztoHelye.trim().isNotEmpty) {
          elosztoHelye = item.elosztoHelye.trim();
          break;
        }
      }
    }

    final leagazasok = _mindenAdat
        .where((e) => e.elosztoNev.trim().toUpperCase() == tisztaEloszto)
        .toList();

    final headerBg = isDark ? const Color(0xFF281D0A) : const Color(0xFFFEF3C7);
    final headerBorder = isDark
        ? const Color(0xFFF59E0B)
        : const Color(0xFFD97706);
    final accentText = isDark
        ? const Color(0xFFFDE68A)
        : const Color(0xFFB45309);
    final bodyText = isDark ? const Color(0xFFE2E8F0) : Colors.black87;
    final mutedText = isDark ? const Color(0xFF94A3B8) : Colors.grey[800]!;
    final listBg = isDark ? const Color(0xFF111827) : Colors.white;
    final listBorder = isDark
        ? const Color(0xFF334155)
        : const Color(0xFFBFDBFE);
    final badgeBg = isDark ? const Color(0xFF452C08) : const Color(0xFFFEF3C7);
    final codeBg = isDark ? const Color(0xFF0C4A6E) : const Color(0xFFDBEAFE);
    final codeBorder = isDark
        ? const Color(0xFF38BDF8)
        : const Color(0xFF60A5FA);
    final codeText = isDark ? const Color(0xFF7DD3FC) : const Color(0xFF1D4ED8);
    final backBtnBg = isDark ? const Color(0xFF1E293B) : Colors.grey[200]!;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ElevatedButton.icon(
          onPressed: _visszaAKeresohoz,
          icon: const Icon(Icons.arrow_back),
          label: const Text(
            'Vissza a keresőhöz',
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
          style: ElevatedButton.styleFrom(
            backgroundColor: backBtnBg,
            foregroundColor: bodyText,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          ),
        ),
        const SizedBox(height: 15),
        Card(
          elevation: 0,
          color: headerBg,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: BorderSide(color: headerBorder, width: 1.5),
          ),
          child: Padding(
            padding: const EdgeInsets.all(20.0),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(Icons.bolt, size: 28, color: accentText),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              elosztoNev,
                              style: TextStyle(
                                fontSize: 22,
                                fontWeight: FontWeight.bold,
                                color: accentText,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          const Text('📍 ', style: TextStyle(fontSize: 16)),
                          Expanded(
                            child: elosztoHelye.isEmpty
                                ? const Text(
                                    '?',
                                    style: TextStyle(
                                      color: Colors.red,
                                      fontWeight: FontWeight.bold,
                                      fontSize: 18,
                                    ),
                                  )
                                : Text(
                                    elosztoHelye,
                                    style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.bold,
                                      color: bodyText,
                                    ),
                                  ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Text(
                        '${leagazasok.length} leágazás',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                          color: mutedText,
                        ),
                      ),
                    ],
                  ),
                ),
                if (_elosztoKepToltodik) ...[
                  const SizedBox(width: 12),
                  const SizedBox(
                    width: 30,
                    height: 30,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                ] else if (_vanElosztoKep && _elosztoKepUrl != null) ...[
                  const SizedBox(width: 12),
                  GestureDetector(
                    onTap: () =>
                        _galeriaInditasa(tisztaEloszto, 'Elosztó: $elosztoNev'),
                    child: Container(
                      width: 130,
                      height: 130,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: headerBorder, width: 2),
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: HtmlElementView(
                          key: ValueKey('eloszto-thumb-$tisztaEloszto'),
                          viewType: 'eloszto-thumb-$tisztaEloszto',
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 15),
        Text(
          'Elosztóban található leágazások:',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.bold,
            color: bodyText,
          ),
        ),
        const SizedBox(height: 10),
        Expanded(
          child: Container(
            decoration: BoxDecoration(
              color: listBg,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: listBorder),
            ),
            child: ListView.separated(
              itemCount: leagazasok.length,
              separatorBuilder: (context, index) =>
                  Divider(height: 1, color: listBorder),
              itemBuilder: (context, index) {
                final elem = leagazasok[index];
                final isMegszunt = elem.megszunt;
                return InkWell(
                  onTap: () =>
                      _berendezesKivalasztasa(elem, honnanEloszto: elosztoNev),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Wrap(
                              crossAxisAlignment: WrapCrossAlignment.center,
                              spacing: 6,
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: badgeBg,
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Text(
                                    elem.leagazasJel.isNotEmpty
                                        ? elem.leagazasJel
                                        : '-',
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 13,
                                      color: accentText,
                                    ),
                                  ),
                                ),
                                if (isMegszunt) _buildMegszuntJelveny(isDark),
                              ],
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: codeBg,
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(color: codeBorder),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    elem.kod,
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      color: codeText,
                                    ),
                                  ),
                                  const SizedBox(width: 5),
                                  Icon(
                                    Icons.arrow_forward_ios,
                                    size: 12,
                                    color: codeText,
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(
                          elem.megnevezes,
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 15,
                            decoration: isMegszunt
                                ? TextDecoration.lineThrough
                                : null,
                            color: isMegszunt ? mutedText : bodyText,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Row(
                          children: [
                            const Text('📍 ', style: TextStyle(fontSize: 13)),
                            Expanded(
                              child: elem.helyszin.trim().isEmpty
                                  ? const Text(
                                      '?',
                                      style: TextStyle(
                                        color: Colors.red,
                                        fontWeight: FontWeight.bold,
                                        fontSize: 15,
                                      ),
                                    )
                                  : Text(
                                      elem.helyszin,
                                      style: TextStyle(
                                        fontSize: 13,
                                        color: mutedText,
                                      ),
                                    ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ],
    );
  }
}
