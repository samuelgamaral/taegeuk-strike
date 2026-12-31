# Documento de Design — Taegeuk Strike (Roguelite de Taekwondo para Android)

## 1. Intenção e Propósito

Criar um jogo **roguelite de ação 2.5D de cima (360°)** para **Android** (entregue com código-fonte completo e `.apk` instalável), combinando:
- A **mecânica e dinâmica de combate e progressão de *Hades*** (runs sala por sala, escolhas de portas e bênçãos sinérgicas, combate veloz focado em esquiva, retorno ao hub para evolução permanente).
- O **charme visual pixel-art vibrante e expressivo de *Dan The Man*** (silhuetas marcantes, contornos escuros nítidos, golpes exagerados e cheios de impacto).
- **Temática autêntica de Taekwondo e Coreia do Sul** nos cenários, cores (*Taegeuk* e *Obangsaek*), golpes reais e sistema de faixas.

**Título provisório *(decisão do designer)*:** *Taegeuk Strike* — interface 100% em **Português do Brasil (PT-BR)**, mantendo os nomes autênticos das técnicas e conceitos coreanos (*Ap Chagi*, *Dollyo Chagi*, *Dwi Chagi*, *Momdollyo*, *Twio Yop Chagi*, *Kihap*, *Dojang*, *Geon / Ri / Gam / Gon*).

**Estrela-guia (prioridade nº 1):** oferecer uma **mecânica de movimentação muito completa, fluida e prazerosa no toque do celular**, onde cada passo, giro, *dash*, esquiva perfeita e chute voador responda instantaneamente.

---

## 2. Objetivos, Não-Objetivos e Anti-Objetivos

### Objetivos
- App Android nativo em **Flutter + Flame (Dart)** rodando a **60fps estáveis**, em tela cheia paisagem imersiva.
- Movimentação e *game feel* de alto nível no toque: analógico flutuante dinâmico, multi-touch real sem interferência entre mãos, *dash* multi-carga com *i-frames*, *dash-cancel*, *dash-kick*, *input buffering*, esquiva perfeita com câmera lenta breve, assistência suave de mira, *hitstop*, *wall-slam* e vibração háptica nativa.
- Identidade visual genuinamente sul-coreana em **3 biomas jogáveis** (*Pátio Hanok*, *Floresta de Bambu*, *Templo da Montanha*) + hub jogável (**Dojang**), usando a paleta tradicional *Taegeuk* / *Obangsaek*.
- Loop roguelite completo: **9 salas por run**, escolha entre **2 portas de recompensa**, **16 bênçãos** divididas nos **4 Trigramas da bandeira da Coreia do Sul**, **4 arquétipos de inimigos + 1 Mini-Chefe + 1 Chefe Final em 2 fases**, mercador de chá no meio da run e progressão permanente de **Faixas no Dojang** (Branca até Preta).
- Áudio retrô autoral empacotado no app (SFX de impacto/esquiva + trilha chiptune em escala pentatônica coreana) e persistência offline (incluindo retomada de run entre salas).

### Não-Objetivos (fora do escopo da v1)
- Multiplayer online, rankings na nuvem, login/contas, anúncios ou compras no app (100% single-player offline).
- Modo retrato (vertical).
- Sistema extenso de diálogos narrativos ou múltiplos personagens jogáveis (um único lutador na v1, cujo *dobok* exibe dinamicamente a cor da faixa atual).
- Publicação automatizada na Google Play Console / assinatura de produção Play Store (entrega código pronto + `.apk` instalável).

### Anti-Objetivos (o que tornaria o jogo um fracasso)
- Controles travados ou imprecisos (analógico fixo que erra o polegar, toques perdidos durante recuperação de golpes, multi-touch quebrando o movimento ao apertar botões, falta de *dash-cancel*).
- Pixel-art borrada por anti-aliasing ou estética genérica de ninja/fantasia sem identidade sul-coreana clara.
- Combate "esponja" sem *feedback* (inimigos sem aviso visual antes de atacar, golpes sem *hitstop*, empurrão ou som de impacto).
- Salas travadas (*soft-lock*) por inimigos presos fora da arena ou portas que não destravam.

