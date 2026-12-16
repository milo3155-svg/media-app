# Contexto del Proyecto: Apex VIP / Apex Music (Centro Multimedia)

## 1. Perfil y forma de trabajo
- **Usuario:** Sin conocimientos de programación.
- **Dispositivo principal:** Trabajo principalmente desde móvil (Google Pixel 10 Pro) y ocasionalmente en laptop para subir Releases.
- **Instrucciones para la IA:** Dar indicaciones paso a paso (un solo paso a la vez), con verificaciones claras antes de avanzar al siguiente paso.

## 2. Descripción de la App y Modelo de Negocio
- **App:** Centro Multimedia en Flutter (Android) conectado a un servidor local **Jellyfin** y extracción de audio de YouTube.
- **Control de acceso ("Mesa de Control"):** Los usuarios acceden mediante **Tokens** vinculados a su Android ID, autorizados manualmente tras recibir pago por WhatsApp (sin pagos automatizados dentro de la app).
- **Funciones clave activas y verificadas:**
  - Validación de token, bloqueo/reactivación remota de permisos desde Mesa de Control y días restantes en Ajustes.
  - Aviso automático de "Nueva versión disponible" en Ajustes (compara la versión local contra Firestore).
  - Personalización de color de tema, compartir app por enlace/QR y Centro de Ayuda.
  - Buzón **"Enviar comentarios"** en Ajustes (guarda reportes/sugerencias directo en Firestore).
  - Reproducción de audio en primer y segundo plano con controles en notificación/pantalla de bloqueo (`AudioServiceActivity`), avance automático y cambio de red (Wi‑Fi a datos móviles).
  - Descargas offline y reproducción en modo avión.

## 3. Arquitectura de Audio y Compilación (Android)
- **Entorno Gradle:** Android Gradle Plugin (AGP) `8.8.2`, Kotlin Gradle Plugin `2.5.0`.
- **Dependencias nativas (`android/app/build.gradle`):**
  - `com.github.TeamNewPipe:NewPipeExtractor:dev-SNAPSHOT` con exclusión explícita de `com.google.protobuf:protobuf-javalite` para evitar conflictos y cierres al inicializar Firebase.
  - `com.squareup.okhttp3:okhttp:4.12.0`
  - `coreLibraryDesugaring 'com.android.tools:desugar_jdk_libs_nio:2.0.4'`
- **Puente nativo (`android/app/src/main/kotlin/com/example/media_app/MainActivity.kt`):**
  - Extiende `AudioServiceActivity`.
  - Expone el `MethodChannel` **`com.example.media_app/newpipe`** con el método **`getAudioUrl`** (recibe `videoId`).
  - Extrae streams con `NewPipeExtractor` y respaldo automático: `audioStreams` (mayor bitrate) → `videoStreams` → `hlsUrl`.
- **Descargas (`DownloadService`):**
  - Migrado de `youtube_explode_dart` al canal nativo `com.example.media_app/newpipe` (`getAudioUrl`).
  - Guarda archivos en `offline_audio/` (`.m4a` o `.webm`) y metadatos en Hive (`downloads`).

## 4. Infraestructura y Repositorio
- **Repositorio GitHub:** `milo3155-svg/media-app` (rama principal: `main`).
- **Compilación (CI/CD):** GitHub Actions compila y firma automáticamente el APK de Android (usando keystore en base64 en Secrets) cada vez que se hace commit en `main`. El archivo generado se descarga desde `Actions` > `Artifacts` > `Apex-VIP-App` (`app-release.apk`).
- **Distribución de APK:** GitHub Releases. El archivo siempre se renombra a **`Apex.VIP.apk`** antes de subirlo al Release.
- **Portal de descarga web:** GitHub Pages servido desde `docs/index.html`.
- **Base de datos:** Firebase Cloud Firestore (Proyecto: **The Apex**, base de datos `(default)`).

## 5. Estado Actual y Pendientes de Liberación
- **Última versión publicada:** `1.1.1` (`1.1.1+3`), Tag `v1.1.1`.
- **Enlace de descarga actual en `docs/index.html`:**
  `https://github.com/milo3155-svg/media-app/releases/download/v1.1.1/Apex.VIP.apk`
