import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sembast/sembast_io.dart';

/// No celular os dados ficam no aparelho ao sair da conta.
const apagarAoSair = false;

Future<Database> abrirBancoLocal(String nome) async {
  final pasta = await getApplicationSupportDirectory();
  return databaseFactoryIo.openDatabase(p.join(pasta.path, nome));
}

Future<void> apagarBancoLocal(String nome) async {
  final pasta = await getApplicationSupportDirectory();
  await databaseFactoryIo.deleteDatabase(p.join(pasta.path, nome));
}