---

## 3. Restrições Técnicas

- **Plataforma:** Android (`minSdk 24` / Android 7.0+, `targetSdk 35`), compilado no ambiente com Flutter `3.50.0`, Dart `3.14.0`, Android SDK `34–36`, Gradle e OpenJDK 21.
- **Orientação:** travada em paisagem (`landscapeLeft` / `landscapeRight`), modo imersivo ocultando barras do sistema, com HUD respeitando áreas seguras (*notch* / bordas arredondadas via `MediaQuery.padding`).
- **Desempenho e simulação:** alvo de 60fps constantes; passo de simulação com `dt` limitado (`dt <= 0.05s`) para evitar atravessamento de paredes em quedas pontuais de quadro; renderização pixel-art com `FilterQuality.none`.
- **100% offline e autocontido:** nenhuma chamada de rede em tempo de execução; sprites, áudio e salvamento totalmente locais.
- **Entregável:** projeto Flutter completo em `/home/antigravity/taekwondo_roguelite`, validado com testes automatizados (`flutter test`) e compilação de `.apk` (`flutter build apk`).

---

## 4. Abordagens Avaliadas

| Abordagem | Pontos Fortes | Trocas / Limitações | Decisão |
| --- | --- | --- | --- |
| **1. Flutter + Flame (Dart)** | Renderização nativa em GPU (Skia/Impeller) a 60/120fps, multi-touch nativo preciso, háptica nativa Android, `FilterQuality.none`, compilação direta para `.apk` e testes automatizados (`flutter test`). | Código em Dart; sem prévia HTML embutida direto no chat. | **Escolhida pelo usuário** — melhor resposta de movimento e toque no Android. |
| **2. TypeScript + HTML5 Canvas em WebView Android** | Prévia jogável instantânea em HTML + stack web popular. | Overhead de WebView, risco de micro-engasgos de GC em aparelhos mais antigos e háptica menos integrada. | Descartada para priorizar fluidez nativa de movimento. |
| **3. Android Nativo em Kotlin (`SurfaceView` + `Canvas`)** | APK mínimo e projeto 100% Android Studio. | Exige construir toda a engine 2D (câmera, partículas, ciclos de animação, cenas) do zero, sobrando menos esforço para polimento de combate e conteúdo. | Descartada em favor da produtividade e estrutura do Flame. |

---

## 5. Especificação dos Sistemas do Jogo

### 5.1 Fluxo Geral (Loop Roguelite)

```mermaid
flowchart LR
    Title["Tela Inicial / Continuar Run"] --> Dojang["Dojang (Hub Jogavel)"]
    Dojang -->|"Portal Taegeuk"| Act1["Ato 1: Patio Hanok (Salas 1-3 + Mini-Chefe)"]
    Act1 --> Act2["Ato 2: Floresta de Bambu (Salas 4-6 + Mercador)"]
    Act2 --> Act3["Ato 3: Templo da Montanha (Salas 7-9 + Grao-Mestre)"]
    Act3 -->|"Vitoria ou Derrota"| Summary["Resumo da Run + Insignias"]
    Act1 -.->|"Derrota"| Summary
    Act2 -.->|"Derrota"| Summary
    Summary -->|"Evoluir Faixas"| Dojang
```

### 5.2 Câmera, Resolução, Escala e Direção de Arte

