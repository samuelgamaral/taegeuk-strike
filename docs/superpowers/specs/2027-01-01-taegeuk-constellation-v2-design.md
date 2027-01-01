# Taegeuk Strike v2.0 — Constelação Taegeuk (Design)

**Data:** 2027-01-01  
**Status:** Pronto para aprovação do usuário (revisão técnica concluída)  
**Base:** `main` em `v1.0.1` (`b78ebde`) — hotfix de ponteiros síncronos concluído  
**Abordagem escolhida:** Abordagem 1 — Constelação Taegeuk Unificada (Opção A)

---

## §1. Intenção e Contexto

Na v1.0.x, a progressão permanente do **Dojang** vive no **Altar de Faixas** (`AltarModal`, com apenas 5 trilhas / 11 níveis em [`belt_and_meta.dart`](file:///home/antigravity/taekwondo_roguelite/lib/models/belt_and_meta.dart)), e a aparência do herói muda apenas na cor da faixa (`hero_belt_overlay.png`).

O usuário pediu quatro evoluções centrais para a v2.0:
1. Substituir o Altar simples por uma **árvore de aprimoramentos com 1.000 nós**.
2. Em diferentes áreas da árvore, permitir **escolher e alternar entre diferentes classes**.
3. Fazer com que **aprimoramentos, armas e armaduras alterem visivelmente a aparência do personagem** em tempo real.
4. **Aprimorar a imagem de cada nova habilidade adquirida durante as runs**, com ilustrações exclusivas mais bonitas e animações mais chamativas e viciantes.

Na **Opção A**, a reformulação da árvore substitui exclusivamente o sistema permanente do **Dojang**, preservando intacto tudo o que já funciona bem na v1.0.1: movimentação 360° responsiva, controles multi-toque corrigidos (`_IsolatedPointerTarget`), campanha roguelite de 9 salas em 3 atos coreanos, as **16 Bênçãos de Trigrama** dentro das runs (agora com vitrine ilustrada e animações aprimoradas), áudio retrô offline em WAV e o Dojang jogável.

---

## §2. Objetivos, Não-Objetivos, Anti-Objetivos e Restrições

### Objetivos
- **Exatamente 1.000 nós conectados** (`id: 0..999`) em um único mapa radial navegável no Dojang, gerado de forma 100% determinística em Dart puro.
- **4 grandes setores temáticos** inspirados nos Trigramas coreanos, abrigando **8 classes desbloqueáveis** (2 por setor) além da classe inicial (*Aprendiz do Dojang*).
- **52 nós de Relíquia (Equipamento & Aparência):** 16 armas, 16 armaduras, 6 itens de cabeça, 6 itens de costas e 8 auras — todos renderizados em camadas em tempo real sobre o herói em combate e em prévia ampliada no modal.
- **Vitrine ilustrada e animações chamativas/viciantes para cada habilidade adquirida durante as runs:** arte exclusiva e animada para cada uma das 16 Bênçãos de Trigrama + recompensa de Won, abertura cinematográfica em cascata, brilho de raridade, partículas elementais vivas nos cards, explosão celebratória ao escolher e retorno animado à arena (com mini-ícones no `HudOverlay`).
- **Navegação fluida a 60 FPS** no Android (`800×360` paisagem) usando `CustomPainter` único com *viewport culling*, 3 níveis de detalhe (LOD) e *hit-test* espacial `O(1)`.
- **Economia generosa de Insígnias:** 15–40 nós acessíveis já nas primeiras runs, com compra de caminho mais curto (BFS) e **respec gratuito** no Dojang.
- **Migração sem perdas de saves v1 → v2:** reembolsa automaticamente em Insígnias todo o investimento feito no Altar antigo e preserva recordes e preferências.

### Não-Objetivos
- Sem multiplayer, contas online ou sincronização em nuvem.
- Sem sistema separado de inventário aleatório, loot boxes ou drops de equipamento com raridade fora da árvore (na Abordagem 1, classes, armas, armaduras e cosméticos são desbloqueados diretamente pelos nós da árvore).
- Sem remoção ou reescrita das 16 Bênçãos de Trigrama obtidas durante as runs (`BoonCatalog`).
- Sem alteração estrutural no loop de 9 salas / 3 atos (*Pátio Hanok*, *Floresta de Bambu*, *Templo da Montanha*) ou na IA base dos inimigos.

### Anti-Objetivos (o que seria falha mesmo funcionando tecnicamente)
- Renderizar 1.000 widgets Flutter individuais causando engasgos ou travamentos no celular.
- Poluição visual / "sopa de texto" ilegível na tela compacta em paisagem (`800×360`).
- *Power creep* sem teto quebrando a física de movimento, colisão/deslize em paredes ou o *feel* das esquivas perfeitas.
- Mudanças visuais imperceptíveis nos sprites `32×32` do herói (cada classe, arma, armadura, elmo/chapéu, capa e aura precisa ter silhueta ou paleta claramente legível).
- Apagar ou corromper o progresso salvo de jogadores que atualizarem da v1.0.x.

### Restrições
- **Stack existente:** Flutter `3.50.0` (`material_ui`), Dart `3.14.0`, Flame `1.38.2`, `shared_preferences`.
- **Android:** `minSdk 24` (Android 7.0+), `targetSdk 35`, `sensorLandscape`, 100% offline.
- **Idioma:** toda a interface, nomes, descrições, classes e equipamentos em **PT-BR**.
- **Desempenho:** alvo de 60 FPS no mapa da árvore e em combate com todas as camadas visuais ativas.

---

## §3. Abordagens Consideradas e Escolha

| Abordagem | Resumo | Trade-offs | Decisão |
|---|---|---|---|
| **1. Constelação Taegeuk Unificada** | Mapa radial único de 1.000 nós (núcleo + 4 setores de 249 nós), 8 classes desbloqueáveis na árvore, 52 nós-relíquia de armas/armaduras/visuais trocáveis livremente no Dojang. | Maior trabalho inicial no canvas com pan/zoom/culling e nas camadas do herói; entrega a fantasia completa estilo *Path of Exile* sem inventários extras. | **Escolhida pelo usuário** |
| 2. 5 Sub-árvores por Aba + Loot nas Runs | 1.000 nós divididos em 5 páginas (200 cada) + armas/armaduras caindo de elites/chefes com aba de inventário. | Leitura mais simples e caça a loot, mas quebra o impacto de uma única árvore monumental e polui o mobile com telas de inventário. | Descartada |
| 3. 6 Classes Iniciais no Centro + Multiclasse | Escolha de 1 entre 6 classes logo na raiz central, com pontes para misturar passivas e equipamentos. | Variedade imediata na 1ª run, mas tira a sensação de explorar áreas da árvore para descobrir e desbloquear novas classes. | Descartada |

---

## §4. Arquitetura da Constelação de 1.000 Nós (`ConstellationTree`)

### 4.1 Geração Determinística em Dart Puro
- O grafo completo é gerado deterministicamente na inicialização (cache singleton em memória) em código Dart puro (ex.: `lib/models/constellation_tree.dart` e `lib/models/constellation_catalog.dart`), **sem** embutir JSON estático gigante nem usar aleatoriedade não-semeada.
- Cada nó possui: `id` (`0..999`), `sector` (`core`, `geon`, `ri`, `gam`, `gon`), `ring` (`0..5`), `kind` (`root`, `minor`, `notable`, `classUnlock`, `relic`), `title`, `description`, `position` `(x, y)` no espaço lógico `3600×3600` (centrado em `(0, 0)`), `neighborIds`, `cost`, `statModifiers` e opcionalmente `classId` ou `gearId`.
- Distância mínima garantida entre quaisquer dois nós: `>= 42` unidades lógicas (sem sobreposição visual ou de toque).

### 4.2 Topologia Radial Unificada
- **Núcleo do Dojang — `4` nós (`id: 0..3`):**
  - `id: 0` = **Raiz Taegeuk** em `(0, 0)` — custo `0`, sempre desbloqueado, conectado aos nós `1..3` (3 nós menores de sinergia do núcleo em anel interno, custo `1` Insígnia cada: Vitalidade, Potência e Agilidade).
  - Os 3 nós de sinergia conectam-se de forma simétrica aos portões de entrada (Anel 1) dos 4 setores cardeais (todo setor tem pelo menos 1 acesso direto a partir do núcleo).
- **4 Grandes Setores Temáticos — `249` nós cada × `4` = `996` nós (`4 + 996 = 1.000`):**
  - **Norte — ☰ Céu & Trovão (`geon`, `#2D82E0` / `#7AE4FF`):** velocidade de movimento, dash, esquiva perfeita, cadência, chance de crítico e sinergias elétricas.
  - **Leste — ☲ Lâmina & Fogo (`ri`, `#CD2E3A` / `#FF8A3D`):** dano base, alcance melee, arco de ataque, ganho/dano de Fúria Taegeuk e dano crítico.
  - **Sul — ☵ Água & Sombra (`gam`, `#1E8A6E` / `#5BEAD0`):** cargas e recarga de Ki, dano de Ki, recarga do Especial, cura por sala limpa, vida máxima leve e agilidade.
  - **Oeste — ☷ Terra & Ferro (`gon`, `#F2B705` / `#C9A46C`):** vida máxima, redução de dano, escudo inicial de Jade, knockback, bônus de *Wall-Slam*, quebra-guarda e revives.
- **Estrutura interna de cada setor (`249` nós em 5 anéis):**
  - **Anel 1:** tronco de entrada (`~18` nós menores + `2` notáveis).
  - **Anel 2:** bifurcação em 2 sub-ramos esquerdo/direito (`~38` nós menores + `4` notáveis + **`2` Nós de Classe** a ~7–9 passos da raiz).
  - **Anel 3:** constelações intermediárias (`~52` nós menores + `8` notáveis + **`4` Relíquias médias** — 2 armaduras médias + 2 armas/acessórios de meio de jogo).
  - **Anel 4:** ramos avançados e encaixes das pontes inter-setor (`~56` nós menores + `8` notáveis + **`3` Relíquias avançadas** — acessórios/auras/armas).
  - **Anel 5:** coroa externa lendária (`~40` nós menores + `8` notáveis + **`6` Relíquias lendárias** — 2 armas lendárias + 2 armaduras lendárias + 1 acessório + 1 aura suprema).
  - *(Os totais exatos por setor fecham em `204 menores + 30 notáveis + 2 classes + 13 relíquias = 249`.)*
- **Pontes inter-setor (`8` arestas):**
  - 4 pontes no Anel 3 e 4 pontes no Anel 5 conectando em sentido horário: `Norte (geon) ↔ Leste (ri)`, `Leste (ri) ↔ Sul (gam)`, `Sul (gam) ↔ Oeste (gon)`, `Oeste (gon) ↔ Norte (geon)`.

### 4.3 Distribuição Exata dos 1.000 Nós e Custos

| Tipo (`ConstellationNodeKind`) | Núcleo | Por Setor | Total | Custo em Insígnias |
|---|---:|---:|---:|---|
| `root` (*Raiz Taegeuk*) | 1 | 0 | **1** | `0` (inicial) |
| `minor` (atributos modulares) | 3 | 204 | **819** | Anel 1: `1` · Anel 2: `2` · Anel 3: `3` · Anel 4: `5` · Anel 5: `8` |
| `notable` (passivas fortes / clusters) | 0 | 30 | **120** | Anéis 1–2: `4` · Anel 3: `6` · Anel 4: `9` · Anel 5: `12` |
| `classUnlock` (desbloqueia Classe jogável) | 0 | 2 | **8** | `10` (acessível na 1ª–2ª run!) |
| `relic` (arma, armadura, cabeça, costas ou aura) | 0 | 13 | **52** | Anel 3: `6–10` · Anel 4: `12–15` · Anel 5: `16–20` |
| **Total** | **4** | **249** | **1.000** | — |

### 4.4 Regras de Compra, Caminho (BFS) e Respec
- **Adjacência:** um nó só pode ser desbloqueado manualmente se pelo menos um vizinho em `neighborIds` já estiver em `unlockedNodeIds`.
- **Compra de caminho mais curto (BFS):** ao tocar em um nó bloqueado fora da fronteira, o sistema executa BFS (preferindo menor custo total em caso de empate de distância em passos — Dijkstra/BFS ponderado opcional) a partir do conjunto `unlockedNodeIds` até o alvo. O caminho é destacado em linha dourada pulsante no canvas, exibindo `Comprar Caminho (N nós · X Insígnias)`. Ao confirmar com saldo suficiente, todos os nós do caminho são desbloqueados em uma única transação salva em disco.
- **Equipamento automático opcional / rápido:** ao desbloquear um nó de Classe ou Relíquia, exibe um botão imediato **"Equipar Agora"** no cartão do nó (sem forçar a troca caso o jogador esteja satisfeito com o visual atual).
- **Respec gratuito:** botão **"Resetar Árvore"** com modal de confirmação devolve 100% das Insígnias gastas nos nós `1..999`, redefine `unlockedNodeIds = {0}` e volta `loadout` para a classe inicial *Aprendiz do Dojang* (com slots de equipamento limpos). O usuário nunca perde moedas.

---

## §5. As 8 Classes Selecionáveis (+ Classe Inicial)

Todos os atributos numéricos dos nós **`minor` e `notable`** desbloqueados se aplicam **globalmente**, independentemente da classe equipada. A **Classe ativa** (`activeClassId`, trocável livremente no Dojang entre as desbloqueadas) define o **arquétipo de combate**, modificadores estruturais de `AttackSwingEvent` / `MovementController` e o **visual base** (incluindo o estilo visual da arma base da classe quando `weaponId == null`).

*(Decisão de design)* O estilo visual de arma base concedido pela Classe **não adiciona atributos extras** além das passivas abaixo e **não desbloqueia nem substitui** nenhum dos 16 nós de Arma Relíquia dos Anéis 3–5. Qualquer Arma Relíquia desbloqueada pode ser equipada **em qualquer classe** (*cross-class*), preservando 100% das passivas de `activeClassId`.

### Classe Inicial (sempre disponível)
- **`aprendiz` — Aprendiz do Dojang:** Taekwondo clássico v1.0.1 (sem modificadores extras, dobok branco, punhos/pés nus).

### As 8 Classes Desbloqueáveis na Árvore (Anel 2)

| # | ID | Nome | Setor (Sub-ramo) | Modificadores & Passiva de Classe | Estilo Visual da Arma Base (`weaponId == null`, sem bônus extra) |
|---|---|---|---|---|---|
| 1 | `mestreTaegeuk` | **Mestre Taegeuk** | Norte-Oeste (*Geon*) | `+15%` cadência de chutes, `+25%` dano de Contra-Ataque pós-esquiva, Chute 3 com `+15%` alcance. | *Grevas Taegeuk Ancestrais* |
| 2 | `lutadorTrovao` | **Lutador do Trovão** | Norte-Leste (*Geon*) | `+15%` distância de Dash, `+1` carga de Dash, *Dash-Kick* dispara arco elétrico em 1 inimigo próximo ao acertar. | *Grevas Relâmpago* |
| 3 | `laminaHwarang` | **Lâmina Hwarang** | Leste-Norte (*Ri*) | `+28%` alcance melee, arco de ataque `+25°`, `+18%` dano base, cadência `-8%` (cortes amplos). | *Espada Hwandudaedo* |
| 4 | `dancarinoVento` | **Dançarino do Vento** | Leste-Sul (*Ri*) | Especial com `+30%` raio e `-20%` recarga; Chute 3 emite rajada frontal extra de vento. | *Leques Buchae Carmesins* |
| 5 | `invocadorKi` | **Invocador de Ki** | Sul-Leste (*Gam*) | `+1` carga de Ki, `-20%` recarga de Ki, `+30%` dano de Ki e projétil *Kihap* perfura `+1` inimigo extra. | *Orbes Espirituais de Jade* |
| 6 | `sombraAdagas` | **Sombra das Adagas** | Sul-Oeste (*Gam*) | `+12%` velocidade de movimento, `+18%` chance de crítico, janela de Esquiva Perfeita `+25%`, cadência `+20%`, alcance `-10%`. | *Adagas Gêmeas da Lua* |
| 7 | `mongeBastao` | **Monge do Bastão** | Oeste-Sul (*Gon*) | `+32%` alcance melee, `+35%` knockback (foco em *Wall-Slam*), Especial 360° causa `+25%` dano contra guarda ativa. | *Bastão Bo de Ferro-Bambu* |
| 8 | `guardiaoFerro` | **Guardião do Ferro** | Oeste-Norte (*Gon*) | `+35` Vida Máxima, `+15%` redução de dano, começa cada sala com `+20` Escudo de Jade, Chute 3 quebra guarda. | *Manoplas de Ferro Joseon* |

### Contratos Exatos das 5 Passivas de Classe *(Decisão de design)*
Para eliminar ambiguidades na implementação de `MovementController`, `CombatEngine` e `TaegeukGame`:

1. **`dancarinoVento` (Rajada no Chute 3):** ao disparar `FighterAction.kick3`, além do golpe primário, emite uma **hitbox instantânea secundária em cone frontal** (`arcRadians = 60°`) atingindo apenas inimigos situados estritamente além do alcance primário de `kick3` até **`+14 px`**, causando **`40%` do `damageScale` de `kick3`**. Não cria novo loop de projétil e não acerta duas vezes alvos à queima-roupa. Exibe VFX curto de rajada de vento.
2. **`invocadorKi` (Perfuração de *Kihap*):** `KiProjectile` ganha o campo `int remainingPierces` (base `0`, `+1` para `invocadorKi`). No impacto, registra o alvo em `hitIds` e decrementa `remainingPierces` antes de consumir o projétil. Os efeitos de área/rebote das Bênçãos (**`Kihap Tempestuoso`** e **`Onda de Lótus`**) disparam **somente no 1º impacto** de cada projétil lançado (evitando multiplicação quadrática de AoE).
3. **`sombraAdagas` (Janela de Esquiva Perfeita `+25%`):** escala a janela total (`0.15s dash + 0.04s grace = 0.19s`; `+25% = +0.0475s`) estendendo `_dashIFrameGraceTimer` de `0.04s` para **`0.0875s`** (total **`0.2375s`**). A duração física do dash (`0.15s`) e o deslocamento permanecem inalterados.
4. **`mongeBastao` (`+25%` dano em escudos/guarda no Especial):** durante `FighterAction.special`, o multiplicador `+25%` aplica-se exclusivamente contra inimigos com `hasFrontalShield == true` cuja guarda ainda esteja ativa (`guardBrokenTimer <= 0`) no instante do golpe que quebra a guarda.
5. **`lutadorTrovao` (Arco elétrico no *Dash-Kick*):** dispara **apenas ao acertar um inimigo** (*on hit*, nunca no ar/whiff). Origem = inimigo atingido, saltando para **1 outro inimigo vivo mais próximo** dentro de `CombatEngine.chainLightningRange` (`95 px`), causando **`50%` de `CombatEngine.baseKickDamage * buildStats.damageMultiplier`** (`9 * damageMultiplier`).

---

## §6. Armas (16), Armaduras (16), Acessórios (12) e Auras (8) — Aparência em Camadas

### 6.1 Slots do `HeroLoadout` e Regra de Atributos
```dart
class HeroLoadout {
  final HeroClassId activeClassId; // default: HeroClassId.aprendiz
  final String? weaponId;          // null => estilo visual base da classe (sem bônus extra)
  final String? armorId;           // null => paleta/dobok padrão da classe
  final String? headgearId;        // null => sem acessório de cabeça
  final String? backId;            // null => sem acessório de costas
  final String? auraId;            // null => sem aura extra
}
```
*(Decisão de design)* **Relíquias só concedem atributos enquanto EQUIPADAS** no slot correspondente de `HeroLoadout`. Desbloquear uma Relíquia apenas habilita o item para seleção; desbloquear 16 armaduras **não** empilha passivamente 16 bônus defensivos nem ocorre dupla contagem.

Todos os 52 nós de Relíquia estão distribuídos simetricamente (`13` por setor):

- **16 Armas (`4` por setor — 2 médias no Anel 3/4 + 2 lendárias no Anel 5, nomes exclusivos sem colisão com as armas base das Classes):**
  - **Norte (*Geon*):** *Grevas do Relâmpago*, *Grevas Taegeuk Celestes*, *Manoplas da Tempestade*, *Botas do Vento Divino*.
  - **Leste (*Ri*):** *Espada Hwandudaedo de Aço*, *Espada Imperial do Dragão*, *Leques Buchae de Fogo*, *Leques do Tufão Dourado*.
  - **Sul (*Gam*):** *Orbes de Jade Puro*, *Orbes do Eclipse*, *Adagas da Lua Crescente*, *Adagas Sombrias de Jade*.
  - **Oeste (*Gon*):** *Bastão Bo de Bambu Sagrado*, *Bastão do Céu*, *Manoplas de Ferro Forjado*, *Alabarda do Tigre Branco*.
  - *Bônus típicos (apenas equipada):* `+6%..+18%` dano, ajustes de alcance (`+8%..+25%`), arco, crítico (`+5%..+15%`), dano de Ki ou knockback.
  - Cada arma define uma **geometria pixel-art própria** e a **cor/estilo visual de `SlashArcVfx`** (ex.: corte carmesim longo para espada, leque de vento ciano/dourado, arco elétrico azul para grevas, onda pesada dourada para bastão/alabarda).
- **16 Armaduras (`4` por setor — 2 médias no Anel 3 + 2 lendárias no Anel 5):**
  - *Bônus típicos (apenas equipada):* `+10..+40` Vida Máxima, `+4%..+12%` redução de dano, `+10..+25` Escudo de Jade inicial por sala, ou `+5%..+10%` vel. movimento / ganho de Fúria.
  - Alteram visualmente: **paleta principal do dobok/couraça** (tinta modulada preservando contornos `inkBlack`), **peitoral/lamelas**, **ombreiras** e **braçadeiras/grevas**.
- **6 Itens de Cabeça (`headgearId` — bônus leves temáticos apenas quando equipado, ex. `+4%..+6%` vel. mov., `+5%` crítico, `+8` Vida Máx., `+5%` Insígnias):**
  1. *Bandana Carmesim* (com pontas agitadas no vento) — Norte
  2. *Chapéu Gat Joseon* (aba larga preta icônica) — Norte
  3. *Elmo de Tigre Baekho* (detalhes dourados e brancos) — Leste
  4. *Coroa Imperial Silla* (dourada ornamental) — Sul
  5. *Máscara Sombria* (cobrindo o rosto com olhos brilhantes) — Sul
  6. *Diadema de Jade* (cristal jade na testa) — Oeste
- **6 Itens de Costas (`backId` — bônus leves temáticos apenas quando equipado, ex. `+5%..+8%` ganho de Fúria, `+4%` redução de dano, `+5%` vel. mov.):**
  1. *Fitas de Guerra Azuis* — Norte
  2. *Capa Imperial Carmesim* (ondula ao correr/chutar) — Leste
  3. *Manto de Chamas* (borda alaranjada animada) — Leste
  4. *Asas de Vento* (estilizadas translúcidas) — Sul
  5. *Anel de Trigramas* (halos dos 4 símbolos girando lentamente atrás do herói) — Oeste
  6. *Estandarte do Dojang* (flâmula de guerra vertical) — Oeste
- **8 Auras (`auraId` — 2 por setor; bônus leves temáticos apenas quando equipada, ex. `+5%` Insígnias, `+6%` ganho de Fúria, `+4%` crítico, `+5` Escudo inicial):**
  - Norte: *Aura Relâmpago*, *Rastro Dourado Celeste*
  - Leste: *Aura de Chamas*, *Olhos Carmesins*
  - Sul: *Névoa de Jade*, *Rastro Sombrio*
  - Oeste: *Pedras Orbitantes*, *Aura Taegeuk Suprema* (anel giratório azul/vermelho/dourado)

### 6.2 Renderização em Camadas (`HeroVisualComposer`)
Para preservar 100% da arte base existente (`hero_sheet.png` e `hero_belt_overlay.png`, quadros `32×32` com âncora `[16, 29]`, sem precisar regerar dezenas de combinações de spritesheets gigantes), criaremos um compositor procedural em pixel-art nítido (`HeroVisualComposer`, usando coordenadas inteiras alinhadas à grade `1px` e `isAntiAlias = false`):

**Ordem exata de desenho por frame** (respeitando `flipX`, `opacity` e `_hitFlashTimer`):
1. **Rastros de Dash (`DashGhost`):** tintados pela cor da Aura/Classe/Faixa.
2. **Sombra no chão + Aura de solo** (círculo/anel pixelado animado sob os pés).
3. **Costas (`backId`):** capa/fitas/asas/anel de trigramas/estandarte atrás do corpo (com leve balanço por `_animTime` e pose `idle/run/kick/dash`).
4. **Corpo base (`hero_sheet.png`):** desenhado normalmente, aplicando modulação sutil de cor da **Armadura** equipada quando fora de *hit-flash* (mantendo branco no *hit-flash*).
5. **Camada de Armadura (`armorId`):** peitoral/couraça, ombreiras, braçadeiras e caneleiras pixeladas ancoradas no tronco/ombros de cada pose.
6. **Faixa dinâmica (`hero_belt_overlay.png`):** preservando integralmente as 6 cores automáticas de `BeltRank` (`BlendMode.modulate`).
7. **Cabeça (`headgearId`):** bandana, chapéu *Gat*, elmo de tigre, coroa, máscara ou diadema ancorados no topo da cabeça da pose ativa.
8. **Arma (`weaponId` ou estilo visual base da Classe):** espada, bastão, leques, adagas, manoplas, grevas, orbes ou alabarda ancorados na mão/perna ativa de cada pose (`idle`, `run1..4`, `dash`, `kick1..3`, `dashKick`, `special`, `ki`, `fury`), girando/estendendo nos quadros de ataque!
9. **Aura frontal / partículas orbitantes (`auraId`):** faíscas, chamas, névoa, pedras em órbita e olhos brilhantes + anéis de Escudo de Jade e Contra-Ataque.

**Prévia ao vivo (`HeroVisualPreview`):** um widget Flutter reutilizável renderiza o mesmo `HeroVisualComposer` em escala `3.5x–4x` (com `FilterQuality.none` e animação `idle` / toggle rápido de pose `Chute`!) dentro da gaveta **Aparência / Classes** e ao inspecionar qualquer nó de Classe ou Relíquia.

---

## §7. Agregação de Atributos (`HeroBuildStats`), Caps e Faixas

### 7.1 `HeroBuildStats` Imutável
Criamos uma classe pura `HeroBuildStats` calculada por `ConstellationStatsResolver.resolve(meta: MetaProgress, tree: ConstellationTree)`:
- Soma **exclusivamente**:
  1. Todos os `statModifiers` dos nós **`minor` e `notable`** contidos em `meta.unlockedNodeIds` (nunca nós `relic` não equipados).
  2. As passivas da Classe ativa (`meta.loadout.activeClassId`).
  3. Os `statModifiers` das Relíquias **atualmente equipadas** em `meta.loadout` (`weaponId`, `armorId`, `headgearId`, `backId`, `auraId` — apenas se o nó correspondente estiver desbloqueado!).
  4. As passivas automáticas de `BeltRank`.
- **Substitui** a leitura direta dos 5 upgrades legados do Altar dentro de `MovementController`, `CombatEngine` e `TaegeukGame`.
- **Regras de composição com as 16 Bênçãos de Trigrama:**
  - *Dano:* `baseDamage * buildStats.damageMultiplier * swing.damageScale * boonMultipliers`
  - *Alcance / Arco / Knockback / Cadência:* aplicados diretamente ao gerar `AttackSwingEvent` e na duração das ações em `MovementController`
  - *Redução de Dano:* soma aditiva (Árvore + Armadura + Classe + Acessórios + *Postura da Montanha*), **limitada ao cap de `60%`**
  - *Vida Máxima:* `((GameConstants.baseMaxHp + buildStats.bonusMaxHp) * fonteDaMontanhaMultiplier).round() + run.ginsengBonusHp` (campo explícito da §8.2!)
  - *Escudo de Jade inicial e Bênção Muralha de Jade *(Decisão de design)*:*
    - `startingShield` (soma de Classe + Armadura + nós `gon` + Aura) é limitado a **`startingShieldCap = 60`**.
    - O teto dinâmico da Bênção **`Muralha de Jade`** passa a ser `min(maxTotalShieldCap, max(CombatEngine.jadeShieldCap, buildStats.startingShield + CombatEngine.jadeShieldCap))` (com `maxTotalShieldCap = 80`), mantendo o limite de ganho por sala (`roomJadeShieldGranted <= 20`). Assim, *Muralha de Jade* continua útil mesmo com `guardiaoFerro` ou armaduras pesadas!

### 7.2 Caps Rígidos de Segurança
Para evitar que 1.000 nós destruam a sensação de movimentação, atravessamento de paredes ou balanceamento:

| Atributo | Cap Máximo |
|---|---|
| Velocidade de movimento | `1.60x` (`playerMoveSpeed`) |
| Cadência de ataque (fator de velocidade) | `1.45x` (mín. `~0.69x` duração base) |
| Cargas de Dash (total com *Vento Celeste*) | `4` |
| Cargas de Ki | `5` |
| Revives por run | `3` |
| Redução de dano combinada | `60%` |
| Chance de Crítico | `75%` |
| Redução de recarga (Especial / Ki / Dash) | `45%` |
| Alcance melee extra (multiplicador) | `1.60x` |
| Escudo de Jade inicial (`startingShieldCap`) | `60` |
| Escudo de Jade total (`maxTotalShieldCap`) | `80` |

### 7.3 Faixas Automáticas (`BeltRank`)
Mantemos exatamente as 6 cores, nomes e passivas das Faixas, recalibrando apenas `minTotalRanks` para contar o total de **nós desbloqueados excluindo o nó raiz `0`**:
- **Faixa Branca:** `0` nós
- **Faixa Amarela:** `5` nós
- **Faixa Verde:** `20` nós
- **Faixa Azul:** `50` nós
- **Faixa Vermelha:** `120` nós
- **Faixa Preta:** `250` nós *(mantém Aura Dourada no Dash + `+20%` Crítico)*

---

## §8. Economia de Insígnias e Migração de Save (v1 → v2)

### 8.1 Economia Rebalanceada (Insígnias de Faixa) *(Decisão de design: alinhada ao `RoomDirector` atual)*
Mantemos intacta a estrutura de 9 salas de [`room_director.dart`](file:///home/antigravity/taekwondo_roguelite/lib/simulation/room_director.dart) (Sala 3 = `RoomType.miniBoss`, Sala 6 = `RoomType.elite` com 5 inimigos reforçados, Sala 9 = `RoomType.finalBoss`) e seus testes existentes:
- Adicionar o campo opcional `bool isElite = false` em `EnemyInstance` (`lib/simulation/enemy_ai.dart`), preenchido como `true` pelo `RoomDirector` para inimigos gerados em salas `RoomType.elite` (como a Sala 6).
- Inimigo comum (`!isBoss && !isElite && !isDummy && !isSummon`): **`+2`** Insígnias (somado em `RunState.pendingInsignias`).
- Inimigo Elite (`isElite && !isBoss`): **`+5`** Insígnias (Sala 6 gera 5 elites → `+25` Insígnias).
- Mini-Chefe (Sala 3, `isBoss && roomType == RoomType.miniBoss`): **`+20`** Insígnias.
- Chefe Final *Grão-Mestre Baekho* (Sala 9, `isBoss && roomType == RoomType.finalBoss`): **`+45`** Insígnias.
- Bônus por sala limpa ao terminar a run: **`+6`** por sala.
- Bônus de vitória completa: **`+100`** Insígnias.
- Portas de Insígnias: **`+20`** (Ato 1), **`+30`** (Ato 2), **`+40`** (Ato 3).
- Botequim de Chá (compra de Insígnias): **`+25`** (Sala 5), **`+40`** (Sala 8).
- Ao fim da run, aplica-se `(1.0 + beltRank.insigniaBonus + buildStats.insigniaBonus)`.
- *Ritmo esperado:* 1ª run (morrendo na Sala 3–4) ≈ `35–55` Insígnias → compra **~15–22 nós** e desbloqueia a **1ª Classe**; 1 vitória completa ≈ `240–320+` Insígnias → desbloqueia dezenas de nós, novas Classes e Relíquias visuais!

### 8.2 Persistência, Migração Lossless (v1 → v2) e Reconciliação de `RunState`
- `StorageService` continua usando `SharedPreferences` (`taegeuk_meta_v1` para compatibilidade e atualização in-place sem perder o save do usuário).
- Novos campos em `MetaProgress.toJson()`:
  - `'schemaVersion': 2`
  - `'unlockedNodeIds': List<int>` (ordenado, contendo sempre `0`, validado contra `0..999`)
  - `'loadout': Map<String, dynamic>` (`HeroLoadout.toJson()`)
- **Regra de migração automática v1 → v2** (quando `schemaVersion` está ausente ou `< 2` e existe mapa legado `'upgrades'`):
  1. Calcula exatamente quantas Insígnias foram gastas em cada trilha de `AltarUpgradeId` somando `costs[0..level-1]`.
  2. Soma esse reembolso ao campo `insignias` atual do jogador.
  3. Define `unlockedNodeIds = {0}` e `loadout = HeroLoadout.initial()`.
  4. Preserva integralmente `totalRuns`, `totalWins`, `bestRoom`, `bestClearSeconds`, `sfxEnabled`, `musicEnabled` e `hapticsEnabled`.
  5. Salva o formato v2 na próxima escrita.
- Mantemos `AltarUpgradeId` (ou `LegacyAltarCosts`) exclusivamente para migração de saves v1 e testes de regressão.
- **Reconciliação segura de `RunState` salvo *(Decisão de design)*:**
  - Adicionar `int ginsengBonusHp = 0` (opcional, default `0` ao carregar saves v1) em `RunState`, incrementado explicitamente ao consumir *Chá de Ginseng* (em portas ou no Botequim de Chá) em vez de deduzir subtraindo `computeMaxHp`.
  - Em `continueSavedRun()`: recalcular `newMaxHp = CombatEngine.computeMaxHp(meta: _meta, boons: run.boons, ginsengBonusHp: run.ginsengBonusHp)`, fazer `hp = run.hp.clamp(1, newMaxHp)` (**sem cura grátis** ao voltar do Dojang), `revivesLeft = run.revivesLeft.clamp(0, buildStats.revivesPerRun)` (**sem ganhar revives extras** no meio da run) e `shield = run.shield.clamp(0, buildStats.maxTotalShieldCap)`.

---

## §9. Interface da Árvore no Celular (`ConstellationModal`)

### 9.1 Ponto de Acesso no Dojang
O Altar no Dojang continua acessível pelo mesmo botão contextual `[INTERAGIR]`, agora rotulado **"Abrir Árvore"**, abrindo `ConstellationModal` (substituindo o antigo `AltarModal`). O botão **Fechar** continua usando `TaegeukGame.closeOverlay()`.

### 9.2 Desempenho 60 FPS no Canvas (`ConstellationCanvas`)
- Um único `CustomPaint` dentro de um controlador de pan + pinça de zoom (`0.22x` a `1.85x`, iniciado focado no centro em ~`0.55x` mostrando o Núcleo e os Anéis 1–2 com as 8 Classes visíveis ao redor!).
- **Viewport culling:** antes de desenhar arestas e nós, calcula o `Rect` visível em coordenadas lógicas (`3600×3600`) com margem de segurança e ignora tudo fora da tela.
- **3 níveis de detalhe (LOD):**
  - *Macro (`scale < 0.42`):* halos de setor, símbolos ☰/☲/☵/☷, arestas finas, nós de Classe e Relíquia destacados com brilho e pontos compactos para nós menores.
  - *Médio (`0.42 ≤ scale < 0.90`):* todos os nós visíveis com cor de estado (bloqueado / adjacente comprável / desbloqueado / no caminho BFS / filtrado), glifos simples para Notáveis/Classes/Relíquias.
  - *Detalhado (`scale ≥ 0.90`):* anéis de raridade, ícones completos e rótulos curtos sob Classes, Relíquias e nó selecionado.
- **Hit-test espacial `O(1)`:** grade de células (`120×120` unidades lógicas por bucket) mapeando o toque para o nó mais próximo dentro de um raio mínimo confortável em *dp* (`>= 24dp`).

### 9.3 Layout Compacto em Paisagem (`800×360`, zero overflow)
```
┌────────────────────────────────────────────────────────────────────────────┐
│ [🛡 142 Insígnias] [47/1000] [Faixa Verde] │ [◎][☰][☲][☵][☷] │ [👤][↺][✕] │
├────────────────────────────────────────────────────────────────────────────┤
│                                                                            │
│                                                       ┌──────────────────┐ │
│             Canvas 60 FPS da Constelação              │ Lâmina Hwarang   │ │
│        (arrastar / pinça / pulso no caminho)          │ Classe · ☲ Leste │ │
│                                                       │ [Prévia 3.5x]    │ │
│                                                       │ +28% alcance...  │ │
│                                                       │ Caminho: 4 nós   │ │
│                                                       │ [Comprar (18)]   │ │
│                                                       └──────────────────┘ │
│ [Todos] [Disponíveis] [Classes] [Armas] [Armaduras] [Visuais]  [−] [+]     │
└────────────────────────────────────────────────────────────────────────────┘
```
- **Barra superior (`~44dp`):** saldo de Insígnias, contador `X/1000`, pílula de Faixa, salto animado rápido (`◎` Centro, `☰` Norte, `☲` Leste, `☵` Sul, `☷` Oeste), botão **Aparência/Classes** (`👤`), botão **Resetar** (`↺`, abre confirmação) e **Fechar** (`✕`).
- **Cartão lateral direito (`~232dp`, retrátil):** aparece ao tocar em qualquer nó. Mostra nome, setor, tipo, efeitos exatos, prévia ao vivo (`HeroVisualPreview`) para Classes/Relíquias, custo unitário ou **Comprar Caminho (N nós · X Insígnias)** e botão **Equipar** quando desbloqueado (exibindo se os atributos são ativos somente quando equipado).
- **Gaveta/aba "Aparência & Classes":** ao tocar em `👤`, sobrepõe um painel limpo mostrando o herói ampliado (`HeroVisualPreview` com botões `Parado` / `Chute` para testar a animação!) à esquerda e 6 seletores compactos à direita (**Classe**, **Arma**, **Armadura**, **Cabeça**, **Costas**, **Aura**) listando apenas o que já foi desbloqueado + opção padrão/remover.
- **Rodapé esquerdo:** chips de filtro (`Todos`, `Disponíveis`, `Classes`, `Armas`, `Armaduras`, `Visuais`) que fazem os nós correspondentes pulsarem no mapa + botões discretos de zoom `−` / `+` para acessibilidade sem pinça.

### 9.4 Vitrine Ilustrada e Animações Viciantes das Bênçãos nas Runs (`BoonModal`, `ScrollUpgradeModal`, `HudOverlay` e Arena)

- **Arte ilustrada e viva para cada uma das 16 Bênçãos + Won (`BoonArtwork`):**
  - Novo componente `BoonArtwork` (`CustomPainter` vetorial multi-camadas de alta definição, nítido em qualquer DPI Android, com animação contínua sincronizada por `phase` `0..1`) substituindo o simples caractere de texto por um **medalhão ornamental coreano `56×56`** com arte exclusiva para cada `BoonId`:
    - *Geon (☰ Céu/Trovão):* `chuteRelampago` (silhueta de chute giratório + raio zigue-zague pulsante), `passoDoTrovao` (passo fantasma + nuvem de tempestade e faíscas), `kihapTempestuoso` (esfera de Ki com 2 arcos elétricos saltando), `ventoCeleste` (redemoinho de nuvens coreanas *Gureum* e penas douradas).
    - *Ri (☲ Fogo/Sol):* `chamaDoDragao` (chama em formato de dragão ondulando), `rastroIncandescente` (pegadas em brasa com fagulhas subindo), `tornadoSolar` (vórtice solar dourado-carmesim rotacionando), `espiritoArdente` (fênix/chama explodindo em pétalas incandescentes).
    - *Gam (☵ Água/Gelo):* `mareGelida` (onda coreana com cristais de gelo facetados brilhando), `fluxoSereno` (gota luminosa de jade sobre anéis d'água), `ondaDeLotus` (flor de lótus glacial desabrochando), `fonteDaMontanha` (pico montanhoso com cascata cintilante e núcleo vital).
    - *Gon (☷ Terra/Montanha):* `forcaDaRocha` (impacto quebrando granito com rachaduras douradas), `muralhaDeJade` (escudo hexagonal de jade gravado com pulso energético), `terremotoNaeryo` (golpe descendente irradiando ondas sísmicas douradas), `posturaInabalavel` (pilar montanhoso + selo Taegeuk blindado).
    - *Recompensa Won (`goldFallback`):* pilha de moedas coreanas tradicionais *Yeopjeon* (furo quadrado central) com brilho giratório.
  - Uma versão compacta (`20×20`) do mesmo `BoonArtwork` aparece também nas pílulas de bênçãos ativas no **`HudOverlay`**, deixando o HUD muito mais legível e vistoso durante o combate.
- **Animações chamativas e viciantes em `BoonModal` e `ScrollUpgradeModal`:**
  - **Abertura dramática (~`420ms`):** vinheta elemental tintada pelo Trigrama + raios suaves rotativos (*god rays*) atrás do cabeçalho + entrada elástica do selo `☰/☲/☵/☷` + entrada em cascata dos 3 cards (`0ms`, `85ms`, `170ms`) subindo com inclinação 3D (`Matrix4` perspective tilt) e *overshoot* elástico.
  - **Vida contínua nos cards (60 FPS):** partículas elementais próprias flutuando dentro/ao redor do card (faíscas *Geon*, brasas *Ri*, flocos/bolhas *Gam*, fragmentos jade/ouro *Gon*), feixe diagonal de brilho holográfico (*shimmer sweep*) percorrendo cards **Raros** (safira) e **Épicos / Ouro** (ouro imperial pulsante), e o emblema `BoonArtwork` animado em tempo real.
  - **Celebração explosiva ao escolher (`selectionDuration = 320ms`, respeitando `MediaQuery.disableAnimations` para `0ms` instantâneo):** bloqueia duplo-toque, esmaece os outros 2 cards (`scale → 0.90`, `opacity → 0`), faz o card escolhido pulsar (`scale 1.0 → 1.08`), dispara **explosão radial de ~20 partículas + 2 anéis de choque** + clarão branco-dourado + carimbo animado **"ADQUIRIDO!"** (ou **"EVOLUÍDO!"** / **"TROCADO!"**), acompanhado de áudio `boonPick` e haptic reforçado (`heavy` para Épico/Novo, `medium` para Comum/Raro). Só então dispara `onSelect` fechando o modal.
  - **Retorno triunfal à arena (`TaegeukGame`):** ao aplicar a bênção e voltar para o jogo, o herói emite uma onda elemental dupla + chuva de partículas na cor do Trigrama e um **banner celebratório curto (~`1.6s`)** no topo exibindo o emblema `BoonArtwork` + nome + raridade/nível da habilidade adquirida!
  - **Sinergia na Constelação (`ConstellationModal`):** ao desbloquear nós de **Classe** ou **Relíquia**, dispara o mesmo estilo de pulso luminoso + explosão de partículas no canvas da árvore.
  - **Segurança de layout:** tudo projetado para caber confortavelmente em `800×360` paisagem com zero overflow.

---

## §10. Critérios de Implementação, Decisões do Construtor e Testes

### Vinculante (não alterar sem revisar design)
- Contagem exata de **1.000 nós** conectados a partir do nó `0` (`1 + 819 + 120 + 8 + 52`), 4 setores de 249 nós + núcleo de 4 nós.
- As **8 Classes** (+ *Aprendiz do Dojang*), **16 Armas** (nomes distintos das armas base de classe), **16 Armaduras**, **6 Cabeça**, **6 Costas**, **8 Auras**.
- Relíquias aplicam atributos **apenas quando equipadas**; os 5 contratos exatos das passivas de classe (§5).
- Composição visual em camadas no `FighterComponent` + prévia ao vivo `HeroVisualPreview`.
- Caps de segurança incluindo `startingShieldCap = 60` e `maxTotalShieldCap = 80` (§7.2), economia rebalanceada com `isElite` na Sala 6 (§8.1), respec gratuito, migração lossless v1 → v2 e `ginsengBonusHp` (§8.2).
- `CustomPainter` único com *viewport culling* + LOD + grade espacial `O(1)`, layout PT-BR sem overflow em `800×360`.
- `BoonArtwork` exclusivo e animado para todas as 16 `BoonId` + `goldFallback`, animações de entrada/shimmer/partículas/celebração de seleção (`320ms`) em `BoonModal` e `ScrollUpgradeModal`, mini-ícones no `HudOverlay` e celebração de retorno à arena (§9.4).
- Manutenção das 16 Bênçãos de Trigrama durante as runs e de toda a fluidez/física de movimentação.

### Fica a Critério do Implementador
- Nomes individuais e redação poética dos 819 nós menores e dos 120 nós notáveis (desde que coerentes com o setor e exibindo os valores numéricos exatos).
- Fórmulas geométricas exatas das curvas espirais/ramificações dentro de cada setor (desde que cumpram distância mínima `>= 42`, simetria visual legível e conexidade total).
- Detalhes finos de pixels de cada arma/armadura/acessório/aura desde que tenham silhueta e cor claramente distinguíveis na escala do jogo e na prévia 3.5x–4x.
- Micro-animações de brilho, pulso e transição de câmera entre setores no canvas da árvore.

### Estratégia de Testes Obrigatória
1. **Invariantes do grafo (`test/models/constellation_tree_test.dart`):**
   - `tree.nodes.length == 1000`, IDs únicos `0..999`.
   - Contagem exata por tipo (`1` root, `819` minor, `120` notable, `8` classUnlock, `52` relic) e por setor (`4` core + `4×249`).
   - Todas as arestas são simétricas (não-direcionadas) e os 1.000 nós são alcançáveis via BFS a partir do nó `0`.
   - Nenhuma sobreposição (`dist >= 42` entre todos os pares de nós).
   - Compra adjacente, recusa de compra sem adjacência ou sem saldo, compra de caminho mais curto (BFS), respec gratuito devolvendo 100% do saldo.
2. **Atributos e Caps (`test/models/hero_build_test.dart`):**
   - `HeroBuildStats` soma nós `minor`/`notable` + classe + **apenas relíquias equipadas** + faixa (sem dupla contagem e sem empilhar relíquias não equipadas).
   - Mesmo com todos os 1.000 nós desbloqueados e relíquias equipadas, nenhum atributo viola os caps da §7.2 (incluindo `startingShieldCap = 60` e teto dinâmico de *Muralha de Jade* até `80`).
   - `BeltRank` promove nos marcos `0 / 5 / 20 / 50 / 120 / 250`.
3. **Simulação e Combate (`test/simulation/`):**
   - Testes das 8 classes confirmando efeito real em alcance, arco, cadência, cargas de Dash/Ki, knockback, Escudo inicial, perfuração de Ki (AoE das bênçãos apenas no 1º impacto), cone extra do *Dançarino do Vento*, graça de Esquiva Perfeita da *Sombra das Adagas* (`0.0875s`), bônus de guarda ativa do *Monge do Bastão* e arco elétrico *on-hit* do *Lutador do Trovão*.
   - Verificação de que `HitResult` / `MovementController` / `CombatEngine` respeitam as 16 Bênçãos + `HeroBuildStats` sem duplicar multiplicadores.
   - `RoomDirector` marca inimigos da Sala 6 com `isElite = true` e preserva testes existentes da Sala 3 (`miniBoss`).
4. **Migração v1 → v2 e `RunState` (`test/services/storage_service_test.dart` e `test/game/`):**
   - Save v1 com upgrades comprados no Altar antigo é carregado como v2 com reembolso exato de Insígnias, `unlockedNodeIds == {0}` e recordes/preferências intactos.
   - `ginsengBonusHp` sobrevive à ida ao Dojang, troca de classe e respec; `continueSavedRun()` aplica clamp seguro de HP/revives/escudo sem cura grátis.
5. **UI e Widgets (`test/ui/constellation_modal_test.dart` e `test/ui/boon_artwork_and_modal_test.dart`):**
   - `ConstellationModal` renderiza sem overflow em `800×360`.
   - Fluxo de selecionar nó, comprar nó adjacente, comprar caminho (BFS), abrir gaveta **Aparência & Classes**, equipar classe/arma/armadura/visual, usar filtros, saltar por setor e executar respec.
   - `HeroVisualPreview` e `FighterComponent` renderizam sem exceção para todas as combinações de classes/armas/armaduras/acessórios/auras.
   - `test/ui/boon_artwork_and_modal_test.dart` (e atualização de `test/ui/modals_flow_test.dart` usando `pump(Duration)` em vez de `pumpAndSettle()` devido às animações contínuas): verifica renderização limpa de todas as 16 `BoonId` + `goldFallback` em `800×360` sem overflow, o estado intermediário da explosão celebratória aos `150ms` e o disparo de `onSelect` somente após `320ms` (além de `0ms` quando `MediaQuery.disableAnimations` estiver ativo).
6. **Build completo:** `flutter analyze` (`No issues found!`), `flutter test` (todos passando) e `flutter build apk --release` com assinatura válida.

---

## §11. Decisões Técnicas Assumidas na Revisão

Após a revisão técnica (*builder check*), 6 detalhes de integração foram fechados diretamente no documento acima para eliminar qualquer ambiguidade:

1. **Relíquias ativas apenas quando equipadas** (sem empilhar 16 armaduras passivamente nem dupla contagem); acessórios de cabeça/costas e auras concedem bônus leves temáticos para que você possa escolher seu visual favorito sem perder poder.
2. **Armas base das 8 Classes separadas das 16 Armas Relíquia:** desbloquear uma classe libera o estilo visual da arma base dela (sem bônus extra quando `weaponId == null`), enquanto as 16 Armas Relíquia têm nomes exclusivos e podem ser equipadas em qualquer classe mantendo todas as passivas da classe.
3. **Escudo inicial com teto `60` e compatibilidade com *Muralha de Jade*:** teto total sobe dinamicamente até `80` (`min(80, max(20, startingShield + 20))`), evitando que a bênção fique inútil para *Guardião do Ferro* ou armaduras pesadas.
4. **Economia de Insígnias alinhada ao `RoomDirector` atual:** sem mexer na estrutura de 9 salas (Sala 3 = Mini-Chefe `+20`; Sala 6 = 5 inimigos Elite marcados com `isElite = true` a `+5` cada; Sala 9 = Chefe Final `+45`; comuns `+2`).
5. **Contratos exatos das 5 passivas especiais de classe:** cone frontal extra no Chute 3 (*Dançarino do Vento*), perfuração de *Kihap* disparando AoE de bênçãos só no 1º impacto (*Invocador de Ki*), graça de Esquiva Perfeita em `0.0875s` (*Sombra das Adagas*), bônus de `+25%` apenas contra guarda ativa (*Monge do Bastão*) e arco elétrico *on-hit* de `50%` do dano base (*Lutador do Trovão*).
6. **`RunState.ginsengBonusHp` e reconciliação em `continueSavedRun()`:** o bônus do *Chá de Ginseng* é salvo em campo separado e, ao retomar uma run após visitar o Dojang/respecar/trocar classe, HP, escudo e revives são ajustados por clamp seguro (sem perder Ginseng e sem cura/revive grátis).
