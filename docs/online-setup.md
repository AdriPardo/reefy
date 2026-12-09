# Rankings, ligas y cuentas (Firebase)

El juego ya trae el código. Hasta que hagas estos pasos, la pantalla
«Ligas y ranking» muestra «Los rankings necesitan conexión» y Ajustes no
ofrece iniciar sesión. Nada se rompe: se sigue jugando igual.

Proyecto: `reefy-app` (el mismo de la analítica).

## Qué hay

| Pieza | Dónde |
| --- | --- |
| Cloud Functions (`startRun`, `submitRun`, `setName`, `claimLeagueResult`, `leaveLeagues`, `deleteAccount`, `closeWeek`) | `backend/functions/src/index.ts` |
| Reglas anti-trampas, ligas, nombres, semanas | `backend/functions/src/rules/` |
| Reglas de Firestore e índices | `backend/firestore.rules`, `backend/firestore.indexes.json` |
| Cliente | `lib/online/`, `lib/shell/rankings_screen.dart`, `lib/shell/account_card.dart` |

- **Rankings**: semana (lunes a lunes, UTC), de siempre, y ronda diaria. Cada
  uno guarda la mejor puntuación de cada jugador.
- **Ligas semanales**: Bronce, Plata, Oro, Zafiro, Rubí y Diamante. Grupos de
  hasta 30 jugadores de la misma división. Los puntos de liga son la suma de
  todas las rondas de la semana. El lunes a las 00:05 UTC `closeWeek` cierra
  la semana: sube el 20 % de arriba, baja 1 de cada 6 de abajo (si el grupo
  tiene al menos 10) y deja una recompensa de monedas (de 30 a 1.650 según
  puesto y división) que el jugador cobra en la pestaña Liga. Después mete
  a todos los que puntuaron esa semana en un grupo de la semana nueva, en la
  división que ganaron, con 0 puntos: no hace falta volver a «Entrar en la
  liga» ni jugar para entrar. Deja de hacerlo si el jugador sale de las ligas
  (`leaveLeagues`, que también libera su sitio si aún no ha puntuado) o pasa
  una semana entera sin jugar.
- **Cuenta**: no se crea nada online hasta que el jugador acepta en
  «Ligas y ranking» o con el interruptor de Ajustes → Cuenta. Entonces se
  crea una cuenta anónima. Ahí se puede vincular con Google o Apple sin
  perder nada. Si esa cuenta
  ya tenía progreso de otro móvil, el juego pregunta cuál conservar. El
  progreso vinculado se sube a la nube 15 s después de cada cambio. También
  hay «Cerrar sesión» y «Eliminar cuenta» (Apple lo exige).

### Protección contra trampas

1. Cada ronda pide un token al servidor al empezar (`startRun`). Al acabar,
   el servidor comprueba que ha pasado de verdad el tiempo que dice la ronda.
   Un token solo vale una vez y caduca en 4 horas.
2. Comprobaciones de lo que el juego puede producir: puntos máximos por
   objeto (240), objetos por segundo, combos y perfectos que no superen los
   objetos clasificados, fecha de la ronda diaria.
3. Límites: 2 s entre rondas y 600 rondas al día por jugador.
4. App Check usa App Attest en iOS (con DeviceCheck de reserva) y Play
   Integrity en Android. La exigencia sigue apagada hasta que las métricas
   muestren peticiones verificadas.
5. Las rondas rechazadas quedan en la colección `flags` para revisarlas. Para
   expulsar a alguien en silencio, en Firestore pon `banned: true` en su
   documento `players/{uid}`: la app cree que todo va bien pero sus rondas no
   cuentan.
6. Nadie puede escribir en rankings ni ligas desde la app; solo las funciones.

Si cambias la puntuación del juego (`lib/rules/round_config.dart`), el test
`test/online_test.dart` avisa si el servidor se queda corto.

## 1. Plan Blaze

Las Cloud Functions necesitan el plan de pago por uso. Con pocos miles de
jugadores entra en la capa gratuita, pero pon una alerta:

1. Consola de Firebase → engranaje → **Uso y facturación** → **Detalles y
   configuración** → **Modificar plan** → **Blaze**.
2. En Google Cloud → **Facturación → Presupuestos y alertas**, crea un
   presupuesto de, por ejemplo, 10 € al mes con avisos al 50 % y 100 %.

## 2. Firestore

1. **Compilación → Firestore Database → Crear base de datos**.
2. Ubicación: **europe-west1 (Bélgica)**, la misma región que las funciones.
   No se puede cambiar después.
3. Modo **producción**. Las reglas buenas se suben en el paso 6.

## 3. Authentication

Hecho en Firebase (`reefy-app`):

