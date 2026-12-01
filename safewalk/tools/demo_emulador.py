"""Demo reproducible con el Android Emulator existente. Solo biblioteca estándar.
Nunca instala herramientas ni cambia la base de datos directamente.
"""
import argparse
import datetime as dt
import json
import math
import os
from pathlib import Path
import shutil
import subprocess
import sys
import time
import urllib.error
import urllib.request
import uuid
import xml.etree.ElementTree as ET

ROOT = Path(__file__).resolve().parents[1]
OUTPUT = ROOT / 'demo' / 'output'
ORS_URL = 'https://api.heigit.org/openrouteservice/v2/directions/foot-walking/geojson'


def distance(a, b):
    """Meters; points use [longitude, latitude], as GeoJSON and adb."""
    lat = math.radians((a[1] + b[1]) / 2)
    return math.hypot((b[0] - a[0]) * 111320 * math.cos(lat), (b[1] - a[1]) * 111320)


def validate_route(payload):
    feature = payload['features'][0]
    raw = feature['geometry']['coordinates']
    points = [[float(p[0]), float(p[1])] for p in raw]
    if len(points) < 2 or any(not math.isfinite(x) or not math.isfinite(y) or abs(x) > 180 or abs(y) > 90 for x, y in points):
        raise ValueError('La ruta contiene coordenadas inválidas.')
    meters = float(feature['properties']['summary']['distance'])
    if not math.isfinite(meters) or not 500 <= meters <= 2000:
        raise ValueError('Elige una ruta peatonal entre 500 y 2000 metros; la API devolvió otra distancia.')
    geometry_length = sum(distance(a, b) for a, b in zip(points, points[1:]))
    if not 400 <= geometry_length <= 2500:
        raise ValueError('La geometría no corresponde a una ruta corta. No se generó la demo.')
    return points, meters


def sample_route(points, spacing=14):
    if spacing <= 0:
        raise ValueError('La separación debe ser positiva.')
    result = [points[0]]
    for a, b in zip(points, points[1:]):
        count = max(1, math.ceil(distance(a, b) / spacing))
        result.extend([[a[0] + (b[0] - a[0]) * i / count, a[1] + (b[1] - a[1]) * i / count] for i in range(1, count + 1)])
    return result


def segment_distance(p, a, b):
    scale = math.cos(math.radians(p[1]))
    ax, ay = (a[0] - p[0]) * 111320 * scale, (a[1] - p[1]) * 111320
    bx, by = (b[0] - p[0]) * 111320 * scale, (b[1] - p[1]) * 111320
    dx, dy = bx - ax, by - ay
    length = dx * dx + dy * dy
    t = 0 if not length else max(0, min(1, (-ax * dx - ay * dy) / length))
    return math.hypot(ax + t * dx, ay + t * dy)


