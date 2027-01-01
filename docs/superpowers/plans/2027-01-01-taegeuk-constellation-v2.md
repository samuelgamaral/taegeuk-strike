# Taegeuk Strike v2.0 — Constelação Taegeuk Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Evoluir o **Taegeuk Strike** para a v2.0 adicionando a **Constelação Taegeuk** (árvore navegável de 1.000 nós em 4 setores com 8 classes desbloqueáveis e 52 relíquias de equipamento/aparência renderizadas em camadas no herói) e a vitrine ilustrada/animada das 16 Bênçãos de Trigrama nas runs (`BoonArtwork`, `BoonModal`, `ScrollUpgradeModal`, `HudOverlay` e celebração na arena), preservando física de movimento, controles multi-toque corrigidos e migração sem perdas v1 → v2.

**Architecture:** Modelos puros em Dart (`constellation_catalog.dart`, `constellation_tree.dart`, `hero_build.dart`) geram deterministicamente o grafo radial de 1.000 nós (`0..999`), validam regras de compra/BFS/respec e resolvem `HeroBuildStats` com caps rígidos (somando apenas nós `minor`/`notable` + classe ativa + relíquias **equipadas** + faixa). `MovementController` e `CombatEngine` passam a consumir `HeroBuildStats` (com os 5 contratos exatos das passivas de classe). Na camada visual, `HeroVisualComposer` desenha 9 camadas alinhadas à grade `1px` sobre `hero_sheet.png` e `hero_belt_overlay.png` (compartilhado com `HeroVisualPreview`), `BoonArtwork` renderiza medalhões vetoriais animados exclusivos para cada `BoonId` + Won, e `ConstellationModal` usa um único `CustomPainter` com *viewport culling*, 3 níveis de LOD e grade espacial `120×120` para 60 FPS em `800×360`.

**Tech Stack:** Flutter `3.50.0` (`material_ui`), Dart `3.14.0`, Flame `1.38.2`, `shared_preferences`, Android `minSdk 24` / `targetSdk 35` (`sensorLandscape`, 100% offline).

**Spec:** `docs/superpowers/specs/2027-01-01-taegeuk-constellation-v2-design.md`

---

## Global Constraints

- **Exatamente 1.000 nós conectados** (`id: 0..999`): núcleo de `4` nós (`0` raiz + `3` menores) + `4` setores (`geon`, `ri`, `gam`, `gon`) de `249` nós cada = `1.000`; por tipo: `1 root + 819 minor + 120 notable + 8 classUnlock + 52 relic = 1.000`; distância mínima entre quaisquer dois nós `>= 42` unidades lógicas em espaço `3600×3600`.
- **8 Classes desbloqueáveis** (+ `aprendiz` inicial) com contratos exatos (§5); **16 Armas Relíquia** com nomes exclusivos (zero colisão com os 8 estilos base das classes), **16 Armaduras**, **6 Cabeça**, **6 Costas**, **8 Auras** (total `52` relíquias = `13` por setor).
- **Relíquias aplicam atributos apenas quando equipadas** no `HeroLoadout`; apenas nós `minor` e `notable` acumulam globalmente ao desbloquear.
- **Caps rígidos de segurança (§7.2):** `moveSpeed <= 1.60x`, `attackCadence <= 1.45x` (mín. `~0.69x` duração base), `dashCharges <= 4` (com *Vento Celeste*), `kiCharges <= 5`, `revives <= 3`, `damageReduction <= 0.60`, `critChance <= 0.75`, `cooldownReduction <= 0.45`, `meleeRangeMultiplier <= 1.60x`, `startingShieldCap = 60`, `maxTotalShieldCap = 80`.
- **Faixas automáticas (`BeltRank`):** `0 / 5 / 20 / 50 / 120 / 250` nós desbloqueados (excluindo a raiz `0`).
- **Composição visual em 9 camadas (`HeroVisualComposer`)** em grade inteira `1px` (`isAntiAlias = false`, `FilterQuality.none`), preservando `hero_sheet.png` e `hero_belt_overlay.png` (`32×32`, âncora `[16, 29]`, **16** chaves de pose).
- **Vitrine de habilidades (§9.4):** `BoonArtwork` animado exclusivo para todas as 16 `BoonId` + `goldFallback` (`56×56` e `20×20` compacto no `HudOverlay`); `BoonModal` e `ScrollUpgradeModal` com abertura `420ms`, shimmer/partículas contínuas, explosão de seleção `320ms` (`0ms` se `MediaQuery.disableAnimations`), banner celebratório `1.6s` no retorno à arena.
- **UI & Desempenho:** `ConstellationModal` com `CustomPainter` único, *viewport culling*, 3 LOD (`<0.42`, `<0.90`, `>=0.90`), grade espacial `120×120` (`O(1)`), raio de toque `>= 24dp`, zero overflow em `800×360` paisagem, todo texto em **PT-BR**.
- **Convenções do repositório:** `Vector2` sempre de `package:flame/extensions.dart`; migração lossless `v1 → v2` em `taegeuk_meta_v1`; `flutter analyze` sem issues (`No issues found!`).

## Review Focus

1. **Dupla contagem de relíquias, empilhamento não equipado ou violação de caps com 1.000 nós desbloqueados** — testado em Task 2 (`test/models/hero_build_test.dart`).
2. **Equipamento/classe órfãos ou inválidos após `respecTree()` ou JSON corrompido** — `HeroLoadout.sanitized()` e `MetaProgress.fromJson` testados em Task 2 (`test/models/hero_build_test.dart`, `test/services/storage_service_test.dart`) e no fluxo de respec de Task 6 (`test/ui/constellation_modal_test.dart`).
3. **`continueSavedRun()` após visita ao Dojang, respec ou troca de classe com `ginsengBonusHp`** — deve preservar o Ginseng sem conceder cura ou revives extras grátis; testado em Task 7 (`test/game/taegeuk_game_test.dart`).
4. **Duplo-toque ou desmontagem no meio da explosão de `320ms` em `BoonModal`/`ScrollUpgradeModal` e animações contínuas em testes** — usar `pump(Duration)` em vez de `pumpAndSettle()`; testado em Task 5 (`test/ui/boon_artwork_and_modal_test.dart`).
5. **Hit-test da grade espacial em zoom extremo (`0.22x` e `1.85x`) e overflow em `800×360` com inspetor e gaveta `Aparência & Classes` abertos** — testado em Task 6 (`test/ui/constellation_modal_test.dart`).

---

## File Structure Map

