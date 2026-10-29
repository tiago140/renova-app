part of 'editor_foto_page.dart';

// Editor: histórico, ferramentas e gestos (desenhar, mover, redimensionar).

extension _EditorGestos on _EditorFotoPageState {
  void _guardarPasso() => _historico.add(_Passo(List.of(_desenho.marcas), _giro));

  void _desfazer() {
    if (_historico.isEmpty) return;
    final passo = _historico.removeLast();
    _atualizar(() {
      _desenho.marcas = passo.marcas;
      _desenho.selecionada = null;
      _giro = passo.giro;
    });
    _desenho.avisar();
  }

  void _girar() {
    _guardarPasso();
    _atualizar(() {
      _desenho.marcas = girarMarcas(_desenho.marcas, _tamanhoGirado.height);
      _giro = (_giro + 1) % 4;
    });
    _desenho.avisar();
  }

  void _apagarSelecionada() {
    final i = _desenho.selecionada;
    if (i == null) return;
    _guardarPasso();
    _atualizar(() {
      _desenho.marcas = [..._desenho.marcas]..removeAt(i);
      _desenho.selecionada = null;
    });
    _desenho.avisar();
  }

  void _selecionar(int? i) {
    if (_desenho.selecionada == i) return;
    _atualizar(() => _desenho.selecionada = i);
    _desenho.avisar();
  }

  void _escolherFerramenta(Ferramenta f) {
    _atualizar(() {
      _ferramenta = f;
      _ultimaLivre = f;
      _defeito = null;
    });
  }

  void _escolherDefeito(String nome) {
    _atualizar(() {
      if (_defeito == nome) {
        // Tocar de novo no atalho ativo solta o atalho.
        _defeito = null;
        _ferramenta = _ultimaLivre;
      } else {
        _defeito = nome;
        _ferramenta = Ferramenta.defeito;
      }
    });
  }

  void _escolherCor(Color cor) {
    final i = _desenho.selecionada;
    // Com uma marca selecionada, a cor vale para ela também (menos defeito: sempre vermelho).
    if (i != null && _desenho.marcas[i].tipo != Ferramenta.defeito && _desenho.marcas[i].cor != cor) {
      _guardarPasso();
      _desenho.marcas = [..._desenho.marcas]..[i] = _desenho.marcas[i].comCor(cor);
      _desenho.avisar();
    }
    _atualizar(() => _cor = cor);
  }

  Marca _novoDefeito(Offset centro, double raio) => Marca(
        tipo: Ferramenta.defeito,
        cor: _vermelho,
        espessura: _ladoMaior * _espessuras[1].$1,
        pontos: [centro, centro + Offset(raio, 0)],
        texto: _defeito,
      );

  int? _marcaEm(Offset p) =>
      marcaNoPonto(_desenho.marcas, p, _tolerancia, ladoMaior: _ladoMaior, imagem: _tamanhoGirado);

  void _inicioArrasto(Offset p) {
    final d = _desenho;
    final sel = d.selecionada;
    // Na marca selecionada: borda do defeito muda o tamanho; o resto move.
    if (sel != null && naBordaDoDefeito(d.marcas[sel], p, _tolerancia)) {
      _guardarPasso();
      _arrasto = _Arrasto.redimensionar;
      return;
    }
    final i = _marcaEm(p);
    if (i != null) {
      _guardarPasso();
      _arrasto = _Arrasto.mover;
      _selecionar(i);
      return;
    }
    _selecionar(null);
    if (_ferramenta == Ferramenta.texto) {
      _arrasto = _Arrasto.nada;
      return;
    }
    _arrasto = _Arrasto.desenhar;
    d.emAndamento = switch (_ferramenta) {
      Ferramenta.defeito => _novoDefeito(p, 0),
      Ferramenta.caneta => Marca(tipo: Ferramenta.caneta, cor: _cor, espessura: _espessuraAtual, pontos: [p]),
      _ => Marca(tipo: _ferramenta, cor: _cor, espessura: _espessuraAtual, pontos: [p, p]),
    };
    d.avisar();
  }

