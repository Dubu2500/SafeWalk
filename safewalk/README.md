# SafeWalk

Aplicación Flutter de acompañamiento durante trayectos: el usuario elige un destino, sigue una ruta a pie en el mapa y puede compartir su ubicación en vivo con un contacto de confianza mientras dura el trayecto.

## Requisitos

- **Flutter 3.47.0 o superior** (incluye Dart 3.13). Son las versiones mínimas que fija `pubspec.lock`. Comprueba la tuya con `flutter --version`.
- **Plataformas admitidas: Android e iOS.** SafeWalk es solo para celular; web y escritorio no están configurados en Firebase y no se admiten.
  - Android: Android Studio con un emulador o un teléfono con depuración USB. El emulador necesita Google Play Services para el inicio de sesión con Google.
  - iOS: una Mac con Xcode; el proyecto pide iOS 15.0 o superior.
- Acceso al proyecto de Firebase `safewalk-fb1e9` (ver abajo).
- Una clave propia de OpenRouteService para buscar destinos y calcular rutas (ver abajo).

## Configurar Firebase

La app ya contiene la configuración del proyecto `safewalk-fb1e9` para Android e iOS (`lib/firebase_options.dart` y `android/app/google-services.json`). Para probarla contra el servicio real:

1. En Firebase Console, habilitar Authentication → Email/Password (y Google si se utilizará ese proveedor).
2. Crear la base **Cloud Firestore**, con ID `(default)`, si todavía no existe. Elegir la región del equipo. Usar modo producción.
3. Publicar el contenido de `firestore.rules` en Firestore → Reglas. También se puede hacer con Firebase CLI y una cuenta con acceso al proyecto (Firebase Console → Configuración del proyecto → Usuarios y permisos). Instalar la CLI e iniciar sesión una sola vez (requiere Node.js):

   ```bash
   npm install -g firebase-tools
   firebase login
   ```

   Después, desde esta carpeta:

   ```bash
   firebase deploy --only firestore:rules --project safewalk-fb1e9
   ```

No hay credenciales administrativas ni reglas públicas en el repositorio. La creación de la base y la publicación de reglas requieren acceso al proyecto Firebase; no se realizan al iniciar la app.

Google en Android requiere las huellas SHA de la aplicación registradas en Firebase. Obtén la huella de depuración con `cd android && ./gradlew signingReport` y agrégala en Configuración del proyecto → Tus apps → Android.

## Configurar ORS_API_KEY (rutas y búsqueda de lugares)

La búsqueda de destinos y el cálculo de rutas a pie usan OpenRouteService (`api.heigit.org`). La app **inicia y funciona sin clave**: el inicio de sesión, el perfil, los contactos y los destinos guardados no la necesitan. Si falta la clave, al buscar un lugar o abrir un trayecto aparece un mensaje que explica cómo configurarla.

### 1. Obtener la clave

