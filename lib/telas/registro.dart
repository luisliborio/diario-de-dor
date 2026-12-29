import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../campos.dart';
import '../dados/diario.dart';
import '../dados/registro.dart';
import '../tema.dart';

const _semana = ['dom', 'seg', 'ter', 'qua', 'qui', 'sex', 'sáb'];
const _meses = [
  'janeiro',
  'fevereiro',
  'março',
  'abril',
  'maio',
  'junho',
  'julho',
  'agosto',
  'setembro',
  'outubro',
  'novembro',
  'dezembro',
];

DateTime _semHora(DateTime d) => DateTime(d.year, d.month, d.day);
String _diaSemana(DateTime d) => _semana[d.weekday % 7];

/// Tela de registro diário: uma tela só, com rolagem, cada toque já salvo.
class TelaRegistro extends StatefulWidget {
  const TelaRegistro({super.key, required this.diario, this.hoje});

  final Diario diario;

  /// Só para testes.
  final DateTime? hoje;

  @override
  State<TelaRegistro> createState() => _TelaRegistroState();
}

class _TelaRegistroState extends State<TelaRegistro> {
  late DateTime _hoje = _semHora(widget.hoje ?? DateTime.now());
  late DateTime _dia = _hoje;
  final Set<String> _abertos = {};

  String get _chave => chaveDoDia(_dia);

  @override
  void initState() {
    super.initState();
    FocusManager.instance.addEarlyKeyEventHandler(_tecla);
  }

  @override
  void dispose() {
    FocusManager.instance.removeEarlyKeyEventHandler(_tecla);
    super.dispose();
  }

  /// Setas esquerda e direita mudam de dia, menos enquanto se escreve.
  KeyEventResult _tecla(KeyEvent e) {
    final passo = switch (e.logicalKey) {
      LogicalKeyboardKey.arrowLeft => -1,
      LogicalKeyboardKey.arrowRight => 1,
      _ => 0,
    };
    final t = HardwareKeyboard.instance;
    if (passo == 0 ||
        e is KeyUpEvent ||
        t.isAltPressed ||
        t.isControlPressed ||
        t.isMetaPressed ||
        t.isShiftPressed ||
        ModalRoute.of(context)?.isCurrent == false ||
        FocusManager.instance.primaryFocus?.context
                ?.findAncestorStateOfType<EditableTextState>() !=
            null) {
      return KeyEventResult.ignored;
    }
    _irPara(DateTime(_dia.year, _dia.month, _dia.day + passo));
    return KeyEventResult.handled;
  }

  void _irPara(DateTime d) {
    if (d.isAfter(_hoje)) return;
    setState(() {
      _dia = d;
      _abertos.clear();
    });
  }

