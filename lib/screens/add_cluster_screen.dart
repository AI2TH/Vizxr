import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../services/cluster_state.dart';
import '../services/kubeconfig.dart';
import '../theme/lens_theme.dart';

class AddClusterScreen extends StatefulWidget {
  const AddClusterScreen({super.key});

  @override
  State<AddClusterScreen> createState() => _AddClusterScreenState();
}

class _AddClusterScreenState extends State<AddClusterScreen> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final TextEditingController _yamlController = TextEditingController();
  final TextEditingController _pathController = TextEditingController(text: '/sdcard/Linxr/k3s.yaml');
  final TextEditingController _nameController = TextEditingController(text: 'My K8s Cluster');
  final TextEditingController _serverController = TextEditingController(text: 'https://127.0.0.1:6443');
  final TextEditingController _tokenController = TextEditingController();
  final TextEditingController _clientCertController = TextEditingController();
  final TextEditingController _clientKeyController = TextEditingController();
  final TextEditingController _caCertController = TextEditingController();
  bool _insecure = false;
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    _yamlController.dispose();
    _pathController.dispose();
    _nameController.dispose();
    _serverController.dispose();
    _tokenController.dispose();
    _clientCertController.dispose();
    _clientKeyController.dispose();
    _caCertController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: LensTheme.bgDark,
      appBar: AppBar(
        backgroundColor: LensTheme.bgDark,
        elevation: 0,
        title: const Text('Add Kubernetes Cluster', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: LensTheme.cyanAccent,
          indicatorWeight: 2.5,
          labelColor: LensTheme.cyanAccent,
          unselectedLabelColor: LensTheme.textMuted,
          labelStyle: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
          tabs: const [
            Tab(text: 'Presets'),
            Tab(text: 'Kubeconfig'),
            Tab(text: 'Manual / mTLS'),
          ],
        ),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator(color: LensTheme.cyanAccent))
          : TabBarView(
              controller: _tabController,
              children: [
                _buildPresetsTab(),
                _buildYamlTab(),
                _buildManualTab(),
              ],
            ),
    );
  }

  Widget _buildPresetsTab() {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Text(
          'Quick 1-Tap Mobile Presets',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: LensTheme.textPrimary),
        ),
        const SizedBox(height: 6),
        const Text(
          'Connect immediately to local mobile Kubernetes runtimes or development workstations.',
          style: TextStyle(fontSize: 12, color: LensTheme.textMuted),
        ),
        const SizedBox(height: 16),
        _buildPresetCard(
          title: 'Auto-Detect Linxr / K3s Node',
          subtitle: 'Check /sdcard/Linxr/k3s.yaml or Downloads (falls back to Linxr preset)',
          icon: Icons.auto_awesome_rounded,
          color: LensTheme.statusAmber,
          onTap: () async {
            setState(() => _isLoading = true);
            final detected = await KubeConfig.autoDetectLinxrKubeconfig();
            if (!mounted) return;
            setState(() => _isLoading = false);

            if (detected != null) {
              await _saveAndFinish(detected);
            } else {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Direct path scan blocked/empty; using "Linxr on this phone". Use Kubeconfig -> Browse File to pick k3s.yaml.'),
                ),
              );
              await _saveAndFinish(KubeConfig.linxrOnThisPhone());
            }
          },
        ),
        const SizedBox(height: 10),
        _buildPresetCard(
          title: 'Linxr on this phone',
          subtitle: 'k3s from Linxr: tries 127.0.0.1:6443, then Linxr\'s VM at 172.16.0.2:6443',
          icon: Icons.smartphone_rounded,
          color: LensTheme.cyanAccent,
          onTap: () async {
            await _saveAndFinish(KubeConfig.linxrOnThisPhone());
          },
        ),
        const SizedBox(height: 10),
        _buildPresetCard(
          title: 'Demo Simulator Cluster',
          subtitle: 'Multi-node Lens simulation with interactive pods & logs',
          icon: Icons.view_in_ar_rounded,
          color: LensTheme.purpleAccent,
          onTap: () async {
            final config = KubeConfig(
              id: KubeConfig.demoId,
              name: 'Demo Cluster (Simulation)',
              server: 'https://demo.k8s.local',
              insecureSkipTlsVerify: true,
            );
            await _saveAndFinish(config);
          },
        ),
      ],
    );
  }

  Widget _buildPresetCard({
    required String title,
    required String subtitle,
    required IconData icon,
    required Color color,
    required VoidCallback onTap,
  }) {
    return Container(
      decoration: LensTheme.cardDecoration(
        borderColor: color.withOpacity(0.3),
        radius: 14,
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        leading: Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: color.withOpacity(0.15),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, color: color, size: 24),
        ),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: LensTheme.textPrimary)),
        subtitle: Text(subtitle, style: const TextStyle(fontSize: 11, color: LensTheme.textMuted)),
        trailing: const Icon(Icons.arrow_forward_ios_rounded, size: 14, color: LensTheme.textMuted),
        onTap: onTap,
      ),
    );
  }

  Widget _buildYamlTab() {
    return Padding(
      padding: const EdgeInsets.all(16.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _pathController,
                  style: const TextStyle(fontSize: 12, color: LensTheme.textPrimary),
                  decoration: const InputDecoration(
                    labelText: 'Load from File Path',
                    hintText: '/sdcard/Linxr/k3s.yaml',
                    isDense: true,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: LensTheme.cyanAccent,
                  foregroundColor: Colors.black,
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                ),
                onPressed: () async {
                  final path = _pathController.text.trim();
                  if (path.isEmpty) return;
                  setState(() => _isLoading = true);
                  try {
                    final config = await KubeConfig.parseFile(path);
                    await _saveAndFinish(config);
                  } catch (e) {
                    if (!mounted) return;
                    setState(() => _isLoading = false);
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text('Failed to read path (${e is FormatException ? e.message : e}). Try Browse File or Paste below.'),
                        backgroundColor: LensTheme.statusRed,
                      ),
                    );
                  }
                },
                child: const Text('LOAD FILE'),
              ),
            ],
          ),
          const SizedBox(height: 8),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _buildQuickPathChip('test_kubeconfig.yaml', '/sdcard/Download/test_kubeconfig.yaml'),
                _buildQuickPathChip('Linxr k3s.yaml', '/sdcard/Linxr/k3s.yaml'),
                _buildQuickPathChip('/sdcard/kubeconfig', '/sdcard/kubeconfig'),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Or Paste Kubeconfig (YAML / JSON):',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: LensTheme.textSecondary),
              ),
              Row(
                children: [
                  TextButton.icon(
                    style: TextButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 6)),
                    icon: const Icon(Icons.folder_open_rounded, size: 14),
                    label: const Text('Browse File', style: TextStyle(fontSize: 11)),
                    onPressed: () async {
                      setState(() => _isLoading = true);
                      try {
                        final content = await KubeConfig.pickFileContent();
                        if (!mounted) return;
                        if (content == null) {
                          setState(() => _isLoading = false);
                          return;
                        }
                        if (content.trim().isEmpty) {
                          setState(() => _isLoading = false);
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('Selected file is empty.'), backgroundColor: LensTheme.statusRed),
                          );
                          return;
                        }
                        setState(() => _yamlController.text = content);
                        final config = KubeConfig.parseKubeconfig(content);
                        await _saveAndFinish(config);
                      } catch (e) {
                        if (!mounted) return;
                        setState(() => _isLoading = false);
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text('Failed to import file: ${e is FormatException ? e.message : e}'),
                            backgroundColor: LensTheme.statusRed,
                          ),
                        );
                      }
                    },
                  ),
                  TextButton.icon(
                    style: TextButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 6)),
                    icon: const Icon(Icons.content_paste_rounded, size: 14),
                    label: const Text('Paste', style: TextStyle(fontSize: 11)),
                    onPressed: () async {
                      final data = await Clipboard.getData('text/plain');
                      if (data?.text != null && data!.text!.isNotEmpty) {
                        setState(() {
                          _yamlController.text = data.text!;
                        });
                        if (mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('Pasted from clipboard!')),
                          );
                        }
                      }
                    },
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 6),
          Expanded(
            child: Container(
              decoration: BoxDecoration(
                color: LensTheme.bgTerminal,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: LensTheme.borderSubtle),
              ),
              child: TextField(
                controller: _yamlController,
                maxLines: null,
                expands: true,
                decoration: const InputDecoration(
                  hintText: 'apiVersion: v1\nkind: Config\nclusters:\n- cluster:\n    server: https://...\n...',
                  border: InputBorder.none,
                  contentPadding: EdgeInsets.all(12),
                ),
                style: const TextStyle(fontFamily: 'monospace', fontSize: 11, color: LensTheme.textPrimary),
              ),
            ),
          ),
          const SizedBox(height: 12),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: LensTheme.cyanAccent,
              foregroundColor: Colors.black,
              padding: const EdgeInsets.symmetric(vertical: 14),
            ),
            onPressed: () async {
              final text = _yamlController.text.trim();
              if (text.isEmpty) return;
              setState(() => _isLoading = true);
              try {
                final config = KubeConfig.parseKubeconfig(text);
                await _saveAndFinish(config);
              } catch (e) {
                if (!mounted) return;
                setState(() => _isLoading = false);
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text(e is FormatException ? e.message : 'Error: $e'), backgroundColor: LensTheme.statusRed),
                );
              }
            },
            child: const Text('IMPORT KUBECONFIG', style: TextStyle(fontWeight: FontWeight.bold, letterSpacing: 0.5)),
          ),
        ],
      ),
    );
  }

  Widget _buildQuickPathChip(String label, String path) {
    return Padding(
      padding: const EdgeInsets.only(right: 6),
      child: ActionChip(
        label: Text(label, style: const TextStyle(fontSize: 10)),
        backgroundColor: LensTheme.bgInput,
        side: const BorderSide(color: LensTheme.borderSubtle),
        onPressed: () {
          setState(() => _pathController.text = path);
        },
      ),
    );
  }

  Widget _buildManualTab() {
    return ListView(
      padding: const EdgeInsets.all(16.0),
      children: [
        const Text(
          'Direct Cluster Parameters & mTLS',
          style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: LensTheme.textPrimary),
        ),
        const SizedBox(height: 14),
        TextField(
          controller: _nameController,
          decoration: const InputDecoration(labelText: 'Cluster Display Name'),
        ),
        const SizedBox(height: 10),
        TextField(
          controller: _serverController,
          decoration: const InputDecoration(labelText: 'Kubernetes API Server URL', hintText: 'https://192.168.1.100:6443'),
        ),
        const SizedBox(height: 10),
        TextField(
          controller: _tokenController,
          maxLines: 2,
          decoration: const InputDecoration(labelText: 'Bearer Token (Optional)'),
        ),
        const SizedBox(height: 10),
        TextField(
          controller: _clientCertController,
          maxLines: 2,
          decoration: const InputDecoration(labelText: 'Client Certificate PEM / base64 (Optional)'),
        ),
        const SizedBox(height: 10),
        TextField(
          controller: _clientKeyController,
          maxLines: 2,
          decoration: const InputDecoration(labelText: 'Client Private Key PEM / base64 (Optional)'),
        ),
        const SizedBox(height: 10),
        TextField(
          controller: _caCertController,
          maxLines: 2,
          decoration: const InputDecoration(labelText: 'Cluster CA Certificate PEM / base64 (Optional)'),
        ),
        const SizedBox(height: 10),
        SwitchListTile(
          title: const Text('Skip TLS Certificate Verification', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
          subtitle: const Text(
            'Insecure: anyone on the network path can read your credentials. Prefer pasting the cluster CA above.',
            style: TextStyle(fontSize: 11, color: LensTheme.textMuted),
          ),
          value: _insecure,
          activeColor: LensTheme.cyanAccent,
          onChanged: (val) => setState(() => _insecure = val),
        ),
        const SizedBox(height: 16),
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: LensTheme.cyanAccent,
            foregroundColor: Colors.black,
            padding: const EdgeInsets.symmetric(vertical: 14),
          ),
          onPressed: () async {
            final name = _nameController.text.trim();
            final server = _serverController.text.trim();
            final token = _tokenController.text.trim();
            final clientCert = _clientCertController.text.trim();
            final clientKey = _clientKeyController.text.trim();
            final caCert = _caCertController.text.trim();
            if (name.isEmpty || server.isEmpty) return;

            final config = KubeConfig(
              name: name,
              server: server,
              token: token.isNotEmpty ? token : null,
              clientCertData: clientCert.isNotEmpty ? clientCert : null,
              clientKeyData: clientKey.isNotEmpty ? clientKey : null,
              caCert: caCert.isNotEmpty ? caCert : null,
              insecureSkipTlsVerify: _insecure,
            );
            await _saveAndFinish(config);
          },
          child: const Text('SAVE & CONNECT', style: TextStyle(fontWeight: FontWeight.bold, letterSpacing: 0.5)),
        ),
      ],
    );
  }

  Future<void> _saveAndFinish(KubeConfig config) async {
    setState(() => _isLoading = true);
    final clusterState = context.read<ClusterState>();
    await clusterState.addConfig(config);
    if (!mounted) return;
    Navigator.pop(context);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Connected to "${config.name}"')),
    );
  }
}
