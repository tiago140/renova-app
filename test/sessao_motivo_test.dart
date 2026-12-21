import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:renova_vistoria/dados/aceite_agenda.dart';
import 'package:renova_vistoria/dados/painel_remoto.dart';
import 'package:renova_vistoria/dados/sessao.dart';
import 'package:renova_vistoria/dominio/sessao_motivo.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Victor, 21/12/2026: "Sem login." na Agenda com 3 vistorias para aceitar, com a
/// sessão viva no servidor (refresh renovado às 09:44). A falta de rede na hora de
/// renovar o token não pode mais ser mostrada como perda de acesso.
void main() {
  group('motivo de ficar sem token', () {
    test('rede e tempo esgotado são rede', () {
      expect(motivoDoErroDeRefresh(const SocketException('falhou')), MotivoSemToken.rede);
      expect(motivoDoErroDeRefresh(TimeoutException('demorou')), MotivoSemToken.rede);
      expect(motivoDoErroDeRefresh(http.ClientException('conexão caiu')), MotivoSemToken.rede);
      expect(motivoDoErroDeRefresh(AuthRetryableFetchException()), MotivoSemToken.rede);
    });

    test('recusa do servidor é recusado (refresh token inválido, revogado ou já usado)', () {
      expect(
        motivoDoErroDeRefresh(const AuthApiException('Invalid Refresh Token: Already Used', code: 'refresh_token_already_used')),
        MotivoSemToken.recusado,
      );
      expect(
        motivoDoErroDeRefresh(const AuthApiException('Invalid Refresh Token: Not Found', code: 'refresh_token_not_found')),
        MotivoSemToken.recusado,
      );
      expect(motivoDoErroDeRefresh(const AuthApiException('refresh token revoked')), MotivoSemToken.recusado);
    });

    test('erro desconhecido conta como rede (nunca manda entrar de novo sem precisar)', () {
      expect(motivoDoErroDeRefresh(Exception('coisa nova')), MotivoSemToken.rede);
      expect(motivoDoErroDeRefresh(StateError('sem cliente')), MotivoSemToken.rede);
    });
  });

  group('qual motivo gera qual mensagem', () {
    test('rede: sem internet para renovar, tentando de novo, e é temporário', () {
      expect(mensagemSemToken(MotivoSemToken.rede), 'Sem internet para renovar o acesso. Tentando de novo.');
      expect(semTokenEhTemporario(MotivoSemToken.rede), isTrue);
      expect(precisaEntrarDeNovo(MotivoSemToken.rede), isFalse);
    });

    test('recusado: sessão expirou, entrar de novo, e não é temporário', () {
      expect(mensagemSemToken(MotivoSemToken.recusado), 'Sua sessão expirou. Entre de novo com seu usuário e senha.');
      expect(semTokenEhTemporario(MotivoSemToken.recusado), isFalse);
      expect(precisaEntrarDeNovo(MotivoSemToken.recusado), isTrue);
    });

    test('"Sem login." só quando não há sessão nenhuma salva', () {
      expect(mensagemSemToken(MotivoSemToken.semSessao), 'Sem login.');
      expect(
        [MotivoSemToken.rede, MotivoSemToken.recusado].map(mensagemSemToken),
        isNot(contains('Sem login.')),
      );
    });

    test('o erro do painel segue o motivo (rede vira temporário, como os outros de lá)', () {
      final rede = erroSemToken(MotivoSemToken.rede);
      expect(rede.temporario, isTrue);
      expect(rede.mensagem, 'Sem internet para renovar o acesso. Tentando de novo.');
      // Erro temporário = a resposta de aceite/recusa fica na fila do aparelho.
      expect(erroTemporario(rede), isTrue);

      final recusado = erroSemToken(MotivoSemToken.recusado);
      expect(recusado.temporario, isFalse);
      expect(erroTemporario(recusado), isFalse);

      expect(erroSemToken(MotivoSemToken.semSessao).mensagem, 'Sem login.');
      expect(erroSemToken(MotivoSemToken.semSessao).temporario, isFalse);
    });
  });

  group('retentativa da renovação', () {
    test('só repete quando foi a rede; recusa do servidor não repete', () {
      expect(vaiTentarDeNovo(MotivoSemToken.rede), isTrue);
      expect(vaiTentarDeNovo(MotivoSemToken.recusado), isFalse);
      expect(vaiTentarDeNovo(MotivoSemToken.semSessao), isFalse);
    });

    test('3 tentativas, com espera crescente de 1 s e 3 s (a primeira é imediata)', () {
      expect(tentativasDoRefresh, 3);
      expect(esperaDoRefresh(0), Duration.zero);
      expect(esperaDoRefresh(1), const Duration(seconds: 1));
      expect(esperaDoRefresh(2), const Duration(seconds: 3));
      // Nunca cresce além da última espera combinada.
      expect(esperaDoRefresh(9), const Duration(seconds: 3));
    });

    test('a espera total antes de desistir cabe no tempo de uma tela', () {
      final total = [for (var t = 0; t < tentativasDoRefresh; t++) esperaDoRefresh(t)]
          .fold(Duration.zero, (a, b) => a + b);
      expect(total, const Duration(seconds: 4));
    });
  });

  group('registro em app_erros', () {
    test('o motivo vai em palavra simples, sem token nem dado de cliente', () {
      expect(motivoParaRegistro(MotivoSemToken.rede), 'rede');
      expect(motivoParaRegistro(MotivoSemToken.recusado), 'recusado');
      expect(motivoParaRegistro(MotivoSemToken.semSessao), 'sem sessão');
    });
  });
}
