# CONTEXTO DEL PROYECTO — media-app (Apex VIP)

## 1. Arquitectura y Entorno
* **App cliente:** `media-app` (Flutter, compilación vía GitHub Actions con `flutter build apk --release`).
* **Firma y CI/CD:** Keystore `apex-release.jks` convertido a Base64 en el secreto `KEYSTORE_BASE64` de GitHub Actions. Si cambia el certificado de firma respecto a una versión previa instalada, se debe desinstalar antes de instalar el nuevo APK.
* **Panel administrador:** `the-apex-admin` (Mesa de Control).
* **Base de datos en tiempo real:** Firebase / Cloud Firestore.
  * Colección: `tokens` (documentos por ID numérico, ej. `9414`).
  * Campos verificados: `musica` (bool), `creado` (Timestamp), `dias` (int).
* **Almacenamiento local:** Hive (cajas: `auth`, `favorites`, `history`).
* **Flujo de trabajo:** Edición directa en GitHub y compilación en la nube (dar siempre ruta exacta, nombre de archivo y líneas; evitar tecnicismos innecesarios y explicar cada paso de forma directa).

## 2. Archivos Clave Verificados
* `android/app/build.gradle`: Incluye `id "com.google.gms.google-services"` en el bloque `plugins`.
* `lib/main.dart`: Inicializa `Firebase.initializeApp()`, `Hive.initFlutter()`, abre cajas `auth`, `favorites`, `history` y expone `audioHandler`.
* `lib/screens/token_gate_screen.dart`:
  * Normaliza tokens (`TKN-XXXX` o `XXXX`).
  * Valida existencia, permiso `musica == true` y expiración (`creado` + `dias`).
  * Escucha cambios en tiempo real mediante `StreamSubscription? _tokenSub` y `StreamBuilder`.
  * Ejecuta `_logoutToken(reason)` llamando a `await audioHandler.stop()`, borrando token de Hive y expulsando a la pantalla de acceso restringido.
* `lib/services/audio_handler.dart`: Incluye `@override Future<void> stop()` para cortar el audio al instante cuando se revoca el acceso o se apaga `musica`.
* `docs/index.html` (GitHub Pages): Página web pública para enlaces/QR de invitación, lectura de código de referido en URL, descarga del APK, contacto de activación y Términos y Condiciones.

## 3. Estado Verificado
* Compilación del APK en verde en GitHub Actions y descarga verificada desde `Artifacts`.
* Instalación limpia verificada en dispositivo tras desinstalar versión previa con firma distinta.
* Conexión Firebase/Firestore operativa (`FirebaseOptions` resuelto).
* Validación de acceso por token al iniciar la app y Kill Switch en tiempo real funcionando al desactivar `musica` o revocar el token.
* Funciones principales probadas en uso real: reproducción, segundo plano, radio, favoritos, historial, cola, temporizador y cambio de color.

## 4. Pendientes Activos y Próximos Pasos
1. **Página de destino para QR y enlaces:** Publicar `docs/index.html` en GitHub Pages para eliminar los errores 404 al abrir enlaces o escanear QR.
2. **Limpieza de marca:** Reemplazar todas las apariciones residuales de "Spotify" / "Apex VIP" por el nombre definitivo de la app.
3. **Navegación y legales:** Eliminar el elemento `Ajustes` duplicado en el menú lateral y exponer los Términos y Condiciones de forma accesible (en la app y/o en la web).
4. **Línea para Mesa de Control:** Conseguir un número telefónico adicional (eSIM o línea dedicada) para separar la atención de clientes, pagos manuales y activación de tokens por WhatsApp de la línea personal (registrar número, operador y fecha al obtenerlo).

5. 1. **User Intent**: Finalizar y lanzar el APK "Apex VIP" (v1.1.0), corrigiendo el 404 del QR y enlace de compartir en Ajustes.
2. **Key Information**:
   - Repositorio / ruta web: `https://milo3155-svg.github.io/media-app/` (con código de referido activo de ejemplo `TKN-5928`).
   - Archivos clave: `lib/screens/token_gate_screen.dart` y `lib/main.dart`.
   - Workflow de compilación: `Compilador Apex (Android)` (también corre `pages build and deployment` en `main`).
3. **Progress**:
   - `token_gate_screen.dart` limpio con versión `1.1.0`, `remoteVersionNotifier` y `updateUrlNotifier` apuntando a `https://milo3155-svg.github.io/media-app/`.
   - Errores de llaves y `Drawer` en `lib/main.dart` resueltos; `Compilador Apex (Android)` compiló en verde.
   - Validado en teléfono: Términos y Condiciones abren en la web y la reproducción de pista descargada funciona en modo avión.
4. **Active Context**: Pendiente ubicar y unificar la URL del QR y del botón de compartir en Ajustes hacia `https://milo3155-svg.github.io/media-app/` para eliminar el 404 y volver a compilar el APK.
