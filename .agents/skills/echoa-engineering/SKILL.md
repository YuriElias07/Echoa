---
name: echoa-engineering
description: Implementa, depura e explica código do Echoa para visionOS, incluindo SwiftUI, RealityKit, gestos e áudio espacial.
---

# Engenharia no Echoa

- Siga o fluxo do gesto ao estado da camada e dele ao áudio e ao visual. Os dados ficam em `Echoa/Models`, o estado compartilhado em `Echoa/ViewModels`, os gestos e as telas em `Echoa/Views`, os objetos em `Echoa/Reality` e a reprodução em `Echoa/Services`.
- Ao mudar um objeto imersivo, confira a configuração de colisão e de entrada. A entidade da camada é a fonte de áudio espacial e serve de referência para mover o objeto. Os filhos podem animar independentemente.
- As formas podem ser testadas mesmo quando falta o WAV correspondente. Distinga disponibilidade de áudio, estado ligado e resposta visual.
- Para mudanças de código, valide pelo esquema `Echoa` no simulador de visionOS. Vá além da compilação quando a tarefa pedir verificar o comportamento em execução. Descreva qual parte depende de testar as pinças, a profundidade ou o áudio espacial no Vision Pro.
- Para explicar código, comece pelo efeito que a pessoa percebe. Use um exemplo curto de entrada, mudança de estado e resultado. Aponte os arquivos ou símbolos que governam esse fluxo.
