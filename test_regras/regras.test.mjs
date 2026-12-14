import { initializeTestEnvironment, assertSucceeds, assertFails } from '@firebase/rules-unit-testing';
import { readFileSync } from 'fs';
import { doc, getDoc, setDoc, updateDoc, deleteDoc, collection, query, where, getDocs, addDoc, arrayUnion } from 'firebase/firestore';
import { ref, uploadString, getBytes } from 'firebase/storage';

const env = await initializeTestEnvironment({
  projectId: 'demo-neoeng',
  firestore: { rules: readFileSync(new URL('../firestore.rules', import.meta.url), 'utf8'), host: '127.0.0.1', port: 8080 },
  storage: { rules: readFileSync(new URL('../storage.rules', import.meta.url), 'utf8'), host: '127.0.0.1', port: 9199 },
});
await env.withSecurityRulesDisabled(async (c) => {
  const db = c.firestore();
  await setDoc(doc(db, 'usuarios/gestor'), { role: 'gestor', ativo: true });
  await setDoc(doc(db, 'usuarios/tec1'), { role: 'tecnico', ativo: true, tecnicoId: 'T1' });
  await setDoc(doc(db, 'usuarios/tec2'), { role: 'tecnico', ativo: true, tecnicoId: 'T2' });
  await setDoc(doc(db, 'usuarios/inativo'), { role: 'tecnico', ativo: false });
  await setDoc(doc(db, 'ordens_servico/os1'), { participantes: ['gestor', 'tec1'], tecnicoUid: 'tec1', descricaoServico: 'a' });
  await setDoc(doc(db, 'ordens_servico/os2'), { participantes: ['gestor', 'tec2'], descricaoServico: 'b' });
  await setDoc(doc(db, 'ordens_servico/antiga'), { descricaoServico: 'sem participantes' });
  await setDoc(doc(db, 'ordens_servico/os1/midias/m1'), { x: 1 });
  await setDoc(doc(db, 'orcamentos/orc1'), { participantes: ['tec1'] });
  await setDoc(doc(db, 'tecnicos/T1'), { nome: 'Fulano' });
});
await env.withSecurityRulesDisabled(async (c) => {
  await uploadString(ref(c.storage(), 'ordens_servico/os2/fotos/a.jpg'), 'x');
});
const g = env.authenticatedContext('gestor').firestore();
const t1c = env.authenticatedContext('tec1');
const t1 = t1c.firestore();
const ina = env.authenticatedContext('inativo').firestore();
let ok = 0, bad = 0;
async function check(name, p, expect) {
  try { await (expect ? assertSucceeds(p) : assertFails(p)); ok++; console.log('OK  ', name); }
  catch (e) { bad++; console.log('FAIL', name, e.message); }
}
await check('gestor lista todas OS', getDocs(collection(g, 'ordens_servico')), true);
await check('gestor exclui OS', deleteDoc(doc(g, 'ordens_servico/os2')).then(()=>env.withSecurityRulesDisabled(c=>setDoc(doc(c.firestore(),'ordens_servico/os2'),{participantes:['gestor','tec2']}))), true);
await check('técnico lista com filtro', getDocs(query(collection(t1, 'ordens_servico'), where('participantes', 'array-contains', 'tec1'))), true);
await check('técnico lista sem filtro', getDocs(collection(t1, 'ordens_servico')), false);
await check('técnico lê própria OS', getDoc(doc(t1, 'ordens_servico/os1')), true);
await check('técnico lê OS de outro', getDoc(doc(t1, 'ordens_servico/os2')), false);
await check('técnico lê OS antiga', getDoc(doc(t1, 'ordens_servico/antiga')), false);
await check('técnico edita descrição', updateDoc(doc(t1, 'ordens_servico/os1'), { descricaoServico: 'nova' }), true);
await check('técnico muda participantes', updateDoc(doc(t1, 'ordens_servico/os1'), { participantes: arrayUnion('tec2') }), false);
await check('técnico muda técnico', updateDoc(doc(t1, 'ordens_servico/os1'), { tecnicoResponsavel: 'X' }), false);
await check('técnico exclui OS', deleteDoc(doc(t1, 'ordens_servico/os1')), false);
await check('técnico cria OS própria', addDoc(collection(t1, 'ordens_servico'), { criadoPorUid: 'tec1', participantes: ['tec1'], tecnicoUid: 'tec1', tecnicoId: 'T1' }), true);
await check('técnico cria OS p/ outro', addDoc(collection(t1, 'ordens_servico'), { criadoPorUid: 'tec1', participantes: ['tec1', 'tec2'] }), false);
await check('técnico cria OS sem criador', addDoc(collection(t1, 'ordens_servico'), { participantes: ['tec1'] }), false);
await check('técnico lê midias da própria OS', getDocs(collection(t1, 'ordens_servico/os1/midias')), true);
await check('técnico grava midia em OS de outro', addDoc(collection(t1, 'ordens_servico/os2/midias'), { a: 1 }), false);
await check('técnico lista orçamentos filtrados', getDocs(query(collection(t1, 'orcamentos'), where('participantes', 'array-contains', 'tec1'))), true);
await check('técnico lê próprio perfil', getDoc(doc(t1, 'usuarios/tec1')), true);
await check('técnico lê perfil de outro', getDoc(doc(t1, 'usuarios/tec2')), false);
await check('técnico se promove a gestor', updateDoc(doc(t1, 'usuarios/tec1'), { role: 'gestor' }), false);
await check('técnico cria técnico', addDoc(collection(t1, 'tecnicos'), { nome: 'x' }), false);
await check('técnico lê técnicos', getDocs(collection(t1, 'tecnicos')), true);
await check('técnico cria cliente', addDoc(collection(t1, 'clientes'), { nome: 'x' }), true);
await check('gestor cria perfil de usuário', setDoc(doc(g, 'usuarios/novo'), { role: 'tecnico', ativo: true }), true);
await check('gestor busca usuários por tecnicoId', getDocs(query(collection(g, 'usuarios'), where('tecnicoId', '==', 'T1'))), true);
await check('inativo lê OS própria', getDoc(doc(ina, 'ordens_servico/os1')), false);
await check('inativo lê técnicos', getDocs(collection(ina, 'tecnicos')), false);
await check('inativo lê próprio perfil', getDoc(doc(ina, 'usuarios/inativo')), true);
const st1 = t1c.storage();
await check('storage: técnico envia foto na própria OS', uploadString(ref(st1, 'ordens_servico/os1/fotos/b.jpg'), 'x'), true);
await check('storage: técnico logado lê foto (Storage só exige login)', getBytes(ref(st1, 'ordens_servico/os2/fotos/a.jpg')), true);
await check('storage: sem login não lê foto', getBytes(ref(env.unauthenticatedContext().storage(), 'ordens_servico/os2/fotos/a.jpg')), false);
await check('storage: gestor lê foto', getBytes(ref(env.authenticatedContext('gestor').storage(), 'ordens_servico/os2/fotos/a.jpg')), true);
console.log(`\n${ok} ok, ${bad} falhas`);
await env.cleanup();
process.exit(bad ? 1 : 0);
