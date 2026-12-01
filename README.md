# SafeWalk

App Flutter para caminar acompañado: eliges un destino, sigues la ruta a pie en el mapa y compartes tu ubicación en vivo con un contacto de confianza solo mientras dura el trayecto.

## Requisitos

- Flutter 3.47.0 o superior (`flutter --version`).
- Android (emulador o teléfono) o iOS 15+ (Mac con Xcode). Web y escritorio no están soportados.
- Acceso al proyecto de Firebase `safewalk-fb1e9`.
- Una clave gratuita de [OpenRouteService](https://openrouteservice.org/) (Sign up → Dashboard → copiar la clave).

## Configuración

Todo se hace desde la carpeta `safewalk/`.

**1. Clave de rutas.** Copia el ejemplo y escribe tu clave:

```powershell
Copy-Item config.example.json config.local.json   # Mac/Linux: cp config.example.json config.local.json
```

```json
{
  "ORS_API_KEY": "TU_CLAVE",
  "TRACKING_BASE_URL": "https://safewalk-fb1e9.web.app"
}
```

`config.local.json` está en `.gitignore`: nunca lo subas ni compartas la clave.

**2. Firebase** (una sola vez por proyecto). En Firebase Console habilita Authentication (correo y Google) y Cloud Firestore. Luego publica las reglas y el visor web:

```bash
npm install -g firebase-tools
firebase login
firebase deploy --only firestore:rules,hosting --project safewalk-fb1e9
```

Para entrar con Google en Android, registra la huella SHA de tu equipo (`cd android && ./gradlew signingReport`) en Firebase.

## Ejecutar

```bash
flutter pub get
flutter run --dart-define-from-file=config.local.json
```

**Desde VS Code:** crea `.vscode/launch.json` y ejecuta con F5 la configuración *SafeWalk* (si abres la carpeta `safewalk/`, quita `cwd`):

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

**Desde Android Studio:** Run → Edit Configurations → *Additional run args*: `--dart-define-from-file=config.local.json`.

Si cambias la clave, detén la app y vuelve a ejecutarla; hot reload no la actualiza.

## Pruebas

```bash
flutter analyze --no-fatal-infos
flutter test
```

No necesitan Firebase ni la clave: usan servicios simulados.

## Problemas comunes

| Lo que ves | Qué hacer |
| --- | --- |
| "Falta configurar la clave de OpenRouteService" | Ejecuta con `--dart-define-from-file=config.local.json` (o con el `launch.json`). |
| "La clave de OpenRouteService no es válida" | Revisa `ORS_API_KEY` y vuelve a ejecutar la app. |
| "No se pudo compartir…" | Publica reglas y hosting con `firebase deploy` (paso 2). |
| La ruta mide miles de km | El emulador está en California: ⋯ → Location → elige un punto en Guadalajara → Set location. |

El botón **Simular fuera de ruta** solo aparece en modo depuración para probar la alerta sin caminar.