- **Câmera 2.5D de cima 360° *(decisão do usuário)*:** ângulo elevado 3/4 estilo *Hades* com ordenação por profundidade no eixo Y (*Y-sorting*), permitindo que o lutador e inimigos passem naturalmente na frente e atrás de pilares, lanternas e bambus. Seguimento suave com leve *look-ahead* na direção do movimento, travado dentro dos limites da arena e com *screen shake* direcional nos impactos.
- **Escala para telas Android ultrawide e não-inteiras *(decisão do designer)*:**
  - Altura lógica fixa da câmera em **`270px`**, com **expansão horizontal *full-bleed*** conforme a proporção real da tela (ex.: `480x270` em 16:9, `~600x270` em 20:9, `~630x270` em 21:9) — sem tarjas pretas laterais.
  - Escala fracionária com filtragem *nearest-neighbor* (`FilterQuality.none`) preenchendo 100% da altura da tela com pixels nítidos.
  - Todas as arenas (incluindo o *Dojang*) possuem piso jogável + moldura arquitetônica coreana (muros, telhados *hanok*, mata de bambu ou névoa de montanha) cobrindo no mínimo **`680x420` pixels lógicos**, garantindo que nenhuma proporção até `21:9` revele fundo vazio.
  - HUD e controles touch são renderizados em espaço de tela, ancorados nas áreas seguras do aparelho.
- **Paleta Coreana (*Taegeuk* & *Obangsaek*) e Biomas:**
  - **Lutador & UI:** Branco *Dobok* `#F7F5EE`, Vermelho *Taegeuk* `#CD2E3A`, Azul *Taegeuk* `#0047A0`, Preto Tinta `#141824`, Dourado Imperial `#F2B705`, Verde-Jade *Dancheong* `#1E8A6E`.
  - **Dojang (Hub):** piso de madeira polida quente com medalhão *Taegeuk* gigante no centro, estandartes de caligrafia coreana, suporte de faixas, **Boneco de Treino** interativo, **Altar de Faixas** e **Portal Taegeuk** luminoso.
  - **Ato 1 — Pátio *Hanok*:** lajotas de pedra terracota, pilares vermelhos de madeira, beirais *dancheong* em verde-jade, lanternas coreanas *cheongsachorong* (seda vermelha e azul) e pétalas de cerejeira flutuando.
  - **Ato 2 — Floresta de Bambu:** pátio de pedra com musgo, paredes densas de bambu verde-esmeralda balançando, névoa suave ao crepúsculo e totens de pedra *jangseung*.
  - **Ato 3 — Templo da Montanha:** pátio de ardósia escura no topo de picos coreanos nevoados, braseiros carmesim e dourados, flâmulas vermelhas/azuis e um mosaico *Taegeuk* iluminado na arena do Chefe Final.

### 5.3 Sistema Completo de Movimentação e *Game Feel* (Prioridade nº 1)

- **Analógico Virtual Flutuante (metade esquerda ~48% da tela):**
  - Ancora instantaneamente onde o polegar esquerdo encosta (respeitando margens de tela); se o dedo arrastar além do raio máximo (`52dp`), o centro acompanha suavemente (*drag-recentering*) para inversões de 180° instantâneas.
  - Rastreamento independente por `pointerId` — toques simultâneos nos botões da direita nunca interrompem ou resetam o movimento.
  - Resposta analógica real: zona morta de `12%`, transição suave de caminhada a corrida até `165 px/s`, aceleração rápida (`~45ms`) e desaceleração firme (`~55ms`, sem sensação de "gelo").
  - Suporte secundário a teclado (`WASD`/Setas + `Espaço`/`J`/`K`/`L`/`U`) para testes ágeis em desktop/web.