| Arquivo | Ação | Responsabilidade |
|---|---|---|
| `lib/models/constellation_catalog.dart` | Criar | Enums (`ConstellationSector`, `ConstellationNodeKind`, `HeroClassId`, `GearSlot`), `StatModifiers`, catálogo das 8 classes + `aprendiz` e das 52 relíquias (16 armas, 16 armaduras, 6 cabeça, 6 costas, 8 auras). |
| `lib/models/constellation_tree.dart` | Criar | Geração determinística dos 1.000 nós (`3600×3600`), 8 pontes inter-setor, `findShortestPath` (BFS ponderado), grade espacial `120×120` para `findNearestNode` `O(1)`. |
| `lib/models/hero_build.dart` | Criar | `HeroLoadout` (serialização + sanitização), `HeroBuildStats` (caps §7.2) e `ConstellationStatsResolver.resolve`. |
| `lib/core/constants.dart` | Modificar | Constantes de caps v2 (`maxMoveSpeedMultiplier`, `maxDashChargesCap = 4`, `maxKiChargesCap = 5`, `maxRevivesCap = 3`, `startingShieldCap = 60`, `maxTotalShieldCap = 80`, etc.). |
| `lib/models/belt_and_meta.dart` | Modificar | Marcos v2 de `BeltRank` (`0/5/20/50/120/250`), `MetaProgress` v2 (`schemaVersion: 2`, `unlockedNodeIds`, `loadout`, `unlockNode`, `unlockPath`, `respecTree`, `equipClass`, `equipRelic`) + migração lossless `v1 → v2` usando `AltarUpgradeId`. |
| `lib/models/run_state.dart` | Modificar | Campo opcional `int ginsengBonusHp = 0` (round-trip JSON + fallback `0` para saves v1). |
| `lib/services/storage_service.dart` | Modificar | Manter `taegeuk_meta_v1` e cobrir migração/persistência v2 em testes. |
| `lib/simulation/movement_controller.dart` | Modificar | Consumir `HeroBuildStats` (cadência, alcance, arco, knockback, distância/cargas de Dash, cargas/CD de Ki, CD de Especial, graça de esquiva `sombraAdagas`, quebra-guarda no Chute 3 de `guardiaoFerro`, `secondaryWindSwing` de `dancarinoVento`). |
| `lib/simulation/combat_engine.dart` | Modificar | Consumir `HeroBuildStats`, `computeMaxHp(..., ginsengBonusHp: 0)`, teto dinâmico de *Muralha de Jade* até `80`, passivas `mongeBastao`, `lutadorTrovao` e `triggerBoonAoE` em `resolveKiHit`. |
| `lib/simulation/enemy_ai.dart` | Modificar | Adicionar `bool isElite = false` em `EnemyInstance`. |
| `lib/simulation/room_director.dart` | Modificar | Marcar inimigos da Sala 6 (`RoomType.elite`) com `isElite = true`; escalar portas de Insígnias (`+20/+30/+40`) e loja (`+25/+40`). |
| `lib/game/components/hero_visual_composer.dart` | Criar | Compositor procedural em 9 camadas pixel-art (`1px`, 16 poses) + `SlashArcStyle` por arma. |
| `lib/game/components/fighter_component.dart` | Modificar | Integrar `HeroVisualComposer` usando `getLoadout` e `getBuildStats`. |
| `lib/ui/hero_visual_preview.dart` | Criar | Widget reutilizável que renderiza `HeroVisualComposer` em escala `3.5x–4x` com pose `Parado` / `Chute`. |
| `lib/ui/boon_artwork.dart` | Criar | `BoonArtwork` vetorial multi-camadas animado para todas as 16 `BoonId` + `goldFallback` (normal `56×56` e `compact: true` `20×20`). |
| `lib/ui/boon_modal.dart` | Modificar | `BoonModal` e `ScrollUpgradeModal` animados (entrada `420ms` 3D + god rays, partículas/shimmer 60 FPS, explosão de seleção `320ms` + carimbo). |
| `lib/ui/hud_overlay.dart` | Modificar | Mini-strip de bênçãos ativas com `BoonArtwork(compact: true)` e banner celebratório `BoonCelebrationBanner`. |
| `lib/ui/constellation_modal.dart` | Criar | Canvas `CustomPainter` 60 FPS (`3600×3600`, culling, 3 LOD, hit-test `O(1)`), barra superior, salto de setor, filtros, inspetor lateral com `HeroVisualPreview`, gaveta `Aparência & Classes` e confirmação de respec. |
| `lib/game/components/vfx_components.dart` | Modificar | Campo `int remainingPierces` em `KiProjectile` e suporte a cor/estilo em `SlashArcVfx`. |
| `lib/game/taegeuk_game.dart` | Modificar | Ações da Constelação, prompt `"Abrir Árvore"`, escudo inicial, `remainingPierces`/1º-hit AoE, cone do `dancarinoVento`, arco elétrico do `lutadorTrovao`, economia v2 (`+2/+5/+20/+45`, `+6/sala`, `+100` vitória), `ginsengBonusHp` explícito + reconciliação em `continueSavedRun()`, `BoonCelebrationData` (`1.6s`) e onda elemental na arena. |
| `lib/ui/dojang_modals.dart` | Modificar | Atualizar `RecordsModal` para exibir `X/1000 nós na Constelação` (mantendo `AltarModal` legado intacto apenas se necessário ou substituído na fiação de `main.dart`). |
| `lib/main.dart` | Modificar | Substituir `AltarModal` por `ConstellationModal` no case `GameOverlayState.altar`. |
| `pubspec.yaml` / `README.md` | Modificar | Versão `2.0.0+3` e resumo PT-BR da v2.0. |

---

### Task 1: Constelação de 1.000 Nós, Catálogo de 8 Classes e 52 Relíquias

**Files:**
- Create: `lib/models/constellation_catalog.dart`
- Create: `lib/models/constellation_tree.dart`
- Test: `test/models/constellation_tree_test.dart`

