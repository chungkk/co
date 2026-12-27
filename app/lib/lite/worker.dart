// Chạy phần tính nước ở isolate riêng để màn hình không giật; hủy được giữa chừng (đi lại, ván mới, thoát).
import 'dart:async';
import 'dart:isolate';

typedef Job<A, R> = R Function(A);

void _entry<A, R>((SendPort, Job<A, R>, A) x) => Isolate.exit(x.$1, (x.$2(x.$3),));

class Worker {
  final _running = <Isolate, void Function()>{};

  bool get busy => _running.isNotEmpty;

  /// [job] phải là hàm cấp cao nhất hoặc static. Trả về null nếu bị hủy hoặc lỗi.
  Future<R?> run<A, R>(Job<A, R> job, A arg) async {
    final port = ReceivePort(), done = Completer<R?>();
    void finish([R? r]) {
      port.close();
      if (!done.isCompleted) done.complete(r);
    }

    port.listen((m) => m is (R,) ? finish(m.$1) : finish()); // onExit / onError gửi thứ khác
    final gen = _gen;
    final iso = await Isolate.spawn(_entry<A, R>, (port.sendPort, job, arg), onError: port.sendPort, onExit: port.sendPort);
    if (gen != _gen) {
      iso.kill(priority: Isolate.immediate);
      finish();
      return null;
    }
    _running[iso] = finish;
    final r = await done.future;
    _running.remove(iso);
    return r;
  }

  int _gen = 0;
  void cancel() {
    _gen++;
    for (final e in _running.entries.toList()) {
      e.key.kill(priority: Isolate.immediate);
      e.value();
    }
    _running.clear();
  }
}