- **Dash Multi-Carga (*Step / Naaga*):**
  - Começa com `1` carga; chega a `2` com *Passo Duplo* no Dojang e até o teto de **`3` cargas** com a bênção *Vento Celeste* (Geon). Recarga de `0,55s` por carga, visível em marcadores discretos junto ao lutador e no HUD.
  - Percorre `~76 px` em `0,15s` com curva *ease-out*, **invulnerabilidade total (*i-frames*)** durante todo o dash + `0,04s` de margem final; atravessa inimigos, projéteis e armadilhas de chão, e desliza suavemente ao longo de paredes/pilares sem travar em quinas.
  - Rastro visual com 4 sombras translúcidas nas cores *Taegeuk* (ou dourada na Faixa Preta) + explosão de poeira no chão.
  - **Dash-Cancel:** apertar Dash durante a recuperação (ou quadros finais ativos) de qualquer golpe cancela imediatamente para o Dash — garantindo a fluidez característica de *Hades*.
  - **Dash-Kick (*Twio Yop Chagi* — Chute Lateral Voador):** apertar Chute na segunda metade do Dash ou até `0,12s` após terminar dispara um chute voador com impulso à frente (`+25%` de dano, alcance frontal ampliado e rastro luminoso).
  - **Esquiva Perfeita (*Pihagi*):** cruzar um ataque ou projétil inimigo durante os *i-frames* do Dash aciona `0,08s` de câmera lenta (`0.25x`), anel de faísca dourado/azul, som cristalino, pulso háptico, `+20%` na barra de Fúria e fortalece o próximo chute em `1,2s` com **`+50%` de dano** (*"CONTRA-ATAQUE!"*).
- **Input Buffering (`0,14s`):**
  - Toques em Chute, Especial, Ki ou Dash até `140ms` antes de a ação atual liberar cancelamento ficam na fila e disparam no primeiro quadro válido — eliminando a sensação de "botão que não pegou".
- **Passo de Combate e Assistência Suave de Mira:**
  - Cada golpe do combo avança o lutador `10–18 px` na direção do chute, mantendo pressão no inimigo sem perder controle.
  - *Soft Aim Assist:* ajusta suavemente o ângulo do golpe em direção ao inimigo mais próximo dentro de `110 px` e `±35°` da direção do analógico/frente (mover o analógico deliberadamente para o lado oposto sempre prevalece).
- **Feedback de Impacto (*Juice*):**
  - *Hitstop* (`30ms` golpe leve, `55ms` finalizador/especial, `75ms` golpe fatal/chefe).
  - Empurrão direcional + **Wall-Slam** (`+15` de dano bônus + faísca e tremor extra quando um inimigo é arremessado contra parede ou pilar).
  - Nuvens de poeira em curvas fechadas (>120°), *squash-and-stretch*, números flutuantes coloridos por elemento/crítico (`1.5x` com destaque dourado), *flash* branco de impacto nos inimigos e vibração háptica nativa (`HapticFeedback`, desativável nas opções).

### 5.4 Kit de Combate de Taekwondo (Botões Ergonômicos à Direita)

Dispostos em arco natural para o polegar direito (botão principal de Chute maior no centro de repouso, Dash abaixo à esquerda, Especial acima à esquerda, Ki acima à direita; botão de Fúria acende acima quando cheio):

1. **Combo de Chutes (Primário — 3 golpes, segurar ou tocar em sequência):**
   - **1º golpe — *Ap Chagi*:** chute frontal rápido (`0,07s` de saída, passo curto).
   - **2º golpe — *Dollyo Chagi*:** chute circular amplo em arco de `130°`, dano médio.
   - **3º golpe — *Dwi Chagi*:** chute giratório para trás de alto impacto + empurrão forte para *Wall-Slam*.
2. **Especial — *Momdollyo Chagi* (Chute Tornado 360°):**
   - Recarga de `2,2s` (indicador radial no botão). Giro aéreo de 360° ao redor do lutador que quebra guardas/escudos e afasta cercos de inimigos.
3. **Onda de Ki — *Kihap* (Projétil estilo *Cast*):**
   - `2` cargas base (até `3` com *Fluxo de Ki I* no Dojang; recarga de `2,8s`). Dispara onda luminosa *Taegeuk* que causa dano e aplica **Marca de Ki** (`+25%` de dano de chutes corpo a corpo por `4s`).
