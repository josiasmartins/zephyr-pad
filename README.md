<p align="center"><img src="assets/branding/logo.png" width="128" alt="Zephyr Pad"></p>

<h1 align="center">Zephyr Pad</h1>

<p align="center">Use o celular Android como controle Bluetooth, com baixa latência.<br>
No Windows ele é reconhecido como um <b>controle Xbox (XInput)</b>, sem instalar nada no PC.</p>

## Como funciona

O app (Flutter + Kotlin) faz o celular se comportar como um gamepad Bluetooth. Há dois modos:

| Modo | Transporte | Para quê |
|---|---|---|
| **Windows · Xbox** | Bluetooth LE (HID sobre GATT) | PC com Windows 10/11. O app envia o PnP ID do Xbox Wireless Controller, e o Windows carrega o driver XInput nativo. |
| **Android / outros** | Bluetooth clássico (perfil HID Device) | Outro celular, tablet, TV, Linux, Mac. Aparece como gamepad HID genérico. |

Latência: os toques vão direto por eventos de ponteiro, e a camada nativa usa "o mais novo vence". Se o rádio estiver ocupado, só o último estado é enviado, então a fila nunca cresce.

## Recursos

- Dois analógicos **flutuantes**: a base aparece onde o polegar encosta, numa área grande. Toque rápido sobre o círculo de repouso = L3/R3. Dá para desligar no menu.
- D-pad de 8 direções, A/B/X/Y com deslize entre botões, LB/RB, Back, Guide e Start
- **Gatilhos LT/RT analógicos**: seguem a **pressão do toque** (depois de calibrar) ou, sem sensor de pressão, a posição do dedo no botão (em cima = leve, embaixo = total). Um toque de vibração marca o meio e o fim do curso.
- **Vibração dos jogos**: no modo Windows, o jogo manda o comando de vibração do Xbox e o celular vibra (os dois motores do Xbox viram um só)
- Layout feito para o celular: tudo numa faixa só, na parte de baixo, onde os polegares ficam apoiados
- Multitoque real e vibração de toque opcional
- Nome Bluetooth personalizável (padrão: `Zephyr Pad - <nome do celular>`)
- Reconexão automática

## Usando

1. Instale o APK (`flutter build apk --release`) em um Android 9 ou mais novo.
2. Escolha o modo e toque em "Nome visível" se quiser trocar o nome.
3. **Windows · Xbox**: Configurações › Bluetooth e dispositivos › Adicionar dispositivo › Bluetooth, escolha o nome do controle e aceite o pareamento no celular.
   **Android / outros**: toque em "Tornar visível", pareie no destino e toque nele na lista.
4. Trocou de modo ou de nome? Remova o aparelho no destino e pareie de novo, pois o Windows guarda o formato do primeiro pareamento.

## Limitações

- Só Android (usa `BluetoothHidDevice` e o servidor GATT do Android). Alguns fabricantes bloqueiam recursos de Bluetooth.
- A vibração dos jogos só existe no modo Windows (BLE). No modo Android/outros o controle não recebe comandos do host.
- Celulares têm um único motor de vibração. Não há gatilhos adaptativos como os do PS5, e a "pressão" vem do toque na tela: depende do aparelho informar pressão ou área de contato, e por isso há a calibração.
- O modo Xbox usa a identificação (VID/PID) de um controle Xbox para o Windows ativar o XInput. Zephyr Pad é um projeto independente e não é afiliado nem endossado pela Microsoft.

## Desenvolvimento

```bash
flutter pub get
flutter build apk --release
# regenerar os ícones
flutter test tool/gen_icons_test.dart
```

Estrutura: `lib/hid` (estado do controle e serviço), `lib/ui` (telas e widgets), `android/.../HidBridge.kt` (HID clássico e vibração) e `BleHid.kt` (HID sobre BLE).

```bash
flutter test   # analógico flutuante, gatilhos, menu e layout
```

## Licença

MIT. Veja [LICENSE](LICENSE).
