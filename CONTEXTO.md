# Contexto del Proyecto: Apex VIP (Centro Multimedia)

## 1. Perfil y forma de trabajo
- **Usuario:** Sin conocimientos de programación.
- **Dispositivo principal:** Trabajo principalmente desde móvil (Google Pixel 10 Pro) y ocasionalmente en laptop para subir Releases.
- **Instrucciones para la IA:** Dar indicaciones paso a paso (un solo paso a la vez), con verificaciones claras antes de avanzar al siguiente paso.

## 2. Descripción de la App y Modelo de Negocio
- **App:** Centro Multimedia en Flutter (Android) conectado a un servidor local **Jellyfin**.
- **Control de acceso ("Mesa de Control"):** Los usuarios acceden mediante **Tokens** vinculados a su Android ID, autorizados manualmente tras recibir pago por WhatsApp (sin pagos automatizados dentro de la app).
- **Funciones clave activas:**
  - Validación de token y días restantes en pantalla de Ajustes.
  - Aviso automático de "Nueva versión disponible" en Ajustes (compara la versión local contra Firestore).
  - Personalización de color de tema, compartir app por enlace/QR y Centro de Ayuda.
  - Buzón **"Enviar comentarios"** en Ajustes (guarda reportes/sugerencias directo en Firestore).

## 3. Infraestructura y Repositorio
- **Repositorio GitHub:** `milo3155-svg/media-app` (rama principal: `main`).
- **Compilación (CI/CD):** GitHub Actions compila y firma automáticamente el APK de Android (usando keystore en base64 en Secrets) cada vez que se hace commit en `main`. El archivo generado se descarga desde `Actions` > `Artifacts` > `Apex-VIP-App` (`app-release.apk`).
- **Distribución de APK:** GitHub Releases. El archivo siempre se renombra a **`Apex.VIP.apk`** antes de subirlo al Release.
- **Portal de descarga web:** GitHub Pages servido desde `docs/index.html`.
- **Base de datos:** Firebase Cloud Firestore (Proyecto: **The Apex**, base de datos `(default)`).

## 4. Estado Actual (Última liberación)
- **Versión actual:** `1.1.1`
- **Build number (pubspec):** `1.1.1+3`
- **Tag en GitHub Releases:** `v1.1.1`
- **Enlace de descarga actual en `docs/index.html`:**
  `https://github.com/milo3155-svg/media-app/releases/download/v1.1.1/Apex.VIP.apk`

## 5. Archivos clave para actualizaciones
1. `lib/screens/token_gate_screen.dart` (línea 9):
   - Contiene `const String appCurrentVersion = '1.1.1';` (controla si aparece el aviso de actualización en la app).
2. `pubspec.yaml`:
   - Contiene `version: 1.1.1+3` (siempre incrementar el número después del `+` para que Android permita instalar encima sin borrar datos ni el token).
3. `docs/index.html` (línea 93):
   - Contiene el enlace directo al APK del último Release en el botón de descarga.

## 6. Estructura y Reglas de Firestore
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
