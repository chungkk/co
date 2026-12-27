// Máy tính nước đi trong trình duyệt, chạy riêng để trang không khựng. ?mon= chọn luật cờ.
const mon = new URL(location.href).searchParams.get('mon') === 'vua' ? 'vua' : 'tuong';
importScripts('search.js?v=1', mon === 'vua' ? 'vua-engine.js?v=1' : 'engine.js?v=4');
const E = mon === 'vua' ? CV : XQ;
const searcher = new E.Search();
onmessage = (e) => {
  const { id, fen, hist, opts } = e.data;
  const pos = E.Pos.fromFen(fen);
  if (hist) pos.setHistory(hist);
  const r = searcher.run(pos, opts);
  postMessage(Object.assign({ id }, r));
};
