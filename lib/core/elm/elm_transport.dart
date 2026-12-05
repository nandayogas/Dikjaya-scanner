/// Lapisan transport serial (dipisah agar bisa diuji tanpa Bluetooth).
abstract class ElmTransport {
  Stream<List<int>> get input;
  void write(List<int> data);
  Future<void> close();
}
