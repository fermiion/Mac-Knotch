// Optional developer tool. App builds use the bundled Retina PNGs.
const sharp = require('sharp')
const fs = require('node:fs/promises')
const path = require('node:path')

async function build() {
    const svg = await fs.readFile(path.join(__dirname, 'Mac_Knotch_Orange_Liquid_Banner.svg'), 'utf8')
    const island = '<g id="dynamic-island"'
    if (!svg.includes(island)) throw new Error('Missing dynamic-island layer')
    // Live controls occupy the same space as the illustration's island.
    for (const [name, source] of [
        ['BannerIdle', svg],
        ['Banner', svg.replace(island, island + ' display="none"')]
    ]) {
        await sharp(Buffer.from(source)).png().toFile(path.join(__dirname, '../Resources', name + '@2x.png'))
    }
}
build().catch(error => { console.error(error); process.exitCode = 1 })
