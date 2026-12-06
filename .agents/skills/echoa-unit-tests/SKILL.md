---
name: echoa-unit-tests
description: Escreve, executa ou revisa testes unitários do Echoa com Swift Testing. Use para cobertura de comportamento e regressões em visionOS.
---

# Testes unitários no Echoa

- Use o alvo `EchoaTests`, com `import Testing` e `@testable import Echoa`. Isole no `@MainActor` os testes que instanciam código do app isolado nesse ator.
- Priorize resultados observáveis e casos de fronteira. Exemplos do projeto incluem ligar uma camada disponível, preservar o estado de uma camada sem áudio e respeitar os limites de volume e cutoff. Reuse as regras do app em vez de reescrever as fórmulas dentro do teste.
- Mantenha os testes determinísticos. Para áudio, use amostras controladas quando a lógica puder ser executada isoladamente. Para gestos, teste a regra de estado ou mapeamento quando ela estiver disponível fora da captura do RealityKit. Valide o reconhecimento das pinças e a saída espacial em execução.
- Liste os destinos com `xcodebuild -project Echoa.xcodeproj -scheme Echoa -showdestinations`. Use um destino concreto do simulador em `xcodebuild -project Echoa.xcodeproj -scheme Echoa -destination 'id=<UUID>' -only-testing:EchoaTests test CODE_SIGNING_ALLOWED=NO`. Refine `-only-testing` para a suíte em foco quando fizer sentido.
- Registre o que foi executado, o resultado e qualquer bloqueio. `build-for-testing` verifica compilação dos testes.
