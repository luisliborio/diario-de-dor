import 'package:sembast_web/sembast_web.dart';

/// O computador pode ser de outra pessoa: sair apaga a cópia local.
const apagarAoSair = true;

Future<Database> abrirBancoLocal(String nome) =>
    databaseFactoryWeb.openDatabase(nome);

Future<void> apagarBancoLocal(String nome) =>
    databaseFactoryWeb.deleteDatabase(nome);