  Future<void> _alterar(String chave, String campo, Object? valor) async {
    await widget.diario.alterar(chave, campo, valor);
    if (!mounted) return;
    final m = ScaffoldMessenger.of(context);
    m.hideCurrentSnackBar();
    m.showSnackBar(
      const SnackBar(
        content: Text('Salvo'),
        duration: Duration(milliseconds: 800),
        behavior: SnackBarBehavior.floating,
        width: 120,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // Atualiza "hoje" se o app ficou aberto de um dia para o outro.
    final agora = _semHora(widget.hoje ?? DateTime.now());
    if (agora != _hoje) {
      if (_dia == _hoje) _dia = agora;
      _hoje = agora;
    }
    return ListenableBuilder(
      listenable: widget.diario,
      builder: (context, _) {
        final chave = _chave;
        final r = widget.diario.dia(chave);
        Widget bloco(String titulo, {bool fixo = false}) => _Bloco(
          key: ValueKey('$titulo-$chave'),
          titulo: titulo,
          campos: gruposDeCampos[titulo]!,
          registro: r,
          fixo: fixo,
          aberto: fixo || _abertos.contains(titulo),
          aoAbrir: () => setState(
            () => _abertos.contains(titulo)
                ? _abertos.remove(titulo)
                : _abertos.add(titulo),
          ),
          // Preso ao dia do bloco: um texto salvo ao trocar de dia continua
          // indo para o dia certo.
          aoAlterar: (c, v) => _alterar(chave, c, v),
        );
        return LayoutBuilder(
          builder: (context, limites) {
            final largo = limites.maxWidth >= larguraComputador - 100;
            final margem = largo && limites.maxWidth > 1240
                ? (limites.maxWidth - 1240) / 2
                : 0.0;
            final titulos = gruposDeCampos.keys.toList();
            return CustomScrollView(
              slivers: [
                SliverAppBar(
                  pinned: true,
                  toolbarHeight: 132,
                  automaticallyImplyLeading: false,
                  titleSpacing: margem,
                  title: _Cabecalho(
                    dia: _dia,
                    hoje: _hoje,
                    registrado: r.registrado,
                    diario: widget.diario,
                    aoMudar: _irPara,
                  ),
                ),
                SliverPadding(
                  padding: EdgeInsets.fromLTRB(margem + 14, 4, margem + 14, 32),
                  sliver: largo
                      ? SliverToBoxAdapter(
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              for (final (i, coluna) in [
                                titulos.where(_naEsquerda),
                                titulos.where((t) => !_naEsquerda(t)),
                              ].indexed) ...[
                                if (i > 0) const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [
                                      for (final t in coluna)
                                        bloco(t, fixo: true),
                                    ],
                                  ),
                                ),
                              ],
                            ],
                          ),
                        )
                      : SliverList.list(
                          children: [for (final t in titulos) bloco(t)],
                        ),
                ),
              ],
            );
          },
        );
      },
    );
  }

  /// No computador, escalas, números e texto ficam à esquerda; marcadores e
  /// contexto, à direita.
  bool _naEsquerda(String titulo) => !gruposDeCampos[titulo]!.any(
    (c) => c.tipo == TipoCampo.marcador || c.tipo == TipoCampo.multipla,
  );
}

class _Cabecalho extends StatelessWidget {
  const _Cabecalho({
    required this.dia,
    required this.hoje,
    required this.registrado,
    required this.diario,
    required this.aoMudar,
  });

