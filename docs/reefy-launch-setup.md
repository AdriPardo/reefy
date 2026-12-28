# REEFY: lo que falta para publicar

El código está listo para iOS y Android. Lo que queda son cuentas y claves que
solo se crean en las consolas. Mientras falten, el juego funciona entero sin
conexión: sin rankings, ligas, cuentas, analítica ni push. La versión de
tienda no muestra ningún anuncio hasta tener los bloques reales de AdMob (en
desarrollo salen los de prueba de Google).

| Qué | Dónde | Qué pegar y dónde |
| --- | --- | --- |
| Proyecto Firebase `reefy-app` con una app iOS (`com.reefyapp.game`) y una Android (`com.reefyapp.game`) | console.firebase.google.com | Claves en `lib/core/firebase_config.dart`. Ver `docs/firebase-setup.md` y `docs/online-setup.md` (Auth anónimo, Google y Apple, Firestore, Functions, App Check, Cloud Messaging) |
| App de AdMob para iOS y Android, con un bloque intersticial y uno bonificado en cada una | admob.google.com | App ids en `ios/Runner/Info.plist` (`GADApplicationIdentifier`) y `android/app/src/main/AndroidManifest.xml`. Bloques en `lib/core/ad_config.dart`. Hoy están los ids de ejemplo de Google y los bloques de producción vacíos |
| App en App Store Connect con bundle id `com.reefyapp.game` y las compras `com.reefyapp.game.remove_ads`, `.starter_pack`, `.booster_crate`, `.coins_small`, `.coins_medium`, `.coins_large`, `.coins_huge`, `.coins_mega` | appstoreconnect.apple.com | Nada en el código. Precios en `docs/in-app-purchases.md` |
| App en Google Play Console con el paquete `com.reefyapp.game` y los mismos ids de producto | play.google.com/console | Nada en el código |
| Secrets del repo: `APP_STORE_CONNECT_API_KEY`, `APP_STORE_CONNECT_ISSUER_ID`, `APP_STORE_CONNECT_KEY_ID`, `IOS_DISTRIBUTION_P12`, `IOS_DISTRIBUTION_P12_PASSWORD`, `ANDROID_UPLOAD_KEYSTORE`, `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_ALIAS`, `ANDROID_KEY_PASSWORD`, `PLAY_SERVICE_ACCOUNT_JSON`, `SECRETS_ADMIN_TOKEN` | GitHub → AdriPardo/reefy → Settings → Secrets | La clave de App Store Connect y el certificado de distribución son de la cuenta de Apple. El keystore de Android se crea con el workflow `android-keystore-bootstrap` |
| Web de privacidad, soporte y borrado de cuenta en `https://reefy-app.pages.dev` | Cloudflare Pages, carpeta `docs/` | Ya enlazada en la ficha. En Play Console → Seguridad de los datos, la URL de borrado es `https://reefy-app.pages.dev/delete-account/` |
| `app-ads.txt` en `https://reefy-app.pages.dev/app-ads.txt` | Cloudflare Pages | Sustituye el marcador de `docs/app-ads.txt` por la línea que dé AdMob |

Los textos de la ficha (ES y EN) están en `fastlane/metadata` y
`android/fastlane/metadata`. Las capturas (iPhone, iPad y Play móvil, 7" y 10"), el icono
de Play y el gráfico destacado ya están hechos y se suben con los workflows.
Se regeneran con `STORE_SCREENSHOTS=1 flutter test test/store_screenshots_test.dart`
y `python3 tool/make_play_graphics.py`.
