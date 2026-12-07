# Echoa

O Echoa é um app de áudio espacial para Apple Vision Pro. Cada camada sonora tem um objeto interativo em uma cena imersiva construída com SwiftUI e RealityKit.

## Código e áreas do projeto

- `Echoa/Models` define os dados das camadas. `Echoa/ViewModels` guarda o estado compartilhado e as ações do app.
- `Echoa/Views` contém as telas e os gestos. `Echoa/Reality` contém a cena, as formas e suas animações. `Echoa/Services` cuida da reprodução e do processamento de áudio.
- `Echoa/Resources/Audio/README.md` documenta os nomes dos WAVs esperados. Volume, estado ligado e disponibilidade do áudio são propriedades distintas.
- Ao mudar gestos ou formas, confira o alvo de interação, a colisão e o vínculo entre a posição do objeto e a fonte de áudio.

## Agentes e skills

- [`senior_engineer`](.codex/agents/senior-engineer.toml) implementa, depura e explica código do app. Usa [`echoa-engineering`](.agents/skills/echoa-engineering/SKILL.md) e a skill global `i-have-adhd` para explicações, quando disponível.
- [`testing_engineer`](.codex/agents/testing-engineer.toml) escreve, revisa e executa **código de testes unitários** em `EchoaTests/`. Usa [`echoa-unit-tests`](.agents/skills/echoa-unit-tests/SKILL.md) e Swift Testing. Quando um teste expuser um defeito no app, preserve a evidência e relate a causa para orientar a correção no código de produção.

## Validação

Para mudanças no app, compile para o simulador de visionOS:

```sh
xcodebuild -project Echoa.xcodeproj -scheme Echoa \
  -destination 'generic/platform=visionOS Simulator' \
  build CODE_SIGNING_ALLOWED=NO
```

Para executar os testes, use um destino concreto do simulador. A [skill de testes](.agents/skills/echoa-unit-tests/SKILL.md) traz o comando e a seleção de destino. Ao relatar a validação, indique separadamente o que compilou, quais testes rodaram e o que foi conferido no Vision Pro.

O Xcode roda SwiftLint durante o build. Para rodar pelo terminal, use `swiftlint lint` na raiz do projeto. Instale a ferramenta com `brew install swiftlint` se estiver ausente. As regras estão em `.swiftlint.yml`, e `.swiftlint-baseline.json` registra os desvios existentes quando o lint foi adotado. Preserve esse ponto de partida ao corrigir ocorrências novas.
