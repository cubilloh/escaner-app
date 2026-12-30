import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import 'pedido.dart';
import 'productos.dart';

void main() => runApp(const EscanerApp());

class EscanerApp extends StatelessWidget {
  const EscanerApp({super.key, this.cargar = cargarCatalogo});
  final Future<Catalogo> Function() cargar;

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Super Ever',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF0B6B3A))),
        home: PantallaEscaner(cargar: cargar),
      );
}

class PantallaEscaner extends StatefulWidget {
  const PantallaEscaner({super.key, required this.cargar});
  final Future<Catalogo> Function() cargar;

  @override
  State<PantallaEscaner> createState() => _PantallaEscanerState();
}

class _PantallaEscanerState extends State<PantallaEscaner> with WidgetsBindingObserver {
  // La camara la maneja Android directamente; no pasa por Chrome.
  final camara = MobileScannerController(
    detectionTimeoutMs: 150,
    formats: const [BarcodeFormat.ean13, BarcodeFormat.ean8, BarcodeFormat.upcA],
  );
  final pedido = Pedido();
  final filtro = FiltroRepetidos();
  Catalogo? catalogo;
  String aviso = 'Cargando productos…';
  bool error = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    actualizar();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    unawaited(camara.dispose());
    super.dispose();
  }

  // Apagar la camara al salir de la app y encenderla al volver.
  @override
  void didChangeAppLifecycleState(AppLifecycleState estado) {
    if (!camara.value.hasCameraPermission) return;
    if (estado == AppLifecycleState.resumed) unawaited(camara.start());
    if (estado == AppLifecycleState.inactive) unawaited(camara.stop());
  }

  Future<void> actualizar() async {
    final nuevo = await widget.cargar();
    if (!mounted) return;
    setState(() {
      catalogo = nuevo;
      aviso = '${nuevo.origen} · ${nuevo.cantidad} productos';
      error = false;
    });
  }

  void alDetectar(BarcodeCapture captura) {
    final codigo = captura.barcodes.firstOrNull?.rawValue;
    if (codigo == null || catalogo == null || !filtro.esNuevo(codigo, DateTime.now())) return;
    final producto = catalogo!.buscar(codigo);
    unawaited(HapticFeedback.mediumImpact());
    setState(() {
      error = producto == null;
      if (producto == null) {
        aviso = 'El código $codigo no está en la lista.';
      } else {
        pedido.agregarEscaneado(producto);
        aviso = '${producto.nombre}\n${colones(producto.precio)}';
      }
    });
  }

  Future<void> copiar() async {
    final cliente = await showDialog<String>(context: context, builder: (_) => const _PedirCliente());
    if (cliente == null) return;
    await Clipboard.setData(ClipboardData(text: crearMensaje(cliente, pedido)));
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('Pedido copiado. Pegalo en WhatsApp.')));
  }

  Future<void> vaciar() async {
    final si = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('¿Vaciar el pedido?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Vaciar')),
        ],
      ),
    );
    if (si == true && mounted) setState(pedido.lineas.clear);
  }

  @override
  Widget build(BuildContext context) {
    final colores = Theme.of(context).colorScheme;
    final hay = pedido.lineas.isNotEmpty;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Super Ever'),
        actions: [
          IconButton(onPressed: actualizar, tooltip: 'Actualizar precios', icon: const Icon(Icons.refresh)),
          IconButton(
              onPressed: () => unawaited(camara.toggleTorch()), tooltip: 'Luz', icon: const Icon(Icons.flashlight_on)),
          IconButton(
              onPressed: hay ? vaciar : null, tooltip: 'Vaciar pedido', icon: const Icon(Icons.delete_outline)),
        ],
      ),
      body: SafeArea(
        child: Column(children: [
          SizedBox(
            height: 230,
            width: double.infinity,
            child: MobileScanner(
              controller: camara,
              onDetect: alDetectar,
              errorBuilder: (context, e) => Center(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Text(
                    e.errorCode == MobileScannerErrorCode.permissionDenied
                        ? 'Falta el permiso de cámara. Activalo en Ajustes > Aplicaciones > Super Ever.'
                        : 'No se pudo abrir la cámara (${e.errorCode.name}).',
                    textAlign: TextAlign.center,
                  ),
                ),
              ),
            ),
          ),
          Container(
            width: double.infinity,
            color: error ? colores.errorContainer : colores.primaryContainer,
            padding: const EdgeInsets.all(14),
            child: Text(aviso, style: Theme.of(context).textTheme.titleMedium),
          ),
          Expanded(
            child: !hay
                ? const Center(child: Text('Escaneá un producto para empezar.'))
                : ListView(children: [
                    for (final l in pedido.lineas)
                      ListTile(
                        key: ValueKey(l.producto.codigo),
                        title: Text(l.producto.nombre),
                        subtitle: Text('${colones(l.producto.precio)} c/u · ${colones(l.total)}'),
                        trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                          IconButton(
                              onPressed: () => setState(() => pedido.cambiar(l.producto, -1)),
                              tooltip: 'Quitar uno',
                              icon: const Icon(Icons.remove)),
                          Text('${l.cantidad}', style: Theme.of(context).textTheme.titleMedium),
                          IconButton(
                              onPressed: () => setState(() => pedido.cambiar(l.producto, 1)),
                              tooltip: 'Agregar uno',
                              icon: const Icon(Icons.add)),
                        ]),
                      ),
                  ]),
          ),
          Padding(
            padding: const EdgeInsets.all(14),
            child: Row(children: [
              Expanded(
                  child: Text('Total ${colones(pedido.total)}', style: Theme.of(context).textTheme.titleLarge)),
              FilledButton.icon(
                  onPressed: hay ? copiar : null, icon: const Icon(Icons.copy), label: const Text('Copiar pedido')),
            ]),
          ),
        ]),
      ),
    );
  }
}

class _PedirCliente extends StatefulWidget {
  const _PedirCliente();
  @override
  State<_PedirCliente> createState() => _PedirClienteState();
}

class _PedirClienteState extends State<_PedirCliente> {
  final nombre = TextEditingController();

  @override
  void dispose() {
    nombre.dispose();
    super.dispose();
  }

  void listo() {
    if (nombre.text.trim().isNotEmpty) Navigator.pop(context, nombre.text.trim());
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text('¿Para quién es el pedido?'),
        content: TextField(
            controller: nombre,
            autofocus: true,
            maxLength: 60,
            textCapitalization: TextCapitalization.words,
            onSubmitted: (_) => listo(),
            decoration: const InputDecoration(labelText: 'Cliente o negocio')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
          FilledButton(onPressed: listo, child: const Text('Copiar')),
        ],
      );
}
