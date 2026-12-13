import 'package:supabase_flutter/supabase_flutter.dart';

/// O banco online. Separado em uma interface para os testes usarem um falso.
abstract class Remoto {
  Future<void> enviar(List<Map<String, Object?>> linhas);

  /// Registros alterados depois de [desde] (todos, se nulo).
  Future<List<Map<String, dynamic>>> buscarDesde(DateTime? desde);

  /// Linha da tabela `ajustes` (nula se ainda não existe).
  Future<Map<String, dynamic>?> buscarAjustes();

  Future<void> salvarAjustes(Map<String, Object?> valores);
}

class RemotoSupabase implements Remoto {
  RemotoSupabase(this._cliente);
  final SupabaseClient _cliente;

  @override
  Future<void> enviar(List<Map<String, Object?>> linhas) async {
    if (linhas.isEmpty) return;
    await _cliente.from('registros').upsert(linhas, onConflict: 'user_id,data');
  }

  @override
  Future<List<Map<String, dynamic>>> buscarDesde(DateTime? desde) async {
    var q = _cliente.from('registros').select();
    if (desde != null) {
      q = q.gt('atualizado_em', desde.toUtc().toIso8601String());
    }
    return List<Map<String, dynamic>>.from(await q.order('atualizado_em'));
  }

  @override
  Future<Map<String, dynamic>?> buscarAjustes() =>
      _cliente.from('ajustes').select().maybeSingle();

  @override
  Future<void> salvarAjustes(Map<String, Object?> valores) =>
      _cliente.from('ajustes').upsert({
        ...valores,
        'atualizado_em': DateTime.now().toUtc().toIso8601String(),
      });
}
