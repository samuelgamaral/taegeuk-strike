# Taegeuk Strike

Roguelite de ação 2.5D vista de cima (360°) com temática de **Taekwondo** e estética inspirada na Coreia do Sul, desenvolvido em **Flutter + Flame** para Android.

## Principais Recursos

- **Movimentação fluida e responsiva:** joystick flutuante e controles multi-toque pensados para telas em paisagem, com deslize em paredes, dash com recarga, esquiva perfeita e cancelamento de golpes.
- **Combate com temática Taekwondo:** combos de chutes rápidos e pesados, golpe especial giratório (Tornado), Ki e **Fúria Taegeuk** com efeito elemental baseado no Trigrama dominante.
- **Estrutura roguelite (estilo Hades):** 9 salas distribuídas em 3 atos coreanos — **Pátio Hanok**, **Floresta de Bambu** e **Templo da Montanha** — além do **Dojang** como hub jogável (Árvore/Constelação, Recordes, Boneco de Treino e Portal).
- **Constelação Taegeuk (1.000 nós):** árvore radial navegável em 4 setores (*Geon*, *Ri*, *Gam* e *Gon*) + núcleo central, com compra por caminho mínimo (BFS), respec 100% gratuito e migração automática de saves v1 → v2.
- **8 Classes desbloqueáveis (+ Aprendiz):** cada classe oferece identidade, estilo visual e passiva própria de combate (incluindo quebra-guarda, arco elétrico, segundo golpe de vento, perfuração de Ki e janela extra de esquiva).
- **52 Relíquias de equipamento e aparência:** 16 armas, 16 armaduras, 6 acessórios de cabeça, 6 de costas e 8 auras renderizadas em **9 camadas pixel-art** no herói (e na prévia ao vivo em *Aparência & Classes*); atributos de relíquias valem apenas enquanto equipadas.
- **16 Bênçãos (Boons) animadas em 4 Trigramas:** *Geon* (raio), *Ri* (queimadura), *Gam* (gelo/congelamento) e *Gon* (atordoamento/terra), com medalhões `BoonArtwork` exclusivos, abertura em cascata 3D, partículas contínuas, explosão de seleção e banner celebratório na arena.
- **Progressão e faixas automáticas:** 6 faixas desbloqueadas pelos marcos de nós da Constelação (`0 / 5 / 20 / 50 / 120 / 250`) e salvamento automático a cada transição de sala.
- **Visual e áudio retrô offline:** sprites pixel-art com `atlas_manifest.json` e trilha/efeitos sonoros em WAV empacotados no app, sem necessidade de internet.

## Download e Instalação (Android)

1. Acesse a aba **[Releases](https://github.com/samuelgamaral/taegeuk-strike/releases/latest)** neste repositório.
2. Baixe o arquivo `taegeuk-strike-v2.0.0.apk` (APK universal compatível com `arm64-v8a`, `armeabi-v7a` e `x86_64`, **Android 7.0+ / API 24+**).
3. No celular, abra o APK baixado e permita a instalação de fontes desconhecidas para o navegador/gerenciador de arquivos se solicitado.
4. Como a build é assinada com chave de desenvolvimento (debug key), o Google Play Protect pode exibir um aviso na primeira instalação — basta confirmar para prosseguir.

## Desenvolvimento Local

Pré-requisitos: Flutter SDK e Android SDK configurados.

```bash
# Análise estática
flutter analyze

# Executar testes automatizados
flutter test

# Gerar APK release
flutter build apk --release
```

O APK compilado será salvo em `build/app/outputs/flutter-apk/app-release.apk`.

## Documentação

- [Especificação de design v2.0 (Constelação Taegeuk)](docs/superpowers/specs/2027-01-01-taegeuk-constellation-v2-design.md)
- [Plano de implementação v2.0](docs/superpowers/plans/2027-01-01-taegeuk-constellation-v2.md)
- [Especificação de design v1.0](docs/superpowers/specs/2026-12-31-taekwondo-roguelite-design.md)
- [Plano de implementação v1.0](docs/superpowers/plans/2026-12-31-taekwondo-roguelite.md)
