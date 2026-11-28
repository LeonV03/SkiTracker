import 'package:http/http.dart' as http;

import 'area_store.dart';
import 'area_store_web.dart';

Future<AreaStore> createAreaStore(http.Client client) async => WebAreaStore(client);
