# Publicar QuantumGuard en Google Play

Artefactos listos (build de release firmados con el keystore de upload):

| Artefacto | Ruta | Uso |
|---|---|---|
| AAB | `build/app/outputs/bundle/release/app-release.aab` (53,3 MB) | **Subir a Play** (obligatorio) |
| APK | `build/app/outputs/flutter-apk/app-release.apk` (54,8 MB) | Pruebas/sideloading |
| Icono store 512 px | `play-store-icon.png` | Gráfico de la listing |
| Keystore | `android/app/upload-keystore.jks` + `android/keystore.properties` (600, gitignored) | **Custodiar a largo plazo** — sin él no puedes actualizar la app |

Datos clave:
- Application ID: `io.postcuantica.quantumguard`
- versionCode: `1`, versionName: `1.0.0` (en `pubspec.yaml`; subir `1.0.0+2` para la 2ª versión)
- minSdk 23 (Android 6.0+), targetSdk 36

## 1. Cuenta de desarrollador (una vez)

1. Crea la cuenta en https://play.console.google.com — cuota única de **25 USD**.
2. Verificación de identidad (nombre real, dirección, teléfono).
3. El Application ID `io.postcuantica.quantumguard` se reserva automáticamente al crear la app; **no puede usarse por otra app nunca** — resérvalo desde el primer día aunque publiques meses después.

## 2. Crear la app

1. Play Console → **Crear aplicación** → nombre "QuantumGuard", idioma English (ES), tipo App, Gratis.
2. **Contenido** → completar la ficha (obligatorio para publicar):
   - Título (30): `QuantumGuard`
   - Breve (80): `Firma y verifica documentos con criptografía post-cuántica NIST`
   - Descripción (4000): describir el flujo (subir documento → firma ML-DSA/SLH-DSA → bundle ZIP verificable → KEM).
   - Gráfico principal: `play-store-icon.png` (512×512).
   - Capturas: mínimo 1 de teléfono (1080×1920 recomendado). Captúralas de la app en un dispositivo/emulador.
   - Política de privacidad: **obligatoria** — usa la URL del sitio (p. ej. `https://postcuantica.io/privacidad`) y describe: qué datos se recogen (email, nombre, documentos subidos a `app.postcuantica.io`), que no hay analytics de terceros, contacto DSG.
3. **Contenido** → Programa de clasificación (content rating): formulario IARC → app sin rating (0–3).
4. **Contenido** → Contacto: email de soporte, sitio web.
5. **Datos de seguridad** (Data safety): formulario de datos — email, nombre, archivos subidos por el usuario; "no recopilamos ni compartimos nada más"; cifrado en tránsito (TLS) y en reposo.
6. **Contenido** → Declaración de uso de ADs: "No hay anuncios".

## 3. Subir la build

1. **Producción** → Crear versión (o **Rastreo interno/Cerrado/Abierto** antes).
2. Subir el **AAB** (`app-release.aab`). Play lo verifica (firma, tamaño, targetSdk).
   - Nota: la firma del AAB debe coincidir con la de futuras actualizaciones → siempre el mismo `upload-keystore.jks`.
3. Release notes (300): `Versión inicial. Firma post-cuántica de documentos (ML-DSA, SLH-DSA), verificación de integridad y KEM (ML-KEM).`
4. **Promover** → elegir rastreo. Recomendado:
   - **Interno**: 14 días de prueba (invita hasta 100 emails, sin revisión de contenido para este rastreo — solo revisión de la build).
   - **Cerrado**: beta con lista de testers (con revisión de Play).
   - **Abierto**: producción.
5. Para producción: Play revisa (24 h – varios días) → **Publicar**.

## 4. Pruebas antes de producción

- APK en un dispositivo físico: `adb install build/app/outputs/flutter-apk/app-release.apk`
- Checklist: login/registro, subir + firmar PDF/DOCX/TXT (<10 MB), descarga del bundle ZIP, verificación de firma (bundle y manual), KEM, perfil, logout.
- La app apunta a `https://app.postcuantica.io/api` por defecto (`AppConfig.apiBaseUrl`); si el backend de prod cambia de URL, rebuild con `--dart-define=API_BASE_URL=...`.

## 5. Después de publicar

- **Métricas y crash**: Play Console → **Producción** → Métricas (crash rate, ANR).
- **Reviews**: responder en el panel de valoraciones.
- **Actualizaciones**: bump de `versionCode` en `pubspec.yaml` (`1.0.0+2`) → `flutter build appbundle --release` → subir nuevo AAB.
- **Keystore**: copia de seguridad offline (doble copia). Si se pierde, la app queda bloqueada para siempre.

## Builds (resumen de comandos)

```bash
export JAVA_HOME=/opt/homebrew/opt/openjdk@21
export ANDROID_HOME=$HOME/Library/Android/sdk
flutter build apk --release        # → build/app/outputs/flutter-apk/app-release.apk
flutter build appbundle --release  # → build/app/outputs/bundle/release/app-release.aab
```
