import 'package:flutter/material.dart';

import 'lock.dart';
import 'theme.dart';

/// Auswahl der gesperrten Apps. Gewählte stehen beim Öffnen zuoberst.
class AppsPage extends StatefulWidget {
  const AppsPage({super.key, required this.lock});
  final Lock lock;

  @override
  State<AppsPage> createState() => _AppsPageState();
}

class _AppsPageState extends State<AppsPage> {
  late final Set<String> _chosen = {...widget.lock.value.blocked};
  late final Future<List<InstalledApp>> _apps = widget.lock.apps().then((list) {
    final first = {..._chosen};
    return [...list.where((a) => first.contains(a.id)), ...list.where((a) => !first.contains(a.id))];
  });
  String _search = '';

  void _toggle(String id, bool on) {
    setState(() => on ? _chosen.add(id) : _chosen.remove(id));
    widget.lock.save(blocked: _chosen);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Gesperrte Apps')),
        body: FutureBuilder(
          future: _apps,
          builder: (context, snap) {
            if (snap.hasError) {
              return Center(child: Text('Die Apps liessen sich nicht lesen. Geh zurück und versuche es nochmals.', style: sans(16)));
            }
            if (!snap.hasData) return const Center(child: CircularProgressIndicator());
            final list = snap.data!.where((a) => a.name.toLowerCase().contains(_search)).toList();
            return Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 4, 24, 8),
                  child: TextField(
                    decoration: const InputDecoration(hintText: 'Suchen', prefixIcon: Icon(Icons.search)),
                    onChanged: (v) => setState(() => _search = v.trim().toLowerCase()),
                  ),
                ),
                Expanded(
                  child: ListView.builder(
                    itemCount: list.length + 1,
                    itemBuilder: (context, i) {
                      if (i == list.length) {
                        return Padding(
                          padding: const EdgeInsets.all(24),
                          child: Text('Telefon, Nachrichten und Einstellungen fehlen hier. Sie bleiben immer frei.', style: sans(15, color: MannaColors.muted)),
                        );
                      }
                      final a = list[i];
                      return SwitchListTile(
                        contentPadding: const EdgeInsets.symmetric(horizontal: 24),
                        secondary: a.icon == null ? const SizedBox(width: 40) : Image.memory(a.icon!, width: 40, height: 40),
                        title: Text(a.name, style: sans(17)),
                        value: _chosen.contains(a.id),
                        onChanged: (on) => _toggle(a.id, on),
                      );
                    },
                  ),
                ),
              ],
            );
          },
        ),
      );
}
