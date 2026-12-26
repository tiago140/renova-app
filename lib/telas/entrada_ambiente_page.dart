import 'dart:io';

import 'package:flutter/material.dart';

import '../dados/cofre_fotos.dart';
import '../dominio/modelos.dart';
import '../main.dart';
import '../tema.dart';
import 'comparar_fotos_page.dart';

/// Saída: as fotos da ENTRADA do ambiente, item por item (Tiago, 26/11/2026: "o vistoriador precisa ver por ambiente
/// para comparar e tentar tirar foto no mesmo ângulo"). Tocar numa foto abre o Comparar (entrada × saída do item).
class EntradaAmbientePage extends StatefulWidget {
  final Servicos servicos;
  final Ambiente ambiente;
  const EntradaAmbientePage({super.key, required this.servicos, required this.ambiente});

  @override
  State<EntradaAmbientePage> createState() => _EntradaAmbientePageState();
}

class _EntradaAmbientePageState extends State<EntradaAmbientePage> {
  List<(Item, List<FotoSalva>)>? _itens;

  @override
  void initState() {
    super.initState();
    _carregar();
  }

  Future<void> _carregar() async {
    final b = widget.servicos.banco;
    final itens = await b.itens(widget.ambiente.id);
    final lista = <(Item, List<FotoSalva>)>[];
    for (final i in itens) {
      lista.add((i, (await b.fotosDaEntrada(i)).where((f) => !f.ehVideo).toList()));
    }
    if (mounted) setState(() => _itens = lista);
  }

  Future<void> _comparar(Item i, List<FotoSalva> entrada, int k) async {
    final saida = (await widget.servicos.banco.fotosDoItem(i.id)).where((f) => !f.ehVideo).toList();
    if (!mounted) return;
    await Navigator.push(context, MaterialPageRoute(
      builder: (_) => CompararFotosPage(titulo: '${i.nome} · entrada × saída', entrada: entrada, saida: saida, inicialEntrada: k),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final l = _itens;
    final com = l?.where((x) => x.$2.isNotEmpty).toList() ?? const [];
    return Scaffold(
      appBar: AppBar(title: Text('Entrada · ${widget.ambiente.titulo}')),
      body: l == null
          ? const Center(child: CircularProgressIndicator())
          : com.isEmpty
              ? const Center(
                  child: Padding(
                    padding: EdgeInsets.all(32),
                    child: Text('Este ambiente não tem fotos da entrada no celular.', textAlign: TextAlign.center),
                  ),
                )
              : ListView(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
                  children: [
                    Text('Fotografe a saída no mesmo ângulo destas fotos. Toque numa foto para comparar com a saída; '
                        'na câmera, a foto da entrada aparece por cima.',
                        style: TextStyle(fontSize: 12.5, color: CoresRenova.apagado)),
                    const SizedBox(height: 12),
                    for (final (i, fotos) in com) ...[
                      Text('${i.nome} · ${fotos.length} ${fotos.length == 1 ? 'foto' : 'fotos'}',
                          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                      const SizedBox(height: 6),
                      SizedBox(
                        height: 112,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          itemCount: fotos.length,
                          separatorBuilder: (_, _) => const SizedBox(width: 8),
                          itemBuilder: (_, k) {
                            final f = fotos[k];
                            final arq = File(f.miniatura);
                            return GestureDetector(
                              onTap: () => _comparar(i, fotos, k),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(10),
                                child: SizedBox(
                                  width: 150,
                                  child: arq.existsSync()
                                      ? ColoredBox(color: CoresRenova.painel, child: Image.file(arq, fit: BoxFit.contain, cacheWidth: 300))
                                      : ColoredBox(
                                          color: CoresRenova.painel,
                                          child: const Center(child: Text('baixando…', style: TextStyle(fontSize: 12))),
                                        ),
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                      const SizedBox(height: 16),
                    ],
                  ],
                ),
    );
  }
}
