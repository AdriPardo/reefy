# Notificaciones push

## Qué hay

**Recordatorios locales** (no necesitan servidor). Cada vez que el jugador sale del juego, se programan en el propio móvil y se borran al volver:

| Aviso | Cuándo |
| --- | --- |
| Racha en peligro | 19:00 del primer día sin reclamar el premio diario, si la racha es de 2 días o más |
| La liga cierra | El domingo, unas horas antes del cierre (lunes 00:00 UTC), solo si juega en las ligas |
| Misiones semanales nuevas | Lunes a las 10:00 |
| ¿Otra ronda? | Al día siguiente, a la hora a la que suele jugar |
| Te echamos de menos | A los 3 y a los 7 días. Después, el juego deja de insistir |

Reglas: como mucho uno al día, solo entre las 10:00 y las 21:00, y nunca en las 2 horas siguientes a salir. Si dos caen el mismo día, gana el de arriba en la tabla. Todo está en `lib/notifications/reminder_plan.dart` (`ReminderPolicy` para ajustar horas).

**Push desde el servidor** (Firebase Cloud Messaging):

- Resultado de la liga: el lunes a las 09:00 UTC (10:00 en España), la función `notifyLeagueResults` avisa a cada jugador de su puesto, si sube o baja y las monedas que le esperan. Al tocarla se abre la pantalla de ligas.
- Campañas a mano desde la consola de Firebase, a los temas `all`, `lang_es` y `lang_en`.

**Permiso**: el juego nunca pide permiso por su cuenta. La splash lo ofrece la primera vez con una tarjeta propia y, si el jugador dice "Ahora no", se vuelve a ofrecer más tarde en buenos momentos. El diálogo del sistema solo aparece si el jugador dice que sí en esa tarjeta. En Ajustes hay un interruptor "Notificaciones". Hasta que el jugador acepta, Cloud Messaging no crea ningún identificador (auto-init desactivado en Android e iOS).

## Lo que tienes que hacer tú

### 1. Clave APNs (sin ella, iOS no recibe push del servidor)

Los recordatorios locales funcionan sin esto. Los push del servidor en iPhone, no.

1. Entra en [developer.apple.com → Certificates, IDs & Profiles → Keys](https://developer.apple.com/account/resources/authkeys/list) y pulsa **+**.
2. Ponle un nombre (por ejemplo "REEFY APNs"), marca **Apple Push Notifications service (APNs)**, y en la configuración elige el entorno **Sandbox & Production**.
3. Descarga el archivo `.p8` (solo se puede descargar una vez) y apunta el **Key ID**.
4. En la [consola de Firebase](https://console.firebase.google.com/project/reefy-app/settings/cloudmessaging) → Configuración del proyecto → **Cloud Messaging** → Configuración de la app de Apple → **Clave de autenticación de APNs** → Subir. Sube el `.p8`, el Key ID y el Team ID `2Q5F3SY9XM`.

La capacidad Push Notifications del App ID y el perfil de distribución los activa el CI solo en el siguiente build de TestFlight (`ensure_push_notifications` en `ios/fastlane/Fastfile`). No hace falta tocarlo a mano.

### 2. Android

Nada. En la misma pestaña Cloud Messaging debe poner **Firebase Cloud Messaging API (V1): Habilitada**. Si pone deshabilitada, pulsa los tres puntos y habilítala.

### 3. Desplegar las funciones nuevas

```bash
cd backend
firebase deploy --only functions
```

Añade `setPushToken` y `notifyLeagueResults`. El plan Blaze ya hace falta para `closeWeek`, así que no cambia nada.

### 4. Etiquetas de privacidad

- **App Store Connect → Privacidad de la app**: añade *Identificadores → ID de dispositivo*, uso *Funcionalidad de la app*, vinculado al usuario solo si juega en ligas, sin rastreo.
- **Google Play → Seguridad de los datos**: añade *ID de dispositivo u otros IDs*, finalidad *Funcionalidad de la app*, opcional.
- La política en `docs/privacy/index.html` ya está actualizada.

## Enviar una campaña

Consola de Firebase → **Messaging** → Nueva campaña → Notificaciones.

- Destino: **Tema** `lang_es` para jugadores en español, `lang_en` en inglés, o `all` para todos.
- Opciones adicionales → Datos personalizados: `route` = `rankings` o `missions` abre esa pantalla al tocar. Sin `route` abre el menú.
- Úsalo poco: el juego ya manda hasta un recordatorio al día.

## Cómo probar

- Recordatorios: activa las notificaciones, sal del juego y mira las programadas. Para no esperar días, baja temporalmente las horas en `ReminderPolicy` o cambia la hora del móvil.
- Push: consola de Firebase → Messaging → "Enviar mensaje de prueba" necesita un token; lo más fácil es enviar a un tema (`all`) con el móvil de pruebas suscrito.
- Tests: `flutter test test/notifications_test.dart` y `cd backend/functions && npm test` (también `npm run smoke` con el emulador).
