import 'package:echoes_of_logic/data/services/asset_byte_source.dart';
import 'package:echoes_of_logic/data/services/image_decoder.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('real Pathmere map asset', () {
    test('decodes Village_1.png to 1600x1200', () async {
      const byteSource = RootBundleAssetByteSource();
      const decoder = FlutterImageDecoder();
      final bytes = await byteSource.readBytes(
        'assets/maps/regions/pathmere/Village_1.png',
      );
      final image = await decoder.decode(bytes);
      expect(image.width, 1600);
      expect(image.height, 1200);
      image.dispose();
    });
  });
}