  final DateTime dia, hoje;
  final bool registrado;
  final Diario diario;
  final ValueChanged<DateTime> aoMudar;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final cores = Theme.of(context).colorScheme;
    final dif = hoje.difference(dia).inDays;
    final titulo = dif == 0
        ? 'Hoje'
        : dif == 1
        ? 'Ontem'
        : '${_diaSemana(dia)} ${dia.day}/${dia.month}';
    final sub =
        '${dif < 2 ? '${_diaSemana(dia)}, ' : ''}${dia.day} de ${_meses[dia.month - 1]}'
        ' · ${registrado ? 'registrado' : 'não registrado'}';
    // Faixa de 7 dias terminando hoje, ou centrada no dia escolhido.
    final fim = dif >= 3 ? dia.add(const Duration(days: 3)) : hoje;
    final dias = [
      for (var k = 6; k >= 0; k--) _semHora(fim.subtract(Duration(days: k))),
    ];

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      titulo,
                      style: t.headlineSmall?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      sub,
                      style: t.bodySmall?.copyWith(
                        color: cores.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              _IconeSync(diario: diario),
              IconButton.outlined(
                tooltip: 'Dia anterior',
                onPressed: () => aoMudar(dia.subtract(const Duration(days: 1))),
                icon: const Icon(Icons.chevron_left),
              ),
              IconButton.outlined(
                tooltip: 'Próximo dia',
                onPressed: dif <= 0
                    ? null
                    : () => aoMudar(dia.add(const Duration(days: 1))),
                icon: const Icon(Icons.chevron_right),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              for (final d in dias)
                Expanded(
                  child: _DiaDaSemana(
                    dia: d,
                    selecionado: d == dia,
                    futuro: d.isAfter(hoje),
                    dor: diario.dia(chaveDoDia(d))['dor_maxima'] as int?,
                    aoTocar: () => aoMudar(d),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _DiaDaSemana extends StatelessWidget {
  const _DiaDaSemana({
    required this.dia,
    required this.selecionado,
    required this.futuro,
    required this.dor,
    required this.aoTocar,
  });

  final DateTime dia;
  final bool selecionado, futuro;
  final int? dor;
  final VoidCallback aoTocar;

  @override
  Widget build(BuildContext context) {
    final cores = Theme.of(context).colorScheme;
    return Opacity(
      opacity: futuro ? 0.3 : 1,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: futuro ? null : aoTocar,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 4),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: selecionado ? cores.primary : Colors.transparent,
              width: 2,
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                _diaSemana(dia),
                style: Theme.of(context).textTheme.labelSmall,
              ),
              const SizedBox(height: 2),
              CircleAvatar(
                radius: 15,
                backgroundColor: dor == null
                    ? cores.surfaceContainerHighest
                    : coresDor[dor!],
                child: Text(
                  dor == null ? '${dia.day}' : '$dor',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: dor == null
                        ? cores.onSurface
                        : const Color(0xFF1B1F27),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _IconeSync extends StatelessWidget {
  const _IconeSync({required this.diario});
  final Diario diario;

  @override
  Widget build(BuildContext context) {
    final (icone, texto) = switch (diario.estado) {
      EstadoSync.sincronizado => (
        Icons.cloud_done_outlined,
        'Tudo salvo online',
      ),
      EstadoSync.enviando => (Icons.cloud_upload_outlined, 'Enviando…'),
      EstadoSync.pendente => (
        Icons.cloud_queue,
        'Salvo no aparelho; envio em seguida',
      ),
      EstadoSync.semConexao => (
        Icons.cloud_off_outlined,
        'Sem conexão: salvo no aparelho, envio depois',
      ),
    };
    return IconButton(
      tooltip: texto,
      icon: Icon(icone, size: 20),
      onPressed: () {
        diario.sincronizar();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(texto), duration: const Duration(seconds: 2)),
        );
      },
    );
  }
}

class _Bloco extends StatelessWidget {
  const _Bloco({
    super.key,
    required this.titulo,
    required this.campos,
    required this.registro,
    required this.fixo,
    required this.aberto,
    required this.aoAbrir,
    required this.aoAlterar,
  });

  final String titulo;
  final List<Campo> campos;
  final Registro registro;

  /// Sempre aberto, sem o botão de recolher (computador).
  final bool fixo;
  final bool aberto;
  final VoidCallback aoAbrir;
  final Future<void> Function(String campo, Object? valor) aoAlterar;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final cores = Theme.of(context).colorScheme;
    final recolhido = !fixo && campos.every((c) => c.recolhido);
    final unico = campos.length == 1 ? campos.first : null;

    Widget cabecalho;
    if (recolhido) {
      cabecalho = InkWell(
        onTap: aoAbrir,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 44),
          child: Row(
            children: [
              Text(
                titulo,
                style: t.titleMedium?.copyWith(fontWeight: FontWeight.w600),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  _resumo(unico, aberto),
                  textAlign: TextAlign.end,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: t.bodyMedium?.copyWith(color: cores.onSurfaceVariant),
                ),
              ),
              Icon(aberto ? Icons.expand_less : Icons.expand_more),
            ],
          ),
        ),
      );
    } else if (unico?.tipo == TipoCampo.escalaOpcional) {
      cabecalho = const SizedBox.shrink();
    } else {
      final escolhido =
          unico?.tipo == TipoCampo.escala && registro[unico!.id] != null
          ? 'escolhido: ${registro[unico.id]}'
          : unico?.tipo == TipoCampo.escala
          ? 'toque um número'
          : unico?.unidade ?? '';
      cabecalho = Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Row(
          children: [
            Expanded(
              child: Text(
                titulo,
                style: t.titleMedium?.copyWith(fontWeight: FontWeight.w600),
              ),
            ),
            Text(
              escolhido,
              style: t.bodySmall?.copyWith(color: cores.onSurfaceVariant),
            ),
          ],
        ),
      );
    }

    final corpo = <Widget>[];
    if (!recolhido || aberto) {
      final marcadores = campos
          .where((c) => c.tipo == TipoCampo.marcador)
          .toList();
      if (marcadores.isNotEmpty) {
        corpo.add(
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final c in marcadores)
                FilterChip(
                  label: Text(c.rotulo),
                  selected: registro[c.id] == true,
                  onSelected: (v) => aoAlterar(c.id, v),
                ),
            ],
          ),
        );
      }
      for (final c in campos.where((c) => c.tipo != TipoCampo.marcador)) {
        corpo.add(switch (c.tipo) {
          TipoCampo.escala => _Escala(
            id: c.id,
            valor: registro[c.id] as int?,
            aoEscolher: (v) => aoAlterar(c.id, v),
          ),
          TipoCampo.escalaOpcional => _EscalaOpcional(
            campo: c,
            registro: registro,
            aoAlterar: aoAlterar,
          ),
          TipoCampo.numero => _Numero(
            campo: c,
            valor: registro[c.id] as int,
            aoAlterar: aoAlterar,
          ),
          TipoCampo.multipla => Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final o in c.opcoes)
                  FilterChip(
                    label: Text(o),
                    selected: (registro[c.id] as List).contains(o),
                    onSelected: (v) {
                      final atual = List<String>.from(registro[c.id] as List);
                      v ? atual.add(o) : atual.remove(o);
                      aoAlterar(c.id, atual);
                    },
                  ),
              ],
            ),
          ),
          TipoCampo.texto => _Texto(
            campo: c,
            valor: registro[c.id] as String,
            focar: !fixo,
            aoAlterar: aoAlterar,
          ),
          TipoCampo.marcador => const SizedBox.shrink(),
        });
      }
    }

    return Card(
      margin: const EdgeInsets.only(top: 12),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [cabecalho, ...corpo],
        ),
      ),
    );
  }

  String _resumo(Campo? c, bool aberto) {
    if (c == null) return '';
    final v = registro[c.id];
    if (c.tipo == TipoCampo.multipla && (v as List).isNotEmpty) {
      return v.join(', ');
    }
    if (c.tipo == TipoCampo.texto && (v as String).isNotEmpty) return v;
    return aberto ? '' : 'tocar para abrir';
  }
}