def deviation(points):
    anchor = points[len(points) // 3]
    for bearing in range(0, 360, 30):
        angle = math.radians(bearing)
        fixes = [[anchor[0] + math.cos(angle) * m / (111320 * math.cos(math.radians(anchor[1]))), anchor[1] + math.sin(angle) * m / 111320] for m in (160, 176, 192)]
        if all(min(segment_distance(p, a, b) for a, b in zip(points, points[1:])) >= 100 and distance(p, points[-1]) > 80 for p in fixes):
            return fixes
    raise ValueError('No se encontró un desvío limpio. Usa el botón Simular fuera de ruta de la app.')


def find_adb():
    found = shutil.which('adb')
    if found:
        return found
    name = 'adb.exe' if os.name == 'nt' else 'adb'
    for env in ('ANDROID_HOME', 'ANDROID_SDK_ROOT'):
        if os.environ.get(env):
            path = Path(os.environ[env]) / 'platform-tools' / name
            if path.is_file():
                return str(path)
    raise ValueError('ADB no está disponible. Usa esta herramienta en la computadora que ya tiene Android Studio; agrega platform-tools al PATH.')


def device(adb, serial=None):
    output = subprocess.run([adb, 'devices'], check=True, capture_output=True, text=True).stdout
    available = [line.split()[0] for line in output.splitlines() if len(line.split()) == 2 and line.split()[1] == 'device' and line.startswith('emulator-')]
    if serial and serial in available:
        return serial
    if serial or len(available) != 1:
        raise ValueError('Abre un Android Emulator. Si hay varios, indica --serial emulator-5554 antes del subcomando.')
    return available[0]


def fix(adb, serial, point):
    subprocess.run([adb, '-s', serial, 'emu', 'geo', 'fix', f'{point[0]:.7f}', f'{point[1]:.7f}'], check=True, capture_output=True)


def prepare(args):
    config = json.loads(Path(args.config).read_text(encoding='utf-8'))
    key = config.get('ORS_API_KEY', '').strip()
    if not key:
        raise ValueError('Completa ORS_API_KEY en config.local.json en esta computadora. No la pegues en el chat.')
    # Public orientation points near the existing Guadalajara map center.
    start, end = [args.start[1], args.start[0]], [args.end[1], args.end[0]]
    body = json.dumps({'coordinates': [start, end]}).encode()
    req = urllib.request.Request(ORS_URL, data=body, headers={'Authorization': key, 'Content-Type': 'application/json'}, method='POST')
    with urllib.request.urlopen(req, timeout=25) as response:
        payload = json.load(response)
    points, meters = validate_route(payload)
    OUTPUT.mkdir(parents=True, exist_ok=True)
    (OUTPUT / 'ruta.geojson').write_text(json.dumps(payload), encoding='utf-8')
    (OUTPUT / 'ruta.json').write_text(json.dumps({'points': points, 'distanceMeters': meters, 'source': 'OpenRouteService, foot-walking'}), encoding='utf-8')
    gpx = ET.Element('gpx', version='1.1', creator='SafeWalk demo', xmlns='http://www.topografix.com/GPX/1/1')
    track = ET.SubElement(ET.SubElement(gpx, 'trk'), 'trkseg')
    when = dt.datetime.now(dt.timezone.utc)
    for i, point in enumerate(sample_route(points)):
        item = ET.SubElement(track, 'trkpt', lat=str(point[1]), lon=str(point[0]))
        ET.SubElement(item, 'time').text = (when + dt.timedelta(seconds=10 * i)).isoformat().replace('+00:00', 'Z')
    ET.ElementTree(gpx).write(OUTPUT / 'ruta.gpx', encoding='utf-8', xml_declaration=True)
    print(f'Ruta calculada por ORS: {meters:.0f} metros. Revisa ruta.geojson antes de grabar.')
    print(f'Inicio (lat, lon): {points[0][1]}, {points[0][0]}')
    print(f'Destino (lat, lon): {points[-1][1]}, {points[-1][0]}')
    print('Archivos generados en demo/output. El GPS del emulador es simulado; la ruta procede de la API.')


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--serial', help='Solo acepta dispositivos emulator-*')
    commands = parser.add_subparsers(dest='command', required=True)
    commands.add_parser('check')
    hosting = commands.add_parser('hosting')
    hosting.add_argument('--base-url', default='https://safewalk-fb1e9.web.app')
    prep = commands.add_parser('prepare')
    prep.add_argument('--config', default=str(ROOT / 'config.local.json'))
    prep.add_argument('--start', nargs=2, type=float, metavar=('LAT', 'LON'), default=[20.6767, -103.3475])
    prep.add_argument('--end', nargs=2, type=float, metavar=('LAT', 'LON'), default=[20.6767, -103.3535])
    commands.add_parser('start')
    walk = commands.add_parser('walk')
    walk.add_argument('--steps', type=int, default=10)
    commands.add_parser('deviate')
    snap = commands.add_parser('screenshot')
    snap.add_argument('name')
    video = commands.add_parser('record')
    video.add_argument('--seconds', type=int, default=120, choices=range(10, 181))
    args = parser.parse_args(argv)
    if args.command == 'prepare':
        prepare(args)
        return
    if args.command == 'hosting':
        base = args.base_url.rstrip('/')
        if not base.startswith('https://'):
            raise ValueError('Usa la URL https del Hosting de tu equipo.')
        for path, marker in [('/track', 'SafeWalk'), ('/tracker.js', 'mountViewer'), ('/viewer.mjs', 'includeMetadataChanges'), ('/trip-state.mjs', 'tripState')]:
            with urllib.request.urlopen(base + path, timeout=15) as response:
                if marker not in response.read().decode('utf-8'):
                    raise ValueError(f'Hosting no tiene la versión esperada de {path}. Publica la rama actual.')
            print(f'OK {path}')
        with urllib.request.urlopen(base + '/__/firebase/init.json', timeout=15) as response:
            config = json.load(response)
        if config.get('projectId') != 'safewalk-fb1e9':
            raise ValueError('La configuración Web no corresponde al proyecto SafeWalk.')
        print('Hosting y configuración Web disponibles. Esto no comprueba permisos de escritura ni el GPS.')
        return
    adb = find_adb()
    serial = device(adb, args.serial)
    print(f'Emulador seleccionado: {serial}')
    OUTPUT.mkdir(parents=True, exist_ok=True)
    if args.command == 'check':
        print('ADB y el emulador están disponibles. No se instaló nada ni se modificó Firebase.')
        return
    if args.command == 'screenshot':
        if not args.name.replace('-', '').replace('_', '').isalnum():
            raise ValueError('Usa letras, números, guiones o guion bajo para el nombre.')
        result = subprocess.run([adb, '-s', serial, 'exec-out', 'screencap', '-p'], capture_output=True, check=True)
        if not result.stdout.startswith(b'\x89PNG'):
            raise ValueError('El emulador no devolvió un PNG válido.')
        path = OUTPUT / f'{args.name}.png'
        path.write_bytes(result.stdout)
        print(path)
        return
    if args.command == 'record':
        remote = f'/sdcard/safewalk-demo-{uuid.uuid4().hex}.mp4'
        print(f'Grabando {args.seconds} segundos. Realiza la demostración; para controlar el GPS, usa otra terminal.')
        subprocess.run([adb, '-s', serial, 'shell', 'screenrecord', '--time-limit', str(args.seconds), remote], check=True)
        subprocess.run([adb, '-s', serial, 'pull', remote, str(OUTPUT / 'usuario-emulador.mp4')], check=True)
        print('Video guardado en demo/output/usuario-emulador.mp4. No incluye el navegador ni audio.')
        return
    route = json.loads((OUTPUT / 'ruta.json').read_text(encoding='utf-8'))
    points = route['points']
    if args.command == 'start':
        fix(adb, serial, points[0])
        print('GPS situado en el inicio. Ahora selecciona en la app el destino que imprimió prepare e inicia el trayecto.')
    elif args.command == 'walk':
        if not 1 <= args.steps <= 100:
            raise ValueError('--steps debe estar entre 1 y 100.')
        for point in sample_route(points)[1:args.steps + 1]:
            if distance(point, points[-1]) < 60:
                break
            fix(adb, serial, point)
            time.sleep(10)
        print('Movimiento terminado antes de llegar. Compara la posición del emulador y la página del contacto.')
    elif args.command == 'deviate':
        for point in deviation(points):
            fix(adb, serial, point)
            time.sleep(6)
        print('Se inyectaron tres lecturas fuera de ruta. Deja vencer los 20 segundos y observa el navegador.')


if __name__ == '__main__':
    try:
        main()
    except (OSError, ValueError, KeyError, IndexError, subprocess.SubprocessError) as error:
        # Never print request headers or config content containing API keys.
        print(f'No se pudo completar la demo: {type(error).__name__}. Revisa los requisitos y la configuración.', file=sys.stderr)
        if isinstance(error, ValueError):
            print(str(error), file=sys.stderr)
        sys.exit(1)