**Interfaces:**
- Consumes: `dart:math`, `dart:ui` (`Color`, `Offset`), `package:taegeuk_strike/core/constants.dart`
- Produces:
  - `enum ConstellationSector { core, geon, ri, gam, gon }` (com `displayName`, `symbol`, `primaryColor`, `accentColor`, `centerOffset`)
  - `enum ConstellationNodeKind { root, minor, notable, classUnlock, relic }`
  - `enum HeroClassId { aprendiz, mestreTaegeuk, lutadorTrovao, laminaHwarang, dancarinoVento, invocadorKi, sombraAdagas, mongeBastao, guardiaoFerro }`
  - `enum GearSlot { weapon, armor, headgear, back, aura }`
  - `enum WeaponGeometry { bare, greaves, sword, fans, orbs, daggers, staff, gauntlets, halberd }`
  - `class StatModifiers` (const com campos numéricos aditivos/multiplicativos: `bonusMaxHp`, `damagePercent`, `moveSpeedPercent`, `attackSpeedPercent`, `meleeRangePercent`, `meleeArcDegrees`, `knockbackPercent`, `critChance`, `damageReduction`, `dashCharges`, `dashDistancePercent`, `kiCharges`, `kiDamagePercent`, `cooldownReduction`, `startingShield`, `revives`, `furyGainPercent`, `counterDamagePercent`, `specialRadiusPercent`, `specialCooldownReduction`, `kiCooldownReduction`, `insigniaBonus`) + operador `+`
  - `class HeroClassDefinition` (`id`, `name`, `sector`, `description`, `modifiers`, `baseWeaponName`, `baseWeaponGeometry`, `baseArmorColor`, `accentColor`)
  - `class GearRelicDefinition` (`id`, `name`, `slot`, `sector`, `ring`, `cost`, `description`, `modifiers`, `primaryColor`, `secondaryColor`, `weaponGeometry?`)
  - `class ConstellationCatalog` (`classes`, `classById(HeroClassId)`, `relics`, `relicById(String)`, `relicsForSector(ConstellationSector)`)
  - `class ConstellationNode` (`id`, `sector`, `ring`, `kind`, `title`, `description`, `position` `Offset`, `neighborIds` `List<int>`, `cost`, `statModifiers`, `classId?`, `gearId?`)
  - `class ConstellationTree` (`static final ConstellationTree instance`, `nodes` `List<ConstellationNode>`, `nodeById(int)`, `isAdjacentToUnlocked(Set<int> unlocked, int nodeId)`, `findShortestPath(Set<int> unlocked, int targetId)` retornando `List<int>` excluindo nós já desbloqueados e incluindo `targetId`, `findNearestNode(Offset worldPos, double maxDistance)` via grade `120×120`, `sectorCenter(ConstellationSector)`)

- [ ] **Step 1: Escrever teste falhando em `test/models/constellation_tree_test.dart`**

Asserções obrigatórias:
- `tree.nodes.length == 1000` e IDs únicos contíguos `0..999`.
- Contagem exata por tipo: `root == 1` (`id == 0`, `cost == 0`, `position == Offset.zero`), `minor == 819`, `notable == 120`, `classUnlock == 8`, `relic == 52`.
- Contagem exata por setor: `core == 4`, `geon == 249`, `ri == 249`, `gam == 249`, `gon == 249`.
- Relíquias exatas por slot: `weapon == 16`, `armor == 16`, `headgear == 6`, `back == 6`, `aura == 8` (`13` por setor).
- Os **16 nomes de Armas Relíquia** têm zero colisão com os **8 nomes de arma base das Classes** (`Set` combinado tem tamanho `24`).
- Todas as arestas em `neighborIds` são simétricas (não-direcionadas, sem self-loop) e os 1.000 nós são alcançáveis via BFS a partir do nó `0`.
- Existem pontes entre `geon↔ri`, `ri↔gam`, `gam↔gon` e `gon↔geon` (ao menos `2` pontes por par adjacente = `8` no total).
- Todos os pares de nós respeitam distância euclidiana `>= 42.0`.
- `findShortestPath({0}, classNodeId)` retorna caminho conectado até o nó de Classe no Anel 2 (tamanho `7..10` passos, `cost == 10` no nó de classe); `findNearestNode(node.position, 24.0)?.id == node.id`.

- [ ] **Step 2: Rodar o teste para confirmar falha**

Run: `flutter test test/models/constellation_tree_test.dart`
Expected: FAIL (arquivos/classes ainda não existem).

- [ ] **Step 3: Implementar `lib/models/constellation_catalog.dart`**

Definir `aprendiz` + as 8 classes da §5 com seus valores numéricos exatos, `baseWeaponName` e `baseWeaponGeometry`, e as 52 relíquias da §6.1 (`16` armas com os nomes exatos listados na spec §6.1, `16` armaduras, `6` cabeça, `6` costas, `8` auras, cada uma com bônus leves/médios coerentes ao setor e anel, `13` por setor).

- [ ] **Step 4: Implementar `lib/models/constellation_tree.dart`**

Gerar deterministicamente o núcleo (`0..3`) e os 4 setores radiais de `249` nós (`204 minor + 30 notable + 2 classUnlock + 13 relic` em 5 anéis, custos exatos da §4.3), com 8 arestas de ponte (4 no Anel 3, 4 no Anel 5) e um passe determinístico de relaxamento mínimo caso qualquer par fique `< 42` unidades. Construir índice em grade espacial `120×120` para `findNearestNode` `O(1)` e implementar `findShortestPath` por BFS/Dijkstra (menor número de passos, desempatando por menor custo total).

- [ ] **Step 5: Rodar o teste e confirmar passagem**

Run: `flutter test test/models/constellation_tree_test.dart`
Expected: PASS

- [ ] **Step 6: Commit**

```bash
git add lib/models/constellation_catalog.dart lib/models/constellation_tree.dart test/models/constellation_tree_test.dart
git commit -m "feat(v2): add deterministic 1000-node ConstellationTree, 8 classes, and 52 relics catalog"
```

---

### Task 2: `MetaProgress` v2, `HeroLoadout`, `HeroBuildStats`, Caps, `BeltRank` v2 e Migração v1→v2

**Files:**
- Modify: `lib/core/constants.dart`
- Modify: `lib/models/belt_and_meta.dart`
- Create: `lib/models/hero_build.dart`
- Modify: `lib/models/run_state.dart`
- Modify: `lib/services/storage_service.dart`
- Test: `test/models/hero_build_test.dart`
- Modify: `test/models/belt_and_meta_test.dart`
- Modify: `test/services/storage_service_test.dart`