4. **Dash — *Step / Naaga*:** detalhado na seção 5.3.
5. **Fúria Taegeuk (Ultimate / *Call* — *decisão do designer*):**
   - Carrega ao acertar golpes e Esquivas Perfeitas. Aos `100%`, ativa um turbilhão invulnerável breve de golpes de energia vermelha/azul + onda de choque com o efeito do seu Trigrama dominante.

### 5.5 Estrutura da Run, Portas e as 16 Bênçãos dos 4 Trigramas

#### Estrutura da Run (9 salas em 3 atos · ~8–12 min)
- **Ato 1 — Pátio *Hanok*:** Sala 1 (Combate inicial + Bênção de Trigrama garantida) → Sala 2 (Combate) → Sala 3 (**Mini-Chefe: Guarda Real de Lança**).
- **Ato 2 — Floresta de Bambu:** Sala 4 (Combate) → Sala 5 (Escolha entre **Botequim de Chá / Mercador** ou Combate de alto valor) → Sala 6 (Combate Elite com armadilhas de chão).
- **Ato 3 — Templo da Montanha:** Sala 7 (Combate) → Sala 8 (**Santuário & Mercador Final** — cura + gastar *Won*) → Sala 9 (**Chefe Final: Grão-Mestre Baekho**, 2 fases).

#### Portas de Recompensa
Ao limpar uma sala, **2 portões coreanos** se abrem mostrando o símbolo da recompensa da próxima sala:
- **Portão de Trigrama** (ícone específico de **☰ Geon**, **☲ Ri**, **☵ Gam** ou **☷ Gon** — sorteia **apenas** do pool daquele Trigrama, igual aos deuses de *Hades*).
- **Chá de Ginseng:** `+25` de Vida Máxima e cura imediata.
- **Moedas *Won*:** usadas nos Mercadores da run.
- **Insígnias de Faixa:** moeda permanente do *Dojang*.
- **Pergaminho de Técnica:** sobe `+1` nível de uma Bênção já equipada (escolha entre 3 possuídas).

#### Taxonomia de Slots e Regras das 16 Bênçãos *(decisão do designer)*
- **4 Slots Principais Exclusivos** (**`[Chute]`**, **`[Dash]`**, **`[Especial]`**, **`[Ki]`**) + **`[Passivo]`** (acumuláveis sem limite).
- **Troca de Slot:** se o jogador escolher uma bênção para um slot já ocupado, o cartão exibe claramente *"Substituir [Nome Atual]"*; ao trocar, a nova bênção **herda o nível de Pergaminho** e recebe **`+1` grau de raridade** (Comum → Raro → Épico).
- **Algoritmo de 3 Cartas (sem *soft-lock* e sem cartas mortas):**
  1. Reúne as bênçãos não possuídas e elegíveis do Trigrama sorteado (*Espírito Ardente* exige já possuir alguma fonte de Queimadura de Ri: *Chama do Dragão*, *Rastro Incandescente* ou *Tornado Solar*).
  2. Se restarem menos de 3 cartas elegíveis, preenche os espaços restantes com cartas **Aprimorar (+1 Nível)** das bênçãos daquele Trigrama que o jogador já possui.
  3. Se todas já estiverem no limite, oferece fallback **Bênção de Ouro (`+60 Won`)**.

