// Padrão de escrita dos laudos da Renova: escolhas na ficha → frase do laudo.
// As frases esperadas foram reescritas no estilo dos laudos de entrada de
// referência e da apostila (ordem, termos, pontuação e concordância), sem
// nenhum dado de cliente. Regras: docs/FICHAS.md e docs/PADRAO_IA_v1.md.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:renova_vistoria/dominio/componentes.dart';
import 'package:renova_vistoria/dominio/fichas.dart';
import 'package:renova_vistoria/dominio/redator.dart';

void main() {
  final fichas = Fichas.deJson(File('assets/fichas_itens.json').readAsStringSync());
  const redator = Redator();

  /// O caminho do app: frase da ficha → correção do redator → componentes.
  String laudo(String item, Map<String, Object?> r, [List<Componente> comps = const []]) {
    final base = fichas.comporFrase(fichas.fichaPara(item), r);
    return juntarFraseEComponentes(base.isEmpty ? '' : redator.corrigir(base).texto, comps);
  }

  group('teto e paredes', () {
    test('estado da pintura, cor, tipo de tinta e acabamento, nessa ordem', () {
      expect(
        laudo('Teto', {'material': 'laje', 'pintura': 'nova', 'tinta': ['látex'], 'cor': 'branca'}),
        'Laje com pintura nova na cor branca, tinta látex.',
      );
    });

    test('defeito da pintura vem antes; componentes depois de ponto e vírgula, sem "com"', () {
      expect(
        laudo('Teto', {'material': 'gesso', 'pintura': 'em bom estado', 'cor': 'branca', 'defeitos': ['manchas']}, [
          const Componente(nome: 'plafon', quantidade: 2, material: 'metal', estado: 'em bom estado', funcionamento: 'funcionando'),
        ]),
        'Gesso com pintura em bom estado na cor branca, com manchas; dois plafons de metal em bom estado, funcionando.',
      );
    });

    test('drywall sai como "gesso drywall"', () {
      expect(laudo('Teto', {'material': 'drywall/gesso acartonado', 'pintura': 'nova'}), 'Gesso drywall com pintura nova.');
    });

    test('teto sem pintura (forro, telha) leva o estado', () {
      expect(laudo('Teto', {'material': 'forro de PVC', 'estado': 'em bom estado'}), 'Forro de PVC em bom estado.');
    });

    test('cor de marca: nome em minúsculas e "da marca"', () {
      expect(
        laudo('Paredes', {
          'material': 'alvenaria',
          'pintura': 'nova',
          'cor': corEscolhida(marca: 'Suvinil', nome: 'Algodão Egípcio'),
        }),
        'Alvenaria com pintura nova na cor algodão egípcio da Suvinil.',
      );
      expect(corNaFrase(corEscolhida(marca: 'Sherwin-Williams', nome: 'Pure White (SW 7005)')),
          'pure white (SW 7005) da Sherwin-Williams');
      expect(corNaFrase(corEscolhida(marca: 'Genéricas', nome: 'branco gelo')), 'branco gelo');
    });

    test('parede de cerâmica é revestimento e leva o estado', () {
      expect(
        laudo('Paredes', {'material': 'cerâmica', 'cor': 'branca', 'estado': 'em bom estado'}),
        'Revestimento de cerâmica na cor branca em bom estado.',
      );
    });

    test('pintura usada vira "em bom estado"', () {
      expect(laudo('Paredes', {'material': 'alvenaria', 'pintura': 'usada', 'cor': 'cinza'}),
          'Alvenaria com pintura em bom estado na cor cinza.');
    });
  });

  group('componentes', () {
    test('nomes diferentes com o mesmo estado saem juntos', () {
      expect(
        fraseComponentes([
          const Componente(nome: 'interruptor', quantidade: 3, estado: 'em bom estado', funcionamento: 'funcionando'),
          const Componente(nome: 'tomada', quantidade: 5, estado: 'em bom estado', funcionamento: 'funcionando'),
        ]),
        'três interruptores e cinco tomadas em bom estado, funcionando',
      );
    });

    test('material logo depois do nome; "completo" concorda', () {
      expect(
        fraseComponentes([
          const Componente(nome: 'tomada', quantidade: 2, material: 'plástico', estado: 'em bom estado', completude: 'completo'),
        ]),
        'duas tomadas de plástico completas em bom estado',
      );
    });

    test('mesmo componente com funcionamento diferente: uma frase só', () {
      expect(
        fraseComponentes([
          const Componente(nome: 'tomada', quantidade: 4, estado: 'em bom estado', funcionamento: 'funcionando'),
          const Componente(nome: 'tomada', quantidade: 2, estado: 'em bom estado', funcionamento: 'não funciona'),
        ]),
        'seis tomadas em bom estado, quatro funcionando e duas que não funcionam',
      );
      expect(
        fraseComponentes([
          const Componente(nome: 'lâmpada', quantidade: 2, funcionamento: 'funcionando'),
          const Componente(nome: 'lâmpada', quantidade: 1, funcionamento: 'não funciona'),
        ]),
        'três lâmpadas, duas funcionando e uma que não acende',
      );
    });

    test('estados diferentes ficam separados por ponto e vírgula', () {
      expect(
        fraseComponentes([
          const Componente(nome: 'tomada', quantidade: 2, estado: 'em bom estado', funcionamento: 'funcionando'),
          const Componente(nome: 'interruptor', estado: 'danificado', funcionamento: 'não funciona'),
        ]),
        'duas tomadas em bom estado, funcionando; e interruptor danificado, que não funciona',
      );
    });

    test('material adjetivo concorda e quantidade acima de dez fica em número', () {
      expect(fraseComponentes([const Componente(nome: 'torneira', quantidade: 2, material: 'cromado', estado: 'em bom estado')]),
          'duas torneiras cromadas em bom estado');
      expect(fraseComponentes([const Componente(nome: 'tomada', quantidade: 12, estado: 'em bom estado')]),
          '12 tomadas em bom estado');
    });
  });

  group('porta', () {
    test('não repete o nome do item; pintura com o tipo de tinta; um estado só', () {
      expect(
        laudo('Porta', {
          'material': 'madeira',
          'pintura': 'em bom estado',
          'acabamento': 'esmalte',
          'cor': 'branca',
          'estado_material': 'em bom estado',
        }),
        'De madeira com pintura esmalte em bom estado na cor branca.',
      );
    });

    test('maçaneta e fechadura iguais saem juntas, com a chave', () {
      expect(
        laudo('Porta', {
          'material': 'madeira',
          'acabamento': 'verniz',
          'estado_material': 'em bom estado',
          'defeitos': ['marcas de uso'],
          'macaneta': 'em bom estado',
          'fechadura': 'em bom estado',
          'fechadura_funciona': 'sim',
          'chaves': 'com chaves',
          'qtd_chaves': 1,
        }),
        'De madeira envernizada em bom estado, com marcas de uso; maçaneta e fechadura em bom estado, funcionando, com uma chave.',
      );
    });

    test('maçaneta e fechadura novas concordam no plural', () {
      expect(
        laudo('Porta', {'material': 'alumínio', 'macaneta': 'novo', 'fechadura': 'novo'}),
        'De alumínio; maçaneta e fechadura novas.',
      );
    });

    test('laqueada, batente no mesmo padrão e "sem chave"', () {
      expect(
        laudo('Porta', {
          'material': 'madeira',
          'acabamento': 'laca',
          'cor': 'branca',
          'estado_material': 'em bom estado',
          'batente': 'no mesmo padrão',
          'fechadura': 'em bom estado',
          'chaves': 'sem chaves',
        }),
        'De madeira laqueada na cor branca em bom estado, batente no mesmo padrão da porta; fechadura em bom estado, sem chave.',
      );
    });

    test('pivotante de alumínio', () {
      expect(
        laudo('Porta', {'abertura': 'pivotante', 'material': 'alumínio', 'cor': 'preta', 'estado_material': 'novo'}),
        'Pivotante de alumínio na cor preta nova.',
      );
    });
  });

  group('janela', () {
    test('folhas e abertura das folhas', () {
      expect(
        laudo('Janela', {
          'tipo': 'de correr',
          'material': 'alumínio',
          'acabamento': 'eletrostática',
          'cor': 'branca',
          'estado_material': 'em bom estado',
          'folhas': 2,
          'vidros': ['lisos'],
          'trinco': 'funcionando',
          'movimento': 'correndo nos trilhos sem dificuldade',
        }),
        'De correr em alumínio com pintura eletrostática na cor branca em bom estado, duas folhas, vidros lisos, trinco funcionando, correndo nos trilhos sem dificuldade.',
      );
    });

    test('basculante com pintura em bom estado', () {
      expect(
        laudo('Janela', {
          'tipo': 'basculante',
          'material': 'alumínio',
          'pintura': 'em bom estado',
          'acabamento': 'eletrostática',
          'cor': 'branca',
          'vidros': ['jateados'],
        }),
        'Basculante em alumínio com pintura eletrostática em bom estado na cor branca, vidros jateados.',
      );
    });
  });

  group('piso', () {
    test('estado logo depois da cor e rodapé no mesmo padrão', () {
      expect(
        laudo('Piso', {
          'tipo': 'porcelanato',
          'cor': 'cinza',
          'estado': 'em bom estado',
          'rodape': 'do mesmo piso',
          'rodape_estado': 'em bom estado',
          'soleira': 'granito',
        }),
        'Porcelanato na cor cinza em bom estado; rodapé no mesmo padrão em bom estado; soleira de granito.',
      );
    });

    test('grande formato e ralo como componente', () {
      expect(
        laudo('Piso', {'tipo': 'porcelanato', 'superficie': 'polido', 'formato': 'peças grandes', 'estado': 'em bom estado'}, [
          const Componente(nome: 'ralo', material: 'inox', estado: 'em bom estado'),
        ]),
        'Porcelanato polido de grande formato em bom estado; ralo de inox em bom estado.',
      );
    });
  });

  group('banheiro e cozinha', () {
    test('pia e gabinete com sifão e portas sem "com" repetido', () {
      expect(
        laudo('Pia e gabinete', {
          'bancada': 'granito',
          'bancada_tom': 'preto',
          'bancada_estado': 'em bom estado',
          'cuba': 'louça',
          'torneira': 'comum de metal',
          'torneira_funciona': 'funcionando',
          'sifao': 'sanfonado de plástico',
          'vazamento': 'sem vazamento',
          'gabinete': 'MDF',
          'gabinete_estado': 'em bom estado',
          'compartimentos': {'porta': 2, 'gaveta': 3},
          'puxadores': 'alumínio',
        }),
        'Bancada de granito preto em bom estado, cuba de louça, torneira comum de metal funcionando, sifão sanfonado de plástico, sem vazamento; gabinete em MDF em bom estado, duas portas e três gavetas com puxadores de alumínio.',
      );
    });

    test('vaso: material, "tampa e assento" e descarga', () {
      expect(
        laudo('Vaso sanitário', {
          'material': 'louça',
          'tipo': 'com caixa acoplada',
          'cor': 'branca',
          'estado': 'em bom estado',
          'assento': 'plástico',
          'assento_estado': 'em bom estado',
          'descarga': 'funcionando',
        }),
        'De louça com caixa acoplada na cor branca em bom estado, tampa e assento de plástico em bom estado, descarga funcionando.',
      );
    });

    test('box de correr em blindex', () {
      expect(
        laudo('Box', {'material': 'blindex', 'abertura': 'de correr', 'vidro': 'incolor', 'estado': 'em bom estado', 'puxador': 'em bom estado'}),
        'De correr em blindex em bom estado, com vidro incolor, puxador em bom estado.',
      );
      // Estado colado no material; vidro e perfis juntos.
      expect(
        laudo('Box', {'material': 'blindex', 'abertura': 'de correr', 'vidro': 'incolor', 'perfis': 'alumínio branco', 'estado': 'novo'}),
        'De correr em blindex novo, com vidro incolor e perfis de alumínio branco.',
      );
    });

    test('chuveiro aquecendo com a temperatura medida', () {
      expect(
        laudo('Chuveiro', {'tipo': 'elétrico comum', 'marca': 'Lorenzetti', 'estado': 'em bom estado', 'funcionamento': 'funcionando', 'temperatura': 38}),
        'Elétrico comum Lorenzetti em bom estado, funcionando, aquecendo a 38 °C.',
      );
    });
  });

  group('aparelhos, móveis e chaves', () {
    test('ar-condicionado gelando e controle no fim', () {
      expect(
        laudo('Ar-condicionado', {
          'tipo': 'split hi-wall',
          'marca': 'LG',
          'btus': '9.000',
          'estado': 'em bom estado',
          'funcionamento': 'funcionando',
          'temperatura': 14,
          'controle': 'sim',
        }),
        'Split hi-wall LG de 9.000 BTUs em bom estado, funcionando, gelando a 14 °C na saída de ar, com controle remoto.',
      );
    });

    test('geladeira em bom estado sem vírgula; "nova" com vírgula', () {
      expect(laudo('Geladeira', {'aparelho': 'geladeira', 'cor': 'branca', 'estado': 'em bom estado', 'funcionamento': 'funcionando'}),
          'Geladeira na cor branca em bom estado, funcionando.');
      expect(laudo('Geladeira', {'aparelho': 'geladeira', 'cor': 'branca', 'estado': 'novo'}), 'Geladeira na cor branca, nova.');
    });

    test('armário de MDF com portas e puxadores', () {
      expect(
        laudo('Armário', {
          'tipo': 'armário',
          'material': 'MDF',
          'cor': 'branca',
          'estado': 'em bom estado',
          'compartimentos': {'porta': 2},
          'puxadores': 'alumínio',
          'puxadores_estado': 'em bom estado',
        }),
        'Armário de MDF na cor branca, em bom estado, com duas portas com puxadores de alumínio em bom estado.',
      );
    });

    test('chaves simples', () {
      expect(laudo('Chaves', {'itens': {'chave simples': 4, 'controle de portão': 1}}),
          'Quatro chaves simples e um controle de portão.');
    });
  });

  group('redator: termos e concordância da Renova', () {
    test('cor concorda com "cor"; "branco gelo" é nome', () {
      expect(redator.corrigir('pintura nova na cor branco').texto, 'Pintura nova na cor branca.');
      expect(redator.corrigir('pintura nova na cor branco gelo').texto, 'Pintura nova na cor branco gelo.');
    });

    test('"perfeito estado", "funcionando perfeitamente suas funções" e "não há vazamento"', () {
      expect(
        redator.corrigir('vaso em perfeito estado de uso e funcionamento, sifão não há vazamento, ducha funcionando perfeitamente suas funções').texto,
        'Vaso em bom estado, sifão sem vazamento, ducha funcionando.',
      );
    });

    test('siglas e grafias dos laudos', () {
      expect(redator.corrigir('plafon com led, gabinete de mdf, janela com pintura eletroestática').texto,
          'Plafon com LED, gabinete de MDF, janela com pintura eletrostática.');
    });

    test('sinônimos não oficiais na ficha', () {
      expect(laudo('Porta', {'material': 'madeira', 'estado_material': 'ótimo'}), 'De madeira em bom estado.');
    });
  });
}