- **Pendiente inmediato (próxima liberación):**
  1. Subir versión en `pubspec.yaml` (incrementar número después del `+`) y en `lib/screens/token_gate_screen.dart` (`appCurrentVersion`).
  2. Compilar el APK final, renombrarlo a `Apex.VIP.apk` y subirlo a un nuevo GitHub Release.
  3. Actualizar el enlace de descarga en `docs/index.html` (y QR si aplica).
  4. Actualizar el campo `version` en Firestore (`config` > `app`) para notificar la actualización a usuarios actuales.

## 6. Archivos clave para actualizaciones
1. `lib/screens/token_gate_screen.dart` (línea 9):
   - Contiene `const String appCurrentVersion = '1.1.1';` (controla si aparece el aviso de actualización en la app).
2. `pubspec.yaml`:
   - Contiene `version: 1.1.1+3` (siempre incrementar el número después del `+` para que Android permita instalar encima sin borrar datos ni el token).
3. `docs/index.html` (línea 93):
   - Contiene el enlace directo al APK del último Release en el botón de descarga.

## 7. Estructura y Reglas de Firestore
### Colecciones:
- **`tokens`**: Documentos con los tokens de clientes y su estado/vigencia.
- **`config` > documento `app`**:
  - `version` (string): `"1.1.1"` (versión más reciente publicada; si es distinta a `appCurrentVersion` en la app, muestra el banner de actualización).
  - `updateUrl` (string): URL del portal de descarga.
  - `whatsapp` (string): Número de contacto para soporte/pagos.
- **`comentarios`**: Recibe los mensajes enviados desde la app con los campos: `fecha` (timestamp), `mensaje` (string), `tipo` (string), `token` (string), `version` (string).

### Reglas de seguridad activas:
```javascript
rules_version = '2';
service cloud.firestore {
  match /databases/{database}/documents {
    match /tokens/{tokenId} {
      allow read, update: if true;
      allow create, delete: if true;
    }
    match /config/{docId} {
      allow read: if true;
      allow write: if true;
    }
    match /comentarios/{commentId} {
      allow create: if true;
      allow read, update, delete: if false;
    }
    match /{document=**} {
      allow read, write: if false;
    }
  }
}
# Contexto del Proyecto: Apex VIP / Apex Music (Centro Multimedia)

## 1. Perfil y forma de trabajo
- **Usuario:** Sin conocimientos de programación.
- **Dispositivo principal:** Trabajo principalmente desde móvil (Google Pixel 10 Pro) y ocasionalmente en laptop para subir Releases.
- **Instrucciones para la IA:** Dar indicaciones paso a paso (un solo paso a la vez), con verificaciones claras antes de avanzar al siguiente paso.

## 2. Descripción de la App y Modelo de Negocio
- **App:** Centro Multimedia en Flutter (Android) conectado a un servidor local **Jellyfin** y extracción de audio de YouTube.
- **Control de acceso ("Mesa de Control"):** Los usuarios acceden mediante **Tokens** vinculados a su Android ID, autorizados manualmente tras recibir pago por WhatsApp (sin pagos automatizados dentro de la app).
- **Funciones clave activas y verificadas:**
  - Validación de token, bloqueo/reactivación remota de permisos desde Mesa de Control y días restantes en Ajustes.
  - Aviso automático de "Nueva versión disponible" en Ajustes (compara la versión local contra Firestore).
  - Personalización de color de tema, compartir app por enlace/QR y Centro de Ayuda.
  - Buzón **"Enviar comentarios"** en Ajustes (guarda reportes/sugerencias directo en Firestore).
  - Reproducción de audio en primer y segundo plano con controles en notificación/pantalla de bloqueo (`AudioServiceActivity`), avance automático y cambio de red (Wi‑Fi a datos móviles).
  - Descargas offline y reproducción en modo avión.

## 3. Arquitectura de Audio y Compilación (Android)
- **Entorno Gradle:** Android Gradle Plugin (AGP) `8.8.2`, Kotlin Gradle Plugin `2.5.0`.
- **Dependencias nativas (`android/app/build.gradle`):**
  - `com.github.TeamNewPipe:NewPipeExtractor:dev-SNAPSHOT` con exclusión explícita de `com.google.protobuf:protobuf-javalite` para evitar conflictos con Firebase.
  - `com.squareup.okhttp3:okhttp:4.12.0`
  - `coreLibraryDesugaring 'com.android.tools:desugar_jdk_libs_nio:2.0.4'`
- **Puente nativo (`android/app/src/main/kotlin/com/example/media_app/MainActivity.kt`):**
  - Extiende `AudioServiceActivity`.
  - Expone el `MethodChannel` **`com.example.media_app/newpipe`** con el método **`getAudioUrl`** (recibe `videoId`).
  - Extrae streams con `NewPipeExtractor` y respaldo automático: `audioStreams` (mayor bitrate) → `videoStreams` → `hlsUrl`.
- **Descargas (`DownloadService`):**
  - Migrado de `youtube_explode_dart` al canal nativo `com.example.media_app/newpipe` (`getAudioUrl`).
  - Guarda archivos en `offline_audio/` (`.m4a` o `.webm`) y metadatos en Hive (`downloads`).

## 4. Infraestructura y Repositorio
- **Repositorio GitHub:** `milo3155-svg/media-app` (rama principal: `main`).
- **Compilación (CI/CD):** GitHub Actions compila y firma automáticamente el APK de Android (usando keystore en base64 en Secrets) cada vez que se hace commit en `main`. El archivo generado se descarga desde `Actions` > `Artifacts` > `Apex-VIP-App` (`app-release.apk`).
- **Distribución de APK:** GitHub Releases. El archivo siempre se renombra a **`Apex.VIP.apk`** antes de subirlo al Release.
- **Portal de descarga web:** GitHub Pages servido desde `docs/index.html` (`https://milo3155-svg.github.io/media-app/`).
- **Base de datos:** Firebase Cloud Firestore (Proyecto: **The Apex**, base de datos `(default)`).