**Interfaces:**
- Consumes: `ConstellationCatalog`, `ConstellationTree`, `HeroClassId`, `GearSlot`, `StatModifiers` (Task 1)
- Produces:
  - `GameConstants`: `maxMoveSpeedMultiplier = 1.60`, `maxAttackCadenceMultiplier = 1.45`, `maxDashChargesCap = 4`, `maxKiChargesCap = 5`, `maxRevivesCap = 3`, `maxDamageReduction = 0.60`, `maxCritChance = 0.75`, `maxCooldownReduction = 0.45`, `maxMeleeRangeMultiplier = 1.60`, `startingShieldCap = 60`, `maxTotalShieldCap = 80`
  - `BeltRank`: thresholds `0 / 5 / 20 / 50 / 120 / 250`
  - `class HeroLoadout` (`activeClassId`, `weaponId`, `armorId`, `headgearId`, `backId`, `auraId`, `factory HeroLoadout.initial()`, `copyWith`, `sanitized(Set<int> unlockedNodeIds, ConstellationTree tree)`, `toJson`, `fromJson`)
  - `class HeroBuildStats` (valores finais já com clamp de todos os caps da §7.2: `bonusMaxHp`, `damageMultiplier`, `moveSpeedMultiplier`, `attackCadenceMultiplier`, `meleeRangeMultiplier`, `meleeArcBonusRadians`, `knockbackMultiplier`, `critChance`, `damageReduction`, `baseDashCharges`, `dashDistanceMultiplier`, `maxKiCharges`, `kiDamageMultiplier`, `specialCooldownMultiplier`, `kiCooldownMultiplier`, `dashCooldownMultiplier`, `startingShield`, `revivesPerRun`, `furyGainMultiplier`, `counterDamageBonusExtra`, `specialRadiusMultiplier`, `insigniaBonus`, `perfectDodgeGraceDuration`, `hasGuardBreakKick3`, `hasThunderDashArc`, `hasWindGustKick3`, `hasKiPierce`, `hasStaffGuardBonus`)
  - `abstract final class ConstellationStatsResolver { static HeroBuildStats resolve(MetaProgress meta, {ConstellationTree? tree}); }`
  - `MetaProgress`: mantém `AltarUpgradeId` (custos legados para migração), adiciona `schemaVersion = 2`, `unlockedNodeIds` (`Set<int>`, sempre contém `0`), `loadout` (`HeroLoadout`), `totalUnlockedNodes` (`unlockedNodeIds.length - 1`), `spentInsignias`, `unlockNode(int id, {ConstellationTree? tree})`, `unlockPath(int targetId, {ConstellationTree? tree})`, `respecTree({ConstellationTree? tree})`, `equipClass(HeroClassId id, {ConstellationTree? tree})`, `equipRelic(GearSlot slot, String? relicId, {ConstellationTree? tree})`, e mantém `buyUpgrade` apenas se útil para compatibilidade de testes legados (ou atualiza `belt_and_meta_test.dart` para v2 + teste de migração v1).
  - `RunState.ginsengBonusHp` (default `0`, incluído em `copyWith`, `toJson` e `fromJson` tolerando ausência em saves v1).

- [ ] **Step 1: Escrever testes falhando em `test/models/hero_build_test.dart` e expandir `test/services/storage_service_test.dart`**

Asserções obrigatórias:
- **Review Focus #1:** Desbloquear 16 armaduras sem equipar **não** altera `bonusMaxHp` nem `damageReduction`; equipar 1 armadura e depois trocar por outra aplica exatamente a equipada (zero dupla contagem); desbloquear **todos os 1.000 nós** e equipar as relíquias mais fortes mantém **todos** os campos de `HeroBuildStats` dentro dos caps da §7.2 (incluindo `startingShield <= 60`, `damageReduction <= 0.60`, `critChance <= 0.75`, `baseDashCharges <= 3` [permitindo `4` com *Vento Celeste*], `maxKiCharges <= 5`, `revivesPerRun <= 3`).
- **Review Focus #2:** `respecTree()` devolve exatamente 100% das Insígnias gastas, deixa `unlockedNodeIds == {0}` e redefine `loadout` para `HeroClassId.aprendiz` com todos os slots `null`; `MetaProgress.fromJson` com `loadout` apontando para classe/relíquia não desbloqueada sanitiza para `aprendiz`/`null`.
- Compra adjacente funciona; compra sem adjacência ou sem saldo retorna `this`; `unlockPath(targetId)` desbloqueia o caminho inteiro e debita o custo exato numa única operação.
- Migração `v1 → v2` em `StorageService`: save v1 JSON com `{upgrades: {passoDuplo: 1, vitalidade: 2, potenciaDoChute: 1}, insignias: 12, totalRuns: 7, totalWins: 1, bestRoom: 9, bestClearSeconds: 420.5, sfxEnabled: false}` carrega como `schemaVersion == 2`, `insignias == 12 + 25 + (20 + 45) + 25 == 127`, `unlockedNodeIds == {0}`, `beltRank == BeltRank.white`, e preserva todos os recordes/preferências.
- `RunState.fromJson` sem `ginsengBonusHp` (save v1) carrega `ginsengBonusHp == 0`; com `ginsengBonusHp: 50`, faz round-trip exato.
- Atualizar `test/models/belt_and_meta_test.dart` para os novos thresholds `0/5/20/50/120/250` e caps v2.

- [ ] **Step 2: Rodar os testes para confirmar falha**

Run: `flutter test test/models/hero_build_test.dart test/models/belt_and_meta_test.dart test/services/storage_service_test.dart`
Expected: FAIL

- [ ] **Step 3: Atualizar `lib/core/constants.dart`, `lib/models/belt_and_meta.dart`, `lib/models/run_state.dart` e criar `lib/models/hero_build.dart`**

Implementar caps v2 em `GameConstants`, `BeltRank` com marcos `0/5/20/50/120/250`, `HeroLoadout` com `sanitized`, `HeroBuildStats` + `ConstellationStatsResolver.resolve` (respeitando rigorosamente: `minor`/`notable` globais + classe ativa + apenas relíquias equipadas + `BeltRank`), `MetaProgress` v2 com migração automática ao ler JSON v1 (`schemaVersion` ausente ou `< 2`), e `RunState.ginsengBonusHp`.

- [ ] **Step 4: Rodar testes e confirmar passagem**

Run: `flutter test test/models/hero_build_test.dart test/models/belt_and_meta_test.dart test/services/storage_service_test.dart`
Expected: PASS

- [ ] **Step 5: Commit**

```bash
git add lib/core/constants.dart lib/models/belt_and_meta.dart lib/models/hero_build.dart lib/models/run_state.dart lib/services/storage_service.dart test/models/hero_build_test.dart test/models/belt_and_meta_test.dart test/services/storage_service_test.dart
git commit -m "feat(v2): add MetaProgress v2, HeroLoadout, HeroBuildStats caps, and lossless v1 migration"
```

---

### Task 3: Integração de Simulação — 8 Classes, 5 Passivas Especiais, Caps e Sala Elite

**Files:**
- Modify: `lib/simulation/movement_controller.dart`
- Modify: `lib/simulation/combat_engine.dart`
- Modify: `lib/simulation/enemy_ai.dart`
- Modify: `lib/simulation/room_director.dart`
- Modify: `test/simulation/movement_controller_test.dart`
- Modify: `test/simulation/combat_engine_test.dart`
- Modify: `test/simulation/room_director_test.dart`

