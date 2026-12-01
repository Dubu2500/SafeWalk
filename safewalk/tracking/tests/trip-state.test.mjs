import assert from 'node:assert/strict';
import {tripState, streamError, validSessionId} from '../trip-state.mjs';

export function runTests() {
  let count = 0;
  const check = (name, fn) => { fn(); count++; return name; };
  const now = 100000;
  const active = {status:'active',latitude:20.6767,longitude:-103.3475,alert:false,updatedAt:99000,expiresAt:110000};
  check('posición activa', () => assert.equal(tripState(active, now).kind, 'active'));
  check('alerta recibida', () => assert.equal(tripState({...active, alert:true}, now).alert, true));
  check('alerta cancelada', () => assert.equal(tripState({...active, alert:false}, now).alert, false));
  check('revocación oculta coordenadas', () => assert.equal(tripState(null, now).latitude, undefined));
  check('fin oculta coordenadas', () => assert.equal(tripState({...active,status:'ended'},now).latitude, undefined));
  check('caducidad local', () => assert.equal(tripState(active,110000).kind,'closed'));
  check('dato atrasado', () => assert.match(tripState({...active,updatedAt:0},now).ageMessage,/Sin ubicación nueva/));
  check('sin timestamp', () => assert.equal(tripState({...active,updatedAt:undefined},now).age,null));
  check('coordenada inválida', () => assert.equal(tripState({...active,latitude:91},now).kind,'closed'));
  check('sin expiración', () => assert.equal(tripState({...active,expiresAt:undefined},now).kind,'closed'));
  check('red recuperable', () => assert.equal(streamError('unavailable').terminal,false));
  check('permiso revocado', () => assert.equal(streamError('permission-denied').terminal,true));
  check('identificador válido', () => assert.equal(validSessionId('a'.repeat(43)),true));
  check('identificador inválido', () => assert.equal(validSessionId('../users/private'),false));
  return {passed:count};
}