  void _moverArrasto(Offset p, Offset delta) {
    final d = _desenho;
    switch (_arrasto) {
      case _Arrasto.nada:
        return;
      case _Arrasto.mover:
        final i = d.selecionada!;
        d.marcas[i] = d.marcas[i].deslocada(delta);
      case _Arrasto.redimensionar:
        final i = d.selecionada!;
        final m = d.marcas[i];
        final raio = math.max((p - m.pontos.first).distance, _ladoMaior * 0.015);
        d.marcas[i] = m.comPontos([m.pontos.first, m.pontos.first + Offset(raio, 0)]);
      case _Arrasto.desenhar:
        final atual = d.emAndamento;
        if (atual == null) return;
        if (atual.tipo == Ferramenta.caneta) {
          atual.pontos.add(p); // lista própria do traço em andamento: sem copiar a cada movimento
        } else {
          d.emAndamento = atual.comPontos([atual.pontos.first, p]);
        }
    }
    // Só a camada das marcações redesenha; a página não é reconstruída.
    d.avisar();
  }

  void _fimArrasto() {
    final d = _desenho;
    final atual = d.emAndamento;
    final modo = _arrasto;
    _arrasto = _Arrasto.nada;
    if (modo != _Arrasto.desenhar || atual == null) {
      if (modo != _Arrasto.nada) _atualizar(() {}); // desfazer fica disponível
      return;
    }
    d.emAndamento = null;
    final defeito = atual.tipo == Ferramenta.defeito;
    // Forma sem tamanho (só um toque) não vale; defeito com arrasto curto fica no tamanho padrão.
    if (!defeito &&
        atual.tipo != Ferramenta.caneta &&
        (atual.pontos.last - atual.pontos.first).distance <= atual.espessura * 2) {
      d.avisar();
      return;
    }
    final nova = defeito && atual.raio < _ladoMaior * 0.02
        ? _novoDefeito(atual.pontos.first, raioPadraoDefeito(_ladoMaior))
        : atual;
    _guardarPasso();
    _atualizar(() {
      d.marcas = [...d.marcas, nova];
      if (defeito) d.selecionada = d.marcas.length - 1;
    });
    d.avisar();
  }

  Future<void> _toque(Offset p) async {
    final i = _marcaEm(p);
    if (i != null) {
      _selecionar(i);
      return;
    }
    if (_ferramenta == Ferramenta.defeito) {
      _guardarPasso();
      _atualizar(() {
        _desenho.marcas = [..._desenho.marcas, _novoDefeito(p, raioPadraoDefeito(_ladoMaior))];
        _desenho.selecionada = _desenho.marcas.length - 1;
      });
      _desenho.avisar();
      return;
    }
    if (_desenho.selecionada != null) {
      _selecionar(null); // primeiro toque fora só tira a seleção
      return;
    }
    if (_ferramenta == Ferramenta.texto) await _adicionarTexto(p);
  }

  Future<void> _adicionarTexto(Offset p) async {
    final controle = TextEditingController();
    final texto = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Texto'),
        content: TextField(
          controller: controle,
          autofocus: true,
          maxLines: 3,
          minLines: 1,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(hintText: 'Ex.: trinca no reboco'),
          onSubmitted: (v) => Navigator.pop(ctx, v),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(ctx, controle.text), child: const Text('Adicionar')),
        ],
      ),
    );
    controle.dispose();
    if (!mounted || texto == null || texto.trim().isEmpty) return;
    _guardarPasso();
    _atualizar(() {
      _desenho.marcas = [
        ..._desenho.marcas,
        Marca(
          tipo: Ferramenta.texto,
          cor: _cor,
          espessura: _espessuraAtual,
          pontos: [p],
          texto: texto.trim(),
          larguraMaxTexto: _tamanhoGirado.width * 0.9,
        ),
      ];
    });
    _desenho.avisar();
  }
}
