import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:sembast/sembast.dart';

import 'analises.dart';
import 'registro.dart';
import 'remoto.dart';

enum EstadoSync { sincronizado, enviando, pendente, semConexao }

/// Guarda os registros no aparelho e sincroniza com o banco online.
///
/// Toda alteração é gravada primeiro no aparelho, então o app funciona sem
/// internet. O envio acontece logo depois, e de novo sempre que o app volta
/// para a frente. Em conflito, vale a edição mais recente.
class Diario extends ChangeNotifier {
  Diario(
    this._db,
    this._remoto, {
    this.espera = const Duration(milliseconds: 1200),
  });

  final Database _db;
  final Remoto? _remoto;
  final Duration espera;
  final _registros = stringMapStoreFactory.store('registros');
  final _meta = StoreRef<String, String>('meta');

  final Map<String, Registro> _dias = {};
  EstadoSync _estado = EstadoSync.sincronizado;
  Timer? _timer;
  Future<void>? _emCurso;
  bool _descartado = false;

  Parametros _parametros = const Parametros();

  Map<String, Registro> get dias => Map.unmodifiable(_dias);
  Parametros get parametros => _parametros;
  EstadoSync get estado => _estado;

  Registro dia(String chave) => _dias[chave] ?? Registro(data: chave);

  Future<void> carregar() async {
    for (final r in await _registros.find(_db)) {
      _dias[r.key] = Registro.doLocal(r.value);
    }
    final palavras = await _meta.record('palavras_medicacao').get(_db);
    if (palavras != null) _parametros = Parametros(palavrasMedicacao: palavras);
    _atualizarEstado();
    notifyListeners();
  }

  Future<void> alterar(String chave, String campo, Object? valor) async {
    final r = dia(chave).com(campo, valor);
    _dias[chave] = r;
    _estado = EstadoSync.pendente;
    notifyListeners();
    await _registros.record(chave).put(_db, r.paraLocal());
    if (_remoto != null) _agendar();
  }

  /// Grava de uma vez os dias vindos da planilha. Dias já registrados pelo
  /// app não são substituídos; devolve quantos dias foram gravados.
  Future<int> importar(List<Registro> novos) async {
    var gravados = 0;
    final agora = DateTime.now().toUtc();
    await _db.transaction((tx) async {
      for (final n in novos) {
        final atual = _dias[n.data];
        if (atual != null && atual.registrado && atual.origem == 'app') {
          continue;
        }
        final r = Registro(
          data: n.data,
          valores: n.valores,
          atualizadoEm: agora,
          origem: 'importacao',
          pendente: true,
        );
        _dias[n.data] = r;
        await _registros.record(n.data).put(tx, r.paraLocal());
        gravados++;
      }
    });
    _atualizarEstado();
    notifyListeners();
    if (_remoto != null) await sincronizar();
    return gravados;
  }

  /// Quantos dos dias informados já foram registrados pelo app e serão mantidos.
  int jaNoApp(List<Registro> novos) => novos.where((n) {
    final a = _dias[n.data];
    return a != null && a.registrado && a.origem == 'app';
  }).length;

  Future<void> _guardarParametros(Map<String, dynamic> a) async {
    _parametros = Parametros(
      janelaCurta: (a['janela_curta'] as int?) ?? 7,
      janelaLonga: (a['janela_longa'] as int?) ?? 28,
      treinosCurta: (a['treinos_curta'] as int?) ?? 5,
      treinosLonga: (a['treinos_longa'] as int?) ?? 20,
      densidadeDias: (a['densidade_dias'] as int?) ?? 14,
      palavrasMedicacao: (a['palavras_medicacao'] as String?) ?? '',
    );
    await _meta
        .record('palavras_medicacao')
        .put(_db, _parametros.palavrasMedicacao);
  }

  /// Palavras que marcam mudança de medicação na observação (ex.: nomes de remédios).
  Future<void> definirPalavrasMedicacao(String palavras) async {
    await _guardarParametros({
      'janela_curta': _parametros.janelaCurta,
      'janela_longa': _parametros.janelaLonga,
      'treinos_curta': _parametros.treinosCurta,
      'treinos_longa': _parametros.treinosLonga,
      'densidade_dias': _parametros.densidadeDias,
      'palavras_medicacao': palavras.trim(),
    });
    notifyListeners();
    try {
      await _remoto?.salvarAjustes({'palavras_medicacao': palavras.trim()});
    } catch (_) {
      // Fica guardado no aparelho; o banco recebe na próxima vez.
    }
  }

  void _agendar() {
    _timer?.cancel();
    _timer = Timer(espera, () => sincronizar());
  }

  /// Envia o que está pendente e traz o que mudou no banco.
  Future<void> sincronizar() {
    return _emCurso ??= _sincronizar().whenComplete(() => _emCurso = null);
  }

  Future<void> _sincronizar() async {
    final remoto = _remoto;
    if (remoto == null || _descartado) return;
    _estado = EstadoSync.enviando;
    notifyListeners();
    try {
      final pendentes = _dias.values.where((r) => r.pendente).toList();
      await remoto.enviar([for (final r in pendentes) r.paraBanco()]);
      for (final r in pendentes) {
        final atual = _dias[r.data];
        if (atual != null && atual.atualizadoEm == r.atualizadoEm) {
          _dias[r.data] = atual.enviado();
          await _registros.record(r.data).put(_db, _dias[r.data]!.paraLocal());
        }
      }

      final ultimo = await _meta.record('ultimo_recebido').get(_db);
      final novos = await remoto.buscarDesde(
        ultimo == null ? null : DateTime.parse(ultimo),
      );
      DateTime? maior;
      for (final linha in novos) {
        final r = Registro.doBanco(linha);
        final local = _dias[r.data];
        if (local == null || r.atualizadoEm.isAfter(local.atualizadoEm)) {
          _dias[r.data] = r;
          await _registros.record(r.data).put(_db, r.paraLocal());
        }
        if (maior == null || r.atualizadoEm.isAfter(maior)) {
          maior = r.atualizadoEm;
        }
      }
      if (maior != null) {
        await _meta.record('ultimo_recebido').put(_db, maior.toIso8601String());
      }
      final ajustes = await remoto.buscarAjustes();
      if (ajustes != null) await _guardarParametros(ajustes);
      _atualizarEstado();
    } catch (_) {
      _estado = EstadoSync.semConexao;
    }
    if (!_descartado) notifyListeners();
  }

  void _atualizarEstado() {
    _estado = _dias.values.any((r) => r.pendente)
        ? EstadoSync.pendente
        : EstadoSync.sincronizado;
  }

  @override
  void dispose() {
    _descartado = true;
    _timer?.cancel();
    super.dispose();
  }
}
