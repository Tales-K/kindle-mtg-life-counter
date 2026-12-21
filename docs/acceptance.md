# Aceitação no Kindle

Plugin instalado em `koreader/plugins/lifecounter.koplugin` (com `config.lua` apontando para
`https://<nome>.<sua-conta>.workers.dev/v1/`). Abrir: KOReader → menu de cima → Mais ferramentas → **SAMV MTG Life Counter**.

Marque cada item depois de testar no aparelho.

## Idioma
- [ ] Instalação nova (sem `lifecounter_lang`): tudo em inglês, jogadores P1..P6, rodapé "SAMV MTG Life Counter · vN" na tela inicial.
- [ ] Tela inicial: botão com as bandeiras do Reino Unido ("English") e do Brasil ("Português"); a ativa tem borda grossa e nome em negrito.
- [ ] Tocar na bandeira do Brasil muda na hora para português (J1..J6, "dano de comandante de J4"); fechar e abrir de novo mantém o português.
- [ ] Tocar na bandeira já ativa não faz nada.

## Jogo
- [ ] Nova partida com 2 jogadores, 40 de vida: os dois painéis aparecem, um de cabeça para baixo.
- [ ] Nova partida com 4 e com 6 jogadores: todos os painéis legíveis; numeração J1..Jn no sentido horário a partir do canto inferior esquerdo.
- [ ] Toque na metade esquerda do painel tira 1 e na direita soma 1; segurar muda 10; vale também no painel de cabeça para baixo (as metades seguem quem está sentado ali).
- [ ] A gota de veneno com o número aparece embaixo, à esquerda da miniatura, sempre (mesmo com 0); não há mais veneno no canto.
- [ ] Vida em 0 ou menos, veneno 10 ou 21 de um mesmo comandante: painel preto com caveira, sem texto de motivo, e os controles continuam funcionando.
- [ ] A miniatura da mesa embaixo do painel mostra o dano recebido de cada oponente no lugar dele.
- [ ] Tocar no quadradinho de um oponente abre o campo único em tela cheia, só com aquele número (ex.: J1 toca no canto superior esquerdo com 4 jogadores → "J1 · dano de comandante de J4"), sem mudar nada no jogo. Com 6 jogadores, tocar perto da borda de um quadradinho ainda pega o quadradinho certo.
- [ ] Tocar no quadradinho "você" não faz nada.
- [ ] Campo de dano: metade esquerda tira 1 e direita soma 1; segurar muda 10; somar dano tira a mesma vida e tirar dano devolve a vida. Mostra "de 21".
- [ ] Campo aberto por um jogador de cima: a tela inteira aparece virada para ele (OK no alto da tela).
- [ ] Tocar na gota abre o campo de veneno ("J1 · veneno", "fora com 10"): toque muda 1; segurar não muda nada.
- [ ] Reviver: com 21 de um comandante o jogador fica fora; tirar 1 no campo tira a caveira e devolve 1 de vida; voltar a 0 devolve a vida toda. Veneno 10 → 9 também tira a caveira.
- [ ] Toque duplo rápido na miniatura ou na gota não altera o número do campo.
- [ ] "OK · voltar ao jogo" fecha o campo e o jogo mostra os números novos.
- [ ] "MENU" na barra central abre o menu.

## Telas e temas
- [ ] Tela inicial: logo da SAMV no alto; botões Continuar partida (só com partida salva), Nova partida, Atualizar, "Tema: <nome>", as bandeiras e Sair; rodapé "SAMV MTG Life Counter · vN".
- [ ] Nova partida (uma tela só): Jogadores 2..6, Vida inicial 20 (Duelo) ou 40 (Commander), Mesa de 4 (cinza e sem toque fora dos 4 jogadores, com "só com 4 jogadores"), Voltar e Começar. Abrir de novo traz as últimas escolhas marcadas; Voltar não muda nada.
- [ ] Instalação nova (sem `lifecounter_theme`): tema Fantástico.
- [ ] "Tema: <nome>" abre a tela de temas: 7 opções (Clássico, Fantástico, Moderno, Medieval, Mágico, Enriquecido, Xilogravura), cada uma desenhada no próprio tema, a atual marcada, e Voltar. Tocar num tema aplica na hora e volta à tela inicial já no tema novo; fechar e abrir o app mantém o tema; uma partida salva continua com os mesmos números.
- [ ] Em cada tema: Nova partida, tela de jogo (2, 4 em fileiras, 4 um de cada lado e 6 jogadores), campo de dano e de veneno, "Quem começa?" e tempo de partida legíveis e sem texto cortado.
- [ ] Em cada tema, a tela de jogo só tem preto e branco (sem cinza): depois de vários toques seguidos nos painéis não fica sujeira nem fantasma do número anterior.
- [ ] Clássico: igual ao visual de antes dos temas.

