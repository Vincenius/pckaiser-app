// Draws the map JSON of game_core's tool/landing_map.dart with the app's own
// tiles and realm colours (client/lib/game/map_game.dart, realm_palette.dart).
// Reads the JSON from stdin; run it with `npm run map`.
import { readFileSync } from 'node:fs';
import sharp from 'sharp';

const root = new URL('../../', import.meta.url);

const { width, height, cells, capitals } = JSON.parse(readFileSync(0, 'utf8'));
const S = 32;
const FIRST_BUILDING_SPRITE = 18;

const tile = (i) =>
	new URL(`client/assets/tiles/large/${String(i).padStart(2, '0')}.png`, root).pathname;
const cell = (x, y) => cells[y * width + x];
const ownerAt = (x, y) => (x < 0 || y < 0 || x >= width || y >= height ? -1 : cell(x, y)[2]);
const colour = (slot) => {
	const hue = (170 + (((slot * 11) % 30) / 30) * 260) % 360;
	return `hsl(${hue.toFixed(1)},85%,${slot % 2 ? 44 : 58}%)`;
};

const sprites = [];
const overlay = [];
for (let y = 0; y < height; y++) {
	for (let x = 0; x < width; x++) {
		const [terrain, building, owner] = cell(x, y);
		const [left, top] = [x * S, y * S];
		sprites.push({ input: tile(terrain), left, top });
		if (building) sprites.push({ input: tile(FIRST_BUILDING_SPRITE + building - 1), left, top });
		// Slots start at 1; everything else is unowned.
		if (owner < 1 || owner > capitals.length) continue;
		const c = colour(owner);
		overlay.push(`<rect x="${left}" y="${top}" width="${S}" height="${S}" fill="${c}" opacity=".16"/>`);
		const line = (x1, y1, x2, y2) =>
			overlay.push(`<path d="M${x1} ${y1}L${x2} ${y2}" stroke="${c}" stroke-width="4" stroke-linecap="square"/>`);
		const [l, t, r, b] = [left + 2, top + 2, left + S - 2, top + S - 2];
		if (ownerAt(x - 1, y) !== owner) line(l, t, l, b);
		if (ownerAt(x, y - 1) !== owner) line(l, t, r, t);
		if (ownerAt(x + 1, y) !== owner) line(r, t, r, b);
		if (ownerAt(x, y + 1) !== owner) line(l, b, r, b);
	}
}
capitals.forEach(([x, y], i) => {
	if (ownerAt(x, y) !== i + 1) return;
	const p = (fx, fy) => `${(x + fx) * S} ${(y + fy) * S}`;
	overlay.push(
		`<path d="M${p(0.35, 0.15)}L${p(0.35, 0.85)}" stroke="#222" stroke-width="2.7"/>`,
		`<path d="M${p(0.38, 0.15)}L${p(0.85, 0.28)}L${p(0.38, 0.45)}Z" fill="${colour(i + 1)}" stroke="#222" stroke-width="1.3"/>`,
	);
});

const svg = `<svg xmlns="http://www.w3.org/2000/svg" width="${width * S}" height="${height * S}">${overlay.join('')}</svg>`;
const map = await sharp({ create: { width: width * S, height: height * S, channels: 3, background: '#000' } })
	.composite([...sprites, { input: Buffer.from(svg) }])
	.png()
	.toBuffer();

const out = (name) => new URL(`landing/public/${name}`, root).pathname;
// The page scales it up, so a small file is enough.
await sharp(map).resize({ width: 1280 }).blur(2.2).webp({ quality: 70 }).toFile(out('map-blur.webp'));
// Preview image for shared links.
await sharp(map).resize(1200, 630).jpeg({ quality: 72 }).toFile(out('og.jpg'));
