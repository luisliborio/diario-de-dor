import 'package:sembast_web/sembast_web.dart';

Future<Database> abrirBancoLocal(String nome) =>
    databaseFactoryWeb.openDatabase(nome);
