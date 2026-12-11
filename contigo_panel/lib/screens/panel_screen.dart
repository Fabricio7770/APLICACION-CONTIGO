import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../services/panel_service.dart';
import '../theme.dart';

const _labels = {
  'active': 'ACTIVA',
  'in_progress': 'EN ATENCION',
  'attended': 'ATENDIDA',
};
const _colors = {
  'active': Brand.coral,
  'in_progress': Brand.amber,
  'attended': Brand.green,
};

const _tiles = 'https://tile.openstreetmap.org/{z}/{x}/{y}.png';

/// Panel de operador: alertas en tiempo real, filtros, mapa general y detalle.
class PanelScreen extends StatefulWidget {
  const PanelScreen({super.key, required this.profile});
  final Map<String, dynamic> profile;

  @override
  State<PanelScreen> createState() => _PanelScreenState();
}

class _PanelScreenState extends State<PanelScreen> {
  StreamSubscription<List<AlertModel>>? _sub;
  Timer? _tick;
  List<AlertModel> _alerts = [];
  Map<String, Map<String, dynamic>> _people = {};
  final Set<String> _known = {};
  bool _first = true;
  bool _live = false;
  bool _error = false;
  String _filter = 'active';
  String? _selected;
  bool _mapView = false;

  @override
  void initState() {
    super.initState();
    _subscribe();
    _tick = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() {});
    });
  }

  void _subscribe() {
    _sub?.cancel();
    _sub = PanelService.alertsStream().listen(_onData, onError: (_) {
      if (mounted) setState(() => _error = true);
      Future.delayed(const Duration(seconds: 4), () {
        if (mounted) _subscribe();
      });
    });
  }

  Future<void> _onData(List<AlertModel> data) async {
    if (data.any((a) => !_people.containsKey(a.userId))) {
      try {
        _people = await PanelService.people();
      } catch (_) {}
    }
    final fresh = data
        .where((a) => !_known.contains(a.id) && a.status == 'active')
        .toList();
    _known.addAll(data.map((a) => a.id));
    if (!mounted) return;
    setState(() {
      _alerts = data;
      _live = true;
      _error = false;
    });
    if (!_first && fresh.isNotEmpty) {
      SystemSound.play(SystemSoundType.alert);
      HapticFeedback.heavyImpact();
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        backgroundColor: Brand.coral,
        content: Text('NUEVA ALERTA de ${_name(fresh.first)}',
            style: const TextStyle(
                fontWeight: FontWeight.w800, color: Colors.white)),
        action: SnackBarAction(
            label: 'VER',
            textColor: Colors.white,
            onPressed: () => _open(fresh.first)),
      ));
    }
    _first = false;
  }

  String _name(AlertModel a) {
    final p = _people[a.userId];
    final n = (p?['full_name'] as String?)?.trim();
    if (n != null && n.isNotEmpty) return n;
    return (p?['email'] as String?) ?? 'Usuaria';
  }

  @override
  void dispose() {
    _sub?.cancel();
    _tick?.cancel();
    super.dispose();
  }

  List<AlertModel> get _visible => _filter == 'all'
      ? _alerts
      : _alerts.where((a) => a.status == _filter).toList();

  int _count(String s) => _alerts.where((a) => a.status == s).length;

  void _open(AlertModel a) {
    if (MediaQuery.of(context).size.width >= 900) {
      setState(() {
        _selected = a.id;
        _mapView = false;
      });
    } else {
      Navigator.push(
          context,
          MaterialPageRoute(
              builder: (_) => _DetailPage(
                  alertId: a.id,
                  name: _name,
                  person: (x) => _people[x.userId])));
    }
  }

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.of(context).size.width >= 900;
    AlertModel? sel;
    for (final a in _alerts) {
      if (a.id == _selected) sel = a;
    }
    final list = _buildList(wide);
    final map = _OverviewMap(alerts: _visible, onTap: _open, nameOf: _name);
    return Scaffold(
      body: Column(children: [
        _topBar(),
        _stats(),
        Expanded(
          child: wide
              ? Row(children: [
                  SizedBox(width: 440, child: list),
                  const VerticalDivider(width: 1),
                  Expanded(
                    child: _mapView
                        ? map
                        : sel == null
                            ? const _EmptyDetail()
                            : AlertDetailView(
                                key: ValueKey(sel.id),
                                alert: sel,
                                name: _name(sel),
                                person: _people[sel.userId]),
                  ),
                ])
              : (_mapView ? map : list),
        ),
      ]),
    );
  }

  Widget _topBar() {
    final compact = MediaQuery.of(context).size.width < 760;
    final active = _count('active');
    final who = (widget.profile['full_name'] as String?)?.trim();
    final dot = Icon(Icons.circle,
        size: 10,
        color: _error
            ? Brand.coral
            : _live
                ? Brand.green
                : Brand.amber);
    return Container(
      padding: EdgeInsets.fromLTRB(compact ? 12 : 20, 12, 8, 12),
      decoration: const BoxDecoration(
        gradient: LinearGradient(colors: [Brand.deepPurple, Brand.bg]),
        border: Border(bottom: BorderSide(color: Brand.border)),
      ),
      child: Row(children: [
        Container(
          width: 38,
          height: 38,
          decoration: const BoxDecoration(
              shape: BoxShape.circle,
              gradient: RadialGradient(
                  colors: [Brand.coral, Brand.magenta, Brand.purple])),
          child: const Icon(Icons.shield, color: Colors.white, size: 21),
        ),
        const SizedBox(width: 10),
        Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('CONTIGO',
              style: TextStyle(
                  fontSize: 19, fontWeight: FontWeight.w900, letterSpacing: 4)),
          if (!compact)
            const Text('PANEL DE OPERADOR',
                style: TextStyle(
                    fontSize: 10,
                    letterSpacing: 2,
                    color: Brand.magenta,
                    fontWeight: FontWeight.w800)),
        ]),
        const SizedBox(width: 12),
        if (active > 0)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
            decoration: BoxDecoration(
                color: Brand.coral.withValues(alpha: .18),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: Brand.coral)),
            child: Text(compact ? '$active' : '$active ACTIVAS',
                style: const TextStyle(
                    color: Brand.coral,
                    fontWeight: FontWeight.w900,
                    fontSize: 12)),
          ),
        const Spacer(),
        dot,
        if (!compact) ...[
          const SizedBox(width: 6),
          Text(
              _error
                  ? 'Sin conexion, reintentando...'
                  : _live
                      ? 'En tiempo real'
                      : 'Conectando...',
              style: const TextStyle(fontSize: 12, color: Brand.muted)),
        ],
        const SizedBox(width: 8),
        if (compact)
          IconButton(
            tooltip: _mapView ? 'Ver lista' : 'Ver mapa',
            icon: Icon(_mapView ? Icons.list : Icons.map),
            onPressed: () => setState(() => _mapView = !_mapView),
          )
        else
          SegmentedButton<bool>(
            showSelectedIcon: false,
            style: const ButtonStyle(visualDensity: VisualDensity.compact),
            segments: const [
              ButtonSegment(
                  value: false, icon: Icon(Icons.list), label: Text('Lista')),
              ButtonSegment(
                  value: true, icon: Icon(Icons.map), label: Text('Mapa')),
            ],
            selected: {_mapView},
            onSelectionChanged: (s) => setState(() => _mapView = s.first),
          ),
        if (!compact && who != null && who.isNotEmpty) ...[
          const SizedBox(width: 12),
          Text(who, style: const TextStyle(color: Brand.muted, fontSize: 12)),
        ],
        IconButton(
          tooltip: 'Cerrar sesion',
          icon: const Icon(Icons.logout),
          onPressed: () => Supabase.instance.client.auth.signOut(),
        ),
      ]),
    );
  }

  Widget _stats() {
    Widget stat(String label, int n, String key, Color c) => Expanded(
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: () => setState(() => _filter = key),
            child: Container(
              margin: const EdgeInsets.all(5),
              padding: const EdgeInsets.symmetric(vertical: 12),
              decoration: BoxDecoration(
                color: _filter == key ? c.withValues(alpha: .14) : Brand.surface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                    color: _filter == key ? c : Brand.border,
                    width: _filter == key ? 2 : 1),
              ),
              child: Column(children: [
                Text('$n',
                    style: TextStyle(
                        fontSize: 28, fontWeight: FontWeight.w900, color: c)),
                Text(label.toUpperCase(),
                    style: const TextStyle(
                        fontSize: 10.5,
                        letterSpacing: 1,
                        color: Brand.muted,
                        fontWeight: FontWeight.w700)),
              ]),
            ),
          ),
        );
    return Padding(
      padding: const EdgeInsets.fromLTRB(15, 8, 15, 4),
      child: Row(children: [
        stat('Activas', _count('active'), 'active', Brand.coral),
        stat('En atencion', _count('in_progress'), 'in_progress', Brand.amber),
        stat('Atendidas', _count('attended'), 'attended', Brand.green),
        stat('Total', _alerts.length, 'all', Brand.purple),
      ]),
    );
  }

  Widget _buildList(bool wide) {
    final items = _visible;
    if (!_live && !_error) {
      return const Center(child: CircularProgressIndicator());
    }
    if (items.isEmpty) {
      return const Center(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
        Icon(Icons.verified_user, size: 56, color: Brand.border),
        SizedBox(height: 8),
        Text('No hay alertas en esta categoria.',
            style: TextStyle(color: Brand.muted)),
      ]));
    }
    return ListView.builder(
      padding: const EdgeInsets.only(bottom: 16, top: 4),
      itemCount: items.length,
      itemBuilder: (_, i) {
        final a = items[i];
        final c = _colors[a.status]!;
        final selected = wide && a.id == _selected;
        return Card(
          margin: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
          color: selected ? Brand.surfaceHigh : Brand.surface,
          shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: BorderSide(
                  color: selected
                      ? Brand.magenta
                      : a.status == 'active'
                          ? c.withValues(alpha: .6)
                          : Brand.border,
                  width: selected ? 2 : 1)),
          child: ListTile(
            onTap: () => _open(a),
            leading: CircleAvatar(
                backgroundColor: c.withValues(alpha: .18),
                child: Icon(Icons.warning_rounded, color: c)),
            title: Text(_name(a),
                style: const TextStyle(fontWeight: FontWeight.w800)),
            subtitle: Text(
                '${timeAgo(a.createdAt)}  -  ${fmtDate(a.createdAt)}\n'
                '${a.hasPosition ? 'Con ubicacion' : 'Sin ubicacion'}'
                '${a.audioPath != null ? '  -  Con audio' : ''}',
                style: const TextStyle(color: Brand.muted, fontSize: 12)),
            isThreeLine: true,
            trailing: _StatusChip(a.status),
          ),
        );
      },
    );
  }
}