## Continuidade
- [ ] "Sair" / "Exit" (tela inicial ou menu da partida) sai do KOReader e volta à tela inicial do Kindle; o atalho
  "SAMV MTG Life Counter" da biblioteca (a capa continua a antiga, "CRYO" com floco de neve; um atalho já instalado com o nome antigo é trocado sozinho ao abrir o app) abre de novo e "Continuar partida" mostra os mesmos números.
- [ ] "Voltar ao menu principal" (menu da partida) mostra a tela inicial; "Continuar partida" volta à mesma partida.
- [ ] Deixar o Kindle dormir e acordar no meio da partida: números mantidos.
- [ ] Menu (barra central): sem "Reiniciar partida"; "Nova partida" vai direto para a tela Nova partida (sem confirmação).
- [ ] Número de variação: toques seguidos mostram a soma ("-6") em cima da vida, do dano de comandante e do veneno; some 3 s depois do último toque.
- [ ] Sem Wi-Fi o jogo funciona normalmente.

## Atualização
- [ ] Aviso de versão nova: abrir o app com Wi-Fi conectado e uma versão nova no Worker → em poucos segundos o botão vira "Atualizar (vN disponível)"; desligar o Wi-Fi e reabrir → o aviso continua; depois de instalar, some.
- [ ] "Atualizar" com Wi-Fi: mostra a versão disponível (ou "Already on version N" / "Já está na versão N") sem erro.
- [ ] Depois de instalar: reinicia o KOReader, a tela inicial mostra a versão nova e a partida salva continua.
- [ ] Versão quebrada de propósito: o plugin volta sozinho para a anterior.

Resultados e observações:
- [ ] Nova partida com 4 jogadores → seção "Mesa de 4" com as prévias (duas fileiras | um de cada lado), o último usado destacado. Um de cada lado: 4 triângulos (diagonais), cada um virado para a sua borda; ± pela metade do triângulo; campo de comandante/veneno dos laterais deitado para o jogador; botão redondo no centro abre o menu.
- [ ] Segurar o −/+ (vida e dano de comandante): ±10 na hora e mais ±10 a cada ~1 s até soltar; o número de variação soma tudo; cada passo só atualiza o painel (sem piscar a tela toda).
- [ ] Menu → "Quem começa?": número troca no centro (só aquele quadrado atualiza), para num jogador de 1 a N; o painel dele mostra "J3 começa" virado para ele; some na 1ª mudança de vida ou em 15 s.
- [ ] Debug: segurar 5 s "Voltar ao menu principal" liga/desliga (aviso curto); barra no pé com contador por segundo que PAUSA no descanso e volta ao acordar; "Log de debug" no menu da partida; arquivo settings/lifecounter_debug.log.
- [ ] Durante a partida: o botão de ligar e fechar a tampa põem o Kindle para dormir na hora (com o debug ligado, o contador pausa); sem toque, ele não dorme sozinho antes de 30 min.
- [ ] Travamento do AutoSuspend: em settings/lifecounter_trace.log, ao abrir o app, "AutoSuspend t1 fix: patched"; uma partida parada por mais de 15 min não trava mais (o Kindle dorme no fim do modo acordado).
- [ ] Caixa-preta: settings/lifecounter_trace.log tem "==== session start" (diz se a anterior fechou limpa), os toques ("tap x,y -> P2 minus" e "input tap"), telas (show/close), energia (power ...) e uma linha "alive" por minuto com o app aberto.
- [ ] Tempo de partida: texto pequeno ao lado do MENU (duas fileiras) ou acima/abaixo do botão redondo (mesa em X), virado para cada lado; muda uma vez por minuto (só a etiqueta atualiza); "Nova partida" volta para 0min; continuar uma partida salva mantém o tempo.