class _Escala extends StatelessWidget {
  const _Escala({
    required this.id,
    required this.valor,
    required this.aoEscolher,
  });
  final String id;
  final int? valor;
  final ValueChanged<int?> aoEscolher;

  @override
  Widget build(BuildContext context) {
    final borda = Theme.of(context).colorScheme.onSurface;
    return LayoutBuilder(
      builder: (context, l) => _botoes(borda, l.maxWidth >= 440 ? 11 : 6),
    );
  }

  Widget _botoes(Color borda, int porLinha) {
    return GridView.count(
      crossAxisCount: porLinha,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 8,
      crossAxisSpacing: 8,
      childAspectRatio: 1.05,
      children: [
        for (var i = 0; i <= 10; i++)
          Semantics(
            key: ValueKey('escala-$id-$i'),
            button: true,
            selected: valor == i,
            label: 'Dor $i',
            child: Opacity(
              opacity: valor == null || valor == i ? 1 : 0.55,
              child: Material(
                color: coresDor[i],
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                  side: BorderSide(
                    color: valor == i ? borda : Colors.transparent,
                    width: 3,
                  ),
                ),
                child: InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: () => aoEscolher(valor == i ? null : i),
                  child: Center(
                    child: Text(
                      '$i',
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF1B1F27),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _EscalaOpcional extends StatefulWidget {
  const _EscalaOpcional({
    required this.campo,
    required this.registro,
    required this.aoAlterar,
  });
  final Campo campo;
  final Registro registro;
  final Future<void> Function(String, Object?) aoAlterar;

  @override
  State<_EscalaOpcional> createState() => _EscalaOpcionalState();
}

class _EscalaOpcionalState extends State<_EscalaOpcional> {
  bool _ligadoSemValor = false;

  @override
  Widget build(BuildContext context) {
    final valor = widget.registro[widget.campo.id] as int?;
    final ligado = valor != null || _ligadoSemValor;
    final t = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(
            widget.campo.rotuloInterruptor ?? widget.campo.rotulo,
            style: t.titleMedium?.copyWith(fontWeight: FontWeight.w600),
          ),
          value: ligado,
          onChanged: (v) {
            setState(() => _ligadoSemValor = v);
            if (!v && valor != null) widget.aoAlterar(widget.campo.id, null);
          },
        ),
        if (ligado) ...[
          Padding(
            padding: const EdgeInsets.only(bottom: 10, top: 4),
            child: Text(
              '${widget.campo.rotulo}${valor == null ? '' : ': $valor'}',
              style: t.titleSmall,
            ),
          ),
          _Escala(
            id: widget.campo.id,
            valor: valor,
            aoEscolher: (v) => widget.aoAlterar(widget.campo.id, v),
          ),
        ],
      ],
    );
  }
}

class _Numero extends StatefulWidget {
  const _Numero({
    required this.campo,
    required this.valor,
    required this.aoAlterar,
  });
  final Campo campo;
  final int valor;
  final Future<void> Function(String, Object?) aoAlterar;

  @override
  State<_Numero> createState() => _NumeroState();
}

class _NumeroState extends State<_Numero> {
  late final _ctrl = TextEditingController(
    text: _ehOutro ? '${widget.valor}' : '',
  );
  late bool _outro = _ehOutro;

  @override
  void didUpdateWidget(_Numero old) {
    super.didUpdateWidget(old);
    // O valor mudou por fora (toque salvo ou dado vindo do banco).
    if (old.valor != widget.valor) {
      _outro = _ehOutro;
      _ctrl.text = _outro ? '${widget.valor}' : '';
    }
  }

  bool get _ehOutro => !widget.campo.opcoes.contains('${widget.valor}');

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final u = widget.campo.unidade ?? '';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final o in widget.campo.opcoes)
              ChoiceChip(
                label: Text(o == '0' ? 'Nenhuma' : o),
                selected: !_outro && '${widget.valor}' == o,
                onSelected: (_) {
                  setState(() => _outro = false);
                  widget.aoAlterar(widget.campo.id, int.parse(o));
                },
              ),
            ChoiceChip(
              label: const Text('Outro valor'),
              selected: _outro,
              onSelected: (_) => setState(() => _outro = true),
            ),
          ],
        ),
        if (_outro)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Row(
              children: [
                SizedBox(
                  width: 140,
                  child: TextField(
                    controller: _ctrl,
                    autofocus: true,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(
                      suffixText: u,
                      border: const OutlineInputBorder(),
                    ),
                    onSubmitted: _salvar,
                    onTapOutside: (_) => _salvar(_ctrl.text),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  void _salvar(String texto) {
    final v = int.tryParse(texto.trim());
    if (v != null && v >= 0 && v != widget.valor) {
      widget.aoAlterar(widget.campo.id, v);
    }
  }
}

class _Texto extends StatefulWidget {
  const _Texto({
    required this.campo,
    required this.valor,
    required this.focar,
    required this.aoAlterar,
  });
  final Campo campo;
  final String valor;

  /// Abre o teclado quando o campo aparece vazio.
  final bool focar;
  final Future<void> Function(String, Object?) aoAlterar;

  @override
  State<_Texto> createState() => _TextoState();
}

class _TextoState extends State<_Texto> {
  late final _ctrl = TextEditingController(text: widget.valor);

  Timer? _espera;

  @override
  void didUpdateWidget(_Texto old) {
    super.didUpdateWidget(old);
    // Texto novo vindo do banco: mostra, a menos que haja algo não salvo aqui.
    if (old.valor != widget.valor && _ctrl.text == old.valor) {
      _ctrl.text = widget.valor;
    }
  }

  @override
  void dispose() {
    _salvar();
    _ctrl.dispose();
    super.dispose();
  }

  void _salvar() {
    _espera?.cancel();
    if (_ctrl.text != widget.valor) {
      widget.aoAlterar(widget.campo.id, _ctrl.text);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: TextField(
        controller: _ctrl,
        minLines: 3,
        maxLines: 8,
        autofocus: widget.focar && widget.valor.isEmpty,
        // Salva sozinho depois de uma pausa na digitação.
        onChanged: (_) {
          _espera?.cancel();
          _espera = Timer(const Duration(milliseconds: 1500), _salvar);
        },
        textCapitalization: TextCapitalization.sentences,
        decoration: const InputDecoration(
          hintText: 'Algo que valha lembrar sobre o dia',
          border: OutlineInputBorder(),
        ),
        onTapOutside: (_) {
          _salvar();
          FocusScope.of(context).unfocus();
        },
        onEditingComplete: _salvar,
      ),
    );
  }
}