class _StatusChip extends StatelessWidget {
  const _StatusChip(this.status);
  final String status;
  @override
  Widget build(BuildContext context) {
    final c = _colors[status] ?? Brand.muted;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
          color: c.withValues(alpha: .18),
          borderRadius: BorderRadius.circular(20)),
      child: Text(_labels[status] ?? status,
          style:
              TextStyle(color: c, fontSize: 10.5, fontWeight: FontWeight.w900)),
    );
  }
}

class _EmptyDetail extends StatelessWidget {
  const _EmptyDetail();
  @override
  Widget build(BuildContext context) => const Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Icon(Icons.touch_app, size: 48, color: Brand.border),
          SizedBox(height: 8),
          Text('Selecciona una alerta para ver el detalle',
              style: TextStyle(color: Brand.muted)),
        ]),
      );
}

/// Mapa con todas las alertas visibles.
class _OverviewMap extends StatelessWidget {
  const _OverviewMap(
      {required this.alerts, required this.onTap, required this.nameOf});
  final List<AlertModel> alerts;
  final void Function(AlertModel) onTap;
  final String Function(AlertModel) nameOf;

  @override
  Widget build(BuildContext context) {
    final withPos = alerts.where((a) => a.hasPosition).toList();
    final center = withPos.isEmpty
        ? const LatLng(-16.5, -68.15) // La Paz / El Alto
        : LatLng(withPos.first.lat!, withPos.first.lng!);
    return FlutterMap(
      options: MapOptions(initialCenter: center, initialZoom: 12),
      children: [
        TileLayer(
            urlTemplate: _tiles, userAgentPackageName: 'bo.contigo.panel'),
        MarkerLayer(markers: [
          for (final a in withPos)
            Marker(
              point: LatLng(a.lat!, a.lng!),
              width: 130,
              height: 66,
              child: GestureDetector(
                onTap: () => onTap(a),
                child: Column(children: [
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                        color: Brand.surface,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: _colors[a.status]!)),
                    child: Text(nameOf(a),
                        overflow: TextOverflow.ellipsis,
                        style:
                            const TextStyle(fontSize: 10, color: Brand.text)),
                  ),
                  Icon(Icons.location_on, color: _colors[a.status], size: 36),
                ]),
              ),
            ),
        ]),
      ],
    );
  }
}

