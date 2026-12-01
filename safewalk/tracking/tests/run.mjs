import {runTests as states} from './trip-state.test.mjs';
import {runTests as viewer} from './viewer.test.mjs';
console.log('Estados del visor:', states());
console.log('Controlador del visor:', await viewer());
