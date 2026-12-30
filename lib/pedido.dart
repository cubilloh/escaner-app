// El pedido y el mensaje que entiende caja.html (igual al que manda la pagina web).
import 'productos.dart';

class Linea {
  Linea(this.producto);
  final Producto producto;
  int cantidad = 1;
  int get total => producto.precio * cantidad;
}

class Pedido {
  final List<Linea> lineas = [];
  int get total => lineas.fold(0, (suma, l) => suma + l.total);

  // El ultimo producto tocado queda de primero, para verlo sin buscarlo.
  void cambiar(Producto p, int diferencia) {
    final i = lineas.indexWhere((l) => l.producto.codigo == p.codigo);
    if (i < 0) {
      if (diferencia > 0) lineas.insert(0, Linea(p)..cantidad = diferencia);
      return;
    }
    lineas[i].cantidad += diferencia;
    if (lineas[i].cantidad <= 0) lineas.removeAt(i);
  }

  void agregarEscaneado(Producto p) {
    cambiar(p, 1);
    final i = lineas.indexWhere((l) => l.producto.codigo == p.codigo);
    lineas.insert(0, lineas.removeAt(i));
  }
}

String colones(int n) =>
    '₡${n.toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+$)'), (_) => ' ')}';

String crearMensaje(String cliente, Pedido pedido) {
  final codigos = pedido.lineas.map((l) => '${l.producto.codigo}x${l.cantidad}').join('-');
  // Codificar tambien los signos que podrian cortar el enlace en WhatsApp.
  final nombre = Uri.encodeComponent(cliente).replaceAllMapped(RegExp(r"[!'()*.~]"),
      (m) => '%${m[0]!.codeUnitAt(0).toRadixString(16)}');
  return [
    'Pedido de: $cliente',
    '',
    for (final l in pedido.lineas) '${l.cantidad} x ${l.producto.nombre} - ${colones(l.total)}',
    '',
    'Total aproximado: ${colones(pedido.total)}',
    '',
    'Para uso del súper: $direccionWeb/caja.html#pedido=$codigos&cliente=$nombre',
  ].join('\n');
}

// Evita contar varias veces el mismo codigo mientras sigue frente a la camara.
class FiltroRepetidos {
  String _ultimo = '';
  DateTime _visto = DateTime.fromMillisecondsSinceEpoch(0);

  bool esNuevo(String codigo, DateTime ahora) {
    final repetido =
        codigo == _ultimo && ahora.difference(_visto) < const Duration(milliseconds: 1500);
    _ultimo = codigo;
    _visto = ahora;
    return !repetido;
  }
}