**Interfaces:**
- Consumes: `HeroBuildStats`, `ConstellationStatsResolver` (Task 2), `HeroClassId` (Task 1)
- Produces:
  - `AttackSwingEvent`: adiciona `final double minRangeExclusive;` (default `0.0`); `CombatEngine.isTargetInSwingArc` ignora alvos com distância `<= minRangeExclusive + target.radius` (garantindo zero duplo-acerto à queima-roupa).
  - `MovementStepResult.secondaryWindSwing` (`AttackSwingEvent?`, emitido no `kick3` do `dancarinoVento`: `arcRadians = 60°`, `range = kick3Range + 14.0`, `minRangeExclusive = kick3Range`, `damageScale = kick3DamageScale * 0.40`)
  - `MovementController`: resolve `HeroBuildStats` a partir de `_meta` (ou parâmetro opcional `buildStats`), aplica `moveSpeedMultiplier`, `attackCadenceMultiplier` (escalando `duration` e `dashCancelAt`), `meleeRangeMultiplier` (`mestreTaegeuk` adiciona `+15%` no `kick3`), `meleeArcBonusRadians`, `knockbackMultiplier`, `dashDistanceMultiplier`, `baseDashCharges` (+1 com *Vento Celeste*, cap `4`), `maxKiCharges` (cap `5`), `dashCooldownMultiplier`, `kiCooldownMultiplier`, `specialCooldownMultiplier`, `specialRadiusMultiplier`, `counterDamageBonusExtra`, `guardiaoFerro` `kick3` `breaksGuard: true`, `sombraAdagas` `_dashIFrameGraceTimer = 0.0875` (`0.15 + 0.0875 = 0.2375s`).
  - `CombatEngine`:
    - `computeMaxHp({required MetaProgress meta, required List<EquippedBoon> boons, int ginsengBonusHp = 0})`
    - `resolveMeleeHit(..., HeroBuildStats? buildStats)` aplicando `buildStats.damageMultiplier`, `critChance`, `mongeBastao` (`+25%` em `special` quando `guardActive == true`), `lutadorTrovao` (ao acertar `dashKick`, raio elétrico *on-hit* para 1 inimigo vivo em `95px` causando `(baseKickDamage * 0.50 * buildStats.damageMultiplier).round()`)
    - `resolveKiHit(..., {bool triggerBoonAoE = true, HeroBuildStats? buildStats})` (só dispara *Kihap Tempestuoso* / *Onda de Lótus* quando `triggerBoonAoE == true`)
    - `onDashStart(..., int currentShield)` com teto dinâmico de *Muralha de Jade*: `min(GameConstants.maxTotalShieldCap, max(jadeShieldCap, buildStats.startingShield + jadeShieldCap))` mantendo `roomJadeShieldGranted <= 20`
    - `computePlayerDamageTaken` usando `damageReduction` combinada (`buildStats` + *Postura*), limitada ao cap `0.60`.
  - `EnemyInstance.isElite` (`bool`, default `false`).
  - `RoomDirector`: marca todos os inimigos criados em `RoomType.elite` (Sala 6) com `isElite: true`; portas de Insígnias concedem `+20` (Ato 1), `+30` (Ato 2), `+40` (Ato 3); loja concede `+25` (Sala 5) e `+40` (Sala 8).

- [ ] **Step 1: Escrever testes falhando em `movement_controller_test.dart`, `combat_engine_test.dart` e `room_director_test.dart`**

Cobrir todas as **8 classes** e os **5 contratos exatos da §5**:
- `mestreTaegeuk`: `kick3` com `+15%` alcance, cadência `+15%`, contra-ataque `+25%`.
- `lutadorTrovao`: `+1` dash, `+15%` distância, `dashKick` dispara arco elétrico `on-hit` em 1 alvo dentro de `95px` causando `50% * baseKickDamage * buildStats.damageMultiplier` (zero disparo em whiff).
- `laminaHwarang`: `+28%` alcance, `+25°` arco, `+18%` dano, cadência `-8%`.
- `dancarinoVento`: Especial `+30%` raio e `-20%` CD; `kick3` emite `secondaryWindSwing` (`+14px`, `60°`, `40%`) e `isTargetInSwingArc` ignora alvos dentro do alcance primário.
- `invocadorKi`: `+1` Ki, `-20%` CD, `+30%` dano Ki, `resolveKiHit(..., triggerBoonAoE: false)` não dispara rebote/splash no 2º alvo perfurado.
- `sombraAdagas`: `+12%` vel., `+18%` crit, cadência `+20%`, alcance `-10%`, janela total de esquiva perfeita `0.2375s` (`dash` `0.15s` + `grace` `0.0875s`).
- `mongeBastao`: `+32%` alcance, `+35%` knockback, Especial causa `+25%` contra escudo ativo e **não** aplica quando guarda já está quebrada.
- `guardiaoFerro`: `+35` HP máx., `+15%` DR, `+20` escudo inicial, `kick3.breaksGuard == true`.
- *Muralha de Jade* concede até `+20` escudo mesmo quando `currentShield == 20` (com `guardiaoFerro`) e respeita teto global `80`.
- `RoomDirector` Sala 6 gera 5 inimigos com `isElite == true` (preservando Sala 3 `miniBoss`).

- [ ] **Step 2: Rodar os testes de simulação para confirmar falha**

Run: `flutter test test/simulation/`
Expected: FAIL

- [ ] **Step 3: Atualizar `movement_controller.dart`, `combat_engine.dart`, `enemy_ai.dart` e `room_director.dart`**

Aplicar exatamente os contratos acima mantendo compatibilidade com os testes de v1 (quando `meta` é `MetaProgress.initial()` / `aprendiz`, os valores base da v1.0.1 permanecem inalterados!).

- [ ] **Step 4: Rodar os testes de simulação e confirmar passagem**

Run: `flutter test test/simulation/`
Expected: PASS

- [ ] **Step 5: Commit**

```bash
git add lib/simulation/movement_controller.dart lib/simulation/combat_engine.dart lib/simulation/enemy_ai.dart lib/simulation/room_director.dart test/simulation/movement_controller_test.dart test/simulation/combat_engine_test.dart test/simulation/room_director_test.dart
git commit -m "feat(v2): integrate 8 classes, 5 class passive contracts, dynamic shield cap, and elite flag"
```

---

### Task 4: Composição Visual em Camadas do Herói (`HeroVisualComposer`, `FighterComponent`, `HeroVisualPreview`)

**Files:**
- Create: `lib/game/components/hero_visual_composer.dart`
- Modify: `lib/game/components/fighter_component.dart`
- Create: `lib/ui/hero_visual_preview.dart`
- Test: `test/ui/hero_visual_composer_test.dart`

