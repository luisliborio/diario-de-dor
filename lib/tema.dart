import 'package:material_ui/material_ui.dart';

/// Cores da escala de dor, do verde (0) ao vermelho (10), as mesmas da planilha.
const coresDor = <Color>[
  Color(0xFF63BE7B),
  Color(0xFF7CC47D),
  Color(0xFF95CA7F),
  Color(0xFFAFD081),
  Color(0xFFC8D682),
  Color(0xFFE2DC83),
  Color(0xFFFBE283),
  Color(0xFFFBC579),
  Color(0xFFF9A873),
  Color(0xFFF8896E),
  Color(0xFFF8696B),
];

/// Cores da dose de dipirona, da mais fraca à mais forte, em toda a tela.
const corDoseFraca = Color(0xFFD5EEF1);
const corDoseForte = Color(0xFF5DB7C2);

// Cores dos marcadores, usadas nos gráficos e na tabela de dados.
const corSono = Color(0xFF6A3D9A);
const corEmPe = Color(0xFFFF7F0E);
const corEstresse = Color(0xFFD62728);

/// A partir desta largura o app usa o desenho para computador: menu lateral,
/// registro em duas colunas e gráficos lado a lado.
const larguraComputador = 900.0;

const _semente = Color(0xFF2F54D6);

ThemeData tema(Brightness brilho) => ThemeData(
  colorScheme: ColorScheme.fromSeed(seedColor: _semente, brightness: brilho),
  useMaterial3: true,
);
