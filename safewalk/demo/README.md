# Rubén — Demostración del Factor WOW con un solo emulador

Objetivo: enseñar el mismo trayecto desde la app y desde la página del contacto, con movimiento del GPS virtual, alerta de desvío y revocación del enlace. No necesitas un segundo celular. El navegador de la computadora representa al contacto.

Este paquete no instala software. Las herramientas Android, Flutter, Firebase CLI y la clave ORS deben usarse en la computadora del equipo que ya las tiene. Las capturas y videos deben proceder de esa ejecución; las pruebas automatizadas no sustituyen esas evidencias.

## 1. Preparar la computadora de la demostración

Desde `SafeWalk/safewalk`, usando la rama `ruben` actualizada:

```bash
flutter pub get
flutter analyze --no-fatal-infos
flutter test
python tools/demo_emulador.py check
```

En Windows puedes sustituir `python` por `py -3`; en macOS/Linux, por `python3`. `check` solo acepta un Android Emulator, nunca un teléfono físico. Si hay varios:

```bash
python tools/demo_emulador.py --serial emulator-5554 check
```

Comprueba que `config.local.json` contiene la clave ORS propia del equipo y la URL real de Hosting. No pongas la clave en el reporte, video ni repositorio. La configuración de la clave y sus errores corresponde al trabajo de Enrique; aquí solo se comprueba el flujo de la demostración.

```bash
flutter run --dart-define-from-file=config.local.json
```

Mantén la app abierta durante toda la prueba. Usa una cuenta de demostración y un contacto que acepte participar. Para estas pruebas no llames al 911 ni envíes SMS reales: basta la alerta del enlace web.

## 2. Verificar Firebase Hosting y las reglas

```bash
python tools/demo_emulador.py hosting
```

Comprueba `/track`, el JavaScript nuevo y la configuración Web del proyecto. Es una comprobación de lectura; no publica nada, no obtiene documentos privados ni comprueba reglas de escritura.

Si la nueva versión aún no está publicada, una persona autorizada del proyecto debe ejecutar:

```bash
firebase deploy --only "firestore:rules,hosting" --project safewalk-fb1e9
```

En la consola de Firebase verifica que la regla `liveTrips` permita lectura individual con enlace vigente, prohíba listar sesiones y limite las escrituras al propietario. Prueba en el simulador de reglas: lectura de una sesión activa mediante su ID, rechazo de otra cuenta al intentar actualizarla, rechazo de una sesión terminada/caducada y rechazo del listado. No uses reglas públicas generales para arreglar errores de permisos.

## 3. Preparar una ruta corta de verdad

El error del reporte fue mostrar miles de kilómetros. **Sitúa primero el GPS del emulador en Guadalajara y después inicia el trayecto.** Si empieza en la ubicación predeterminada de otro país, el resultado no sirve como evidencia.

```bash
python tools/demo_emulador.py prepare
python tools/demo_emulador.py start
```

`prepare` consulta la API real de ORS para caminar entre dos puntos públicos cercanos al centro inicial del mapa: inicio aproximado `(20.6767, -103.3475)` y destino aproximado `(20.6767, -103.3535)`. Son puntos orientativos, no direcciones verificadas de establecimientos. La herramienta acepta la respuesta únicamente si mide entre 500 y 2000 metros y su geometría también es local; si no, elige otros puntos en el mapa:

```bash
python tools/demo_emulador.py prepare --start LAT_INICIO LON_INICIO --end LAT_DESTINO LON_DESTINO
```

La herramienta imprime el inicio y el destino ajustados por ORS. En la app guarda un destino llamado **Demo — recorrido corto**, seleccionando en el mapa el destino impreso. Confirma visualmente que es una ruta peatonal razonable y que la distancia mostrada por la app también es de 0.5 a 2 km. Si no coincide, corrige el destino antes de grabar.

Los archivos reales `demo/output/ruta.geojson`, `ruta.json` y `ruta.gpx` se generan solo después de obtener una respuesta válida. No hay una ruta calculada ni una grabación inventada incluida en el repositorio.

Alternativa sin comandos ADB: Android Emulator → controles extendidos (`…`) → **Location** → fija la posición inicial. Puedes importar `ruta.gpx` en **Location** para reproducirla. Mantén los puntos de inicio/destino de la app y del GPS coherentes.

## 4. Abrir la vista del contacto

1. Selecciona un contacto principal y el destino corto; pulsa **INICIAR SAFEWALK**.
2. Espera a que se vean tu marcador, ruta y distancia.
3. Pulsa **Copiar enlace del contacto** y acepta la explicación. Este botón crea la sesión igual que compartir y evita depender de apps de mensajería instaladas en el emulador.
4. Activa el portapapeles compartido del emulador y pega el enlace en un navegador de la computadora. Si no funciona, usa la opción Compartir del emulador para copiar el mismo enlace.
5. En el navegador pulsa **Activar sonido de alertas**. Coloca la ventana del emulador y la del navegador juntas para grabar ambas.
6. Comprueba que no aparezca ninguna clave, contraseña o token de FCM en la grabación. El enlace también es privado: recorta la barra de direcciones en las capturas que vayan al reporte.

## 5. Mover el GPS virtual

En otra terminal:

```bash
python tools/demo_emulador.py walk --steps 5
```

Se envían coordenadas de la ruta real a ADB cada 10 segundos. Mira cómo cambian el marcador de la app y las coordenadas de la página del contacto. El visor confirma la actualización desde Firestore; no es una animación local ni una captura de ejemplo. El trayecto todavía no termina: la herramienta se detiene antes del destino.