**Interfaces:**
- Consumes: `HeroLoadout`, `HeroBuildStats` (Task 2), `ConstellationCatalog`, `WeaponGeometry`, `GearRelicDefinition` (Task 1), `PixelAtlas`, `BeltRank`
- Produces:
  - `class SlashArcStyle` (`primaryColor`, `secondaryColor`, `strokeWidth`, `isCrescent`)
  - `abstract final class HeroVisualComposer`:
    - `static SlashArcStyle slashStyleFor(HeroLoadout loadout)`
    - `static Color dashGhostTintFor(HeroLoadout loadout, BeltRank beltRank, bool facingRight)`
    - `static void paintHero(...)` desenhando exatamente as 9 camadas da §6.2 em grade inteira `1px` (`isAntiAlias = false`, `FilterQuality.none`) para qualquer uma das **16** chaves de pose (`idle`, `idle2`, `run1..4`, `dash`, `hurt`, `kick1..3`, `dash_kick`, `special`, `special2`, `ki`, `fury`), respeitando `flipX`, `opacity`, `hitFlash` e âncoras por pose (tronco, cabeça, mão/pé ativo).
  - `FighterComponent`: aceita `getLoadout` (`HeroLoadout Function()`) opcional (fallback `HeroLoadout.initial()`) e usa `HeroVisualComposer.paintHero`.
  - `class HeroVisualPreview extends StatefulWidget` (`loadout`, `beltRank`, `scale = 3.5`, `poseKey = 'idle'`, `atlas?`): prévia animada reutilizável para o inspetor de nós e a gaveta `Aparência & Classes` (funciona mesmo sem `atlas`, com fallback pixelado limpo!).

- [ ] **Step 1: Escrever teste falhando em `test/ui/hero_visual_composer_test.dart`**

Asserções obrigatórias:
- Para **todas as 16 chaves de pose**, `HeroVisualComposer.paintHero` executa em `PictureRecorder` sem exceção com: `aprendiz` nu, todas as **9 classes**, todas as **16 armas**, todas as **16 armaduras**, todos os **6 headgear**, todos os **6 back**, e todas as **8 auras** (com `flipX: true/false`, `opacity: 0.5/1.0`, `hitFlash: true/false`).
- `slashStyleFor` retorna cores distintas entre setores (ex. espada Leste vs grevas Norte vs bastão Oeste vs orbes Sul).
- `HeroVisualPreview` renderiza sem exceção/overflow em `SizedBox(width: 96, height: 96)` tanto em `idle` quanto em `kick3`.

- [ ] **Step 2: Rodar o teste para confirmar falha**

Run: `flutter test test/ui/hero_visual_composer_test.dart`
Expected: FAIL

- [ ] **Step 3: Implementar `hero_visual_composer.dart`, atualizar `fighter_component.dart` e criar `hero_visual_preview.dart`**

Garantir silhuetas claramente legíveis em `32×32` (`gat` de aba larga, elmo de tigre branco/dourado, capa ondulando, asas translúcidas, anel de 4 trigramas girando, estandarte vertical, espada curva, bastão longo, alabarda, leques abertos, adagas gêmeas, manoplas pesadas, orbes flutuantes, grevas elétricas e auras com partículas orbitantes). Usar `FilterQuality.none` e coordenadas arredondadas ao pixel.

- [ ] **Step 4: Rodar o teste e confirmar passagem**

Run: `flutter test test/ui/hero_visual_composer_test.dart`
Expected: PASS

- [ ] **Step 5: Commit**

```bash
git add lib/game/components/hero_visual_composer.dart lib/game/components/fighter_component.dart lib/ui/hero_visual_preview.dart test/ui/hero_visual_composer_test.dart
git commit -m "feat(v2): add 9-layer HeroVisualComposer and live HeroVisualPreview for classes and relics"
```

---

### Task 5: Vitrine Ilustrada (`BoonArtwork`) e Animações Viciantes de Habilidades nas Runs

**Files:**
- Create: `lib/ui/boon_artwork.dart`
- Modify: `lib/ui/boon_modal.dart`
- Modify: `lib/ui/hud_overlay.dart`
- Test: `test/ui/boon_artwork_and_modal_test.dart`

**Interfaces:**
- Consumes: `BoonId`, `BoonOffer`, `BoonRarity`, `Trigram`, `EquippedBoon` (`lib/models/boon.dart`), `GameConstants`
- Produces:
  - `class BoonArtwork extends StatelessWidget` (`boonId` `BoonId?`, `isGold` `bool = false`, `rarity` `BoonRarity = BoonRarity.common`, `phase` `double = 0.0`, `size` `double = 56.0`, `compact` `bool = false`)
  - `class BoonCelebrationData` (definido em `lib/ui/boon_artwork.dart`: `boonId?`, `isGold`, `title`, `subtitle`, `accentColor`, `rarity?`, `level`)
  - `BoonModal` e `ScrollUpgradeModal` (mesmos construtores públicos de v1, agora `StatefulWidget`):
    - Entrada dramática `420ms` (vinheta + god rays rotativos + cascata 3D `0ms/85ms/170ms` com overshoot).
    - Vida contínua 60 FPS (partículas elementais por Trigrama + feixe diagonal de shimmer em `rare`/`epic`/`goldFallback` + `BoonArtwork` animado).
    - Explosão de seleção `320ms` (`0ms` se `MediaQuery.disableAnimationsOf(context)`), bloqueando duplo-toque, esmaecendo outros 2 cards, pulsando escolhido (`1.0→1.08`), ~20 partículas radiais + 2 anéis de choque + clarão + carimbo `"ADQUIRIDO!"` / `"EVOLUÍDO!"` / `"TROCADO!"`, e disparando `onSelect` ao concluir.
  - `HudOverlay`: adiciona parâmetro opcional `this.boonCelebration` (`BoonCelebrationData?`), exibe mini-strip de até 6 `BoonArtwork(size: 20, compact: true)` com indicador de nível para as bênçãos ativas em `hud.boons`, e exibe `BoonCelebrationBanner` quando `boonCelebration != null`.

- [ ] **Step 1: Escrever teste falhando em `test/ui/boon_artwork_and_modal_test.dart`**

