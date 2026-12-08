# Echoa — definição do MVP inicial

## Intenção

Criar uma experiência de relaxamento para Apple Vision Pro em que a pessoa combine pads e explore o áudio espacial posicionando objetos flutuantes ao seu redor. A pessoa ocupa o centro da experiência e pode olhar e virar o corpo para interagir com sons à frente, aos lados e atrás de si.

## Experiência

- A primeira versão contém somente o pad contínuo, representado por uma barra de equilíbrio e uma bola móvel. O movimento da bola controla o volume. Um gesto vertical ajusta o cutoff, e uma pinça rápida liga ou desliga o pad.
- Todas as camadas começam desligadas. Ao selecionar um objeto, aparecem os controles temporários de volume e liga/desliga daquela camada.
- A pessoa segura uma forma, move-a pelo espaço e a solta na posição desejada. Pode virar o corpo enquanto a segura para colocá-la atrás de si. A posição do objeto determina de onde o som correspondente é percebido.
- Se um objeto estiver longe demais para alcançar, a pessoa pode selecioná-lo pelo olhar e trazê-lo de volta com um gesto. Um comando de reset retorna todos os objetos às suas respectivas posições iniciais.
- O fader define o volume máximo da camada. A distância reduz o volume percebido; ao aproximar o objeto até uma distância confortável, o som alcança o nível definido no fader. Não deve ser necessário trazer o objeto para perto do rosto. As distâncias serão ajustadas em testes no aparelho.
- O MVP inicial mantém apenas uma camada de áudio para concentrar a experiência nos gestos do pad.

## Abordagens consideradas

1. **Somente o pad contínuo:** escolha atual para concentrar a experiência nos gestos e controles de uma camada.
2. **Várias camadas simultâneas:** adiadas para uma versão futura.

## Escopo e restrições

- Aplicativo visionOS em SwiftUI e RealityKit; assets locais para permitir uso offline.
- Prazo aproximado de 14 dias, com desenvolvimento principalmente no simulador e testes curtos no Vision Pro.
- Presets, sons da natureza, pré-visualização, reação visual ao som e formas finais elaboradas ficam para depois. Os controles de volume são temporários.
- Ideia futura: cutoff independente por camada, com filtro em tempo real sobre o áudio exportado, preservando o posicionamento espacial. A integração e o desempenho devem ser investigados antes de assumir essa funcionalidade.
- O projeto atual contém um espaço imersivo inicial, sem as camadas e interações descritas aqui.

## Critérios para o MVP

A pessoa consegue ligar e desligar o pad, ajustar seu volume deslizando a bola pela barra e abrir ou fechar o cutoff com um gesto vertical. Pode reposicionar o objeto com as duas mãos e restaurar sua posição inicial.

## Decisões para o planejamento

Definir as posições iniciais, a aparência provisória das formas, os gestos exatos de seleção e recuperação e as curvas e limites de distância durante o planejamento e os testes. A escolha de implementação de áudio deve permitir reprodução simultânea, controle individual e posicionamento espacial. Os arquivos de áudio ainda serão fornecidos pelo usuário.
