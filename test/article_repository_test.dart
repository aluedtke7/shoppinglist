import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:pocketbase/pocketbase.dart';
import 'package:shoppinglist/service/article_repository.dart';

/// Records realtime (un)subscriptions instead of opening a connection to a server.
class FakeRecordService extends RecordService {
  FakeRecordService(super.client, super.collectionIdOrName);

  final listeners = <RecordSubscriptionFunc>[];
  var unsubscribeAllCalls = 0;

  @override
  Future<UnsubscribeFunc> subscribe(
    String topic,
    RecordSubscriptionFunc callback, {
    String? expand,
    String? filter,
    String? fields,
    Map<String, dynamic> query = const {},
    Map<String, String> headers = const {},
  }) async {
    listeners.add(callback);
    return () async => listeners.remove(callback);
  }

  /// The articles on the server.
  var records = <RecordModel>[];
  final updates = <String, Map<String, dynamic>>{};
  String? lastFilter;

  @override
  Future<List<RecordModel>> getFullList({
    int batch = 1000,
    String? expand,
    String? filter,
    String? sort,
    String? fields,
    Map<String, dynamic> query = const {},
    Map<String, String> headers = const {},
  }) async {
    lastFilter = filter;
    return records;
  }

  @override
  Future<RecordModel> update(
    String id, {
    Map<String, dynamic> body = const {},
    Map<String, dynamic> query = const {},
    List<http.MultipartFile> files = const [],
    Map<String, String> headers = const {},
    String? expand,
    String? fields,
  }) async {
    updates[id] = body;
    return RecordModel();
  }

  @override
  Future<void> unsubscribe([String topic = '']) async => unsubscribeAllCalls++;

  void emit(String action, Map<String, dynamic> record) {
    for (final listener in List.of(listeners)) {
      listener(RecordSubscriptionEvent(action: action, record: RecordModel(record)));
    }
  }
}

class FakePocketBase extends PocketBase {
  FakePocketBase() : super('http://localhost:8090');

  late final service = FakeRecordService(this, 'shoppinglist');

  @override
  RecordService collection(String collectionIdOrName) => service;
}

void main() {
  late FakePocketBase pb;
  late ArticleRepository repository;
  late int changes;
  final page = Object();

  setUp(() {
    pb = FakePocketBase();
    changes = 0;
    repository = ArticleRepository(pbSync: () => pb, ensurePb: () async => true, onChange: () => changes++);
  });

  test('shows articles changed on another device', () async {
    await repository.subscribeActive(page);

    pb.service.emit('create', {'id': '1', 'article': 'Milch', 'amount': 2, 'active': true});

    expect(repository.active.single.article, 'Milch');
    expect(changes, 1);
  });

  test('ends the shopping with the current articles and keeps their other fields', () async {
    // In the local list the article still has its old name, and the second one is missing.
    await repository.subscribeActive(page);
    pb.service.emit('create', {'id': '1', 'article': 'Milch', 'active': true, 'inCart': true});
    pb.service.records = [
      RecordModel({'id': '1', 'article': 'Hafermilch', 'active': true, 'inCart': true}),
      RecordModel({'id': '2', 'article': 'Brot', 'active': true, 'inCart': true}),
    ];

    await repository.endShopping();

    expect(pb.service.lastFilter, 'active = true && inCart = true');
    expect(pb.service.updates, {
      '1': {'inCart': false, 'active': false},
      '2': {'inCart': false, 'active': false},
    });
  });

  test('subscribes only once when called repeatedly', () async {
    await Future.wait([repository.subscribeActive(page), repository.subscribeActive(page)]);
    await repository.subscribeActive(page);

    expect(pb.service.listeners, hasLength(1));
  });

  test('removes only its own listener when unsubscribing', () async {
    void otherListener(RecordSubscriptionEvent e) {}
    await pb.service.subscribe('*', otherListener);
    await repository.subscribeActive(page);

    await repository.unsubscribeActive(page);

    expect(pb.service.listeners, [otherListener]);
    expect(pb.service.unsubscribeAllCalls, 0);
  });

  test('stays subscribed when a new page subscribes before the old one unsubscribes', () async {
    await repository.resubscribeActive(page);
    final newPage = Object();
    final resubscribed = repository.resubscribeActive(newPage);
    await repository.unsubscribeActive(page);
    await resubscribed;

    expect(pb.service.listeners, hasLength(1));

    await repository.unsubscribeActive(newPage);
    expect(pb.service.listeners, isEmpty);
  });

  test('does not subscribe again when the page is closed while resubscribing', () async {
    await repository.subscribeActive(page);
    final resubscribed = repository.resubscribeActive(page);
    await repository.unsubscribeActive(page);
    await resubscribed;

    expect(pb.service.listeners, isEmpty);
  });

  test('replaces the subscription by a fresh one when resubscribing', () async {
    await repository.subscribeActive(page);
    final oldListener = pb.service.listeners.single;

    await repository.resubscribeActive(page);

    expect(pb.service.listeners, hasLength(1));
    expect(pb.service.listeners.single, isNot(same(oldListener)));
  });
}
