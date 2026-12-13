import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sembast/sembast_io.dart';

Future<Database> abrirBancoLocal(String nome) async {
  final pasta = await getApplicationSupportDirectory();
  return databaseFactoryIo.openDatabase(p.join(pasta.path, nome));
}
