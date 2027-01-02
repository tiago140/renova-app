// Vídeo gravado com o celular deitado (tela travada em pé) saía de lado (Tiago, 02/01/2027). Em vez de redesenhar
// quadro a quadro, gravamos a rotação no cabeçalho do MP4 (tkhd): sem perda e sem gasto de bateria. App, painel e PDF
// tocam já em pé. Mesmos graus de giroDaFoto (sentido horário).

/** Gira no próprio buffer o(s) vídeo(s) do MP4. Devolve false se não achou o que mudar (arquivo fica como está). */
export function girarMp4(buf: ArrayBuffer, graus: number): boolean {
  const g = ((graus % 360) + 360) % 360; if (!g) return false;
  const d = new DataView(buf); let mudou = false;
  const nome = (p: number) => String.fromCharCode(d.getUint8(p), d.getUint8(p + 1), d.getUint8(p + 2), d.getUint8(p + 3));
  const andar = (ini: number, fim: number) => {
    for (let p = ini; p + 8 <= fim;) {
      let n = d.getUint32(p), cab = 8;
      if (n === 1 && p + 16 <= fim) { n = d.getUint32(p + 8) * 2 ** 32 + d.getUint32(p + 12); cab = 16; } else if (n === 0) n = fim - p;
      if (n < cab || p + n > fim) return;
      const t = nome(p + 4);
      if (t === 'moov' || t === 'trak') andar(p + cab, p + n);
      else if (t === 'tkhd') {
        const m = p + cab + (d.getUint8(p + cab) === 1 ? 52 : 40); // início da matriz
        if (m + 44 <= p + n) {
          const w = d.getUint32(m + 36), h = d.getUint32(m + 40); // 16.16; trilha de som tem 0
          // só mexe em matriz "em pé" (identidade): se o aparelho já girou, não gira de novo
          if (w && h && d.getInt32(m) === 0x10000 && d.getInt32(m + 4) === 0 && d.getInt32(m + 16) === 0x10000) {
            const U = 0x10000;
            const [a, b, c, e, x, y] = g === 90 ? [0, U, -U, 0, h, 0] : g === 180 ? [-U, 0, 0, -U, w, h] : [0, -U, U, 0, 0, w];
            d.setInt32(m, a); d.setInt32(m + 4, b); d.setInt32(m + 12, c); d.setInt32(m + 16, e); d.setUint32(m + 24, x); d.setUint32(m + 28, y);
            mudou = true;
          }
        }
      }
      p += n;
    }
  };
  andar(0, buf.byteLength);
  return mudou;
}
