// Pure state projection shared by the page and regression tests.
export function tripState(data, now = Date.now()) {
  if (!data) return {kind: 'closed', message: 'El trayecto terminó o el enlace se revocó.'};
  if (!Number.isFinite(data.expiresAt) || now >= data.expiresAt)
    return {kind: 'closed', message: 'El enlace ha caducado.'};
  if (data.status !== 'active')
    return {kind: 'closed', message: 'El trayecto ha terminado. La ubicación ya no se comparte.'};
  const {latitude, longitude} = data;
  if (!Number.isFinite(latitude) || !Number.isFinite(longitude) || Math.abs(latitude) > 90 || Math.abs(longitude) > 180)
    return {kind: 'closed', message: 'Ubicación no disponible.'};
  const age = Number.isFinite(data.updatedAt) ? Math.max(0, Math.floor((now - data.updatedAt) / 1000)) : null;
  return {kind: 'active', latitude, longitude, alert: data.alert === true, age,
    message: data.alert === true ? '⚠ Alerta: no respondió al aviso de desvío o pidió ayuda. Intenta contactarle.' : 'Trayecto activo · Recibiendo ubicación',
    ageMessage: age === null ? 'Esperando confirmación del servidor…' : age > 30
      ? `Sin ubicación nueva desde hace ${age} segundos. Puede estar sin conexión o con la app cerrada.`
      : `Última actualización hace ${age} segundos.`};
}
export function streamError(code) {
  if (code === 'permission-denied' || code === 'not-found')
    return {terminal: true, message: 'El trayecto terminó, el enlace caducó o se revocó. Solicita un enlace nuevo si hace falta.'};
  return {terminal: false, message: 'Se perdió la conexión. La posición anterior ya no se muestra. Reintenta la conexión.'};
}
export function validSessionId(id) { return /^[A-Za-z0-9_-]{43}$/.test(id); }