## 6. Demostrar la alerta

### A. Cancelación antes de vencer

- En la app pulsa **Simular fuera de ruta**.
- Graba la cuenta regresiva y responde **Sí, estoy bien** antes de 20 segundos.
- Comprueba que el contacto no recibe una alerta nueva.
- En la presentación identifica esta acción como una simulación explícita del disparador.

### B. Vencimiento y alerta en el contacto

- Repite **Simular fuera de ruta**.
- No toques nada durante los 20 segundos completos.
- Graba el vencimiento y el cambio a alerta en la página del contacto.
- Cierra las opciones de ayuda de la app sin realizar llamadas ni SMS.

### C. Detección con GPS virtual, si hay tiempo

```bash
python tools/demo_emulador.py deviate
```

Inyecta tres posiciones distintas, separadas más de 10 metros y a más de 100 metros de la ruta. La app debería detectar tres lecturas fuera del umbral de 50 metros. No necesitas salir físicamente a caminar. Esta prueba modifica el GPS del emulador; debe identificarse como **GPS simulado**. Si ORS no permite un desvío limpio, la herramienta se detiene y puedes usar la prueba B.

## 7. Revocación, fin y red

| Prueba | Acción | Resultado que debes observar |
| --- | --- | --- |
| Revocar | Detener ubicación compartida | La página oculta coordenadas y enlace al mapa; al recargar tampoco recupera la sesión. |
| Finalizar | Crear otro enlace y finalizar el trayecto | Trayecto guardado y sesión inaccesible para el contacto. |
| Desconexión | Quitar internet del navegador | No debe presentar la última ubicación como actual ni conservar la alerta visual después de cerrar la sesión. |
| Reconexión | Restaurar internet | Recupera el documento vigente; si terminó, no vuelve a mostrar la posición. |
| Volver con Atrás | Navegar a otra página y regresar | Restablece la suscripción; no queda una pantalla congelada. |
| Caducidad | Prueba automatizada y, si es necesario, espera con una sesión de prueba | El visor oculta los datos al vencer; no alteres documentos de usuarios reales para simularla. |

## 8. Guardar capturas y video

Con Python y ADB de tu otra computadora:

```bash
python tools/demo_emulador.py screenshot 01-ruta-corta
python tools/demo_emulador.py screenshot 03-cuenta-regresiva
python tools/demo_emulador.py record --seconds 120
```

`record` graba solo la app del emulador. Durante esos 120 segundos controla el GPS desde otra terminal. El video queda en `demo/output/usuario-emulador.mp4`; no incluye navegador ni audio. Para el video principal, usa el grabador de pantalla de tu sistema y encuadra **emulador y navegador** juntos.

Entrega a Vicky:

- `01-ruta-corta.png`: app con distancia razonable.
- `02-contacto-activo.png`: página con coordenadas y actualización reciente.
- `03-cuenta-regresiva.png`: temporizador real bajando.
- `04-contacto-alerta.png`: alerta recibida en la página.
- `05-enlace-revocado.png`: ubicación ya oculta.
- `demo-wow.mp4`: video continuo de 90–150 segundos con ambas vistas; no cortes los 20 segundos de cuenta regresiva en la evidencia principal.
- Distancia real obtenida, commit utilizado y tabla de pruebas marcada con lo observado. Las evidencias se generan localmente y están excluidas de Git.

## 9. Guion de presentación de Rubén

- **0:00–0:20:** “Voy a mostrar un recorrido peatonal corto. La ubicación del emulador es simulada; la ruta se calcula por HTTP y los datos se guardan en Firebase.”
- **0:20–0:45:** “Copio el enlace privado y lo abro como contacto de confianza. Ambas ventanas están viendo la misma sesión.”
- **0:45–1:10:** Mover el GPS y señalar el cambio en el visor.
- **1:10–1:40:** Disparar el desvío, dejar correr los 20 segundos y mostrar la alerta del contacto.
- **1:40–2:00:** Revocar el enlace y mostrar cómo desaparece el acceso. “La app y la página deben permanecer abiertas; esto no envía SMS ni push automáticos con las apps cerradas.”

Mantén el video guardado como respaldo. No presentes como ejecución real una prueba automatizada, una captura de diseño o una animación.

## 10. Estado de verificación

En esta Mac se ejecutaron 25 comprobaciones JavaScript (14 del estado y 11 del controlador del visor) y 8 pruebas de la herramienta Python, sin instalar software. La regresión cubre expiración, finalización, revocación, error de red, posiciones inválidas, reconexión, vuelta con Atrás y confirmación de snapshots del servidor.

Para repetirlas en una computadora que ya tenga Node.js y Python:

```bash
node tracking/tests/run.mjs
python -m unittest discover -s tools -p "test_*.py" -v
```

**Pendiente en la computadora del emulador:** `flutter analyze`, `flutter test`, cálculo ORS con la clave del equipo, ADB, despliegue/validación de Firebase, los flujos completos de esta guía y la grabación de evidencias. No se marca ninguno como aprobado hasta observarlo allí.

Referencias oficiales: [GPS virtual y GPX](https://developer.android.com/studio/run/emulator-extended-controls), [ADB geo fix](https://developer.android.com/studio/run/emulator-console), [publicar Hosting](https://firebase.google.com/docs/hosting/quickstart).
