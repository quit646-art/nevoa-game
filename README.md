# nevoa-game — Santuário da Névoa

Jogo 3D em Godot 4.3. A Mal0 não persegue mais o jogador: ela espera
parada na clareira da floresta animada (árvores e flores balançando,
vaga-lumes, folhas caindo e fogueira tremulando), ao lado de um anel
brilhante no chão.

## Como jogar

1. Clique em **JOGAR** — a transição de névoa leva você para a floresta.
2. Siga a trilha de terra até a clareira com a fogueira.
3. Aproxime-se da Mal0 e aperte **E** para conversar. Ela provoca o
   personagem e, no fim do diálogo, você escolhe **Aceitar** ou
   **Recusar agora**.
4. Recusar encerra a conversa (dá para falar com ela de novo depois).
   Aceitar inicia a cena animada com ela, com transição de névoa.
5. Na cena: **Espaço** avança o estágio, **A/D** gira a câmera,
   **1–5** pula para um estágio, **E** encerra, **R** reinicia.

## Controles

- **WASD** mover · **Shift** correr · **C** agachar · **Espaço** pular
- **F** lanterna · **E** interagir/conversar · **L** luz clara
- **Esc** pausa/cheats · **R** reiniciar

## Estrutura

- `scenes/Main.tscn` — cena principal (tudo é montado por código)
- `scripts/GameManager.gd` — estados do jogo, diálogo e transições
- `scripts/ForestMap.gd` — mapa da floresta animada e clareira
- `scripts/EnemyAI.gd` — Mal0 (modo parado/interagível)
- `scripts/Player.gd` — personagem jogável
- `scripts/HUD.gd` — menus, diálogo e fade de transição
