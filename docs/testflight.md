# Releases do Echoa

O workflow [TestFlight](../.github/workflows/testflight.yml) cria o archive Release de visionOS e envia o build ao App Store Connect somente quando uma GitHub Release é publicada. Os envios ficam em fila. O GitHub Actions define o número do build pela execução e pela tentativa para que a publicação possa selecionar exatamente o build que acabou de subir.

O workflow [Echoa checks](../.github/workflows/checks.yml) roda SwiftLint em modo estrito, compila o app e executa `EchoaTests` no simulador. Ele roda em pushes para qualquer branch e em PRs com destino a `develop` ou `main`. Quando uma release é publicada, o TestFlight chama os mesmos checks antes do archive. Antes do upload, ele também confere o ícone principal e a presença do `pad-continuo.wav` no archive.

## Releases no GitHub

Publique uma GitHub Release usando uma das tags abaixo. O workflow usa o commit da tag e define a versão do app a partir dela. Criar apenas a tag ou salvar um rascunho não dispara o deploy.

| Tag de exemplo | Destino |
| --- | --- |
| `rc-1.echoa_v1.0.0`, `rc-2.echoa_v1.0.0` | Envia um build para TestFlight. Pode ser marcada como pre-release no GitHub. |
| `echoa_v1.0.0` | Envia um build para TestFlight. Aguarda o processamento e submete esse mesmo build à revisão da App Store, com publicação automática após aprovação. Publique como release regular. |

Para uma versão final, prepare a versão correspondente de visionOS no App Store Connect **antes** de publicar no GitHub. Preencha os metadados, capturas de tela e informações de revisão e conformidade exigidas pela Apple. A chave de equipe precisa de acesso à submissão para revisão, além de acesso ao upload e à assinatura. [Fluxo do App Store Connect](https://developer.apple.com/help/app-store-connect/get-started/app-store-connect-workflow)

## Configuração inicial

1. Confirme que o app `yurielias.Echoa` existe no App Store Connect e pertence à equipe Apple Developer definida no projeto.
2. Em **Users and Access → Integrations → App Store Connect API**, obtenha uma chave de equipe com acesso ao app, ao upload de builds e à assinatura automática de distribuição.
3. Em **Settings → Secrets and variables → Actions** do repositório, cadastre os três secrets:

   | Secret | Valor |
   | --- | --- |
   | `ASC_KEY_ID` | ID da chave de equipe. |
   | `ASC_ISSUER_ID` | Issuer ID do App Store Connect. |
   | `ASC_PRIVATE_KEY` | Conteúdo integral do arquivo `.p8`. |

4. Depois de publicar a release no GitHub, acompanhe a execução em **Actions → TestFlight** e o processamento do build em **App Store Connect → TestFlight**.

O upload disponibiliza o build para processamento no App Store Connect. A liberação para os grupos de testadores segue as configurações do app no TestFlight.