## 5. Estado Actual (Última liberación)
- **Versión actual:** `1.1.2`
- **Build number (`pubspec.yaml`):** `1.1.2+4`
- **Tag en GitHub Releases:** `v1.1.2` (marcado como `Latest` con `Apex.VIP.apk` actualizado).
- **Enlace de descarga en `docs/index.html`:**
  `https://github.com/milo3155-svg/media-app/releases/latest/download/Apex.VIP.apk`
  *(Apunta automáticamente al último Release; no requiere editar `docs/index.html` ni el QR en futuras versiones).*

## 6. Archivos clave para futuras actualizaciones
1. `pubspec.yaml` (línea 4):
   - Contiene `version: 1.1.2+4` (siempre incrementar el número después del `+` para que Android permita instalar encima sin borrar datos ni el token).
2. `lib/screens/token_gate_screen.dart` (línea 9):
   - Contiene `const String appCurrentVersion = '1.1.2';` (controla si aparece el aviso de actualización en la app).
3. `docs/index.html`:
   - Usa `releases/latest/download/Apex.VIP.apk` (actualización automática al publicar un nuevo Release con `Apex.VIP.apk`).

## 7. Estructura y Reglas de Firestore
### Colecciones:
- **`tokens`**: Documentos con los tokens de clientes y su estado/vigencia.
- **`config` > documento `app`**:
  - `version` (string): `"1.1.2"` (versión más reciente publicada; si es distinta a `appCurrentVersion` en la app, muestra el banner de actualización).
  - `updateUrl` (string): URL del portal de descarga (`https://milo3155-svg.github.io/media-app/`).
  - `whatsapp` (string): Número de contacto para soporte/pagos.
- **`comentarios`**: Recibe los mensajes enviados desde la app con los campos: `fecha` (timestamp), `mensaje` (string), `tipo` (string), `token` (string), `version` (string).

### Reglas de seguridad activas:
```javascript
rules_version = '2';
service cloud.firestore {
  match /databases/{database}/documents {
    match /tokens/{tokenId} {
      allow read, update: if true;
      allow create, delete: if true;
    }
    match /config/{docId} {
      allow read: if true;
      allow write: if true;
    }
    match /comentarios/{commentId} {
      allow create: if true;
      allow read, update, delete: if false;
    }
    match /{document=**} {
      allow read, write: if false;
    }
  }
}
