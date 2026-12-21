import 'package:material_ui/material_ui.dart';

import '../hid/hid_service.dart';
import '../theme.dart';
import 'controller_screen.dart';
import 'widgets/logo.dart';

class ConnectScreen extends StatefulWidget {
  const ConnectScreen({super.key, required this.service});
  final HidService service;

  @override
  State<ConnectScreen> createState() => _ConnectScreenState();
}

class _ConnectScreenState extends State<ConnectScreen>
    with WidgetsBindingObserver {
  bool _open = false;
  HidService get s => widget.service;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    s.addListener(_onChange);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    s.removeListener(_onChange);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState st) {
    if (st == AppLifecycleState.resumed) s.retry();
  }

  void _onChange() {
    if (s.state == LinkState.connected && !_open && mounted) _openPad(false);
  }

  Future<void> _openPad(bool preview) async {
    _open = true;
    await Navigator.of(context).push(
      PageRouteBuilder(
        transitionDuration: const Duration(milliseconds: 250),
        pageBuilder: (_, _, _) =>
            ControllerScreen(service: s, preview: preview),
        transitionsBuilder: (_, a, _, child) =>
            FadeTransition(opacity: a, child: child),
      ),
    );
    _open = false;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(gradient: Z.bgGradient),
        child: SafeArea(
          child: ListenableBuilder(
            listenable: s,
            builder: (context, _) => LayoutBuilder(
              builder: (context, c) {
                final wide = c.maxWidth > 700;
                final left = _Hero(service: s, onPreview: () => _openPad(true));
                final right = _Panel(service: s);
                return Padding(
                  padding: const EdgeInsets.all(24),
                  child: wide
                      ? Row(
                          children: [
                            Expanded(child: left),
                            const SizedBox(width: 24),
                            Expanded(child: right),
                          ],
                        )
                      : Column(
                          children: [
                            left,
                            const SizedBox(height: 20),
                            Expanded(child: right),
                          ],
                        ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

class _Hero extends StatelessWidget {
  const _Hero({required this.service, required this.onPreview});
  final HidService service;
  final VoidCallback onPreview;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const ZephyrLogo(size: 56),
        const SizedBox(height: 18),
        ShaderMask(
          shaderCallback: (r) => Z.accentGradient.createShader(r),
          child: const Text(
            'Zephyr Pad',
            style: TextStyle(
              fontSize: 34,
              fontWeight: FontWeight.w800,
              color: Colors.white,
            ),
          ),
        ),
        const SizedBox(height: 6),
        const Text(
          'Seu celular como controle Bluetooth,\ncom a menor latência possível.',
          style: TextStyle(color: Z.muted, fontSize: 15, height: 1.4),
        ),
        const SizedBox(height: 20),
        OutlinedButton.icon(
          key: const ValueKey('preview-button'),
          onPressed: onPreview,
          icon: const Icon(Icons.gamepad_outlined, size: 18),
          label: const Text('Ver layout do controle'),
          style: OutlinedButton.styleFrom(
            foregroundColor: Z.text,
            side: const BorderSide(color: Z.stroke),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
          ),
        ),
      ],
    );
  }
}

class _Panel extends StatelessWidget {
  const _Panel({required this.service});
  final HidService service;

  @override
  Widget build(BuildContext context) {
    final s = service;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Z.surface.withValues(alpha: 0.85),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: Z.stroke),
      ),
      child: switch (s.state) {
        LinkState.unsupported => _Message(
          key: const ValueKey('state-unsupported'),
          icon: Icons.bluetooth_disabled,
          title: 'Dispositivo incompatível',
          body: 'Este aparelho não oferece o perfil Bluetooth HID (Android 9+ é necessário).',
        ),
        LinkState.needsPermission => _Message(
          key: const ValueKey('state-permission'),
          icon: Icons.lock_outline,
          title: 'Permissão necessária',
          body: 'Permita o acesso ao Bluetooth para parear com o PC.',
          action: 'Permitir',
          onAction: s.grantPermission,
        ),
        LinkState.btOff => _Message(
          key: const ValueKey('state-bt-off'),
          icon: Icons.bluetooth_disabled,
          title: 'Bluetooth desligado',
          body: 'Ligue o Bluetooth e volte ao app.',
          action: 'Abrir ajustes',
          onAction: s.openBluetoothSettings,
        ),
        LinkState.starting => const Center(
          key: ValueKey('state-starting'),
          child: CircularProgressIndicator(),
        ),
        _ => SingleChildScrollView(child: _Devices(service: s)),
      },
    );
  }
}

class _Message extends StatelessWidget {
  const _Message({
    super.key,
    required this.icon,
    required this.title,
    required this.body,
    this.action,
    this.onAction,
  });
  final IconData icon;
  final String title, body;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisAlignment: MainAxisAlignment.center,
    children: [
      Icon(icon, size: 40, color: Z.cyan),
      const SizedBox(height: 12),
      Text(
        title,
        style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
      ),
      const SizedBox(height: 6),
      Text(
        body,
        textAlign: TextAlign.center,
        style: const TextStyle(color: Z.muted),
      ),
      if (action != null) ...[
        const SizedBox(height: 16),
        FilledButton(
          key: const ValueKey('message-action'),
          onPressed: onAction,
          child: Text(action!),
        ),
      ],
    ],
  );
}

