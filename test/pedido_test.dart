import 'dart:io';

import 'package:escaner_app/pedido.dart';
import 'package:escaner_app/productos.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final catalogo = Catalogo(leerProductos(File('assets/productos.js').readAsStringSync()), 'prueba');

  test('lee productos.js y encuentra codigos con o sin cero inicial', () {
    expect(catalogo.cantidad, greaterThan(0));
    expect(catalogo.buscar('064144004126')!.precio, 4675);
    expect(catalogo.buscar('0064144004126')!.codigo, '064144004126');
    expect(catalogo.buscar('999'), isNull);
  });

  test('suma, resta y arma el mensaje para caja', () {
    final pedido = Pedido();
    final capullo = catalogo.buscar('7441007227305')!;
    pedido.agregarEscaneado(capullo);
    pedido.agregarEscaneado(catalogo.buscar('064144004126')!);
    pedido.agregarEscaneado(capullo);
    expect(pedido.lineas.first.cantidad, 2);
    expect(pedido.total, 15075);
    expect(colones(1234567), '₡1 234 567');
    final mensaje = crearMensaje('Cabinas Ñandú (Sur)', pedido);
    expect(mensaje, contains('#pedido=7441007227305x2-064144004126x1&cliente=Cabinas%20%C3%91and%C3%BA%20%28Sur%29'));
    pedido.cambiar(capullo, -2);
    expect(pedido.lineas.length, 1);
  });

  test('no cuenta dos veces el mismo codigo mientras sigue en camara', () {
    final f = FiltroRepetidos(), t = DateTime(2026);
    expect(f.esNuevo('1', t), isTrue);
    expect(f.esNuevo('1', t.add(const Duration(seconds: 1))), isFalse);
    expect(f.esNuevo('1', t.add(const Duration(seconds: 2))), isFalse);
    expect(f.esNuevo('1', t.add(const Duration(seconds: 4))), isTrue);
  });
}
