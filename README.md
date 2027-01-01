# Taegeuk Strike

Roguelite de ação 2.5D vista de cima (360°) com temática de **Taekwondo** e estética inspirada na Coreia do Sul, desenvolvido em **Flutter + Flame** para Android.

## Principais Recursos

- **Movimentação fluida e responsiva:** joystick flutuante e controles multi-toque pensados para telas em paisagem, com deslize em paredes, dash com recarga, esquiva perfeita e cancelamento de golpes.
- **Combate com temática Taekwondo:** combos de chutes rápidos e pesados, golpe especial giratório (Tornado), Ki e **Fúria Taegeuk** com efeito elemental baseado no Trigrama dominante.
- **Estrutura roguelite (estilo Hades):** 9 salas distribuídas em 3 atos coreanos — **Pátio Hanok**, **Floresta de Bambu** e **Templo da Montanha** — além do **Dojang** como hub jogável (Altar, Recordes, Boneco de Treino e Portal).
- **16 Bênçãos (Boons) em 4 Trigramas:** *Geon* (raio), *Ri* (queimadura), *Gam* (gelo/congelamento) e *Gon* (atordoamento/terra).
- **Progressão permanente:** 5 trilhas de melhoria no Altar, 6 faixas automáticas conforme o avanço e salvamento automático a cada transição de sala.
- **Visual e áudio retrô offline:** sprites pixel-art com `atlas_manifest.json` e trilha/efeitos sonoros em WAV empacotados no app, sem necessidade de internet.

## Download e Instalação (Android)

1. Acesse a aba **[Releases](https://github.com/samuelgamaral/taegeuk-strike/releases/latest)** neste repositório.
2. Baixe o arquivo `taegeuk-strike-v1.0.0.apk` (APK universal compatível com `arm64-v8a`, `armeabi-v7a` e `x86_64`, **Android 7.0+ / API 24+**).
3. No celular, abra o APK baixado e permita a instalação de fontes desconhecidas para o navegador/gerenciador de arquivos se solicitado.
4. Como a build inicial é assinada com chave de desenvolvimento (debug key), o Google Play Protect pode exibir um aviso na primeira instalação — basta confirmar para prosseguir.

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

- [Especificação de design](docs/superpowers/specs/2026-12-31-taekwondo-roguelite-design.md)
- [Plano de implementação](docs/superpowers/plans/2026-12-31-taekwondo-roguelite.md)
