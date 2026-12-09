# Compras dentro de la app

Reefy vende con dinero real a través de la App Store (StoreKit) y Google Play Billing, con el paquete `in_app_purchase`. El código vive en `lib/services/purchases.dart` (servicio y conexión con la tienda) y `lib/services/catalog.dart` (qué se vende y qué da cada producto).

La tienda de pago aparece cuando `ReleaseFlags.realMoney` está activo (ya lo está) y la App Store o Google Play devuelven precio para los productos. Sin precios de la tienda, esa sección no se muestra. El precio que ve el jugador siempre lo pone la tienda, en su moneda.

## Productos

Crea estos productos con **exactamente** el mismo ID en las dos tiendas.

| ID de producto | Tipo | Precio de referencia | Qué da |
|---|---|---|---|
| `com.reefyapp.game.remove_ads` | No consumible | 3,99 € | Quita intersticiales y banners. Los vídeos con premio siguen siendo opcionales. Solo se muestra con `ReleaseFlags.ads` activo. |
| `com.reefyapp.game.starter_pack` | No consumible | 1,99 € | 1500 monedas, 3 vidas extra, 3 cámaras lentas. Una vez por cuenta. |
| `com.reefyapp.game.booster_crate` | Consumible | 2,99 € | 10 vidas extra y 10 cámaras lentas. |
| `com.reefyapp.game.coins_small` | Consumible | 0,99 € | 500 monedas |
| `com.reefyapp.game.coins_medium` | Consumible | 2,99 € | 1800 monedas (+20 %) |
| `com.reefyapp.game.coins_large` | Consumible | 5,99 € | 4000 monedas (+33 %, "Más popular") |
| `com.reefyapp.game.coins_huge` | Consumible | 9,99 € | 7500 monedas (+50 %) |
| `com.reefyapp.game.coins_mega` | Consumible | 19,99 € | 16000 monedas (+60 %) |

Para cambiar cantidades, bonus o añadir productos, edita `storeCatalog` en `lib/services/catalog.dart`. Si cambias un precio, cámbialo en las tiendas; el número del catálogo es solo referencia.

## App Store Connect (iOS)

1. **Acuerdos, impuestos y banca**: en App Store Connect → Business, firma el *Paid Apps Agreement* y rellena banco e impuestos. Sin esto, StoreKit no devuelve ningún producto (ni en TestFlight).
2. **Crear los productos**: Apps → Reefy → Monetización → Compras dentro de la app → "+". Elige *Consumible* o *No consumible* según la tabla, pon el ID de producto, un nombre de referencia, el precio, y al menos una localización (nombre y descripción en español e inglés).
3. **Captura de revisión**: cada producto necesita una captura para la revisión. Sirve `iap-preview/es_22_store_offers.png` de la carpeta del proyecto.
4. **Enviar con la versión**: la primera vez, los productos se envían junto con una versión de la app. En la página de la versión, sección "Compras dentro de la app", añádelos antes de mandarla a revisión.
5. **Probar en TestFlight**: las compras en TestFlight son gratis y no se cobran. Basta con que los productos estén en estado "Listo para enviar" y el acuerdo firmado.
6. **Capacidad**: In-App Purchase viene activada por defecto en el App ID `com.reefyapp.game`; no hace falta regenerar perfiles.

## Google Play Console (Android)

1. **Perfil de pagos**: Configuración → Perfil de pagos. Créalo si no existe (cuenta de comerciante).
2. **Subir un build con Billing**: Play no deja crear productos hasta que haya un `.aab` con la librería de facturación. Lanza el workflow de Android de esta rama (pista interna) una vez.
3. **Crear los productos**: Monetizar → Productos → Productos integrados en la aplicación → Crear producto. Mismo ID que en la tabla, título, descripción y precio. Actívalos.
   Play no distingue consumible y no consumible: lo decide la app (los consumibles se consumen tras entregarse).
4. **Testers de licencia**: Configuración → Pruebas de licencia → añade tu cuenta de Google. Así las compras de prueba no se cobran.
5. **Probar**: instala desde la pista interna con esa cuenta.

## Privacidad

Añade "Compras" en las etiquetas de privacidad de la App Store (Historial de compras, vinculado a la app, no usado para rastreo) y en la sección de Seguridad de los datos de Play.

## Cómo funciona

- Las monedas, potenciadores y "Quitar anuncios" se apuntan en la partida guardada **solo después** de que la tienda confirme el pago.
- Cada transacción se paga una sola vez (`PlayerSave.grantedPurchases`), aunque la tienda la reenvíe.
- Los no consumibles quedan en `PlayerSave.ownedProducts`. "Restaurar compras" (en Ajustes) los recupera; en Android se restauran solos al abrir la app.
- `PlayerSave.adsRemoved` es la bandera que leen los anuncios (`services.adsRemoved`).
- No hay validación de recibos en servidor. Para monedas de un juego offline es un riesgo aceptable; si más adelante las monedas afectan a rankings o ligas, conviene validar los recibos en una Cloud Function.