Asserções obrigatórias (**Review Focus #4**):
- Renderizar `BoonArtwork` para **todas as 16 `BoonId`** + `isGold: true` tanto em `size: 56` quanto em `size: 20, compact: true` em `phase: 0.0` e `phase: 0.5` sem exceções.
- `BoonModal` em `800×360` renderiza sem overflow; usar `tester.pump(const Duration(milliseconds: 500))` (NÃO `pumpAndSettle()`).
- Ao tocar em `boon_card_1`:
  - Aos `150ms`, `onSelect` ainda **não** foi chamado, o carimbo `"TROCADO!"` / `"ADQUIRIDO!"` está visível e um segundo toque em `boon_card_0` é **ignorado** (lock de duplo-toque).
  - Após `350ms` acumulados, `onSelect` foi chamado exatamente `1` vez com `offers[1]`.
- Com `MediaQueryData(disableAnimations: true)`, tocar dispara `onSelect` imediatamente (`0ms`).
- Desmontar `BoonModal` aos `100ms` da celebração não lança exceção nem `setState after dispose`.
- `ScrollUpgradeModal` exibe `"EVOLUÍDO!"` na celebração e dispara `onSelectBoon` após `320ms`.

- [ ] **Step 2: Rodar o teste para confirmar falha**

Run: `flutter test test/ui/boon_artwork_and_modal_test.dart`
Expected: FAIL

- [ ] **Step 3: Implementar `lib/ui/boon_artwork.dart`, atualizar `lib/ui/boon_modal.dart` e adicionar mini-strip + `BoonCelebrationBanner` em `lib/ui/hud_overlay.dart`**

Garantir que cada uma das 16 `BoonId` da §9.4 tenha pintura vetorial multi-camadas claramente distinta (chute/raio, passo fantasma/nuvem, esfera Ki/arcos, nuvens *Gureum*, dragão em chama, pegadas em brasa, vórtice solar, fênix, onda/cristais de gelo, gota/anéis d'água, flor de lótus glacial, pico/cascata, granito quebrado, escudo hexagonal de jade, ondas sísmicas douradas, pilar Taegeuk, e moedas *Yeopjeon*).

- [ ] **Step 4: Rodar o teste e confirmar passagem**

Run: `flutter test test/ui/boon_artwork_and_modal_test.dart`
Expected: PASS

- [ ] **Step 5: Commit**

```bash
git add lib/ui/boon_artwork.dart lib/ui/boon_modal.dart lib/ui/hud_overlay.dart test/ui/boon_artwork_and_modal_test.dart
git commit -m "feat(v2): add animated BoonArtwork medallions, flashy BoonModal/ScrollUpgradeModal bursts, and HUD mini-icons"
```

---

### Task 6: Interface da Constelação de 1.000 Nós (`ConstellationModal`)

**Files:**
- Create: `lib/ui/constellation_modal.dart`
- Test: `test/ui/constellation_modal_test.dart`

**Interfaces:**
- Consumes: `ConstellationTree`, `ConstellationNode`, `ConstellationSector`, `ConstellationCatalog`, `HeroClassId`, `GearSlot` (Task 1); `MetaProgress`, `HeroLoadout`, `BeltRank` (Task 2); `HeroVisualPreview` (Task 4)
- Produces:
  - `class ConstellationModal extends StatefulWidget`:
    - `required MetaProgress meta`
    - `ConstellationTree? tree` (default `ConstellationTree.instance`)
    - `PixelAtlas? atlas`
    - `required bool Function(int nodeId) onUnlockNode`
    - `required bool Function(int targetNodeId) onUnlockPath`
    - `required void Function() onRespec`
    - `required void Function(HeroClassId classId) onEquipClass`
    - `required void Function(GearSlot slot, String? relicId) onEquipRelic`
    - `required VoidCallback onClose`
  - Controles/Keys estáveis: `btn_close_constellation`, `btn_respec_constellation`, `btn_open_appearance`, `btn_sector_core/geon/ri/gam/gon`, `filter_all/available/classes/weapons/armors/visuals`, `btn_zoom_in`, `btn_zoom_out`, `btn_buy_node`, `btn_buy_path`, `btn_equip_selected`, `btn_confirm_respec`.

- [ ] **Step 1: Escrever teste falhando em `test/ui/constellation_modal_test.dart`**

Asserções obrigatórias (**Review Focus #2 & #5**):
- Renderiza sem overflow em `Size(800, 360)` na abertura inicial, com inspetor lateral aberto, e com a gaveta `Aparência & Classes` aberta (usando `pump(Duration)` pois há pulso contínuo).
- Selecionar nó adjacente (ex. `id: 1`) e tocar `btn_buy_node` chama `onUnlockNode(1)` e atualiza `X/1000`.
- Selecionar nó distante (um nó de Classe no Anel 2) destaca caminho e tocar `btn_buy_path` chama `onUnlockPath(classNodeId)` e exibe `btn_equip_selected`.
- Trocar filtro (`Classes`, `Armas`, `Armaduras`, `Visuais`, `Disponíveis`), saltar entre setores (`btn_sector_geon`..`gon`, `btn_sector_core`), e testar hit-test via `findNearestNode` em zoom `0.22x` e `1.85x`.
- Abrir gaveta `Aparência & Classes`, alternar pose `Parado` ↔ `Chute`, equipar classe e relíquia.
- Executar respec (tocar `btn_respec_constellation` → confirmar em `btn_confirm_respec`) devolve 100% do saldo e volta para `Aprendiz do Dojang`.

- [ ] **Step 2: Rodar o teste para confirmar falha**

Run: `flutter test test/ui/constellation_modal_test.dart`
Expected: FAIL

- [ ] **Step 3: Implementar `lib/ui/constellation_modal.dart`**

Um único `CustomPaint` sobre `3600×3600` com `Matrix4` transform (pan + pinça `GestureDetector` onScaleStart/Update + botões `−`/`+`, zoom `0.22x..1.85x`, inicial `0.55x` centrado em `(0,0)`), *viewport culling* com margem, 3 LOD (`<0.42`, `<0.90`, `>=0.90`), pulso nos nós filtrados e no caminho BFS, partículas de explosão ao desbloquear nós de Classe ou Relíquia, inspetor retrátil (`~232dp`) com `HeroVisualPreview`, gaveta `Aparência & Classes` (6 seletores compactos) e modal de confirmação de respec.

- [ ] **Step 4: Rodar o teste e confirmar passagem**

Run: `flutter test test/ui/constellation_modal_test.dart`
Expected: PASS

- [ ] **Step 5: Commit**

```bash
git add lib/ui/constellation_modal.dart test/ui/constellation_modal_test.dart
git commit -m "feat(v2): add 60 FPS ConstellationModal with culling, LOD, BFS path buy, and appearance drawer"
```

---

### Task 7: Integração Completa no `TaegeukGame`, `main.dart` e Atualização de Modais/Testes

**Files:**
- Modify: `lib/game/components/vfx_components.dart`
- Modify: `lib/game/taegeuk_game.dart`
- Modify: `lib/ui/dojang_modals.dart`
- Modify: `lib/main.dart`
- Modify: `test/game/taegeuk_game_test.dart`
- Modify: `test/ui/modals_flow_test.dart`

**Interfaces:**
- Consumes: `ConstellationTree`, `ConstellationCatalog`, `HeroClassId`, `GearSlot` (Task 1); `MetaProgress` v2, `HeroLoadout`, `HeroBuildStats`, `RunState.ginsengBonusHp` (Task 2); simulação atualizada (Task 3); `HeroVisualComposer`, `FighterComponent` (Task 4); `BoonArtwork`, `BoonCelebrationData`, `BoonCelebrationBanner`, `BoonModal`, `ScrollUpgradeModal` (Task 5); `ConstellationModal` (Task 6)
- Produces:
  - `KiProjectile.remainingPierces` (`int`, default `0`) e `SlashArcStyle` aplicado em `_slashes`
  - `HudSnapshot`: adiciona `loadout` (`HeroLoadout`), `unlockedNodeCount` (`int`), `boonCelebration` (`BoonCelebrationData?`), `boons` (`List<EquippedBoon>` já existe — conferir!)
  - `TaegeukGame`:
    - `bool unlockConstellationNode(int nodeId)`
    - `bool unlockConstellationPath(int targetNodeId)`
    - `void respecConstellation()`
    - `void equipHeroClass(HeroClassId classId)`
    - `void equipHeroRelic(GearSlot slot, String? relicId)`
    - Prompt do Altar no Dojang atualizado para `"Abrir Árvore"` (`microLabel: 'Árvore'`)
    - Escudo inicial aplicado em `_enterRoom` (`buildStats.startingShield`, cap `60`)
    - `dancarinoVento` `secondaryWindSwing` processado contra inimigos + VFX de vento
    - `lutadorTrovao` arco elétrico *on-hit* com VFX de raio
    - `invocadorKi` `remainingPierces` + `triggerBoonAoE: isFirstHit` em `_updateKiProjectiles`
    - Economia v2 em `_handleEnemyKilled` e `_finishRun`: comum `+2`, elite (`enemy.isElite`) `+5`, mini-chefe (`RoomType.miniBoss`) `+20`, chefe final (`RoomType.finalBoss`) `+45`, sala limpa `+6`, vitória `+100`, multiplicada por `(1.0 + beltRank.insigniaBonus + buildStats.insigniaBonus)`. Loja Sala 5 = `+25`, Sala 8 = `+40`.
    - `ginsengBonusHp` incrementado explicitamente ao pegar porta/item de *Chá de Ginseng* (removendo a subtração implícita de `computeMaxHp`!).
    - `continueSavedRun()` reconcilia `newMaxHp`, `hp = run.hp.clamp(1, newMaxHp)`, `revivesLeft = run.revivesLeft.clamp(0, buildStats.revivesPerRun)`, `shield = run.shield.clamp(0, GameConstants.maxTotalShieldCap)` (**Review Focus #3**).
    - `selectBoonOffer` / `upgradeBoonById` emitem onda elemental dupla + chuva de partículas + `BoonCelebrationData` (`1.6s`) no topo do `HudOverlay`.
  - `RecordsModal` exibe `X/1000 nós na Constelação`.
  - `main.dart` conecta `ConstellationModal` no case `GameOverlayState.altar` e passa `boonCelebration: hud.boonCelebration` para `HudOverlay`.

- [ ] **Step 1: Atualizar e expandir testes em `test/game/taegeuk_game_test.dart` e `test/ui/modals_flow_test.dart`**

Asserções obrigatórias:
- Substituir/atualizar teste `buyAltarUpgrade` por `unlockConstellationNode` / `unlockConstellationPath` / `respecConstellation` / `equipHeroClass` / `equipHeroRelic`.
- Atualizar payouts esperados da loja (`+25` Sala 5, `+40` Sala 8) e recompensas de inimigo (`+2` comum, `+5` elite, `+20` mini-chefe, `+45` chefe final).
- **Review Focus #3:** testar `ginsengBonusHp` sobrevivendo a ir ao Dojang, fazer respec/trocar classe (de `guardiaoFerro` para `aprendiz` e vice-versa) e chamar `continueSavedRun()`: HP não cura grátis, revives não aumentam grátis, escudo faz clamp em `80`, e o bônus `+25` do Ginseng continua somado.
- Em `test/ui/modals_flow_test.dart`: atualizar testes de `BoonModal` para usar `pump(Duration)` (devido às animações contínuas) e avançar `350ms` após `tap` antes de checar `selected`. Substituir teste antigo `AltarModal` por validação de `RecordsModal` exibindo `X/1000 nós`.
- Testar que `selectBoonOffer` seta `hudNotifier.value.boonCelebration != null` e limpa após `1.6s`.

- [ ] **Step 2: Rodar os testes para confirmar falha**

Run: `flutter test test/game/taegeuk_game_test.dart test/ui/modals_flow_test.dart`
Expected: FAIL

- [ ] **Step 3: Atualizar `vfx_components.dart`, `taegeuk_game.dart`, `dojang_modals.dart` e `main.dart`**

Conectar todas as interfaces acima com cuidado para preservar `closeOverlay()`, reset de inputs, hitstop, câmera ultrawide, `BoonCelebrationBanner` no `HudOverlay` e zero referência quebrada ao antigo `AltarModal`.

- [ ] **Step 4: Rodar os testes completos e confirmar passagem**

Run: `flutter test`
Expected: ALL PASS

- [ ] **Step 5: Commit**

```bash
git add lib/game/components/vfx_components.dart lib/game/taegeuk_game.dart lib/ui/dojang_modals.dart lib/ui/hud_overlay.dart lib/main.dart test/game/taegeuk_game_test.dart test/ui/modals_flow_test.dart
git commit -m "feat(v2): wire ConstellationModal, 8 classes, layered hero, economy v2, and boon celebrations into TaegeukGame"
```

---

### Task 8: Bump `2.0.0+3`, README v2.0, Verificação Completa, APK & Smoke Visual

**Files:**
- Modify: `pubspec.yaml`
- Modify: `README.md`

- [ ] **Step 1: Atualizar `pubspec.yaml` para `version: 2.0.0+3` e atualizar `README.md` com as novidades da v2.0 (Constelação de 1.000 nós, 8 classes, 52 relíquias visuais, vitrine animada das 16 Bênçãos, download `v2.0.0`).**

- [ ] **Step 2: Executar verificação completa**

Run: `flutter analyze && flutter test && flutter build apk --release && /opt/android-sdk/build-tools/35.0.0/apksigner verify --verbose build/app/outputs/flutter-apk/app-release.apk && ls -lh build/app/outputs/flutter-apk/app-release.apk`
Expected: `No issues found!`, `All tests passed!`, `Built build/app/outputs/flutter-apk/app-release.apk`, `Verifies` / `v2 scheme: true`.

- [ ] **Step 3: Build web e smoke check visual no navegador**

Run: `flutter build web --release`
Servir `build/web` em servidor daemon temporário e delegar ao subagente `browser` (`Model: "flash"`) para inspecionar visualmente: tela de título → Dojang → abrir **Constelação Taegeuk** → abrir **Aparência & Classes** → checar ausência de erros de runtime/overflow → encerrar o servidor preview após a verificação.

- [ ] **Step 4: Commit final da v2.0 (sem push automático — perguntar ao usuário antes de publicar tag `v2.0.0` no GitHub)**

```bash
git add pubspec.yaml README.md
git commit -m "chore(v2): bump version to 2.0.0+3 and update README"
```