class _DetailPage extends StatelessWidget {
  const _DetailPage(
      {required this.alertId, required this.name, required this.person});
  final String alertId;
  final String Function(AlertModel) name;
  final Map<String, dynamic>? Function(AlertModel) person;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Detalle de alerta')),
      body: StreamBuilder<List<AlertModel>>(
        stream: PanelService.alertsStream(),
        builder: (context, snap) {
          final list = snap.data;
          if (list == null) {
            return const Center(child: CircularProgressIndicator());
          }
          final a = list.where((x) => x.id == alertId).firstOrNull;
          if (a == null) {
            return const Center(child: Text('Alerta no encontrada.'));
          }
          return AlertDetailView(
              key: ValueKey(a.id), alert: a, name: name(a), person: person(a));
        },
      ),
    );
  }
}

/// Detalle completo de una alerta.
class AlertDetailView extends StatefulWidget {
  const AlertDetailView(
      {super.key, required this.alert, required this.name, this.person});
  final AlertModel alert;
  final String name;
  final Map<String, dynamic>? person;

  @override
  State<AlertDetailView> createState() => _AlertDetailViewState();
}

class _AlertDetailViewState extends State<AlertDetailView> {
  final _player = AudioPlayer();
  late final TextEditingController _notes =
      TextEditingController(text: widget.alert.notes);
  bool _playing = false;
  bool _loadingAudio = false;