| Trigrama | `[Chute]` | `[Dash]` | `[Especial]` ou `[Ki]` | `[Passivo]` |
| --- | --- | --- | --- | --- |
| **☰ Geon** *(Céu / Trovão)* | **Chute Relâmpago:** chutes disparam raios em cadeia em inimigos próximos | **Passo do Trovão:** Dash deixa um raio no ponto de partida | **Kihap Tempestuoso `[Ki]`:** onda de Ki ricocheteia em +2 alvos | **Vento Celeste:** `+1` carga de Dash (até máx. 3) e `+15%` vel. de movimento |
| **☲ Ri** *(Fogo / Sol)* | **Chama do Dragão:** chutes aplicam Queimadura (dano ao longo do tempo) | **Rastro Incandescente:** Dash deixa brasas no chão que queimam perseguidores | **Tornado Solar `[Especial]`:** explosão de fogo em área que aplica Queimadura | **Espírito Ardente** *(req. Queimadura)*: inimigos queimando explodem ao morrer |
| **☵ Gam** *(Água / Gelo)* | **Maré Gélida:** chutes aplicam Frio (`-30%` velocidade/ataque) | **Fluxo Sereno:** rastro gélido + Esquiva Perfeita cura `8 HP` e congela atacante | **Onda de Lótus `[Ki]`:** Ki explode em anel congelante em área | **Fonte da Montanha:** cura `12 HP` ao limpar cada sala e `+15%` Vida Máxima |
| **☷ Gon** *(Terra / Montanha)* | **Força da Rocha:** `+35%` empurrão e `+30` de dano extra em *Wall-Slam* | **Muralha de Jade:** Dash concede escudo de `15 HP` (máx. `20`, recarregado por sala) | **Terremoto Naeryo `[Especial]`:** atordoa inimigos por `1,0s` e amplia o raio | **Postura Inabalável:** `+30%` de dano em alvos marcados/atordoados/frios e `-15%` dano sofrido |

### 5.6 Inimigos e Chefes (Sempre com Avisos Visuais Claros)

Todo ataque inimigo exibe telegrafia clara (exclamação / brilho vermelho / linha de mira no chão) para recompensar movimentação hábil e permitir salas sem levar dano:
1. **Recruta Sombrio (Corpo a corpo):** persegue o jogador, pausa `0,4s` com brilho vermelho e avança com golpe.
2. **Arqueiro Espiritual (Distância):** mantém distância, projeta linha carmesim de mira (`0,65s`) e dispara flecha espiritual veloz.
3. **Monge de Escudo (Pesado):** guarda frontal reduz chutes leves em `50%`; vulnerável pelas costas (usando Dash) ou com quebra de guarda via *Momdollyo* Especial.
4. **Assassino do Bambu (Veloz):** movimentação lateral ágil com *blink-dash* anunciado por cintilação — alvo ideal para Esquiva Perfeita.
5. **Mini-Chefe — Guarda Real de Lança (Sala 3):** investida longa telegrafada, varredura de 180° e convocação de reforços aos 50% de vida.
6. **Chefe Final — Grão-Mestre Baekho / Tigre Branco (Sala 9):**
   - *Fase 1:* sequências de dashes marciais, ondas crescentes de chute à distância e *Naeryo Chagi* com ondas de choque telegrafadas no piso.
   - *Fase 2 (50% HP):* desperta Aura Espiritual — combos acelerados, ondas em cruz dos 4 Trigramas, 2 clones sombrios e mudança dramática de iluminação na arena.

### 5.7 Dojang (Hub Jogável) e Progressão Permanente de Faixas *(decisão do designer para evitar sobreposição)*

- **Hub Jogável:** ao iniciar ou retornar de uma run, o jogador controla o lutador livremente no *Dojang* — pode testar movimentação, combos, *dash-kicks* e *wall-slams* no **Boneco de Treino** (com contador de combo/dano ao vivo), abrir o **Altar de Faixas**, consultar o **Quadro de Recordes** (melhor sala, vitórias, total de runs, melhor tempo) e atravessar o **Portal Taegeuk** para iniciar nova run.
- **5 Trilhas Independentes no Altar de Faixas (compradas com *Insígnias* — total de 11 níveis):**
  1. **Passo Duplo** (1 nível): `+1` carga de Dash (barato para liberar já após 1–2 runs).
  2. **Vitalidade** (3 níveis): `+15` / `+30` / `+45` de Vida Máxima.
  3. **Potência do Chute** (3 níveis): `+10%` / `+20%` / `+30%` de Dano Base.
  4. **Fluxo de Ki** (2 níveis): Nível 1 `+1` carga de Ki (máx. 3); Nível 2 `-20%` tempo de recarga de Ki.
  5. **Espírito Indomável** (2 níveis): `1` / `2` revives por run voltando com `40%` de vida (estilo *Death Defiance*).
