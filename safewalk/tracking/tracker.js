import {initializeApp, getApps} from 'https://www.gstatic.com/firebasejs/12.6.0/firebase-app.js';
import {getFirestore, doc, onSnapshot} from 'https://www.gstatic.com/firebasejs/12.6.0/firebase-firestore.js';
import {mountViewer} from './viewer.mjs';

mountViewer({document, window, location, fetch, initializeApp, getApps, getFirestore,
  doc, onSnapshot, setInterval, clearInterval});
