// Optional developer tool. App builds use the checked-in ICNS.
const sharp = require('sharp')
const fs = require('node:fs/promises')
const path = require('node:path')

// ICNS stores each PNG behind a four-byte type and a big-endian length.
function chunk(type, payload) {
    const header = Buffer.alloc(8)
    header.write(type)
    header.writeUInt32BE(payload.length + 8, 4)
    return Buffer.concat([header, payload])
}

async function build() {
    const source = path.join(__dirname, 'Mac_Knotch_3D_Subtle_Glow.svg')
    const png = await sharp(source).png().toBuffer()
    const icons = []
    for (const [size, standard, retina] of [
        [16, 'icp4', 'ic11'], [32, 'icp5', 'ic12'], [128, 'ic07', 'ic13'],
        [256, 'ic08', 'ic14'], [512, 'ic09', 'ic10']
    ]) {
        icons.push(chunk(standard, await sharp(png).resize(size).toBuffer()))
        icons.push(chunk(retina, await sharp(png).resize(size * 2).toBuffer()))
    }
    await fs.writeFile(path.join(__dirname, '../Resources/MacKnotch.icns'), chunk('icns', Buffer.concat(icons)))
}
build().catch(error => { console.error(error); process.exitCode = 1 })
