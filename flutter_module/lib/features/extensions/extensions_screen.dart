import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../app/theme/scene_tokens.dart';
import '../../data/bridge/bridge_error.dart';
import '../../data/bridge/scene_bridge.g.dart';
import '../../data/bridge/scene_bridge_client.dart';

class ExtensionsScreen extends ConsumerStatefulWidget {
  const ExtensionsScreen({super.key});

  @override
  ConsumerState<ExtensionsScreen> createState() => _ExtensionsScreenState();
}

class _ExtensionsScreenState extends ConsumerState<ExtensionsScreen> {
  List<RepoInfo> _repos = const [];
  String? _selectedRepoUrl;
  List<ExtensionPluginInfo> _plugins = const [];
  final Set<String> _busyPlugins = <String>{};
  String _filter = '';
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadRepos();
  }

  Future<void> _loadRepos() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final bridge = ref.read(sceneBridgeClientProvider);
    try {
      final repos = await bridge.listRepositories();
      final selected = _selectedRepoUrl ??
          (repos.isNotEmpty ? repos.first.url : null);
      List<ExtensionPluginInfo> plugins = const [];
      if (selected != null) {
        plugins = await bridge.listRepoPlugins(selected);
      }
      if (!mounted) return;
      setState(() {
        _repos = repos;
        _selectedRepoUrl = selected;
        _plugins = plugins;
        _loading = false;
      });
    } on BridgeError catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.humanMessage;
        _loading = false;
      });
    }
  }

  Future<void> _selectRepo(String repoUrl) async {
    setState(() {
      _selectedRepoUrl = repoUrl;
      _loading = true;
      _error = null;
    });
    try {
      final plugins =
          await ref.read(sceneBridgeClientProvider).listRepoPlugins(repoUrl);
      if (!mounted) return;
      setState(() {
        _plugins = plugins;
        _loading = false;
      });
    } on BridgeError catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.humanMessage;
        _loading = false;
      });
    }
  }

  Future<void> _showAddRepoDialog() async {
    final urlCtrl = TextEditingController();
    final nameCtrl = TextEditingController();
    final scene = context.scene;
    String url = '';
    String name = '';
    bool? confirmed;
    try {
      confirmed = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: scene.paperRaised,
          title: Text(
            'Add Repository',
            style: TextStyle(color: scene.ink),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameCtrl,
                style: TextStyle(color: scene.ink),
                decoration: InputDecoration(
                  labelText: 'Name (optional)',
                  labelStyle: TextStyle(color: scene.inkMuted),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: urlCtrl,
                style: TextStyle(color: scene.ink),
                decoration: InputDecoration(
                  labelText: 'Repository URL (repo.json)',
                  labelStyle: TextStyle(color: scene.inkMuted),
                ),
              ),
              const SizedBox(height: 12),
              Text(
                'Only install extensions from repositories you trust.',
                style: TextStyle(color: scene.inkMuted, fontSize: 12),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: Text('Cancel', style: TextStyle(color: scene.inkMuted)),
            ),
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: Text(
                'Add',
                style: TextStyle(color: scene.cinemaRed),
              ),
            ),
          ],
        ),
      );
      url = urlCtrl.text.trim();
      name = nameCtrl.text.trim();
    } finally {
      urlCtrl.dispose();
      nameCtrl.dispose();
    }
    if (confirmed != true || url.isEmpty) return;

    setState(() => _loading = true);
    try {
      final repos = await ref.read(sceneBridgeClientProvider).addRepository(
            url,
            name: name.isEmpty ? null : name,
          );
      if (!mounted) return;
      _selectedRepoUrl = url;
      setState(() => _repos = repos);
      await _selectRepo(_selectedRepoUrl!);
    } on BridgeError catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.humanMessage;
        _loading = false;
      });
    }
  }

  Future<void> _togglePlugin(ExtensionPluginInfo plugin) async {
    setState(() => _busyPlugins.add(plugin.internalName));
    final bridge = ref.read(sceneBridgeClientProvider);
    try {
      final ok = plugin.isInstalled
          ? await bridge.uninstallPlugin(plugin.internalName)
          : await bridge.installPlugin(
              repoUrl: plugin.repoUrl,
              internalName: plugin.internalName,
              pluginUrl: plugin.pluginUrl,
              fileHash: plugin.fileHash,
            );
      if (!mounted) return;
      if (ok && _selectedRepoUrl != null) {
        final refreshed = await bridge.listRepoPlugins(_selectedRepoUrl!);
        if (!mounted) return;
        setState(() => _plugins = refreshed);
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: SceneColors.surfaceRaised,
          content: Text(
            ok
                ? (plugin.isInstalled
                    ? 'Removed ${plugin.name}'
                    : 'Installed ${plugin.name}')
                : 'Action failed for ${plugin.name}',
            style: const TextStyle(color: SceneColors.cream),
          ),
        ),
      );
    } on BridgeError catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: SceneColors.danger,
          content: Text(e.humanMessage),
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _busyPlugins.remove(plugin.internalName));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final filtered = _filter.isEmpty
        ? _plugins
        : _plugins
            .where((p) =>
                p.name.toLowerCase().contains(_filter) ||
                (p.description?.toLowerCase().contains(_filter) ?? false))
            .toList();

    return Scaffold(
      backgroundColor: SceneColors.bg,
      appBar: AppBar(
        backgroundColor: SceneColors.bg,
        foregroundColor: SceneColors.cream,
        title: const Text('Extensions'),
        actions: [
          IconButton(
            tooltip: 'Add repository',
            onPressed: _showAddRepoDialog,
            icon: const Icon(Icons.add_rounded, color: SceneColors.butter),
          ),
        ],
      ),
      body: Column(
        children: [
          if (_repos.isNotEmpty)
            SizedBox(
              height: 44,
              child: ListView.separated(
                padding: const EdgeInsets.symmetric(
                  horizontal: SceneDimens.screenPadding,
                ),
                scrollDirection: Axis.horizontal,
                itemCount: _repos.length,
                separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (_, idx) {
                  final repo = _repos[idx];
                  final selected = repo.url == _selectedRepoUrl;
                  return ChoiceChip(
                    label: Text(repo.name),
                    selected: selected,
                    selectedColor: SceneColors.butter,
                    backgroundColor: SceneColors.surfaceRaised,
                    labelStyle: TextStyle(
                      color: selected ? SceneColors.bg : SceneColors.cream,
                      fontWeight: FontWeight.w600,
                    ),
                    onSelected: (_) => _selectRepo(repo.url),
                  );
                },
              ),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(
              SceneDimens.screenPadding,
              12,
              SceneDimens.screenPadding,
              8,
            ),
            child: TextField(
              onChanged: (v) => setState(() => _filter = v.trim().toLowerCase()),
              style: const TextStyle(color: SceneColors.cream),
              decoration: InputDecoration(
                hintText: 'Filter plugins (e.g. AniVortex)…',
                hintStyle: const TextStyle(color: SceneColors.creamMuted),
                filled: true,
                fillColor: SceneColors.surface,
                prefixIcon: const Icon(
                  Icons.search_rounded,
                  color: SceneColors.creamMuted,
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(SceneDimens.radiusButton),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ),
          Expanded(
            child: _loading
                ? const Center(
                    child: CircularProgressIndicator(color: SceneColors.butter),
                  )
                : _error != null
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(20),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                _error!,
                                textAlign: TextAlign.center,
                                style: textTheme.bodyMedium,
                              ),
                              const SizedBox(height: 12),
                              OutlinedButton(
                                onPressed: _loadRepos,
                                child: const Text('Retry'),
                              ),
                            ],
                          ),
                        ),
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.all(SceneDimens.screenPadding),
                        itemCount: filtered.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 10),
                        itemBuilder: (_, idx) {
                          final plugin = filtered[idx];
                          final busy = _busyPlugins.contains(plugin.internalName);
                          return Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: SceneColors.surface,
                              borderRadius: BorderRadius.circular(
                                SceneDimens.radiusPoster,
                              ),
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        plugin.name,
                                        style: textTheme.titleLarge?.copyWith(
                                          fontSize: 16,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        'v${plugin.version}'
                                        '${plugin.language != null ? " · ${plugin.language}" : ""}'
                                        '${plugin.description != null ? " · ${plugin.description}" : ""}',
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: textTheme.bodySmall,
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 12),
                                if (busy)
                                  const SizedBox(
                                    width: 24,
                                    height: 24,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2.5,
                                      color: SceneColors.butter,
                                    ),
                                  )
                                else
                                  ElevatedButton(
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: plugin.isInstalled
                                          ? SceneColors.surfaceRaised
                                          : SceneColors.butter,
                                      foregroundColor: plugin.isInstalled
                                          ? SceneColors.cream
                                          : SceneColors.bg,
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(10),
                                      ),
                                    ),
                                    onPressed: () => _togglePlugin(plugin),
                                    child: Text(
                                      plugin.isInstalled ? 'Remove' : 'Install',
                                    ),
                                  ),
                              ],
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
