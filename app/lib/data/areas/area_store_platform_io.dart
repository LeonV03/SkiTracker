import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

import 'area_store.dart';
import 'area_store_io.dart';

Future<AreaStore> createAreaStore(http.Client client) async =>
    IoAreaStore(await getApplicationSupportDirectory());