class _Devices extends StatelessWidget {
  const _Devices({required this.service});
  final HidService service;

  @override
  Widget build(BuildContext context) {
    final s = service;
    final busy = s.state == LinkState.connecting;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Conectar a um dispositivo',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 8),
        InkWell(
          key: const ValueKey('name-chip'),
          borderRadius: BorderRadius.circular(12),
          onTap: () => _editName(context, s),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Z.stroke),
              color: const Color(0xFF0F1628),
            ),
            child: Row(
              children: [
                const Icon(Icons.badge_outlined, size: 18, color: Z.cyan),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Nome visível',
                        style: TextStyle(fontSize: 11, color: Z.muted),
                      ),
                      Text(
                        s.displayName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                    ],
                  ),
                ),
                const Icon(Icons.edit_outlined, size: 18, color: Z.muted),
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),
        SizedBox(
          width: double.infinity,
          child: SegmentedButton<bool>(
            key: const ValueKey('mode-switch'),
            showSelectedIcon: false,
            segments: const [
              ButtonSegment(value: true, label: Text('Windows · Xbox')),
              ButtonSegment(value: false, label: Text('Android / outros')),
            ],
            selected: {s.xinput},
            onSelectionChanged: (v) => s.setXInput(v.first),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          s.xinput
              ? 'Bluetooth LE: o Windows reconhece como controle Xbox (XInput), sem instalar nada no PC. Mudou de modo? Esqueça o aparelho no destino e pareie de novo.'
              : 'Gamepad genérico para Android, Linux, Mac e TV. Mudou de modo? Esqueça o aparelho no destino e pareie de novo.',
          style: const TextStyle(color: Z.muted, fontSize: 11.5),
        ),
        const SizedBox(height: 10),
        if (s.xinput)
          ..._bleBody(s)
        else ...[
          const Text(
            '1. No destino (PC, celular, tablet, TV, Mac…): abra Bluetooth › Adicionar dispositivo.\n'
            '2. Aqui: toque em “Tornar visível” e escolha este celular no destino. '
            'Se preferir, pareie pelos ajustes de Bluetooth (botão ao lado).\n'
            '3. Toque no destino na lista abaixo para conectar.',
            style: TextStyle(color: Z.muted, fontSize: 12.5, height: 1.45),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  key: const ValueKey('make-discoverable'),
                  onPressed: s.makeDiscoverable,
                  icon: const Icon(Icons.visibility_outlined, size: 18),
                  label: const Text('Tornar visível'),
                ),
              ),
              const SizedBox(width: 8),
              IconButton.outlined(
                key: const ValueKey('bt-settings'),
                tooltip: 'Ajustes de Bluetooth',
                onPressed: s.openBluetoothSettings,
                icon: const Icon(Icons.settings_bluetooth),
              ),
            ],
          ),
          const SizedBox(height: 12),
          s.devices.isEmpty
              ? const Padding(
                  padding: EdgeInsets.symmetric(vertical: 24),
                  child: Center(
                    child: Text(
                      'Nenhum dispositivo pareado ainda.',
                      style: TextStyle(color: Z.muted),
                    ),
                  ),
                )
              : ListView.separated(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: s.devices.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (_, i) {
                    final d = s.devices[i];
                    final isThis = busy && s.hostAddress == d.address;
                    return Material(
                      color: const Color(0xFF0F1628),
                      borderRadius: BorderRadius.circular(14),
                      child: InkWell(
                        key: ValueKey('device-${d.address}'),
                        borderRadius: BorderRadius.circular(14),
                        onTap: busy ? null : () => s.connect(d.address),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 12,
                          ),
                          child: Row(
                            children: [
                              Icon(
                                d.isComputer
                                    ? Icons.computer
                                    : d.isPhone
                                    ? Icons.smartphone
                                    : d.isHost
                                    ? Icons.tv
                                    : Icons.bluetooth,
                                color: d.isHost ? Z.cyan : Z.muted,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  d.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                              if (isThis)
                                const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              else
                                const Icon(Icons.chevron_right, color: Z.muted),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
        ],
      ],
    );
  }
}

Future<void> _editName(BuildContext context, HidService s) async {
  final ctrl = TextEditingController(text: s.displayName);
  await showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: Z.surface,
      title: const Text('Nome do controle'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            key: const ValueKey('name-field'),
            controller: ctrl,
            autofocus: true,
            maxLength: 40,
            decoration: const InputDecoration(border: OutlineInputBorder()),
          ),
          const Text(
            'É o nome Bluetooth que os outros aparelhos enxergam. '
            'Se já pareou antes, pode ser preciso parear de novo.',
            style: TextStyle(color: Z.muted, fontSize: 12),
          ),
        ],
      ),
      actions: [
        TextButton(
          key: const ValueKey('name-default'),
          onPressed: () {
            s.rename(null);
            Navigator.pop(ctx);
          },
          child: const Text('Padrão'),
        ),
        TextButton(
          key: const ValueKey('name-original'),
          onPressed: () {
            s.rename(s.originalName);
            Navigator.pop(ctx);
          },
          child: const Text('Nome original do celular'),
        ),
        FilledButton(
          key: const ValueKey('name-save'),
          onPressed: () {
            s.rename(ctrl.text);
            Navigator.pop(ctx);
          },
          child: const Text('Salvar'),
        ),
      ],
    ),
  );
}

List<Widget> _bleBody(HidService s) {
  final connecting = s.state == LinkState.connecting;
  return [
    const SizedBox(height: 4),
    const Text(
      '1. No Windows: Configurações › Bluetooth e dispositivos › Adicionar dispositivo › Bluetooth.\n'
      '2. Escolha o nome acima na lista (se já existir um pareamento antigo com esse nome, remova-o antes).\n'
      '3. Aceite o pareamento no celular. O controle abre sozinho.',
      style: TextStyle(color: Z.muted, fontSize: 12.5, height: 1.45),
    ),
    Padding(
      padding: const EdgeInsets.symmetric(vertical: 28),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(
              width: 28,
              height: 28,
              child: CircularProgressIndicator(strokeWidth: 2.5),
            ),
            const SizedBox(height: 12),
            Text(
              connecting ? 'Conectando…' : 'Aguardando o Windows…',
              key: const ValueKey('ble-waiting'),
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ],
        ),
      ),
    ),
  ];
}
