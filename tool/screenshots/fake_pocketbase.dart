import 'dart:convert';
import 'dart:io';

/// A read-only stand-in for a PocketBase server, filled with demo data for the screenshots.
class FakePocketBase {
  FakePocketBase._(this._server) {
    _server.listen(_handle);
  }

  final HttpServer _server;

  /// When false, the health check fails and the app shows the "no connection" icon.
  bool isHealthy = true;

  int get port => _server.port;

  static Future<FakePocketBase> start() async =>
      FakePocketBase._(await HttpServer.bind(InternetAddress.loopbackIPv4, 0));

  Future<void> stop() => _server.close(force: true);

  Future<void> _handle(HttpRequest request) async {
    await request.drain<void>();
    final segments = request.uri.pathSegments;
    switch (segments) {
      case ['api', 'health']:
        _sendJson(request, {'code': isHealthy ? 200 : 503}, status: isHealthy ? 200 : 503);
      case ['api', 'collections', 'users', 'auth-with-password']:
        _sendJson(request, {
          'token': _token,
          'record': {'id': 'user1', 'collectionName': 'users', 'name': 'Anna'},
        });
      case ['api', 'realtime'] when request.method == 'GET':
        // The connection stays open, but nobody ever changes the demo data.
        request.response
          ..bufferOutput = false
          ..headers.contentType = ContentType('text', 'event-stream')
          ..write('id:demo\nevent:PB_CONNECT\ndata:{"clientId":"demo"}\n\n');
      case ['api', 'realtime']:
        request.response.statusCode = HttpStatus.noContent;
        await request.response.close();
      case ['api', 'collections', final name, 'records'] when request.method == 'GET' && _collections.containsKey(name):
        final filter = request.uri.queryParameters['filter'] ?? '';
        final items = _collections[name]!.where((record) => _matches(record, filter)).toList();
        _sendJson(request, {
          'page': 1,
          'perPage': 1000,
          'totalItems': items.length,
          'totalPages': 1,
          'items': items,
        });
      default:
        _sendJson(request, {'message': 'not supported by the fake server'}, status: HttpStatus.notFound);
    }
  }

  void _sendJson(HttpRequest request, Object body, {int status = HttpStatus.ok}) {
    request.response
      ..statusCode = status
      ..headers.contentType = ContentType.json
      ..write(jsonEncode(body))
      ..close();
  }

  /// Knows only the filters used by the app: all `=` conditions and at least one of the `~` conditions must match.
  static bool _matches(Map<String, Object> record, String filter) {
    final equals = RegExp(r'(\w+) = "?(\w+)"?').allMatches(filter);
    final contains = RegExp(r'(\w+) ~ "([^"]*)"').allMatches(filter);
    return equals.every((m) => '${record[m[1]]}' == m[2]) &&
        (contains.isEmpty || contains.any((m) => '${record[m[1]]}'.toLowerCase().contains(m[2]!.toLowerCase())));
  }
}

/// A token that is valid until 2100, as far as the client can tell.
final _token = ['{}', '{"exp":4102444800}', 'x'].map((part) => base64Url.encode(utf8.encode(part))).join('.');

final _collections = <String, List<Map<String, Object>>>{
  'shoppinglist': [
    _article('apples', 'Farmers market', 'Apples', amount: 6, active: true),
    _article('carrots', 'Farmers market', 'Carrots', active: true),
    _article('milk', 'Supermarket', 'Milk', amount: 2, active: true),
    _article('spaghetti', 'Supermarket', 'Spaghetti', active: true),
    _article('toothpaste', 'Drugstore', 'Toothpaste', active: true),
    _article('bread', 'Bakery', 'Brown bread', active: true, inCart: true),
    _article('butter', 'Supermarket', 'Butter', active: true, inCart: true),
    _article('baguette', 'Bakery', 'Baguette'),
    _article('shampoo', 'Drugstore', 'Shampoo'),
    _article('eggs', 'Farmers market', 'Eggs', amount: 10),
    _article('potatoes', 'Farmers market', 'Potatoes'),
    _article('tomatoes', 'Farmers market', 'Tomatoes', amount: 4),
    _article('cheddar', 'Supermarket', 'Cheddar cheese'),
    _article('cream_cheese', 'Supermarket', 'Cream cheese'),
    _article('flour', 'Supermarket', 'Flour'),
    _article('minced_meat', 'Supermarket', 'Minced meat'),
    _article('parmesan', 'Supermarket', 'Parmesan cheese'),
    _article('puree', 'Supermarket', 'Tomato puree'),
  ],
  'recipes': [
    {'id': 'pancakes', 'name': 'Pancakes', 'notes': 'Best with maple syrup'},
    {'id': 'potato_soup', 'name': 'Potato soup', 'notes': 'Serve with fresh bread'},
    {'id': 'bolognese', 'name': 'Spaghetti bolognese', 'notes': 'For 4 persons'},
  ],
  'recipe_articles': [
    _link('pancakes', 'eggs', 3),
    _link('pancakes', 'flour', 1),
    _link('pancakes', 'milk', 1),
    _link('potato_soup', 'potatoes', 1),
    _link('potato_soup', 'carrots', 1),
    _link('bolognese', 'spaghetti', 1),
    _link('bolognese', 'minced_meat', 1),
    _link('bolognese', 'puree', 2),
    _link('bolognese', 'parmesan', 1),
  ],
};

Map<String, Object> _article(
  String id,
  String shop,
  String article, {
  int amount = 1,
  bool active = false,
  bool inCart = false,
}) =>
    {'id': id, 'shop': shop, 'article': article, 'amount': amount, 'active': active, 'inCart': inCart};

Map<String, Object> _link(String recipe, String article, int quantity) =>
    {'id': '$recipe-$article', 'recipe': recipe, 'article': article, 'quantity': quantity};