  @override
  void dispose() {
    _player.dispose();
    _notes.dispose();
    super.dispose();
  }

  void _snack(String m) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));
    }
  }

  Future<void> _toggleAudio() async {
    final path = widget.alert.audioPath;
    if (path == null) return;
    if (_playing) {
      await _player.stop();
      if (mounted) setState(() => _playing = false);
      return;
    }
    setState(() => _loadingAudio = true);
    try {
      final url = await PanelService.audioUrl(path);
      await _player.play(UrlSource(url));
      if (mounted) setState(() => _playing = true);
      _player.onPlayerComplete.first.then((_) {
        if (mounted) setState(() => _playing = false);
      });
    } catch (_) {
      _snack('No se pudo reproducir el audio.');
    }
    if (mounted) setState(() => _loadingAudio = false);
  }

  Future<void> _launch(String url) =>
      launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);

  Future<void> _status(String s) async {
    try {
      await PanelService.setStatus(widget.alert.id, s);
    } catch (_) {
      _snack('No se pudo cambiar el estado.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final a = widget.alert;
    final phone = widget.person?['phone'] as String?;
    final email = widget.person?['email'] as String?;
    final hasPhone = phone != null && phone.isNotEmpty;
    return ListView(padding: const EdgeInsets.all(20), children: [
      Row(children: [
        Expanded(
            child: Text(widget.name,
                style: const TextStyle(
                    fontSize: 24, fontWeight: FontWeight.w900))),
        _StatusChip(a.status),
      ]),
      const SizedBox(height: 2),
      Text('${fmtDate(a.createdAt)}  (${timeAgo(a.createdAt)})',
          style: const TextStyle(color: Brand.muted)),
      if (hasPhone || email != null)
        Padding(
          padding: const EdgeInsets.only(top: 10),
          child: Wrap(spacing: 8, runSpacing: 6, children: [
            if (hasPhone)
              ActionChip(
                  avatar: const Icon(Icons.call, size: 16, color: Brand.green),
                  label: Text(phone),
                  onPressed: () => _launch('tel:$phone')),
            if (email != null)
              ActionChip(
                  avatar:
                      const Icon(Icons.email, size: 16, color: Brand.purple),
                  label: Text(email),
                  onPressed: () => _launch('mailto:$email')),
          ]),
        ),
      const SizedBox(height: 16),
      if (a.hasPosition) ...[
        SizedBox(
          height: 300,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(18),
            child: FlutterMap(
              options: MapOptions(
                  initialCenter: LatLng(a.lat!, a.lng!), initialZoom: 16),
              children: [
                TileLayer(
                    urlTemplate: _tiles,
                    userAgentPackageName: 'bo.contigo.panel'),
                MarkerLayer(markers: [
                  Marker(
                      point: LatLng(a.lat!, a.lng!),
                      width: 52,
                      height: 52,
                      child: Icon(Icons.location_on,
                          color: _colors[a.status], size: 52)),
                ]),
              ],
            ),
          ),
        ),
        const SizedBox(height: 6),
        Text('${a.lat!.toStringAsFixed(5)}, ${a.lng!.toStringAsFixed(5)}',
            style: const TextStyle(color: Brand.muted, fontSize: 12)),
        Wrap(children: [
          TextButton.icon(
              onPressed: () =>
                  _launch('https://www.google.com/maps?q=${a.lat},${a.lng}'),
              icon: const Icon(Icons.open_in_new),
              label: const Text('Abrir en Google Maps')),
          TextButton.icon(
              onPressed: () => _launch(
                  'https://www.google.com/maps/dir/?api=1&destination=${a.lat},${a.lng}'),
              icon: const Icon(Icons.directions),
              label: const Text('Como llegar')),
        ]),
      ] else
        const Card(
            child: Padding(
                padding: EdgeInsets.all(16),
                child: Text('La alerta no incluye ubicacion.',
                    style: TextStyle(color: Brand.muted)))),
      const SizedBox(height: 8),
      FilledButton.icon(
        onPressed: a.audioPath == null || _loadingAudio ? null : _toggleAudio,
        icon: Icon(_loadingAudio
            ? Icons.hourglass_top
            : _playing
                ? Icons.stop
                : Icons.play_arrow),
        label: Text(a.audioPath == null
            ? 'Sin audio'
            : _playing
                ? 'Detener audio'
                : 'Reproducir audio'),
      ),
      const SizedBox(height: 18),
      const Text('CONTACTOS DE CONFIANZA',
          style: TextStyle(
              fontWeight: FontWeight.w800,
              fontSize: 12,
              letterSpacing: 1.5,
              color: Brand.muted)),
      if (a.contacts.isEmpty)
        const Padding(
            padding: EdgeInsets.symmetric(vertical: 8),
            child: Text('La usuaria no tenia contactos registrados.',
                style: TextStyle(color: Brand.muted)))
      else
        for (final c in a.contacts)
          ListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.person, color: Brand.purple),
            title: Text('${c['name']}'),
            subtitle: Text('${c['phone']}',
                style: const TextStyle(color: Brand.muted)),
            trailing: IconButton(
                icon: const Icon(Icons.call, color: Brand.green),
                onPressed: () => _launch('tel:${c['phone']}')),
          ),
      const SizedBox(height: 14),
      TextField(
        controller: _notes,
        minLines: 2,
        maxLines: 4,
        decoration: InputDecoration(
          labelText: 'Notas de atencion',
          suffixIcon: IconButton(
            icon: const Icon(Icons.save, color: Brand.magenta),
            onPressed: () async {
              try {
                await PanelService.setNotes(a.id, _notes.text.trim());
                _snack('Notas guardadas.');
              } catch (_) {
                _snack('No se pudieron guardar las notas.');
              }
            },
          ),
        ),
      ),
      const SizedBox(height: 18),
      Row(children: [
        Expanded(
            child: OutlinedButton(
                onPressed: a.status == 'in_progress'
                    ? null
                    : () => _status('in_progress'),
                child: const Text('En atencion'))),
        const SizedBox(width: 12),
        Expanded(
            child: FilledButton(
                onPressed:
                    a.status == 'attended' ? null : () => _status('attended'),
                child: const Text('Marcar atendida'))),
      ]),
      if (a.status == 'attended')
        TextButton(
            onPressed: () => _status('active'),
            child: const Text('Reabrir alerta')),
    ]);
  }
}
