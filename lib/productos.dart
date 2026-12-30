// De donde salen los productos: la misma lista (productos.js) que usa la pagina web.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart' show rootBundle;

// GitHub pone aqui el usuario dueño del repo al compilar (ver .github/workflows/apk.yml).
const usuario = String.fromEnvironment('USUARIO');
const direccionWeb = 'https://$usuario.github.io/escanea-super-ever';

class Producto {
  const Producto(this.codigo, this.nombre, this.precio);
  final String codigo;
  final String nombre;
  final int precio; // precio final, con IVA, en colones
}

// Los lectores a veces agregan o quitan ceros al inicio. Para comparar, los ignoramos.
String sinCeros(String codigo) => codigo.trim().replaceFirst(RegExp(r'^0+'), '');

class Catalogo {
  Catalogo(List<Producto> productos, this.origen)
      : _porCodigo = {for (final p in productos) sinCeros(p.codigo): p};
  final Map<String, Producto> _porCodigo;
  final String origen;

  int get cantidad => _porCodigo.length;
  Producto? buscar(String codigo) => _porCodigo[sinCeros(codigo)];
}

// productos.js es JavaScript: nos quedamos con la lista [...] y quitamos la ultima coma.
List<Producto> leerProductos(String texto) {
  final inicio = texto.indexOf('[', texto.indexOf('PRODUCTOS'));
  final fin = texto.lastIndexOf(']');
  final lista = texto.substring(inicio, fin + 1).replaceFirst(RegExp(r',\s*\]$'), ']');
  return [
    for (final p in jsonDecode(lista) as List)
      Producto(p['codigo'] as String, p['nombre'] as String, (p['precio'] as num).round()),
  ];
}

// 1. Precios de internet.  2. Si no hay señal, los ultimos descargados.  3. Los que trae la app.
Future<Catalogo> cargarCatalogo() async {
  final guardado = File('${Directory.systemTemp.path}/productos.js');
  if (usuario.isNotEmpty) {
    final cliente = HttpClient()..connectionTimeout = const Duration(seconds: 8);
    try {
      final texto = await _descargar(cliente).timeout(const Duration(seconds: 15));
      final productos = leerProductos(texto);
      await guardado.writeAsString(texto);
      return Catalogo(productos, 'Precios actualizados');
    } catch (_) {
      // Sin internet o con error: seguimos con el plan 2.
    } finally {
      cliente.close(force: true);
    }
  }
  try {
    final productos = leerProductos(await guardado.readAsString());
    final f = await guardado.lastModified();
    return Catalogo(productos, 'Sin conexión: precios del ${f.day}/${f.month}/${f.year}');
  } catch (_) {
    return Catalogo(leerProductos(await rootBundle.loadString('assets/productos.js')),
        'Sin conexión: precios que venían con la app');
  }
}

Future<String> _descargar(HttpClient cliente) async {
  // El numero al final evita recibir una copia vieja.
  final url = Uri.parse('$direccionWeb/productos.js?t=${DateTime.now().millisecondsSinceEpoch}');
  final respuesta = await (await cliente.getUrl(url)).close();
  if (respuesta.statusCode != 200) throw HttpException('${respuesta.statusCode}');
  return respuesta.transform(utf8.decoder).join();
}
