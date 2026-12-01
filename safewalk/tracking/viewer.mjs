import {tripState, streamError, validSessionId} from './trip-state.mjs';

export function mountViewer({document, window, location, fetch, initializeApp, getApps, getFirestore, doc, onSnapshot, setInterval, clearInterval, now = () => Date.now()}) {
const id = location.hash.slice(1);
const state = document.querySelector('#state');
const coordinates = document.querySelector('#coordinates');
const updated = document.querySelector('#updated');
const map = document.querySelector('#map');
const card = document.querySelector('#card');
const retry = document.querySelector('#retry');
let stop = () => {}, ticker, audioContext, lastAlert = false, data, generation = 0;
function clearPosition() { map.hidden = true; map.removeAttribute('href'); coordinates.textContent = ''; }
function clearView() { clearPosition(); updated.textContent = ''; card.classList.remove('alert'); }
function disconnect() { generation++; stop(); stop = () => {}; clearInterval(ticker); }
function end(message) { disconnect(); clearView(); state.textContent = message; retry.hidden = true; }
function render() {
  const view = tripState(data, now());
  if (view.kind === 'closed') { end(view.message); return; }
  coordinates.textContent = `${view.latitude.toFixed(6)}, ${view.longitude.toFixed(6)}`;
  map.href = `https://maps.google.com/?q=${view.latitude},${view.longitude}`; map.hidden = false;
  card.classList.toggle('alert', view.alert);
  state.textContent = view.message;
  updated.textContent = view.ageMessage;
  if (view.alert && !lastAlert) beep();
  lastAlert = view.alert;
}
document.querySelector('#sound').onclick = async () => {
  try { audioContext ??= new window.AudioContext(); await audioContext.resume(); document.querySelector('#sound').textContent = 'Sonido activado'; }
  catch { document.querySelector('#sound').textContent = 'Sonido no disponible'; }
};
function beep() {
  if (!audioContext) return;
  const oscillator = audioContext.createOscillator(), gain = audioContext.createGain();
  oscillator.frequency.value = 740; gain.gain.value = 0.15;
  oscillator.connect(gain); gain.connect(audioContext.destination);
  oscillator.start(); oscillator.stop(audioContext.currentTime + 0.8);
}
async function start() {
  disconnect();
  const current = generation;
  clearView(); retry.hidden = true; state.textContent = 'Conectando con el trayecto…';
  if (!validSessionId(id)) { end('Enlace inválido. Solicita un nuevo enlace de SafeWalk.'); return; }
  try {
    const response = await fetch('/__/firebase/init.json', {cache: 'no-store'});
    if (!response.ok) throw new Error('hosting-config');
    const config = await response.json();
    if (current !== generation) return;
    const db = getFirestore(getApps()[0] ?? initializeApp(config));
    stop = onSnapshot(doc(db, 'liveTrips', id), {includeMetadataChanges: true}, snapshot => {
      if (current !== generation) return;
      clearInterval(ticker);
      // A cold cache may report a missing document before the server responds.
      // Only confirmed snapshots may close a link or display its position.
      if (snapshot.metadata.fromCache) {
        clearView(); state.textContent = 'Esperando una ubicación confirmada por el servidor…'; return;
      }
      if (!snapshot.exists()) { end('El trayecto terminó o el enlace se revocó.'); return; }
      const raw = snapshot.data();
      data = {...raw, updatedAt: raw.updatedAt?.toMillis(), expiresAt: raw.expiresAt?.toMillis()};
      render();
      if (current === generation) ticker = setInterval(render, 1000);
    }, error => {
      if (current !== generation) return;
      const view = streamError(error.code);
      disconnect(); clearView(); state.textContent = view.message;
      retry.hidden = view.terminal;
    });
  } catch {
    if (current !== generation) return;
    disconnect(); clearView();
    state.textContent = 'No se pudo conectar. Comprueba internet y la configuración de Firebase Hosting.';
    retry.hidden = false;
  }
}
retry.onclick = start;
const offline = () => { disconnect(); clearView(); state.textContent = 'Sin conexión. Se ocultó la última ubicación.'; retry.hidden = false; };
const pageshow = event => { if (event.persisted) start(); };
window.addEventListener('offline', offline);
window.addEventListener('online', start);
window.addEventListener('pagehide', disconnect);
window.addEventListener('pageshow', pageshow);
return {ready: start(), reconnect: start, dispose() {
  disconnect();
  for (const [event, handler] of [['offline',offline],['online',start],['pagehide',disconnect],['pageshow',pageshow]]) window.removeEventListener(event,handler);
}};

}