1. Crear una cuenta gratuita en [openrouteservice.org](https://openrouteservice.org/) (**Sign up**). Incluye una clave Standard gratuita.
2. Activar la cuenta con el correo que llega (revisar spam).
3. Entrar al **Dashboard** y copiar la clave (API key / token).

### 2. Crear `config.local.json`

Desde la carpeta `safewalk/` (donde está `pubspec.yaml`), copiar el archivo de ejemplo:

```bash
cp config.example.json config.local.json
```

En Windows (PowerShell): `Copy-Item config.example.json config.local.json`.

Escribir la clave en `config.local.json`:

```json
{
  "ORS_API_KEY": "TU_CLAVE_DE_OPENROUTESERVICE",
  "TRACKING_BASE_URL": "https://safewalk-fb1e9.web.app"
}
```

- `config.example.json` sí está en Git y siempre debe quedarse con la clave vacía.
- `config.local.json` está en `.gitignore`: **nunca** se sube al repositorio. No pegues la clave real en el README, en issues ni en el chat del equipo.
- `TRACKING_BASE_URL` es opcional; si se omite se usa `https://safewalk-fb1e9.web.app`.
- Las claves incluidas en una app móvil se pueden extraer de su binario; usa una clave propia de desarrollo y revisa sus cuotas en el Dashboard.

### 3. Ejecutar la app

Desde la carpeta `safewalk/`:

```bash
flutter pub get
flutter run --dart-define-from-file=config.local.json
```

Con varios dispositivos conectados, elegir uno con `flutter devices` y agregar `-d <id>`.

Sin `--dart-define-from-file` la app también inicia, pero sin clave: la búsqueda y las rutas mostrarán el mensaje de configuración. Es lo que pasa al usar el botón Run del IDE sin la configuración del paso 4.

`--dart-define-from-file` también acepta un archivo `.env` (una línea `ORS_API_KEY=TU_CLAVE`). El proyecto usa `config.local.json` porque ya está en `.gitignore` y en la configuración del IDE; si alguien prefiere `.env`, debe agregarlo a `.gitignore` antes de crearlo. No se usa `flutter_dotenv`: empaqueta el archivo dentro de la app y no la hace más segura.

**Ubicación en el emulador de Android:** el emulador inicia en California, así que una ruta hacia Guadalajara mide miles de kilómetros. Antes de iniciar un trayecto, abrir **⋯ (Extended controls) → Location**, buscar un punto cercano al destino y tocar **Set location**.

### 4. Ejecutar desde el IDE con la misma configuración

**VS Code:** crear `.vscode/launch.json` en la carpeta que abras. Si abres la raíz del repositorio, `cwd` debe ser `safewalk`; si abres directamente `safewalk/`, quitar `cwd`.

```json
{
  "version": "0.2.0",
  "configurations": [
    {
      "name": "SafeWalk",
      "request": "launch",
      "type": "dart",
      "cwd": "safewalk",
      "toolArgs": ["--dart-define-from-file=config.local.json"]
    }
  ]
}
```

**Android Studio:** Run → Edit Configurations… → configuración `main.dart` → en **Additional run args** escribir `--dart-define-from-file=config.local.json`.

### 5. Cambiar la clave

La clave se incrusta al compilar. **Hot reload y hot restart no la actualizan.** Después de editar `config.local.json`, detén la app por completo (Stop, o `q` en la terminal) y vuelve a ejecutar el comando de arriba.

### Mensajes de error de rutas

Las peticiones a OpenRouteService pasan por `lib/services/ors_client.dart`, que convierte cada falla en un mensaje para el usuario y nunca inventa rutas ni distancias:

| Situación | Lo que ve el usuario |
| --- | --- |
| Falta `ORS_API_KEY` | Cómo crear `config.local.json` y volver a ejecutar (no se hace la petición) |
| Clave inválida (401/403) | Revisar `ORS_API_KEY` en `config.local.json` |
| Límite de consultas (429) | Esperar unos minutos |
| Sin internet | Revisar la conexión |
| Sin respuesta en 20 s | El servicio tardó demasiado; reintentar |
| Ruta o lugar no encontrado / respuesta vacía | No se encontró ruta o lugar; probar otro |
| Error del servidor (5xx) o respuesta inesperada | Intentar más tarde |

En el trayecto, el mensaje se muestra con un botón **Reintentar**. Obtener la ubicación GPS también tiene un límite de 20 segundos para que la carga no se quede indefinidamente.

## Verificación automática

Desde la carpeta `safewalk/`:

```bash
flutter analyze --no-fatal-infos
flutter test
```

Las pruebas no necesitan Firebase ni la clave de OpenRouteService: usan Firestore/Auth simulados y un cliente HTTP simulado.

## Datos y Provider

- `UserProvider`: autenticación por correo/contraseña y Google, registro y cierre de sesión. Al registrar se crea el perfil en Firestore; nunca se guardan contraseñas en la base de datos.
- `AccountRepository`: lectura/escritura de Firestore y transacciones para crear el perfil sin sobrescribir sus datos y para mantener el contacto principal consistente al eliminarlo.
- `AccountProvider`: escucha la sesión y las colecciones del usuario, publica perfil, contactos, destinos, preferencias y número real de trayectos completados. Cancela suscripciones y limpia el estado al cambiar de cuenta o cerrar sesión.
- `AccountGate`: protege las pantallas y muestra carga, errores, reintento o login según corresponda.
- Home, Drawer, Perfil, Ajustes y Trayecto consumen los mismos datos. La edición del nombre en Perfil se refleja en las demás pantallas. El correo es de solo lectura y corresponde a la identidad de Firebase Auth.
- Los perfiles de cuentas de Auth ya existentes se crean al iniciar sesión, usando su nombre, correo y fecha de creación reales. No se precargan contactos ni destinos ficticios.
- Home y Contactos permiten deslizar hacia abajo para recargar desde el servidor. Las actualizaciones también llegan mediante listeners en tiempo real.

Estructura de los datos privados:

```text
users/{uid}
  name, email, phone, city, createdAt, updatedAt, primaryContactId
  preferences: { darkMode, notifications, journeyReminders }
  contacts/{contactId}: name, relationship, phone
  destinations/{destinationId}: title, address
  trips/{tripId}: destination, status, arrived, startedAt, endedAt
```

Las reglas restringen los datos al usuario autenticado dueño de cada ruta y validan los campos que se escriben. No se requieren índices compuestos.

## CRUD de contactos

Desde Home → Contacto de confianza o Drawer → Contactos:

- **Crear:** Agregar → nombre, relación y teléfono → Guardar.
- **Leer:** lista proveniente de Firestore, con estado vacío para cuentas nuevas.
- **Actualizar:** menú de cada contacto → Editar → Guardar.
- **Eliminar:** menú → Eliminar → confirmar. Si era el principal, se borra también esa selección en una transacción.
- **Principal:** tocar la estrella. Home, Ajustes y Trayecto reflejan la selección.

Home permite guardar destinos con nombre y dirección reales. Las preferencias se guardan por usuario; activar el interruptor no implementa aún el envío de notificaciones.

## Pruebas manuales

Las pruebas con Firestore/Auth simulados cubren creación y conservación de perfiles, CRUD, selección/eliminación del principal, actualizaciones del proveedor, limpieza de sesión, destinos y estadísticas. No sustituyen la prueba de integración con Firebase ni validan las reglas del servidor.

Prueba manual con Firebase configurado:

1. Registrar una cuenta y verificar `users/{uid}` en la consola.
2. Crear y editar un contacto; elegirlo como principal y comprobarlo en Home/Ajustes.
3. Reiniciar la app: verificar que perfil, preferencias y contactos se conservan.
4. Editar el perfil y comprobar el nombre en Home/Drawer.
5. Agregar un destino y recargar desde Home y Contactos.
6. Eliminar el principal: no debe quedar seleccionado en ninguna pantalla.
7. Iniciar sesión con otra cuenta: no debe mostrar los datos de la anterior.
8. Comprobar en el simulador de reglas de Firebase que una cuenta no puede acceder a `users/{otroUid}` ni sus subcolecciones, y que un usuario sin sesión tampoco puede hacerlo.

## Seguimiento compartido y alertas

La app incluye un visor web en `tracking/` para compartir el trayecto desde la app:

1. Iniciar el trayecto y esperar la ubicación GPS.
2. Tocar **Compartir viaje**, aceptar la explicación y enviar el enlace al contacto.
3. El contacto abre el enlace en el navegador y lo mantiene abierto. Puede activar el sonido de alertas.
4. Cada nueva lectura GPS (10 metros, con un máximo de una subida cada 5 segundos) actualiza el mismo documento; el visor lo escucha en tiempo real. Si no hay datos nuevos, muestra la antigüedad de la última posición.
5. Al detectar un desvío (3 lecturas seguidas a más de 50 m de la ruta), la app presenta una cuenta regresiva real de 20 segundos. **Sí, estoy bien** la cancela; **Necesito ayuda** o el vencimiento publican una alerta en el enlace, además de ofrecer SMS/llamada manual.
6. **Detener ubicación compartida** revoca el enlace. Finalizar o salir del trayecto detiene las actualizaciones y bloquea la lectura de la sesión terminada. Cada enlace caduca en un máximo de 4 horas.

El enlace es una credencial temporal: cualquier persona que lo reciba puede leer la ubicación mientras esté activo. Usa un identificador aleatorio de 256 bits en el fragmento de la URL. No permite listar sesiones ni contiene teléfono, correo o nombre del contacto. Las colecciones privadas `users/{uid}` siguen restringidas a su propietario.

**Finalizar SafeWalk** guarda el trayecto en `users/{uid}/trips` y espera como máximo 10 segundos la confirmación del servidor. Si no llega a tiempo, la app regresa a Home y avisa que el trayecto quedó guardado en el teléfono; Firestore lo sube cuando hay conexión. Si Firestore lo rechaza (por ejemplo, reglas sin publicar), muestra el error y permite reintentar.

En modo depuración (`flutter run` normal) aparece el botón **Simular fuera de ruta** para probar la alerta sin caminar; no aparece en compilaciones `--release`.

### Publicar el visor

Compartir el viaje necesita que las reglas de `firestore.rules` (colección `liveTrips`) y el visor de `tracking/` estén publicados. Si no lo están, al tocar **Compartir viaje** aparece *"No se pudo compartir. Revisa la configuración de Firebase Hosting y las reglas."* Para publicarlos:

1. Habilitar Firebase Hosting estático en el proyecto `safewalk-fb1e9`. No requiere App Hosting ni Cloud Functions.
2. Si el proyecto no tiene una app Web, registrarla en Configuración del proyecto; el visor usa `/__/firebase/init.json`, provisto por Hosting.
3. Con Firebase CLI (ver **Configurar Firebase**) y una cuenta autorizada, desde esta carpeta:

   ```bash
   firebase deploy --only firestore:rules,hosting --project safewalk-fb1e9
   ```

4. Comprobar `https://safewalk-fb1e9.web.app/track`. Sin fragmento debe indicar que el enlace no es válido.
5. Si se usa otro dominio, ajustar `TRACKING_BASE_URL` en `config.local.json`, detener la app y volver a ejecutarla.

El visor usa Firestore `onSnapshot` y los SDK oficiales de Firebase. La solución utiliza servicios con cuotas gratuitas de Spark. La lectura de ubicaciones mediante enlaces es una ampliación explícita del acceso: revisar las nuevas reglas antes de publicarlas.

### Recordatorios y alcance

**Recordatorios** ahora activa un aviso dentro de la app cada 10 minutos durante el trayecto. Su acción **Avisar** abre un SMS para confirmar al contacto que sigues en camino. Se cancela al desactivar la preferencia o terminar/salir del trayecto. El SMS requiere confirmación en la app del teléfono.

Esta implementación funciona con el trayecto abierto y el visor del contacto abierto. No garantiza ejecución con la app cerrada o suspendida, ni envía SMS/push automáticamente en segundo plano. El código FCM existente permite recibir notificaciones, pero enviar push desde un servidor es una integración distinta. Ningún mensaje de ayuda se envía automáticamente al número de teléfono: la alerta automática se publica en el enlace que el usuario decidió compartir.

Prueba de integración pendiente de credenciales y despliegue: usar dos dispositivos, compartir el enlace, caminar, comprobar cambios, simular un desvío y esperar los 20 segundos, responder antes del vencimiento en otra prueba, revocar el enlace, finalizar el trayecto y comprobar que ya no puede leerse. Probar también permisos denegados, pérdida de conexión y caducidad.