- Anónimo, Google y Apple están habilitados.
- Las huellas SHA de la clave de subida ya están en la app Android.
- Los IDs de cliente de Google están en `lib/core/firebase_config.dart`. El
  esquema de URL y `GIDClientID` están en `ios/Runner/Info.plist`. No hace
  falta commitear `GoogleService-Info.plist`.
- En iOS, Google solo aparece junto a Apple (norma 4.8 de la App Store).

Pendiente:

- Huellas SHA de la **clave de firma de Google Play** (Play Console →
  **Probar y publicar → Integridad de la app → Firma de apps**), no las de
  la clave de subida. Sin ellas, Google en un build de Play puede fallar.

## 4. Sign in with Apple

Hecho en las dos plataformas.

- iOS: el target Runner lleva `com.apple.developer.applesignin` = `Default`.
  El inicio de sesión nativo pide el token de Apple con un nonce y se lo
  entrega a Firebase como `OAuthProvider('apple.com').credential` con
  `idToken` y `rawNonce`. El proveedor de Firebase usa el Services ID
  `com.reefyapp.game.signin` y acepta ese token porque incluye el bundle id
  `com.reefyapp.game`.
- Android: el mismo Services ID, el equipo `2Q5F3SY9XM` y la clave ya están
  en el proveedor de Firebase. La app no usa el flujo nativo de Apple. Llama
  a `linkWithProvider` / `signInWithProvider` con `AppleAuthProvider`, y
  Firebase abre su página web. `appleSignInAndroidReady` es `true`.
- El lane de TestFlight activa la capability en el App ID si falta. Si el
  perfil `REEFY App Store` está invalidado o no trae el entitlement, lo
  regenera con el certificado de distribución que ya existe. No crea ni
  revoca certificados. La firma usa el nombre que devuelve sigh.

## 5. App Check

La app usa **App Attest** en iOS (con DeviceCheck de reserva) y **Play Integrity**
en Android. Las compilaciones de depuración usan el proveedor de depuración.
La exigencia (`ENFORCE_APP_CHECK`) sigue apagada hasta que las métricas
muestren peticiones verificadas.

1. **Compilación → App Check → Apps**.
2. iOS: registra **App Attest**. El entitlement del Runner ya pide el entorno
   `production`. DeviceCheck queda como reserva si App Attest no está
   disponible.
3. Android: **Play Integrity**. En Play Console → **Probar y publicar →
   Integridad de la app → API Play Integrity**, vincula el proyecto de Google
   Cloud de Firebase. El SHA-256 de la clave de firma de Play ya sirve.
4. Deja que la app envíe tokens unos días (pantalla **Métricas** de App
   Check). Cuando casi todo salga como «verificado», crea
   `backend/functions/.env` con `ENFORCE_APP_CHECK=true` y vuelve a desplegar.
   Desde ese momento las llamadas sin token se rechazan.

En las compilaciones de depuración el token sale en el log de Xcode o Android
Studio y se registra en App Check → **Administrar tokens de depuración**.

Añadir App Attest al App ID invalida el perfil `REEFY App Store`. El lane de
TestFlight ya regenera ese perfil si no es válido, con el certificado de
distribución que ya existe.

## 6. Desplegar el backend

Desde un ordenador con Node 22:

```sh
cd backend
npm --prefix functions ci
npx firebase-tools login
npx firebase-tools deploy --only functions,firestore --project reefy-app
```

La primera vez tarda unos minutos y puede pedir que actives APIs (Cloud
Functions, Cloud Build, Artifact Registry, Cloud Scheduler, Eventarc): acepta.
Esto sube las funciones, las reglas, los índices y la política TTL que borra
los tokens de ronda viejos.

Si quieres, lo despliego yo desde tu Mac con tu sesión de Firebase.

## 7. Antes de publicar la versión

- App Store Connect → **Privacidad de la app**, añade, todo **vinculado al
  usuario**, **sin rastreo**, finalidad **Funcionalidad de la app**:
  - **Contenido del usuario → Contenido del juego** (puntuaciones).
  - **Identificadores → ID de usuario**.
  - **Información de contacto → Correo electrónico** y **Nombre** (solo si
    inicia sesión; el nombre es el apodo del ranking).
- Google Play → **Seguridad de los datos**: lo mismo.
- Publica la nueva `docs/privacy/index.html`.

## Pruebas

```sh
cd backend/functions && npm test            # reglas, sin red
cd backend && npx firebase-tools emulators:exec \
  --only auth,firestore,functions "node functions/scripts/emulator-smoke.js"
```

La segunda arranca los emuladores y juega rondas de verdad contra las
funciones: tokens, trampas, ligas, reglas de Firestore, cierre de semana,
cobro y borrado de cuenta.