- **Faixas de Maestria (automáticas pelo total de níveis comprados no Altar — bônus próprios, sem sobreposição):**
  - **Branca** (0 níveis): inicial.
  - **Amarela** (1 nível): `+5%` velocidade de movimento.
  - **Verde** (3 níveis): `+10%` de *Insígnias de Faixa* ganhas.
  - **Azul** (5 níveis): `+10%` de velocidade de carga da Fúria Taegeuk.
  - **Vermelha** (8 níveis): `+10%` chance de Golpe Crítico (`1.5x` de dano).
  - **Preta** (11 níveis): `+20%` chance de Golpe Crítico (`1.5x`) + Aura Dourada no Dash.
  - *A cor da faixa na cintura do lutador (sprite e HUD) atualiza automaticamente em tempo real!*
- **Limites exatos de recursos em combate:** Máx. Dash = `3` (`1` base + `1` Passo Duplo + `1` Vento Celeste); Máx. Ki = `3` (`2` base + `1` Fluxo de Ki I); Máx. Revives = `2` (*Espírito Indomável*); Multiplicador Crítico = `1.5x`.

### 5.8 Persistência, Retomada de Run e Áudio *(decisões do designer)*

- **Auto-save em fronteira de sala (estilo *Hades*):** o estado da run (`RunState`: ato/sala, HP/escudo/revives/Fúria, *Won*, *Insígnias* pendentes, bênçãos com raridade/nível/slot, estado de portas/loja) é salvo automaticamente em JSON local (`shared_preferences`) ao entrar em cada sala, escolher bênção, comprar no mercador e nos eventos `AppLifecycleState.paused`/`inactive` do Android. Ao reabrir o app com run ativa, oferece **"Continuar Run (Sala X/9)"** (recomeça a sala atual limpa) ou **"Voltar ao Dojang"**.
- **HUD e Pausa:** barra de Vida + Escudo + insígnia da Faixa + barra de Fúria no topo esquerdo; contador de sala (`Sala 3/9 · Pátio Hanok`), *Won*, *Insígnias* e botão de Pausa no topo direito. Menu de Pausa exibe a build atual de Bênçãos, Continuar, Reiniciar Run, Voltar ao Dojang e chaves de SFX / Música / Vibração.
- **Áudio retrô embutido:** banco de arquivos WAV leves sintetizados em tempo de build (golpes crocantes estilo *Dan The Man*, *whoosh* de chutes/dash, *thud* de *wall-slam*, sino cristalino de Esquiva Perfeita, gongo/pentatônica coreana em vitórias de sala e trilha chiptune leve em loop), 100% offline.

---

## 6. O Que Fica a Cargo da Implementação (Builder)

- Organização interna de pastas Dart/Flame, arquitetura de componentes e máquina de estados do jogador/inimigos.
- Pipeline de geração/empacotamento dos sprites pixel-art (atlas PNG pré-gerados em tempo de build ou buffers pixelados) desde que respeitem rigorosamente o estilo vibrante com contornos nítidos de *Dan The Man*, paleta coreana, animações fluidas e `FilterQuality.none`.
- Escolha da biblioteca de áudio no ecossistema Flutter/Flame (`flame_audio` / `audioplayers`) e script gerador dos arquivos WAV retrô.
- Balanceamento fino numérico de HP dos inimigos, número de inimigos por onda/sala, raios de colisão e escalonamento exato por raridade/nível das bênçãos dentro da sensação descrita.
- Estrutura da suíte de testes (`flutter test`) e configuração Gradle para compilar o `.apk` instalável.
