# TestFlight do Echoa

O workflow [TestFlight](../.github/workflows/testflight.yml) executa o mesmo archive Release de visionOS e o mesmo envio ao App Store Connect para `developer` e `main`. O gatilho é o push na branch de destino, que também acontece quando um pull request é integrado. Para publicar só após merges de PR, configure a exigência de pull request nas regras das duas branches. Os envios ficam em fila para usar a numeração de builds do App Store Connect.

O workflow [Echoa checks](../.github/workflows/checks.yml) roda SwiftLint em modo estrito e compila e executa `EchoaTests` no simulador em PRs para as duas branches. O TestFlight reutiliza esses checks no commit que vai publicar. Antes do upload, ele também confere o ícone principal e a presença do `pad-continuo.wav` no archive.

## Configuração inicial

1. Confirme que o app `yurielias.Echoa` existe no App Store Connect e pertence à equipe Apple Developer definida no projeto.
2. Em **Users and Access → Integrations → App Store Connect API**, obtenha uma chave de equipe com acesso ao app, ao upload de builds e à assinatura automática de distribuição.
3. Em **Settings → Secrets and variables → Actions** do repositório, cadastre os três secrets:

   | Secret | Valor |
   | --- | --- |
   | `ASC_KEY_ID` | ID da chave de equipe. |
   | `ASC_ISSUER_ID` | Issuer ID do App Store Connect. |
   | `ASC_PRIVATE_KEY` | Conteúdo integral do arquivo `.p8`. |

4. Publique o workflow nas duas branches. Depois de um merge, acompanhe a execução em **Actions → TestFlight** e o processamento do build em **App Store Connect → TestFlight**. O botão **Run workflow** permite disparar manualmente para uma dessas branches.

O upload disponibiliza o build para processamento no App Store Connect. A liberação para os grupos de testadores segue as configurações do app no TestFlight.
