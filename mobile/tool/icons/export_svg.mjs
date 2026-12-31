import {icons,svg} from './icons.mjs'; import fs from 'fs'
const o=process.argv[2]
for(const g of ['garis','isi','dwiwarna-terang','dwiwarna-gelap']){fs.mkdirSync(`${o}/${g}`,{recursive:true});for(const i of icons){const v=svg(i,g);if(v)fs.writeFileSync(`${o}/${g}/${i.nama}.svg`,v+'\n')}}
fs.writeFileSync(`${o}/BACA-SAYA.md`,`# Paket ikon Salima

Kanvas 24 x 24, garis 1.75, ujung bulat. Bentuk diambil dari logo: puncak lengkung, satu sudut lancip seperti daun, bintang emas.

- \`garis/\`: satu warna, memakai \`currentColor\`. Untuk tombol dan menu yang tidak aktif.
- \`isi/\`: terisi, satu warna, memakai \`currentColor\`. Untuk menu aktif. Hanya ikon yang membutuhkannya.
- \`dwiwarna-terang/\`: hijau #174E40 dan emas #B58B38, untuk latar terang.
- \`dwiwarna-gelap/\`: krem #F7F5EE dan emas #DCCB91, untuk latar gelap.

\`sumbe./icons.mjs\` memuat semua gambar. Ubah di sana, lalu jalankan \`node export_svg.mjs <folder tujuan>\`.

| Ikon | Label | Pengganti di AppIcons | Terisi |
|---|---|---|---|
${icons.map(i=>`| ${i.nama} | ${i.label} | ${i.app} | ${i.g.isi?'ya':''} |`).join('\n')}
`)
