# Echoa — definição do MVP inicial

## Intenção

Criar uma experiência de relaxamento para Apple Vision Pro em que a pessoa combine pads e explore o áudio espacial posicionando objetos flutuantes ao seu redor. A pessoa ocupa o centro da experiência e pode olhar e virar o corpo para interagir com sons à frente, aos lados e atrás de si.

## Experiência

- Quatro objetos aparecem desde o início, cada um representando uma camada: pad contínuo, shimmer, arpejador e um quarto pad a ser escolhido. O usuário fornecerá os áudios, que devem ser harmonicamente compatíveis.
- Todas as camadas começam desligadas. Ao selecionar um objeto, aparecem os controles temporários de volume e liga/desliga daquela camada.
- A pessoa segura uma forma, move-a pelo espaço e a solta na posição desejada. Pode virar o corpo enquanto a segura para colocá-la atrás de si. A posição do objeto determina de onde o som correspondente é percebido.
- Se um objeto estiver longe demais para alcançar, a pessoa pode selecioná-lo pelo olhar e trazê-lo de volta com um gesto. Um comando de reset retorna todos os objetos às suas respectivas posições iniciais.
- O fader define o volume máximo da camada. A distância reduz o volume percebido; ao aproximar o objeto até uma distância confortável, o som alcança o nível definido no fader. Não deve ser necessário trazer o objeto para perto do rosto. As distâncias serão ajustadas em testes no aparelho.
- As quatro camadas podem ser combinadas e controladas individualmente.

## Abordagens consideradas

1. **Quatro objetos livres:** todos os sons podem ser posicionados ao redor do usuário. Abordagem escolhida por representar a experiência desejada desde o começo; formas visuais simples ajudam a conter o escopo.
2. **Somente o arpejador móvel:** reduz o trabalho inicial, mas limita a composição espacial. Não escolhida.

## Escopo e restrições

- Aplicativo visionOS em SwiftUI e RealityKit; assets locais para permitir uso offline.
- Prazo aproximado de 14 dias, com desenvolvimento principalmente no simulador e testes curtos no Vision Pro.
- Presets, sons da natureza, pré-visualização, reação visual ao som e formas finais elaboradas ficam para depois. Os controles de volume são temporários.
- Ideia futura: cutoff independente por camada, com filtro em tempo real sobre o áudio exportado, preservando o posicionamento espacial. A integração e o desempenho devem ser investigados antes de assumir essa funcionalidade.
- O projeto atual contém um espaço imersivo inicial, sem as camadas e interações descritas aqui.

## Critérios para o MVP

A pessoa consegue iniciar com os quatro sons desligados, ligar e desligar cada um, ajustar seu volume e combinar as camadas. Consegue mover cada objeto ao redor de si e perceber que a direção e a intensidade do som mudam conforme a posição. Consegue trazer de volta um objeto distante e retornar todos às posições iniciais. Os controles e as formas permanecem confortáveis de usar, sem exigir proximidade do rosto.

## Decisões para o planejamento

Definir as posições iniciais, a aparência provisória das formas, os gestos exatos de seleção e recuperação e as curvas e limites de distância durante o planejamento e os testes. A escolha de implementação de áudio deve permitir reprodução simultânea, controle individual e posicionamento espacial. Os arquivos de áudio ainda serão fornecidos pelo usuário.
