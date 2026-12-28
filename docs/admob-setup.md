# Anuncios con AdMob: qué hay que crear

REEFY todavía no tiene apps ni bloques de AdMob. En el código hay
marcadores de prueba de Google, no ids de producción:

- App iOS (`GADApplicationIdentifier` en `ios/Runner/Info.plist`):
  `ca-app-pub-3940256099942544~1458002511` (id de ejemplo de Google)
- App Android (`APPLICATION_ID` en `AndroidManifest.xml`):
  `ca-app-pub-3940256099942544~3347511713` (id de ejemplo de Google)
- Bloques de producción en `lib/core/ad_config.dart`: vacíos. Una build de
  **release** no pide consentimiento ni muestra anuncios hasta rellenarlos.
  **debug** y **profile** usan los bloques de prueba de Google.

No copies ids de otra app. Crea las apps de REEFY en AdMob y pega los ids
nuevos.

## Qué hace el juego

- **Vídeo con recompensa, "¿Una vida más?"**: al perder en modo infinito, si hay
  un vídeo cargado, sale una oferta con cuenta atrás de 6 s. Si el jugador mira
  el vídeo entero, sigue con 1 vida tras un 3-2-1. Una vez por ronda. No sale en
  el reto diario (para que el ranking diario sea justo) ni en el tutorial.
- **Vídeo con recompensa, "Doblar monedas"**: en la pantalla de resultados, una
  vez por ronda.
- **Intersticial** al salir de resultados (Otra vez o Menú), como mucho uno
  cada 3 rondas y cada 3 minutos, nunca en las 5 primeras partidas de un jugador
  nuevo, nunca al abrir la app y nunca justo después de que haya visto un vídeo
  con recompensa. Ajustable en `AdPolicy.store` (`lib/services/ad_policy.dart`).
- **Quitar anuncios** apaga los intersticiales. Los vídeos con recompensa
  siguen, porque los elige el jugador.
- Sin red o sin vídeo cargado no aparece ningún botón de anuncio.
- La música se silencia mientras hay un anuncio en pantalla.

## Consentimiento

1. Formulario de Google (UMP) para el EEE, Reino Unido y Suiza. Solo aparece
   ahí y solo si falta la respuesta.
2. En iPhone, el aviso de Apple "¿Permitir que REEFY rastree…?" (ATT).
3. Después se inicia AdMob y se precargan los anuncios.

`ReefyServices.requestAdConsent()` hace los tres pasos y la llama la splash en
el primer arranque. Si nadie la ha llamado, se lanza sola al terminar la
primera partida. En los siguientes arranques, si ya está todo decidido, AdMob
arranca en silencio. En Ajustes aparece "Privacidad de anuncios" cuando Google
exige poder cambiar el consentimiento (EEE).

## 1. Cuenta y apps en AdMob

1. Crea (o abre) la cuenta de AdMob.
2. Añade una app iOS y una Android para `com.reefyapp.game`.
3. En cada app, crea un bloque intersticial y uno de recompensa.
4. Pega los ids:
   - App ids en `ios/Runner/Info.plist` y `android/app/src/main/AndroidManifest.xml`
   - Bloques en `lib/core/ad_config.dart`
5. Completa los datos de pago y fiscales en AdMob.
6. **Vincula cada app a su ficha** de App Store / Play cuando estén
   publicadas, para que termine la revisión de AdMob.
7. (Opcional) **Vincula a Firebase** el proyecto `reefy-app`.
8. Antes de probar una release en un dispositivo, añádelo en
   AdMob → Configuración → **Dispositivos de prueba**.

## 3. Privacidad y mensajes (AdMob → Privacidad y mensajes)

1. **RGPD**: crea un mensaje, añade las dos apps, idiomas español e inglés,
   enlace a <https://reefy-app.pages.dev/privacy/> y publícalo.
2. **Mensaje de explicación de IDFA (iOS)**: créalo y publícalo.

## 4. app-ads.txt

Cuando AdMob dé la línea del editor, ponla en `docs/app-ads.txt` y publícala
como `https://reefy-app.pages.dev/app-ads.txt`. Hasta entonces el archivo del
repo es un marcador, no un id inventado.

## 5. App Store Connect

- **Privacidad de la app**: añade lo que recoge el SDK de Google para
  *Publicidad de terceros*: Identificadores (ID de dispositivo), Datos de uso
  (interacción con el producto, datos de publicidad), Ubicación aproximada (por
  la IP) y Diagnóstico. Marca **"Se usa para rastrear"** en el ID de dispositivo
  y los datos de publicidad.
- Clasificación por edades: indica que la app contiene anuncios.
- El texto del aviso ATT está en `NSUserTrackingUsageDescription` (Info.plist).

## 6. Google Play Console

- **Contenido de la app → Anuncios**: "Sí, mi app contiene anuncios".
- **ID de publicidad**: declara que se usa para Publicidad o marketing.
- **Seguridad de los datos**: añade "ID de dispositivo u otros identificadores"
  y "Interacciones con la app", compartidos con terceros para publicidad.
- Actualiza el cuestionario de clasificación de contenido.

## 7. Comprobar antes de publicar

- En una build de **release** con los bloques reales, `AdConfig.usingTestUnits`
  es false. Mientras los bloques estén vacíos, la release no muestra anuncios.
- En TestFlight / prueba interna: perder una partida debe ofrecer "¿Una vida
  más?" y, al cabo de unas rondas, salir un intersticial al pulsar "Otra vez".
- Tras comprar "Quitar anuncios" no deben salir intersticiales.
