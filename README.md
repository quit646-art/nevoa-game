# nevoa-game — Santuário da Névoa

Jogo 3D em Godot 4.3. Ninguém persegue mais o jogador: a **Mal0** espera
parada na clareira da floresta animada (árvores e flores balançando,
vaga-lumes, folhas caindo, fogueira tremulando, lua e estrelas), e a
**Moo0** (vaquinha futa no estilo da Mal0, olhos dourados, chifres curvos e sininho dourado) espera no canto dela, no caminho a oeste.
Cada uma tem seu anel brilhante no chão, seu diálogo e sua cena.

## Como jogar

1. Clique em **JOGAR** — a transição de névoa leva você para a floresta.
2. Siga a trilha de terra: reto até a clareira da Mal0, ou vire a oeste
   (esquerda) pelo caminho de terra até o canto da Moo0.
3. Aproxime-se de uma delas e aperte **E** para conversar. Ela provoca o
   personagem e, no fim do diálogo, você escolhe **Aceitar** ou
   **Recusar agora**.
4. Recusar encerra a conversa (dá para falar com ela de novo depois).
   Aceitar inicia a cena animada com ela, com transição de névoa.
   - A cena da Mal0 usa as animações pareadas originais (Catch1–5).
   - A cena da Moo0 é nova e só dela: ela agarra e levanta o
     personagem, segurando com os braços (IK nas mãos, nos quadris e
     coxas dele), com movimento procedural de quadril, coluna, cabeça
     e rabo, balanço e impulso sincronizados, incluindo um giro com
     ele no colo. Ela é a versão futa feminina (peitos, cintura fina,
     quadril marcado). A cena avança sozinha pelos 5 estágios.
5. Na cena: **Espaço** avança o estágio, **A/D** gira a câmera,
   **1–5** pula para um estágio, **E** encerra, **R** reinicia.

## Abrir o jogo rápido

Use o `Jogar.bat`. Ele procura o Godot 4.3 no PC e, se não encontrar,
**baixa sozinho a versão portable oficial** para dentro do projeto, na
pasta `Godot4`, sem precisar instalar nada. Na **primeira vez em cada
pasta** ele também importa o projeto (o zip do GitHub não traz a pasta
`.godot`), e isso demora um pouco no console. Nas próximas vezes, **na
mesma pasta**, abre direto, porque o Godot portable já fica lá dentro.
Por isso, não baixe o zip de novo a cada atualização: mantenha a mesma
pasta e atualize só os arquivos (ou use o GitHub Desktop com Pull),
para a pasta `.godot` continuar lá e a abertura ser rápida.

## Controles

- **WASD** mover · **Shift** correr · **C** agachar · **Espaço** pular
- **F** lanterna · **E** interagir/conversar · **L** luz clara
- **Esc** pausa/cheats · **R** reiniciar

## Estrutura

- `scenes/Main.tscn` — cena principal (tudo é montado por código)
- `scripts/GameManager.gd` — estados do jogo, diálogos, cenas e transições
- `scripts/ForestMap.gd` — floresta animada, clareira e canto da Moo0
- `scripts/EnemyAI.gd` — Mal0 e Moo0 (modo parado/interagível)
- `scripts/ProceduralPose.gd` — pose procedural e IK manual dos braços
- `scripts/Player.gd` — personagem jogável
- `scripts/HUD.gd` — menus, diálogo e fade de transição
